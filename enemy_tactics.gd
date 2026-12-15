extends RefCounted
class_name EnemyTactics
# N7: the enemy AI brain - lifted out of main.gd in the B12 SpawnDirector
# pattern. main.gd keeps the integration points (spawn tail, enemy update
# loop, damage path, promotion); every TACTIC decision lives here: squadrons
# (formation sense), flank lanes, volley sync (focus fire), hurt-and-back-off
# retreat, and the elite AI tiers that ride the N2 promotion.
#
# Design constraints (non-negotiable):
#  - ZERO rng: every decision is table/index driven, so the deterministic
#    headless harness stays deterministic (splinter-era lesson).
#  - Duck-typed enemies (no shared base class): state is keyed by instance_id,
#    eligibility by script filename, and every field read is guarded with
#    get() / "in" - the same contract _apply_elite/_promote_elite already use.
#  - Movement is small post-update nudges to .position only; meshes are never
#    touched (the P2 sub-pixel rule and the 3-D proxy sync read .position).

var game  # back-reference to main, injected at construction

# --- squadrons (formation sense) ---------------------------------------------
const SQUAD_MAX := 3          # members per squadron
const SQUAD_WINDOW := 170     # steps for the next edge spawn to join a live squadron
const SQUAD_TTL := 900        # steps until a spent squadron disbands
# Pattern cycle is deterministic (no dice): squadron #1 pincers, #2 columns,
# #3 loose swarm, then wraps. Pincer members alternate above/below the player
# lane; columns share it; loose spreads across all three.
const PATTERNS := ["pincer", "column", "loose"]

# --- flanking -----------------------------------------------------------------
const LANE_SPREAD := 150.0    # px of vertical offset from the player's lane
const FLANK_HOME := 260.0     # inside this radius a flanker peels into pursuit

# --- focus fire (volley sync + lead aim) ---------------------------------------
const VOLLEY_WINDOW := 26.0   # steps: a shot snaps a squad mate's near-ready timer to 0
const VOLLEY_BEAT := 3        # steps after a shot while the snap stays armed
const LEAD_STEPS := 12.0      # aim lead for squadron shooters, in player-velocity steps
const LEAD_MAX := 150.0       # px cap on the lead offset

# --- hurt-and-back-off ----------------------------------------------------------
const RETREAT_AT := 0.4       # hp fraction (<=) that triggers the disengage
const RETREAT_STEPS := 84     # length of the back-off push (~1.4 s)
const RETREAT_CD := 300       # steps before the same enemy may disengage again
const RETREAT_PUSH := 1.5     # px/step of reverse thrust during the disengage

# Elite tiers ride the N2 promotion: tier 0 = vanilla, tier 1 = ambient elite
# (armored/champion/boss_elite/fallen), tier 2 = promoted mini-boss. Higher
# tiers get wider lanes, longer lead, harder push and a quicker recovery.
const TIER_LANE := 1.3
const TIER_LEAD := 1.5
const TIER_PUSH := 1.25
const TIER_RECOVER := 0.75    # fraction of RETREAT_STEPS (tier 1+ recovers sooner)

# --- eligibility tables (keyed by script filename; enemies share no base) ------
# Flankers ride their squadron lane until close, then peel into pursuit.
const FLANKERS := ["triangle_chaser.gd", "splinter.gd"]
# Archetypes allowed to disengage when hurt. Excluded: the tanks (bulwark,
# golem), wardens (halo, stella), station-holders (miner, bearer), strikers,
# splitters, decoys, spinner, mines, walls and bosses - their archetypes read
# as "committed"; making a bulwark run away would fight its own fantasy.
const RETREATERS := ["triangle_chaser.gd", "octa_dart.gd", "hex_skitter.gd",
		"zigzagger.gd", "orbiter.gd", "splinter.gd", "star_nova.gd", "sniper.gd"]
# Volley-sync shooters: sniper wisp (charge) and star nova (fire_timer).
const SHOOTERS := ["sniper.gd", "star_nova.gd"]
# Terrain never gets tactics.
const NO_TAC := ["wave_wall.gd"]

var tac := {}       # instance_id -> state dict
var squads := {}    # squad_id -> {"pattern", "members", "last_join", "joined"}
var squad_n := 0
var beat := 0       # volley-snap arm countdown (set on every enemy shot)
var step_i := 0     # fixed-step counter (squadron windows + TTL)


func reset() -> void:
	# start_game() calls this: no squadron or state ever leaks between runs.
	tac.clear()
	squads.clear()
	squad_n = 0
	beat = 0
	step_i = 0


static func script_of(e) -> String:
	var s = e.get_script()
	if s == null:
		return ""
	return str(s.resource_path.get_file())


func register(e) -> Dictionary:
	var sf := script_of(e)
	if sf == "" or NO_TAC.has(sf) or sf.begins_with("boss_"):
		return {}
	var ek := str(e.get("elite_kind")) if e.get("elite_kind") != null else ""
	var st := {
		"kind": sf,
		"squad": -1,
		"lane": 0.0,
		"hurt_t": 0,
		"retreat_cd": 0,
		# Retreat denominator: hp at registration time. Promotions/heals refresh
		# it in promoted()/post_step() so the threshold stays truthful.
		"maxhp": maxf(1.0, float(e.get("hp"))),
		"tier": 2 if e.get_meta("promoted", false) else (1 if (e.get("elite") == true or ek != "") else 0),
	}
	tac[e.get_instance_id()] = st
	return st


func _state(e) -> Dictionary:
	var st = tac.get(e.get_instance_id())
	if st == null:
		st = register(e)
	return st


# --- spawn-time integration ------------------------------------------------------

# Called from the _spawn_of tail for every enemy. Edge spawns (at.x < 0: the
# ambient drip and escorts) group into squadrons; explicitly placed set-piece
# spawns fly solo - their formation is the set piece script's job.
func assign(e, edge: bool) -> void:
	var st := _state(e)
	if st.is_empty():
		return
	if e.get("max_hp") != null:
		st.maxhp = maxf(float(st.maxhp), float(e.get("max_hp")))
	if edge:
		_join(e, st)


func _join(e, st: Dictionary) -> void:
	var target_id := -1
	for sid in squads:
		var sq: Dictionary = squads[sid]
		if sq.members.size() < SQUAD_MAX and step_i - int(sq.last_join) <= SQUAD_WINDOW:
			target_id = sid
			break
	if target_id < 0:
		squad_n += 1
		target_id = squad_n
		squads[target_id] = {"pattern": PATTERNS[(squad_n - 1) % PATTERNS.size()],
				"members": [], "last_join": step_i, "joined": step_i}
	var sq: Dictionary = squads[target_id]
	sq.members.append(e.get_instance_id())
	sq.last_join = step_i
	st.squad = target_id
	st.lane = _lane_for(str(sq.pattern), sq.members.size() - 1)


static func _lane_for(pattern: String, i: int) -> float:
	match pattern:
		"pincer":
			return -1.0 if i % 2 == 0 else 1.0   # alternate above/below the lane
		"loose":
			return [0.0, 1.0, -1.0][i % 3]        # spread across all three
		_:
			return 0.0                            # column: everyone shares the lane


# --- per-step ---------------------------------------------------------------------

# Called once per fixed step at the head of the enemy section: advances the
# windows, snaps near-ready volley timers after a shot, and prunes dead state.
func step() -> void:
	step_i += 1
	if beat > 0:
		beat -= 1
		_snap_volleys()
	var alive := {}
	for e in game.enemies:
		alive[e.get_instance_id()] = e
	for id in tac.keys():
		if not alive.has(id):
			tac.erase(id)
	for sid in squads.keys():
		var sq: Dictionary = squads[sid]
		var live := 0
		for m in sq.members.duplicate():
			if alive.has(m):
				live += 1
			else:
				sq.members.erase(m)
		if live == 0 or step_i - int(sq.joined) > SQUAD_TTL:
			squads.erase(sid)


func _snap_volleys() -> void:
	# A shot just landed: any OTHER shooter whose timer is already inside the
	# volley window snaps to ready, so a squadron's shots converge on one beat.
	# The shooter that fired is naturally outside the window (its timer just
	# reset), so no exclusion is needed.
	for e in game.enemies:
		if e.get("active") != true:
			continue
		var st = tac.get(e.get_instance_id())
		if st == null or not SHOOTERS.has(str(st.kind)):
			continue
		match str(st.kind):
			"sniper.gd":
				if str(e.state) == "aim" and int(e.charge) > 0 and int(e.charge) <= int(VOLLEY_WINDOW):
					e.charge = 0
			"star_nova.gd":
				if float(e.fire_timer) > 0.0 and float(e.fire_timer) <= VOLLEY_WINDOW:
					e.fire_timer = 0.0


# The aim point handed to a target-tracking enemy's update(): the raw player
# position by default; flankers ride their squadron lane until close; squadron
# shooters lead the target (focus fire).
func aim(e, p: Vector2) -> Vector2:
	var st := _state(e)
	if st.is_empty() or int(st.hurt_t) > 0:
		return p    # disengaging: no tactics steer it right now
	var sf := str(st.kind)
	if FLANKERS.has(sf):
		var sq: Dictionary = squads.get(int(st.squad), {})
		if not sq.is_empty() and float(st.lane) != 0.0:
			var spread := LANE_SPREAD * (TIER_LANE if int(st.tier) >= 1 else 1.0)
			var ly := clampf(p.y + float(st.lane) * spread, 60.0, Game.HEIGHT - 60.0)
			if e.position.distance_to(p) > FLANK_HOME:
				return Vector2(p.x, ly)
	if SHOOTERS.has(sf) and game.player != null:
		var sq2: Dictionary = squads.get(int(st.squad), {})
		if not sq2.is_empty() and sq2.members.size() >= 2:
			var lead := LEAD_STEPS * (TIER_LEAD if int(st.tier) >= 1 else 1.0)
			var lv: Vector2 = game.player.vel * lead
			if lv.length() > LEAD_MAX:
				lv = lv.normalized() * LEAD_MAX
			return p + lv
	return p


# Shooter scripts call this the instant a shot leaves the barrel: it arms the
# volley-snap window for the next few steps (see _snap_volleys).
func on_shot(_shooter) -> void:
	beat = VOLLEY_BEAT


# Called from the damage path when an enemy survives a hit: eligible
# archetypes below the hp threshold break off into a disengage.
func on_hurt(e) -> void:
	var st = tac.get(e.get_instance_id())
	if st == null or not RETREATERS.has(str(st.kind)):
		return
	if e.get("active") != true:
		return
	if float(e.hp) > float(st.maxhp) * RETREAT_AT:
		return
	if int(st.retreat_cd) > 0:
		return
	st.hurt_t = int(float(RETREAT_STEPS) * (TIER_RECOVER if int(st.tier) >= 1 else 1.0))
	st.retreat_cd = RETREAT_CD
	game.spawn_sparks(e.position, Color(1.0, 0.55, 0.3), 4)


# Post-update nudge pass (called for every enemy right after its own update()):
# the reverse thrust of a disengage + retreat-denominator refresh.
func post_step(e) -> void:
	var st := _state(e)
	if st.is_empty() or e.get("active") != true:
		return
	if int(st.hurt_t) > 0:
		st.hurt_t -= 1
		var push := RETREAT_PUSH * (TIER_PUSH if int(st.tier) >= 1 else 1.0)
		e.position.x = minf(e.position.x + push, Game.WIDTH + 60.0)
		return
	if int(st.retreat_cd) > 0:
		st.retreat_cd -= 1
	# A promotion heal (or any heal) raises the retreat denominator.
	if e.get("max_hp") != null and float(e.hp) > float(st.maxhp):
		st.maxhp = float(e.hp)


# N2 hook: a promoted elite steps up to tier 2 (wider lanes, longer lead,
# harder push, quicker recovery) and its heal raises the retreat denominator.
func promoted(e) -> void:
	var st := _state(e)
	if st.is_empty():
		return
	st.tier = 2
	if e.get("max_hp") != null:
		st.maxhp = maxf(float(st.maxhp), float(e.get("max_hp")))
	elif e.get("hp") != null:
		st.maxhp = float(e.hp)
