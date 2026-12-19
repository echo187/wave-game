class_name BossBase
extends Node2D

# R8 step 1: the shared boss brain. Every boss (the original three plus the
# R8 roster) extends this and only supplies its identity + behaviour:
#   identity  — set the knob vars below in _init(), override hp_ramp() /
#               phase_banner() / setup() / patterns_for() / post_attack_cd()
#   behaviour — override _execute_pattern() (dispatch current_pattern to your
#               own _fire_* functions) and optionally _update_fight() (call
#               _schedule_attack() to arm the telegraph) / _draw_solids()
# Everything else — state machine, phases, telegraph, hit/death, colours,
# world3d proxy + sigil registration — lives here so all bosses share one brain.

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

# --- shared state -----------------------------------------------------------
var hp := 200
var max_hp := 200
var active := true
var angle := 0.0
# G3.7: sigil spin angles are ACCUMULATED per-frame — never t*rate(t), which
# made the rings whip around every time the telegraph rate oscillated.
var ring1_spin := 0.0
var ring2_spin := 0.0
var flower_spin := 0.0
var state := "enter"  # "enter" | "fight" | "telegraph" | "dying"
var radius := 120.0
var boss_name := "BOSS"
var phase := 1
var elite := false  # roaming normal waves as a scaled elite: no phase banners/music
var cycle_idx := -1  # N2: roster position (0..7) this instance was spawned from;
                     # main reads it on death to mark the boss as a fallen champion
var attack_timer := 0
var telegraph_timer := 0
var current_pattern := ""
var hit_flash := 0.0
var dying_timer := 0   # counts DOWN from DEATH_FRAMES (all bosses, unified)
var weapon_id := ""    # the weapon this boss drops (data-only hookup, R5b)
var affixes: Array = []   # #16: NG+ affix ids (keys of Game.BOSS_AFFIXES)

const DEATH_FRAMES := 60
# N2 v2 (ROADMAP §3b): demoted-boss signature "tell" phase. A fallen champion
# enters a short telegraphed pause before its first pattern; the ceremony and
# gold rings live in main, the state machine pause lives here.
const FALLEN_TELL_DUR := 1.2
const TELL_STEP := 1.0 / 60.0
var tell_left := 0.0        # seconds left in the tell (0 = not telling)
var _tell_from_enter := false   # true: spawned in "enter", slide in during tell

func begin_fallen_tell(dur: float = FALLEN_TELL_DUR) -> void:
	# Only slide in when still at the right-edge spawn point; an explicitly
	# placed champion (tests / set-pieces / saved at.x) holds its position.
	_tell_from_enter = state == "enter" and position.x > float(Game.WIDTH) * enter_stop
	state = "tell"
	tell_left = maxf(dur, 0.0)
	if tell_left <= 0.0:
		_tell_from_enter = false
		state = "fight"
		attack_timer = maxi(attack_timer, 1)

func is_tell_phase() -> bool:
	return tell_left > 0.0 or state == "tell"

# 1.0 at tell start -> 0.0 at tell end; 0 when not telling.
func tell_frac() -> float:
	if tell_left <= 0.0:
		return 0.0
	return clampf(tell_left / maxf(FALLEN_TELL_DUR, 0.001), 0.0, 1.0)

# Visual read for the ceremony: a ring that closes in as the tell completes.
func tell_ring_radius() -> float:
	if tell_left <= 0.0:
		return 0.0
	return 24.0 + 56.0 * (1.0 - tell_frac())

# --- per-boss identity knobs (defaults = Solstice; set in subclass _init) ---
var proxy_kind := "boss"      # world3d registration kind (sigil rig + cage)
var enter_x_off := 220.0      # spawn x = WIDTH + this
var enter_stop := 0.72        # entry ends at WIDTH * this
var entry_y_frac := 0.42      # spawn y = HEIGHT * this
var trail_col := Color(1.0, 0.7, 0.3)
var trail_off := 46.0
var trail_sz := 2.2
var trail_lf := 22
var anchor_frac := 0.42       # fight y-anchor (fraction of height)
var bob_a := 100.0            # sine bob amplitude base
var bob_b := 30.0             # sine bob amplitude per phase
var drift_x := 0.1            # leftward drift px/frame (phase-scaled)
var drift_clamp := 0.3        # x floor as WIDTH fraction; 0 = no clamp
var telegraph_bob := true     # Solstice bobs while winding up; others hold still
var tele_bob_amp := 40.0
var spin1_rate := 0.7         # ring spins per second (sign = direction)
var spin2_rate := 0.95        # (base subtracts, so a negative reverses)
var flower_rate := 0.18
var hit_flash_decay := 0.04
var tele_freq := 15.0         # telegraph pulse frequency (Hz-ish)
var phase3_tint := 0.0        # extra red lerp at phase 3 (Solstice: 0.3)
var ring_fx := false          # spawn a ring burst on phase turns (duo bosses)
var phase_shake_step := 5.0   # phase-turn shake = 10 + phase * this
var levelup_on_phase := false # Solstice chimes level_up on phase turns
var enter_delay_fixed := -1   # >=0: fixed frames before first attack of a phase;
#                              -1: reuse post_attack_cd()
var spin_t_rate := 0.24       # slow 2-D chroma spin drift
var glow_r := 14.0            # centre glow-core radius
var dot_r := 5.0              # centre white dot radius

# --- overridable hooks -------------------------------------------------------

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 30.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

# HP colour ramp: [>60%, >30%, <=30%].
func hp_ramp() -> Array:
	return [Color(1.0, 0.82, 0.1), Color(1.0, 0.48, 0.08), Color(1.0, 0.15, 0.1)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "BOSS  PHASE  %d" % p, "sub": "", "col": Color(1.0, 0.8, 0.2), "dur": 1.8}

# Per-phase pattern list; empty = no attacks (safe default for new bosses).
func patterns_for(p: int) -> Array:
	return []

# Frames between attacks once the boss is back in "fight".
func post_attack_cd() -> int:
	return maxi(40, 100 - phase * 15)

# --- #16 NG+ affixes ----------------------------------------------------------
func has_affix(id: String) -> bool:
	return affixes.has(id)

# Applied attack pause (post_attack_cd with the FRENZY affix folded in).
func attack_cd() -> int:
	var cd := post_attack_cd()
	if affixes.has("frenzy"):
		cd = int(ceil(float(cd) * Game.AFFIX_FRENZY_CD))
	return cd

# "FRENZY · ARMORED" (empty string when the boss has no affixes).
func affix_names() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id in affixes:
		if Game.BOSS_AFFIXES.has(id):
			parts.append(str(Game.BOSS_AFFIXES[id]["name"]))
	return " \u00b7 ".join(parts)

# Apply an NG+ affix set (ids from Game.BOSS_AFFIXES; unknown ids and repeats
# are dropped). VITAL multiplies the CURRENT max hp, so call this AFTER setup()
# and the difficulty hp scaling. Each call replaces the previous set.
func apply_affixes(ids: Array) -> void:
	affixes = []
	for id in ids:
		if Game.BOSS_AFFIXES.has(id) and not affixes.has(id):
			affixes.append(id)
	if affixes.has("vital"):
		hp = int(ceil(float(max_hp) * Game.AFFIX_VITAL_HP))
		max_hp = hp

# Behaviour: dispatch current_pattern to this boss's own _fire_* functions.
func _execute_pattern(_target: Vector2) -> void:
	pass

# 2-D chroma fallback when the world3d proxy is absent (no-world3d mode).
func _draw_solids(_R: float, _spin: float, _hue: float, _sat: float) -> void:
	var d: Dictionary = Fx3d.solid_data("dodeca")
	Fx3d.chroma(self, Vector2.ZERO, _R * 0.6, _spin, -0.5, _hue, _sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])

# --- lifecycle ----------------------------------------------------------------

func _ready() -> void:
	# G3.7: every boss is a real 3-D proxy + the shared sigil rig.
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, proxy_kind, radius * 1.2)
	position = Vector2(Game.WIDTH + enter_x_off, Game.HEIGHT * entry_y_frac)

# G3.7: make sure the 3-D proxy + sigil rig are always released with the boss.
func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func _process(delta: float) -> void:
	queue_redraw()
	hit_flash = maxf(hit_flash - hit_flash_decay, 0.0)
	var tg := 0.0
	if state == "telegraph":
		tg = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * tele_freq)
	var rate := 1.0 + tg * 1.5
	ring1_spin += delta * spin1_rate * rate
	ring2_spin -= delta * spin2_rate * rate
	flower_spin += delta * flower_rate

# --- state machine --------------------------------------------------------------

# Punch the atmosphere spectacle (god-rays + lens flare) for a beat.
func _fx_flash(amt: float) -> void:
	var g = game
	if g and g.has_method("boss_flash"):
		g.boss_flash(amt)

func update(target: Vector2) -> void:
	# N2 v2: the fallen-champion tell pauses movement and attacks. A champion
	# spawned in "enter" slides in during the tell so it still reaches its post.
	if tell_left > 0.0:
		tell_left = maxf(0.0, tell_left - TELL_STEP)
		if tell_left <= 0.000001:
			tell_left = 0.0
		if _tell_from_enter:
			var stop_x := float(Game.WIDTH) * enter_stop
			var start_x := float(Game.WIDTH) + enter_x_off
			var spd := maxf(0.5, absf(start_x - stop_x) / maxf(FALLEN_TELL_DUR * 60.0, 1.0))
			position.x = move_toward(position.x, stop_x, spd)
		if tell_left <= 0.0:
			_tell_from_enter = false
			state = "fight"
			attack_timer = maxi(attack_timer, 1)
		return
	if state == "tell":
		state = "fight"
		attack_timer = maxi(attack_timer, 1)
		return
	match state:
		"enter":
			position.x -= 2.5
			var g = game
			if g and g.has_method("spawn_trail"):
				g.spawn_trail(position + Vector2(trail_off, 0.0), trail_col, trail_sz, trail_lf)
			if position.x < Game.WIDTH * enter_stop:
				_enter_phase(1)
		"fight":
			_update_fight(target)
		"telegraph":
			telegraph_timer -= 1
			if telegraph_bob:
				position.y = Game.HEIGHT * anchor_frac + sin(Time.get_ticks_msec() * 0.001) * tele_bob_amp
			if telegraph_timer == 2:
				_fx_flash(0.25)   # light swells a beat before the shot
			if telegraph_timer <= 0:
				state = "fight"
				_execute_attack(target)
		"dying":
			dying_timer -= 1
			if dying_timer <= 0:
				active = false

func _enter_phase(p: int) -> void:
	phase = p
	state = "fight"
	if enter_delay_fixed >= 0:
		attack_timer = enter_delay_fixed
	else:
		attack_timer = attack_cd()
	var banner: Dictionary = phase_banner(p)
	var g = game
	if g:
		if g.has_method("add_shake"):
			g.add_shake(10.0 + p * phase_shake_step)
		if ring_fx and g.has_method("spawn_ring"):
			g.spawn_ring(position, banner.get("col", Color.WHITE), 20.0)
		if g.has_method("boss_flash"):
			g.boss_flash(0.9)
		if levelup_on_phase and g.has_method("play_sound"):
			g.play_sound("level_up")
		if not elite and g.has_method("show_banner"):
			g.show_banner(str(banner.get("title", "")), str(banner.get("sub", "")),
				banner.get("col", Color.WHITE), float(banner.get("dur", 1.8)))
	if not elite and game != null and game.has_method("boss_phase_music"):
		game.boss_phase_music(p)

func _check_phase() -> void:
	var ratio := float(hp) / float(maxi(1, max_hp))
	if phase == 1 and ratio <= 0.6:
		_enter_phase(2)
	elif phase == 2 and ratio <= 0.3:
		_enter_phase(3)

func _update_fight(_target: Vector2) -> void:
	angle += 1.0
	var speed_mult := 1.0 + (phase - 1) * 0.4
	position.y = Game.HEIGHT * anchor_frac + sin(Time.get_ticks_msec() * 0.001 * speed_mult) * (bob_a + phase * bob_b)
	position.x -= drift_x * speed_mult * Game.total_mult("enemy_speed")
	if drift_clamp > 0.0 and position.x < Game.WIDTH * drift_clamp:
		position.x = Game.WIDTH * drift_clamp
	_check_phase()
	attack_timer -= 1
	if attack_timer <= 0:
		_schedule_attack()

# Arm the telegraph + pick a pattern from this phase's table (shared by the
# default _update_fight and by subclasses that override the movement).
func _schedule_attack() -> void:
	state = "telegraph"
	telegraph_timer = 25 - phase * 3
	if affixes.has("haste"):
		telegraph_timer = int(ceil(float(telegraph_timer) * Game.AFFIX_HASTE_WINDUP))
	var patterns: Array = patterns_for(phase)
	if patterns.is_empty():
		patterns = patterns_for(1)
	if patterns.is_empty():
		# nothing to fire — skip the wind-up instead of dead-locking
		state = "fight"
		attack_timer = attack_cd()
		return
	current_pattern = str(patterns[randi() % patterns.size()])

func _execute_attack(target: Vector2) -> void:
	_execute_pattern(target)
	attack_timer = attack_cd()
	var g = game
	if g and g.has_method("play_sound"):
		g.play_sound("shoot")

# --- combat ---------------------------------------------------------------------

func check_hit(b: Vector2, dmg: int = 1, wid: String = "") -> bool:
	if b.distance_to(position) < radius:
		var mult := 2.0 if wid == weapon_id else 1.0
		if affixes.has("armored"):
			mult *= Game.AFFIX_ARMORED_TAKEN
		hp -= int(ceil(float(dmg) * mult))
		hit_flash = 1.0
		_check_phase()
		if hp <= 0:
			hp = 0
			active = false
			state = "dying"
			dying_timer = DEATH_FRAMES
			var g = game
			if g:
				if g.has_method("add_shake"):
					g.add_shake(25.0)
				if g.has_method("add_hit_stop"):
					g.add_hit_stop(10)
				if g.has_method("play_sound"):
					g.play_sound("break")
			_fx_flash(1.0)   # death-throes flash
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < radius

# --- visuals (shared colour language + world3d sigil contract) ------------------

# G3.7: the boss colour language, shared by the 3-D proxy material and the
# sigil rig (hp-phase ramp -> phase-3 tint -> telegraph flash -> hit flash
# -> dying white-out).
func boss_col() -> Color:
	var t := float(Time.get_ticks_msec()) * 0.001
	var hp_ratio := float(hp) / float(maxi(1, max_hp))
	var ramp: Array = hp_ramp()
	var base_col: Color
	if hp_ratio > 0.6:
		base_col = ramp[0]
	elif hp_ratio > 0.3:
		base_col = ramp[1]
	else:
		base_col = ramp[2]
	if phase >= 3 and phase3_tint > 0.0:
		base_col = base_col.lerp(Color(1.0, 0.1, 0.1), phase3_tint)
	if state == "telegraph":
		base_col = base_col.lerp(Color.WHITE, 0.4 + 0.3 * sin(t * tele_freq))
	base_col = base_col.lerp(Color.WHITE, hit_flash * 0.35)
	if state == "dying":
		base_col = base_col.lerp(Color.WHITE, (1.0 - float(dying_timer) / 60.0) * 0.8)
	return base_col

# G3.7: the world3d sigil rig reads this every frame — accumulated spin,
# telegraph glow and death progress; no t*rate jumps anywhere.
func boss_visual() -> Dictionary:
	var glow := 0.0
	if state == "telegraph":
		glow = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * tele_freq)
	var die := 0.0
	if state == "dying":
		die = clampf(1.0 - float(dying_timer) / 60.0, 0.0, 1.0)
	return {"col": boss_col(), "glow": glow, "die": die,
			"s1": ring1_spin, "s2": ring2_spin, "sf": flower_spin,
			"wid": weapon_id}   # S9: weapon tell channel (motif is build-time)

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var base_col: Color = boss_col()
	var pulse := 1.0 + 0.04 * sin(t * 3.0)
	var shrink := 1.0
	if state == "dying":
		shrink = 1.0 - (1.0 - float(dying_timer) / 60.0) * 0.5
	var R := radius * pulse * shrink
	var hue := Fx3d.color_hue(base_col)
	var sat := minf(0.9, Fx3d.color_sat(base_col) * 1.3)
	var spin := deg_to_rad(angle) * 0.1 + t * spin_t_rate
	# G3.2: the core solid is a real 3-D proxy; the 2-D chroma draw is only
	# the no-world3d fallback (subclass picks its own solid family).
	if not (game != null and game.world3d != null and game.world3d.has_entity(self)):
		_draw_solids(R, spin, hue, sat)
	# Centre glow core
	var glow := base_col
	glow.a = 0.3 + 0.2 * sin(t * 4.0)
	draw_circle(Vector2.ZERO, glow_r * shrink, glow)
	var core := Color(1.0, 1.0, 1.0)
	core.a = 0.9
	draw_circle(Vector2.ZERO, dot_r * shrink, core)
