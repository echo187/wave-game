class_name Player
extends Node2D

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

var facing := 0.0
var vel := Vector2.ZERO
var spin_phase := 0.0
# N9: hull frame id (Game.SHIP_HULLS). Set from Meta BEFORE add_world - the
# 3-D proxy mesh bakes at registration (world3d._ship_mesh reads this).
var hull := "sierpinski"
var pilot := "ace"           # CHAR1: pilot trait carrier (set from Meta at run start)
var skill_cd := 0            # PILOT SKILL: cooldown frames, ticks down in update()
# --- AEGIS: the small always-on shield (pips, slow trickle recharge) ---
var shield_hp := 3
var shield_max := 3
var shield_recharge := 0
var shield_recharge_max := 300
# --- B11 (v7 T14): OVERSHIELD + LAST STAND ---
var overshield := 0            # soaks hits BEFORE shield pips; full-shield pickups convert
var overshield_max := 2
var overshield_decay := 0      # frames since last gain; bleeds 1 pt / OVERSHIELD_DECAY
const OVERSHIELD_DECAY := 360  # 6 s per point — a buffer, not a stockpile
var laststand_used := false    # LAST STAND mod: re-arms each wave (main.gd resets)

# B11: one damage step — overshield first, then a shield pip. False = lethal.
func shield_absorb() -> bool:
	if overshield > 0:
		overshield -= 1
		overshield_decay = 0
		shield_pulse_t = 1.0   # N10: the rig pulse-ripples on any take
		return true
	if shield_hp > 0:
		shield_hp -= 1
		shield_pulse_t = 1.0   # N10: ditto
		return true
	return false

# #8 (2026-12-16): true when every shield layer is empty - the hit that just
# landed was a true shield break (main plays the slow-mo beat for it).
func shield_is_broken() -> bool:
	return shield_hp <= 0 and overshield <= 0

# B11 (T14): LAST STAND — survive one lethal hit per wave at 1 shield pip.
func try_laststand() -> bool:
	if has_mod("laststand") and not laststand_used:
		laststand_used = true
		shield_hp = 1
		invuln = 90
		return true
	return false
# --- R1: DEFLECTOR — the powerful frontal shield, projected by HOLDING RMB ---
# Charges only; absorbs frontal hits (1/charge). Recharges slowly, and ONLY
# while not projected — encourages tap-blocking over holding through damage.
var proj_hp := 6.0   # FLOAT on purpose: the hold-drain subtracts fractions
                     # every frame; an int would truncate each tick and burn a
                     # whole pip per frame (the "instant empty" bug)
var proj_max := 6
var proj_recharge := 0
var proj_recharge_max := 300
var proj_drain := 0.45  # charges per second burned just for HOLDING the arc
                        # up (slow: full bar ≈ 13s of continuous projection) —
                        # mirrors the chrono drain so it's a resource, not a
                        # parked stance
# --- HULL PLATING ranks (stashed by Meta.recompute so drain can scale) ---
var hull_rank := 0.0
const PROJ_ARC := 1.309   # ±75° frontal cone (radians, each side of facing)
# --- #8: PERFECT PARRY (2026-12-14) — raising the arc opens a short flash
# window (PARRY_WINDOW frames ≈ 0.2 s on the fixed step). A hit landing inside
# it is a PERFECT deflect: no charge spent, and hostile shots are reflected at
# the nearest threat (main.gd reads parry_active() BEFORE try_deflect). Held
# arcs have no window — the skill is in the timing of the RAISE, which pairs
# with the tap-block economy R1 already encourages.
const PARRY_WINDOW := 12
var parry_age := 100000.0   # frames since the arc went up (huge = window shut)
var shield_was_up := false  # rising-edge detector feeding parry_age
var parry_flash := 0.0      # 1 -> 0 visual burst after a perfect parry (main sets)
# N10: shield hit pulse — set to 1.0 by ANY shield take (overshield, pip, or a
# deflector catch) and faded on the fixed step. The world3d rig spikes bubble
# scale + alpha and flashes the outline rings with it (the "pulse ripple on
# hit"); the 2-D shield ring brightens and snaps an expanding ripple arc.
var shield_pulse_t := 0.0
const SHIELD_PULSE_DECAY := 0.08   # ~12 fixed steps to fully fade
var weapon_level := 1
var invuln := 0
var invincible := 0
var speed_boost := 0
var stamina := 100.0
var stamina_max := 100.0
# B5 (T9): stamina rebalance. Hold-boost used to be nearly free: regen (+0.6/f)
# ran in the same tick as drain (1.05/f), netting only -0.45/f. Now drain
# scales with squared speed (cheap at low speed, expensive once boosted) and
# regen waits out a 0.5 s breather after the last boost frame.
const STAMINA_SPEED_REF := 16.0    # ~boost terminal velocity, px/step
const STAMINA_REGEN_DELAY := 30    # no-boost frames before regen resumes (0.5 s)
var stamina_idle := STAMINA_REGEN_DELAY   # frames since the last boost frame
# #9: per-step stamina regen once the breather has elapsed. Meta.recompute sets
# this from the RECOVERY meta rank (+25%/rank); default is the base rate.
const STAMINA_REGEN_BASE := 0.6
var stamina_regen := STAMINA_REGEN_BASE
const SHARD_PICKUP_RADIUS := 32.0   # #20: base shard collect radius (px)
var shard_pickup_mult := 1.0        # #20: LODESTONE meta rank scale
# --- THRUSTER JUMP (SPACE, 2026-12-14): tap for a brief air-hop. While
# airborne every enemy/contact hit-check in main skips the player (fire slips
# under the hull). Cooldown-gated, free, purely an added dodge layer ---
const AIR_TIME := 0.45      # seconds airborne per hop
const AIR_CD := 0.95        # cooldown, measured from hop start
# 2026-12-14 (user: "jump high enough to clear the wall"): WALL_H is 0.58
# world units; 75 px -> 0.75 lift puts the hull centre at 0.85, clearing the
# slab top with margin for the hull's half-height.
const HOP_PX := 75.0        # apex height in arena px (visual lift only)
var air_t := 0.0            # seconds of air left (>0 = airborne)
var air_cd := 0.0           # seconds until the next hop is allowed
var air_landed := false     # one-step flag for main's landing FX
# --- THRUSTER HOVER + SLAM (2026-12-14 part 2, user ask): SPACE chains —
# tap 1 hops, tap 2 ALWAYS ignites the thruster (sustained hover on a
# gauge), tap 3 (while hovering or easing down) ALWAYS slams. No timing
# windows: the sequence is fully deterministic. air_h is the one source of
# truth for visual height (hop arc, hover, cut and slam all feed it); the
# 2-D sim position still never moves.
const THRUST_MAX := 100.0    # gauge capacity (arbitrary units)
const THRUST_DRAIN := 55.0   # units/sec while hovering (~1.8 s of flight)
const THRUST_REGEN := 30.0   # units/sec refilled while grounded
const THRUST_MIN := 20.0     # gauge needed to ignite the thruster
const SLAM_SPEED := 620.0    # px/s slam descent
const SLAM_R := 150.0        # landing shockwave radius (main reads this)
const CUT_SPEED := 220.0     # px/s gentle descent when the gauge runs dry
# #35 (ROADMAP S2): air-control tuning pass. While the hull is off the deck
# (hop arc, hover, cut or slam) horizontal input accelerates a little harder
# and the drift keeps a little more speed, so the ship can steer mid-air
# without changing grounded movement at all. Deterministic constants.
const AIR_CONTROL_MULT := 1.25
const GROUND_DRAG := 0.90
const AIR_CONTROL_DRAG := 0.92
# #35 (ROADMAP S2): plume FX region tint. main syncs it on region change;
# default is the cool cyan engine colour.
var plume_tint := Color(0.4, 0.85, 1.0)
# #35 (ROADMAP S2): fuel-saver mastery (per run, parallel to weapon mastery):
# hovering earns xp; rank 1/2 cut the hover drain to 88% / 76%.
const THRUST_MASTERY_XP := [0, 120, 300]
const THRUST_SAVER_MULT := [1.0, 0.88, 0.76]
const THRUST_MASTERY_MAX_RANK := 2
const THRUST_XP_EVERY_FRAMES := 6
var thrust_mastery_xp := 0
var _thrust_xp_tick := 0
var thrust_gauge := THRUST_MAX
var thrusting := false       # hovering: height pinned at HOP_PX, gauge burning
var cutting := false         # gauge ran out: easing back down
var slam_falling := false    # slam dive in progress
var air_h := 0.0             # current visual lift in px (entity_visual reads this)
var hop_age := 0.0           # seconds since takeoff (FX bookkeeping)
var slam_landed := false     # one-step flag: main applies the impact + damage
# --- #6 (2026-12-16): input buffering + coyote-time polish -------------------
# BUFFER: a thruster press that cannot act yet (hop cooldown still running,
#   gauge too low mid-air) is remembered for BUFFER_FRAMES fixed steps and
#   fires as soon as the action becomes legal. main re-tries it each step via
#   take_buffered_thrust(). COYOTE: the SLAM stays legal for COYOTE_FRAMES
#   after the hull touches down, so a press a hair late still dives.
const BUFFER_FRAMES := 9      # 0.15 s at the 1/60 fixed step
const COYOTE_FRAMES := 6      # 0.10 s grace after touchdown
var thrust_buf := 0           # frames left on a buffered press (0 = none)
var coyote_t := 0             # frames left on the post-touchdown coyote window
# thrust_press() return codes (main routes FX from these)
const TEV_NONE := 0
const TEV_HOP := 1
const TEV_THRUST := 2
const TEV_SLAM := 3
var xp := 0
var level := 1
var xp_to_next := 60
var trail_tick := 0
var ghosts: Array = []
# R6: PHASE SHIFT — charges banked from violet P drops; activating one
# (default Q) summons phantom duplicates that soak enemy fire for PHASE_DUR.
var phase_charges := 0
var phase_max := 3
var phase_timer := 0.0      # fixed-step ticks remaining while phasing
var graze_meter := 0.0      # #11: near-miss points toward the next phase charge
const PHASE_DUR := 240.0    # 4 s on the 1/60 step

# G3.2: 3-D proxy lifecycle (same self-registration pattern as octa_dart)
func _ready() -> void:
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "ship", 60.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)
var charging := false
var charge := 0.0
var fx_tick := 0  # R6.5: wind-up FX cadence counter (motes + full-charge pulse)
var mouse_aim := false         # set by main while the cursor is the aiming source
var aim_point := Vector2.ZERO  # world-space point the ship faces while mouse_aim
var damage_mult := 1.0   # set from Meta upgrades at run start
var run_buffs := {}      # #12: level-up buff picks (id -> stacks), per-run
var weapon_mastery := {}  # #7: weapon key ("blaster" / boss wid) -> mastery xp this run
var revives_left := 0    # set from Meta upgrades at run start
var weapon_powerup := 0  # W-pickup count (feeds Meta.recompute so tiers aren't clobbered)
var equipped_weapon := ""  # set from Meta at run start (apply_to_player) AND pushed live on every menu equip (R5a)
# --- time dilation (chrono) ---
var chrono := 0.0
var chrono_max := 180.0      # R2/D2: 1.8x the old 100 pool
var chrono_recharge := 16.0  # per second (real time) — scaled with the pool so a full bar still refills in ~11s
var chrono_drain := 20.0     # per second (real time) — R2/D2: full bar ≈ 9s
var chrono_boost := 1.0      # movement boost while slow-mo active (set by main)
var is_boosting := false     # SHIFT sprint active + moving (drives atmosphere warp streaks)
var move_dir := Vector2.ZERO  # #6: normalized 8-way move input this step (dash aim indicator)

# Equipment: 3 loadout slots + the mods you've unlocked by leveling.
# #13: a rare MOD CORE drop unlocks a 4th slot for the rest of the run.
var loadout: Array = ["", "", ""]
var extra_slot := false
var unlocked: Array = []

func equip_slots() -> int:
	return 4 if extra_slot else 3

# #13: 4th-slot unlock from a MOD CORE drop. Returns false if already active.
func unlock_extra_slot() -> bool:
	if extra_slot:
		return false
	extra_slot = true
	while loadout.size() < 4:
		loadout.append("")
	return true

# P1 play area (2026-12-13 #3): a TRAPEZOID traced from the user's red arrows
# on a 1080p capture - half-width ~1140 arena px at the top row, ~744 at the
# bottom row, y from 180 (deck far edge 144 + 36) to 750 (arrow bottom, still
# on the 784 deck). x bounds lerp between those half-widths so the ship tracks
# the drawn trapezoid. (Was the 1280x720 rectangle Rect2(40,40,1200,640); then
# the wide trapezoid of 2026-12-13 #1/#2; before that 920x720, fixed 12-10.)
# Tunables live in Game (game_constants.gd: PLAY_TOP / PLAY_BOTTOM /
# PLAY_HW_TOP / PLAY_HW_BOT) so world3d's deck extensions stay in sync.

func _clamp_play(p: Vector2) -> Vector2:
	var t := clampf((p.y - Game.PLAY_TOP) / (Game.PLAY_BOTTOM - Game.PLAY_TOP), 0.0, 1.0)
	var hw := lerpf(Game.PLAY_HW_TOP, Game.PLAY_HW_BOT, t)
	return Vector2(clampf(p.x, Game.CENTER.x - hw, Game.CENTER.x + hw),
			clampf(p.y, Game.PLAY_TOP, Game.PLAY_BOTTOM))

func ship_color() -> Color:
	var col := Color(0.0, 1.0, 1.0)
	if weapon_level == 2:
		col = Color(1.0, 0.392, 1.0)
	elif weapon_level >= 3:
		col = Color(1.0, 1.0, 0.0)
	return col

func has_mod(id: String) -> bool:
	return loadout.has(id)

# B5: boost drain per step at a given speed. 0.5x base at a standstill (burst
# out cheap), 1.0x base at STAMINA_SPEED_REF, capped at 1.625x beyond ~1.5x
# ref so chrono/speed-boost/runner stacks can't explode the cost.
func stamina_drain(speed: float) -> float:
	var base := 0.7 if has_mod("afterburner") else 1.05
	if has_mod("runner"):
		base *= 1.5
	var sp := speed / STAMINA_SPEED_REF
	return base * (0.5 + 0.5 * minf(sp * sp, 2.25))

# --- R1: deflector API -------------------------------------------------------
func deflector_up() -> bool:
	return proj_hp > 0 and Controls.pressed("shield")

# #8: is the raise-flash window open right now? main checks this before
# calling try_deflect so a perfect parry can skip the charge spend.
func parry_active() -> bool:
	return deflector_up() and parry_age < PARRY_WINDOW

# --- R6: phase-shift API -----------------------------------------------------
# Where the two phantom duplicates hover while phase shift is active: flanking
# the hull on the perpendicular, a touch behind, with a slow counter-wobble.
func phantom_positions() -> Array:
	if phase_timer <= 0.0:
		return []
	var ndir := Vector2.from_angle(facing)
	var perp := ndir.orthogonal()
	var tt := float(Time.get_ticks_msec()) * 0.001
	var back := -ndir * 10.0
	var wob := perp * (sin(tt * 3.0) * 5.0)
	return [position + back + perp * 36.0 + wob, position + back - perp * 36.0 - wob]

# #11: graze phase meter. Each near-miss adds points; GRAZE_NEED points bank
# one phase charge (capped at phase_max; at cap the meter holds full). Returns
# true when a charge was banked.
func add_graze(amount: float = 1.0) -> bool:
	if amount <= 0.0:
		return false
	graze_meter += amount
	if graze_meter < float(Game.GRAZE_NEED):
		return false
	if phase_charges >= phase_max:
		graze_meter = float(Game.GRAZE_NEED)
		return false
	phase_charges += 1
	graze_meter -= float(Game.GRAZE_NEED)
	return true

# #11: PHANTOM AIM buff — stack count, volley damage bonus and fire interval.
func phantom_aim_stacks() -> int:
	return int(run_buffs.get("phantom_aim", 0))

func phantom_dmg_bonus() -> float:
	return Game.PHANTOM_AIM_DMG_BONUS * float(phantom_aim_stacks())

func phantom_fire_interval() -> int:
	return maxi(Game.PHANTOM_AIM_CD_MIN, Game.PHANTOM_FIRE_EVERY - Game.PHANTOM_AIM_CD_STEP * phantom_aim_stacks())

# Is a hit coming from inside the projected frontal cone?
func is_frontal(from_pos: Vector2) -> bool:
	var to: Vector2 = from_pos - position
	if to.length_squared() < 1.0:
		return true   # point-blank from any side counts as frontal
	return Vector2.from_angle(facing).dot(to.normalized()) >= cos(PROJ_ARC)

# Consumes one charge iff the deflector is projected AND the hit is frontal.
# Returns false for rear/side hits (those fall through to the AEGIS) and for
# an empty/unprojected deflector.
# #8: `perfect` (the raise-flash window was open) makes the catch FREE — no
# charge, no recharge lockout. The reward for the timing is the reflection
# itself (main.gd), not a cheaper absorb.
func try_deflect(from_pos: Vector2, perfect: bool = false) -> bool:
	if not deflector_up() or not is_frontal(from_pos):
		return false
	if not perfect:
		proj_hp -= 1
		proj_recharge = 0
	shield_pulse_t = 1.0   # N10: a deflector catch pulse-ripples the rig too
	return true

# --- T1: loadout-driven stat multipliers (single source of truth for mods) ---
# Damage: glass/scholar are static; berserk is conditional (shield <= 1).
# Stacks multiplicatively so glass+berserk = 2.25.
func dmg_mult() -> float:
	var m := 1.0
	if has_mod("glass"):
		m *= 1.5
	if has_mod("scholar"):
		m *= 0.85
	if has_mod("berserk") and shield_hp <= 1:
		m *= 1.5
	m *= pow(1.15, float(int(run_buffs.get("power", 0))))   # #12 POWER buff
	if Game.synergy_active(loadout, "overcharge"):          # #13 OFFENSE + UTILITY
		m *= Game.SYNERGY_DMG_MULT
	m *= adrenaline_mult()                                   # #14 last-life aura
	m *= hull_dmg_mult()                                     # N9 v2: hull damage trait
	m *= pilot_dmg_mult()                                    # CHAR1: pilot trait
	return m

# Speed: heavy trades speed for shield; runner trades stamina for speed.
func speed_mult() -> float:
	var m := 1.0
	if has_mod("heavy"):
		m *= 0.8
	if has_mod("runner"):
		m *= 1.2
	m *= pow(1.10, float(int(run_buffs.get("swift", 0))))    # #12 SWIFT buff
	m *= hull_speed_mult()                                   # N9 v2: hull speed trait
	m *= pilot_speed_mult()                                  # CHAR1: pilot trait
	return m

# --- #6 (2026-12-16): 8-way dash aim indicator (visual only) ------------------
# While the boost is live, 8 ticks ring the hull and the octant the move keys
# point at is lit amber with an arrowhead - the direction a dash/boost carries
# the ship. Pure presentation: reads move_dir/is_boosting, changes no sim state.
const OCTANTS := 8

# Compass octant 0..7 for a direction (0 = +x, then clockwise on screen where
# +y is down); -1 for a zero vector. Diagonals snap to 1/3/5/7.
static func octant_index(dir: Vector2) -> int:
	if dir.length_squared() < 0.000001:
		return -1
	var a := fposmod(dir.angle(), TAU)
	return int(round(a / (TAU / float(OCTANTS)))) % OCTANTS

func dash_indicator() -> Dictionary:
	var idx := octant_index(move_dir)
	if not is_boosting or idx < 0:
		return {"on": false, "index": -1, "dir": Vector2.ZERO}
	var a := float(idx) * TAU / float(OCTANTS)
	return {"on": true, "index": idx, "dir": Vector2(cos(a), sin(a))}

func _draw_dash_indicator(off: Vector2, t: float) -> void:
	var ind := dash_indicator()
	if not ind["on"]:
		return
	var active: int = int(ind["index"])
	for i in OCTANTS:
		var a := float(i) * TAU / float(OCTANTS)
		var dir := Vector2(cos(a), sin(a))
		if i == active:
			var col := Color(1.0, 0.85, 0.35, 0.80 + 0.20 * sin(t * 14.0))
			draw_line(off + dir * 66.0, off + dir * 82.0, col, 5.0)
			var perp := dir.orthogonal()
			var tip := off + dir * 98.0
			draw_colored_polygon(PackedVector2Array([
				tip,
				tip - dir * 11.0 + perp * 6.5,
				tip - dir * 11.0 - perp * 6.5,
			]), col)
			draw_arc(off, 62.0, a - PI / float(OCTANTS), a + PI / float(OCTANTS), 10, Color(1.0, 0.85, 0.35, 0.35), 2.0)
		else:
			draw_line(off + dir * 66.0, off + dir * 74.0, Color(0.45, 0.65, 0.85, 0.35), 2.0)

# #14: last-life adrenaline aura — on while main reports the last life.
func adrenaline_aura_on() -> bool:
	return game != null and game.has_method("adrenaline_active") and game.adrenaline_active()

func adrenaline_mult() -> float:
	return Game.ADRENALINE_DMG_MULT if adrenaline_aura_on() else 1.0

# Scavenger: economy over immediate power. #13: RESONANCE (2+ ECONOMY) adds.
func essence_mult() -> float:
	var m := 1.5 if has_mod("scavenger") else 1.0
	if Game.synergy_active(loadout, "resonance"):
		m *= Game.SYNERGY_ESSENCE_MULT
	return m

func drop_mult() -> float:
	return 0.6 if has_mod("scavenger") else 1.0

# #20: shard pickup radius after the LODESTONE meta rank.
func shard_collect_radius() -> float:
	return SHARD_PICKUP_RADIUS * shard_pickup_mult

# --- #35 (ROADMAP S2): plume tint + thruster fuel-saver mastery ---------------
func set_plume_tint(col: Color) -> void:
	plume_tint = col

# Pull the active region's cool palette into the plume. Safe with no game/bg.
func sync_plume_tint() -> void:
	if game != null and game.get("bg") != null and game.bg.has_method("region_color"):
		var idx: int = int(game.bg.region_idx)
		if game.bg.REGIONS.size() > 0:
			plume_tint = game.bg.REGIONS[clampi(idx, 0, game.bg.REGIONS.size() - 1)]["col_b"]

func thrust_mastery_rank() -> int:
	var r := 0
	for i in THRUST_MASTERY_XP.size():
		if thrust_mastery_xp >= int(THRUST_MASTERY_XP[i]):
			r = i
	return mini(r, THRUST_MASTERY_MAX_RANK)

# Award hover xp; true when the rank went up.
func add_thrust_mastery(xp: int) -> bool:
	if xp <= 0:
		return false
	var before := thrust_mastery_rank()
	thrust_mastery_xp += xp
	return thrust_mastery_rank() > before

# Hover drain scale by fuel-saver rank (1.0 / 0.88 / 0.76).
func thrust_drain_mult() -> float:
	return float(THRUST_SAVER_MULT[thrust_mastery_rank()])

# --- N9 v2 (ROADMAP 3b): per-hull stats / traits ----------------------------
# Values live in Game.SHIP_HULLS[row]["traits"]; unknown ids read the default
# sierpinski block (all neutral), so a junk hull can never skew the sim.
func hull_speed_mult() -> float:
	return maxf(0.1, Game.hull_trait(hull, "speed_mult", 1.0))

func hull_dmg_mult() -> float:
	return maxf(0.1, Game.hull_trait(hull, "dmg_mult", 1.0))

# CHAR1: pilot traits stack with the hull frame at run start.
func pilot_dmg_mult() -> float:
	return maxf(0.1, Game.pilot_trait(pilot, "dmg_mult", 1.0))

func pilot_speed_mult() -> float:
	return maxf(0.1, Game.pilot_trait(pilot, "speed_mult", 1.0))

func pilot_shield_bonus() -> int:
	return int(round(Game.pilot_trait(pilot, "shield_bonus", 0.0)))

# PILOT SKILL: the signature move is off cooldown?
func skill_ready() -> bool:
	return skill_cd <= 0

func hull_thrust_drain_mult() -> float:
	return clampf(Game.hull_trait(hull, "thrust_drain_mult", 1.0), 0.2, 3.0)

func hull_shield_bonus() -> int:
	# CHAR1: the meta recompute reads this one call - pilot pips ride along
	return int(round(Game.hull_trait(hull, "shield_bonus", 0.0))) + pilot_shield_bonus()

# Mid-run hull swap: validates the id and updates `hull` only. Returns true
# when the hull actually changed (false for junk or the current hull); main
# owns the proxy rebuild + stat recompute and the HUD toast.
func apply_hull_swap(id: String) -> bool:
	if not Game.hull_valid(id):
		return false
	if hull == id:
		return false
	hull = id
	return true

# #35: air-control helpers (1.0 on the deck, tuned values while airborne).
func air_control_mult() -> float:
	return AIR_CONTROL_MULT if (airborne() or slam_falling) else 1.0

func air_drag() -> float:
	return AIR_CONTROL_DRAG if (airborne() or slam_falling) else GROUND_DRAG

# --- #7 (2026-12-16): weapon mastery xp (per run) -----------------------------
func mastery_xp(wid: String) -> int:
	return int(weapon_mastery.get(wid, 0))

# Rank 0..3 from the cumulative xp thresholds in Game.MASTERY_XP.
func mastery_rank(wid: String) -> int:
	var xp := mastery_xp(wid)
	var r := 0
	for i in Game.MASTERY_XP.size():
		if xp >= int(Game.MASTERY_XP[i]):
			r = i
	return mini(r, Game.MASTERY_MAX_RANK)

# Award xp to one weapon track; true when the rank went up.
func add_weapon_mastery(wid: String, xp: int) -> bool:
	if not Game.mastery_valid(wid) or xp <= 0:
		return false
	var before := mastery_rank(wid)
	weapon_mastery[wid] = mini(mastery_xp(wid) + xp, Game.MASTERY_XP_CAP)
	return mastery_rank(wid) > before

# Damage multiplier from that weapon's mastery rank (+8% per rank).
func mastery_mult(wid: String) -> float:
	return 1.0 + Game.MASTERY_DMG_PER_RANK * float(mastery_rank(wid))

# --- #7 (2026-12-16): alt-fire variant mods (level-up run buffs) --------------
# burst: every BURST_EVERY-th primary tap fires a fan of (3 + stacks) bolts.
# charge_mod: +25% charge speed per stack for the primary AND secondary charge.
const BURST_EVERY := 3
const BURST_SPREAD := 0.14
var burst_tap := 0   # primary taps counted toward the next burst

func burst_stacks() -> int:
	return int(run_buffs.get("burst", 0))

func charge_stacks() -> int:
	return int(run_buffs.get("charge_mod", 0))

func burst_bolts() -> int:
	return 3 + burst_stacks()

# Count one primary tap; true when this tap is the burst fan.
func roll_burst_tap() -> bool:
	if burst_stacks() <= 0:
		burst_tap = 0
		return false
	burst_tap += 1
	return burst_tap % BURST_EVERY == 0

func charge_speed_mult() -> float:
	return 1.0 + 0.25 * float(charge_stacks())

# #10: afterimage ghosts fade slower during chrono bullet-time (time trails).
func ghost_decay() -> float:
	return 0.05 if game != null and bool(game.get("chrono_active")) else 0.10

func _process(_delta: float) -> void:
	is_boosting = Controls.pressed("boost") and stamina > 1.0 and vel.length() > 3.0
	# afterimage ghosts while moving
	if vel.length() > 5.0:
		ghosts.append({"pos": position, "facing": facing, "a": 1.0})
	var gd := ghost_decay()
	for g in ghosts:
		g["a"] -= gd
	ghosts = ghosts.filter(func(g): return float(g["a"]) > 0.0)
	if ghosts.size() > 10:
		ghosts = ghosts.slice(ghosts.size() - 10)
	if vel.length() > 3.0:
		trail_tick += 1
		if trail_tick % 2 == 0:
			var g = game
			if g and g.has_method("spawn_trail"):
				var dir := Vector2.from_angle(facing)
				var c := ship_color()
				if is_boosting:
					c = c.lerp(Color.WHITE, 0.5)
				g.spawn_trail(position - dir * 26.0, c, 2.4 if is_boosting else 1.6)
	queue_redraw()

func update() -> void:
	var boosted := false   # B5: did this step burn stamina? (idle-counter gate)
	if invuln > 0:
		invuln -= 1
	if skill_cd > 0:            # PILOT SKILL: fixed-step countdown
		skill_cd -= 1
	if invincible > 0:
		invincible -= 1
	if phase_timer > 0.0:
		phase_timer -= 1.0
		if phase_timer < 0.0:
			phase_timer = 0.0
	if air_cd > 0.0:
		air_cd -= 1.0 / 60.0   # update() runs on the fixed 1/60 step
		if air_cd < 0.0:
			air_cd = 0.0
	# --- thruster state machine (hop arc | hover | cut | slam) ---
	if thrusting:
		air_t = AIR_TIME          # hover pins the hop window open
		hop_age += 1.0 / 60.0
		thrust_gauge -= THRUST_DRAIN * thrust_drain_mult() * hull_thrust_drain_mult() / 60.0
		# #35 fuel-saver mastery: hovering earns xp (1 per 6 fixed frames)
		_thrust_xp_tick += 1
		if _thrust_xp_tick % THRUST_XP_EVERY_FRAMES == 0:
			add_thrust_mastery(1)
		air_h = minf(air_h + 260.0 / 60.0, HOP_PX)
		if thrust_gauge <= 0.0:
			thrust_gauge = 0.0
			thrusting = false
			cutting = true        # fuel dry: ease back down
			air_t = 0.0
			air_cd = AIR_CD
	elif slam_falling:
		hop_age += 1.0 / 60.0
		air_h -= SLAM_SPEED / 60.0
		if air_h <= 0.0:
			air_h = 0.0
			slam_falling = false
			slam_landed = true
	elif cutting:
		air_h -= CUT_SPEED / 60.0
		if air_h <= 0.0:
			air_h = 0.0
			cutting = false
			air_landed = true
			coyote_t = COYOTE_FRAMES   # #6: coyote window opens on touchdown
	elif air_t > 0.0:
		air_t -= 1.0 / 60.0
		hop_age += 1.0 / 60.0
		air_h = jump_height(air_t)
		if air_t <= 0.0:
			air_t = 0.0
			air_h = 0.0
			air_landed = true
			coyote_t = COYOTE_FRAMES   # #6: ditto on a hop landing
	# #6: input buffer countdown + coyote-window decay (fixed step)
	if thrust_buf > 0:
		thrust_buf -= 1
	if air_h <= 0.0 and not slam_falling and coyote_t > 0:
		coyote_t -= 1
	# gauge refills whenever the hull is on the deck
	if not thrusting and not slam_falling and air_h <= 0.0:
		thrust_gauge = minf(THRUST_MAX, thrust_gauge + THRUST_REGEN / 60.0)
	if speed_boost > 0:
		speed_boost -= 1
	# B11: overshield bleeds one point per 6 s without a refresh
	if overshield > 0:
		overshield_decay += 1
		if overshield_decay >= OVERSHIELD_DECAY:
			overshield -= 1
			overshield_decay = 0
	# --- shield recharge: regrow one point (Aegis makes it faster) ---
	shield_recharge_max = 140 if has_mod("aegis") else 240
	var recharge_time := shield_recharge_max
	if shield_hp < shield_max:
		shield_recharge += 1
		if shield_recharge >= recharge_time:
			shield_recharge = 0
			shield_hp += 1
	else:
		shield_recharge = 0
	# --- R1: deflector drain — holding the arc up burns charges (continuous,
	# so it runs on the fixed step in main.gd, not this per-frame update) ---
	# --- R1: deflector recharge — slower than the aegis, and ONLY while
	# released (Aegis mod speeds it up, same as the aegis) ---
	proj_recharge_max = 200 if has_mod("aegis") else 300
	if proj_hp < proj_max and not Controls.pressed("shield"):
		proj_recharge += 1
		if proj_recharge >= proj_recharge_max:
			proj_recharge = 0
			proj_hp += 1
		# one pip per step once flowing: the headless harness runs frames at
		# ~10fps, so a 5s-per-pip trickle would otherwise take ~50 frames
		# (real 60fps play crosses the threshold every ~6 frames and is unaffected)
		if proj_recharge < proj_recharge_max:
			proj_recharge = proj_recharge_max - 1
	else:
		proj_recharge = 0
	# --- #8: parry window — frame-counted on the fixed step (deterministic
	# headless). The window opens on the RAISE edge only and shuts PARRY_WINDOW
	# frames later; parry_flash is the post-parry visual burst (main sets 1.0).
	var up_now := deflector_up()
	if up_now and not shield_was_up:
		parry_age = 0.0
	elif up_now:
		parry_age = minf(parry_age + 1.0, 100000.0)
	else:
		parry_age = 100000.0
	shield_was_up = up_now
	parry_flash = maxf(parry_flash - 0.1, 0.0)
	shield_pulse_t = maxf(shield_pulse_t - SHIELD_PULSE_DECAY, 0.0)   # N10
	# --- stamina regen (B5: gated on a 0.5 s breather — see stamina_idle) ---
	if stamina < stamina_max and stamina_idle >= STAMINA_REGEN_DELAY:
		stamina = minf(stamina_max, stamina + stamina_regen)

	# --- charge shot (Mega Man style): hold SPACE to charge, release to fire ---
	if charging:
		var was_full := charge >= 1.0
		charge = minf(1.0, charge + (1.0 / 54.0) * charge_speed_mult())   # #7 CHARGE MOD
		if charge >= 1.0 and not was_full:
			var g = game
			if g and g.has_method("play_sound"):
				g.play_sound("charge_ready")
		# R6.5: wind-up FX — motes converge on the nose and whiten as the charge
		# builds; once full, a pulse ring pings at the orb's flicker cadence.
		# Presentation only: gameplay numbers untouched.
		fx_tick += 1
		var g2 = game
		if g2 and g2.has_method("spawn_converge"):
			var nose_pt: Vector2 = position + Vector2.from_angle(facing) * 26.0
			# D2 F8: fewer, smaller motes (was 6 every 4 ticks) so the wind-up
			# reads as a clean inward shimmer, not a stack of pink quads
			if charge > 0.12 and fx_tick % 8 == 0:
				var cc := ship_color().lerp(Color.WHITE, 0.25 + 0.45 * charge)
				g2.spawn_converge(nose_pt, cc, 3, 18.0 + 10.0 * charge, 2.8)
				# faint floor-light hum grows with the charge — the arena itself
				# starts to feel the build-up, not just the ship
				if charge > 0.4 and fx_tick % 8 == 0 and g2.world3d:
					g2.world3d.flash_light(nose_pt, cc, 0.10 * charge, 0.3, 0.8)
			if charge >= 1.0 and fx_tick % 14 == 0:
				g2.spawn_ring(nose_pt, Color(1.0, 1.0, 1.0), 7.0)

	# --- direct 2D movement (scroller) ---
	var acc := 0.85
	var input_dir := Vector2.ZERO
	if Controls.pressed("move_left"):
		input_dir.x -= 1.0
	if Controls.pressed("move_right"):
		input_dir.x += 1.0
	if Controls.pressed("move_up"):
		input_dir.y -= 1.0
	if Controls.pressed("move_down"):
		input_dir.y += 1.0
	# #6: record the 8-way move direction (drives the dash aim indicator)
	move_dir = input_dir.normalized() if input_dir != Vector2.ZERO else Vector2.ZERO
	if input_dir != Vector2.ZERO:
		input_dir = input_dir.normalized()
		var boosting := Controls.pressed("boost") and stamina > 1.0
		var base := 1.0 + 0.5 * (1.0 if speed_boost > 0 else 0.0)
		var power := acc * base * (2.3 if boosting else 1.0) * chrono_boost * Game.total_mult("player_speed") * speed_mult() * air_control_mult()
		if boosting:
			stamina = maxf(0.0, stamina - stamina_drain(vel.length()))
			boosted = true
		vel += input_dir * power
	if mouse_aim:
		facing = lerp_angle(facing, (aim_point - position).angle(), 0.28)
	elif input_dir != Vector2.ZERO:
		facing = lerp_angle(facing, input_dir.angle(), 0.28)
	position += vel
	vel *= air_drag()
	var pre_clamp := position
	position = _clamp_play(position)
	# hybrid play-bounds wall: flare the edge we bumped (0 top, 1 bottom, 2 left,
	# 3 right) so the invisible clamp reads as a surface; retriggering while
	# pushing into it keeps the flare hot, it cools ~0.8 s after release
	if position != pre_clamp and game != null and game.world3d != null:
		if position.y != pre_clamp.y:
			game.world3d.border_hit(0 if position.y < pre_clamp.y else 1)
		if position.x != pre_clamp.x:
			game.world3d.border_hit(2 if position.x < Game.CENTER.x else 3)
	# pyramid spin: base rate + extra while thrusting / boosting, eases back when coasting
	var boost_now := Controls.pressed("boost") and stamina > 1.0
	var spin_rate := 1.8 + minf(vel.length() * 0.40, 5.0) + (3.0 if boost_now else 0.0)
	spin_phase += spin_rate * (1.0 / 60.0)  # update() runs on main.gd's fixed STEP (1/60)
	# B5: idle counter drives the regen gate (reset on any boosting step)
	stamina_idle = 0 if boosted else stamina_idle + 1

func add_xp(n: int) -> void:
	xp += int(n * (1.5 if has_mod("scholar") else 1.0))
	while xp >= xp_to_next:
		xp -= xp_to_next
		level_up()

func level_up() -> void:
	level += 1
	xp_to_next = int(xp_to_next * 1.35)
	# purchased gear + natural growth now scale with level (see Meta.recompute)
	Meta.recompute(self)
	shield_hp = shield_max  # level-up reward: full shield
	proj_hp = proj_max      # R1: and a full deflector
	# unlock any mod whose unlock level is this one (data-driven: Game.MOD_UNLOCK)
	for id in Game.MOD_UNLOCK:
		if int(Game.MOD_UNLOCK[id]) == level and not unlocked.has(id):
			unlocked.append(id)
	# S10: the level-completion transition flourish (sigil bloom at the ship,
	# HUD ring pulse, level-up sfx). Presentation hook only - everything above
	# is the whole gameplay effect; main.on_level_up never touches sim state.
	if game and game.has_method("on_level_up"):
		game.on_level_up(level)

func _draw() -> void:
	if invuln > 0 and (int(Time.get_ticks_msec() / 90) % 2 == 0):
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var col := ship_color()
	# invincibility shimmer
	if invincible > 0:
		col = col.lerp(Color.WHITE, 0.35 + 0.3 * sin(t * 12.0))
	# subtle idle bob (render-only, keeps collision honest)
	var off := Vector2(0.0, sin(t * 2.2) * 2.5)
	# slow spin about the ship's own long axis (the apex stays locked to facing)
	var spin := spin_phase
	# chroma: base hue cycles over time; each face is offset from it
	var hue := fposmod(t * 0.12, 1.0)
	var sat := 0.85
	var val := 0.82
	# afterimage ghosts (faint Sierpinski pyramids, drawn behind the ship)
	for g in ghosts:
		var rel: Vector2 = Vector2(g["pos"]) - position
		var ga: float = float(g["a"])
		Fx3d.sierp(self, rel, 16.0, spin, float(g["facing"]), hue, sat, val, 1.2, 0.0, 0.15 * ga, 0.25, 1)
	# R6: phase-shift phantoms — violet duplicates that soak enemy fire.
	# Fade in over 18 ticks, out over the last 26; flicker keeps them readable.
	if phase_timer > 0.0:
		var penv := clampf(minf((PHASE_DUR - phase_timer) / 18.0, phase_timer / 26.0), 0.0, 1.0)
		for pp in phantom_positions():
			var prel: Vector2 = pp - position
			var fl := 0.30 + 0.12 * sin(Time.get_ticks_msec() * 0.03 + prel.x * 0.2)
			Fx3d.sierp(self, prel, 21.0, spin * 1.7, facing, 0.78, 0.72, 1.0, 1.2, 0.0, fl * penv, 0.25, 1)
	# translucent 3D bubble shield (brighter the fuller the shield is)
	var shield_pulse := float(shield_hp) / float(maxi(1, shield_max)) * 0.6
	Fx3d.bubble(self, off, 46.0, hue, sat, val, t * 0.4, shield_pulse)
	# #14: last-life adrenaline aura — pulsing red-orange ring around the hull
	if adrenaline_aura_on():
		var ac: Color = Game.ADRENALINE_COLOR
		var ap := 0.55 + 0.35 * sin(t * 7.0)
		ac.a = 0.55 * ap + 0.2
		draw_arc(off, 40.0 + 3.0 * sin(t * 5.0), 0.0, TAU, 32, ac, 2.5)
		var ag := ac
		ag.a = 0.30 * ap
		draw_arc(off, 46.0 + 2.0 * sin(t * 5.0 + 1.2), 0.0, TAU, 32, ag, 5.0)
	# #21: support powerups — static field ring + orbiting drone
	if game != null and game.has_method("field_active") and game.field_active():
		var fc: Color = Game.FIELD_COLOR
		var fp := 0.6 + 0.4 * sin(t * 9.0)
		fc.a = 0.35 + 0.25 * fp
		draw_arc(off, Game.FIELD_RADIUS, 0.0, TAU, 48, fc, 2.5)
		var fi := fc
		fi.a = 0.16 + 0.10 * fp
		draw_arc(off, Game.FIELD_RADIUS - 10.0, 0.0, TAU, 40, fi, 1.5)
	if game != null and game.has_method("drone_active") and game.drone_active():
		var dc: Color = Game.ORBITAL_DRONE_COLOR
		var dp: Vector2 = game.orbital_drone_pos() - position
		draw_circle(dp, 9.0 + 1.5 * sin(t * 8.0), Color(dc.r, dc.g, dc.b, 0.25))
		draw_arc(dp, 7.0, 0.0, TAU, 16, dc, 2.0)
		draw_circle(dp, 3.0, Color(1.0, 1.0, 1.0, 0.9))
	# G3.2: the ship body is a real 3-D proxy now; the 2-D Sierpinski draw is
	# retired (ghosts/bubble/shield/cockpit stay 2-D until G3.3).
	var has3d: bool = game != null and game.world3d != null and game.world3d.has_entity(self)
	# --- Sierpinski pyramid ship (apex points along facing, slow spin) ---
	var ship_size := 30.0
	if not has3d:
		# N9: hull-aware silhouette (the 3-D proxy variants live in world3d._ship_mesh)
		var hcol := Color.from_hsv(hue, sat, val)
		match hull:
			"merkaba":
				Fx3d.merkaba(self, off, ship_size, spin, facing, spin * 0.5, hcol,
						hcol.lerp(Color.WHITE, 0.35), 1.2, 0.06, 2.6, 0.24, 1.0)
			"stellated":
				Fx3d.stellated(self, off, ship_size, spin, facing, spin * 0.5, hcol, 1.2, 0.06, 3.2, 0.30, 1.0)
			_:
				Fx3d.sierp(self, off, ship_size, spin, facing, hue, sat, val, 1.2, 0.06, 1.0, 0.25, 2)
	# #6: 8-way dash aim indicator ring (lit octant = dash/boost direction)
	_draw_dash_indicator(off, t)
	# nose = the apex (points along facing); cockpit dot at the tip
	var ndir := Vector2.from_angle(facing)
	var nose := off + ndir * (ship_size * 0.92)
	var cockpit := Color(1.0, 1.0, 1.0)
	cockpit.a = 0.9
	draw_circle(nose, 3.0, cockpit)
	# engine glow at the tail (behind the base)
	var tail_c := off - ndir * (ship_size * 0.35)
	var boosting := (Controls.pressed("boost") and stamina > 1.0) or speed_boost > 0
	var eng_r := 4.0 + 2.0 * sin(t * 20.0)
	if boosting:
		eng_r = 9.0 + 4.0 * sin(t * 34.0)
	# #35: the engine glow and hover plume follow the active region tint.
	var engc := plume_tint.lerp(col, 0.35)
	var eng := engc
	eng.a = 0.5 + 0.25 * sin(t * 20.0)
	var engw := engc
	engw.a = 0.2
	draw_circle(tail_c, eng_r * 1.8, engw)
	draw_circle(tail_c, eng_r, eng)
	if thrusting:
		# hover plume: a soft streak jetting backwards from the tail
		var pl := plume_tint
		pl.a = 0.55 + 0.25 * sin(t * 24.0)
		var plen := 20.0 + 6.0 * sin(t * 18.0)
		draw_line(tail_c, tail_c - ndir * plen, pl, 5.0)
		var pl2 := plume_tint
		pl2.a = 0.22
		draw_line(tail_c, tail_c - ndir * (plen + 16.0), pl2, 2.0)
	# shield ring (N10: the absorb pulse brightens it + snaps an outward ripple)
	if shield_hp > 0:
		var scol := Color(0.0, (100.0 + shield_hp * 40.0) / 255.0, 1.0)
		scol.a = clampf(0.5 + 0.2 * sin(t * 3.0) + 0.3 * shield_pulse_t, 0.0, 1.0)
		draw_arc(off, 40.0, 0.0, TAU, 48, scol, 2.0 + 2.0 * shield_pulse_t)
	if shield_pulse_t > 0.0:
		var rip := Color(0.6, 0.9, 1.0, 0.55 * shield_pulse_t)
		draw_arc(off, 40.0 + 14.0 * (1.0 - shield_pulse_t), 0.0, TAU, 48, rip, 2.5)
	# R1: deflector — bright amber frontal arc while projected (hold RMB)
	if Controls.pressed("shield") and proj_hp > 0.04:
		var dcol := Color(1.0, 0.78, 0.3)
		if proj_hp < 1.0:
			# burn-out warning: the arc flashes red as it empties
			dcol = dcol.lerp(Color(1.0, 0.25, 0.2), 0.5 + 0.5 * sin(t * 22.0))
		# #8: the raise-flash window reads as a white-hot arc — the "parry now"
		# tell. It cools back to amber as parry_age climbs past the window.
		var in_window := parry_age < float(PARRY_WINDOW)
		if in_window:
			var pw := 1.0 - parry_age / float(PARRY_WINDOW)
			dcol = dcol.lerp(Color(1.0, 1.0, 1.0), 0.45 + 0.5 * pw)
		dcol.a = 0.55 + 0.25 * sin(t * 16.0)
		draw_arc(off, 56.0, facing - PROJ_ARC, facing + PROJ_ARC, 32, dcol, 2.5)
		var din := dcol
		din.a = 0.22 + 0.12 * sin(t * 16.0)
		draw_arc(off, 50.0, facing - PROJ_ARC, facing + PROJ_ARC, 32, din, 1.5)
		if in_window:
			# outer halo ring marks the live parry window (N10 pairs with this)
			var pw2 := 1.0 - parry_age / float(PARRY_WINDOW)
			var halo := Color(1.0, 0.95, 0.7)
			halo.a = 0.25 + 0.35 * pw2
			draw_arc(off, 62.0 + 5.0 * pw2, facing - PROJ_ARC, facing + PROJ_ARC, 32, halo, 4.5)
	# #8: perfect-parry burst — a white ring snaps outward from the hull as
	# parry_flash decays (main sets 1.0 on a successful perfect catch)
	if parry_flash > 0.0:
		var pf := Color(1.0, 0.97, 0.85)
		pf.a = 0.8 * parry_flash
		draw_arc(off, 22.0 + 44.0 * (1.0 - parry_flash), 0.0, TAU, 48, pf, 2.5 + 3.0 * parry_flash)
	# --- charge orb at the nose (Mega Man style) ---
	if charging and charge > 0.02:
		var c := col.lerp(Color.WHITE, 0.3 + 0.5 * charge)
		var r := 3.0 + charge * 10.0
		if charge >= 1.0:
			r += 1.5 * sin(t * 14.0)
		var halo := c
		halo.a = 0.35 + 0.25 * charge
		draw_circle(nose, r * 2.2, halo)
		draw_circle(nose, r, c)
		var core := Color(1.0, 1.0, 1.0)
		core.a = 0.5 + 0.5 * charge
		draw_circle(nose, r * 0.45, core)
		if charge >= 1.0:
			var ring := Color(1.0, 1.0, 1.0)
			ring.a = 0.6 + 0.3 * sin(t * 16.0)
			draw_arc(nose, r + 7.0, 0.0, TAU, 40, ring, 1.5)
	# charge progress arc around the ship
	if charging and charge < 1.0:
		var ac := col
		ac.a = 0.8
		draw_arc(off, 48.0, -PI / 2.0, -PI / 2.0 + TAU * charge, 48, ac, 2.5)

# G3.2b/G3.6: 3-D visual handed to the proxy each frame. The Sierpinski apex
# is local +Y, so in-plane aim is a rotation about the plane normal (+Z).
# GOTCHA (G3.6): Vector3.FORWARD is (0,0,-1) in Godot, so the old
# Basis(Vector3.FORWARD, ...) rotated about -Z and MIRRORED the aim (mouse
# right -> nose left). Vector3.BACK (+Z) gives right-handed screen-space
# rotations.
# P4 re-derivation (floor un-mirror): arena_to_world now maps arena +x to
# world -X, so the old -facing-PI/2 apex (cos t, -sin t) pointed nose-LEFT
# of screen. Solving apex = (-cos t, -sin t) for a rotation about +Z gives
# phi = t + PI/2. Verified: facing 0 (mouse right) -> apex world -X =
# screen right; facing PI/2 -> apex -Y (world down), unchanged.
# Roll about the nose axis (+Y) fixes (0,1,0), so the nose direction is
# untouched by spin + bank.
# --- thruster jump API (pure logic; main triggers the press + FX) ---
func try_jump() -> bool:
	if air_cd > 0.0 or air_t > 0.0 or air_h > 0.0:
		return false
	air_t = AIR_TIME
	air_cd = AIR_CD
	air_landed = false
	hop_age = 0.0
	return true

# One SPACE press. Routes by state, deterministic chain: on the deck it
# hops; airborne it ignites the thruster; while hovering (or easing back
# down after fuel-out) it slams. Returns TEV_* so main can pick FX.
# #6: a press that cannot act yet (NONE) is stored in thrust_buf for
# BUFFER_FRAMES fixed steps; main re-tries it every step.
func _thrust_route() -> int:
	if thrusting or cutting:
		return TEV_SLAM if try_slam() else TEV_NONE
	if air_h > 0.0:
		if slam_falling:
			return TEV_NONE
		if thrust_gauge >= THRUST_MIN:
			thrusting = true
			return TEV_THRUST
		return TEV_NONE
	# #6 coyote: a SLAM pressed within COYOTE_FRAMES of touchdown still lands
	if coyote_t > 0 and not slam_falling:
		return TEV_SLAM if try_slam() else TEV_NONE
	if air_cd > 0.0:
		return TEV_NONE
	return TEV_HOP if try_jump() else TEV_NONE

func thrust_press() -> int:
	var ev := _thrust_route()
	if ev == TEV_NONE:
		thrust_buf = BUFFER_FRAMES   # #6: buffer an early press
	return ev

# #6: re-try a buffered press (called every fixed step by main). Fires the
# delayed event once and clears the buffer; the buffer decays in update().
func take_buffered_thrust() -> int:
	if thrust_buf <= 0:
		return TEV_NONE
	var ev := _thrust_route()
	if ev != TEV_NONE:
		thrust_buf = 0
		return ev
	return TEV_NONE

# Cancel whatever is keeping us up and dive. Legal off the deck, and during
# the #6 coyote window just after touchdown.
func try_slam() -> bool:
	if slam_falling:
		return false
	if air_h <= 0.0 and coyote_t <= 0:
		return false
	thrusting = false
	cutting = false
	air_t = 0.0
	hop_age = 0.0
	slam_falling = true
	# 0.2 s grace (12 fixed frames): the dive itself must never eat a hit —
	# main re-arms this on impact so the breach lands clean too.
	invuln = 12
	return true

func airborne() -> bool:
	return air_t > 0.0 or air_h > 0.0

# Hop arc, pure: 0 at takeoff and landing, HOP_PX at mid-air. Takes the
# REMAINING air time so entity_visual can call it with air_t directly.
static func jump_height(air_left: float) -> float:
	var t := clampf(1.0 - air_left / AIR_TIME, 0.0, 1.0)
	return sin(PI * t) * HOP_PX

func entity_visual() -> Dictionary:
	var aim := Basis(Vector3.BACK, facing + PI / 2.0)
	# lateral speed along the facing line -> bank (G3.2 ask: ship banks from speed)
	var lat := Vector2.RIGHT.rotated(facing).dot(vel) / 420.0
	var roll := spin_phase * 0.35 + clampf(lat, -1.0, 1.0) * 0.4
	var basis := aim * Basis(Vector3.UP, roll)
	var v := {"basis": basis, "col": ship_color(), "scale": 1.0}
	if air_h > 0.0:
		# thruster hop / hover / slam: lift the 3-D proxy through the shared
		# entity_visual contract (P3 "off", arena px). The 2-D sim never moves.
		v["off"] = Vector3(0.0, air_h, 0.0)
	return v

func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, col, w)
	draw_line(b, c, col, w)
	draw_line(c, a, col, w)

func _sierpinski(a: Vector2, b: Vector2, c: Vector2, col: Color, depth: int) -> void:
	if depth == 0:
		var cc := col
		cc.a = 0.75
		_tri(a, b, c, cc, 1.4)
	else:
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		_sierpinski(a, ab, ca, col, depth - 1)
		_sierpinski(ab, b, bc, col, depth - 1)
		_sierpinski(ca, bc, c, col, depth - 1)