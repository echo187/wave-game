extends Node2D

const STEP := 1.0 / 60.0

var state := "menu"
var player
var boss
var boss_count := 0
var next_boss_score := 600
const BOSS_SOLSTICE := preload("res://boss.gd")
const BOSS_MERKABA := preload("res://boss_merkaba.gd")
const BOSS_AEGIS := preload("res://boss_aegis.gd")
var bullets: Array = []
var enemies: Array = []
var powerups: Array = []
var particles: Array = []
var shards: Array = []
var enemy_bullets: Array = []
var run_essence := 0  # essence collected this run (for the game-over screen)
var score := 0
var level := 1
var spawn_timer := 0
# --- wave director: scripted set-pieces break up the ambient drip ----------
# Every ~18-28s of ambient spawns (level 2+) the director pauses the drip and
# runs one set-piece: WALL GAUNTLET (breach walls + dart runners), SWARM
# (V formations + dart lines), or NOVA STORM (vanguard barrage). No back-to-
# back repeats; a boss appearance aborts the piece.
var director_cd := 600            # steps until the next set-piece triggers
var last_setpiece := ""           # never the same archetype twice in a row
var setpiece := ""                # active archetype ("" = ambient drip runs)
var setpiece_script: Array = []   # [frame, kind, x, y] rows; x/y -1 = edge default
var setpiece_i := 0
var setpiece_t := 0
var setpiece_end := 0             # frame of the last scripted spawn (tail waits on this)
var setpiece_spawned := {}        # kind -> count (test seam)
var sfx: Dictionary = {}
var acc := 0.0
var hud: Hud
var music_player: AudioStreamPlayer
var music_player_b: AudioStreamPlayer
var music_active: AudioStreamPlayer
var music_tracks: Array = []
var music_movement := 0
var music_tween: Tween
# --- boss music: two dedicated players (music_player/_b stay reserved for the
# region movements so the two systems never fight over the crossfade) ---
var music_boss_a: AudioStreamPlayer
var music_boss_b: AudioStreamPlayer
var music_boss_active := 0     # 0 = slot a playing, 1 = slot b playing
var boss_music_idx := -1       # 1..3 while a boss leitmotif is live, -1 otherwise
var boss_tween: Tween
const MUSIC_MOVEMENTS := 4
const MUSIC_VOL := -7.0
const MUSIC_FADE := 2.5
var music_on := true
# Overlapping voices allowed per SFX (item 6): at max_polyphony 1 (the default)
# rapid fire restarts the shot and clips its tail; sized per sound as
# length / shortest trigger gap, rounded up.
const POLYPHONY := {"shoot": 4, "enemy_shot": 3, "essence": 3, "boom": 2, "break": 2, "pickup": 2}
var cam: Camera2D
var shake := 0.0
# --- camera director (G1.3): ambient camera life on top of shake/roll ---
var cam_zoom_base := 1.0         # fit-zoom from apply_display; director multiplies onto it
var cam_zoom_pulse := 0.0        # impact zoom-punch, decays each frame
var cam_dolly := 1.0             # eased chrono dolly-in (1 = neutral)
var cam_look := Vector2.ZERO     # eased look-ahead pan offset from arena center
var flash_a := 0.0
var bloom_env: Environment   # world-viewport Environment; glow pulsed on hit/boss (G0.3)
var bloom_pulse := 0.0       # extra glow intensity on top of the 1.0 baseline, decays
var flash_col := Color.WHITE
var hit_stop_frames := 0
# --- mouse controls (twin-stick): cursor aims, LMB fires/charges, RMB = chrono ---
var mouse_screen := Vector2.ZERO   # cursor in window coordinates (for the HUD crosshair)
var mouse_aim := false             # engaged once the mouse moves during a run
var mouse_seen := false            # any mouse motion at all (enables cursor hiding)
var mouse_idle := 99.0             # seconds since last mouse activity
var mouse_hidden := false          # cached Input.mouse_mode state
var fullscreen_on := false         # persisted in user://settings.json
var screen_s := 1.0                # world->window fit scale (cam zoom + HUD scale)
var last_win_size := Vector2i.ZERO # window-size watcher (resize / fullscreen toggle)
const SETTINGS_PATH := "user://settings.json"
# --- graphics settings (persisted in settings.json, edited in the SETTINGS overlay) ---
var set_bloom := true          # neon glow post-processing
var set_shake := true          # camera shake + roll
var set_particles := true      # sparks / trails / shockwave rings
var set_nebulae := true        # NASA nebula photo backdrop layers
var set_fps_cap := 0           # 0 = unlimited; otherwise an Engine.max_fps cap
const FPS_CAPS := [0, 60, 120, 144]
const SETTINGS_OPTS := ["bloom", "shake", "particles", "nebulae", "fps", "fullscreen"]
var settings_index := 0        # cursor in the SETTINGS overlay
var settings_back := "menu"    # state to return to when the overlay closes
var lmb_held := false
var rmb_held := false
const MOUSE_AIM_IDLE := 2.5        # keyboard facing takes over after this much mouse silence
var equip_index := 0
var hangar_from_title := false  # hangar opened from the title (no live run behind it)
var pu_drought := 0
var shop_index := 0
var menu_mode := "main"  # "main" | "shop" | "load" | "save"
var menu_index := 0
var confirm_opt := ""  # option awaiting a second press (destructive actions)
var weapon_menu_index := 0
var last_essence_earned := 0
var banner_text := ""
var banner_sub := ""
var banner_col := Color.WHITE
var banner_t := 0.0
var banner_dur := 2.0
var time_scale := 1.0
var lives := 3
var continues := 3
var chrono_active := false
var chrono_blend := 0.0   # 0..1 smoothed fade for the bullet-time look

# --- Combo / kill-streak -------------------------------------------------------
# Chain kills inside the window to build a score multiplier; getting hit drops it.
# combo     = kills in the current chain
# combo_timer = seconds left before the chain expires (0 = no chain)
# combo_pop = 0..1 decaying "just gained a kill" pulse used by the HUD for a pop
const COMBO_WINDOW := 2.5          # seconds between kills to keep the chain alive
const COMBO_TIERS := [5, 10, 20, 35]   # kill counts that raise the multiplier
const COMBO_MAX_MULT := 5

var combo := 0
var combo_timer := 0.0
var combo_max := 0                # best chain this run (shown on gameover)
var combo_pop := 0.0              # HUD flourish: spikes to 1 on each kill, decays

# Score multiplier for the current chain. 0 kills = 1x, then 2x/3x/4x/5x by tier.
func combo_mult() -> int:
	var m := 1
	for threshold in COMBO_TIERS:
		if combo >= int(threshold):
			m += 1
	return mini(m, COMBO_MAX_MULT)

# Award a kill: extend the chain, apply the multiplier, escalate the SFX pitch.
# Score that must be earned after a boss dies before the next one may spawn.
# Anchored to live score at kill time, so the boss reward (1000 x combo,
# up to 5x) can never satisfy the next threshold - no more instant chains.
func boss_gap() -> int:
	return mini(3000, 600 + 60 * level)

func register_kill(base_points: int, at: Vector2, col: Color) -> void:
	combo += 1
	combo_timer = COMBO_WINDOW
	combo_pop = 1.0
	combo_max = maxi(combo_max, combo)
	score += base_points * combo_mult()
	# pitch climbs with the chain so escalation is audible, not just numeric
	play_sound("combo", lerpf(0.85, 1.6, clampf(float(combo) / 35.0, 0.0, 1.0)))
	spawn_ring(at, col, 6.0 + float(combo_mult()) * 2.0)

# Chain broken by taking a hit. Returns true if a chain was actually lost.
func break_combo() -> bool:
	var had := combo >= 3   # only worth celebrating a lost 3+ chain
	combo = 0
	combo_timer = 0.0
	return had

# Reset on a new run.
func reset_combo() -> void:
	combo = 0
	combo_timer = 0.0
	combo_pop = 0.0
	combo_max = 0
# --- Bullet-time grade.
# A SubViewport re-renders the world layer (background + entities + particles) and a
# full-screen quad samples that texture through bullet_time.gdshader. The HUD is
# drawn straight to the window instead, so the world gets the cold desaturated /
# radial-smear treatment while the HUD stays crisp -- the Max Payne rule. ---
const BT_LAYER := 1        # world layer (2D render layers); HUD/menu stay on layer 1
var bt_vp: SubViewport
var bt_quad: TextureRect
var bt_mat: ShaderMaterial
var bg: Background          # deep-space backdrop (region crossfades, ROADMAP item 5)
var atmo: Atmosphere        # foreground veils + boost warp streaks (G1 items 3+4)

func _ready() -> void:
	randomize()
	_setup_bullet_time()
	bg = Background.new()
	bt_vp.add_child(bg)
	atmo = Atmosphere.new()
	atmo.game = self
	add_world(atmo)   # graded world, z_index 6: in front of entities, under HUD
	_setup_post()
	hud = Hud.new()
	hud.game = self
	add_child(hud)   # HUD draws to the window, ungraded
	AudioBus.setup()   # buses + master chain first: players route onto them below
	music_player = AudioStreamPlayer.new()
	music_player_b = AudioStreamPlayer.new()
	music_player.volume_db = MUSIC_VOL
	music_player_b.volume_db = -60.0
	music_player.bus = AudioBus.MUSIC_BUS
	music_player_b.bus = AudioBus.MUSIC_BUS
	add_child(music_player)
	add_child(music_player_b)
	_init_boss_music_players()
	music_active = music_player
	_init_music_tracks()
	music_player.stream = music_tracks[0]
	music_movement = 0
	music_player.play()
	_setup_world3d.call_deferred()
	var defs := {
		"shoot": Sfx.shoot(),
		"boom": Sfx.boom(),
		"break": Sfx.break_hit(),
		"powerup": Sfx.powerup(),
		"level_up": Sfx.levelup(),
		"crash": Sfx.crash(),
		"dash": Sfx.dash(),
		"buy": Sfx.buy(),
		"charge_ready": Sfx.charge_ready(),
		"charge_shot": Sfx.charge_shot(),
		"pickup": Sfx.pickup_whoosh(),
		"denied": Sfx.denied(),
		"essence": Sfx.essence(),
		"combo": Sfx.combo(),
		"enemy_shot": Sfx.enemy_shot(),
	}
	for k in defs:
		var sp := AudioStreamPlayer.new()
		sp.stream = defs[k]
		sp.volume_db = -6.0
		sp.bus = AudioBus.SFX_BUS
		# voices overlap instead of cutting each other off (item 6); the
		# Sfx-bus limiter keeps the additive stack from clipping
		sp.max_polyphony = POLYPHONY.get(k, 1)
		add_child(sp)
		sfx[k] = sp
	_load_settings()
	_apply_gfx()
	if bg != null:
		bg.photos_on = set_nebulae
	if fullscreen_on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	apply_display()

func _notification(what: int) -> void:
	# window closed: keep the last state recoverable
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Meta.save_autosave(self)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# alt-tab / win-key away (or minimized): checkpoint + pause so the run
		# is safe while the window is unlocked
		if state == "game" and player:
			player.charging = false
			player.charge = 0.0
			Meta.save_autosave(self)
			state = "paused"

# --- Bullet-time world layer (see bullet_time.gdshader) ---
# The world is rendered into a SubViewport; a full-screen TextureRect samples that
# viewport through the grade shader. The HUD draws straight to the window and is
# therefore never desaturated. If the shader is missing we simply skip the whole
# layer and the game renders exactly as before.
func _setup_bullet_time() -> void:
	var sh := load("res://bullet_time.gdshader")
	if sh == null:
		push_warning("bullet_time.gdshader not found - bullet-time grade disabled")
		return

	bt_mat = ShaderMaterial.new()
	bt_mat.shader = sh
	bt_mat.set_shader_parameter("intensity", 0.0)
	bt_mat.set_shader_parameter("radial", 0.0)
	bt_mat.set_shader_parameter("center", Vector2(0.5, 0.5))
	bt_mat.set_shader_parameter("ca", 0.012)   # radial CA; shader scales it by intensity

	# --- the world viewport ---
	bt_vp = SubViewport.new()
	bt_vp.size = Vector2i(Game.WIDTH, Game.HEIGHT)
	bt_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bt_vp.transparent_bg = true
	bt_vp.name = "BulletTimeWorld"
	add_child(bt_vp)

	# --- the full-screen quad that shows the graded world ---
	bt_quad = TextureRect.new()
	bt_quad.texture = bt_vp.get_texture()
	bt_quad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bt_quad.stretch_mode = TextureRect.STRETCH_SCALE
	bt_quad.size = Vector2(Game.WIDTH, Game.HEIGHT)
	bt_quad.position = Vector2.ZERO
	bt_quad.material = bt_mat
	bt_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bt_quad)

# Add a node to the graded world (the SubViewport). Falls back to self if the
# bullet-time layer failed to build, so the game still runs without the shader.
func add_world(n: Node) -> void:
	if bt_vp:
		bt_vp.add_child(n)
	else:
		add_child(n)

# --- display: fullscreen + resolution-independent scaling -------------------
# The world is a fixed 1000x800 logical arena. In fullscreen the window becomes
# the monitor size and everything is re-fitted: the world SubViewport renders at
# native resolution (so vectors rasterize crisp, zero blur), the camera zooms
# to match, and the HUD is scaled + centered onto the arena rect. Non-4:3
# windows get black letterbox bars (drawn under the world quad, which is
# transparent outside the arena). Idempotent; also runs on any window resize.
func apply_display() -> void:
	var ws := DisplayServer.window_get_size()
	# headless / not-yet-mapped windows report (0,0): fall back to the logical size
	if ws.x <= 0 or ws.y <= 0:
		ws = Vector2i(Game.WIDTH, Game.HEIGHT)
	last_win_size = ws
	var s := minf(float(ws.x) / float(Game.WIDTH), float(ws.y) / float(Game.HEIGHT))
	if s <= 0.0:
		s = 1.0
	screen_s = s
	# G3.1: the 3-D gameplay plane needs the 2-D layer's screen scale to stay
	# pixel-exact (1 arena px == screen_s screen px) at any window size.
	if world3d != null:
		world3d.screen_s = s
	if bt_vp:
		bt_vp.size = ws
	if dof_mat != null:
		dof_mat.set_shader_parameter("aspect", float(ws.x) / maxf(float(ws.y), 1.0))
	if bt_quad:
		bt_quad.size = Vector2(ws)
	# G2.1 backdrop layer lives OUTSIDE bt_vp (own SubViewport), so the resizes
	# above do not reach it: track the window too or it stays arena-sized and
	# only covers a corner of larger windows (the 4K fullscreen square-seen tell)
	if bg3d_vp:
		bg3d_vp.size = ws
	if bg3d_rect:
		bg3d_rect.size = Vector2(ws)
	if cam:
		cam.zoom = Vector2(s, s)
		cam_zoom_base = s
	if hud:
		hud.scale = Vector2(s, s)
		hud.position = Vector2((float(ws.x) - float(Game.WIDTH) * s) * 0.5, \
				(float(ws.y) - float(Game.HEIGHT) * s) * 0.5)

func toggle_fullscreen() -> void:
	set_fullscreen(not fullscreen_on)

func set_fullscreen(on: bool) -> void:
	fullscreen_on = on
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(Game.WIDTH, Game.HEIGHT))
	_save_settings()

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		fullscreen_on = bool(parsed.get("fullscreen", false))
		set_bloom = bool(parsed.get("bloom", true))
		set_shake = bool(parsed.get("shake", true))
		set_particles = bool(parsed.get("particles", true))
		set_nebulae = bool(parsed.get("nebulae", true))
		set_fps_cap = int(parsed.get("fps_cap", 0))

func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"fullscreen": fullscreen_on,
			"bloom": set_bloom,
			"shake": set_shake,
			"particles": set_particles,
			"nebulae": set_nebulae,
			"fps_cap": set_fps_cap,
		}))

# Push the graphics toggles into the engine: glow on/off + frame-rate cap.
func _apply_gfx() -> void:
	if bloom_env != null:
		bloom_env.glow_enabled = set_bloom
	# G3.1: gameplay proxies bloom in the backdrop viewport's own env
	if world3d != null and world3d.we != null:
		world3d.we.environment.glow_enabled = set_bloom
	Engine.max_fps = set_fps_cap

# Push the grade + radial center into the shader every frame. Cheap: three
# parameter writes, and skipped entirely while blend is zero.
func _update_bullet_time() -> void:
	if bt_mat == null:
		return
	if chrono_blend <= 0.0:
		# nothing to do; skip the uniform writes so the normal frame is untouched
		if bt_mat.get_shader_parameter("intensity") != 0.0:
			bt_mat.set_shader_parameter("intensity", 0.0)
			bt_mat.set_shader_parameter("radial", 0.0)
		return
	var cu := 0.5
	var cv := 0.5
	if player:
		cu = player.position.x / float(Game.WIDTH)
		cv = player.position.y / float(Game.HEIGHT)
	bt_mat.set_shader_parameter("intensity", chrono_blend)
	bt_mat.set_shader_parameter("radial", 0.035 * chrono_blend)
	bt_mat.set_shader_parameter("center", Vector2(cu, cv))

# --- Post-processing: neon bloom (vignette is drawn by the HUD as a topmost layer) ---
func _setup_post() -> void:
	# Camera + bloom live inside the world viewport so the camera shake/roll applies
	# to the graded world (and the HUD, which is outside, stays rock steady).
	cam = Camera2D.new()
	cam.position = Game.CENTER
	cam.zoom = Vector2.ONE
	bt_vp.add_child(cam)
	cam.make_current()
	if world3d != null:
		world3d.cam2d = cam   # G3.1: live 2-D camera = gameplay-plane anchor/zoom

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.glow_enabled = set_bloom
	env.glow_intensity = 1.0
	env.glow_bloom = 0.45
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	bloom_env = env
	we.environment = env
	bt_vp.add_child(we)

func add_shake(m: float) -> void:
	shake = maxf(shake, m)
	# impact zoom-punch rides the shake toggle (it is camera work, not gameplay)
	if set_shake:
		cam_zoom_pulse = maxf(cam_zoom_pulse, m * 0.0016)

func add_bloom_pulse(m: float) -> void:
	bloom_pulse = maxf(bloom_pulse, m)

func add_flash(col: Color, a: float) -> void:
	flash_col = col
	flash_a = maxf(flash_a, a)

# Boss spectacle (G1.5): punch the atmosphere god-rays + lens flare. Bosses
# call this on phase turns / death throes; the fan itself is driven every frame
# from atmo._update_spectacle reading `boss` (entrance rise, telegraph swell).
func boss_flash(amt: float = 1.0) -> void:
	if atmo:
		atmo.boss_flash(amt)
	# G3.4: phase turns / death throes also flash a real 3-D light at the boss
	if world3d != null and boss != null and is_instance_valid(boss):
		world3d.flash_light(boss.position, Color(1.0, 0.62, 0.9), 0.18 * amt, 0.45, 1.1)

func show_banner(text: String, sub: String, col: Color, dur: float = 2.2, slow: bool = false) -> void:
	banner_text = text
	banner_sub = sub
	banner_col = col
	banner_dur = dur
	banner_t = dur
	if slow:
		time_scale = 0.35

func add_hit_stop(n: int) -> void:
	hit_stop_frames = maxi(hit_stop_frames, n)

func spawn_trail(x: Vector2, col: Color, sz: float = 1.6, lf: int = 35) -> void:
	if not set_particles:
		return
	var p := Particle.new()
	p.as_trail = true
	p.col = col
	p.size = sz
	p.life_override = lf
	p.position = x
	add_world(p)
	particles.append(p)

func spawn_ring(x: Vector2, col: Color, r: float = 8.0) -> void:
	if not set_particles:
		return
	var p := Particle.new()
	p.as_ring = true
	p.col = col
	p.size = r
	p.position = x
	add_world(p)
	particles.append(p)

func spawn_sparks(x: Vector2, col: Color, n: int = 4) -> void:
	if not set_particles:
		return
	for _i in n:
		var p := Particle.new()
		p.as_spark = true
		p.col = col
		p.position = x
		add_world(p)
		particles.append(p)

func play_sound(n: String, pitch: float = 1.0) -> void:
	if sfx.has(n):
		var p := sfx[n] as AudioStreamPlayer
		p.pitch_scale = pitch
		p.play()
		# big moments dip the Music bus so the hit reads through (item 6)
		match n:
			"crash": duck_music(-6.0, 1.2)
			"level_up": duck_music(-4.0, 0.9)
			"charge_shot": duck_music(-4.0, 0.7)

# --- music ducking: instant dip, linear release back to the bus trim ---
var duck_left := 0.0   # seconds of duck remaining
var duck_dur := 0.0    # duration of the active duck (release ramp)
var duck_db := 0.0     # depth of the active duck (negative dB)

func duck_music(depth_db: float, dur: float) -> void:
	if duck_left <= 0.0 or depth_db < duck_db:
		duck_db = depth_db
		duck_dur = dur
	duck_left = maxf(duck_left, dur)
	_update_duck(0.0)   # instant attack: the dip lands on the trigger frame

func _update_duck(delta: float) -> void:
	var mi := AudioBus.bus_index(AudioBus.MUSIC_BUS)
	if mi < 0:
		return
	if duck_left > 0.0:
		duck_left = maxf(0.0, duck_left - delta)
		var k := duck_left / maxf(duck_dur, 0.001)
		AudioServer.set_bus_volume_db(mi, AudioBus.MUSIC_TRIM_DB + duck_db * k)
		if duck_left == 0.0:
			duck_db = 0.0   # window fully drained: clean state for the next duck
	elif duck_db != 0.0:
		duck_db = 0.0
		AudioServer.set_bus_volume_db(mi, AudioBus.MUSIC_TRIM_DB)

func _end_game(play_crash: bool) -> void:
	# Lost your shield: spend a life and respawn (full shield + brief invincibility).
	if player and lives > 1:
		_lose_life()
		return
	# Out of lives: arcade continue (if any remain) or end the run.
	if continues > 0:
		_enter_continue(play_crash)
		return
	_game_over(play_crash)

func _lose_life() -> void:
	lives -= 1
	player.shield_hp = player.shield_max
	player.invuln = 120
	player.invincible = 120
	player.visible = true
	play_sound("level_up")
	add_flash(Color(0.4, 1.0, 1.0), 0.5)
	add_shake(14.0)
	add_hit_stop(4)
	add_bloom_pulse(1.3)
	if world3d != null:
		world3d.flash_light(player.position, Color(0.45, 1.0, 1.0), 0.25, 0.5, 1.3)
	spawn_ring(player.position, Color(0.4, 1.0, 1.0), 16.0)
	spawn_ring(player.position, Color(1.0, 1.0, 1.0), 8.0)

func _enter_continue(play_crash: bool) -> void:
	state = "continue"
	if player:
		player.visible = false
	if play_crash:
		play_sound("crash")
		add_flash(Color(1.0, 0.3, 0.3), 0.55)
		add_shake(16.0)
		add_hit_stop(6)
	Meta.save_autosave(self)

func _do_continue() -> void:
	continues -= 1
	lives = int(Game.total_mult("lives")) + Meta.rank_of("secondwind")
	# clear the field so the respawn is fair
	for e in enemies:
		e.queue_free()
	enemies.clear()
	for eb in enemy_bullets:
		eb.queue_free()
	enemy_bullets.clear()
	if player:
		player.shield_hp = player.shield_max
		player.invuln = 150
		player.invincible = 150
		player.visible = true
		spawn_ring(player.position, Color(0.4, 1.0, 1.0), 16.0)
	state = "game"
	play_sound("level_up")
	add_flash(Color(0.4, 1.0, 1.0), 0.5)
	add_shake(10.0)
	add_hit_stop(4)

func _game_over(play_crash: bool) -> void:
	state = "gameover"
	if player:
		player.visible = false
	if play_crash:
		play_sound("crash")
		add_flash(Color(1.0, 0.3, 0.3), 0.55)
		add_shake(16.0)
		add_hit_stop(6)
		# G3.4: the crash itself gets a 3-D light burst where the ship died
		if world3d != null and player:
			world3d.flash_light(player.position, Color(1.0, 0.42, 0.3), 0.4, 0.7, 1.6)
	last_essence_earned = run_essence
	Meta.save_autosave(self)  # safety net: keep the last state recoverable
	if score > hud.high_score:
		hud.high_score = score
		hud.new_record = true
		hud.save_high_score()

# Map a window-space point into world space. The world renders 1:1 through the
# bullet-time SubViewport, so this only needs to undo the camera (shake offset,
# roll and zoom).
func _mouse_to_world(p: Vector2) -> Vector2:
	if cam == null:
		return p
	var c := cam.position + cam.offset
	# p is in window space; the arena center always maps to the window center.
	# cam.position carries the director's look-ahead pan, so reading it live
	# here keeps aim true while the camera drifts.
	var ws := DisplayServer.window_get_size()
	var s := Vector2(ws) * 0.5
	return c + (p - s).rotated(-cam.rotation) / cam.zoom

# LMB mirrors SPACE (press = charge, release = fire); RMB mirrors F (chrono).
func _mouse_button(mb: InputEventMouseButton) -> void:
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			if state == "game" and player:
				mouse_aim = true
				mouse_idle = 0.0
				lmb_held = true
				player.charging = true
				player.charge = 0.0
		elif lmb_held:
			lmb_held = false
			if state == "game" and player and player.charging:
				player.charging = false
				if player.charge >= 1.0:
					fire_charge()
				else:
					shoot()
			elif player:
				player.charging = false   # released outside the game - just cancel
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		rmb_held = mb.pressed and state == "game"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_screen = (event as InputEventMouseMotion).position
		mouse_seen = true
		if state == "game":
			mouse_aim = true
			mouse_idle = 0.0
		return
	if event is InputEventMouseButton:
		_mouse_button(event as InputEventMouseButton)
		return
	if not (event is InputEventKey):
		return
	var kc: int = (event as InputEventKey).keycode
	var pressed: bool = event.pressed and not event.echo
	var released: bool = not event.pressed and not event.echo
	if kc == KEY_F11 and pressed:
		toggle_fullscreen()
		return
	if state == "settings":
		if pressed:
			_handle_settings_input(kc)
		return
	if state == "paused":
		if pressed:
			_handle_pause_input(kc)
		return
	if state == "menu" or state == "hangar":
		if pressed:
			_handle_hangar_input(kc)
		return
	if state == "gameover":
		if pressed:
			if kc == KEY_SPACE:
				state = "menu"  # return to the hangar to spend essence
				menu_mode = "main"
				confirm_opt = ""
			elif kc == KEY_ENTER:
				start_game()  # instant retry, skip the hangar
		return
	if state == "continue":
		if pressed:
			if kc == KEY_SPACE or kc == KEY_ENTER:
				_do_continue()
			elif kc == KEY_ESCAPE or kc == KEY_P:
				_game_over(false)
		return
	# state == "game" (menu / hangar / gameover all handled above)
	if kc == KEY_SPACE:
		if pressed:
			# start charging (hold SPACE, release to fire)
			player.charging = true
			player.charge = 0.0
		elif released and player.charging:
			player.charging = false
			if player.charge >= 1.0:
				fire_charge()
			else:
				shoot()
	elif kc == KEY_M:
		if pressed:
			music_on = not music_on
			if music_on:
				music_active.play()
				music_active.volume_db = MUSIC_VOL
				if boss != null and boss_music_idx < 0:
					# music was off when the boss spawned: start its leitmotif now
					start_boss_music(((boss_count - 1) % 3) + 1)
				elif boss_music_idx >= 0:
					# un-mute whichever boss slot is current
					var slot: AudioStreamPlayer = music_boss_b if music_boss_active == 1 else music_boss_a
					slot.volume_db = MUSIC_VOL
					slot.play(0)
			else:
				music_player.stop()
				music_player_b.stop()
				music_boss_a.stop()
				music_boss_b.stop()
	elif kc == KEY_H:
		if pressed:
			# open the hangar mid-run (spend without dying); the run is preserved
			player.charging = false
			player.charge = 0.0
			state = "hangar"
			menu_mode = "main"
			confirm_opt = ""
	elif kc == KEY_P or kc == KEY_ESCAPE:
		if pressed:
			# cancel any in-progress charge
			player.charging = false
			player.charge = 0.0
			Meta.save_autosave(self)  # checkpoint: paused = safe to save
			state = "paused"
			menu_mode = "main"
			menu_index = 0
			confirm_opt = ""

# Pause menu: run-level actions. The equipment (powerup) slots live in the
# hangar sub-window, not here.
func pause_options() -> Array:
	return ["resume", "save", "load", "new_game", "options"]

func _handle_pause_input(kc: int) -> void:
	# slot picker shares the hangar's load/save handler
	if menu_mode == "load" or menu_mode == "save":
		_handle_slot_input(kc)
		return
	var opts := pause_options()
	if kc == KEY_W or kc == KEY_UP:
		confirm_opt = ""
		menu_index = (menu_index + opts.size() - 1) % opts.size()
	elif kc == KEY_S or kc == KEY_DOWN:
		confirm_opt = ""
		menu_index = (menu_index + 1) % opts.size()
	elif kc == KEY_SPACE or kc == KEY_ENTER:
		match opts[menu_index]:
			"resume":
				state = "game"
				play_sound("pickup")
			"options":
				open_settings("paused")
			"new_game":
				if confirm_opt == "new_game":
					confirm_opt = ""
					Meta.new_game()
					play_sound("buy")
					start_game()
				else:
					confirm_opt = "new_game"
					play_sound("pickup")
			"load":
				confirm_opt = ""
				menu_mode = "load"
				menu_index = 0
				play_sound("pickup")
			"save":
				confirm_opt = ""
				menu_mode = "save"
				menu_index = 0
				play_sound("pickup")
	elif kc == KEY_H:
		# the equipment slots live in the hangar sub-window; hop over from pause
		player.charging = false
		player.charge = 0.0
		state = "hangar"
		hangar_from_title = false
		menu_mode = "main"
		confirm_opt = ""
		menu_index = 0
	elif kc == KEY_P or kc == KEY_ESCAPE:
		if menu_mode != "main":
			menu_mode = "main"
			confirm_opt = ""
		else:
			state = "game"
			play_sound("pickup")

# --- graphics settings overlay --------------------------------------------------
# Opened from the hangar menu (SETTINGS) or the pause screen (O). W/S moves,
# SPACE/ENTER/D cycles a value, H/ESC returns to the state that opened it.
# Every change is persisted to user://settings.json immediately.
func open_settings(back: String) -> void:
	settings_back = back
	settings_index = 0
	state = "settings"
	play_sound("pickup")

# Human-readable current value of option i, drawn right-aligned by the HUD.
func settings_value(i: int) -> String:
	match SETTINGS_OPTS[i]:
		"bloom":
			return "ON" if set_bloom else "OFF"
		"shake":
			return "ON" if set_shake else "OFF"
		"particles":
			return "ON" if set_particles else "OFF"
		"nebulae":
			return "ON" if set_nebulae else "OFF"
		"fps":
			return "UNLIMITED" if set_fps_cap == 0 else "%d FPS" % set_fps_cap
		"fullscreen":
			return "ON" if fullscreen_on else "OFF"
	return "?"

func _settings_cycle(i: int) -> void:
	match SETTINGS_OPTS[i]:
		"bloom":
			set_bloom = not set_bloom
			if bloom_env != null:
				bloom_env.glow_enabled = set_bloom
		"shake":
			set_shake = not set_shake
			if not set_shake:
				shake = 0.0  # kill any in-flight shake immediately
		"particles":
			set_particles = not set_particles
		"nebulae":
			set_nebulae = not set_nebulae
			if bg != null:
				bg.photos_on = set_nebulae
		"fps":
			var idx := FPS_CAPS.find(set_fps_cap)
			set_fps_cap = FPS_CAPS[(idx + 1) % FPS_CAPS.size()]
			Engine.max_fps = set_fps_cap
		"fullscreen":
			set_fullscreen(not fullscreen_on)  # persists itself
			play_sound("pickup")
			return
	play_sound("pickup")
	_save_settings()

func _handle_settings_input(kc: int) -> void:
	var n := SETTINGS_OPTS.size()
	if kc == KEY_W or kc == KEY_UP:
		settings_index = (settings_index + n - 1) % n
		play_sound("pickup")
	elif kc == KEY_S or kc == KEY_DOWN:
		settings_index = (settings_index + 1) % n
		play_sound("pickup")
	elif kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_D or kc == KEY_RIGHT:
		_settings_cycle(settings_index)
	elif kc == KEY_H or kc == KEY_P or kc == KEY_ESCAPE:
		state = settings_back
		play_sound("pickup")

func _cycle_equip(dir: int) -> void:
	var avail := [""] + Game.unlocked_mods(player.level)
	var cur: String = player.loadout[equip_index]
	var idx := avail.find(cur)
	if idx < 0:
		idx = 0
	idx = (idx + dir + avail.size()) % avail.size()
	player.loadout[equip_index] = avail[idx]

# Title-screen options: entering a run + global settings. The hangar (ship
# systems) is reached via the HANGAR entry, not mixed in here.
func title_options() -> Array:
	return ["new_game", "load", "hangar", "difficulty", "mode", "overclock", "settings"]

# Hangar options: ship-side management only. Mid-run (state "hangar") you can
# also resume + save the live run; EQUIPMENT only exists while a run is live
# (the loadout lives on the player, it is not part of a save slot).
func hangar_options() -> Array:
	var opts := []
	if hangar_from_title:
		opts.append("back")
	else:
		opts.append("resume")
		opts.append("save")
	if player != null:
		opts.append("loadout")
	opts.append("weapons")
	opts.append("upgrades")
	opts.append("refund")
	return opts

func _handle_hangar_input(kc: int) -> void:
	if menu_mode == "shop":
		_handle_shop_input(kc)
		return
	if menu_mode == "load" or menu_mode == "save":
		_handle_slot_input(kc)
		return
	if menu_mode == "weapons":
		_handle_weapons_input(kc)
		return
	if menu_mode == "loadout":
		_handle_loadout_input(kc)
		return
	# menu_mode == "main"
	var opts: Array = title_options() if state == "menu" else hangar_options()
	if kc == KEY_W or kc == KEY_UP:
		confirm_opt = ""
		menu_index = (menu_index + opts.size() - 1) % opts.size()
	elif kc == KEY_S or kc == KEY_DOWN:
		confirm_opt = ""
		menu_index = (menu_index + 1) % opts.size()
	elif kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_D or kc == KEY_RIGHT:
		_select_option(opts[menu_index])
	elif kc == KEY_H or kc == KEY_P or kc == KEY_ESCAPE:
		if hangar_from_title:
			# leave the bay and return to the title screen
			state = "menu"
			menu_mode = "main"
			menu_index = 0
			confirm_opt = ""
		elif state == "hangar":
			Meta.save_autosave(self)
			state = "game"
		# from the start menu, Esc does nothing

func _select_option(opt: String) -> void:
	match opt:
		"hangar":
			# title screen -> open the ship bay
			confirm_opt = ""
			state = "hangar"
			hangar_from_title = true
			menu_mode = "main"
			menu_index = 0
			play_sound("level_up")
		"back":
			confirm_opt = ""
			state = "menu"
			hangar_from_title = false
			menu_mode = "main"
			menu_index = 0
			play_sound("pickup")
		"loadout":
			confirm_opt = ""
			menu_mode = "loadout"
			play_sound("pickup")
		"new_game":
			if confirm_opt == "new_game":
				confirm_opt = ""
				Meta.new_game()
				play_sound("buy")
				start_game()
			else:
				confirm_opt = "new_game"
				play_sound("pickup")
		"load":
			confirm_opt = ""
			menu_mode = "load"
			menu_index = 0
			play_sound("pickup")
		"refund":
			if confirm_opt == "refund":
				confirm_opt = ""
				var n := Meta.refund_all()
				play_sound("buy" if n > 0 else "denied")
			else:
				confirm_opt = "refund"
				play_sound("pickup")
		"difficulty":
			confirm_opt = ""
			Game.cycle_difficulty()
			play_sound("pickup")
		"mode":
			confirm_opt = ""
			Game.cycle_mode()
			play_sound("pickup")
		"overclock":
			confirm_opt = ""
			if Game.mode == "standard":
				Game.mode = "hyper"
			Game.overclock = not Game.overclock
			play_sound("buy" if Game.overclock else "pickup")
		"weapons":
			confirm_opt = ""
			menu_mode = "weapons"
			weapon_menu_index = 0
			play_sound("pickup")
		"upgrades":
			confirm_opt = ""
			menu_mode = "shop"
			play_sound("pickup")
		"settings":
			confirm_opt = ""
			open_settings(state)
		"save":
			confirm_opt = ""
			menu_mode = "save"
			menu_index = 0
			play_sound("pickup")
		"resume":
			confirm_opt = ""
			Meta.save_autosave(self)
			state = "game"
			play_sound("level_up")

# Equipment-slot screen (moved here from the pause menu). A/D picks a slot,
# W/S cycles the mod in it. Only reachable while a run is live.
func _handle_loadout_input(kc: int) -> void:
	if kc == KEY_A or kc == KEY_LEFT:
		equip_index = (equip_index + 2) % 3
		play_sound("pickup")
	elif kc == KEY_D or kc == KEY_RIGHT:
		equip_index = (equip_index + 1) % 3
		play_sound("pickup")
	elif kc == KEY_W or kc == KEY_UP or kc == KEY_S or kc == KEY_DOWN:
		var dir := 1 if (kc == KEY_S or kc == KEY_DOWN) else -1
		_cycle_equip(dir)
	elif kc == KEY_H or kc == KEY_P or kc == KEY_ESCAPE or kc == KEY_BACKSPACE:
		menu_mode = "main"
		play_sound("pickup")

func _handle_weapons_input(kc: int) -> void:
	var weapons: Array = [""]
	for wid in Meta.unlocked_weapons:
		weapons.append(wid)
	if kc == KEY_W or kc == KEY_UP:
		weapon_menu_index = (weapon_menu_index + weapons.size() - 1) % weapons.size()
		play_sound("pickup")
	elif kc == KEY_S or kc == KEY_DOWN:
		weapon_menu_index = (weapon_menu_index + 1) % weapons.size()
		play_sound("pickup")
	elif kc == KEY_SPACE or kc == KEY_ENTER:
		var wid: String = weapons[weapon_menu_index]
		Meta.equip_weapon(wid)
		play_sound("level_up")
	elif kc == KEY_H or kc == KEY_P or kc == KEY_ESCAPE:
		menu_mode = "main"
		play_sound("pickup")

func _handle_shop_input(kc: int) -> void:
	var n := Meta.UPGRADES.size()
	if kc == KEY_W or kc == KEY_UP:
		shop_index = (shop_index + n - 1) % n
	elif kc == KEY_S or kc == KEY_DOWN:
		shop_index = (shop_index + 1) % n
	elif kc == KEY_D or kc == KEY_RIGHT or kc == KEY_ENTER:
		var id: String = Meta.UPGRADES[shop_index]["id"]
		if Meta.buy(id):
			play_sound("buy")
			if state == "hangar" and player:
				Meta.recompute(player)  # apply live to the paused run
		else:
			play_sound("denied")
	elif kc == KEY_H or kc == KEY_P or kc == KEY_ESCAPE or kc == KEY_BACKSPACE:
		menu_mode = "main"
		play_sound("pickup")

func _handle_slot_input(kc: int) -> void:
	var n := Meta.SLOT_COUNT + 1  # 3 slots + autosave (both load and save)
	if kc == KEY_W or kc == KEY_UP:
		confirm_opt = ""
		menu_index = (menu_index + n - 1) % n
	elif kc == KEY_S or kc == KEY_DOWN:
		confirm_opt = ""
		menu_index = (menu_index + 1) % n
	elif kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_D or kc == KEY_RIGHT:
		if menu_mode == "load":
			# loading overwrites the current run -> require a second press
			if confirm_opt == "load":
				confirm_opt = ""
				if menu_index < Meta.SLOT_COUNT:
					if Meta.load_slot(menu_index + 1, self):
						play_sound("level_up")
						sync_region(true)
					else:
						play_sound("denied")
				elif Meta.load_autosave(self):
					play_sound("level_up")
					sync_region(true)
				else:
					play_sound("denied")
			else:
				confirm_opt = "load"
				play_sound("pickup")
		else:  # save (non-destructive, no confirm needed)
			if menu_index < Meta.SLOT_COUNT:
				Meta.save_slot(menu_index + 1, self)
			else:
				Meta.save_autosave(self)
			play_sound("buy")
			menu_mode = "main"
	elif kc == KEY_X:
		if confirm_opt == "delete":
			confirm_opt = ""
			if menu_index < Meta.SLOT_COUNT:
				Meta.delete_slot(menu_index + 1)
			else:
				Meta.delete_autosave()
			play_sound("denied")
		else:
			confirm_opt = "delete"
			play_sound("pickup")
	elif kc == KEY_H or kc == KEY_P or kc == KEY_ESCAPE or kc == KEY_BACKSPACE:
		confirm_opt = ""
		menu_mode = "main"
		play_sound("pickup")

# Snap the backdrop to the region for the current wave (new run / loaded save).
func sync_region(instant: bool) -> void:
	if bg != null:
		bg.set_region(bg.region_for_wave(level), instant)
		set_movement(bg.region_for_wave(level) % MUSIC_MOVEMENTS, 0.0 if instant else MUSIC_FADE)
		if world3d != null:
			world3d.set_region(bg.region_idx)
			world3d.pulse_stars(1.0)

# --- region music: 4 movements crossfaded as regions cycle (region % 4) -----
var world3d: Node3D            # G2.1: real-3-D backdrop layer (SubViewport)
# G3.4: focus-blur (fake DoF) on the 3-D layer's display surface — this Godot
# build's Environment has no dof_blur_* properties, so the defocus is a radial
# blur shader on bg3d_rect. dof_t eases to 1 while paused; dof_pulse decays
# after boss deaths; the shader parameter is the max of the two.
var dof_mat: ShaderMaterial
var dof_t := 0.0
var dof_pulse := 0.0
var bg3d_vp: SubViewport
var bg3d_rect: TextureRect

func _init_music_tracks() -> void:
	# slot 0 is the ORIGINAL hand-made track (menu + region 0); slots 1-3 are the
	# generated movements for later regions, so the signature tune returns on every
	# region-0 crossing and the crossings themselves stay distinct.
	music_tracks.append(Music.load_wav("res://music.wav"))
	for i in range(1, MUSIC_MOVEMENTS):
		var p := "res://assets/music/movement_%d.wav" % i
		var stream: AudioStreamWAV = null
		if FileAccess.file_exists(p):
			stream = Music.load_wav(p)
		if stream == null:
			stream = music_tracks[0]
		music_tracks.append(stream)

func set_movement(idx: int, fade_s: float = MUSIC_FADE) -> void:
	idx = clampi(idx, 0, maxi(music_tracks.size() - 1, 0))
	if idx == music_movement:
		return
	music_movement = idx
	var nxt: AudioStreamPlayer = music_player_b if music_active == music_player else music_player
	nxt.stream = music_tracks[idx]
	if music_tween != null and music_tween.is_valid():
		music_tween.kill()
	if not music_on:
		music_active.volume_db = -60.0
		nxt.volume_db = MUSIC_VOL
		music_active = nxt
		return
	nxt.volume_db = -60.0
	nxt.play(0)
	music_tween = create_tween()
	music_tween.set_parallel(true)
	music_tween.tween_property(music_active, "volume_db", -60.0, fade_s)
	music_tween.tween_property(nxt, "volume_db", MUSIC_VOL, fade_s)
	music_active = nxt

# --- boss music manager (6c) --------------------------------------------------
# Each boss has a two-variant leitmotif rendered by tools/gen_music.py:
# "a" = driving bass/kick/hat (phase 1), "b" = full kit + lead + sirens
# (phases 2-3). Both variants share one loop length per boss, so the 0.5s
# a<->b crossfade at a phase change is beat-clean.

func _init_boss_music_players() -> void:
	music_boss_a = AudioStreamPlayer.new()
	music_boss_b = AudioStreamPlayer.new()
	for p in [music_boss_a, music_boss_b]:
		p.bus = AudioBus.MUSIC_BUS
		p.volume_db = -60.0
		add_child(p)

func start_boss_music(boss_idx: int) -> void:   # boss_idx 1..3
	if not music_on:
		return
	if boss_music_idx >= 0:
		stop_boss_music()
	boss_music_idx = boss_idx
	music_boss_active = 0
	var st: AudioStreamWAV = Music.load_wav("res://assets/music/boss_%d_a.wav" % boss_idx)
	if st == null:
		return
	music_boss_a.stream = st
	music_boss_a.play()
	music_boss_a.volume_db = -60.0
	music_boss_a.volume_db = MUSIC_VOL
	duck_music(-7.0, 1.2)

func boss_phase_music(phase: int) -> void:
	if boss_music_idx < 0 or not music_on:
		return
	var nxt: AudioStreamPlayer = music_boss_b if music_boss_active == 0 else music_boss_a
	var cur: AudioStreamPlayer = music_boss_a if music_boss_active == 0 else music_boss_b
	var st: AudioStreamWAV = Music.load_wav("res://assets/music/boss_%d_%s.wav" % [boss_music_idx, "b" if phase >= 2 else "a"])
	if st == null:
		return
	nxt.stream = st
	nxt.volume_db = -60.0
	nxt.play(0)
	if boss_tween != null and boss_tween.is_valid():
		boss_tween.kill()
	boss_tween = create_tween()
	boss_tween.set_parallel(true)
	boss_tween.tween_property(cur, "volume_db", -60.0, 0.5)
	boss_tween.tween_property(nxt, "volume_db", MUSIC_VOL, 0.5)
	music_boss_active = 1 - music_boss_active

func stop_boss_music() -> void:
	if boss_music_idx < 0:
		return
	boss_music_idx = -1
	if boss_tween != null and boss_tween.is_valid():
		boss_tween.kill()
	boss_tween = create_tween()
	boss_tween.set_parallel(true)
	boss_tween.tween_property(music_boss_a, "volume_db", -60.0, 1.2)
	boss_tween.tween_property(music_boss_b, "volume_db", -60.0, 1.2)

func _setup_world3d() -> void:
	# G2.1 slice 1: the backdrop becomes a real 3-D scene. world3d.gd renders a
	# drifting camera through a true 3-D star cloud + nebula billboards into a
	# SubViewport; a TextureRect parks it behind every 2-D node and the flat
	# 2-D backdrop node is retired (entities convert in later G2 slices).
	bg3d_vp = SubViewport.new()
	bg3d_vp.size = Vector2i(Game.WIDTH, Game.HEIGHT)
	bg3d_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world3d = Node3D.new()
	world3d.set_script(load("res://world3d.gd"))
	bg3d_vp.add_child(world3d)
	if cam != null:
		world3d.cam2d = cam   # G3.1: live 2-D camera = gameplay-plane anchor/zoom
	add_child(bg3d_vp)
	bg3d_rect = TextureRect.new()
	bg3d_rect.texture = bg3d_vp.get_texture()
	bg3d_rect.size = Vector2(Game.WIDTH, Game.HEIGHT)
	bg3d_rect.z_index = -100
	add_child(bg3d_rect)
	# G3.4: radial focus blur on the 3-D layer (see vars above). The 2-D world
	# and the HUD draw outside this surface, so they stay crisp — Max Payne rule.
	dof_mat = ShaderMaterial.new()
	dof_mat.shader = load("res://focus_blur.gdshader")
	dof_mat.set_shader_parameter("amount", 0.0)
	bg3d_rect.material = dof_mat
	if bg != null:
		bg.visible = false
		# Seed the region NOW. The nebula billboards start with a plain grey tint
		# and only receive their baked photo inside set_region() — without this
		# seed the launch/hangar screen shows two big translucent grey quads
		# until a run happens to start and sync_region() fires.
		var r0 := bg.region_idx
		if r0 < 0:
			r0 = bg.region_for_wave(level)
		if world3d != null:
			world3d.set_region(r0)
	# re-fit everything (incl. the new 3-D layer) to the ACTUAL window size: at
	# this point _ready's apply_display() ran before bg3d_vp existed
	apply_display()

func start_game() -> void:
	state = "game"
	mouse_aim = false
	mouse_idle = MOUSE_AIM_IDLE
	lmb_held = false
	rmb_held = false
	hud.new_record = false
	if player:
		player.queue_free()
	player = Player.new()
	player.game = self
	player.position = Vector2(220.0, Game.HEIGHT * 0.5)
	add_world(player)
	Meta.apply_to_player(player)
	for arr in [bullets, enemies, powerups, particles, shards, enemy_bullets]:
		for n in arr:
			n.queue_free()
		arr.clear()
	if boss:
		boss.queue_free()
		boss = null
	stop_boss_music()   # a run can end mid-boss: never leak the leitmotif
	score = 0
	next_boss_score = 600
	reset_combo()
	level = 1
	sync_region(true)
	spawn_timer = 0
	director_cd = 600
	last_setpiece = ""
	setpiece = ""
	setpiece_script = []
	setpiece_i = 0
	setpiece_t = 0
	setpiece_spawned = {}
	boss_count = 0
	pu_drought = 0
	run_essence = 0
	lives = int(Game.total_mult("lives")) + Meta.rank_of("secondwind")
	continues = int(Game.total_mult("continues")) + Meta.rank_of("continuum")
	var sb := int(Game.total_mult("shield_bonus"))
	if sb != 0:
		player.shield_max = maxi(2, player.shield_max + sb)
		player.shield_hp = player.shield_max
	play_sound("level_up")

func shoot() -> void:
	play_sound("shoot")
	var a: float = player.facing
	var muzzle: Vector2 = player.position + Vector2.from_angle(a) * 26.0
	spawn_sparks(muzzle, Color(1.0, 0.95, 0.6), 2)
	match player.equipped_weapon:
		"twin_fang":
			_shoot_twin_fang(a)
		"nova_burst":
			_shoot_nova_burst(a)
		"homing_lance":
			_shoot_homing_lance(a)
		_:
			_shoot_default(a)

func _shoot_twin_fang(a: float) -> void:
	var perp := a + PI / 2.0
	var offset := 12.0
	var p1: Vector2 = player.position + Vector2.from_angle(perp) * offset
	var p2: Vector2 = player.position - Vector2.from_angle(perp) * offset
	add_bullet(p1, a, "twin_fang")
	add_bullet(p2, a, "twin_fang")

func _shoot_nova_burst(a: float) -> void:
	for i in 8:
		var ang := a + TAU * float(i) / 8.0
		add_bullet(player.position, ang, "nova_burst")

func _shoot_homing_lance(a: float) -> void:
	# two self-seeking lances, launched in a slight V
	add_bullet(player.position, a - 0.22, "homing_lance")
	add_bullet(player.position, a + 0.22, "homing_lance")

func _shoot_default(a: float) -> void:
	var lvl: int = player.weapon_level
	var extra := 1 if player.has_mod("overdrive") else 0
	if lvl == 1:
		add_bullet(player.position, a, "normal")
	elif lvl == 2:
		add_bullet(player.position, a, "normal")
		add_bullet(player.position, a - 0.26, "spread")
		add_bullet(player.position, a + 0.26, "spread")
	else:
		add_bullet(player.position, a, "hyper")
		add_bullet(player.position, a - 0.09, "hyper")
		add_bullet(player.position, a + 0.09, "hyper")
	for _i in extra:
		add_bullet(player.position, a, "hyper" if lvl >= 3 else "normal")

func fire_charge() -> void:
	play_sound("charge_shot")
	var a: float = player.facing
	var nose: Vector2 = player.position + Vector2.from_angle(a) * 26.0
	var b := Projectile.new()
	b.position = nose
	b.type = "charge"
	b.game = self  # G3.3b: 3-D proxy registration back-ref
	b.vel = Vector2.from_angle(a) * 26.0
	b.dmg = int(ceil((14 + player.level * 2) * player.damage_mult))
	b.life = 90
	add_world(b)
	bullets.append(b)
	# launch flash
	spawn_ring(nose, Color(1.0, 0.95, 0.8), 6.0)
	spawn_sparks(nose, Color(1.0, 0.9, 0.6), 8)
	add_shake(4.0)

func add_bullet(x: Vector2, ang: float, t: String) -> void:
	var b := Projectile.new()
	b.position = x
	b.type = t
	b.weapon_id = player.equipped_weapon
	b.game = self  # G3.3b: 3-D proxy registration back-ref
	var sp := 18.0 if t == "normal" else 22.0
	b.vel = Vector2.from_angle(ang) * sp
	var dmg := 2 if t == "normal" else (1 if t == "spread" else 4)
	if player.has_mod("sharpshot"):
		dmg += 1
	b.dmg = int(ceil(float(dmg) * player.damage_mult))
	add_world(b)
	bullets.append(b)

# Weighted spawn table; new enemy types unlock as waves deepen.
#   dart (L1+) · spinner (L2+) · skitter (L2+) · nova (L3+) · striker (L3+)
#   golem (L4+) · bulwark (L4+)
func spawn_enemy() -> void:
	var pool: Array = []
	pool.append(["wall", 30.0])
	pool.append(["chaser", 22.0])
	pool.append(["mine", 14.0])
	pool.append(["dart", 16.0])
	if level >= 2:
		pool.append(["spinner", 12.0])
		# G4.1: skitters weave through aimed fire — they pair with spinners
		pool.append(["skitter", 10.0])
	if level >= 3:
		pool.append(["nova", 10.0])
		# G4.1: strikers hold station and burst — pressure without contact
		pool.append(["striker", 10.0])
	if level >= 4:
		pool.append(["golem", 8.0])
		# G4.1: bulwarks are slow HP-sponge walls of a body
		pool.append(["bulwark", 7.0])
	var total := 0.0
	for e in pool:
		total += e[1]
	var r := randf() * total
	var pick := "wall"
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			pick = e[0]
			break
	_spawn_of(pick)

# --- wave director ----------------------------------------------------------

const SETPIECES := ["wall_gauntlet", "swarm", "nova_storm"]

func _setpiece_script(kind: String) -> Array:
	var s: Array = []
	var W := float(Game.WIDTH)
	var H := float(Game.HEIGHT)
	match kind:
		"wall_gauntlet":
			# four breach walls, staggered, with dart runners threading the seams
			for i in 4:
				s.append([i * 150, "wall", -1.0, -1.0])
				if i < 3:
					s.append([i * 150 + 70, "dart", -1.0, -1.0])
		"swarm":
			# two chaser V-formations bracketing two dart lines
			var cy := H * 0.5
			var rows := [[0.0, 0.0], [6.0, -70.0], [6.0, 70.0], [12.0, -140.0], [12.0, 140.0]]
			for r0 in rows:
				s.append([r0[0], "chaser", W + 40.0 + r0[0] * 6.0, cy + r0[1]])
			for i in 5:
				s.append([150.0 + i * 8.0, "dart", -1.0, H * (0.15 + 0.175 * i)])
			for r1 in rows:
				s.append([320.0 + r1[0], "chaser", W + 40.0 + r1[0] * 6.0, cy + r1[1]])
			for i in 3:
				s.append([470.0 + i * 10.0, "dart", -1.0, H * (0.3 + 0.2 * i)])
			# G4.1: skitter echelon trailing the dart lines — three evaders
			# staggered down the field so aimed fire can't pin them together
			for i in 3:
				s.append([500.0 + i * 16.0, "skitter", -1.0, H * (0.35 + 0.15 * i)])
		"nova_storm":
			# vanguard of novas raining bullets, spinner sweeping the middle line
			s.append([0.0, "nova", W + 80.0, H * 0.25])
			s.append([45.0, "nova", W + 80.0, H * 0.75])
			s.append([90.0, "nova", W + 80.0, H * 0.5])
			# G4.1: a striker holds the middle lane so the barrage has an anchor
			s.append([240.0, "striker", W + 80.0, H * 0.5])
			s.append([330.0, "spinner", -1.0, -1.0])
			s.append([520.0, "nova", W + 80.0, H * 0.18])
			s.append([565.0, "nova", W + 80.0, H * 0.82])
			if level >= 4:
				s.append([700.0, "golem", -1.0, -1.0])
	return s

func _start_setpiece() -> void:
	var pool: Array = SETPIECES.duplicate()
	pool.erase(last_setpiece)
	setpiece = pool[randi() % pool.size()]
	last_setpiece = setpiece
	setpiece_script = _setpiece_script(setpiece)
	setpiece_i = 0
	setpiece_t = 0
	setpiece_spawned = {}
	setpiece_end = int(float(setpiece_script[setpiece_script.size() - 1][0]))
	match setpiece:
		"wall_gauntlet":
			show_banner("WALL GAUNTLET", "SHOOT THE GAPS - RIDE THE SEAMS", Color(1.0, 0.5, 0.35))
		"swarm":
			show_banner("SWARM INBOUND", "HOLD FORMATION - CLEAR THE PATH", Color(0.5, 1.0, 0.6))
		"nova_storm":
			show_banner("NOVA STORM", "BARRAGE AHEAD - WEAVE THE BRIGHTS", Color(0.75, 0.6, 1.0))
	play_sound("level_up")
	if world3d != null:
		world3d.pulse_stars(0.5)

func _setpiece_spawn(kind: String, x: float, y: float) -> void:
	var at := Vector2(-1.0, -1.0)
	if x >= 0.0:
		at = Vector2(x, y)
	_spawn_of(kind, at)
	setpiece_spawned[kind] = int(setpiece_spawned.get(kind, 0)) + 1
	# gauntlet walls always carry a guaranteed two-cell breach to thread
	if kind == "wall" and enemies.size() > 0:
		var w = enemies[enemies.size() - 1]
		if w.cells.size() > 1:
			var i := randi() % int(w.cells.size() - 1)
			w.cells[i] = false
			w.cells[i + 1] = false

func _step_director() -> void:
	if setpiece != "":
		setpiece_t += 1
		while setpiece_i < setpiece_script.size() and float(setpiece_script[setpiece_i][0]) <= float(setpiece_t):
			var row: Array = setpiece_script[setpiece_i]
			setpiece_i += 1
			_setpiece_spawn(str(row[1]), float(row[2]), float(row[3]))
		# the piece owns the screen for a tail after its last spawn so the
		# ambient drip doesn't stomp the moment
		if setpiece_i >= setpiece_script.size() and setpiece_t >= setpiece_end + 150:
			setpiece = ""
			director_cd = randi_range(1080, 1680)  # 18-28s of drip before the next
		return
	director_cd -= 1
	if director_cd > 0 or level < 2:
		return
	_start_setpiece()

# Formation helper: move a just-spawned enemy to an explicit point. Every
# enemy script places itself in _ready; the wave-path ones also track base_y,
# which must follow or their sine weave stays centred on the old edge slot.
func place_at(e: Node2D, at: Vector2) -> void:
	e.position = at
	if e is OctaDart or e is StarNova or e is IcoSpinner \
			or e is PrismStriker or e is TetraBulwark or e is HexSkitter:
		e.base_y = at.y
	if e is WaveWall:
		e.x = at.x

func _spawn_of(kind: String, at := Vector2(-1.0, -1.0)) -> void:
	var e
	match kind:
		"wall":
			e = WaveWall.new()
		"chaser":
			e = TriangleChaser.new()
			e.setup(player.level)
		"mine":
			e = MerkabaMine.new()
			e.configure(0, player.level)
		"dart":
			e = OctaDart.new()
			e.setup(player.level)
		"spinner":
			e = IcoSpinner.new()
			e.setup(player.level)
		"skitter":
			e = HexSkitter.new()
			e.setup(player.level)
		"striker":
			e = PrismStriker.new()
			e.setup(player.level)
		"bulwark":
			e = TetraBulwark.new()
			e.setup(player.level)
		"nova":
			e = StarNova.new()
			e.setup(player.level)
		"golem":
			e = DodecaGolem.new()
			e.setup(player.level)
	e.game = self
	add_world(e)
	enemies.append(e)
	if at.x >= 0.0:
		place_at(e, at)
	# difficulty: scale enemy HP and drop chance
	if e is not WaveWall:
		e.hp = int(ceil(float(e.hp) * Game.total_mult("enemy_hp")))
	e.drop_chance = clampf(float(e.drop_chance) * Game.total_mult("drop_chance"), 0.0, 1.0)

func _collect_shard(s) -> void:
	var val := int(float(s.value) * Game.total_mult("essence"))
	Meta.essence += val
	run_essence += val
	play_sound("essence")
	# celebratory burst: expanding ring + cyan sparks + white core flash
	spawn_ring(s.position, Color(0.5, 0.9, 1.0), 6.0)
	spawn_sparks(s.position, Color(0.5, 0.9, 1.0), 6)
	for _k in 5:
		spawn_particle(s.position, Color(0.9, 1.0, 1.0))
	s.queue_free()
	if shards.has(s):
		shards.erase(s)

# Spawn a hostile bullet (StarNova).
func spawn_enemy_bullet(pos: Vector2, vel: Vector2, homing: float = 0.0, life: int = 240) -> void:
	var eb := EnemyBullet.new()
	eb.game = self  # G3.3b: set before add_child so _ready can register the proxy
	eb.position = pos
	eb.vel = vel
	eb.homing = homing
	eb.life = life
	add_world(eb)
	enemy_bullets.append(eb)

# Nearest enemy or boss to a point — the homing lance's target.
func _nearest_target(pos: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1e9
	if boss != null and boss.active:
		var d: float = pos.distance_to(boss.position)
		if d < best_d:
			best_d = d
			best = boss.position
	for e in enemies:
		var d: float = pos.distance_to(e.position)
		if d < best_d:
			best_d = d
		best = e.position
	return best

# Spawn a powerup at a specific spot (enemy signature drops).
# Note: PowerUp._ready parks it off-screen right, so re-assert position after add_child.
func _spawn_drop(type: String, pos: Vector2) -> void:
	var pu := PowerUp.new()
	pu.type = type
	pu.game = self  # G3.3b: 3-D proxy registration back-ref
	add_world(pu)
	powerups.append(pu)
	pu.position = pos

func spawn_shard(pos: Vector2, base_value: int) -> void:
	var s := EssenceShard.new()
	s.position = pos
	s.value = Meta.shard_value(base_value, level)
	s.game = self  # G3.3b: 3-D proxy registration back-ref
	s.vel = Vector2.from_angle(randf() * TAU) * randf_range(0.5, 2.2)
	add_world(s)
	shards.append(s)

func spawn_shards(pos: Vector2, base_value: int, count: int, spread: float = 14.0) -> void:
	for _i in count:
		spawn_shard(pos + Vector2(randf_range(-spread, spread), randf_range(-spread, spread)), base_value)

func spawn_particle(x: Vector2, col: Color) -> void:
	if not set_particles:
		return
	var p := Particle.new()
	p.position = x
	p.col = col
	add_world(p)
	particles.append(p)

# G3.5: one letterbox side as an 8-band gradient. Alpha ramps 0 -> 0.92 over
# `gz` px away from the arena edge (`edge`, on axis `vert`), so the space beyond
# the 3-D rim fades to black instead of being a flat bar; content far outside
# (spawn runways) stays hidden. `side` = +1 when distance grows along +axis.
func _veil_bar(r: Rect2, vert: bool, edge: float, side: int, col: Color) -> void:
	var gz := 160.0
	var n := 8
	var span := r.size.y if vert else r.size.x
	var step := span / float(n)
	for i in range(n):
		var c0 := (r.position.y if vert else r.position.x) + step * float(i)
		var mid := c0 + step * 0.5
		var dist := (mid - edge) * float(side)
		var a := 0.92 * clampf(dist / gz, 0.0, 1.0)
		if a <= 0.004:
			continue
		col.a = a
		var rr := r
		if vert:
			rr.position.y = c0
			rr.size.y = step + 0.5
		else:
			rr.position.x = c0
			rr.size.x = step + 0.5
		draw_rect(rr, col)
	col.a = 1.0

func _draw() -> void:
	var ws := Vector2(DisplayServer.window_get_size())
	# G3.5: the arena edge is now a 3-D rim/grid (world3d._arena_rim); outside it
	# the window veil ramps to near-black instead of flat letterbox bars. Drawn
	# under the world quad (transparent outside the arena) so it still hides the
	# spawn runways, but reads as "space falls away from the field".
	var aw := float(Game.WIDTH) * screen_s
	var ah := float(Game.HEIGHT) * screen_s
	var ox := (ws.x - aw) * 0.5
	var oy := (ws.y - ah) * 0.5
	var bar := Color(0.0, 0.0, 0.012)
	if ox > 0.5:
		_veil_bar(Rect2(0.0, 0.0, ox, ws.y), false, ox, -1, bar)
		_veil_bar(Rect2(ox + aw, 0.0, ws.x - ox - aw, ws.y), false, ox + aw, 1, bar)
	if oy > 0.5:
		_veil_bar(Rect2(ox, 0.0, aw, oy), true, oy, -1, bar)
		_veil_bar(Rect2(ox, oy + ah, aw, ws.y - oy - ah), true, oy + ah, 1, bar)
	if flash_a > 0.0:
		var c := flash_col
		c.a = flash_a
		draw_rect(Rect2(0.0, 0.0, ws.x, ws.y), c)

func _process(delta: float) -> void:
	# window resized or fullscreen toggled: re-fit world viewport + HUD (cheap compare)
	var ws := DisplayServer.window_get_size()
	if ws != last_win_size:
		apply_display()
	_update_duck(delta)
	# --- time dilation (chrono): hold F to slow the world. The meter drains while
	#     active and recharges otherwise; the player keeps moving (chrono_boost) ---
	chrono_active = false
	if state == "game" and player:
		if (Input.is_key_pressed(KEY_F) or rmb_held) and player.chrono > 0.5:
			chrono_active = true
			player.chrono = maxf(0.0, player.chrono - player.chrono_drain * delta)
			player.chrono_boost = 1.75
		else:
			player.chrono_boost = 1.0
			player.chrono = minf(player.chrono_max, player.chrono + player.chrono_recharge * delta)
	var target_ts := 0.35 if chrono_active else 1.0
	time_scale = lerpf(time_scale, target_ts, 1.0 - exp(-delta * 14.0))
	# bullet-time visual blend: eased on its own curve so the grade, speed lines
	# and radial smear ramp in/out with the world slow-down (slightly behind it)
	var bt_target := 1.0 if chrono_active else 0.0
	chrono_blend = lerpf(chrono_blend, bt_target, 1.0 - exp(-delta * 9.0))
	if chrono_blend < 0.002:
		chrono_blend = 0.0
	elif chrono_blend > 0.998:
		chrono_blend = 1.0
	# Living backdrop (6b): feed the 3-D world the ship velocity, boss presence
	# and warp intensity (chrono slow-mo or sprint). Render-rate, visual only.
	if world3d != null:
		world3d.set_mood(player.vel if player else Vector2.ZERO, boss != null,
				maxf(chrono_blend, 1.0 if (player and player.is_boosting) else 0.0))
	_update_bullet_time()
	# G3.4: focus pull. Pausing softly defocuses the 3-D world (the camera leans
	# away from the frozen action); a boss death gives a short pulse. The shader
	# early-outs at amount ~ 0, so normal play pays nothing for it.
	var dof_target := 1.0 if state == "paused" else 0.0
	dof_t = lerpf(dof_t, dof_target, 1.0 - exp(-delta * 7.0))
	dof_pulse = maxf(dof_pulse - delta * 0.9, 0.0)
	if dof_mat != null:
		dof_mat.set_shader_parameter("amount", clampf(maxf(dof_t, dof_pulse), 0.0, 1.0))
	acc = minf(acc + delta * time_scale, 0.25)
	if hit_stop_frames > 0:
		# hit-stop: freeze the simulation for a few frames on big impacts
		hit_stop_frames -= 1
	else:
		while acc >= STEP:
			acc -= STEP
			step_game()
	# screen shake decay
	shake = maxf(shake - delta * 26.0, 0.0)
	# screen flash decay
	flash_a = maxf(flash_a - delta * 3.5, 0.0)
	# bloom pulse (G0.3): glow spike on hit/boss, decays in real time. The write is
	# skipped entirely once the pulse settles so idle play never touches the environment.
	if bloom_env != null and (bloom_pulse > 0.0 or bloom_env.glow_intensity > 1.0):
		bloom_pulse = maxf(bloom_pulse - delta * 3.0, 0.0)
		bloom_env.glow_intensity = 1.0 + bloom_pulse
	# banner countdown
	if banner_t > 0.0:
		banner_t = maxf(banner_t - delta, 0.0)
	# --- combo: decay the chain window and the HUD pop (unscaled delta, so the
	#     chain expires in real time even while chrono/bullet-time is active) ---
	if combo > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
			combo_timer = 0.0
	if combo_pop > 0.0:
		combo_pop = maxf(0.0, combo_pop - delta * 4.0)
	if cam:
		if set_shake and shake > 0.0:
			cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		else:
			cam.offset = Vector2.ZERO
		# subtle 3D camera roll toward the direction of travel (part of the shake toggle)
		var target_roll := 0.0
		if set_shake and player and state == "game":
			target_roll = clampf(player.vel.x * 0.0007, -0.035, 0.035)
		cam.rotation = lerpf(cam.rotation, target_roll, 0.12)
		# --- camera director: look-ahead pan + impact punch + chrono dolly.
		#     _mouse_to_world undoes position/rotation/zoom, so aim stays true.
		cam_zoom_pulse *= exp(-delta * 7.0)   # impact punch: ~0.15s visible tail
		var dolly_t := 1.045 if (chrono_active and state == "game") else 1.0
		cam_dolly = lerpf(cam_dolly, dolly_t, 1.0 - exp(-delta * 5.0))
		var look_t := Vector2.ZERO
		if player and state == "game":
			look_t = (player.position - Game.CENTER) * 0.05 + player.vel * 0.018
			look_t.x = clampf(look_t.x, -16.0, 16.0)
			look_t.y = clampf(look_t.y, -12.0, 12.0)
		cam_look = cam_look.lerp(look_t, 1.0 - exp(-delta * 3.0))
		cam.position = Game.CENTER + cam_look
		cam.zoom = Vector2.ONE * cam_zoom_base * cam_dolly * (1.0 + cam_zoom_pulse)
	# hide the OS cursor during gameplay (the HUD draws a crosshair instead) and
	# never let a held mouse button leak across a state change
	# CONFINED: cursor hidden AND captured to the window (win-key / alt-tab still
	# break out at the OS level, which also auto-pauses the run via _notification)
	var want_hide := state == "game" and mouse_seen
	if want_hide != mouse_hidden:
		mouse_hidden = want_hide
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED if want_hide else Input.MOUSE_MODE_VISIBLE
	if state != "game" and (lmb_held or rmb_held):
		lmb_held = false
		rmb_held = false
		if player and player.charging:
			player.charging = false
	queue_redraw()

func step_game() -> void:
	if state != "game":
		return

	# mouse aim: recompute the world point under the cursor every step so it stays
	# true through camera shake/roll; keyboard facing takes over when the mouse idles
	mouse_idle += STEP
	if mouse_aim and (mouse_idle < MOUSE_AIM_IDLE or lmb_held or rmb_held):
		player.mouse_aim = true
		player.aim_point = _mouse_to_world(mouse_screen)
	else:
		player.mouse_aim = false

	player.update()

	# Spawning
	if boss == null:
		spawn_timer += 1
		_step_director()
		var spawn_interval := int(float(maxi(80, 140 - level * 6)) * Game.total_mult("spawn_rate"))
		if setpiece == "" and spawn_timer > spawn_interval:
			spawn_timer = 0
			spawn_enemy()
			pu_drought += 1
			# ambient powerups: rarer now that enemies carry their own signature drops
			if randf() < 0.10 or pu_drought >= 8:
				pu_drought = 0
				var pu := PowerUp.new()
				var pool := ["weapon", "shield", "invincible", "speed", "xp", "health", "energy", "stamina"]
				pu.type = pool[randi() % pool.size()]
				pu.game = self  # G3.3b
				add_world(pu)
				powerups.append(pu)

	# Boss trigger
	if score >= next_boss_score and boss == null:
		boss_count += 1
		next_boss_score = score + boss_gap()
		match boss_count % 3:
			1:
				boss = BOSS_SOLSTICE.new()
			2:
				boss = BOSS_MERKABA.new()
			_:
				boss = BOSS_AEGIS.new()
		setpiece = ""          # boss appearance aborts any running set-piece
		setpiece_script = []
		boss.game = self
		add_world(boss)
		boss.setup(player.level)
		boss.hp = int(ceil(float(boss.hp) * Game.total_mult("enemy_hp")))
		boss.max_hp = boss.hp
		for e in enemies:
			e.queue_free()
		enemies.clear()
		play_sound("level_up")
		start_boss_music(((boss_count - 1) % 3) + 1)
		# boss entrance: warning + screen darkens + shake
		show_banner("WARNING", boss.boss_name + " APPROACHING", Color(1.0, 0.3, 0.35), 2.4, true)
		if world3d != null:
			world3d.pulse_stars(0.6)
		add_flash(Color(0.0, 0.0, 0.02), 0.55)
		add_shake(12.0)

	# Bullets
	for b in bullets.duplicate():
		if b.type == "homing_lance":
			b.homing_target = _nearest_target(b.position)
		b.update()
		# real bullet trail: drop a fading glow dot behind each shot
		if b.life > 0:
			spawn_trail(b.position, b.color(), 1.4, 22)
		var hit := false
		if boss != null and boss.check_hit(b.position, b.dmg, b.weapon_id):
			# charge shot pierces the boss
			if b.type != "charge":
				hit = true
			play_sound("break")
			spawn_sparks(b.position, Color(1.0, 0.9, 0.5), 3)
		# essence shards: shooting one collects it (charge pierces)
		for s in shards:
			if s.active and b.position.distance_to(s.position) < 20.0:
				_collect_shard(s)
				if b.type != "charge":
					hit = true
				break
		for e in enemies:
			if e.check_hit(b.position):
				play_sound("break")
				register_kill(10, e.position, Color(1.0, 0.6, 0.3))
				if e is WaveWall:
					# cell shattered — burst at the seam
					spawn_sparks(b.position, Color(1.0, 0.45, 0.45), 5)
					spawn_ring(b.position, Color(1.0, 0.5, 0.5), 6.0)
					spawn_shards(b.position, 1, 1)  # walls are fodder: one small shard
					# signature drop: shattering walls -> firepower
					if randf() < e.drop_chance:
						_spawn_drop(e.drop_type, b.position)
				if b.type == "charge":
					# piercing: damage and keep flying
					spawn_ring(e.position, Color(1.0, 0.95, 0.7), 10.0)
				else:
					hit = true
				if e is MerkabaMine and (e as MerkabaMine).generation == 0:
					for _k in 2:
						var m := MerkabaMine.new()
						m.generation = 1
						m.configure(1, player.level)
						add_world(m)
						enemies.append(m)
				if not e.active and not (e is WaveWall):
					e.queue_free()
					enemies.erase(e)
					play_sound("boom")
					add_shake(7.0)
					add_hit_stop(2)
					# G3.4: explosion light — pops the nearby real solids for a few frames
					if world3d != null:
						world3d.flash_light(e.position, Color(1.0, 0.72, 0.42), 0.06, 0.35, 0.65)
					player.add_xp(16 + player.level * 2)
					# essence drops (each enemy type pays its own value)
					spawn_shards(e.position, e.shard_base, 2)
					# golem splits into two darts on death
					if e is DodecaGolem:
						for _k in 2:
							var d := OctaDart.new()
							d.setup(player.level)
							d.game = self
							add_world(d)
							enemies.append(d)
							d.position = e.position + Vector2(randf_range(-12.0, 12.0), randf_range(-34.0, 34.0))
							d.base_y = d.position.y
					# signature powerup drop for this enemy type
					if randf() < e.drop_chance:
						_spawn_drop(e.drop_type, e.position)
					# sacred-geometry resource drops (energy/health/stamina); HARVEST raises the odds
					if randf() < 0.12 + 0.05 * Meta.rank_of("harvest"):
						var rpool := ["energy", "health", "stamina"]
						_spawn_drop(rpool[randi() % 3], e.position)
					# shockwave rings + white impact flash + colored burst
					spawn_ring(e.position, Color(1.0, 1.0, 1.0), 8.0)
					spawn_ring(e.position, Color(1.0, 0.0, 1.0), 14.0)
					spawn_sparks(e.position, Color(1.0, 0.8, 1.0), 6)
					for _k in 8:
						spawn_particle(e.position, Color(1.0, 1.0, 1.0))
					for _k in 18:
						spawn_particle(e.position, Color(1.0, 0.0, 1.0))
				if b.type != "charge":
					break
		if hit or b.life <= 0:
			b.queue_free()
			bullets.erase(b)

	# Enemies
	for e in enemies.duplicate():
		if e is TriangleChaser or e is MerkabaMine or e is StarNova \
				or e is PrismStriker or e is TetraBulwark or e is HexSkitter:
			e.update(player.position)
		else:
			e.update()
		if not e.active:
			e.queue_free()
			enemies.erase(e)
		elif player.invuln == 0 and player.invincible == 0 and e.check_col(player.position):
			if player.shield_hp > 0:
				player.shield_hp -= 1
				break_combo()   # getting hit costs you the streak
				player.invuln = 60
				play_sound("break")
				add_shake(10.0)
				add_hit_stop(4)
				add_flash(Color(1.0, 0.25, 0.25), 0.30)
				add_bloom_pulse(0.7)
				if not (e is WaveWall):
					e.queue_free()
					enemies.erase(e)
			else:
				_end_game(true)

	# Enemy bullets (hostile shots from StarNova)
	for eb in enemy_bullets.duplicate():
		eb.update(player.position)
		if eb.life <= 0:
			eb.queue_free()
			enemy_bullets.erase(eb)
			continue
		if player.invuln == 0 and player.invincible == 0 and eb.position.distance_to(player.position) < 18.0:
			eb.queue_free()
			enemy_bullets.erase(eb)
			play_sound("break")
			spawn_sparks(eb.position, Color(1.0, 0.4, 0.5), 4)
			if player.shield_hp > 0:
				player.shield_hp -= 1
				break_combo()   # enemy fire costs you the streak too
				player.invuln = 60
				add_shake(10.0)
				add_flash(Color(1.0, 0.25, 0.25), 0.30)
				add_bloom_pulse(0.7)
			else:
				_end_game(true)

	# Boss
	if boss != null:
		boss.update(player.position)
		if not boss.active:
			stop_boss_music()   # leitmotif fades out under the wave-clear swell
			var boss_weapon: String = boss.weapon_id
			var boss_pos: Vector2 = boss.position   # capture before freeing
			boss.queue_free()
			boss = null
			register_kill(1000, boss_pos, Color(1.0, 0.9, 0.4))
			level += 1
			# re-anchor the next boss to post-reward score so the payout
			# can't instantly summon the next one
			next_boss_score = score + boss_gap()
			Meta.save_autosave(self)  # wave-clear checkpoint
			play_sound("level_up")
			add_shake(20.0)
			add_hit_stop(8)
			add_bloom_pulse(2.0)
			# G3.4: the death throes get a real 3-D light burst + brief defocus
			dof_pulse = 0.85
			if world3d != null:
				world3d.flash_light(boss_pos, Color(1.0, 0.85, 0.5), 0.9, 1.0, 2.4)
			var banner_text := "WAVE %d" % level
			var banner_sub := "ENEMIES GROW STRONGER"
			var banner_col := Color(0.4, 1.0, 1.0)
			# new region every WAVES_PER_REGION waves: photos + palette crossfade
			var region_changed := false
			if bg != null and bg.region_for_wave(level) != bg.region_idx:
				bg.set_region(bg.region_for_wave(level))
				region_changed = true
				if world3d != null:
					world3d.set_region(bg.region_idx)
					world3d.pulse_stars(1.0)
				# region-family music change: crossfade + make the crossing felt
				var mov := bg.region_for_wave(level) % MUSIC_MOVEMENTS
				if mov != music_movement:
					set_movement(mov, MUSIC_FADE)
					duck_music(-9.0, 2.4)
					add_bloom_pulse(1.6)
					add_flash(Color(0.55, 0.9, 1.0), 0.4)
			if not Meta.is_weapon_unlocked(boss_weapon):
				Meta.unlock_weapon(boss_weapon)
				var wname: String = Game.BOSS_WEAPONS[boss_weapon]["name"]
				banner_text = "WAVE %d  -  %s ACQUIRED" % [level, wname]
				banner_sub = "equip it in the HANGAR"
				banner_col = Color(0.3, 0.8, 1.0)
			elif region_changed:
				banner_sub = "ENTERING THE %s" % bg.region_name()
			show_banner(banner_text, banner_sub, banner_col, 3.0, true)
			spawn_ring(Game.CENTER, Color(1.0, 1.0, 1.0), 12.0)
			spawn_ring(Game.CENTER, Color(1.0, 0.784, 0.0), 24.0)
			spawn_sparks(Game.CENTER, Color(1.0, 0.85, 0.4), 12)
			for _k in 120:
				spawn_particle(Game.CENTER, Color(1.0, 0.784, 0.0))
			# boss pays out: a ring of rich shards + a guaranteed rare drop
			spawn_shards(Game.CENTER, 8, 10, 80.0)
			_spawn_drop("invincible", Game.CENTER)
		elif player.invuln == 0 and player.invincible == 0 and boss.check_col(player.position):
			_end_game(false)

	# Powerups
	for pu in powerups.duplicate():
		if not pu.active:
			pu.queue_free()
			powerups.erase(pu)
			continue
		pu.update()
		if not pu.active:
			pu.queue_free()
			powerups.erase(pu)
			continue
		if player.has_mod("magnet"):
			var d: Vector2 = player.position - pu.position
			if d.length() < 280.0:
				pu.position += d.normalized() * 3.5
		if pu.check_collect(player.position):
			play_sound("powerup")
			play_sound("pickup")
			match pu.type:
				"shield":
					player.shield_hp = mini(player.shield_max, player.shield_hp + 1)
				"weapon":
					player.weapon_powerup += 1
					Meta.recompute(player)
				"invincible":
					player.invincible = 300
				"speed":
					player.stamina = player.stamina_max
					player.speed_boost = 300
				"xp":
					player.add_xp(50)
				"health":
					player.shield_hp = mini(player.shield_max, player.shield_hp + 1)
				"energy":
					player.chrono = minf(player.chrono_max, player.chrono + 40.0)
				"stamina":
					player.stamina = player.stamina_max
			pu.queue_free()
			powerups.erase(pu)

	# Essence shards: drift, magnet pull, collect
	for s in shards.duplicate():
		s.update()
		if not s.active:
			s.queue_free()
			shards.erase(s)
			continue
		if player.has_mod("magnet"):
			var d: Vector2 = player.position - s.position
			if d.length() < 260.0:
				s.position += d.normalized() * 3.0
		if s.check_collect(player.position):
			_collect_shard(s)

	# Particles
	for p in particles.duplicate():
		p.update()
		if p.life <= 0:
			p.queue_free()
			particles.erase(p)
