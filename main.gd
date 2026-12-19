extends Node2D

const STEP := 1.0 / 60.0

var state := "menu"
var player
var boss
var boss2  # second boss of a duo fight (level >= BOSS_DUO_LEVEL); null otherwise
var boss_count := 0
var fallen_bosses: Array = []  # N2: roster indices (0..7) of bosses killed THIS
							   # run - they may return as elite "fallen champions"
							   # (persisted in the autosave; cleared on start_game)
var fallen_feed := 0.0   # N2 v2: essence fed toward a forced fallen-champion visit
var hull_swaps := 0      # N9 v2: mid-run hull swaps this run (stats/tests)
# Daily seed run + local ghost replay (2026-12-17).
var daily_mode := false
var daily_key := ""
var daily_seed := 0
var daily_sim_tick := 0
var daily_play_ticks := 0
var daily_rec_frames: Array = []
var daily_saved := true
var daily_ghost_frames: Array = []
var daily_ghost_hull := "sierpinski"
var daily_ghost_score := 0
var daily_ghost_on := false
var daily_menu_key := ""
var daily_menu_best := -1   # ghost score for daily_menu_key, -1 = no ghost
var duo_count := 0  # duos fought so far - the FIRST duo is escort-free
var next_boss_score := 1400  # synced with Game.BOSS_FIRST
var next_boss_from := 0      # B13: score the current boss window STARTED at
							 # (run track charges against [from, to))
const BOSS_SOLSTICE := preload("res://boss.gd")
const BOSS_MERKABA := preload("res://boss_merkaba.gd")
const BOSS_AEGIS := preload("res://boss_aegis.gd")
# R8 roster (bosses 4-8)
const BOSS_HYDRA := preload("res://boss_hydra.gd")
const BOSS_TITAN := preload("res://boss_titan.gd")
const BOSS_PRISM := preload("res://boss_prism.gd")
const BOSS_CHOIR := preload("res://boss_choir.gd")
const BOSS_MONOLITH := preload("res://boss_monolith.gd")
var bullets: Array = []
var enemies: Array = []
var blackholes: Array = []  # Singularity drops: self-driven black holes
var elite_toasted := false  # B6: one "ELITE VARIANT" toast per run
const WARP_DUR := 3.4       # wormhole transition length, seconds (phases in hud._draw_warp)
const PLAYER_SPAWN_X := 220.0   # run-start / level-transition respawn column (arena px)
const FLOOR_CRUISE := 2.2       # px/step deck cruise when no wall sweeps; bosses park the deck
var warp_t := 0.0           # wormhole transition clock (boss kill -> next level)
var warp_banner: Array = [] # wave banner held back until the blackout phase
var warp_banner_done := true
var warp_pos_done := true   # ship reset fires once, during the blackout (see step_game)
var tut_show := ""          # one-time tutorial card currently on screen
var tut_queue: Array = []   # tutorial ids waiting to be shown
var tut_at := 0             # wall-clock ms the current card opened
var hint_index := 0         # #37: selected row on the HINTS re-read screen
var challenge_index := 0    # #24: selected row on the CHALLENGE RULES screen
var tut_wipe_level := 0     # #37: wave of the last wipe (game over)
var tut_wipe_count := 0     # #37: wipes on that wave in a row
var tut_retrigger := ""     # #37: hint re-armed by 2 wipes, shown on resume
# #12 level-up choice card: owed picks, current 3-buff offer, selected index,
# and a deterministic test hook that pins the offer (like elite_force).
const LEVELUP_GRACE_MS := 450  # card ignores input right after it opens
var levelup_pending := 0
var levelup_choices: Array = []
var levelup_index := 0
var levelup_force: Array = []
var levelup_at := 0         # wall-clock ms the current card opened
var elite_force := ""       # B6 test hook: pin the elite kind, "" = roll
var elite_affix_force := "" # #15 test hook: pin the elite affix (with an elite)
# Boss-entrance transition: enemies caught on screen when a boss arrives are
# handed here instead of being poofed instantly - they glide off the right
# edge while fading, then free themselves. See the boss-trigger block.
var dispersing: Array = []
var powerups: Array = []
var fuel_pickups: Array = []  # R5b: floating boss-weapon fuel cells
var particles: Array = []
var shards: Array = []
var enemy_bullets: Array = []
var run_essence := 0  # essence collected this run (for the game-over screen)
var last_continue_cost := 0  # essence paid for the most recent bought continue (0 = free)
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
# B12: the director/music MIX brains live in spawn_director.gd / music_director.gd
# (decisions + tuning constants); this file keeps all the state and the tick.
const SpawnDirector := preload("res://spawn_director.gd")
const DailyRun := preload("res://daily_run.gd")
const MusicDirector := preload("res://music_director.gd")
var spawn_dir: SpawnDirector
var music_dir: MusicDirector
var tactics: EnemyTactics # N7: the enemy tactics brain (squads, flanks, volleys, retreat)
var sfx: Dictionary = {}
var sfx_pool: Dictionary = {}   # B10: name -> Array[AudioStreamPlayer] timbre variants
var acc := 0.0
var hud: Hud
var music_player: AudioStreamPlayer
var music_player_b: AudioStreamPlayer
var music_active: AudioStreamPlayer
var music_tracks: Array = []
var music_movement := 0
var music_tween: Tween
# Lobby: dedicated hub track for the menu/hangar/gameover screens (set_lobby)
var lobby_stream: AudioStreamWAV = null
var in_lobby := false
# --- boss music: two dedicated players (music_player/_b stay reserved for the
# region movements so the two systems never fight over the crossfade) ---
var music_boss_a: AudioStreamPlayer
var music_boss_b: AudioStreamPlayer
var music_boss_active := 0     # 0 = slot a playing, 1 = slot b playing
var boss_music_idx := -1       # 1..3 while a boss leitmotif is live, -1 otherwise
var boss_tween: Tween
# B12: music tuning constants moved to music_director.gd; aliased here so
# every existing reference keeps working.
const MUSIC_MOVEMENTS := MusicDirector.MUSIC_MOVEMENTS
const MUSIC_VOL := MusicDirector.MUSIC_VOL
const MUSIC_FADE := MusicDirector.MUSIC_FADE
var music_on := true
# B2: 0-100 sliders for master / music / SFX (settings.json, default 100).
# Mapped to bus offsets as a quadratic taper from VOL_DB_FLOOR up to 0 dB;
# the AudioBus trims are added on top, so 100 = the mix exactly as tuned.
const VOL_DB_FLOOR := -60.0
# #4 (2026-12-16): settings model + overlay UI live in settings_ui.gd; main
# forwards the old property names so existing call sites and tests keep working.
const _SettingsUIScript = preload("res://settings_ui.gd")
var settings_ui = null
# #30 (ROADMAP S2): shop acts live in shop_ui.gd (split out of main.gd)
const _ShopUIScript = preload("res://shop_ui.gd")
var shop_ui = null
var vol_master: int:
	get: return settings_ui.vol_master if settings_ui != null else 100
	set(v):
		if settings_ui != null:
			settings_ui.vol_master = v
var vol_music: int:
	get: return settings_ui.vol_music if settings_ui != null else 100
	set(v):
		if settings_ui != null:
			settings_ui.vol_music = v
var vol_sfx: int:
	get: return settings_ui.vol_sfx if settings_ui != null else 100
	set(v):
		if settings_ui != null:
			settings_ui.vol_sfx = v
# M1: adaptive intensity. Each generated movement has a "heat" stem (same
# chords/tempo/loop length, hotter arrangement - the boss a/b contract) that
# fades up over the base while the field is dangerous. Slot 0 (the handmade
# music.wav) has no stem: region 0 stays calm.
var heat_player: AudioStreamPlayer
var heat_tracks: Array = []   # parallel to music_tracks; slot 0 is null
var heat_on := false
var heat_level := 0.0         # smoothed 0..1 follower for the crossfade
# --- ROADMAP §2 (#27/#29/#30): presentation-only state ---
var damage_vignette := 0.0    # #29: red edge pulse after hull/shield damage (0..1)
var boss_phase_kick := 0.0    # #29: chromatic kick on boss phase changes (0..1)
var minimal_hud := false      # #30: F10 clean-shot HUD toggle
var particle_budget := 1.0    # #27: cosmetic particle budget from smoothed FPS
var _particle_budget_i := 0
var _particle_fps := 60.0
# Overlapping voices allowed per SFX (item 6): at max_polyphony 1 (the default)
# rapid fire restarts the shot and clips its tail; sized per sound as
# length / shortest trigger gap, rounded up.
const POLYPHONY := {"shoot": 4, "enemy_shot": 3, "essence": 3, "boom": 2, "break": 2, "hit": 3, "pickup": 2, "parry": 2, "powshot": 2}
# B10 (T13): SFX variation pools. Frequent sounds get pre-rendered timbre
# alternates (noise synths re-seed per render); every listed sound also gets
# per-play pitch jitter unless the caller passes an explicit pitch (combo keeps
# its exact chain pitch). `denied` is deliberately jitter-free: UI feedback
# should stay consistent.
const SFX_VARIANTS := {"boom": 3, "break": 3, "hit": 3, "pickup": 3, "crash": 2}
const SFX_JITTER := {"shoot": 0.06, "boom": 0.045, "break": 0.05, "pickup": 0.06,
	"essence": 0.05, "enemy_shot": 0.08, "buy": 0.04, "powerup": 0.035,
	"charge_ready": 0.03, "charge_shot": 0.04, "crash": 0.05, "dash": 0.06,
	"hit": 0.05, "level_up": 0.02}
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
# Autosave policy: the run is checkpointed at in-run events (wave clear, death,
# continue) and every AUTOSAVE_INTERVAL seconds of ACTIVE play. Menu navigation
# (pause, hangar, resume) is never a save trigger, so opening menus or starting
# a new game can't clobber the last checkpoint.
const AUTOSAVE_INTERVAL := 30.0
var autosave_t := 0.0
# --- mouse controls (twin-stick): cursor aims, LMB fires/charges; RMB is reserved
# for R1's shield projection (R2 removed the old chrono mirror) ---
var mouse_screen := Vector2.ZERO   # cursor in window coordinates (for the HUD crosshair)
var mouse_aim := false             # engaged once the mouse moves during a run
var joy_axes := {}                 # gamepad pass: axis -> -1/0/1 edge latch
var mouse_seen := false            # any mouse motion at all (enables cursor hiding)
var mouse_idle := 99.0             # seconds since last mouse activity
var mouse_mode_cur := Input.MOUSE_MODE_VISIBLE  # cached Input.mouse_mode (R6)
var fullscreen_on: bool:
	get: return settings_ui.fullscreen_on if settings_ui != null else false
	set(v):
		if settings_ui != null:
			settings_ui.fullscreen_on = v
# #4 (2026-12-16): per-monitor fullscreen bounds. Keyed by monitor index
# ("0", "1", ...) -> {"x", "y", "w", "h"} windowed rect remembered when that
# monitor enters fullscreen; turning fullscreen off restores that monitor's
# rect (falls back to the 1280x720 window if none was saved). Persisted in
# settings.json as "monitor_bounds".
var monitor_bounds := {}
var _fs_screen := -1   # monitor the current fullscreen session went to (-1 = none)
var screen_s := 1.0                # world->window fit scale (cam zoom + HUD scale)
# P1: true-3-D arena mode. World renders on a real floor plane under a fixed
# angled camera (world3d.mode_3d); the 2-D world canvas (bt_quad) is hidden.
# Flip to false to fall back to the legacy 2.5-D projection + canvas.
var p1_3d := true
var last_win_size := Vector2i.ZERO # window-size watcher (resize / fullscreen toggle)
const SETTINGS_PATH := "user://settings.json"
# --- graphics settings (persisted in settings.json, edited in the SETTINGS overlay) ---
var set_bloom: bool:
	get: return settings_ui.bloom if settings_ui != null else true
	set(v):
		if settings_ui != null:
			settings_ui.bloom = v
var set_shake: bool:
	get: return settings_ui.shake if settings_ui != null else true
	set(v):
		if settings_ui != null:
			settings_ui.shake = v
var set_particles: bool:
	get: return settings_ui.particles if settings_ui != null else true
	set(v):
		if settings_ui != null:
			settings_ui.particles = v
var set_nebulae: bool:
	get: return settings_ui.nebulae if settings_ui != null else true
	set(v):
		if settings_ui != null:
			settings_ui.nebulae = v
var set_fps_cap: int:
	get: return settings_ui.fps_cap if settings_ui != null else 0
	set(v):
		if settings_ui != null:
			settings_ui.fps_cap = v
var set_palette_idx: int:
	get: return settings_ui.palette_idx if settings_ui != null else 0
	set(v):
		if settings_ui != null:
			settings_ui.palette_idx = v
const FPS_CAPS = _SettingsUIScript.FPS_CAPS
var set_tutorial: bool:
	get: return settings_ui.tutorial if settings_ui != null else true
	set(v):
		if settings_ui != null:
			settings_ui.tutorial = v
# #1 (2026-12-16): boot self-checks. autoload_problems = config issues found by
# validate_autoloads() at launch ([] = healthy); watchdog_repairs = save files
# repaired by Meta.boot_watchdog() at launch.
var autoload_problems: Array = []
var watchdog_repairs: Array = []
const SETTINGS_OPTS = _SettingsUIScript.SETTINGS_OPTS
var settings_index: int:
	get: return settings_ui.settings_index if settings_ui != null else 0
	set(v):
		if settings_ui != null:
			settings_ui.settings_index = v
var settings_back: String:
	get: return settings_ui.settings_back if settings_ui != null else "menu"
	set(v):
		if settings_ui != null:
			settings_ui.settings_back = v
# tree cursor on the save/load screen: each save slot is a branch whose
# sub-nodes are the autosaves taken during runs saved into that slot, plus the
# general autosave lane (0) used by runs that were never saved to a slot
var tree_index := 0
var lmb_held := false
var rmb_held := false
# R7: CONTROLS remap sub-page state (lives inside the settings overlay)
var ctrl_page: bool:
	get: return settings_ui.ctrl_page if settings_ui != null else false
	set(v):
		if settings_ui != null:
			settings_ui.ctrl_page = v
var ctrl_index: int:
	get: return settings_ui.ctrl_index if settings_ui != null else 0
	set(v):
		if settings_ui != null:
			settings_ui.ctrl_index = v
var ctrl_capture: bool:
	get: return settings_ui.ctrl_capture if settings_ui != null else false
	set(v):
		if settings_ui != null:
			settings_ui.ctrl_capture = v
var ctrl_msg: String:
	get: return settings_ui.ctrl_msg if settings_ui != null else ""
	set(v):
		if settings_ui != null:
			settings_ui.ctrl_msg = v
var ctrl_slot: int:
	get: return settings_ui.ctrl_slot if settings_ui != null else 0
	set(v):
		if settings_ui != null:
			settings_ui.ctrl_slot = v
const MOUSE_AIM_IDLE := 2.5        # keyboard facing takes over after this much mouse silence
var equip_index := 0
var build_index := 0   # #22: selected build-locker slot in the loadout screen
var hangar_from_title := false  # hangar opened from the title (no live run behind it)
var pu_drought := 0
var shop_index := 0
var shop_scroll := 0.0  # 2026-12-14: the shop outgrew one screenful — hud scrolls content under a fixed header/footer
var menu_mode := "main"  # "main" | "shop" | "load" | "save"
var menu_index := 0
var confirm_opt := ""  # option awaiting a second press (destructive actions)
var weapon_menu_index := 0
var hull_menu_index := 0  # N9: hull-frame picker cursor (title hangar)
var pilot_menu_index := 0  # CHAR1: pilot picker cursor (title hangar)
var last_essence_earned := 0
# #23: end-of-run summary + sparkline + personal-best (PB) toast
const RUN_HIST_MAX := 80          # score samples kept for the gameover sparkline
const RUN_HIST_STEP := 60         # fixed steps between samples (1 s)
const PB_TOAST_DUR := 3.2         # gameover PB toast lifetime (seconds)
var score_hist: Array[int] = []   # per-second score snapshots (compressed past MAX)
var run_seconds := 0              # whole seconds of active play this run
var last_run_summary := {}        # built at game over; HUD renders it + sparkline
var last_run_pb := false          # this run beat the previous saved best
var pb_toast_text := ""
var pb_toast_t := 0.0
var pb_toast_dur := PB_TOAST_DUR
var run_prev_best := 0            # saved best when the run began (live PB toast)
var pb_crossed := false           # live PB toast fired once per run
var banner_text := ""
var banner_sub := ""
var banner_col := Color.WHITE
var banner_t := 0.0
var banner_dur := 2.0
# small top-of-screen toast for autosave notices — deliberately NOT the giant
# centre banner (that stays reserved for waves / bosses / warnings)
var toast_text := ""
var toast_col := Color.WHITE
var toast_t := 0.0
var toast_dur := 2.0
var time_scale := 1.0
var play_tick := 0   # B8: fixed-step second counter feeding Rec playtime
var phantom_fire_cd := 0   # F4: fixed-step countdown for the phantom volley
var lives := 3
var continues := 3
var chrono_active := false
var chrono_on := false       # R2: the TOGGLE state — set by pressing F, cleared at 0 / leaving the game
# #8: shield-break slow-mo beat (see _shield_break_beat / slowmo_target)
var break_slowmo_t := 0.0
var break_slowmo_count := 0   # triggered beats (tests / stats)
# #16: boss death cinematic beat (0.3 s slow-mo + shard burst)
var boss_cine_t := 0.0
var boss_cine_count := 0   # triggered beats (tests / stats)
# #16: boss entrance name-card (drawn by the HUD over the play field)
var boss_card_name := ""
var boss_card_sub := ""
var boss_card_col := Color(1.0, 0.82, 0.35)
var boss_card_t := 0.0
var boss_card_dur := 2.4
var boss_card_count := 0   # cards shown (tests / stats)
# #17: soft dynamic difficulty band + pacing debug overlay (F3)
var dda_rating := 1.0
var dda_kill_count := 0
var pacing_debug := false
# #19: Hyper density patterns — shot counter for the ring-bloom cadence
var hyper_shot_count := 0
# #20: essence shard pickup streak
var shard_streak := 0
var shard_streak_t := 0.0
var shard_streak_best := 0
# #21: support powerup timers — orbital drone + static field
var drone_t := 0.0
var drone_angle := 0.0
var drone_fire_cd := 0
var drone_fire_total := 0
var field_t := 0.0
var field_tick := 0
var field_zap_total := 0
var chrono_blend := 0.0   # 0..1 smoothed fade for the bullet-time look
# #10: chrono kill-streak refund + time-trail afterimages
var chrono_trail_tick := 0
var chrono_refund_total := 0.0   # chrono units refunded by kills this run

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
# Tuned 2026-12-09: bosses appeared too early - base/step/cap now live in
# Game (BOSS_GAP_*) and are roughly double the old values.
func boss_gap() -> int:
	return mini(Game.BOSS_GAP_CAP, Game.BOSS_GAP_BASE + Game.BOSS_GAP_STEP * level)

# --- #17 (2026-12-16): soft dynamic difficulty band ---------------------------
# The band is a plain multiplier in [DDA_MIN, DDA_MAX] that starts at 1.0 every
# run. Kills push it up, a lost life drops it, a boss kill pushes it up. It
# feeds only regular-enemy hp and the spawn interval (never boss hp/rewards).
func dda_hp_mult() -> float:
	return clampf(dda_rating, Game.DDA_MIN, Game.DDA_MAX)

func dda_spawn_mult() -> float:
	return clampf(dda_rating, Game.DDA_MIN, Game.DDA_MAX)

# Steps between ambient spawns at the current level and band (higher band ->
# shorter wait, lower band -> longer breather). Always at least 1 step.
func spawn_interval_steps() -> int:
	var base := float(maxi(80, 140 - level * 6)) * Game.total_mult("spawn_rate") / maxf(dda_spawn_mult(), 0.01)
	return maxi(1, int(base))

func _dda_reset() -> void:
	dda_rating = 1.0
	dda_kill_count = 0

func _dda_note_kill() -> void:
	dda_kill_count += 1
	if dda_kill_count % Game.DDA_KILL_STEP == 0:
		dda_rating = clampf(dda_rating + Game.DDA_RISE, Game.DDA_MIN, Game.DDA_MAX)

func _dda_note_life_lost() -> void:
	dda_rating = clampf(dda_rating - Game.DDA_LIFE_DROP, Game.DDA_MIN, Game.DDA_MAX)

func _dda_note_boss_kill() -> void:
	dda_rating = clampf(dda_rating + Game.DDA_BOSS_RISE, Game.DDA_MIN, Game.DDA_MAX)

func register_kill(base_points: int, at: Vector2, col: Color) -> void:
	_dda_note_kill()   # #17: kills nudge the difficulty band up
	combo += 1
	combo_timer = COMBO_WINDOW
	combo_pop = 1.0
	combo_max = maxi(combo_max, combo)
	_refund_chrono_on_kill()   # #10: kills during bullet-time give drain back
	score += base_points * combo_mult()
	# B8: chains and score peaks feed the RECORD's achievements live
	Rec.peak("combo_peak", combo)
	Rec.peak("score_peak", score)
	# R3: sanity-clamp so score can never overflow or run away
	score = mini(score, Game.SCORE_CAP)
	# #23: live PB toast the one time this run passes the saved personal best
	if not pb_crossed and run_prev_best > 0 and score > run_prev_best:
		pb_crossed = true
		show_toast("NEW PERSONAL BEST  %d" % score, Color(1.0, 0.85, 0.3), 2.4)
		play_sound("level_up")
	# pitch climbs with the chain so escalation is audible, not just numeric
	play_sound("combo", lerpf(0.85, 1.6, clampf(float(combo) / 35.0, 0.0, 1.0)))
	# P6: the arena rim answers every kill - small fry a flick, bosses a flare
	if world3d != null:
		world3d.rim_flash(clampf(0.18 + float(base_points) / 3000.0, 0.0, 1.2))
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
# Slice C: hangar diorama - 3-D hull showcase parked behind the hangar menu
# (title hangar only; main parks it at z -90, above bg3d_rect, under world+HUD)
var diorama_vp: SubViewport = null
var diorama_rect: TextureRect = null
var diorama: Node3D = null
var _diorama_hull := ""
var atmo: Atmosphere        # foreground veils + boost warp streaks (G1 items 3+4)

func _ready() -> void:
	randomize()
	# #1: boot self-checks - loud warnings on a broken autoload config, then
	# heal a corrupt save from its last-good backup (silent unless it healed).
	autoload_problems = validate_autoloads()
	for p in autoload_problems:
		push_warning("AUTOLOAD CHECK: " + str(p))
	watchdog_repairs = Meta.boot_watchdog()
	# #4: the settings model + overlay UI now lives in its own script node
	settings_ui = _SettingsUIScript.new()
	shop_ui = _ShopUIScript.new()
	shop_ui.game = self
	settings_ui.game = self
	add_child(settings_ui)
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
	# M1: the heat stem rides a third player on the music bus; its volume
	# follows the danger follower in _update_music_heat (-60 = silent).
	heat_player = AudioStreamPlayer.new()
	heat_player.name = "MusicHeat"
	heat_player.bus = AudioBus.MUSIC_BUS
	heat_player.volume_db = -60.0
	add_child(heat_player)
	_init_boss_music_players()
	# B12: construct the decision brains (back-reference to this node)
	spawn_dir = SpawnDirector.new()
	spawn_dir.game = self
	music_dir = MusicDirector.new()
	music_dir.game = self
	music_active = music_player
	_init_music_tracks()
	music_player.stream = music_tracks[0]
	music_movement = 0
	music_player.play()
	_apply_volumes()   # B2: push saved slider values onto the buses (setup done above)
	_refresh_daily_menu()
	_setup_world3d.call_deferred()
	var defs := {
		"shoot": Sfx.shoot(),
		"boom": Sfx.boom(),
		"break": Sfx.break_hit(),
		"hit": Sfx.hit(),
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
		"powshot": Sfx.powshot(),   # 2026-12-14: shooting a powerup drop
		"combo": Sfx.combo(),
		"enemy_shot": Sfx.enemy_shot(),
		"parry": Sfx.parry(),              # #8: perfect-parry chime
		"hole": Sfx.hole(),                # #36: singularity unfold groan
		"hole_collapse": Sfx.hole_collapse(),  # #36: collapse gulp + thump
		"ship_death": Sfx.ship_death(),        # N5: deep hull-collapse death boom
		"ui_hover": Sfx.ui_hover(),            # #31: menu hover tick
		"ui_click": Sfx.ui_click(),            # #31: menu confirm click
		"hole_infall": Sfx.hole_infall(),      # #36: singularity infall groan
	}
	for k in defs:
		var sp := AudioStreamPlayer.new()
		sp.stream = defs[k]
		sp.set_meta("base_stream", sp.stream)
		sp.volume_db = -6.0
		sp.bus = AudioBus.SFX_BUS
		# voices overlap instead of cutting each other off (item 6); the
		# Sfx-bus limiter keeps the additive stack from clipping
		sp.max_polyphony = POLYPHONY.get(k, 1)
		add_child(sp)
		sfx[k] = sp
	# B10: bake timbre-variant pools — entry [0] is always the base player from
	# `sfx`, so anything reaching for sfx[n] keeps working unchanged.
	for n in SFX_VARIANTS:
		if not sfx.has(n):
			continue
		var arr: Array = [sfx[n]]
		for v in range(1, int(SFX_VARIANTS[n])):
			var vp := AudioStreamPlayer.new()
			vp.stream = Sfx.variant(String(n))
			vp.set_meta("base_stream", vp.stream)
			vp.volume_db = -6.0
			vp.bus = AudioBus.SFX_BUS
			vp.max_polyphony = POLYPHONY.get(n, 1)
			add_child(vp)
			arr.append(vp)
		sfx_pool[n] = arr
	_load_settings()
	_apply_gfx()
	if bg != null:
		bg.photos_on = set_nebulae
	if fullscreen_on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	apply_display()

func _notification(what: int) -> void:
	# window closed: keep the last state recoverable — but ONLY when a run is
	# live. Closing from the title/hangar menu must never clobber the autosave
	# (e.g. a fresh NEW GAME's zero state must not erase the last run).
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Rec.save_records()   # B8: cheap insurance for pending unlocks
		if (state == "game" or state == "paused" or state == "levelup") and player:
			Meta.save_autosave(self)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# alt-tab / win-key away (or minimized): checkpoint + pause so the run
		# is safe while the window is unlocked
		if state == "game" and player:
			player.charging = false
			player.charge = 0.0
			_cancel_sec_charge()  # R5c: a wound secondary never fires post-alt-tab
			Rec.save_records()   # B8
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
	bt_mat.set_shader_parameter("chroma", 0.0) # #29: boss phase chromatic kick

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

# P1: 3-D mode. Everything the game renders lives inside the world3d SubViewport
# (bg3d_vp) — the old bullet-time SubViewport is retired because the 3-D scene is
# the world now; the grade shader moves onto that render in G4e.
func add_world3d(n: Node) -> void:
	if world3d != null:
		world3d.add_child(n)
	else:
		add_child(n)

# --- #1 autoload config validation at boot -----------------------------------
# Checks the three config autoloads (Game / Meta / Controls) are present and
# self-consistent, so a half-edited table or a missing autoload fails loud at
# launch instead of mid-run. Optional args let tests pass stubs; defaults read
# the live autoload nodes. Returns a list of problem strings ([] = healthy).
func validate_autoloads(g = null, m = null, c = null) -> Array:
	var out: Array = []
	if g == null:
		g = get_node_or_null("/root/Game")
	if m == null:
		m = get_node_or_null("/root/Meta")
	if c == null:
		c = get_node_or_null("/root/Controls")
	if g == null:
		out.append("MISSING AUTOLOAD: Game")
	if m == null:
		out.append("MISSING AUTOLOAD: Meta")
	if c == null:
		out.append("MISSING AUTOLOAD: Controls")
	if g != null:
		var aff = g.BOSS_AFFIXES
		if typeof(aff) != TYPE_DICTIONARY or aff.is_empty():
			out.append("Game.BOSS_AFFIXES IS EMPTY OR MALFORMED")
		else:
			for k in aff:
				var row = aff[k]
				if typeof(row) != TYPE_DICTIONARY or not row.has("name") or not row.has("desc"):
					out.append("Game.BOSS_AFFIXES[%s] MISSING name/desc" % str(k))
		var hulls = g.SHIP_HULLS
		if typeof(hulls) != TYPE_ARRAY or hulls.is_empty():
			out.append("Game.SHIP_HULLS IS EMPTY OR MALFORMED")
		else:
			var seen_h := {}
			for h in hulls:
				if typeof(h) != TYPE_DICTIONARY or str(h.get("id", "")) == "":
					out.append("Game.SHIP_HULLS HAS A ROW WITHOUT id")
				elif seen_h.has(str(h["id"])):
					out.append("Game.SHIP_HULLS DUPLICATE id: %s" % str(h["id"]))
				else:
					seen_h[str(h["id"])] = true
		var buffs = g.LEVEL_BUFFS
		if typeof(buffs) != TYPE_DICTIONARY or buffs.is_empty():
			out.append("Game.LEVEL_BUFFS IS EMPTY OR MALFORMED")
		else:
			for k in buffs:
				var b = buffs[k]
				if typeof(b) != TYPE_DICTIONARY or not b.has("name"):
					out.append("Game.LEVEL_BUFFS[%s] MISSING name" % str(k))
	if m != null:
		var ups = m.UPGRADES
		if typeof(ups) != TYPE_ARRAY or ups.is_empty():
			out.append("Meta.UPGRADES IS EMPTY OR MALFORMED")
		else:
			var seen_u := {}
			for u in ups:
				if typeof(u) != TYPE_DICTIONARY:
					out.append("Meta.UPGRADES HAS A NON-TABLE ROW")
					continue
				var id := str(u.get("id", ""))
				if id == "":
					out.append("Meta.UPGRADES ROW MISSING id")
				elif seen_u.has(id):
					out.append("Meta.UPGRADES DUPLICATE id: %s" % id)
				seen_u[id] = true
				if int(u.get("max", 0)) < 1:
					out.append("Meta.UPGRADES[%s] max < 1" % id)
				if int(u.get("base", 0)) < 1:
					out.append("Meta.UPGRADES[%s] base < 1" % id)
	if c != null:
		var page = c.PAGE
		var defs = c.DEFAULTS
		if typeof(page) != TYPE_ARRAY or page.is_empty():
			out.append("Controls.PAGE IS EMPTY OR MALFORMED")
		if typeof(defs) != TYPE_DICTIONARY or defs.is_empty():
			out.append("Controls.DEFAULTS IS EMPTY OR MALFORMED")
		if typeof(page) == TYPE_ARRAY and typeof(defs) == TYPE_DICTIONARY:
			var seen_a := {}
			for row in page:
				if typeof(row) != TYPE_ARRAY or row.size() < 2:
					out.append("Controls.PAGE HAS A MALFORMED ROW")
					continue
				var a := str(row[0])
				if seen_a.has(a):
					out.append("Controls.PAGE DUPLICATE action: %s" % a)
				seen_a[a] = true
				if not defs.has(a):
					out.append("Controls.DEFAULTS MISSING action: %s" % a)
			for a in defs:
				if not seen_a.has(str(a)):
					out.append("Controls.DEFAULTS action NOT IN PAGE: %s" % str(a))
				var arr = defs[a]
				if typeof(arr) != TYPE_ARRAY or arr.is_empty():
					out.append("Controls.DEFAULTS[%s] HAS NO BINDINGS" % str(a))
					continue
				for b in arr:
					if typeof(b) != TYPE_DICTIONARY or not b.has("kind") or not b.has("code"):
						out.append("Controls.DEFAULTS[%s] HAS A MALFORMED BINDING" % str(a))
						continue
					var kind := str(b.get("kind", ""))
					if not [c.K_KEY, c.K_MOUSE, c.K_PAD, c.K_AXIS].has(kind):
						out.append("Controls.DEFAULTS[%s] UNKNOWN BINDING KIND: %s" % [str(a), kind])
					if kind == c.K_AXIS and not [-1, 1].has(int(b.get("dir", 0))):
						out.append("Controls.DEFAULTS[%s] AXIS BINDING NEEDS dir -1/1" % str(a))
	return out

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
	if diorama_vp:
		diorama_vp.size = ws
	if diorama_rect:
		diorama_rect.size = Vector2(ws)
	if cam:
		cam.zoom = Vector2(s, s)
		cam_zoom_base = s
	if hud:
		hud.scale = Vector2(s, s)
		hud.position = Vector2((float(ws.x) - float(Game.WIDTH) * s) * 0.5, \
				(float(ws.y) - float(Game.HEIGHT) * s) * 0.5)

func toggle_fullscreen() -> void:
	set_fullscreen(not fullscreen_on)

# #29: decay presentation pulses (vignette + boss chromatic kick).
func decay_presentation(delta: float) -> void:
	if damage_vignette > 0.0:
		damage_vignette = maxf(0.0, damage_vignette - delta * 2.6)
	if boss_phase_kick > 0.0:
		boss_phase_kick = maxf(0.0, boss_phase_kick - delta * 2.4)

# #25: F4 wireframe/perf toggle (delegates to world3d).
func toggle_wireframe() -> bool:
	if world3d == null:
		return false
	return bool(world3d.toggle_wireframe())

# #30: F10 minimal-HUD clean-shot toggle.
func toggle_minimal_hud() -> bool:
	minimal_hud = not minimal_hud
	return minimal_hud

# N9 v2: mid-run hull swap. Rebuilds the 3-D proxy with the new fractal frame,
# recomputes stats (hull shield trait included) and keeps current hp clamped.
func swap_ship_hull(id: String) -> bool:
	if state != "game" or player == null:
		return false
	if not player.apply_hull_swap(id):
		return false
	Meta.ship_hull = id
	if world3d != null:
		world3d.unregister_entity(player)
		world3d.register_entity_as(player, "ship", 60.0)
	Meta.recompute(player)
	player.shield_hp = mini(player.shield_hp, player.shield_max)
	player.proj_hp = minf(player.proj_hp, player.proj_max)
	hull_swaps += 1
	spawn_ring(player.position, Color(1.0, 0.85, 0.35), 10.0)
	spawn_sparks(player.position, Color(1.0, 0.85, 0.35), 8)
	play_sound("powerup")
	show_toast("HULL SWAPPED - %s" % Game.hull_name(id), Color(1.0, 0.85, 0.35), 1.8)
	return true

func cycle_ship_hull() -> bool:
	if player == null:
		return false
	var n: int = Game.SHIP_HULLS.size()
	var ci := 0
	for i in n:
		if str(Game.SHIP_HULLS[i]["id"]) == player.hull:
			ci = i
			break
	return swap_ship_hull(str(Game.SHIP_HULLS[(ci + 1) % n]["id"]))

func set_fullscreen(on: bool) -> void:
	var headless := DisplayServer.get_name() == "headless"
	if on and not fullscreen_on:
		# #4: remember the windowed rect on the monitor we are leaving
		var scr := 0
		if not headless:
			scr = DisplayServer.window_get_current_screen()
			var pos := DisplayServer.window_get_position()
			var sz := DisplayServer.window_get_size()
			if sz.x > 0 and sz.y > 0:
				monitor_bounds[str(scr)] = {"x": pos.x, "y": pos.y, "w": sz.x, "h": sz.y}
		_fs_screen = scr
	fullscreen_on = on
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# #4: restore the windowed bounds remembered for that monitor
		var b: Dictionary = {}
		if _fs_screen >= 0:
			var got = monitor_bounds.get(str(_fs_screen), {})
			if got is Dictionary:
				b = got
		if not b.is_empty() and int(b.get("w", 0)) > 0 and int(b.get("h", 0)) > 0:
			DisplayServer.window_set_size(Vector2i(int(b.get("w", Game.WIDTH)), int(b.get("h", Game.HEIGHT))))
			DisplayServer.window_set_position(Vector2i(int(b.get("x", 0)), int(b.get("y", 0))))
		else:
			DisplayServer.window_set_size(Vector2i(Game.WIDTH, Game.HEIGHT))
		_fs_screen = -1
	_save_settings()

func _load_settings() -> void:
	if settings_ui != null:
		settings_ui.load_settings()

func _save_settings() -> void:
	if settings_ui != null:
		settings_ui.save_settings()

# Push the graphics toggles into the engine: glow on/off + frame-rate cap.
func _apply_gfx() -> void:
	if settings_ui != null:
		settings_ui.apply_gfx()

# Push the grade + radial center into the shader every frame. Cheap: three
# parameter writes, and skipped entirely while blend is zero.
func _update_bullet_time() -> void:
	if bt_mat == null:
		return
	if bt_quad != null:
		# P1: quad follows the active world render (2-D canvas retired in floor mode)
		bt_quad.texture = bg3d_vp.get_texture() if p1_3d else bt_vp.get_texture()
	# #29: boss phase chromatic kick (independent of bullet-time blend)
	var ck := clampf(boss_phase_kick, 0.0, 1.0) * 0.010
	if absf(float(bt_mat.get_shader_parameter("chroma")) - ck) > 0.00005:
		bt_mat.set_shader_parameter("chroma", ck)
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

# Small unobtrusive notice (top of screen), drawn by the HUD. Used for
# autosave checkpoints so they never fight with the wave/boss banners.
func show_toast(text: String, col: Color, dur: float = 2.0) -> void:
	toast_text = text
	toast_col = col
	toast_dur = dur
	toast_t = dur

func add_hit_stop(n: int) -> void:
	hit_stop_frames = maxi(hit_stop_frames, n)
	# P6: hit-stop is felt by the floor cam too - bigger stops punch harder
	if world3d != null and world3d.mode_3d:
		world3d.impact_kick(minf(1.0, 0.3 + float(n) / 8.0))

# --- #8 (2026-12-16): shield-break slow-mo beat --------------------------------
# A short automatic slow window when a shield layer collapses (last AEGIS /
# overshield pip eaten, or the deflector arc burning out). Free: the chrono
# meter and chrono toggle are untouched, and it only runs during play.
func break_slowmo_active() -> bool:
	return state == "game" and break_slowmo_t > 0.0

func _shield_break_beat() -> bool:
	if state != "game":
		return false
	break_slowmo_t = maxf(break_slowmo_t, Game.BREAK_SLOWMO_DUR)
	break_slowmo_count += 1
	return true

func _decay_break_slowmo(delta: float) -> void:
	if state == "game" and break_slowmo_t > 0.0:
		break_slowmo_t = maxf(0.0, break_slowmo_t - delta)

# --- #16 (2026-12-16): boss death cinematic beat --------------------------------
# When a boss falls: a short free slow-mo beat at BOSS_DEATH_SLOW_SCALE plus a
# radial shard burst at the kill site. Play only; chrono meter untouched.
func boss_cine_active() -> bool:
	return state == "game" and boss_cine_t > 0.0

func _boss_death_beat(pos: Vector2, weapon: String) -> bool:
	if state != "game":
		return false
	boss_cine_t = maxf(boss_cine_t, Game.BOSS_DEATH_SLOW_DUR)
	boss_cine_count += 1
	var wc: Color = Game.BOSS_WEAPONS[weapon]["color"] \
			if Game.BOSS_WEAPONS.has(weapon) else Color(1.0, 0.85, 0.5)
	spawn_shards(pos, Game.BOSS_DEATH_SHARD_VALUE, Game.BOSS_DEATH_SHARDS, Game.BOSS_DEATH_SHARD_SPREAD)
	spawn_ring(pos, Color(1.0, 1.0, 1.0), 12.0)
	spawn_ring(pos, wc, 22.0)
	spawn_sparks(pos, wc, 16)
	if world3d != null:
		world3d.flash_light(pos, wc, 0.8, 0.7, 1.8)
	return true

func _decay_boss_cine(delta: float) -> void:
	if state == "game" and boss_cine_t > 0.0:
		boss_cine_t = maxf(0.0, boss_cine_t - delta)

# --- #16 (2026-12-16): boss entrance name-card ----------------------------------
# A short gold name plate with the boss name (plus the NG+ affix tag) and the
# weapon it drops. Shown when the boss trigger fires; the HUD draws it below
# the boss bar. Play only.
func _boss_weapon_name(wid: String) -> String:
	if Game.BOSS_WEAPONS.has(wid):
		return str(Game.BOSS_WEAPONS[wid]["name"])
	return wid.to_upper()

func _show_boss_card(cname: String, sub: String, col: Color, dur: float = Game.BOSS_CARD_DUR) -> bool:
	if state != "game":
		return false
	boss_card_name = cname
	boss_card_sub = sub
	boss_card_col = col
	boss_card_dur = maxf(dur, 0.01)
	boss_card_t = boss_card_dur
	boss_card_count += 1
	return true

func boss_card_active() -> bool:
	return state == "game" and boss_card_t > 0.0

# 0 at the very start / end, 1 in the hold. Fades in over the first 10% and
# out over the last 20% of the card timer (same shape as the banner, mirrored).
func boss_card_alpha() -> float:
	if boss_card_t <= 0.0 or boss_card_dur <= 0.0:
		return 0.0
	var p := clampf(boss_card_t / boss_card_dur, 0.0, 1.0)  # 1 start -> 0 end
	var a := 1.0
	if p > 0.90:
		a = (1.0 - p) / 0.10
	elif p < 0.20:
		a = p / 0.20
	return clampf(a, 0.0, 1.0)

# 0 at the start -> 1 after the first 10%: drives the slide-in offset (HUD).
func boss_card_slide() -> float:
	if boss_card_t <= 0.0 or boss_card_dur <= 0.0:
		return 1.0
	var p := clampf(boss_card_t / boss_card_dur, 0.0, 1.0)
	return clampf((1.0 - p) / 0.10, 0.0, 1.0)

func _decay_boss_card(delta: float) -> void:
	if state == "game" and boss_card_t > 0.0:
		boss_card_t = maxf(0.0, boss_card_t - delta)

# --- #17 (2026-12-16): pacing debug overlay (F3) -------------------------------
# A small read-only text panel drawn by the HUD: wave/score/boss distance,
# field counts, the difficulty band and the live spawn interval, the director
# timer and world speed. Toggle with F3; off by default.
func toggle_pacing_debug() -> void:
	pacing_debug = not pacing_debug

func pacing_debug_lines() -> Array:
	var to_boss: int = maxi(0, next_boss_score - score)
	var out: Array = []
	out.append("PACING DEBUG  [F3]")
	out.append("wave %d   score %d   next boss in %d   bosses %d" % [level, score, to_boss, boss_count])
	out.append("enemies %d   shots %d   lives %d   time %.0fs" % [enemies.size(), enemy_bullets.size(), lives, float(play_tick) / 60.0])
	out.append("dda %.2f   hp x%.2f   spawn rate x%.2f   interval %d" % [dda_rating, dda_hp_mult(), dda_spawn_mult(), spawn_interval_steps()])
	out.append("director %d   setpiece %s   world x%.2f" % [director_cd, setpiece if setpiece != "" else "-", time_scale])
	return out

# --- #14 (2026-12-16): last-life adrenaline aura --------------------------------
# On the LAST life the ship runs hot: a slight world slow + damage boost, with
# a red-orange aura ring around the hull (player._draw). Play only.
func adrenaline_active() -> bool:
	return state == "game" and player != null and lives <= 1

# World-speed target: chrono keeps its own 0.35, the break beat uses
# Game.BREAK_SLOWMO_SCALE while it lasts, #14 adrenaline uses a slight slow on
# the last life, otherwise real time.
func slowmo_target() -> float:
	if break_slowmo_active() and not chrono_active:
		return Game.BREAK_SLOWMO_SCALE
	if boss_cine_active() and not chrono_active:
		return Game.BOSS_DEATH_SLOW_SCALE
	if chrono_active:
		return 0.35
	if adrenaline_active():
		return Game.ADRENALINE_SLOW
	return 1.0

# --- #10 (2026-12-16): chrono kill-streak refund + time trails ----------------
# Kills landed while bullet-time is active give part of the drain back: a base
# refund per kill plus a bonus per combo tier (combo_mult - 1). Play only.
func chrono_kill_refund() -> float:
	if state != "game" or player == null or not chrono_active:
		return 0.0
	return Game.CHRONO_KILL_REFUND + Game.CHRONO_KILL_REFUND_TIER * float(combo_mult() - 1)

func _refund_chrono_on_kill() -> float:
	var amt := chrono_kill_refund()
	if amt <= 0.0:
		return 0.0
	var before: float = player.chrono
	player.chrono = minf(player.chrono_max, player.chrono + amt)
	var added: float = player.chrono - before
	chrono_refund_total += added
	return added

# Time-trail visuals: while bullet-time is active, moving enemies, hostile shots
# and the ship leave faded cyan afterimage puffs at a fixed cadence. Pure FX.
func _step_chrono_trails() -> void:
	if state != "game" or player == null or not chrono_active:
		chrono_trail_tick = 0
		return
	chrono_trail_tick += 1
	if chrono_trail_tick % Game.CHRONO_TRAIL_EVERY != 0:
		return
	var col: Color = Game.CHRONO_TRAIL_COLOR
	if player.vel.length() > 3.0:
		spawn_trail(player.position, col, Game.CHRONO_TRAIL_SIZE, Game.CHRONO_TRAIL_LIFE)
	for e in enemies:
		if not is_instance_valid(e) or e is WaveWall:
			continue
		spawn_trail(e.position, col, Game.CHRONO_TRAIL_SIZE, Game.CHRONO_TRAIL_LIFE)
	for eb in enemy_bullets:
		if is_instance_valid(eb):
			spawn_trail(eb.position, col, Game.CHRONO_TRAIL_SIZE, Game.CHRONO_TRAIL_LIFE)

# D2 F7: fuel pickup toast colour - lift dark weapon hues toward white so
# the "+N <WEAPON> CELLS" line stays readable over the black wormhole screen.
func fuel_toast_color(base: Color) -> Color:
	return base.lerp(Color.WHITE, 0.55)

# #27 (ROADMAP S2): budget-aware particle quality. Pure, deterministic helper
# (no RNG use) so cosmetic throttling never disturbs the fixed-step sim.
func particle_budget_for_fps(fps: float) -> float:
	if fps >= 55.0:
		return 1.0
	if fps >= 40.0:
		return 0.7
	return 0.45

func budget_count(n: int) -> int:
	if n <= 0:
		return 0
	if particle_budget >= 0.999:
		return n
	return maxi(1, int(ceil(float(n) * particle_budget)))

func budget_take() -> bool:
	if particle_budget >= 0.999:
		return true
	_particle_budget_i += 1
	var step := maxi(1, int(round(1.0 / maxf(particle_budget, 0.05))))
	return _particle_budget_i % step == 0

func spawn_trail(x: Vector2, col: Color, sz: float = 1.6, lf: int = 35) -> void:
	if not set_particles or not budget_take():
		return
	var p := Particle.new()
	p.as_trail = true
	p.col = col
	p.size = sz
	p.life_override = lf
	p.position = x
	p.game = self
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
	p.game = self
	add_world(p)
	particles.append(p)

func spawn_sparks(x: Vector2, col: Color, n: int = 4) -> void:
	if not set_particles:
		return
	for _i in budget_count(n):
		var p := Particle.new()
		p.as_spark = true
		p.col = col
		p.position = x
		p.game = self
		add_world(p)
		particles.append(p)

# R6.5: charge-shot FX helpers (presentation only — pooled particles + the
# pooled world3d flash lights; no gameplay numbers touched).
# Directional spark cone: `dir` is the aim axis, each spark fans ±0.42 rad.
func spawn_sparks_dir(x: Vector2, col: Color, n: int, dir: Vector2) -> void:
	if not set_particles:
		return
	for _i in budget_count(n):
		var p := Particle.new()
		p.as_spark = true
		p.col = col
		p.aim_dir = dir
		p.position = x
		p.game = self
		add_world(p)
		particles.append(p)

# Implosion motes: `n` motes on a ring of `radius` around `center`, each
# flying inward — the wind-up tell for a held charge shot.
func spawn_converge(center: Vector2, col: Color, n: int = 6, radius: float = 30.0, size: float = 4.0) -> void:
	if not set_particles:
		return
	for _i in n:
		var a := randf() * TAU
		var pos := center + Vector2.from_angle(a) * radius
		var p := Particle.new()
		p.col = col
		# default 4.0 not 2.2: floor discs scale by FLOOR_S, so the old size
		# landed at ~9px and read as a faint speck on the arena plane (cap27).
		# D2 F8: callers may pass a smaller size for the charge wind-up.
		p.size = size
		p.life_override = 20
		# decay 8 (the Particle default) killed a 20-life mote in 3 ticks — it
		# died before ever crossing half the gap to the nose. decay 1 = full
		# 20-tick convergence arc (cap27 debug)
		p.decay = 1
		p.position = pos
		p.aim_dir = (center - pos).normalized()
		p.game = self
		add_world(p)
		particles.append(p)

# #31: pan = -1..+1 stereo position; 0 keeps the mono base stream.
func play_sound(n: String, pitch: float = 0.0, pan: float = 0.0) -> void:
	if sfx.has(n):
		# B10: pitch <= 0 means "unspecified" -> jitter within +/- SFX_JITTER[n]
		# (0.0 for unlisted sounds). Explicit pitches pass through untouched.
		if pitch <= 0.0:
			var j := float(SFX_JITTER.get(n, 0.0))
			pitch = 1.0 + (randf_range(-j, j) if j > 0.0 else 0.0)
		var arr: Array = sfx_pool.get(n, [sfx[n]])
		var p := arr[randi() % arr.size()] as AudioStreamPlayer
		var base: AudioStreamWAV = p.get_meta("base_stream", null)
		if base != null:
			if absf(pan) > 0.001:
				p.stream = Sfx.panned(base, clampf(pan, -1.0, 1.0), n)
			elif p.stream != base:
				p.stream = base
		p.pitch_scale = pitch
		p.play()
		# big moments dip the Music bus so the hit reads through (item 6)
		match n:
			"crash": duck_music(-6.0, 1.2)
			"ship_death": duck_music(-6.0, 1.4)  # N5: death boom ducks deeper+longer
			"level_up": duck_music(-4.0, 0.9)
			"charge_shot": duck_music(-4.0, 0.7)

# #31: world-space sound cue panned by screen x (positional stereo).
func play_sound_at(n: String, x: float, pitch: float = 0.0) -> void:
	play_sound(n, pitch, Sfx.pan_for_x(x, float(Game.WIDTH)))

# --- #34 (ROADMAP S2): SFX sidechain duck under boss music stingers ----------
var sfx_duck_left := 0.0
var sfx_duck_dur := 0.0
var sfx_duck_db := 0.0

func sfx_base_db() -> float:
	return AudioBus.SFX_TRIM_DB + _vol_db(vol_sfx)

func duck_sfx(depth_db: float = AudioBus.SFX_DUCK_DB, dur: float = AudioBus.SFX_DUCK_TIME) -> void:
	if sfx_duck_left <= 0.0 or depth_db < sfx_duck_db:
		sfx_duck_db = clampf(depth_db, AudioBus.SFX_DUCK_MIN_DB, 0.0)
		sfx_duck_dur = maxf(dur, 0.001)
		sfx_duck_left = maxf(sfx_duck_left, dur)
		_update_sfx_duck(0.0)

func _update_sfx_duck(delta: float) -> void:
	var si := AudioBus.bus_index(AudioBus.SFX_BUS)
	if si < 0:
		return
	var base := sfx_base_db()
	if sfx_duck_left > 0.0:
		sfx_duck_left = maxf(0.0, sfx_duck_left - delta)
		AudioServer.set_bus_volume_db(si, AudioBus.sfx_bus_db(base, sfx_duck_left, sfx_duck_dur, sfx_duck_db))
		if sfx_duck_left == 0.0:
			sfx_duck_db = 0.0
	elif sfx_duck_db != 0.0 or absf(AudioServer.get_bus_volume_db(si) - base) > 0.001:
		sfx_duck_db = 0.0
		AudioServer.set_bus_volume_db(si, base)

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
		AudioServer.set_bus_volume_db(mi, music_bus_db() + duck_db * k)
		if duck_left == 0.0:
			duck_db = 0.0   # window fully drained: clean state for the next duck
	elif duck_db != 0.0:
		duck_db = 0.0
		AudioServer.set_bus_volume_db(mi, music_bus_db())

# --- M1: adaptive music intensity ---------------------------------------------
# Danger = on-screen enemy pressure + lost shield. Past the entry threshold the
# current movement's heat stem fades up over ~2 s (same tempo/chords/loop
# length as the base, so the crossfade is beat-clean); a Schmitt trigger keeps
# it lit until the field clearly clears. Boss music owns the mix while it plays.
# B12: heat tuning constants moved to music_director.gd; aliased here.
const HEAT_ENTER := MusicDirector.HEAT_ENTER
const HEAT_EXIT := MusicDirector.HEAT_EXIT
const HEAT_RAMP := MusicDirector.HEAT_RAMP

func music_danger(foes: int, shield_frac: float) -> float:
	# B12: the formula lives in music_director.gd.
	return _music_dir().danger(foes, shield_frac)

func _heat_wanted(danger: float) -> bool:
	# B12: the Schmitt trigger lives in music_director.gd.
	return _music_dir().heat_wanted(heat_on, danger)

func _update_music_heat(delta: float) -> void:
	if heat_player == null:
		return
	var st = null
	if state == "game" and player and boss_music_idx < 0 and music_on:
		var mov := _music_dir().movement_for_wave(level)
		if mov < heat_tracks.size():
			st = heat_tracks[mov]
	# B12: the mix DECISION (gating + Schmitt trigger) lives in music_director.gd;
	# this function keeps the phase-lock, ramp and volume plumbing.
	var want: bool = _music_dir().heat_target()
	# N1(c): skill-adaptive intensity rides the heat layer (asymmetric ramp +
	# a lingering floor / small dB lift when the player is performing well)
	var skill: float = _music_dir().current_skill() if state == "game" else 0.0
	# keep the stem phase-locked to the base loop (both share loop length)
	if heat_player.stream != st:
		if st == null:
			heat_player.stop()
			heat_player.stream = null
		else:
			heat_player.stream = st
			heat_player.play(music_player.get_playback_position() if music_player.playing else 0.0)
	heat_on = want
	# #33 + N1(c): asymmetric ramp + skill floor / dB lift live in MusicDirector
	heat_level = _music_dir().heat_step_skill(heat_level, want, delta, skill)
	heat_player.volume_db = _music_dir().heat_volume_db(heat_level, skill)

# Wave-clear ceremony: fires ONLY when the last boss of a wave falls (duo-aware).
# Nukes the remaining field with a detonation, re-centers the player for the
# blackout, then runs the wormhole transition + wave banner + boss payout.
# Field sweep (2026-12-14): every enemy ship and enemy bullet bursts into
# sparks. Shared by the wave ceremony and the warp-end safety pass.
func _clear_field() -> void:
	for e in enemies.duplicate():
		if is_instance_valid(e):
			spawn_sparks(e.position, Color(1.0, 0.85, 0.45), 5)
			e.queue_free()
		enemies.erase(e)
	for eb in enemy_bullets.duplicate():
		if is_instance_valid(eb):
			spawn_sparks(eb.position, Color(1.0, 0.4, 0.5), 3)
			eb.queue_free()
		enemy_bullets.erase(eb)

# 2026-12-14 (user playtest: "enemies are wiped out but the shards are still
# there and the powerups are also"): the warp ceremony nukes ships and enemy
# fire, but loose essence shards and powerup drops were left lying on the old
# field. Sweep them into the player - every drop pays out through its normal
# grant path. Runs BEFORE the boss payout spawns its reward ring, so the new
# loot is untouched; the warp-end insurance _clear_field stays loot-free.
func _sweep_pickups() -> void:
	for s in shards.duplicate():
		if is_instance_valid(s) and s.active:
			_collect_shard(s, false)   # #20: sweep payouts skip the streak
	for pu in powerups.duplicate():
		if is_instance_valid(pu) and pu.active:
			_grant_powerup(pu)
	# 2026-12-14 (user playtest: drops STILL persist after the warp): fuel
	# cells were never in the sweep - 12 of them rain from every boss kill and
	# floated into the next level. Bank them through the same grant the
	# touch-pickup loop uses.
	for fp in fuel_pickups.duplicate():
		if is_instance_valid(fp) and fp.active:
			fp.active = false
			Meta.add_fuel(fp.wid, fp.count)
			fp.queue_free()
			fuel_pickups.erase(fp)
	play_sound("powerup")
	play_sound("pickup")


# The wormhole vacuum (2026-12-14 user playtest): during the blackout every
# shard, powerup and fuel cell on the OLD field flies into the pinned ship and
# is banked on arrival - the absorption plays out ON SCREEN instead of items
# teleporting into the score at ceremony time or lingering until warp end.
# 12px/step covers the widest screen in ~2s of the 3.4s warp; anything still
# out when the blackout lifts is caught by the warp-end _sweep_pickups pass.
func _absorb_pickups() -> void:
	var target: Vector2 = player.position if player != null else Vector2(PLAYER_SPAWN_X, Game.HEIGHT * 0.5)
	for s in shards.duplicate():
		if is_instance_valid(s) and s.active:
			var d: Vector2 = target - s.position
			if d.length() < 28.0:
				_collect_shard(s, false)   # #20: warp vacuum skips the streak
			else:
				s.position += d.normalized() * 12.0
	for pu in powerups.duplicate():
		if is_instance_valid(pu) and pu.active:
			var d: Vector2 = target - pu.position
			if d.length() < 28.0:
				_grant_powerup(pu)
			else:
				pu.position += d.normalized() * 12.0
	for fp in fuel_pickups.duplicate():
		if is_instance_valid(fp) and fp.active:
			var d: Vector2 = target - fp.position
			if d.length() < 28.0:
				fp.active = false
				Meta.add_fuel(fp.wid, fp.count)
				play_sound("pickup")
				fp.queue_free()
				fuel_pickups.erase(fp)
			else:
				fp.position += d.normalized() * 12.0


# B1: rarity tier scales the grant (x2/x3/x5), capped per type.
# 2026-12-14: extracted from the step_game pickup loop so the wave
# ceremony (_sweep_pickups) can auto-collect leftover drops on the
# level transition through the exact same grant path (tiers, toasts,
# tutorial flags, nuke reloads, singularity spawns - all identical).
func _grant_powerup(pu) -> void:
	play_sound("powerup")
	play_sound("pickup")
	# B1: rarity tier scales the grant (×2/×3/×5), capped per type
	var m = pu.mult()   # untyped pu (Variant) — plain assign, not :=
	match pu.type:
		"shield":
			# B11 (T4 synergy): at full shield the grant converts to OVERSHIELD
			if player.shield_hp >= player.shield_max:
				player.overshield = mini(player.overshield_max, player.overshield + m)
				player.overshield_decay = 0
			else:
				player.shield_hp = mini(player.shield_max, player.shield_hp + m)
			player.proj_hp = minf(player.proj_max, player.proj_hp + 2.0 * m)   # R1 (float-safe)
		"weapon":
			player.weapon_powerup += m
			Meta.recompute(player)
		"invincible":
			player.invincible = maxi(player.invincible, mini(1500, 300 * m))
		"speed":
			player.stamina = player.stamina_max
			player.speed_boost = maxi(player.speed_boost, mini(1200, 300 * m))
		"xp":
			player.add_xp(50 * m)
		"health":
			# B11 (T4 synergy): at full shield the grant converts to OVERSHIELD
			if player.shield_hp >= player.shield_max:
				player.overshield = mini(player.overshield_max, player.overshield + m)
				player.overshield_decay = 0
			else:
				player.shield_hp = mini(player.shield_max, player.shield_hp + m)
			player.proj_hp = minf(player.proj_max, player.proj_hp + 2.0 * m)   # R1 (float-safe)
		"energy":
			# R2: 72 = 40% of the 180 pool (was 40 of 100 — same relative grant)
			player.chrono = minf(player.chrono_max, player.chrono + 72.0 * m)
		"stamina":
			player.stamina = player.stamina_max
			# B1: uncommon+ tiers top up chrono alongside the refill
			if m > 1:
				player.chrono = minf(player.chrono_max, player.chrono + 24.0 * float(m - 1))
		"phase":
			# R6: bank a phase-shift charge (Q activates the duplicates)
			player.phase_charges = mini(player.phase_max, player.phase_charges + m)
			show_toast("+%d PHASE  [%s]" % [m, Controls.key_label("phase")], Color(0.75, 0.5, 1.0), 1.4)
		"pow":
			# NUKE (2026-12-14): pow drops now RELOAD the nuke key instead
			# of exploding on grab — detonation is an explicit button press.
			# A full hold converts the drop into raw score instead.
			if Meta.nuke_stock < Meta.NUKE_MAX:
				Meta.nuke_stock += 1
				show_toast("+1 NUKE  [%s] TO DETONATE" % Controls.key_label("nuke"), Color(1.0, 0.85, 0.3), 1.8)
			else:
				score += 250 * m
				show_toast("NUKE HOLD FULL  +%d" % (250 * m), Color(1.0, 0.85, 0.3), 1.4)
		"core":
			# #13: rare MOD CORE drop - unlocks the 4th equipment slot for this
			# run. A duplicate pays score instead.
			if player.unlock_extra_slot():
				play_sound("level_up")
				show_toast("4TH MOD SLOT UNLOCKED", Color(0.35, 1.0, 0.85), 2.2)
				spawn_ring(player.position, Color(0.35, 1.0, 0.85), 14.0)
			else:
				score += 500 * m
				show_toast("4TH SLOT ALREADY ACTIVE  +%d" % (500 * m), Color(0.35, 1.0, 0.85), 1.6)
		"drone":
			# #21: ORBITAL DRONE - a guardian circles the hull and fires at the
			# nearest threat while the timer runs. Tier scales the duration;
			# repeat pickups extend the timer (capped).
			if drone_t <= 0.0:
				drone_angle = 0.0
				drone_fire_cd = 0
			drone_t = minf(Game.ORBITAL_DRONE_MAX, drone_t + Game.ORBITAL_DRONE_DUR * float(m))
			play_sound("level_up")
			show_toast("ORBITAL DRONE  %ds" % int(round(drone_t)), Game.ORBITAL_DRONE_COLOR, 1.8)
			spawn_ring(player.position, Game.ORBITAL_DRONE_COLOR, 14.0)
		"sigil":
			# SIGIL (2026-12-19): the relic pays the weapon's fuel bank + score.
			# Unlock already happened at the ceremony; this is the collect beat.
			var swc: Color = Game.BOSS_WEAPONS[pu.wid]["color"] \
					if Game.BOSS_WEAPONS.has(pu.wid) else Color(1.0, 0.85, 0.5)
			var swn: String = Game.BOSS_WEAPONS[pu.wid]["name"] \
					if Game.BOSS_WEAPONS.has(pu.wid) else pu.wid.to_upper()
			Meta.add_fuel(pu.wid, 4)
			score += 300
			play_sound("level_up")
			show_toast("%s SIGIL  +4 CELLS  +300" % swn, swc, 2.0)
			spawn_ring(player.position, swc, 16.0)
		"field":
			# #21: STATIC FIELD - an electric aura around the hull damages
			# enemies and vaporises hostile shots while the timer runs.
			if field_t <= 0.0:
				field_tick = 0
			field_t = minf(Game.FIELD_MAX, field_t + Game.FIELD_DUR * float(m))
			play_sound("level_up")
			show_toast("STATIC FIELD  %ds" % int(round(field_t)), Game.FIELD_COLOR, 1.8)
			spawn_ring(player.position, Game.FIELD_COLOR, 16.0)
		"hole":
			# SINGULARITY - a pocket black hole unfolds at the SHIP's position
			# (2026-12-14 user playtest: "doesnt seem to do anything" - the old
			# grab-point spawn sat behind the fleeing player, outside the fight.
			# It now anchors where the ship WAS at the grab and drags the field
			# into it from there.)
			spawn_blackhole(player.position if player != null else pu.position)
	_tut("pu_" + pu.type)
	if pu.tier > 0:
		show_toast("%s %s ×%d" % [PowerUp.TIER_NAME[pu.tier], pu.type.to_upper(), m], PowerUp.TIER_COL[pu.tier], 1.6)
	pu.queue_free()
	powerups.erase(pu)

func _wave_ceremony(boss_weapon: String, boss_pos: Vector2) -> void:
	play_sound("boom")
	play_sound("break")
	# Nuke the field: leftover ships and enemy fire burst into sparks — nothing
	# can touch the player while the screen fades to the wormhole blackout
	_clear_field()
	# loot: shards + powerups + fuel are NOT banked instantly here - they get
	# VACUUMED into the ship over the wormhole fade (_absorb_pickups, ran in
	# the warp branch of step_game) so the absorption reads on screen
	# (2026-12-14 user: "they need to be absorbed DURING the black hole
	# sequence, not after").
	# 2026-12-14 (user playtest: "enemies persist into the new level"): the
	# spawners are gated on boss==null alone, and BOTH bosses are null the
	# instant the ceremony fires — so the ambient drip and the director kept
	# streaming ships in DURING the blackout and they walked into the new
	# level alive. Freeze spawning for the whole warp and hand the new level
	# a fresh director breather.
	setpiece = ""
	director_cd = 600
	spawn_timer = 0
	# 2026-12-14 (user playtest): NO position snap at warp start - the ship is
	# still fully visible when the boss dies, and teleporting it there read as a
	# glitch. The reset to the run-start position now fires exactly once, when
	# the wormhole iris has fully closed (blackout act 2), in step_game.
	# i-frames still span the whole fade
	warp_pos_done = false
	if player != null:
		player.invuln = maxi(player.invuln, int(WARP_DUR * 60.0) + 45)
	sec_charging = false   # a held secondary charge never survives the transition
	sec_charge = 0.0
	warp_t = WARP_DUR   # wormhole transition into the next level
	show_toast("ENTERING THE WORMHOLE", Color(0.6, 0.85, 1.0), 2.4)
	add_bloom_pulse(2.0)
	# G3.4: the death throes get a real 3-D light burst + brief defocus
	dof_pulse = 0.85
	if world3d != null:
		world3d.flash_light(boss_pos, Color(1.0, 0.85, 0.5), 0.9, 1.0, 2.4)
		# S9: the wave-clear ceremony is sigil-themed — the dead boss's
		# sigil unfolds huge at the kill site in its weapon's hue.
		var wc: Color = Game.BOSS_WEAPONS[boss_weapon]["color"] \
				if Game.BOSS_WEAPONS.has(boss_weapon) else Color(1.0, 0.85, 0.5)
		world3d.sigil_bloom(boss_pos, wc, boss_weapon)
	_spawn_sigil(boss_pos, boss_weapon)   # SIGIL: the relic always drops at the kill site - the unlock below is only the safety net
	var banner_text := "WAVE %d" % level
	var banner_sub := "ENEMIES GROW STRONGER"
	var banner_col := Color(0.4, 1.0, 1.0)
	# new region every WAVES_PER_REGION waves: photos + palette crossfade
	var region_changed := _sync_region()   # L1: shared with the duo path
	if not Meta.is_weapon_unlocked(boss_weapon):
		Meta.unlock_weapon(boss_weapon)
		var wname: String = Game.BOSS_WEAPONS[boss_weapon]["name"]
		banner_text = "WAVE %d  -  %s ACQUIRED" % [level, wname]
		banner_sub = "equip it in the HANGAR"
		banner_col = Color(0.3, 0.8, 1.0)
	elif region_changed:
		# L1: the region tag tells the player what the crossing FEELS like
		var tag := bg.bias_tag()
		if tag != "":
			banner_sub = "ENTERING THE %s - %s" % [bg.region_name(), tag]
		else:
			banner_sub = "ENTERING THE %s" % bg.region_name()
	warp_banner = [banner_text, banner_sub, banner_col]  # held for the blackout phase
	warp_banner_done = false
	spawn_ring(Game.CENTER, Color(1.0, 1.0, 1.0), 12.0)
	spawn_ring(Game.CENTER, Color(1.0, 0.784, 0.0), 24.0)
	spawn_sparks(Game.CENTER, Color(1.0, 0.85, 0.4), 12)
	for _k in 120:
		spawn_particle(Game.CENTER, Color(1.0, 0.784, 0.0))
	# boss pays out: a ring of rich shards + a guaranteed rare drop
	# B1: harvest rank >= 3 makes the boss drop EPIC (×5); else 35% epic
	spawn_shards(Game.CENTER, 8, 10, 80.0)
	_spawn_drop("invincible", Game.CENTER, _roll_tier(100.0 if Meta.rank_of("harvest") >= 3 else 35.0))

func _end_game(play_crash: bool) -> void:
	# Lost your shield: spend a life and respawn (full shield + brief invincibility).
	if player and lives > 1:
		_lose_life()
		return
	# Out of lives: arcade continue (free ones first) or end the run.
	if continues > 0:
		last_continue_cost = 0  # free continue: nothing was spent
		_enter_continue(play_crash)
		return
	# #24: ONE LIFE challenge rule - no free or essence continues
	if Game.challenge_active("one_life"):
		_game_over(play_crash)
		return
	# R4 essence sink: after the free continues run out, the NEXT confirmed
	# continue costs CONTINUE_COST x (lifetime-bought + 1); the count rides the
	# save (force-persisted), so reloads can't re-buy at the base price. NOTHING
	# is deducted here: GIVE UP stays free (fixes the silent-deduction report of
	# 2026-12-10). The spend lands in _do_continue on confirm.
	var next_cost := Game.CONTINUE_COST * (Meta.continues_bought + 1)
	if Meta.essence >= next_cost:
		_enter_continue(play_crash)
		return
	_game_over(play_crash)

func _lose_life() -> void:
	_dda_note_life_lost()   # #17: a lost life eases the band down
	lives -= 1
	player.shield_hp = player.shield_max
	player.proj_hp = player.proj_max   # R1: deflector comes back full too
	damage_vignette = 1.0   # #29: red edge pulse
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

# --- N5: DEATH FX (2026-12-14) — dying must read instantly, and it now has two
# regional identities (the pure roll below is testable without spawning). Odd
# regions crumple the ship into a collapsing singularity — riding the #36
# black-hole visual language (unfold groan -> collapse rig -> implosion burst);
# even regions blow up in the classic hull-burst ceremony. Both fire from the
# crash paths (_game_over / _enter_continue with play_crash).
func death_is_singular(region: int) -> bool:
	return region % 2 == 1

func _death_explosion() -> void:
	if player == null:
		return
	var region: int = bg.region_for_wave(level) if bg != null else 0
	var pos: Vector2 = player.position
	if death_is_singular(region):
		_death_collapse(pos)
	else:
		_death_blast(pos)

func _death_blast(pos: Vector2) -> void:
	play_sound("ship_death")
	add_flash(Color(1.0, 0.45, 0.25), 0.55)
	add_shake(18.0)
	add_hit_stop(8)
	add_bloom_pulse(1.6)
	var hull: Color = player.ship_color() if player.has_method("ship_color") else Color(0.4, 0.85, 1.0)
	hull.a = 1.0
	spawn_ring(pos, Color(1.0, 1.0, 1.0), 12.0)
	spawn_ring(pos, Color(1.0, 0.55, 0.25), 26.0)
	spawn_ring(pos, hull, 40.0)
	spawn_sparks(pos, Color(1.0, 0.8, 0.5), 16)
	spawn_sparks(pos, hull, 10)
	for _k in 26:
		spawn_particle(pos, Color(1.0, 0.62, 0.3))
	for _k in 14:
		spawn_particle(pos, Color(1.0, 1.0, 1.0))
	if world3d != null:
		world3d.flash_light(pos, Color(1.0, 0.55, 0.3), 0.55, 0.7, 2.2)

func _death_collapse(pos: Vector2) -> void:
	# unfold groan + violet dimming + inward motes (the wind-up tell), then the
	# rig crumples over ~0.6 s; the implosion (deeper sound + burst) lands when
	# world3d retires it. Without a world3d the implosion fires immediately.
	play_sound("hole")
	add_flash(Color(0.22, 0.10, 0.45), 0.40)
	add_shake(8.0)
	add_hit_stop(4)
	spawn_sparks(pos, Color(0.62, 0.38, 1.0), 10)
	spawn_converge(pos, Color(0.62, 0.38, 1.0), 8, 42.0)
	if world3d != null:
		world3d.flash_light(pos, Color(0.55, 0.35, 1.0), 0.5, 0.5, 1.4)
		world3d.ship_collapse(pos, _death_implosion.bind(pos))
	else:
		_death_implosion(pos)

func _death_implosion(pos: Vector2) -> void:
	play_sound("hole_collapse")
	add_flash(Color(0.75, 0.55, 1.0), 0.5)
	add_shake(16.0)
	add_hit_stop(8)
	add_bloom_pulse(1.5)
	spawn_ring(pos, Color(0.75, 0.5, 1.0), 30.0)
	spawn_ring(pos, Color(1.0, 1.0, 1.0), 12.0)
	spawn_sparks(pos, Color(0.7, 0.45, 1.0), 16)
	for _k in 20:
		spawn_particle(pos, Color(0.62, 0.38, 1.0))
	if world3d != null:
		world3d.flash_light(pos, Color(0.75, 0.55, 1.0), 0.5, 0.6, 2.0)

func _enter_continue(play_crash: bool) -> void:
	state = "continue"
	if player:
		player.visible = false
	if play_crash:
		# N5: same death ceremony as game-over — the ship really died
		_death_explosion()
	Meta.save_autosave(self)

func _do_continue() -> void:
	# Free continues are spent first; once they run out, the confirmed
	# continue costs essence (the sink). GIVE UP never reaches here.
	if continues > 0:
		continues -= 1
		last_continue_cost = 0
	else:
		# price matches the offer _end_game showed on the continue screen
		last_continue_cost = Game.CONTINUE_COST * (Meta.continues_bought + 1)
		Meta.essence -= last_continue_cost
		Meta.continues_bought += 1
		Meta.save_autosave(self, 0, true)  # real state change: beat the score guard
		show_toast("CONTINUE BOUGHT   \u2212%d ESSENCE" % last_continue_cost, Color(1.0, 0.8, 0.4), 2.2)
	# 2026-12-10: every continue grants 3 EXTRA lives on top of the normal
	# refill, so a continue is a fresh lease rather than a patch
	lives = int(Game.total_mult("lives")) + Meta.rank_of("secondwind") + Game.CONTINUE_LIVES
	# clear the field so the respawn is fair
	for e in enemies:
		e.queue_free()
	enemies.clear()
	for d in dispersing:
		var de: Node = d["e"]
		if is_instance_valid(de):
			de.queue_free()
	dispersing.clear()
	for eb in enemy_bullets:
		eb.queue_free()
	enemy_bullets.clear()
	if player:
		player.shield_hp = player.shield_max
		player.proj_hp = player.proj_max   # R1: deflector comes back full too
		player.overshield = 0              # B11: buffer does not carry over
		player.overshield_decay = 0
		player.laststand_used = false      # B11: last-stand re-arms each wave
		player.invuln = 150
		player.invincible = 150
		player.visible = true
		spawn_ring(player.position, Color(0.4, 1.0, 1.0), 16.0)
	# #37: a hint re-armed by 2 wipes on this wave shows right after the respawn
	if tut_retrigger != "" and set_tutorial:
		tut_queue.append(tut_retrigger)
		tut_retrigger = ""
	state = "game"
	play_sound("level_up")
	add_flash(Color(0.4, 1.0, 1.0), 0.5)
	add_shake(10.0)
	add_hit_stop(4)

# #23: append the current score to the run sparkline. Past RUN_HIST_MAX the
# history is halved (keep every other sample) so a long run still spans its
# whole length in the graph.
func _note_run_sample() -> void:
	if score_hist.size() >= RUN_HIST_MAX:
		var compact: Array[int] = []
		var i := 0
		while i < score_hist.size():
			compact.append(score_hist[i])
			i += 2
		score_hist = compact
	score_hist.append(mini(score, Game.SCORE_CAP))

# #23: fixed-step play clock: 60 steps = 1 second -> time + sparkline sample +
# lifetime playtime stat.
func _step_play_tick() -> void:
	play_tick += 1
	if play_tick >= RUN_HIST_STEP:
		play_tick = 0
		run_seconds += 1
		_note_run_sample()
		Rec.note("play_seconds")

# #23: the end-of-run summary row source rendered by the HUD gameover panel.
func _build_run_summary(prev_best: int, new_pb: bool) -> Dictionary:
	return {
		"score": score,
		"prev_best": prev_best,
		"new_pb": new_pb,
		"pb_margin": score - prev_best if new_pb else 0,
		"kills": int(Rec.run.get("kills_run", 0)),
		"bosses": boss_count,
		"shards": int(Rec.run.get("shards", 0)),
		"essence": run_essence,
		"wave": maxi(level, int(Rec.run.get("level_peak", 0))),
		"time": run_seconds,
		"combo": maxi(combo_max, int(Rec.run.get("combo_peak", 0))),
		"unlocks": Rec.run_unlocked.size(),
		"hist": score_hist.duplicate(),
	}

func _decay_pb_toast(delta: float) -> void:
	if pb_toast_t > 0.0:
		pb_toast_t = maxf(0.0, pb_toast_t - delta)

func _game_over(play_crash: bool) -> void:
	if play_crash:
		_note_wipe()
	state = "gameover"
	levelup_pending = 0
	levelup_choices = []
	if player:
		player.visible = false
	if play_crash:
		# N5: the full death ceremony (blast or singularity collapse, rolled by
		# region) subsumes the old G3.4 light-only crash burst
		_death_explosion()
	last_essence_earned = run_essence
	# #23: make sure the sparkline ends on the final score
	if score_hist.is_empty() or int(score_hist[score_hist.size() - 1]) != score:
		_note_run_sample()
	Rec.run_end()   # B8: run tally + persistence (give-up counts as a finished run)
	if daily_mode:
		_commit_daily_ghost()
	Meta.save_autosave(self)  # safety net: keep the last state recoverable
	# R3: the run autosaves just above, so refresh the derived high score from
	# the save slots + autosave; beating the previous saved best flags the record.
	var prev_best := hud.high_score
	hud.load_high_score()
	hud.new_record = false
	last_run_pb = false
	pb_toast_text = ""
	pb_toast_t = 0.0
	if score > prev_best:
		hud.high_score = maxi(hud.high_score, score)
		hud.new_record = true
		last_run_pb = true
		pb_toast_text = "NEW PERSONAL BEST  %d" % score
		if prev_best > 0:
			pb_toast_text += "   +%d" % (score - prev_best)
		pb_toast_dur = PB_TOAST_DUR
		pb_toast_t = PB_TOAST_DUR
	# #23: snapshot the summary so the HUD draws stable data after state changes
	last_run_summary = _build_run_summary(prev_best, last_run_pb)

# #12: level-up = pause + pick 1 of 3 run buffs (2026-12-15). The S10 sigil
# flourish still fires, then the choice card opens and freezes the sim
# (state "levelup"; step_game early-returns) until the player picks. Extra
# levels gained in the same add_xp() loop queue up and open one card each.
func on_level_up(lvl: int) -> void:
	play_sound("level_up")
	if player and world3d:
		world3d.levelup_bloom(player.position, player.ship_color())
	if hud:
		hud.level_pulse()
	levelup_pending += 1
	_open_levelup()

# --- #12 level-up choice card -------------------------------------------------
# Data-driven off Game.LEVEL_BUFFS; a fresh 3-buff offer is rolled per card.
func roll_levelup_choices() -> Array:
	if levelup_force.size() > 0:
		return levelup_force.slice(0, 3)
	var pool: Array = Game.LEVEL_BUFFS.keys()
	pool.shuffle()
	return pool.slice(0, 3)

func _open_levelup() -> void:
	if levelup_pending <= 0 or state != "game" or player == null:
		return
	state = "levelup"
	levelup_index = 0
	levelup_choices = roll_levelup_choices()
	levelup_at = Time.get_ticks_msec()
	# a held trigger / charge never survives the card
	player.charging = false
	player.charge = 0.0
	lmb_held = false
	_cancel_sec_charge()
	play_sound("pickup")

func _handle_levelup_input(kc: int) -> void:
	_handle_levelup_acts(Controls.actions_for_key(kc))

func _handle_levelup_acts(acts: Array) -> void:
	var n := maxi(1, levelup_choices.size())
	if acts.has("move_left") or acts.has("move_up"):
		levelup_index = (levelup_index + n - 1) % n
	elif acts.has("move_right") or acts.has("move_down"):
		levelup_index = (levelup_index + 1) % n
	elif acts.has("confirm"):
		choose_levelup(levelup_index)

func choose_levelup(idx: int) -> void:
	if state != "levelup" or idx < 0 or idx >= levelup_choices.size():
		return
	apply_levelup_buff(str(levelup_choices[idx]))
	levelup_pending = maxi(0, levelup_pending - 1)
	levelup_choices = []
	state = "game"
	if levelup_pending > 0:
		_open_levelup()   # another owed pick: next card right away
	else:
		play_sound("powerup")

# Apply one stack of a run buff. Caps live in Meta.recompute (aegis/stamina/
# chrono); damage + speed read player.run_buffs in dmg_mult()/speed_mult().
func apply_levelup_buff(id: String) -> void:
	if player == null or not Game.LEVEL_BUFFS.has(id):
		return
	player.run_buffs[id] = int(player.run_buffs.get(id, 0)) + 1
	Meta.recompute(player)
	match id:
		"aegis":
			player.shield_hp = player.shield_max
		"chrono":
			player.chrono = minf(player.chrono_max, player.chrono + 25.0)
		"stamina":
			player.stamina = minf(player.stamina_max, player.stamina + 20.0)
		"vital":
			lives += 1

# Map a window-space point into world space. The world renders 1:1 through the
# bullet-time SubViewport, so this only needs to undo the camera (shake offset,
# roll and zoom).
func _mouse_to_world(p: Vector2) -> Vector2:
	# P1: aim by camera-ray/floor intersection - the screen-locked cam2d math
	# below no longer matches where entities actually are.
	if world3d != null and world3d.mode_3d:
		return world3d.screen_to_arena(p)
	if cam == null:
		return p
	var c := cam.position + cam.offset
	# p is in window space; the arena center always maps to the window center.
	# cam.position carries the director's look-ahead pan, so reading it live
	# here keeps aim true while the camera drifts.
	var ws := DisplayServer.window_get_size()
	var s := Vector2(ws) * 0.5
	return c + (p - s).rotated(-cam.rotation) / cam.zoom

# R5c: secondary charge/hold state (mirrors player.charging for the primary)
var sec_charging := false
var sec_charge := 0.0
var fuel_regen_t := 0.0

func _cancel_sec_charge() -> void:
	sec_charging = false
	sec_charge = 0.0

# LMB mirrors SPACE (press = charge, release = fire). R2: RMB no longer mirrors F
# — chrono is a keyboard toggle — so RMB is free for R1's shield.
func _mouse_button(mb: InputEventMouseButton) -> void:
	# R7: mouse buttons resolve through the action table too (fire=LMB)
	if Controls.matches("fire", Controls.K_MOUSE, mb.button_index):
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
					shoot()   # LMB is the PRIMARY trigger: always the default blaster
			elif player:
				player.charging = false   # released outside the game - just cancel

# Desired OS cursor mode for the current state (R6): CONFINED + hidden in
# gameplay ALWAYS (HUD crosshair - even if the run was started keyboard-only,
# so the OS cursor never leaks into combat), HIDDEN + HUD-drawn themed cursor
# in menus once the mouse has been seen, and VISIBLE before any mouse motion
# (keyboard-only menu sessions).
func _want_mouse_mode() -> int:
	if state == "game":
		return Input.MOUSE_MODE_CONFINED
	if not mouse_seen:
		return Input.MOUSE_MODE_VISIBLE
	return Input.MOUSE_MODE_HIDDEN

func _unhandled_input(event: InputEvent) -> void:
	# Alt+Enter toggles fullscreen/windowed (2026-12-14 user request). Checked
	# FIRST so it also works while a tutorial card is up - the card below
	# swallows everything else.
	if event is InputEventKey:
		var ka := event as InputEventKey
		if ka.pressed and not ka.echo and ka.keycode == KEY_ENTER and ka.alt_pressed:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		# #17: F3 toggles the pacing debug overlay (works in any state, also
		# while a tutorial card is up).
		if ka.pressed and not ka.echo and ka.keycode == KEY_F3:
			toggle_pacing_debug()
			get_viewport().set_input_as_handled()
			return
		# #25: F4 wireframe / perf toggle; #30: F10 minimal-HUD clean shots
		if ka.pressed and not ka.echo and ka.keycode == KEY_F4:
			toggle_wireframe()
			get_viewport().set_input_as_handled()
			return
		if ka.pressed and not ka.echo and ka.keycode == KEY_F10:
			toggle_minimal_hud()
			get_viewport().set_input_as_handled()
			return
		# N9 v2: F6 cycles the ship hull frame live during a run
		if ka.pressed and not ka.echo and ka.keycode == KEY_F6:
			if state == "game":
				cycle_ship_hull()
			get_viewport().set_input_as_handled()
			return
	# A tutorial card swallows every input while it is up (no accidental closes
	# from firing clicks or stray mouse motion). Only a real key press, and only
	# after a 0.8 s grace so the press that opened the card can't insta-close it.
	if tut_show != "":
		if tut_show == TUT_ASK:
			# the question card: LEFT/back answers NO, RIGHT/confirm answers YES.
			# Mouse: click a screen half. Same 0.8 s grace as other cards.
			if Time.get_ticks_msec() - tut_at <= 800:
				get_viewport().set_input_as_handled()
				return
			if event is InputEventKey:
				var ka := event as InputEventKey
				if ka.pressed and not ka.echo:
					var acts := Controls.actions_for_key(ka.keycode)
					if acts.has("move_left") or acts.has("back"):
						_tut_ask(false)
					elif acts.has("move_right") or acts.has("confirm"):
						_tut_ask(true)
			elif event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_tut_ask(mb.position.x < float(Game.WIDTH) / 2.0)
			elif event is InputEventJoypadButton:
				var jb := event as InputEventJoypadButton
				if jb.pressed:
					var jacts := Controls.actions_for_joy_button(jb.button_index)
					if jacts.has("move_left") or jacts.has("back"):
						_tut_ask(false)
					elif jacts.has("move_right") or jacts.has("confirm"):
						_tut_ask(true)
			elif event is InputEventJoypadMotion:
				var jm := event as InputEventJoypadMotion
				var jp := _joy_axis_update(jm.axis, jm.axis_value)
				if jp[1] != 0 and jp[1] != jp[0]:
					var jacts2 := Controls.actions_for_axis(jm.axis, jp[1])
					if jacts2.has("move_left") or jacts2.has("back"):
						_tut_ask(false)
					elif jacts2.has("move_right") or jacts2.has("confirm"):
						_tut_ask(true)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo and Time.get_ticks_msec() - tut_at > 800:
				tut_show = ""
		elif event is InputEventJoypadButton:
			var jb2 := event as InputEventJoypadButton
			if jb2.pressed and Time.get_ticks_msec() - tut_at > 800:
				tut_show = ""
		elif event is InputEventJoypadMotion:
			var jm2 := event as InputEventJoypadMotion
			var jp2 := _joy_axis_update(jm2.axis, jm2.axis_value)
			if jp2[1] != 0 and jp2[1] != jp2[0] and Time.get_ticks_msec() - tut_at > 800:
				tut_show = ""
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		mouse_screen = (event as InputEventMouseMotion).position
		mouse_seen = true
		if state == "game":
			mouse_aim = true
			mouse_idle = 0.0
		return
	if event is InputEventMouseButton:
		if state == "levelup":
			# #12: the card owns the mouse. Only a LEFT press on a card picks,
			# and only after the grace so the fire clicks from the fight that
			# opened the card can't choose for the player. Everything else is
			# swallowed (no fire, no stray release after a pick).
			var mbl := event as InputEventMouseButton
			if (mbl.pressed and mbl.button_index == MOUSE_BUTTON_LEFT
					and Time.get_ticks_msec() - levelup_at > LEVELUP_GRACE_MS):
				_menu_click(mbl.position)
			get_viewport().set_input_as_handled()
			return
		if state == "settings" and ctrl_capture:
			# R6: during capture only PRESSES bind - the release of the click
			# that opened capture used to be eaten as an LMB bind. Wheel cycles
			# the target slot instead of binding.
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_ctrl_cycle(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				return
			if not mb.pressed:
				return
			_capture_button(mb.button_index)
			return
		# R6: menu states route click / wheel / RMB through the HUD hit-region
		# registry into the SAME handlers the keys use; consumed events never
		# reach the gameplay fire path below.
		if _menu_mouse(event as InputEventMouseButton):
			return
		_mouse_button(event as InputEventMouseButton)
		return
	# gamepad pass (#3+#6): pad buttons and stick/trigger axes enter the same
	# acts dispatch the keys use. CONTROLS capture takes them as new binds.
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if state == "settings" and ctrl_capture:
			if jb.pressed:
				_capture_binding({"kind": Controls.K_PAD, "code": jb.button_index})
			return
		_dispatch_acts(Controls.actions_for_joy_button(jb.button_index), jb.pressed, not jb.pressed)
		return
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		var jp := _joy_axis_update(jm.axis, jm.axis_value)
		var prev_dir: int = jp[0]
		var ndir: int = jp[1]
		if ndir == prev_dir:
			return
		if state == "settings" and ctrl_capture:
			if ndir != 0:
				_capture_binding({"kind": Controls.K_AXIS, "code": jm.axis, "dir": ndir})
			return
		if prev_dir != 0:
			var rel := Controls.actions_for_axis(jm.axis, prev_dir)
			if not rel.is_empty():
				_dispatch_acts(rel, false, true)
		if ndir != 0:
			var prs := Controls.actions_for_axis(jm.axis, ndir)
			if not prs.is_empty():
				_dispatch_acts(prs, true, false)
		return
	if not (event is InputEventKey):
		return
	var kc: int = (event as InputEventKey).keycode
	var pressed: bool = event.pressed and not event.echo
	var released: bool = not event.pressed and not event.echo
	# R7: while the CONTROLS page is capturing, raw key presses are binds
	# (presses only - a release must not re-run the capture)
	if state == "settings" and ctrl_capture:
		if pressed:
			# R6: TAB cycles the capture target slot (W/S stay bindable keys)
			if kc == KEY_TAB:
				_ctrl_cycle(1)
			else:
				_capture_key(kc)
		return
	_dispatch_acts(Controls.actions_for_key(kc), pressed, released)

# Shared input dispatch: keys, mouse-mirrored acts and gamepad acts all land
# here. `pressed` / `released` are edge flags for the hold-to-charge actions.
func _dispatch_acts(acts: Array, pressed: bool, released: bool) -> void:
	if pressed and acts.has("fullscreen"):
		toggle_fullscreen()
		return
	if state == "levelup":
		if pressed and Time.get_ticks_msec() - levelup_at > LEVELUP_GRACE_MS:
			_handle_levelup_acts(acts)
		return
	if state == "settings":
		if pressed:
			_handle_settings_acts(acts)
		return
	if state == "paused":
		if pressed:
			_handle_pause_acts(acts)
		return
	if state == "menu" or state == "hangar":
		if pressed:
			_handle_hangar_acts(acts)
		return
	if state == "gameover":
		if pressed:
			if acts.has("confirm") and not acts.has("retry"):
				state = "menu"  # return to the hangar to spend essence
				menu_mode = "main"
				confirm_opt = ""
			elif acts.has("retry"):
				_retry_run()  # instant retry, skip the hangar
		return
	if state == "continue":
		if pressed:
			if acts.has("confirm"):
				_do_continue()
			elif acts.has("back"):
				_game_over(false)
		return
	# state == "game" (menu / hangar / gameover all handled above)
	if acts.has("fire"):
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
	elif acts.has("secondary"):
		# R5b/R5c: TAP fires a normal volley (1 cell); HOLD winds the charge
		# shot and releasing at full spends CHARGE_COST cells on the heavy one.
		# Echo is excluded upstream, so one press = one wind-up.
		if pressed:
			sec_charging = true
			sec_charge = 0.0
		elif released and sec_charging:
			sec_charging = false
			if sec_charge >= 1.0:
				fire_secondary_charge()
			else:
				fire_secondary()
	elif acts.has("music"):
		if pressed:
			music_on = not music_on
			if music_on:
				music_active.play()
				music_active.volume_db = MUSIC_VOL
				if boss != null and boss_music_idx < 0:
					# music was off when the boss spawned: start its leitmotif now
					start_boss_music(((boss_count - 1) % 8) + 1)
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
				heat_player.stop()
				heat_on = false
				heat_level = 0.0
	elif acts.has("hangar"):
		if pressed:
			# open the hangar mid-run (spend without dying); the run is preserved
			player.charging = false
			player.charge = 0.0
			_cancel_sec_charge()
			state = "hangar"
			hangar_from_title = false
			menu_mode = "main"
			confirm_opt = ""
	elif acts.has("pause"):
		if pressed:
			# cancel any in-progress charge
			if player:
				player.charging = false
				player.charge = 0.0
			_cancel_sec_charge()
			state = "paused"  # no autosave here: menus are not save triggers
			menu_mode = "main"
			menu_index = 0
			confirm_opt = ""

# Pause menu: run-level actions. The equipment (powerup) slots live in the
# hangar sub-window, not here.
func pause_options() -> Array:
	return ["resume", "save", "load", "new_game", "ascend", "options"]

# Gamepad axis edge latch: returns [previous_dir, new_dir], each -1/0/1.
func _joy_axis_update(axis: int, value: float) -> Array:
	var dir := 0
	if value >= Controls.PAD_DEADZONE:
		dir = 1
	elif value <= -Controls.PAD_DEADZONE:
		dir = -1
	var prev: int = int(joy_axes.get(axis, 0))
	if prev != dir:
		joy_axes[axis] = dir
	return [prev, dir]

func _handle_pause_input(kc: int) -> void:
	_handle_pause_acts(Controls.actions_for_key(kc))

# R6: acts core - keyboard and mouse both enter here, so a mouse action runs
# exactly the code path of the key it mirrors.
func _handle_pause_acts(acts: Array) -> void:
	# slot picker shares the hangar's load/save handler
	if menu_mode == "load" or menu_mode == "save":
		_handle_slot_acts(acts)
		return
	var opts := pause_options()
	if acts.has("move_up"):
		confirm_opt = ""
		menu_index = (menu_index + opts.size() - 1) % opts.size()
		play_sound("ui_hover")
	elif acts.has("move_down"):
		confirm_opt = ""
		menu_index = (menu_index + 1) % opts.size()
		play_sound("ui_hover")
	elif acts.has("confirm"):
		match opts[menu_index]:
			"resume":
				state = "game"
				play_sound("ui_click")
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
			"ascend":
				# B6 part 2: prestige the run. Denials fire on the FIRST press
				# (a confirm dance for an action that can't run is just noise);
				# only a legal ascend takes the two-press path like NEW GAME.
				var lvl := int(player.level) if player else 0
				if Meta.ng_plus >= Game.NG_MAX:
					confirm_opt = ""
					play_sound("denied")
					show_toast("NG+ CAP REACHED (NG+%d)" % Game.NG_MAX, Color(0.75, 0.8, 1.0), 2.0)
				elif not Game.can_ascend(lvl):
					confirm_opt = ""
					play_sound("denied")
					show_toast("ASCEND NEEDS LEVEL %d  -  YOU ARE LV %d" % [Game.NG_FROM_LEVEL, lvl], Color(0.75, 0.8, 1.0), 2.0)
				elif confirm_opt == "ascend":
					confirm_opt = ""
					Meta.ascend(self)
					play_sound("level_up")
					var n := Meta.ng_plus
					show_toast("ASCENDED  -  NG+%d:  ENEMY HP +%d%%  ESSENCE +%d%%" % [n, int(Game.NG_HP_STEP * 100.0 * n), int(Game.NG_ESSENCE_STEP * 100.0 * n)], Color(1.0, 0.85, 0.3), 2.6)
					start_game()
				else:
					confirm_opt = "ascend"
					play_sound("pickup")
			"load":
				confirm_opt = ""
				menu_mode = "load"
				tree_index = 0
				play_sound("pickup")
			"save":
				confirm_opt = ""
				menu_mode = "save"
				tree_index = 0
				play_sound("pickup")
	elif acts.has("options"):
		# direct shortcut to settings (documented above; was lost in the
		# pause-menu refactor and caught by _test_settings.gd)
		open_settings("paused")
	elif acts.has("hangar"):
		# the equipment slots live in the hangar sub-window; hop over from pause
		player.charging = false
		player.charge = 0.0
		state = "hangar"
		hangar_from_title = false
		menu_mode = "main"
		confirm_opt = ""
		menu_index = 0
	elif acts.has("back"):
		if menu_mode != "main":
			menu_mode = "main"
			confirm_opt = ""
		else:
			state = "game"
			play_sound("pickup")

# --- #4 (2026-12-16): settings UI extracted to settings_ui.gd -------------------
# These wrappers keep the old method names used across main.gd, hud.gd and the
# tests; the model, persistence and overlay drawing live in settings_ui.gd.
func open_settings(back: String) -> void:
	if settings_ui != null:
		settings_ui.open_settings(back)

func settings_value(i: int) -> String:
	return settings_ui.settings_value(i) if settings_ui != null else "?"

func _vol_db(pct: int) -> float:
	return settings_ui.vol_db(pct) if settings_ui != null else 0.0

func music_bus_db() -> float:
	return settings_ui.music_bus_db() if settings_ui != null else AudioBus.MUSIC_TRIM_DB

func _apply_volumes() -> void:
	if settings_ui != null:
		settings_ui.apply_volumes()

func _settings_cycle(i: int) -> void:
	if settings_ui != null:
		settings_ui.settings_cycle(i)

func _handle_settings_input(kc: int) -> void:
	if settings_ui != null:
		settings_ui.handle_settings_input(kc)

func _handle_settings_acts(acts: Array) -> void:
	if settings_ui != null:
		settings_ui.handle_settings_acts(acts)

func _handle_controls_input(acts: Array) -> void:
	if settings_ui != null:
		settings_ui.handle_controls_input(acts)

func _capture_key(kc: int) -> void:
	if settings_ui != null:
		settings_ui.capture_key(kc)

func _capture_button(btn: int) -> void:
	if settings_ui != null:
		settings_ui.capture_button(btn)

func _capture_binding(binding: Dictionary) -> void:
	if settings_ui != null:
		settings_ui.capture_binding(binding)

func _ctrl_cycle(dir: int) -> void:
	if settings_ui != null:
		settings_ui.ctrl_cycle(dir)

func _cycle_equip(dir: int) -> void:
	var avail := [""] + Game.unlocked_mods(player.level)
	var cur: String = player.loadout[equip_index]
	var idx := avail.find(cur)
	if idx < 0:
		idx = 0
	idx = (idx + dir + avail.size()) % avail.size()
	player.loadout[equip_index] = avail[idx]
	_apply_loadout_stats()

# T1: loadout swaps can change stat ceilings (glass/heavy/chronovore) -
# recompute and clamp current values so nothing exceeds the new maximum.
func _apply_loadout_stats() -> void:
	if player == null:
		return
	Meta.recompute(player)
	player.shield_hp = mini(player.shield_hp, player.shield_max)
	player.proj_hp = minf(player.proj_hp, player.proj_max)   # proj_hp is FLOAT: mini() would truncate it
	player.stamina = minf(player.stamina, player.stamina_max)
	player.chrono = minf(player.chrono, player.chrono_max)

# Title-screen options: entering a run + global settings. The hangar (ship
# systems) is reached via the HANGAR entry, not mixed in here.
func title_options() -> Array:
	return ["new_game", "daily", "load", "hangar", "record", "hints", "difficulty", "mode", "overclock", "challenge", "settings"]

# Hangar options: ship-side management only. Mid-run (state "hangar") you can
# also resume + save the live run; EQUIPMENT only exists while a run is live
# (the loadout lives on the player, it is not part of a save slot).
func hangar_options() -> Array:
	var opts := []
	if hangar_from_title:
		opts.append("back")
		opts.append("hull")  # N9: pick the ship's fractal frame before a run
		opts.append("pilot")  # CHAR1: pick the pilot before a run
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
	_handle_hangar_acts(Controls.actions_for_key(kc))

# R6: acts core (see _handle_pause_acts)
func _handle_hangar_acts(acts: Array) -> void:
	if menu_mode == "record":
		# B8: the RECORD screen is read-only - any of back/confirm leaves it
		if acts.has("back") or acts.has("confirm"):
			menu_mode = "main"
			confirm_opt = ""
			play_sound("pickup")
		return
	if menu_mode == "hints":
		_handle_hints_acts(acts)
		return
	if menu_mode == "challenge":
		_handle_challenge_acts(acts)
		return
	if menu_mode == "shop":
		_handle_shop_acts(acts)
		return
	if menu_mode == "load" or menu_mode == "save":
		_handle_slot_acts(acts)
		return
	if menu_mode == "weapons":
		_handle_weapons_acts(acts)
		return
	if menu_mode == "loadout":
		_handle_loadout_acts(acts)
		return
	if menu_mode == "hull":
		_handle_hull_acts(acts)
		return
	if menu_mode == "pilot":
		_handle_pilot_acts(acts)
		return
	# menu_mode == "main"
	var opts: Array = title_options() if state == "menu" else hangar_options()
	if acts.has("move_up"):
		confirm_opt = ""
		menu_index = (menu_index + opts.size() - 1) % opts.size()
		play_sound("ui_hover")
	elif acts.has("move_down"):
		confirm_opt = ""
		menu_index = (menu_index + 1) % opts.size()
		play_sound("ui_hover")
	elif acts.has("confirm") or acts.has("move_right"):
		play_sound("ui_click")
		_select_option(opts[menu_index])
	elif acts.has("back"):
		if hangar_from_title:
			# leave the bay and return to the title screen
			state = "menu"
			hangar_from_title = false
			menu_mode = "main"
			menu_index = 0
			confirm_opt = ""
		elif state == "hangar":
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
			build_index = 0
			play_sound("pickup")
		"hull":
			# N9: hull-frame picker (title hangar only - applies to the NEXT run)
			confirm_opt = ""
			menu_mode = "hull"
			hull_menu_index = 0
			for i in Game.SHIP_HULLS.size():
				if str(Game.SHIP_HULLS[i]["id"]) == Meta.ship_hull:
					hull_menu_index = i
			play_sound("pickup")
		"pilot":
			# CHAR1: pilot picker (title hangar only - applies to the NEXT run)
			confirm_opt = ""
			menu_mode = "pilot"
			pilot_menu_index = 0
			for i in Game.PILOTS.size():
				if str(Game.PILOTS[i]["id"]) == Meta.ship_pilot:
					pilot_menu_index = i
			play_sound("pickup")
		"new_game":
			if confirm_opt == "new_game":
				confirm_opt = ""
				# D2 F9: title NEW GAME starts a new run with the CURRENT profile.
				# Title HANGAR purchases (upgrades, fuel, hull, ARSENAL tokens,
				# weapons) therefore apply to the next run instead of being wiped.
				# A fresh profile is zero on launch (Meta._ready) or via the pause
				# menu's NEW GAME ("abandon this run and start fresh").
				play_sound("buy")
				start_game()
			else:
				confirm_opt = "new_game"
				play_sound("pickup")
		"daily":
			if confirm_opt == "daily":
				confirm_opt = ""
				play_sound("buy")
				start_daily_run()
			else:
				confirm_opt = "daily"
				play_sound("pickup")
		"load":
			confirm_opt = ""
			menu_mode = "load"
			tree_index = 0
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
			shop_scroll = 0.0  # always enter the shop at the top
			play_sound("pickup")
		"settings":
			confirm_opt = ""
			open_settings(state)
		"record":
			# B8: the RECORD screen rides the title's menu_mode dispatch
			confirm_opt = ""
			menu_mode = "record"
			play_sound("pickup")
		"hints":
			# #37: re-read screen for the one-time hint cards
			confirm_opt = ""
			menu_mode = "hints"
			hint_index = 0
			play_sound("pickup")
		"challenge":
			# #24: toggle custom challenge rules for the next run
			confirm_opt = ""
			menu_mode = "challenge"
			challenge_index = 0
			play_sound("pickup")
		"save":
			confirm_opt = ""
			menu_mode = "save"
			tree_index = 0
			play_sound("pickup")
		"resume":
			confirm_opt = ""
			state = "game"
			play_sound("level_up")

# Equipment-slot screen (moved here from the pause menu). A/D picks a slot,
# W/S cycles the mod in it. Only reachable while a run is live.
# N9: hull-frame picker (title hangar). Confirm writes Meta.ship_hull; the
# frame is read at the NEXT start_game (player.hull before add_world), so
# mid-run visits are intentionally not offered. Persistence rides the normal
# save triggers, same discipline as weapon equips.
func _handle_hull_acts(acts: Array) -> void:
	var n := Game.SHIP_HULLS.size()
	if acts.has("move_up"):
		hull_menu_index = (hull_menu_index + n - 1) % n
		play_sound("ui_hover")
	elif acts.has("move_down"):
		hull_menu_index = (hull_menu_index + 1) % n
		play_sound("ui_hover")
	elif acts.has("confirm") or acts.has("move_right"):
		var id: String = str(Game.SHIP_HULLS[hull_menu_index]["id"])
		if id == Meta.ship_hull:
			play_sound("ui_click")
		elif Game.hull_valid(id):
			Meta.ship_hull = id
			play_sound("ui_click")
			play_sound("level_up")
	elif acts.has("back"):
		menu_mode = "main"
		play_sound("pickup")

# CHAR1: pilot picker - same nav shape as the hull picker (acts core, R6).
func _handle_pilot_acts(acts: Array) -> void:
	var n := Game.PILOTS.size()
	if acts.has("move_up"):
		pilot_menu_index = (pilot_menu_index + n - 1) % n
		play_sound("ui_hover")
	elif acts.has("move_down"):
		pilot_menu_index = (pilot_menu_index + 1) % n
		play_sound("ui_hover")
	elif acts.has("confirm") or acts.has("move_right"):
		var id: String = str(Game.PILOTS[pilot_menu_index]["id"])
		if id == Meta.ship_pilot:
			play_sound("ui_click")
		elif Game.pilot_valid(id):
			Meta.ship_pilot = id
			play_sound("ui_click")
			play_sound("level_up")
	elif acts.has("back"):
		menu_mode = "main"
		play_sound("pickup")

func _handle_loadout_input(kc: int) -> void:
	_handle_loadout_acts(Controls.actions_for_key(kc))

# R6: acts core (see _handle_pause_acts)
func _handle_loadout_acts(acts: Array) -> void:
	# #13: the slot count is 4 when a MOD CORE unlocked the extra slot
	var n: int = player.equip_slots() if player != null else 3
	if acts.has("move_left"):
		equip_index = (equip_index + n - 1) % n
		play_sound("pickup")
	elif acts.has("move_right"):
		equip_index = (equip_index + 1) % n
		play_sound("pickup")
	elif acts.has("move_up") or acts.has("move_down"):
		var dir := 1 if acts.has("move_down") else -1
		_cycle_equip(dir)
	elif acts.has("confirm"):
		# #22: load the selected build-locker slot into the ship
		if player != null and Meta.apply_build(build_index, player):
			_apply_loadout_stats()
			play_sound("level_up")
			show_toast("BUILD %d LOADED" % (build_index + 1), Color(0.5, 0.9, 1.0), 1.4)
		else:
			play_sound("denied")
	elif acts.has("delete"):
		# #22: lock the current loadout into the selected build-locker slot
		if player != null and Meta.save_build(build_index, player.loadout):
			play_sound("buy")
			show_toast("BUILD %d LOCKED" % (build_index + 1), Color(0.5, 0.9, 1.0), 1.4)
		else:
			play_sound("denied")
	elif acts.has("phase"):
		build_index = (build_index + 1) % Meta.BUILD_SLOTS
		play_sound("pickup")
	elif acts.has("back"):
		menu_mode = "main"
		play_sound("pickup")

func _handle_weapons_input(kc: int) -> void:
	_handle_weapons_acts(Controls.actions_for_key(kc))

# R6: acts core (see _handle_pause_acts)
func _handle_weapons_acts(acts: Array) -> void:
	var weapons: Array = [""]
	for wid in Meta.unlocked_weapons:
		weapons.append(wid)
	if acts.has("move_up"):
		weapon_menu_index = (weapon_menu_index + weapons.size() - 1) % weapons.size()
		play_sound("pickup")
	elif acts.has("move_down"):
		weapon_menu_index = (weapon_menu_index + 1) % weapons.size()
		play_sound("pickup")
	elif acts.has("confirm"):
		var wid: String = weapons[weapon_menu_index]
		Meta.equip_weapon(wid)
		# R5a: push the equip to the LIVE player immediately. Firing reads
		# player.equipped_weapon, which is only copied at run start
		# (Meta.apply_to_player) — so before this, equipping mid-run (pause ->
		# hangar keeps the run alive) silently did nothing until the next run.
		# Read back Meta.equipped_weapon (not wid) so the unlocked-guard inside
		# equip_weapon is respected.
		if player != null:
			player.equipped_weapon = Meta.equipped_weapon
		play_sound("level_up")
	elif acts.has("back"):
		menu_mode = "main"
		play_sound("pickup")

func _handle_shop_input(kc: int) -> void:
	_handle_shop_acts(Controls.actions_for_key(kc))

# R6: acts core (see _handle_pause_acts)
# #30: shop acts + forge row list live in shop_ui.gd; these are thin delegates.
func _forge_rows() -> Array:
	return shop_ui.forge_rows() if shop_ui != null else []

func _handle_shop_acts(acts: Array) -> void:
	if shop_ui != null:
		shop_ui.handle_acts(acts)

# --- save/load tree: slot -> its single autosave -----------------------------
# Each save slot branches to ONE sub-row: its own autosave lane (autosave_N).
# The general autosave lane is a top-level row, not a sub-row. Autosaves are
# never deleted, only overwritten when the score beats the previous one.
const TREE_N := 3 * 2 + 1  # 7 rows: 3 saves x (save + 1 autosave) + general

func _tree_row(i: int) -> Dictionary:
	if i == TREE_N - 1:
		# last row: the general autosave lane for runs never saved to a slot
		return {"kind": "general", "slot": 0, "lane": Meta.AUTOSAVE_GENERAL}
	var g := i / 2
	var r := i % 2
	if r == 0:
		return {"kind": "slot", "slot": g + 1}
	# each save shows only ITS OWN autosave lane -- never another slot's
	return {"kind": "autosave", "slot": g + 1, "lane": g + 1}

func _handle_slot_input(kc: int) -> void:
	_handle_slot_acts(Controls.actions_for_key(kc))

# R6: acts core (see _handle_pause_acts)
func _handle_slot_acts(acts: Array) -> void:
	var n := TREE_N
	if acts.has("move_up"):
		confirm_opt = ""
		tree_index = (tree_index + n - 1) % n
	elif acts.has("move_down"):
		confirm_opt = ""
		tree_index = (tree_index + 1) % n
	elif acts.has("confirm") or acts.has("move_right"):
		var row := _tree_row(tree_index)
		if menu_mode == "load":
			# loading overwrites the current run -> require a second press
			if confirm_opt == "load":
				confirm_opt = ""
				var ok := Meta.load_slot(row["slot"], self) if row["kind"] == "slot" else Meta.load_autosave(self, row["lane"])
				if ok:
					play_sound("level_up")
					sync_region(true)
					if Meta.last_load_used_backup:
						show_toast("SAVE WAS CORRUPTED - RESTORED THE LAST-GOOD BACKUP", Color(1.0, 0.85, 0.35), 3.0)
					elif Meta.last_load_report.size() > 0:
						# #2: a degraded-but-loadable save -> say how many issues were repaired
						show_toast("SAVE LOADED - %d ISSUE(S) REPAIRED" % Meta.last_load_report.size(), Color(1.0, 0.85, 0.35), 2.4)
				else:
					play_sound("denied")
					# B7: say WHY (newer-version refusal, corrupt file, ...) if Meta has a line for it
					if Meta.last_load_error != "":
						show_toast(Meta.last_load_error, Color(1.0, 0.45, 0.35), 3.0)
						Meta.last_load_error = ""
			else:
				confirm_opt = "load"
				play_sound("pickup")
		else:  # save (non-destructive, no confirm needed)
			if row["kind"] != "slot":
				play_sound("denied")  # autosave/general lanes are written by checkpoints only
				return
			Meta.save_slot(row["slot"], self)
			hud.load_high_score()  # a slot write can raise the derived best
			play_sound("buy")
			menu_mode = "main"
	elif acts.has("delete"):
		# saves AND autosaves are deletable, both behind the same two-press confirm
		var row := _tree_row(tree_index)
		if confirm_opt == "delete":
			confirm_opt = ""
			if row["kind"] == "slot":
				Meta.delete_slot(row["slot"])
				hud.load_high_score()  # deleting the best slot can lower the derived best
			else:
				Meta.delete_autosave(row["lane"])
			play_sound("denied")
		else:
			confirm_opt = "delete"
			play_sound("pickup")
	elif acts.has("back"):
		confirm_opt = ""
		menu_mode = "main"
		play_sound("pickup")

# --- R6: mouse menu navigation ---------------------------------------------------
# Clicks / wheel / RMB in menu states route through the HUD hit-region registry
# (hud.gd _hot) so a mouse action runs the SAME _handle_*_acts path as the key
# it mirrors. Gameplay never consults the registry: hot rects only exist while a
# menu screen is drawing.
func _menu_mouse(mb: InputEventMouseButton) -> bool:
	var btn := mb.button_index
	if btn == MOUSE_BUTTON_WHEEL_UP or btn == MOUSE_BUTTON_WHEEL_DOWN:
		return _menu_wheel(1 if btn == MOUSE_BUTTON_WHEEL_DOWN else -1)
	if not mb.pressed:
		return false
	if btn == MOUSE_BUTTON_LEFT:
		return _menu_click(mb.position)
	if btn == MOUSE_BUTTON_RIGHT:
		return _menu_back()
	return false

# Click a row: hover already tracks the cursor, so the clicked row IS the
# selected one and the click is the confirm press. Without hover (cursor not
# seen yet) the first click only selects. Direct-act rects (gameover /
# continue buttons) fire immediately.
func _menu_click(win_pos: Vector2) -> bool:
	if hud == null:
		return false
	var d := hud.hot_at(hud.to_local(win_pos))
	if d.is_empty():
		return false
	var act := str(d.get("act", ""))
	if act != "":
		_menu_act(act)
		return true
	var list := str(d.get("list", ""))
	var idx := int(d.get("index", -1))
	if list == "" or idx < 0:
		return false
	if _list_index(list) != idx:
		_list_select(list, idx)
		return true
	_list_confirm(list)
	return true

# Gameover / continue direct buttons - mirror the keyboard exits exactly.
func _menu_act(act: String) -> void:
	match act:
		"hangar":
			state = "menu"  # ship lost -> hangar to spend essence (same as confirm)
			menu_mode = "main"
			confirm_opt = ""
			play_sound("pickup")
		"retry":
			_retry_run()
		"continue":
			_do_continue()
		"giveup":
			_game_over(false)

# RMB = the back/cancel key, per menu context.
func _menu_back() -> bool:
	match state:
		"menu", "hangar":
			_handle_hangar_acts(["back"])
		"paused":
			_handle_pause_acts(["back"])
		"settings":
			_handle_settings_acts(["back"])
		_:
			return false
	return true

# Wheel = the W/S path, per menu context (also covers R8's longer shop lists).
func _menu_wheel(dir: int) -> bool:
	var mv := ["move_down"] if dir > 0 else ["move_up"]
	match state:
		"menu", "hangar":
			_handle_hangar_acts(mv)
		"paused":
			_handle_pause_acts(mv)
		"settings":
			_handle_settings_acts(mv)
		_:
			return false
	return true

# --- list plumbing shared by hover-select, click and wheel ----------------------
func _list_index(list: String) -> int:
	match list:
		"main", "pause":
			return menu_index
		"shop":
			return shop_index
		"slots":
			return tree_index
		"settings":
			return settings_index
		"controls":
			return ctrl_index
		"weapons":
			return weapon_menu_index
		"equip":
			return equip_index
		"builds":
			return build_index
		"levelup":
			return levelup_index
		"hints":
			return hint_index
		"challenge":
			return challenge_index
	return -1

func _list_select(list: String, idx: int) -> void:
	match list:
		"main", "pause":
			menu_index = idx
		"shop":
			shop_index = idx
		"slots":
			tree_index = idx
		"settings":
			settings_index = idx
		"controls":
			ctrl_index = idx
		"weapons":
			weapon_menu_index = idx
		"equip":
			equip_index = idx
		"builds":
			build_index = idx
		"levelup":
			levelup_index = idx
		"hints":
			hint_index = idx
		"challenge":
			challenge_index = idx
	confirm_opt = ""

func _list_confirm(list: String) -> void:
	match list:
		"main":
			_handle_hangar_acts(["confirm"])
		"pause":
			_handle_pause_acts(["confirm"])
		"settings":
			_handle_settings_acts(["confirm"])
		"controls":
			_handle_controls_input(["confirm"])
		"weapons":
			_handle_weapons_acts(["confirm"])
		"shop":
			_handle_shop_acts(["confirm"])
		"slots":
			_handle_slot_acts(["confirm"])
		"equip":
			# the loadout screen has no confirm key: clicking the selected
			# slot cycles its mod (the W/S path)
			_handle_loadout_acts(["move_down"])
		"builds":
			# #22: clicking the selected build slot loads it into the ship
			_handle_loadout_acts(["confirm"])
		"levelup":
			choose_levelup(levelup_index)
		"hints":
			pass
		"challenge":
			_handle_challenge_acts(["confirm"])

# Snap the backdrop to the region for the current wave (new run / loaded save).
func sync_region(instant: bool) -> void:
	if bg != null:
		bg.set_region(bg.region_for_wave(level), instant)
		set_movement(bg.region_for_wave(level) % MUSIC_MOVEMENTS, 0.0 if instant else MUSIC_FADE)
		if world3d != null:
			world3d.set_region(bg.region_idx)
			world3d.pulse_stars(1.0)
		if player != null and player.has_method("sync_plume_tint"):
			player.sync_plume_tint()   # #35: hover plume takes the region tint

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
	# M1: heat stems parallel to the movements; slot 0 (handmade) has none.
	heat_tracks.clear()
	heat_tracks.append(null)
	for hi in range(1, MUSIC_MOVEMENTS):
		heat_tracks.append(Music.load_wav("res://assets/music/movement_%d_heat.wav" % hi))
	# Lobby: calm hub track for the main screen / hangar (crossfaded by set_lobby)
	if FileAccess.file_exists("res://assets/music/lobby.wav"):
		lobby_stream = Music.load_wav("res://assets/music/lobby.wav")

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
	# M1: swap the heat stem to the new movement's stem (phase re-sync happens
	# in _update_music_heat). No stem for this movement = intensity off.
	if heat_player == null:
		return
	if idx < heat_tracks.size() and heat_tracks[idx] != null:
		if heat_player.stream != heat_tracks[idx]:
			heat_player.stream = heat_tracks[idx]
	else:
		heat_on = false
		heat_level = 0.0
		heat_player.stop()
		heat_player.stream = null

# Lobby music: crossfade between the wave movement and the calm hub track
# (menu/hangar/gameover/continue). The heat stem never plays in the lobby —
# its source is gated on state == "game" in _update_music_heat.
func set_lobby(on: bool) -> void:
	if on == in_lobby or lobby_stream == null or boss_music_idx >= 0:
		return   # nothing to do, or a live leitmotif owns the mix
	in_lobby = on
	var target: AudioStreamWAV = lobby_stream if on \
			else music_tracks[clampi(music_movement, 0, music_tracks.size() - 1)]
	var nxt: AudioStreamPlayer = music_player_b if music_active == music_player else music_player
	nxt.stream = target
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
	music_tween.tween_property(music_active, "volume_db", -60.0, MUSIC_FADE)
	music_tween.tween_property(nxt, "volume_db", MUSIC_VOL, MUSIC_FADE)
	music_active = nxt
	heat_on = false
	heat_level = 0.0
	heat_player.stop()
	heat_player.stream = null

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
	duck_sfx()   # #34: sidechain the SFX bus under the boss sting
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
	if phase >= 2:
		# #26 + #29 + #34: phase change punch (also fires for elite/no-music bosses)
		boss_phase_kick = 1.0
		if world3d != null:
			world3d.boss_fov_kick(1.0)
		duck_sfx()
	if boss_music_idx < 0 or not music_on:
		return
	var nxt: AudioStreamPlayer = music_boss_b if music_boss_active == 0 else music_boss_a
	var cur: AudioStreamPlayer = music_boss_a if music_boss_active == 0 else music_boss_b
	# N1(d): boss themes v2 - phase 3 uses the new "c" final-phase rendition,
	# falling back to the "b" track if a c file is missing.
	var st: AudioStreamWAV = Music.load_wav(_music_dir().boss_track_path(boss_music_idx, phase))
	if st == null:
		st = Music.load_wav(_music_dir().boss_track_path_fallback(boss_music_idx, phase))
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
	world3d.particle_src = particles   # G4a: 3-D particle pools draw from this
	bg3d_vp.add_child(world3d)
	if cam != null:
		world3d.cam2d = cam   # G3.1: live 2-D camera = gameplay-plane anchor/zoom
	world3d.mode_3d = p1_3d   # P1: arena becomes a real floor under a fixed cam
	# P1: the bullet-time grade moves onto the 3-D render - in floor mode the
	# full-screen quad samples bg3d_vp instead of the retired 2-D canvas.
	bt_quad.texture = bg3d_vp.get_texture() if p1_3d else bt_vp.get_texture()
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

func start_daily_run(key_override: String = "") -> void:
	start_game(true, key_override)

func _retry_run() -> void:
	if daily_mode and daily_key != "":
		start_daily_run(daily_key)
	else:
		start_game()

func _refresh_daily_menu() -> void:
	daily_menu_key = DailyRun.today_key()
	var g: Dictionary = DailyRun.ghost_for(daily_menu_key)
	daily_menu_best = int(g.get("score", 0)) if not g.is_empty() else -1

func daily_date() -> String:
	return DailyRun.format_key(daily_key)

func daily_menu_desc() -> String:
	if daily_menu_key == "":
		_refresh_daily_menu()
	if daily_menu_best >= 0:
		return "seed %s  \u00b7  ghost best %d" % [DailyRun.format_key(daily_menu_key), daily_menu_best]
	return "seed %s  \u00b7  no ghost yet" % DailyRun.format_key(daily_menu_key)

func _commit_daily_ghost() -> bool:
	if not daily_mode or daily_saved:
		return false
	daily_saved = true
	daily_ghost_on = false
	if world3d != null:
		world3d.set_ghost("", Vector2.ZERO, 0.0, false)
	if daily_rec_frames.size() < 2:
		return false
	var hnow: String = player.hull if player != null else Meta.ship_hull
	var lvl: int = maxi(level, int(Rec.run.get("level_peak", 0)))
	var ok: bool = DailyRun.record_ghost(daily_key, score, lvl, run_seconds, hnow, daily_seed, daily_rec_frames)
	if ok:
		_refresh_daily_menu()
		show_toast("DAILY GHOST SAVED - %d" % score, Color(0.55, 0.85, 1.0), 2.4)
	return ok

func _daily_after_step() -> void:
	if not daily_mode:
		return
	if state != "game" or player == null:
		if daily_ghost_on and world3d != null:
			world3d.set_ghost("", Vector2.ZERO, 0.0, false)
		return
	daily_play_ticks += 1
	if daily_play_ticks % DailyRun.GHOST_EVERY == 0 and daily_rec_frames.size() < DailyRun.GHOST_MAX_SAMPLES:
		daily_rec_frames.append([snappedf(player.position.x, 0.1), snappedf(player.position.y, 0.1), snappedf(player.facing, 0.001)])
	if daily_ghost_on and world3d != null:
		var s: Array = DailyRun.sample_at(daily_ghost_frames, daily_play_ticks)
		if s.is_empty():
			world3d.set_ghost("", Vector2.ZERO, 0.0, false)
		else:
			world3d.set_ghost(daily_ghost_hull, Vector2(float(s[0]), float(s[1])), float(s[2]), true)

func start_game(daily := false, key_override := "") -> void:
	if daily_mode and not daily_saved:
		_commit_daily_ghost()
	daily_mode = false
	daily_key = ""
	daily_seed = 0
	daily_sim_tick = 0
	daily_play_ticks = 0
	daily_rec_frames = []
	daily_saved = true
	daily_ghost_frames = []
	daily_ghost_hull = "sierpinski"
	daily_ghost_score = 0
	daily_ghost_on = false
	if world3d != null:
		world3d.set_ghost("", Vector2.ZERO, 0.0, false)
	if daily:
		daily_mode = true
		daily_key = key_override if key_override != "" else DailyRun.today_key()
		daily_seed = DailyRun.seed_for_key(daily_key)
		daily_saved = false
		var gbest: Dictionary = DailyRun.ghost_for(daily_key)
		daily_ghost_frames = gbest.get("frames", [])
		daily_ghost_hull = str(gbest.get("hull", "sierpinski"))
		daily_ghost_score = int(gbest.get("score", 0))
		daily_ghost_on = daily_ghost_frames.size() >= 2
	state = "game"
	# D2 F10: a title-opened hangar flag must not leak into the new run, or H
	# mid-run reopens the title-style bay (no RESUME/SAVE, ESC leaves the run).
	hangar_from_title = false
	# #12: a pending choice card never leaks between runs
	levelup_pending = 0
	levelup_choices = []
	levelup_index = 0
	# Singularity + transition + tutorial state never leaks between runs
	for bh in blackholes:
		bh.queue_free()
	blackholes.clear()
	warp_t = 0.0
	warp_banner = []
	warp_banner_done = true
	warp_pos_done = true
	tut_queue.clear()
	tut_wipe_level = 0
	tut_wipe_count = 0
	# tut_retrigger is NOT cleared here: a hint re-armed by 2 wipes survives
	# into the next run and is queued when the ask card is answered YES.
	_tac().reset()   # N7: squadrons/states never leak between runs
	# 2026-12-14: every new game opens with the tutorial question card (the
	# world stays frozen until it is answered - it IS the first card).
	tut_show = TUT_ASK
	tut_at = Time.get_ticks_msec()
	mouse_aim = false
	mouse_idle = MOUSE_AIM_IDLE
	joy_axes.clear()
	lmb_held = false
	rmb_held = false
	# R5c: a fresh run never inherits a wound secondary charge or a regen tick
	sec_charging = false
	sec_charge = 0.0
	fuel_regen_t = 0.0
	chrono_on = false   # R2: a fresh run never inherits a toggle
	chrono_trail_tick = 0   # #10: fresh run resets the time-trail cadence
	chrono_refund_total = 0.0   # #10: and the refund stat
	hud.new_record = false
	if player:
		player.queue_free()
	player = Player.new()
	player.game = self
	player.position = Vector2(PLAYER_SPAWN_X, Game.HEIGHT * 0.5)
	player.hull = Meta.ship_hull  # N9: must precede add_world - the proxy mesh bakes at registration
	player.pilot = Meta.ship_pilot  # CHAR1: pilot traits apply through apply_to_player's recompute
	add_world(player)
	Meta.apply_to_player(player)
	Game.ng_plus = Meta.ng_plus  # B6 part 2: the fresh run sits on the ascended baseline
	# #24: arm every stocked Overclock token for this run, then spend them.
	var armed := clampi(Meta.overclock_tokens, 0, Game.OVERCLOCK_TOKENS_MAX)
	Game.overclock_tokens = armed
	Meta.overclock_tokens = 0
	if armed > 0:
		var ess_pct := int(round((pow(float(Game.OVERCLOCK_TOKEN_MULTS["essence"]), float(armed)) - 1.0) * 100.0))
		show_toast("OVERCLOCK ×%d ARMED — HARDER FOES, +%d%% ESSENCE" % [armed, ess_pct], Color(1.0, 0.45, 0.9), 3.0)
	# #24: active challenge rules announce themselves at run start
	if Game.challenge_count() > 0:
		show_toast(Game.challenge_intro(), Color(1.0, 0.75, 0.35), 3.0)
	for arr in [bullets, enemies, powerups, fuel_pickups, particles, shards, enemy_bullets]:
		for n in arr:
			n.queue_free()
		arr.clear()
	if boss:
		boss.queue_free()
		boss = null
	stop_boss_music()   # a run can end mid-boss: never leak the leitmotif
	# NUKE: spend the stocked units at every fresh run start — each materialises
	# as a grabbable arena-clear drop just ahead of the player's spawn point.
	# (After the pickup-array clear above, or the spawns would be wiped.)
	# NUKE (2026-12-14, user request): nukes are now a KEY, not a pickup. Stock
	# survives between runs (rides the save) and is spent mid-flight with the
	# NUKE key (default N, rebindable in CONTROLS) - a full screen wipe where
	# every enemy ship explodes. The old spawn-as-drop trick was unreadable.
	if Meta.nuke_stock > 0:
		show_toast("NUKE ×%d LOADED — PRESS [%s] TO DETONATE" % [Meta.nuke_stock, Controls.key_label("nuke")], Color(1.0, 0.85, 0.3), 3.0)
	autosave_t = 0.0   # a fresh run doesn't checkpoint until it has actually been played
	score = 0
	next_boss_from = 0
	next_boss_score = 1400  # synced with Game.BOSS_FIRST
	reset_combo()
	level = 1
	_dda_reset()   # #17: every run starts in the neutral band
	hyper_shot_count = 0   # #19: fresh ring-bloom cadence
	shard_streak = 0   # #20: fresh pickup streak
	shard_streak_t = 0.0
	shard_streak_best = 0
	drone_t = 0.0   # #21: fresh support powerups
	drone_angle = 0.0
	drone_fire_cd = 0
	drone_fire_total = 0
	field_t = 0.0
	field_tick = 0
	field_zap_total = 0
	elite_toasted = false   # B6
	sync_region(true)
	damage_vignette = 0.0
	boss_phase_kick = 0.0
	particle_budget = 1.0
	_particle_budget_i = 0
	fallen_feed = 0.0
	hull_swaps = 0
	spawn_timer = 0
	director_cd = 600
	last_setpiece = ""
	setpiece = ""
	setpiece_script = []
	setpiece_i = 0
	setpiece_t = 0
	setpiece_spawned = {}
	boss_count = 0
	fallen_bosses = []   # N2: the fallen registry is per-run
	pu_drought = 0
	run_essence = 0
	last_continue_cost = 0
	play_tick = 0
	# #23: fresh end-of-run summary + sparkline + personal-best state
	run_seconds = 0
	score_hist.clear()
	last_run_summary = {}
	last_run_pb = false
	pb_toast_text = ""
	pb_toast_t = 0.0
	pb_crossed = false
	if hud != null:
		hud.load_high_score()
		run_prev_best = hud.high_score
	else:
		run_prev_best = 0
	Rec.run_start()   # B8: fresh run counters for the game-over deltas
	lives = int(Game.total_mult("lives")) + Meta.rank_of("secondwind")
	continues = int(Game.total_mult("continues")) + Meta.rank_of("continuum")
	if Game.challenge_active("one_life"):
		# #24: ONE LIFE rule - a single life and no continues
		lives = 1
		continues = 0
	var sb := int(Game.total_mult("shield_bonus"))
	if sb != 0:
		player.shield_max = maxi(2, player.shield_max + sb)
		player.shield_hp = player.shield_max
		# R1: the bonus feeds both shields — the deflector gets double weight
		player.proj_max = maxi(3, player.proj_max + sb * 2)
		player.proj_hp = player.proj_max
	if daily_mode and player != null:
		daily_rec_frames = [[player.position.x, player.position.y, player.facing]]
		var gtxt := ("  \u00b7  GHOST %d" % daily_ghost_score) if daily_ghost_on else "  \u00b7  NO GHOST YET"
		show_toast("DAILY %s  \u00b7  SEED %d%s" % [daily_date(), daily_seed, gtxt], Color(0.55, 0.85, 1.0), 3.0)
	play_sound("level_up")

# #7 (2026-12-16): per-weapon muzzle FX. Reads Game.MUZZLE_FX[id] and spawns
# that weapon's own spark / cone / ring / flash / shake signature at the
# muzzle. fx_scale = 1.0 for taps, >1 for charge releases. Returns the muzzle.
func _muzzle_fx(wid: String, a: float, fx_scale: float = 1.0) -> Vector2:
	var fx: Dictionary = Game.muzzle_fx(wid)
	var col: Color = fx.get("color", Color(1.0, 0.95, 0.6))
	var fwd := Vector2.from_angle(a)
	var muzzle: Vector2 = player.position + fwd * 26.0
	var n_sparks: int = int(round(float(int(fx.get("sparks", 2))) * fx_scale))
	if n_sparks > 0:
		spawn_sparks(muzzle, col, n_sparks)
	var n_cone: int = int(round(float(int(fx.get("cone", 0))) * fx_scale))
	if n_cone > 0:
		spawn_sparks_dir(muzzle, col.lerp(Color.WHITE, 0.25), n_cone, fwd)
	for rr in fx.get("rings", []):
		spawn_ring(muzzle, col.lerp(Color.WHITE, 0.35), float(rr) * fx_scale)
	var fl: float = float(fx.get("flash", 0.0)) * fx_scale
	if fl > 0.0 and world3d != null:
		world3d.flash_light(muzzle, col, fl, 0.35, 1.0)
	var sh: float = float(fx.get("shake", 0.0)) * fx_scale
	if sh > 0.0:
		add_shake(sh)
	return muzzle

func shoot() -> void:
	# LMB / SPACE is the PRIMARY trigger: it ALWAYS fires the default blaster
	# (charge shots route through fire_charge separately). The equipped boss
	# weapon lives on its own key — see fire_secondary() (R5b split).
	play_sound("shoot")
	var a: float = player.facing
	# #7: the blaster muzzle profile
	var muzzle: Vector2 = _muzzle_fx(Game.MASTERY_BLASTER, a)
	# #7 alt-fire: BURST MOD - every 3rd tap fires a fan instead of the flat shot
	if player.roll_burst_tap():
		var bn: int = player.burst_bolts()
		var bt: String = "hyper" if player.weapon_level >= 3 else "normal"
		for i in bn:
			add_bullet(player.position, a + (float(i) - float(bn - 1) * 0.5) * player.BURST_SPREAD, bt)
		spawn_ring(muzzle, Color(1.0, 0.75, 0.35), 10.0)
		play_sound("charge_ready", 0.6)
		return
	_shoot_default(a)

# R5b: the equipped boss weapon fires from the SECONDARY action (default E,
# rebindable in CONTROLS). One fuel cell per volley; dry = denied toast and
# no shot, so a dry weapon never silently becomes the blaster.
func fire_secondary() -> void:
	var wid: String = player.equipped_weapon
	if wid == "" or not Game.BOSS_WEAPONS.has(wid):
		play_sound("denied")
		show_toast("NO BOSS WEAPON EQUIPPED — OPEN THE HANGAR (%s)" % Controls.binding_names("hangar"), Color(0.75, 0.8, 1.0), 1.6)
		return
	if Meta.fuel_count(wid) <= 0:
		play_sound("denied")
		show_toast("%s DRY — BUY CELLS IN THE HANGAR" % Game.BOSS_WEAPONS[wid]["name"], Color(1.0, 0.55, 0.35), 1.6)
		return
	Meta.add_fuel(wid, -1)
	play_sound("shoot")
	var a: float = player.facing
	# #7: the equipped weapon's own muzzle profile
	_muzzle_fx(wid, a)
	match wid:
		"twin_fang":
			_shoot_twin_fang(a)
		"nova_burst":
			_shoot_nova_burst(a)
		"homing_lance":
			_shoot_homing_lance(a)
		"hydra_volley":
			_shoot_hydra_volley(a)
		"lattice_beam":
			_shoot_lattice_beam(a)
		"prism_spiral":
			_shoot_prism_spiral(a)
		"shard_chorus":
			_shoot_shard_chorus(a)
		"null_void":
			_shoot_null_void(a)
		_:
			_shoot_default(a)   # table-driven safety net for future weapons

# R5c: the charge shot — hold the secondary to full, release for a heavy
# volley: CHARGE_COST cells, piercing geometry, weapon_charge_mult damage on
# top of the POWER rank. Same denial paths as the tap volley.
func fire_secondary_charge() -> void:
	var wid: String = player.equipped_weapon
	if wid == "" or not Game.BOSS_WEAPONS.has(wid):
		play_sound("denied")
		show_toast("NO BOSS WEAPON EQUIPPED — OPEN THE HANGAR (%s)" % Controls.binding_names("hangar"), Color(0.75, 0.8, 1.0), 1.6)
		return
	var cost: int = Game.CHARGE_COST
	if Meta.fuel_count(wid) < cost:
		play_sound("denied")
		show_toast("%s CHARGE NEEDS %d CELLS — HAVE %d" % [Game.BOSS_WEAPONS[wid]["name"], cost, Meta.fuel_count(wid)], Color(1.0, 0.55, 0.35), 1.6)
		return
	Meta.add_fuel(wid, -cost)
	Rec.note("charges")
	Rec.note_run("charges_run")
	play_sound("charge_shot")
	var a: float = player.facing
	# R6.5 + #7: the charged volley uses the weapon's own muzzle profile, scaled
	# up for the charge, plus the forward cone in the sigil hue
	var wc: Color = Game.muzzle_fx(wid).get("color", Color(1.0, 0.95, 0.8))
	var muzzle: Vector2 = _muzzle_fx(wid, a, 1.6)
	spawn_sparks_dir(muzzle, wc.lerp(Color.WHITE, 0.2), 8, Vector2.from_angle(a))
	add_shake(5.0)
	# POWER (volley rank) and CHARGE (this volley's rank) stack, then the usual
	# player multipliers ride on top
	var dm: float = Meta.weapon_dmg_mult(wid) * Meta.weapon_charge_mult(wid) * float(player.damage_mult) * float(player.dmg_mult())
	match wid:
		"twin_fang":
			# two heavy piercing bolts, wide apart
			_add_boss_bullet(player.position + Vector2.from_angle(a + PI / 2.0) * 14.0, a, "twin_fang", dm)
			_add_boss_bullet(player.position - Vector2.from_angle(a + PI / 2.0) * 14.0, a, "twin_fang", dm)
		"nova_burst":
			# a 12-way star instead of the 8-way tap
			for i in 12:
				_add_boss_bullet(player.position, a + TAU * float(i) / 12.0, "nova_burst", dm)
		"homing_lance":
			# three seekers in a wide V
			for off in [-0.32, 0.0, 0.32]:
				_add_boss_bullet(player.position, a + off, "homing_lance", dm)
		"hydra_volley":
			# nine fangs — the tap's five, grown
			for i in 9:
				_add_boss_bullet(player.position, a + (float(i) - 4.0) * 0.16, "hydra_volley", dm)
		"lattice_beam":
			# three parallel heavy beams
			for perp in [-12.0, 0.0, 12.0]:
				_add_boss_bullet(player.position + Vector2.from_angle(a + PI / 2.0) * perp, a, "lattice_beam", dm)
		"prism_spiral":
			# twelve-way golden-angle refraction ring
			for i in 12:
				_add_boss_bullet(player.position, a + 0.618 * TAU * float(i), "prism_spiral", dm)
		"shard_chorus":
			# ring of bells
			for i in 10:
				_add_boss_bullet(player.position, a + TAU * float(i) / 10.0, "shard_chorus", dm)
		"null_void":
			# three void cores in a wide V
			for off in [-0.4, 0.0, 0.4]:
				_add_boss_bullet(player.position, a + off, "null_void", dm)
		_:
			_add_boss_bullet(player.position, a, "", dm)  # table-driven safety net

func _add_boss_bullet(x: Vector2, ang: float, t: String, dm: float) -> void:
	var b := Projectile.new()
	b.position = x
	b.type = t
	b.weapon_id = player.equipped_weapon
	b.game = self  # G3.3b: 3-D proxy registration back-ref
	b.lift_px = player.air_h  # fired mid-hop/hover: head leaves the lifted hull
	# R8 speeds: lances 15, void cores crawl, beams lumber, the rest run
	var spd := 19.0
	if t == "homing_lance":
		spd = 15.0
	elif t == "null_void":
		spd = 12.0
	elif t == "lattice_beam":
		spd = 13.0
	b.vel = Vector2.from_angle(ang) * spd
	# N6: identity weight rides the charge volley too (lattice 3x)
	# #7: weapon mastery rank rides the charge volley too
	b.dmg = maxi(1, int(ceil(4.0 * dm * Game.boss_wpn_dmg(str(b.weapon_id)) * player.mastery_mult(str(b.weapon_id)))))
	b.life = 150
	b.pierce = true
	add_world(b)
	bullets.append(b)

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

# --- R8 boss-weapon volley arms ----------------------------------------------

func _shoot_hydra_volley(a: float) -> void:
	# five-fang spread
	for i in 5:
		add_bullet(player.position, a + (float(i) - 2.0) * 0.16, "hydra_volley")

func _shoot_lattice_beam(a: float) -> void:
	# one slow, heavy beam straight down the barrel
	add_bullet(player.position, a, "lattice_beam")

func _shoot_prism_spiral(a: float) -> void:
	# five-bolt refracting arc
	for i in 5:
		add_bullet(player.position, a - 0.24 + 0.12 * float(i), "prism_spiral")

func _shoot_shard_chorus(a: float) -> void:
	# four-way cross that rotates with the aim
	for i in 4:
		add_bullet(player.position, a + TAU * float(i) / 4.0, "shard_chorus")

func _shoot_null_void(a: float) -> void:
	# two slow seeking void orbs
	add_bullet(player.position, a - 0.15, "null_void")
	add_bullet(player.position, a + 0.15, "null_void")

# R8: one place that knows the boss cycle order (spawn + music share it).
func _make_boss(idx: int) -> Node2D:
	match idx:
		0:
			return BOSS_SOLSTICE.new()
		1:
			return BOSS_MERKABA.new()
		2:
			return BOSS_AEGIS.new()
		3:
			return BOSS_HYDRA.new()
		4:
			return BOSS_TITAN.new()
		5:
			return BOSS_PRISM.new()
		6:
			return BOSS_CHOIR.new()
		_:
			return BOSS_MONOLITH.new()

# #16: boss name with its NG+ affix tag: "HYDRA [FRENZY · ARMORED]".
func _boss_title(b) -> String:
	var s: String = str(b.boss_name)
	if b.affixes.size() > 0:
		s += " [" + b.affix_names() + "]"
	return s

func _shoot_default(a: float) -> void:
	var lvl: int = player.weapon_level
	var extra := 1 if player.has_mod("overdrive") else 0
	if lvl == 1:
		add_bullet(player.position, a, "normal")
	elif lvl == 2:
		# 2-shot phase (2026-12-13): a tight twin volley as the step between the
		# single shot and the 3-shot hyper tier (was: straight to 1+2 spread).
		# Same total damage as the old spread volley (2+2 vs 2+1+1... kept at
		# two full-damage bolts so the tier still feels like a real upgrade).
		add_bullet(player.position, a - 0.07, "normal")
		add_bullet(player.position, a + 0.07, "normal")
	else:
		add_bullet(player.position, a, "hyper")
		add_bullet(player.position, a - 0.09, "hyper")
		add_bullet(player.position, a + 0.09, "hyper")
	for _i in extra:
		add_bullet(player.position, a, "hyper" if lvl >= 3 else "normal")

# Charge shots pierce - they re-hit the boss every overlapping frame, which
# shredded it. Blast power is unchanged vs everything else; only boss damage
# from charge shots is halved (2026-12-09). Floor of 1 keeps it non-zero.
func boss_damage_for(b) -> int:
	if b.type == "charge" or b.pierce:
		# R5c: charged boss bolts re-hit the boss every overlapping frame too,
		# so they share the same anti-shred discipline as the primary charge
		return maxi(1, int(float(b.dmg) * 0.5))
	return b.dmg

# --- B11 part 2: SHIELD SLAM (v7 T14, ties the shield to offense) ------------
# Release the shield key while the AEGIS is at FULL pips: spend stamina and
# detonate a ring of bolts around the hull. The stamina price is the anti-spam
# gate (boosting is the other claimant on the same pool), and the full-shield
# requirement means the slam is a "spent nothing, pay it forward" tool: block
# with a full bar, cash it in. Bolts reuse the normal bullet path, so damage,
# kills, drops and combo all behave exactly like a primary shot.
const SLAM_STAMINA_COST := 35.0
const SLAM_BOLTS := 10
const SLAM_BOLT_DMG := 6.0

func try_shield_slam() -> bool:
	if state != "game" or player == null:
		return false
	if player.shield_hp < player.shield_max or player.stamina < SLAM_STAMINA_COST:
		return false
	player.stamina -= SLAM_STAMINA_COST
	play_sound("charge_shot")
	play_sound("boom")
	add_shake(9.0)
	spawn_ring(player.position, Color(0.55, 0.85, 1.0), 30.0)
	spawn_sparks(player.position, Color(0.6, 0.9, 1.0), 14)
	if world3d != null:
		world3d.flash_light(player.position, Color(0.5, 0.8, 1.0), 0.12, 0.5, 0.9)
	for i in SLAM_BOLTS:
		add_bullet(player.position, TAU * float(i) / float(SLAM_BOLTS), "normal", SLAM_BOLT_DMG)
	return true

func fire_charge() -> void:
	play_sound("charge_shot")
	var a: float = player.facing
	var nose: Vector2 = player.position + Vector2.from_angle(a) * 26.0
	var b := Projectile.new()
	b.position = nose
	b.type = "charge"
	b.game = self  # G3.3b: 3-D proxy registration back-ref
	b.lift_px = player.air_h  # fired mid-hop/hover: head leaves the lifted hull
	b.vel = Vector2.from_angle(a) * 26.0
	b.dmg = int(ceil((14 + player.level * 2) * player.damage_mult * player.dmg_mult() * player.mastery_mult(Game.MASTERY_BLASTER)))
	b.life = 90
	add_world(b)
	bullets.append(b)
	# R6.5 + #7: launch flash from the blaster muzzle profile, charge-scaled,
	# plus the forward cone so the shot punches through the bloom floor
	# D2 F8: the old 10-spark forward cone stacked flat quad streaks into a column;
	# a tight 4-spark burst + two clean rings reads as one muzzle flash.
	var fwd := Vector2.from_angle(a)
	_muzzle_fx(Game.MASTERY_BLASTER, a, 1.8)
	spawn_sparks_dir(nose, Color(1.0, 0.9, 0.6), 4, fwd)
	spawn_ring(nose, Color(1.0, 0.95, 0.75), 9.0)
	spawn_ring(nose, Color(1.0, 0.85, 0.4), 15.0)
	add_shake(6.0)

func add_bullet(x: Vector2, ang: float, t: String, dmg_override: float = -1.0) -> void:
	var b := Projectile.new()
	b.position = x
	b.type = t
	b.weapon_id = player.equipped_weapon
	b.game = self  # G3.3b: 3-D proxy registration back-ref
	b.lift_px = player.air_h  # fired mid-hop/hover: head leaves the lifted hull
	# R8: lattice beams crawl, void orbs drift, everything else runs
	var sp := 18.0 if t == "normal" else (12.0 if t == "lattice_beam" else (14.0 if t == "null_void" else 22.0))
	b.vel = Vector2.from_angle(ang) * sp
	var dmg := 2 if t == "normal" else (1 if t == "spread" else 4)
	if player.has_mod("sharpshot"):
		dmg += 1
	b.dmg = int(ceil(float(dmg) * player.damage_mult * player.dmg_mult()))
	if Game.BOSS_WEAPONS.has(t):
		# R5c: the hangar FORGE power rank scales boss-weapon volley damage
		# N6: ...and the identity weight (BOSS_WPN_DMG) - lattice taps drill
		# #7: ...and the weapon's per-run mastery rank (+8% per rank)
		b.dmg = maxi(1, int(ceil(float(b.dmg) * Meta.weapon_dmg_mult(t) * Game.boss_wpn_dmg(t) * player.mastery_mult(t))))
		if t == "lattice_beam":
			b.pierce = true  # N6: the beam IS the weapon - it pierces a line
	elif Game.mastery_weapon_key(t) == Game.MASTERY_BLASTER:
		b.dmg = maxi(1, int(ceil(float(b.dmg) * player.mastery_mult(Game.MASTERY_BLASTER))))
	if dmg_override > 0.0:
		# F4: phantom volley - fixed damage, bypasses the loadout multiplier
		# (and mastery, like the other multipliers)
		b.dmg = int(ceil(dmg_override))
	add_world(b)
	bullets.append(b)

# L1: one source of truth for "the level changed - the region may have moved
# on": bg photo/palette crossfade, world3d star pulse, music-movement change.
# Called by the primary boss kill (with its banner side effects) and by the
# duo path, which used to skip the sync entirely when the SECOND boss died.
# Returns true when the region actually changed.
func _sync_region() -> bool:
	if bg == null or bg.region_for_wave(level) == bg.region_idx:
		return false
	bg.set_region(bg.region_for_wave(level))
	if world3d != null:
		world3d.set_region(bg.region_idx)
		world3d.pulse_stars(1.0)
	if player != null and player.has_method("sync_plume_tint"):
		player.sync_plume_tint()   # #35: hover plume takes the region tint
	# region-family music change: crossfade + make the crossing felt
	var mov := bg.region_for_wave(level) % MUSIC_MOVEMENTS
	if mov != music_movement:
		set_movement(mov, MUSIC_FADE)
		duck_music(-9.0, 2.4)
		add_bloom_pulse(1.6)
		add_flash(Color(0.55, 0.9, 1.0), 0.4)
	return true

# Weighted spawn table; new enemy types unlock as waves deepen.
#   dart (L1+) · spinner (L2+) · skitter (L2+) · nova (L3+) · striker (L3+)
#   halo (L3+, B14 torus family) · golem (L4+) · bulwark (L4+)
#   stella (L4+, B14 stellated family)
# L1: split from the roll so the regional bias is inspectable and testable.
# B12: lazy constructors for the decision brains (also built in _ready; the
# helpers just keep delegators safe if anything calls them earlier).
func _dir() -> SpawnDirector:
	if spawn_dir == null:
		spawn_dir = SpawnDirector.new()
		spawn_dir.game = self
	return spawn_dir

func _tac() -> EnemyTactics:
	if tactics == null:
		tactics = EnemyTactics.new()
		tactics.game = self
	return tactics

func _music_dir() -> MusicDirector:
	if music_dir == null:
		music_dir = MusicDirector.new()
		music_dir.game = self
	return music_dir

func ambient_pool() -> Array:
	# B12: the table (level gating + region bias) lives in spawn_director.gd.
	return _dir().ambient_pool(level)

func spawn_enemy() -> void:
	# N2: when a champion has fallen this run, a small chance turns the ambient
	# roll into its revenge visit (gate + chance live in spawn_director.gd).
	if _dir().fallen_ok(level, fallen_bosses):
		# N2 v2: essence-fed trigger forces the next revenge visit; otherwise
		# keep the original ambient chance roll.
		if _dir().fallen_forced(fallen_feed >= SpawnDirector.FALLEN_FEED_NEED, fallen_bosses):
			var pf: int = _dir().pick_fallen(fallen_bosses, randf())
			if pf >= 0:
				fallen_feed = float(_dir().feed_consume())
				_spawn_of("fallen", Vector2(-1.0, -1.0), pf)
				return
		if randf() < SpawnDirector.FALLEN_CHANCE:
			var fidx: int = _dir().pick_fallen(fallen_bosses, randf())
			if fidx >= 0:
				_spawn_of("fallen", Vector2(-1.0, -1.0), fidx)
				return
	# B12: weighted roll lives in spawn_director.gd
	_spawn_of(_dir().roll(ambient_pool()))

# --- wave director ----------------------------------------------------------

# B12: the archetype list lives in spawn_director.gd; aliased here.
const SETPIECES := SpawnDirector.SETPIECES

# B4 pool gates: clockwork and #18 cache_vault lean on the level-4 unlocks
# (bulwark, golem) and duel crowns a single elite (boss archetypes roam from
# L15, but the ELITE form is safe from L3), so they stay out of the roll until
# then. essence_rain, ambush_warp and mini_rush need no gate - the director
# itself is silent below L2 and their scripts only use L1/L2 fodder.
# last_setpiece keeps any archetype from firing back-to-back.
func _setpiece_pool() -> Array:
	# B12: pool gates + never-twice guard live in spawn_director.gd.
	return _dir().setpiece_pool(level, last_setpiece)

func _setpiece_script(kind: String) -> Array:
	# B12: the scripted tables live in spawn_director.gd.
	return _dir().script(kind)

func _start_setpiece() -> void:
	var pool := _setpiece_pool()
	setpiece = pool[randi() % pool.size()]
	last_setpiece = setpiece
	setpiece_script = _setpiece_script(setpiece)
	setpiece_i = 0
	setpiece_t = 0
	setpiece_spawned = {}
	setpiece_end = int(float(setpiece_script[setpiece_script.size() - 1][0]))
	# B12: banner copy lives in spawn_director.gd
	var b: Dictionary = _dir().banner(setpiece)
	show_banner(str(b["title"]), str(b["sub"]), b["col"])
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
	# essence rain's payday: every enemy in this piece pays double essence
	if setpiece == "essence_rain" and enemies.size() > 0:
		var e2 = enemies[enemies.size() - 1]
		if e2.get("shard_base") != null:
			e2.shard_base = int(e2.shard_base) * 2
	# #18 ambush warp's tell: a violet flash at every landing point
	if setpiece == "ambush_warp" and enemies.size() > 0:
		var wpos: Vector2 = enemies[enemies.size() - 1].position
		spawn_ring(wpos, Color(0.7, 0.55, 1.0), 9.0)
		spawn_sparks(wpos, Color(0.85, 0.75, 1.0), 4)
	# #18 cache vault's payday: the bulwark doors and golem core always drop
	if setpiece == "cache_vault" and (kind == "bulwark" or kind == "golem") and enemies.size() > 0:
		var e3 = enemies[enemies.size() - 1]
		if e3.get("drop_chance") != null:
			e3.drop_chance = 1.0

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
			# pacing polish: the breather shortens as levels deepen - L2 keeps
			# the original 18-28s of drip, each level beyond L2 shaves 60
			# steps off the pair, floored at 780 (~13s) so tempo tightens
			# with the run instead of staying static.
			director_cd = maxi(780, randi_range(1080, 1680) - maxi(0, level - 2) * 60)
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

# Returns the spawned enemy (N7 test harnesses hold on to it); existing callers
# ignore the return, so this is purely additive.
func _spawn_of(kind: String, at := Vector2(-1.0, -1.0), fallen_idx := -1):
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
		"halo":
			# B14 torus family: ring warden — the hole is safe passage
			e = HaloWarden.new()
			e.setup(player.level if player != null else 1)
		"stella":
			# B14 stellated family: thorn-cycle warden with radial volleys
			e = StellaWarden.new()
			e.setup(player.level if player != null else 1)
		"golem":
			e = DodecaGolem.new()
			e.setup(player.level)   # BALANCE2: level-scaled HP
		"orbiter":
			e = Orbiter.new()
			e.setup(player.level)   # BALANCE2: level-scaled HP
		"sniper":
			e = SniperWisp.new()
			e.setup(player.level)   # BALANCE2: level-scaled HP
		"splitter":
			e = Splitter.new()
			e.setup(player.level)   # BALANCE2: level-scaled HP
		"decoy":
			e = Decoy.new()
			e.setup(player.level)
		"miner":
			# B15: holds station forward and seeds a drifting Merkaba minefield
			e = MineMiner.new()
			e.setup(player.level)
		"bearer":
			# B15: frontal +/-70deg arc absorbs into a 3-hit shield
			e = ShieldBearer.new()
			e.setup(player.level)
		"zigzagger":
			# B15: ricochets wall-to-wall in hard Vs - fast and fragile
			e = ZigZagger.new()
			e.setup(player.level)
		"boss_elite":
			# full boss archetypes in normal waves - elite-scaled: modest HP,
			# small hitbox, no phase banners or music swaps. R8: all eight.
			match randi() % 8:
				0:
					e = BOSS_SOLSTICE.new()
				1:
					e = BOSS_MERKABA.new()
				2:
					e = BOSS_AEGIS.new()
				3:
					e = BOSS_HYDRA.new()
				4:
					e = BOSS_TITAN.new()
				5:
					e = BOSS_PRISM.new()
				6:
					e = BOSS_CHOIR.new()
				_:
					e = BOSS_MONOLITH.new()
			e.elite = true
			e.setup(player.level)
			# BALANCE2: roaming elites were 26+2L (~1-2 player hits) - now a
			# ~6-hit mini-boss on the same damage curve as full bosses.
			e.hp = int(ceil((14.0 + level * 2.0) * 6.0))
			e.max_hp = e.hp
			e.radius = 42.0
		"fallen":
			# N2: a boss killed this run returns as an ELITE enemy - the full
			# archetype (its whole move set IS the tell), elite-scaled and a notch
			# tankier than a random boss_elite. Crown ceremony fires in the tail.
			e = _make_boss(fallen_idx if fallen_idx >= 0 else randi() % 8)
			e.elite = true
			e.setup(player.level)
			# BALANCE2: fallen champions ~8 hits on the player-damage curve.
			e.hp = int(ceil((14.0 + level * 2.0) * 8.0))
			e.max_hp = e.hp
			e.radius = 46.0
	# B6: endless elite roll. The kind must be set BEFORE add_world — world3d
	# bakes the elite tint into the proxy material at registration. Walls and
	# roaming boss-elites (e.elite) are excluded.
	# #15: elites can also roll an AFFIX (frenzy / vital / lucky). A pinned
	# elite_force without elite_affix_force keeps the exact old stats (tests).
	var ek := ""
	var ea := ""
	if not (e is WaveWall) and e.get("elite") != true:
		ek = Game.elite_roll(level, randf(), elite_force)
		if ek != "" and (elite_force == "" or elite_affix_force != ""):
			ea = Game.roll_elite_affix(elite_affix_force, randf())
		if ea != "":
			e.set_meta("elite_affix", ea)   # before add_world: tint bakes here
		e.elite_kind = ek
		# N2 v2: fallen champions get the 3-D crown rig + the signature tell phase
	# meta BEFORE add_world (the proxy/crown bake at registration).
	if kind == "fallen":
		e.set_meta("fallen_crown", true)
	e.game = self
	add_world(e)
	enemies.append(e)
	if at.x >= 0.0:
		place_at(e, at)
	# N2 v2: tell starts after _ready/place_at so edge spawns slide in and
	# placed champions hold their post.
	if kind == "fallen" and e.has_method("begin_fallen_tell"):
		e.begin_fallen_tell()
	# difficulty: scale enemy HP and drop chance
	if e is not WaveWall:
		e.hp = int(ceil(float(e.hp) * Game.total_mult("enemy_hp") * dda_hp_mult()))
	if e.get("drop_chance") != null:
		e.drop_chance = clampf(float(e.drop_chance) * Game.total_mult("drop_chance"), 0.0, 1.0)
	if ek != "":
		_apply_elite(e, ek, ea)
	if kind == "fallen":
		_crowned_fallen(e)
	# N7: hand the enemy to the tactics brain (retreat denominator, elite tier).
	# Ambient EDGE spawns (at.x < 0: the drip and escorts) group into squadrons;
	# explicitly placed set-piece spawns fly solo - their formation is the
	# set-piece script's job.
	_tac().assign(e, at.x < 0.0)
	return e

# B6: apply an elite variant's stats. Armored soaks (2x hp, ember tint);
# champion presses (1.3x hp, 25% speed via the archetype's elite_speed).
# Either way it pays double essence, and the spawn announces it in gold.
# (Hitbox growth deferred: hit_radius() is a hardcoded per-archetype method,
# not a field — the tint + hp are the elite identity for now.)
func _apply_elite(e, kind: String, affix := "") -> void:
	if kind == "armored":
		e.hp = int(ceil(float(e.hp) * Game.ELITE_ARMORED_HP))
	elif kind == "champion":
		e.hp = int(ceil(float(e.hp) * Game.ELITE_CHAMP_HP))
		if e.get("elite_speed") != null:
			e.elite_speed = Game.ELITE_CHAMP_SPEED
	# #15: elite affix — generic stat modifiers on top of the kind
	var label := kind.to_upper()
	if affix != "" and Game.ELITE_AFFIXES.has(affix):
		var af: Dictionary = Game.ELITE_AFFIXES[affix]
		e.hp = int(ceil(float(e.hp) * float(af["hp"])))
		if e.get("elite_speed") != null:
			e.elite_speed = float(e.elite_speed) * float(af["speed"])
		if e.get("drop_chance") != null:
			e.drop_chance = clampf(float(e.drop_chance) * float(af["drop"]), 0.0, 1.0)
		e.set_meta("elite_affix", affix)
		label += " " + str(af["name"])
	if e.get("shard_base") != null:
		e.shard_base = int(e.shard_base) * 2
	if world3d != null:
		spawn_ring(e.position, Color(1.0, 0.8, 0.2), 10.0)
	if not elite_toasted:
		elite_toasted = true
		show_toast("ELITE VARIANT - " + label, Color(1.0, 0.8, 0.2), 2.5)

# --- N2: the boss <-> enemy cycle --------------------------------------------

# A boss killed this run joins the fallen registry (roster index, deduped,
# 0..7 only - junk from a restored save is filtered in meta._apply instead).
func _mark_fallen(idx: int) -> void:
	if idx >= 0 and idx <= 7 and not fallen_bosses.has(idx):
		fallen_bosses.append(idx)

# The crown ceremony: a fallen champion's entrance reads gold and named.
func _crowned_fallen(e) -> void:
	var nm: String = str(e.boss_name) if "boss_name" in e else "CHAMPION"
	var br: float = 12.0
	if e.has_method("tell_ring_radius"):
		br = maxf(12.0, float(e.tell_ring_radius()))
	spawn_ring(e.position, Color(1.0, 0.8, 0.2), br)
	spawn_sparks(e.position, Color(1.0, 0.85, 0.3), 8)
	show_toast("FALLEN CHAMPION - " + nm, Color(1.0, 0.8, 0.2), 2.2)
	play_sound("powerup")

# Promotion: the elite that survived PROMOTE_AFTER sim-seconds becomes a
# mini-boss - fuller tank, full heal, double essence, gold ceremony. Once only
# (the "promoted" node meta is the latch).
func _promote_elite(e) -> void:
	e.set_meta("promoted", true)
	# N7: junk-proof the base - ambient enemies don't declare max_hp (only the
	# boss scripts do), so fall back to current hp and only write max_hp back
	# where the field exists. Previously this read e.max_hp unguarded, which
	# would hard-error promoting a regular (non-boss) elite.
	var base: float = float(e.get("max_hp")) if e.get("max_hp") != null else float(e.hp)
	var mh := int(ceil(base * SpawnDirector.PROMOTE_HP_MULT))
	e.hp = mh
	if "max_hp" in e:
		e.max_hp = mh
	if e.get("shard_base") != null:
		e.shard_base = int(e.shard_base) * 2
	spawn_ring(e.position, Color(1.0, 0.8, 0.2), 14.0)
	spawn_ring(e.position, Color(1.0, 0.95, 0.6), 9.0)
	spawn_sparks(e.position, Color(1.0, 0.85, 0.3), 12)
	show_toast("ELITE PROMOTED - MINI-BOSS", Color(1.0, 0.8, 0.2), 2.0)
	play_sound("powerup")
	_tac().promoted(e)   # N7: tier-2 tactics (wider lanes, longer lead, harder push)

# --- #20 (2026-12-16): essence shard pickup streak -----------------------------
# Tiers come from the current streak count (0..SHARD_STREAK_MAX_TIER); the
# bonus is +SHARD_STREAK_BONUS per tier on the shard's base value, rounded up.
func shard_streak_tier() -> int:
	return mini(shard_streak / Game.SHARD_STREAK_STEP, Game.SHARD_STREAK_MAX_TIER)

func shard_streak_bonus_mult() -> float:
	return 1.0 + Game.SHARD_STREAK_BONUS * float(shard_streak_tier())

func _note_shard_pickup() -> void:
	shard_streak = (shard_streak + 1) if shard_streak_t > 0.0 else 1
	shard_streak_t = Game.SHARD_STREAK_WINDOW
	shard_streak_best = maxi(shard_streak_best, shard_streak)

func _decay_shard_streak(delta: float) -> void:
	if state != "game" or shard_streak_t <= 0.0:
		return
	shard_streak_t = maxf(0.0, shard_streak_t - delta)
	if shard_streak_t <= 0.0:
		shard_streak = 0

# Collect a shard. streak_ok=false is used by warp/sweep payouts: they bank
# the base value and never touch the streak (so clusters don't inflate it).
func _collect_shard(s, streak_ok: bool = true) -> void:
	var base_val := int(float(s.value) * Game.total_mult("essence") * (player.essence_mult() if player else 1.0))
	var bonus := 0
	var counts: bool = streak_ok and state == "game" and warp_t <= 0.0
	if counts:
		_note_shard_pickup()
		# integer percent math avoids float ceil() rounding jumps (1.1-1.0)x10
		var pct: int = int(round(Game.SHARD_STREAK_BONUS * 100.0)) * shard_streak_tier()
		if pct > 0:
			bonus = (base_val * pct + 99) / 100
	var val := base_val + bonus
	# N2 v2: essence collected while a fallen champion awaits feeds the
	# forced-visit trigger (clamped at FALLEN_FEED_NEED by feed_tick).
	if _dir().fallen_ok(level, fallen_bosses):
		var fed: Dictionary = _dir().feed_tick(fallen_feed, float(val))
		fallen_feed = float(fed.get("total", fallen_feed))
	Meta.essence += val
	run_essence += val
	# B8: shard + essence feed the RECORD (lifetime totals + run counters)
	Rec.note("essence_total", val)
	Rec.note("shards_total")
	Rec.note_run("shards")
	Rec.note_run("essence_run", val)
	play_sound("essence")
	# celebratory burst: expanding ring + sparks; gold once a streak tier is on
	var rcol := Color(0.5, 0.9, 1.0) if (not counts or shard_streak_tier() <= 0) else Color(1.0, 0.85, 0.4)
	spawn_ring(s.position, rcol, 6.0)
	spawn_sparks(s.position, rcol, 6)
	for _k in 5:
		spawn_particle(s.position, Color(0.9, 1.0, 1.0))
	s.queue_free()
	if shards.has(s):
		shards.erase(s)

# --- #21 (2026-12-16): orbital drone + static field powerups ------------------
# Both are timed support buffs stored on main (reset in start_game):
#   drone_t  real seconds the orbital drone stays up
#   field_t  real seconds the static field stays up
# Timers tick down in real time in play only; firing / zapping runs in the
# fixed step inside step_game.
func drone_active() -> bool:
	return state == "game" and player != null and drone_t > 0.0

func field_active() -> bool:
	return state == "game" and player != null and field_t > 0.0

func orbital_drone_pos() -> Vector2:
	var c: Vector2 = player.position if player != null else Vector2.ZERO
	return c + Vector2.from_angle(drone_angle) * Game.ORBITAL_DRONE_RADIUS

func _decay_superpowers(delta: float) -> void:
	if state != "game":
		return
	if drone_t > 0.0:
		drone_t = maxf(0.0, drone_t - delta)
		if drone_t <= 0.0:
			drone_fire_cd = 0
	if field_t > 0.0:
		field_t = maxf(0.0, field_t - delta)
		if field_t <= 0.0:
			field_tick = 0

func _step_superpowers() -> void:
	if state != "game" or player == null:
		return
	if drone_t > 0.0:
		drone_angle = wrapf(drone_angle + Game.ORBITAL_DRONE_SPIN, -PI, PI)
		if drone_fire_cd > 0:
			drone_fire_cd -= 1
		if drone_fire_cd <= 0:
			drone_fire_cd = Game.ORBITAL_DRONE_EVERY
			var from_pos: Vector2 = orbital_drone_pos()
			var tgt: Vector2 = _nearest_target(from_pos)
			if tgt != Vector2.ZERO:
				add_bullet(from_pos, (tgt - from_pos).angle(), "normal", Game.ORBITAL_DRONE_DMG)
				drone_fire_total += 1
				spawn_sparks(from_pos, Game.ORBITAL_DRONE_COLOR, 2)
	if field_t > 0.0:
		field_tick += 1
		if field_tick >= Game.FIELD_TICK_EVERY:
			field_tick = 0
			_field_pulse()

func _field_pulse() -> int:
	if player == null:
		return 0
	var c: Vector2 = player.position
	var zaps := 0
	# ships inside the ring take one bite per tick
	for e in enemies.duplicate():
		if not is_instance_valid(e) or e is WaveWall or not e.has_method("check_hit"):
			continue
		if e.position.distance_to(c) > Game.FIELD_RADIUS:
			continue
		var was: bool = e.active
		e.check_hit(e.position)
		zaps += 1
		spawn_sparks(e.position, Game.FIELD_COLOR, 2)
		if was and not e.active:
			register_kill(10, e.position, Game.FIELD_COLOR)
			spawn_ring(e.position, Game.FIELD_COLOR, 8.0)
	# bosses inside reach take the tick bite
	for bs in [boss, boss2]:
		if bs == null or not is_instance_valid(bs) or not bs.has_method("check_hit"):
			continue
		if bs.position.distance_to(c) > Game.FIELD_RADIUS + 60.0:
			continue
		bs.check_hit(bs.position, Game.FIELD_TICK_DMG)
		zaps += 1
	# hostile fire inside the ring is vaporised
	for eb in enemy_bullets.duplicate():
		if is_instance_valid(eb) and eb.position.distance_to(c) <= Game.FIELD_RADIUS:
			spawn_sparks(eb.position, Game.FIELD_COLOR, 2)
			eb.queue_free()
			enemy_bullets.erase(eb)
			zaps += 1
	field_zap_total += zaps
	return zaps

# Spawn a hostile bullet (StarNova).
# #19: in Hyper mode each call expands into a density pattern (base + echoes,
# every HYPER_RING_EVERY-th shot also blooms a radial ring). Standard mode is
# one raw bullet per call, exactly as before.
func spawn_enemy_bullet(pos: Vector2, vel: Vector2, homing: float = 0.0, life: int = 240) -> void:
	if Game.mode == "hyper":
		_spawn_hyper_pattern(pos, vel, homing, life)
		return
	_add_enemy_bullet(pos, vel, homing, life)

func _add_enemy_bullet(pos: Vector2, vel: Vector2, homing: float = 0.0, life: int = 240) -> void:
	var eb := EnemyBullet.new()
	eb.game = self  # G3.3b: set before add_child so _ready can register the proxy
	eb.position = pos
	eb.vel = vel
	eb.homing = homing
	eb.life = life
	add_world(eb)
	enemy_bullets.append(eb)

func _spawn_hyper_pattern(pos: Vector2, vel: Vector2, homing: float, life: int) -> void:
	hyper_shot_count += 1
	_add_enemy_bullet(pos, vel, homing, life)
	var spd := vel.length()
	if spd <= 0.01:
		return   # stationary shot: no direction to fan or ring around
	var a := vel.angle()
	# echo fan: HYPER_ECHO_EXTRA flanking shots, alternating right/left
	for k in range(1, Game.HYPER_ECHO_EXTRA + 1):
		var side := 1.0 if k % 2 == 1 else -1.0
		var off := side * Game.HYPER_ECHO_SPREAD * float((k + 1) / 2)
		_add_enemy_bullet(pos, Vector2.from_angle(a + off) * spd * Game.HYPER_ECHO_SPEED, homing, life)
	# ring bloom: every HYPER_RING_EVERY-th hyper shot
	if hyper_shot_count % Game.HYPER_RING_EVERY == 0:
		for k in Game.HYPER_RING_COUNT:
			var ang := TAU * float(k) / float(Game.HYPER_RING_COUNT)
			_add_enemy_bullet(pos, Vector2.from_angle(ang) * spd * Game.HYPER_RING_SPEED, 0.0, maxi(life, 180))

# #8: perfect-parry reflection — the caught hostile shot becomes a player-side
# "parry" bolt flying at the nearest threat (walls don't shoot, so they're not
# hunted; with no threat on the field it bounces straight back down its inbound
# line). Bonus boss damage (via b.dmg) is the reward for the timing. The
# gold-white ceremony (ring, sparks, floor light, chime, hit-stop) sells the
# catch. Reads eb.position/vel AFTER queue_free is fine — freeing is deferred.
func _parry_reflect(from: Vector2, inc_vel: Vector2) -> void:
	var has_tgt := false
	var tgt := Vector2.ZERO
	var best_d := 1e9
	if boss != null and boss.active:
		has_tgt = true
		tgt = boss.position
		best_d = from.distance_to(tgt)
	if boss2 != null and boss2.active:
		var d2: float = from.distance_to(boss2.position)
		if d2 < best_d:
			best_d = d2
			tgt = boss2.position
	for e in enemies:
		if e is WaveWall:
			continue
		var d: float = from.distance_to(e.position)
		if d < best_d:
			best_d = d
			tgt = e.position
			has_tgt = true
	var b := Projectile.new()
	b.position = from
	b.type = "parry"
	b.game = self  # G3.3b: 3-D proxy registration back-ref
	b.lift_px = player.air_h
	var dir := Vector2.ZERO
	if has_tgt:
		dir = tgt - from
	if dir.length_squared() < 4.0:
		dir = -inc_vel   # no clear threat: bounce straight back down the inbound line
	if dir.length_squared() < 4.0:
		dir = Vector2.from_angle(player.facing)
	b.vel = dir.normalized() * 26.0
	# BALANCE2: basic enemies now carry 14+ hp; the parry-kill payoff scales so a
	# perfect parry still one-shots grunts (3x curve, was 4+lvl flat).
	b.dmg = int(ceil((4.0 + player.level) * 3.0))
	b.life = 110
	add_world(b)
	bullets.append(b)
	play_sound("parry")
	player.parry_flash = 1.0
	spawn_ring(from, Color(1.0, 0.95, 0.75), 13.0)
	spawn_sparks(from, Color(1.0, 0.95, 0.7), 8)
	add_shake(6.0)
	add_hit_stop(3)
	add_flash(Color(1.0, 0.95, 0.7), 0.25)
	if world3d != null:
		world3d.flash_light(from, Color(1.0, 0.95, 0.7), 0.3, 0.4, 1.0)

# F4: phantom volley damage - fixed, loadout-independent. #11: PHANTOM AIM
# adds a flat bonus per stack (applied in _phantom_volley).
func _phantom_bullet_dmg() -> float:
	return float(Game.PHANTOM_DMG)

# #11: graze phase meter — one near-miss shot adds one point; GRAZE_NEED
# points bank a phase charge. FX only on top of player.add_graze().
func _register_graze(at: Vector2) -> bool:
	if state != "game" or player == null:
		return false
	var banked: bool = player.add_graze(1.0)
	spawn_sparks(at, Color(0.85, 0.65, 1.0), 2)
	if banked:
		play_sound("pickup")
		show_toast("GRAZE - PHASE CHARGE BANKED", Color(0.75, 0.5, 1.0), 1.4)
		spawn_ring(player.position, Color(0.75, 0.5, 1.0), 11.0)
	return banked

# F4/#11: phantom volley. With no PHANTOM AIM stacks both phantoms aim at the
# nearest threat to the player (F4 behaviour). With stacks, each phantom takes
# its OWN nearest target and the volley hits harder + fires faster.
func _phantom_volley() -> int:
	if player == null:
		return 0
	var tgt := _nearest_target(player.position)
	if tgt == Vector2.ZERO:
		return 0
	var aim_stacks: int = player.phantom_aim_stacks()
	var dmg0: float = maxf(1.0, float(_phantom_bullet_dmg()) + player.phantom_dmg_bonus())
	var fired := 0
	for pp in player.phantom_positions():
		var from_pos: Vector2 = pp
		var fa: float = (tgt - player.position).angle()
		if aim_stacks > 0:
			var ptgt := _nearest_target(from_pos)
			if ptgt != Vector2.ZERO:
				fa = (ptgt - from_pos).angle()
		spawn_sparks(from_pos, Color(0.75, 0.5, 1.0), 2)   # violet muzzle - reads as THEIR shot
		add_bullet(from_pos, fa, "normal", dmg0)
		fired += 1
	return fired

# Nearest enemy or boss to a point — the homing lance's target.
# 2026-12-14 (#8): FIXED — `best = e.position` used to sit outside the `if`,
# so this always returned the LAST enemy in the list, not the nearest (the
# homing lance steered at whichever enemy spawned last). #8 also reads it for
# the parry reflection, which needs the REAL nearest threat.
func _nearest_target(pos: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1e9
	if boss != null and boss.active:
		var d: float = pos.distance_to(boss.position)
		if d < best_d:
			best_d = d
			best = boss.position
	if boss2 != null and boss2.active:
		var d2: float = pos.distance_to(boss2.position)
		if d2 < best_d:
			best_d = d2
			best = boss2.position
	for e in enemies:
		var d: float = pos.distance_to(e.position)
		if d < best_d:
			best_d = d
			best = e.position
	return best

# Spawn a powerup at a specific spot (enemy signature drops).
# Note: PowerUp._ready parks it off-screen right, so re-assert position after add_child.
# R5b: scatter `count` fuel cells of one weapon around a point. Boss kills use
# this for the guaranteed burst; the elite top-up is the same call, smaller.
func spawn_fuel_drop(pos: Vector2, wid: String, count: int) -> void:
	if not Game.BOSS_WEAPONS.has(wid):
		return  # unknown cell — nothing to fire it from
	for _i in count:
		var fp := FuelPickup.new()
		fp.wid = wid
		fp.count = 1
		fp.game = self  # G3.3b: 3-D proxy registration back-ref
		fp.position = pos + Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
		fp.vel = Vector2.from_angle(randf() * TAU) * randf_range(0.6, 2.4)
		add_world(fp)
		fuel_pickups.append(fp)

# R5b: once a boss weapon is unlocked, regular enemies start paying cells too —
# a small roll per kill drops ONE cell of a random unlocked weapon (the boss
# burst at its death stays the big payout). Never touches essence.
const FUEL_KILL_CHANCE := 0.05

# --- PILOT SKILLS (2026-12-19) -------------------------------------------------
# Each pilot's signature move on the skill key (default R), one cast per
# Game.PILOT_SKILL_CD_FRAMES. All three are INSTANT effects by design (the
# trigger is the beat; the cooldown is the balance) - no lingering zones.
func _use_pilot_skill() -> void:
	if state != "game" or player == null or not player.skill_ready():
		return
	player.skill_cd = Game.PILOT_SKILL_CD_FRAMES
	match player.pilot:
		"bastion":
			_skill_aegis_surge()
		"wraith":
			_skill_phase_dash()
		_:
			_skill_focus_lance()   # ace - and any unknown id - keeps the house move

# ACE - FOCUS LANCE: one heavy piercing bolt down the facing. Charge-class
# projectile (pierces), no fuel cost - the cooldown IS the cost.
func _skill_focus_lance() -> void:
	var a: float = player.facing
	var nose: Vector2 = player.position + Vector2.from_angle(a) * 26.0
	var b := Projectile.new()
	b.position = nose
	b.type = "charge"
	b.game = self   # G3.3b: 3-D proxy registration back-ref
	b.lift_px = player.air_h
	b.vel = Vector2.from_angle(a) * 30.0
	b.dmg = int(ceil((20.0 + player.level * 2.0) * player.damage_mult * player.dmg_mult()))
	b.life = 90
	add_world(b)
	bullets.append(b)
	var ac := Color(1.0, 0.9, 0.55)
	spawn_sparks_dir(nose, ac, 6, Vector2.from_angle(a))
	spawn_ring(nose, ac, 12.0)
	play_sound("charge_shot")
	show_toast("FOCUS LANCE  [%s]" % Controls.key_label("skill"), ac, 1.2)
	add_shake(5.0)

# BASTION - AEGIS SURGE: holds the line - vaporises hostile fire within 170px
# and banks 2 shield pips (overflow spills into overshield when full).
func _skill_aegis_surge() -> void:
	var bc := Color(0.35, 0.65, 1.0)
	var wiped := 0
	for eb in enemy_bullets.duplicate():
		if is_instance_valid(eb) and eb.position.distance_to(player.position) <= 170.0:
			spawn_sparks(eb.position, bc, 2)
			eb.queue_free()
			enemy_bullets.erase(eb)
			wiped += 1
	if player.shield_hp >= player.shield_max:
		player.overshield = mini(player.overshield_max, player.overshield + 2)
	else:
		player.shield_hp = mini(player.shield_max, player.shield_hp + 2)
	spawn_ring(player.position, bc, 18.0)
	play_sound("level_up")
	show_toast("AEGIS SURGE  [%s]  %d SHOTS WIPED" % [Controls.key_label("skill"), wiped], bc, 1.4)

# WRAITH - PHASE DASH: 210px blink along the move input (facing when idle),
# 36 frames of invulnerability, hostile shots vaporised along the path.
func _skill_phase_dash() -> void:
	var dir := Vector2.ZERO
	if Controls.pressed("move_left"):
		dir.x -= 1.0
	if Controls.pressed("move_right"):
		dir.x += 1.0
	if Controls.pressed("move_up"):
		dir.y -= 1.0
	if Controls.pressed("move_down"):
		dir.y += 1.0
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(player.facing)
	dir = dir.normalized()
	var from: Vector2 = player.position
	player.position += dir * 210.0
	player.position.x = clampf(player.position.x, 24.0, float(Game.WIDTH) - 24.0)
	player.position.y = clampf(player.position.y, 24.0, float(Game.HEIGHT) - 24.0)
	player.invuln = maxi(player.invuln, 36)
	var vc := Color(0.75, 0.45, 1.0)
	for i in 9:   # sweep the traveled path and pop anything hostile in the wake
		var p: Vector2 = from.lerp(player.position, float(i) / 8.0)
		for eb in enemy_bullets.duplicate():
			if is_instance_valid(eb) and eb.position.distance_to(p) <= 70.0:
				spawn_sparks(eb.position, vc, 2)
				eb.queue_free()
				enemy_bullets.erase(eb)
	spawn_sparks(player.position, vc, 10)
	play_sound("powshot")
	show_toast("PHASE DASH  [%s]" % Controls.key_label("skill"), vc, 1.2)
	add_shake(4.0)

# SIGIL (2026-12-19): a dead boss leaves its sigil as a physical relic at the
# kill site. It hovers (no drift/expiry in powerup.update), reaches with the
# magnet, and is banked by the warp vacuum + end sweep through _grant_powerup.
# The ceremony unlock is the safety net - the relic pays the fuel bank on top.
func _spawn_sigil(pos: Vector2, wid: String) -> PowerUp:
	var pu := _spawn_drop("sigil", pos)
	pu.wid = wid
	return pu

func maybe_drop_fuel(pos: Vector2, chance: float = FUEL_KILL_CHANCE) -> void:
	var pool: Array = []
	for wid in Meta.unlocked_weapons:
		if str(wid) != "" and Game.BOSS_WEAPONS.has(str(wid)):
			pool.append(str(wid))
	if pool.is_empty() or randf() >= chance:
		return
	spawn_fuel_drop(pos, pool[randi() % pool.size()], 1)

# B1: rarity roll. Base odds: 22% uncommon / 8% rare; epic_pct is source-
# controlled (boss drops pass 35, or 100 with harvest rank >= 3).
func _roll_tier(epic_pct: float = 0.0) -> int:
	var r := randf() * 100.0
	if r < epic_pct:
		return 3
	if r < epic_pct + 8.0:
		return 2
	if r < epic_pct + 30.0:
		return 1
	return 0

func _spawn_drop(type: String, pos: Vector2, tier: int = 0) -> PowerUp:
	# #24: FAMINE challenge rule - no powerup drops at all
	if Game.challenge_active("famine"):
		return null
	var pu := PowerUp.new()
	pu.type = type
	pu.tier = tier   # B1: rarity roll happens at the spawn site
	pu.game = self  # G3.3b: 3-D proxy registration back-ref
	add_world(pu)
	powerups.append(pu)
	pu.position = pos
	return pu   # 2026-12-14: stocked-nuke spawn configures the drop it gets

# --- NUKE powerup (2026-12-14; was the "POW!" comic burst, de-worded on
# user ask): a rare pickup that ERUPTS a full-screen explosion. Every enemy
# ship on the arena dies at once (kills pay a token shard — no drop chain),
# every enemy bullet vaporises arena-wide, and both bosses take a heavy
# multi-tick bite (a siege engine is damaged, not deleted). Seam walls are
# structures, not ships — the thruster slam is what breaches those. The
# explosion is the whole message: no on-screen text anywhere.
# --- One-shot tutorial cards + singularity spawner (2026-12-14) --------------
const TUT_CARDS := {
	"thruster": {"title": "THRUSTER", "body": "TAP {thruster} to hop - nothing can touch\nyou mid-air. Quick double-tap mid-hop:\nSLAM - it smashes walls and enemies."},
	"pu_weapon": {"title": "WEAPON CELLS", "body": "W cells raise your weapon's rank.\nHigher ranks fire wider, faster, meaner."},
	"pu_energy": {"title": "CHRONO ENERGY", "body": "EN cells charge the Chrono - spend it\nto slow the world while you fly as fast."},
	"fuel": {"title": "FUEL CELLS", "body": "Coloured cells bank into your hangar\nforever and feed your boss weapons."},
	"pu_pow": {"title": "NUKE", "body": "A stocked NUKE wipes the screen:\nevery enemy ship and bullet detonates.\nDetonate with your {nuke} key."},
	"pu_hole": {"title": "SINGULARITY", "body": "A pocket black hole unfolds at your ship -\nit drags nearby ships and their fire\ninto the dark. Enjoy the view."},
	# 2026-12-14: the question every new game opens with - LEFT = skip hints,
	# RIGHT = show them. Answer persists to settings.json via _tut_ask().
	"ask": {"title": "TUTORIAL HINTS", "body": "Show one-time hint cards while\nyou play? They appear once each,\nthe first time you meet a mechanic."},
}
const TUT_ASK := "ask"
# #37: display order of the hint cards (the ask card is not a hint). Drives
# the "HINT n OF m" counter, the HINTS re-read screen and the wipe re-trigger.
const TUT_ORDER := ["thruster", "pu_weapon", "pu_energy", "fuel", "pu_pow", "pu_hole"]

# Queue a one-time hint: only when hints are on, only once per profile
# (Meta.tut_seen), only for ids that actually have a card.
func _tut(id: String) -> void:
	if not set_tutorial or not TUT_CARDS.has(id) or Meta.tut_seen.has(id):
		return
	if tut_show != id and not tut_queue.has(id):
		Meta.tut_seen[id] = true
		tut_queue.append(id)

# #37: hint counter [n, m] for a hint id (1-based in TUT_ORDER; ask = 0).
func tut_counter(id: String) -> Array:
	var i := TUT_ORDER.find(id)
	return [i + 1 if i >= 0 else 0, TUT_ORDER.size()]

# #37: card slide/fade animation from wall-clock ms: [alpha, y_offset].
# 180 ms ease-out slide (22 px rise) + fade in; the last 350 ms before the
# auto-dismiss timeout fade out. Pure math so the headless test can check it.
func tut_anim(now_ms: int) -> Array:
	var age := float(now_ms - tut_at)
	var t_in := clampf(age / 180.0, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - t_in, 3.0)
	var a := ease
	var timeout := 20000.0 if tut_show == TUT_ASK else 9000.0
	var remain := timeout - age
	if remain < 350.0:
		a = minf(a, clampf(remain / 350.0, 0.0, 1.0))
	return [a, 22.0 * (1.0 - ease)]

# #37: rows for the HINTS re-read screen: every hint card in TUT_ORDER with
# its seen state from Meta.tut_seen (unseen cards stay hidden until met).
func hint_rows() -> Array:
	var rows := []
	for id in TUT_ORDER:
		if not TUT_CARDS.has(id):
			continue
		var d: Dictionary = TUT_CARDS[id]
		rows.append({"id": id, "title": str(d["title"]), "body": str(d["body"]), "seen": Meta.tut_seen.has(id)})
	return rows

# #37: HINTS re-read screen (title menu): read-only browser, BACK/CONFIRM
# returns to the title, LEFT/RIGHT not used, UP/DOWN walks the cards.
func _handle_hints_acts(acts: Array) -> void:
	var n := TUT_ORDER.size()
	if n <= 0:
		return
	if acts.has("move_up"):
		hint_index = (hint_index + n - 1) % n
		play_sound("pickup")
	elif acts.has("move_down"):
		hint_index = (hint_index + 1) % n
		play_sound("pickup")
	elif acts.has("back") or acts.has("confirm"):
		confirm_opt = ""
		menu_mode = "main"
		play_sound("pickup")

# #24: CHALLENGE RULES screen (title -> CHALLENGE RULES). UP/DOWN walks the
# rule rows, CONFIRM / RIGHT toggles the selected rule, BACK leaves to title.
func _handle_challenge_acts(acts: Array) -> void:
	var n: int = Game.CHALLENGE_RULES.size()
	if n <= 0:
		return
	if acts.has("move_up"):
		challenge_index = (challenge_index + n - 1) % n
		play_sound("pickup")
	elif acts.has("move_down"):
		challenge_index = (challenge_index + 1) % n
		play_sound("pickup")
	elif acts.has("confirm") or acts.has("move_right"):
		var id: String = str(Game.CHALLENGE_RULES[challenge_index]["id"])
		var on: bool = Game.challenge_toggle(id)
		play_sound("buy" if on else "pickup")
	elif acts.has("back"):
		confirm_opt = ""
		menu_mode = "main"
		play_sound("pickup")

# #37: re-trigger after 2 wipes on the same wave. The first seen hint card in
# TUT_ORDER is re-armed (removed from Meta.tut_seen) and queued on the next
# resume: _do_continue() directly, or after the next run's ask card says YES.
func _note_wipe() -> void:
	if level == tut_wipe_level:
		tut_wipe_count += 1
	else:
		tut_wipe_level = level
		tut_wipe_count = 1
	if tut_wipe_count >= 2 and set_tutorial and tut_retrigger == "":
		for id in TUT_ORDER:
			if Meta.tut_seen.has(id):
				tut_retrigger = id
				Meta.tut_seen.erase(id)
				break
		tut_wipe_count = 0

# #37: card pacing - a queued hint waits until no boss bar is up and the
# wormhole transition is over, so cards never open mid-boss or mid-warp.
func _tut_can_pop() -> bool:
	return boss == null and boss2 == null and warp_t <= 0.0

# Answer to the start-of-game tutorial question card (2026-12-14 user ask:
# "the first card should ask if you want tutorials on or off"). Persists the
# choice to settings.json; cards stay one-time-per-profile either way.
# #37: YES also queues a hint re-armed by 2 wipes on the last wave.
func _tut_ask(yes: bool) -> void:
	set_tutorial = yes
	_save_settings()
	tut_show = ""
	tut_queue.clear()
	if yes and tut_retrigger != "":
		Meta.tut_seen[tut_retrigger] = true
		tut_queue.append(tut_retrigger)
	tut_retrigger = ""
	play_sound("pickup" if yes else "denied")

# Singularity: unfold a self-driven black hole at pos (blackhole.gd).
func spawn_blackhole(pos: Vector2) -> void:
	var bh := BlackHole.new()
	bh.position = pos
	bh.game = self
	add_world(bh)
	blackholes.append(bh)
	spawn_ring(pos, Color(0.6, 0.35, 1.0), 24.0)
	play_sound("hole")  # #36: gravitational groan on unfold

# NUKE ACTIVATION (2026-12-14, user request): the detonate is a KEY now, not a
# pickup grab. Pressing it (default N, rebindable in CONTROLS) spends ONE
# stocked unit and screen-wipes the field via _pow_burst at the player's
# position: every enemy ship explodes, all enemy fire vaporises, bosses take
# the heavy multi-bite. A full-screen flash sells the wipe.
func _nuke_activate() -> void:
	if state != "game" or player == null:
		return
	if Meta.nuke_stock <= 0:
		play_sound("denied")
		show_toast("NO NUKE STOCKED - ARSENAL (%d ESSENCE)" % Meta.NUKE_PRICE, Color(1.0, 0.5, 0.4), 1.8)
		return
	Meta.nuke_stock -= 1
	add_flash(Color(1.0, 0.95, 0.8), 0.85)   # the screen wipe itself
	_pow_burst(player.position, 1)
	show_toast("NUKE DETONATED - %d LEFT" % Meta.nuke_stock, Color(1.0, 0.85, 0.3), 1.8)

func _pow_burst(pos: Vector2, m: int) -> void:
	# 1) vaporise ALL enemy fire, wherever it is
	for eb in enemy_bullets.duplicate():
		spawn_sparks(eb.position, Color(1.0, 0.9, 0.5), 3)
		eb.queue_free()
		enemy_bullets.erase(eb)
	# 2) destroy every enemy ship — repeated bites until each is down
	for e in enemies.duplicate():
		if e is WaveWall or not e.has_method("check_hit"):
			continue
		var was: bool = e.active
		# BALANCE2: enemies now carry 14+ hp, so "repeated bites" no longer
		# guarantees the kill - POW is a vaporise consumable, so deliver one
		# high-damage hit instead (check_hit's dmg arg; walls skipped above).
		e.check_hit(e.position, 9999)
		var guard := 0
		while e.active and guard < 2:
			e.check_hit(e.position, 9999)
			guard += 1
		if was and not e.active:
			register_kill(10, e.position, Color(1.0, 0.85, 0.2))
			spawn_ring(e.position, Color(1.0, 0.85, 0.2), 8.0)
			spawn_sparks(e.position, Color(1.0, 0.8, 0.2), 6)
			spawn_shards(e.position, 1, 1)
	# 3) bosses feel the eruption — a heavy bite, not a deletion
	for bs in [boss, boss2]:
		if bs == null or not is_instance_valid(bs) or not bs.has_method("check_hit"):
			continue
		for _k in maxi(1, 20 * m):
			bs.check_hit(bs.position)
	# 4) the eruption itself — stacked rings from the pickup point + shake
	spawn_ring(pos, Color(1.0, 1.0, 1.0), 30.0)
	spawn_ring(pos, Color(1.0, 0.9, 0.4), 48.0)
	spawn_ring(pos, Color(1.0, 0.8, 0.15), 66.0)
	spawn_sparks(pos, Color(1.0, 0.85, 0.3), 20)
	for _k in 20:
		spawn_particle(pos, Color(1.0, 0.8, 0.15))
	add_shake(2.5)
	play_sound("boom")

# THRUSTER SLAM impact (2026-12-14 part 2): the dive lands as a shockwave.
# Fodder in SLAM_R dies (paying a shard, no loot chain - same contract as
# POW), bosses within reach clip for half bite. Rings + shake + boom.
func _slam_impact(pos: Vector2) -> void:
	# 0.2 s grace re-armed at the moment of impact (try_slam already bought
	# the dive): the breach always lands clean, even into a sweeping wall.
	player.invuln = maxi(player.invuln, 12)
	# the enemy-hit crack — same sound bullets make on impact (user ask)
	play_sound("hit")
	for e in enemies.duplicate():
		if not e.has_method("check_hit"):
			continue
		if e is WaveWall:
			# the wall NODE sits at the origin (the face rides `x`) — breach
			# by seam distance, shatter every cell in the blast, and mirror
			# the bullet-shatter rewards per cell (kill points, shard, drop)
			if absf(e.x - pos.x) > player.SLAM_R:
				continue
			var broken: int = e.slam_breach(pos.x, pos.y, player.SLAM_R)
			if broken > 0:
				var fx_at := Vector2(e.x, pos.y)
				for _c in broken:
					register_kill(10, fx_at, Color(1.0, 0.6, 0.3))
				spawn_sparks(fx_at, Color(1.0, 0.45, 0.45), 5)
				spawn_ring(fx_at, Color(1.0, 0.5, 0.5), 8.0)
				spawn_shards(fx_at, broken, 1)
				for _c in broken:
					if randf() < e.drop_chance * (player.drop_mult() if player else 1.0):
						_spawn_drop(e.drop_type, fx_at, _roll_tier())
			continue
		if e.position.distance_to(pos) > player.SLAM_R:
			continue
		var was: bool = e.active
		e.check_hit(e.position)
		if was and not e.active:
			register_kill(10, e.position, Color(1.0, 0.7, 0.3))
			spawn_ring(e.position, Color(1.0, 0.7, 0.3), 8.0)
			spawn_shards(e.position, 1, 1)
	for bs in [boss, boss2]:
		if bs == null or not is_instance_valid(bs) or not bs.has_method("check_hit"):
			continue
		if bs.position.distance_to(pos) > player.SLAM_R + 120.0:
			continue
		for _k in maxi(1, int(player.SLAM_R / 75.0)):
			bs.check_hit(bs.position)
	spawn_ring(pos, Color(1.0, 0.7, 0.3), 17.0)
	spawn_ring(pos, Color(1.0, 0.9, 0.6), 10.0)
	spawn_sparks(pos, Color(1.0, 0.7, 0.3), 12)
	add_shake(0.9)
	play_sound("boom", 0.8)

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
	if not set_particles or not budget_take():
		return
	var p := Particle.new()
	p.position = x
	p.col = col
	p.game = self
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

# --- hangar diorama (slice C) -------------------------------------------------
# The showcase SubViewport is created lazily on first title-hangar open so a
# session that never visits the hangar pays nothing. Visibility and the hull
# pick are re-checked each frame: cheap compares, no state hooks to miss.
func _diorama_tick() -> void:
	var show := state == "hangar" and hangar_from_title
	if show and diorama_vp == null:
		_make_diorama()
	if diorama_vp == null:
		return
	diorama_rect.visible = show
	diorama_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED
	if not show:
		return
	if _diorama_hull != Meta.ship_hull:
		_diorama_hull = Meta.ship_hull
		diorama.rebuild(_diorama_hull)

func _make_diorama() -> void:
	diorama_vp = SubViewport.new()
	diorama_vp.size = Vector2i(Game.WIDTH, Game.HEIGHT)
	add_child(diorama_vp)
	diorama = Node3D.new()
	diorama.set_script(load("res://hangar_diorama.gd"))
	diorama_vp.add_child(diorama)
	diorama_rect = TextureRect.new()
	diorama_rect.texture = diorama_vp.get_texture()
	diorama_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	diorama_rect.stretch_mode = TextureRect.STRETCH_SCALE
	diorama_rect.size = Vector2(Game.WIDTH, Game.HEIGHT)
	diorama_rect.position = Vector2.ZERO
	diorama_rect.z_index = -90   # above bg3d_rect (-100), under world quad + HUD
	diorama_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diorama_rect.visible = false
	add_child(diorama_rect)
	_diorama_hull = Meta.ship_hull
	diorama.rebuild(_diorama_hull)

func _process(delta: float) -> void:
	# window resized or fullscreen toggled: re-fit world viewport + HUD (cheap compare)
	var ws := DisplayServer.window_get_size()
	if ws != last_win_size:
		apply_display()
	_diorama_tick()
	_update_duck(delta)
	_update_sfx_duck(delta)
	_update_music_heat(delta)
	# #27 smooth FPS -> cosmetic particle budget; #29 pulses decay in real time
	# (headless test runs keep the full budget so exact particle-count pins hold)
	_particle_fps = lerpf(_particle_fps, 1.0 / maxf(delta, 0.0001), 0.05)
	if set_particles and DisplayServer.get_name() != "headless":
		particle_budget = particle_budget_for_fps(_particle_fps)
	decay_presentation(delta)
	# Lobby music: menu/hangar/gameover/continue get the calm hub track;
	# paused/settings keep whatever was already playing (no fade thrash)
	if state != "paused" and state != "settings":
		set_lobby(state == "menu" or state == "hangar" or state == "gameover" or state == "continue")
	if banner_t > 0.0:
		banner_t -= delta
	if toast_t > 0.0:
		toast_t -= delta
	if pb_toast_t > 0.0:
		_decay_pb_toast(delta)
	# timed autosave safety net: only ticks during ACTIVE play, so menus and
	# menu-driven state changes never touch the autosave file
	if state == "game" and player:
		autosave_t += delta
		if autosave_t >= AUTOSAVE_INTERVAL:
			autosave_t = 0.0
			if Meta.save_autosave(self):
				show_toast("AUTOSAVE", Color(0.55, 0.9, 1.0), 1.4)
	# --- time dilation (chrono): R2 — F TOGGLES bullet-time (press once to engage,
	#     press again to release). The meter drains while engaged and recharges
	#     otherwise; draining to 0 force-disengages. The player keeps moving
	#     (chrono_boost). ---
	chrono_active = false
	if state == "game" and player:
		# PILOT SKILL (2026-12-19): the skill key fires the equipped pilot's
		# signature move - one cast per Game.PILOT_SKILL_CD_FRAMES.
		if Controls.just_pressed("skill") and player.skill_ready():
			_use_pilot_skill()
		# #24: NO CHRONO challenge rule locks bullet-time off
		if Game.challenge_active("no_chrono"):
			chrono_on = false
		if Controls.just_pressed("chrono"):
			if Game.challenge_active("no_chrono"):
				chrono_on = false
				show_toast("CHRONO LOCKED - NO CHRONO CHALLENGE", Color(0.6, 0.8, 1.0), 1.4)
			else:
				chrono_on = (not chrono_on) and player.chrono > 0.5   # engage only with meter left
		# R6: PHASE SHIFT — spend a banked charge (default Q) to summon phantom
		# duplicates that absorb enemy fire for PHASE_DUR ticks.
		if Controls.just_pressed("phase") and player.phase_charges > 0 and player.phase_timer <= 0.0:
			player.phase_charges -= 1
			player.phase_timer = player.PHASE_DUR
			Rec.note("phases")
			Rec.note_run("phases_run")
			play_sound("powerup")
			show_toast("PHASE SHIFT", Color(0.75, 0.5, 1.0), 1.2)
		# NUKE (2026-12-14, user request): the detonate key - spends ONE stocked
		# unit for a screen-wide wipe. Guarded inside _nuke_activate().
		if Controls.just_pressed("nuke"):
			_nuke_activate()
		# THRUSTER JUMP / HOVER / SLAM (SPACE, 2026-12-14): one press routes by
		# state - deck: hop; mid-hop quick double-tap: SLAM; later tap: sustain
		# the thruster on its gauge; press while hovering: cut + slam.
		# #6: a press that cannot act yet is buffered and re-tried every step
		# (input buffering); a late SLAM press just after touchdown still lands
		# (coyote time - handled inside player._thrust_route).
		if Controls.just_pressed("thruster"):
			_tut("thruster")
			_apply_thruster_event(player.thrust_press())
		elif player.thrust_buf > 0:
			_apply_thruster_event(player.take_buffered_thrust())
		# hover exhaust: orange sparks streaming off the belly while thrusting
		if player.thrusting and randf() < 0.55:
			# #35: region-tinted plume with an orange core
			spawn_sparks(player.position + Vector2(0.0, 7.0), player.plume_tint.lerp(Color(1.0, 0.62, 0.22), 0.35), 2)
		# landing: one-shot ring + sparks when the hop touches back down
		if player.air_landed:
			player.air_landed = false
			spawn_ring(player.position, Color(0.55, 0.9, 1.0), 9.0)
			spawn_sparks(player.position, Color(0.8, 0.95, 1.0), 5)
			play_sound("hit", 0.5)
			spawn_ring(player.position, Color(0.75, 0.5, 1.0), 12.0)
			add_flash(Color(0.7, 0.5, 1.0), 0.25)
		# slam landing: heavier - shockwave rings, shake, boom, AoE damage
		if player.slam_landed:
			player.slam_landed = false
			_slam_impact(player.position)
		if chrono_on and player.chrono <= 0.5:
			chrono_on = false   # meter empty: auto-OFF
		if chrono_on:
			chrono_active = true
			player.chrono = maxf(0.0, player.chrono - player.chrono_drain * delta)
			player.chrono_boost = 1.75
		else:
			player.chrono_boost = 1.0
			player.chrono = minf(player.chrono_max, player.chrono + player.chrono_recharge * delta)
	else:
		chrono_on = false   # menus / pause / game-over always drop the toggle
	# --- R1: the deflector DRAINS while projected — holding the arc up burns
	# charges continuously (SLOW: ~0.45/s, full bar ≈ 13s). proj_hp is a FLOAT;
	# it cannot recharge while the button is down (gate lives in player.update).
	# Empty -> arc drops.
	if state == "game" and player:
		if player.deflector_up():
			var proj_before: float = player.proj_hp
			player.proj_hp = maxf(0.0, player.proj_hp - player.proj_drain * delta)
			# #8: the deflector burning out to empty is also a shield break
			if proj_before > 0.0 and player.proj_hp <= 0.0:
				_shield_break_beat()
		# #8: the break beat ticks down in real time, only in play
		_decay_break_slowmo(delta)
		# #16: boss death beat + entrance name-card tick down in play only
		_decay_boss_cine(delta)
		_decay_boss_card(delta)
		_decay_shard_streak(delta)   # #20
		_decay_superpowers(delta)   # #21
		# B11 part 2: SHIELD SLAM — letting go of the shield key with the AEGIS
		# at full pips detonates a radial bolt burst for a stamina cost. The
		# release edge is polled (Controls.released), so a tap longer than one
		# frame registers; taps below a frame are lost, same as every other
		# polled edge in the game.
		if Controls.released("shield"):
			try_shield_slam()
	var target_ts := slowmo_target()   # #8: chrono 0.35 / break beat / 1.0
	time_scale = lerpf(time_scale, target_ts, 1.0 - exp(-delta * 14.0))
	# bullet-time visual blend: eased on its own curve so the grade, speed lines
	# and radial smear ramp in/out with the world slow-down (slightly behind it)
	var bt_target := 1.0 if (chrono_active or break_slowmo_active()) else 0.0
	if boss_cine_active():   # #16: boss death beat also drives the bullet-time look
		bt_target = 1.0
	chrono_blend = lerpf(chrono_blend, bt_target, 1.0 - exp(-delta * 9.0))
	if chrono_blend < 0.002:
		chrono_blend = 0.0
	elif chrono_blend > 0.998:
		chrono_blend = 1.0
	# Living backdrop (6b): feed the 3-D world the ship velocity, boss presence
	# and warp intensity (chrono slow-mo or sprint). Render-rate, visual only.
	if world3d != null:
		world3d.set_mood(player.vel if player else Vector2.ZERO, boss != null or boss2 != null,
				maxf(chrono_blend, 1.0 if (player and player.is_boosting) else 0.0))
		# P6: sprint drives the camera lean/fov-widen channel
		world3d.set_dash(player != null and player.is_boosting)
	_update_bullet_time()
	# G3.4: focus pull. Pausing softly defocuses the 3-D world (the camera leans
	# away from the frozen action); a boss death gives a short pulse. The shader
	# early-outs at amount ~ 0, so normal play pays nothing for it.
	var dof_target := 1.0 if (state == "paused" or state == "levelup") else 0.0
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
	# R6: menus hide the OS cursor too - the HUD draws the themed cursor there.
	# Gameplay stays CONFINED (hidden AND captured; win-key / alt-tab still break
	# out at the OS level, which also auto-pauses the run via _notification).
	var want := _want_mouse_mode()
	if want != mouse_mode_cur:
		mouse_mode_cur = want
		Input.mouse_mode = want
	if state != "game" and (lmb_held or rmb_held):
		lmb_held = false
		rmb_held = false
		if player and player.charging:
			player.charging = false
	if state != "game" and sec_charging:
		_cancel_sec_charge()
	queue_redraw()

# THRUSTER event FX/sfx (hop / hover / slam). Shared by the direct press and
# the #6 buffered re-try.
func _apply_thruster_event(tev: int) -> void:
	if tev == player.TEV_HOP:
		play_sound("dash")
		var thrust_dir := Vector2.from_angle(player.facing)
		spawn_sparks_dir(player.position - thrust_dir * 16.0, Color(0.5, 0.9, 1.0), 8, -thrust_dir)
		spawn_ring(player.position, Color(0.55, 0.9, 1.0), 10.0)
	elif tev == player.TEV_THRUST:
		play_sound("dash")
		spawn_ring(player.position, Color(0.4, 0.85, 1.0), 13.0)
		show_toast("THRUSTER", Color(0.4, 0.85, 1.0), 0.7)
	elif tev == player.TEV_SLAM:
		play_sound("dash", 1.5)
		spawn_sparks(player.position, Color(1.0, 0.7, 0.3), 8)
		show_toast("SLAM!", Color(1.0, 0.7, 0.3), 0.7)

# #7: weapon mastery xp (per run). Awards xp to the bullet's weapon track for
# damage dealt; a new rank shows a toast + chime. Pure bookkeeping, no sim
# change. Parry bolts (type "parry") are untracked.
func _award_weapon_mastery(b, dmg: int) -> bool:
	if player == null or b == null:
		return false
	var wid: String = Game.mastery_weapon_key(str(b.type))
	if wid == "":
		return false
	var xp: int = int(ceil(float(maxi(1, dmg)) * Game.MASTERY_XP_PER_DMG))
	if player.add_weapon_mastery(wid, xp):
		var nm: String = "BLASTER" if wid == Game.MASTERY_BLASTER else str(Game.BOSS_WEAPONS[wid]["name"])
		show_toast("%s MASTERY %d" % [nm, player.mastery_rank(wid)], Color(1.0, 0.85, 0.4), 1.6)
		play_sound("level_up", 0.4)
		return true
	return false

func step_game() -> void:
	if state != "game":
		return
	# Wormhole clock runs on; a tutorial card freezes the world until dismissed
	if warp_t > 0.0:
		warp_t = maxf(0.0, warp_t - STEP)
		if warp_t <= 0.0:
			# boundary insurance (2026-12-14): whatever the arena is holding
			# the moment the blackout lifts gets swept, so the new level always
			# opens clean no matter what slipped in on the last warp step.
			# Loot too (2026-12-14): the duo boss's bounty and any black-hole
			# shards spawn AFTER the ceremony's sweep ran - this second pass
			# banks them so nothing physical is ever left in the new level.
			_clear_field()
			_sweep_pickups()
		# 2026-12-14 (user playtest): the ship resets to its spawn point ONLY
		# while the screen is black - hud._draw_warp act 2 (full blackout) runs
		# from 42% to 60% of the transition, so the one-shot snap fires at
		# warp_t <= 58% (iris fully closed) and never on-screen. Before this the
		# ship was pinned from t=0, teleporting in full view while the hole
		# was still swallowing the level.
		if not warp_pos_done and warp_t <= WARP_DUR * 0.58:
			warp_pos_done = true
			if player != null:
				player.position = Vector2(PLAYER_SPAWN_X, Game.HEIGHT * 0.5)
				player.vel = Vector2.ZERO
		# the vacuum: old-field loot streams into the ship for the whole fade
		_absorb_pickups()
		# Wave banner fires once the wormhole fully covers the screen, so it
		# reads over the black instead of competing with the boss death show.
		if not warp_banner_done and warp_t <= WARP_DUR * 0.55:
			warp_banner_done = true
			if warp_banner.size() == 3:
				show_banner(str(warp_banner[0]), str(warp_banner[1]), warp_banner[2], 2.6, true)
				play_sound("level_up")
	if tut_show != "":
		return
	if not tut_queue.is_empty() and _tut_can_pop():
		tut_show = tut_queue.pop_front()
		tut_at = Time.get_ticks_msec()
		play_sound("level_up")
		return
	# Daily runs reseed the simulation RNG every fixed step. Render-rate and
	# cosmetic draws cannot shift the run, so the same seed + inputs replay
	# the same fixed-step sim.
	if daily_mode:
		seed(DailyRun.step_seed(daily_seed, daily_sim_tick))
		daily_sim_tick += 1
	# P1: world3d's sim clock follows the fixed step (drive spin/drift off sim
	# time, not wall time) while the 3-D floor mode is on.
	if world3d != null and world3d.mode_3d:
		world3d.sim_t += STEP
		# N4: floor flow rides the wall sweep. Measured per FIXED step, so
		# chrono/bullet-time slows deck and threat together (the uv offset
		# integrates in step time inside world3d, never wall time).
		var wall_px := 0.0
		for e in enemies:
			if e is WaveWall and e.active:
				wall_px = WaveWall.SPEED * Game.total_mult("enemy_speed")
				break
		# 2026-12-14 (user playtest): the deck cruises CONTINUOUSLY and only
		# parks for boss fights. It used to ride wall presence alone, so between
		# wall spawns the floor randomly started and stopped.
		var flow_px := wall_px
		if boss != null or boss2 != null:
			flow_px = 0.0
		elif flow_px <= 0.0:
			flow_px = FLOOR_CRUISE
		world3d.set_floor_flow(flow_px * 60.0)
		world3d.step_floor_flow()

	# B8 + #23: playtime + run clock + sparkline sample (60 fixed steps = 1 s)
	_step_play_tick()
	# B8: achievement unlocks answer with a golden toast (SMB's "you got it!"
	# moment) - drained once per step so an unlock mid-firefight still lands
	for ach in Rec.drain_unlocks():
		show_toast("★ %s" % String(ach["name"]).to_upper(), Color(1.0, 0.85, 0.3), 2.4)
		play_sound("level_up")

	# mouse aim: recompute the world point under the cursor every step so it stays
	# true through camera shake/roll; keyboard facing takes over when the mouse idles
	mouse_idle += STEP
	if mouse_aim and (mouse_idle < MOUSE_AIM_IDLE or lmb_held or rmb_held):
		player.mouse_aim = true
		player.aim_point = _mouse_to_world(mouse_screen)
	else:
		player.mouse_aim = false

	player.update()

	# F4: PHANTOM VOLLEY - while phase shift burns down, the duplicates fire
	# with you at 60% damage, aimed at the nearest enemy (the player's own
	# facing). No fire input of its own, so it never fights the LMB trigger;
	# with nothing to shoot at they hold fire. This is what makes the ghosts
	# useful instead of purely defensive (user playtest).
	if player.phase_timer > 0.0:
		phantom_fire_cd -= 1
		if phantom_fire_cd <= 0:
			phantom_fire_cd = player.phantom_fire_interval()   # #11 PHANTOM AIM
			_phantom_volley()

	# R5c: the secondary charge winds while E is held (same 0.9 s as the
	# primary: 54 fixed steps to full)
	if sec_charging:
		sec_charge = minf(1.0, sec_charge + (1.0 / 54.0) * player.charge_speed_mult())   # #7 CHARGE MOD
	# R5c: cells trickle back during the run — one per REGEN_EVERY seconds per
	# unlocked weapon, capped at REGEN_CAP (drops and packs stack above it)
	fuel_regen_t += STEP
	if fuel_regen_t >= Game.REGEN_EVERY:
		fuel_regen_t = 0.0
		for rw in Meta.unlocked_weapons:
			var wid: String = str(rw)
			if wid != "" and Game.BOSS_WEAPONS.has(wid) and Meta.fuel_count(wid) < Game.REGEN_CAP:
				Meta.add_fuel(wid, 1)

	# Spawning
	spawn_timer += 1
	# warp_t gate: no drip, no director, no set-piece tail while the wormhole
	# transition runs (2026-12-14 — see _wave_ceremony).
	if boss == null and boss2 == null and warp_t <= 0.0:
		_step_director()
		var spawn_interval := spawn_interval_steps()   # #17: DDA folds in
		if setpiece == "" and spawn_timer > spawn_interval:
			spawn_timer = 0
			spawn_enemy()
			pu_drought += 1
			# ambient powerups: rarer now that enemies carry their own signature drops
			if randf() < 0.10 or pu_drought >= 8:
				pu_drought = 0
				var pu := PowerUp.new()
				var pool := ["weapon", "shield", "invincible", "speed", "xp", "health", "energy", "stamina", "phase", "pow", "hole"]
				pu.type = pool[randi() % pool.size()]
				pu.game = self  # G3.3b
				add_world(pu)
				powerups.append(pu)
	else:
		# Boss escorts (2026-12-09 retune #2): escorts join from the 4th boss
		# onward (bosses 1-3 stay solo fights) - EXCEPT the first duo fight,
		# which is a pure two-boss showcase. Set-pieces stay paused; the
		# bosses own the spectacle. Escorts trickle in at 3x ambient.
		if boss_count >= Game.BOSS_ESCORT_COUNT and (boss2 == null or duo_count > 1):
			var escort_interval := spawn_interval_steps() * 3   # #17: DDA folds in
			if spawn_timer > escort_interval:
				spawn_timer = 0
				spawn_enemy()

	# Boss trigger
	if score >= next_boss_score and boss == null and boss2 == null:
		boss_count += 1
		next_boss_from = next_boss_score
		next_boss_score = score + boss_gap()
		# duo fights from BOSS_DUO_LEVEL: a second, different boss joins
		var duo := level >= Game.BOSS_DUO_LEVEL
		if duo:
			duo_count += 1
		# R8: the roster cycles through all eight bosses; the duo partner is
		# always a DIFFERENT boss three steps down the cycle.
		var lead_idx := (boss_count - 1) % 8
		var second := (lead_idx + 3) % 8
		boss = _make_boss(lead_idx)
		boss.cycle_idx = lead_idx   # N2: roster slot, read on death for the fallen registry
		if duo:
			boss2 = _make_boss(second)
			boss2.cycle_idx = second
			# Duo showcase: give the second boss its own lane so the pair never
			# enters (or anchors) on top of each other. Alternates side per duo
			# fight so repeated duels don't reuse the same layout, and pushes
			# its entrance a little further right so they trail in staggered.
			# Must happen BEFORE add_world - BossBase._ready reads entry_y_frac.
			var side := 1.0 if duo_count % 2 == 1 else -1.0
			boss2.entry_y_frac = clampf(boss.entry_y_frac + side * 0.22, 0.16, 0.84)
			boss2.anchor_frac = boss2.entry_y_frac
			boss2.enter_x_off += 90.0
		setpiece = ""          # boss appearance aborts any running set-piece
		setpiece_script = []
		boss.game = self
		add_world(boss)
		boss.setup(player.level)
		boss.hp = int(ceil(float(boss.hp) * Game.total_mult("enemy_hp")))
		boss.max_hp = boss.hp
		if boss2 != null:
			boss2.game = self
			add_world(boss2)
			boss2.setup(player.level)
			boss2.hp = int(ceil(float(boss2.hp) * Game.total_mult("enemy_hp")))
			boss2.max_hp = boss2.hp
		# #16 NG+ boss affixes: rolled after setup + hp scaling (VITAL folds in
		# on top of the NG+ hp mult). NG+0 rolls nothing.
		if Game.ng_plus > 0:
			boss.apply_affixes(Game.roll_boss_affixes(Game.ng_plus))
			if boss2 != null:
				boss2.apply_affixes(Game.roll_boss_affixes(Game.ng_plus))
		# The field empties smoothly: everything on screen is handed to the
		# dispersing list (glide right + fade) instead of vanishing on the frame
		# the banner hits. They leave the enemies list now, so nothing targets
		# or collides with them mid-transition.
		for e in enemies:
			dispersing.append({"e": e, "vx": randf_range(5.0, 9.0), "vy": randf_range(-3.0, -1.0)})
		enemies.clear()
		play_sound("level_up")
		start_boss_music(lead_idx + 1)
		# boss entrance: warning + screen darkens + shake
		var boss_title: String = _boss_title(boss) + " APPROACHING"
		if boss2 != null:
			boss_title = _boss_title(boss) + " & " + _boss_title(boss2) + " APPROACHING"
		show_banner("WARNING", boss_title, Color(1.0, 0.3, 0.35), 2.4, true)
		# #16: entrance name-card — boss name (plus affix tag) and drop weapon
		var card_name: String = _boss_title(boss)
		var card_sub: String = "DROPS " + _boss_weapon_name(boss.weapon_id)
		if boss2 != null:
			card_name += " & " + _boss_title(boss2)
			card_sub += " + " + _boss_weapon_name(boss2.weapon_id)
		_show_boss_card(card_name, card_sub, Color(1.0, 0.82, 0.35), Game.BOSS_CARD_DUR)
		if world3d != null:
			world3d.pulse_stars(0.6)
			world3d.boss_fov_kick(1.0)   # #26: boss entrance FOV punch
		boss_phase_kick = maxf(boss_phase_kick, 0.6)   # #29: chromatic kick
		add_flash(Color(0.0, 0.0, 0.02), 0.55)
		add_shake(12.0)

	# Boss-entrance dispersal transition (see the boss-trigger block).
	for d in dispersing.duplicate():
		var e: Node2D = d["e"]
		if not is_instance_valid(e):
			dispersing.erase(d)
			continue
		if e is WaveWall:
			# The wall draws at its own `x`, not at position - retreat the face.
			e.x += d["vx"] * 2.0
		else:
			e.position += Vector2(d["vx"], d["vy"])
		e.modulate.a = maxf(e.modulate.a - 0.045, 0.0)
		if e.modulate.a <= 0.0 or e.position.x > Game.WIDTH + 140.0:
			e.queue_free()
			dispersing.erase(d)

	# Bullets
	for b in bullets.duplicate():
		if b.type == "homing_lance" or b.type == "null_void":
			b.homing_target = _nearest_target(b.position)
		var prev: Vector2 = b.position
		b.update()
		# P2: swept collision - the bullet's per-frame path is a segment, so hits
		# sphere-test the enemy centre against that segment instead of only the
		# endpoint. Fast shots can no longer tunnel through small hitboxes.
		# (get_closest_point_to_segment(target, a, b) = nearest point on a->b.)
		# real bullet trail: drop a fading glow dot behind each shot
		if b.life > 0:
			spawn_trail(b.position, b.color(), 1.4, 22)
		var hit := false
		if boss != null and boss.check_hit(b.position, boss_damage_for(b), b.weapon_id):
			_award_weapon_mastery(b, boss_damage_for(b))   # #7
			# charge shot pierces the boss
			if b.type != "charge":
				hit = true
			play_sound_at("hit", b.position.x)
			spawn_sparks(b.position, Color(1.0, 0.9, 0.5), 3)
		# duo fights: the second boss takes its own hits
		if boss2 != null and boss2.check_hit(b.position, boss_damage_for(b), b.weapon_id):
			_award_weapon_mastery(b, boss_damage_for(b))   # #7
			if b.type != "charge":
				hit = true
			play_sound_at("hit", b.position.x)
			spawn_sparks(b.position, Color(1.0, 0.9, 0.5), 3)
		# essence shards: shooting one collects it (charge pierces)
		for s in shards:
			var scp := Geometry2D.get_closest_point_to_segment(s.position, prev, b.position)
			if s.active and scp.distance_to(s.position) < 20.0:
				_collect_shard(s)
				if b.type != "charge":
					hit = true
				break
		# powerup drops (2026-12-14): shooting one collects it from range - the
		# drop rings its own glass "tink", then pays out through the normal
		# grant path. Charge shots pierce through instead of stopping.
		for pu2 in powerups.duplicate():
			if pu2.active:
				var ppc := Geometry2D.get_closest_point_to_segment(pu2.position, prev, b.position)
				if ppc.distance_to(pu2.position) < 24.0:
					play_sound("powshot")
					_grant_powerup(pu2)
					if b.type != "charge":
						hit = true
					break
		# enemy shots are shootable: a player bolt that sweeps into a hostile shot
		# pops it. Charge and piercing bolts keep flying; normal bolts stop.
		for eb in enemy_bullets.duplicate():
			var ebcp := Geometry2D.get_closest_point_to_segment(eb.position, prev, b.position)
			if ebcp.distance_to(eb.position) < 16.0:
				eb.queue_free()
				enemy_bullets.erase(eb)
				play_sound_at("hit", eb.position.x)
				spawn_sparks(eb.position, Color(1.0, 0.55, 0.65), 4)
				spawn_ring(eb.position, Color(1.0, 0.45, 0.55), 4.0)
				if b.type != "charge" and not b.pierce:
					hit = true
				break
		for e in enemies:
			# P2: enemies with hit_radius() are swept-tested along the flight
			# segment; enemies without it (walls: banded cell-grid hitbox) keep
			# the point test.
			var hp_at: Vector2 = b.position
			if e.has_method("hit_radius"):
				var cp := Geometry2D.get_closest_point_to_segment(e.position, prev, b.position)
				if cp.distance_to(e.position) >= e.hit_radius():
					continue
				hp_at = cp
			# BALANCE2: route real weapon damage - but WaveWall's point-vs-cell
			# check_hit takes NO dmg arg (cells shatter whole), so branch on type.
			var landed: bool = e.check_hit(hp_at) if e is WaveWall else e.check_hit(hp_at, boss_damage_for(b))
			if landed:
				play_sound("hit")
				_award_weapon_mastery(b, b.dmg)   # #7: mastery xp for the hit
				# WaveWall's NODE sits at the origin (the face rides `x`), so every
				# effect must use the real seam position — e.position here is (0,0),
				# the top-left corner (same trap the deflect path documents).
				var fx_at: Vector2 = Vector2(e.x, hp_at.y) if e is WaveWall else e.position
				register_kill(10, fx_at, Color(1.0, 0.6, 0.3))
				_tac().on_hurt(e)   # N7: a survivable hit may trigger the disengage
				if e is WaveWall:
					# cell shattered — burst at the seam
					spawn_sparks(fx_at, Color(1.0, 0.45, 0.45), 5)
					spawn_ring(fx_at, Color(1.0, 0.5, 0.5), 6.0)
					spawn_shards(fx_at, 1, 1)  # walls are fodder: one small shard
					# signature drop: shattering walls -> firepower
					if randf() < e.drop_chance * (player.drop_mult() if player else 1.0):
						_spawn_drop(e.drop_type, b.position, _roll_tier())
				if b.type == "charge" or b.pierce:
					# piercing: damage and keep flying — R6.5: bite flash in the
					# bolt's own colour + a brief floor light (no shake: pierce
					# bolts can tick several enemies per frame)
					spawn_ring(fx_at, Color(1.0, 0.95, 0.7), 10.0)
					spawn_sparks(hp_at, b.color(), 4)
					world3d.flash_light(hp_at, b.color(), 0.14, 0.3, 0.7)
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
					Rec.note_kill(e)   # B8: a real death, by this enemy's type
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
					# R5b: unlocked weapons also pay cells from regular kills
					maybe_drop_fuel(e.position)
					# B3: splitter bursts into three homing splinters on death
					if e is Splitter:
						for _k in 3:
							var splt := Splinter.new()
							splt.game = self
							add_world(splt)
							enemies.append(splt)
							splt.position = e.position + Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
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
					# signature powerup drop for this enemy type (B1: rarity-rolled)
					if randf() < e.drop_chance * (player.drop_mult() if player else 1.0):
						_spawn_drop(e.drop_type, e.position, _roll_tier())
					# sacred-geometry resource drops (energy/health/stamina); HARVEST raises the odds
					if randf() < 0.12 + 0.05 * Meta.rank_of("harvest"):
						var rpool := ["energy", "health", "stamina"]
						_spawn_drop(rpool[randi() % 3], e.position, _roll_tier(4.0))
					# R6: rare phase-shift charge from any kill
					if randf() < 0.045:
						_spawn_drop("phase", e.position)
					# NUKE — rarer still; pickup erupts an arena-wide ship-killer
					if randf() < 0.022:
						_spawn_drop("pow", e.position)
					# #13: rare 4th-slot mod core drop
					if randf() < 0.015:
						_spawn_drop("core", e.position)
					# #21: rare orbital drone / static field support drops
					if randf() < 0.020:
						_spawn_drop("drone", e.position)
					if randf() < 0.020:
						_spawn_drop("field", e.position)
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
	# N7: the tactics brain advances squadrons + the volley beat once per step,
	# then each target-tracking enemy's aim point may be tactic-shaped, and
	# every enemy gets the post-update nudge pass (retreat thrust, denominator).
	_tac().step()
	for e in enemies.duplicate():
		if e is TriangleChaser or e is MerkabaMine or e is StarNova \
				or e is PrismStriker or e is TetraBulwark or e is HexSkitter \
				or e is Orbiter or e is SniperWisp or e is Splinter \
				or e is HaloWarden or e is StellaWarden \
				or e is MineMiner or e is ShieldBearer \
				or e is BossBase:
			e.update(_tac().aim(e, player.position))
		else:
			e.update()
		# N2 v2: a fallen champion's tell phase pulses gold closing rings.
		if e.has_method("is_tell_phase") and bool(e.is_tell_phase()):
			var tfi := int(e.get_meta("tell_fx", -1)) + 1
			e.set_meta("tell_fx", tfi)
			if tfi % 10 == 0:
				var trr: float = float(e.tell_ring_radius()) if e.has_method("tell_ring_radius") else 40.0
				spawn_ring(e.position, Color(1.0, 0.82, 0.28), trr)
		_tac().post_step(e)
		# N2: a long-surviving elite is promoted to mini-boss. The life timer rides
		# node meta (enemy scripts share no base class) and integrates in FIXED step
		# time - bullet-time delays promotion along with everything else.
		if e.active and not e.has_meta("promoted"):
			var is_elite: bool = e.get("elite") == true or (e.get("elite_kind") != null and str(e.get("elite_kind")) != "")
			if is_elite:
				e.set_meta("life_t", float(e.get_meta("life_t", 0.0)) + STEP)
				if _dir().should_promote(float(e.get_meta("life_t", 0.0)), false):
					_promote_elite(e)
		if not e.active:
			var dead_pos: Vector2 = e.position
			e.queue_free()
			enemies.erase(e)
			if e is BossBase:
				# elite boss bounty: rich shard burst + a chance at a powerup
				spawn_shards(dead_pos, 6, 6, 46.0)
				if randf() < 0.30:
					var btypes := ["shield", "health", "energy", "speed", "pow", "drone", "field"]
					_spawn_drop(btypes[randi() % btypes.size()], dead_pos, _roll_tier(10.0))
		elif player.invuln == 0 and player.invincible == 0 and not player.airborne() and e.check_col(player.position):
			# WaveWall tracks its face with its own `x` (the node itself stays
			# at the origin), so hand the deflect the real contact point — not
			# the node position — or the frontal test reads a hit from the
			# top-left corner of the screen and walls resolve at random.
			var hp: Vector2 = Vector2(e.x, player.position.y) if e is WaveWall else e.position
			# #8: a catch inside the raise-flash window is a PERFECT parry —
			# free (no charge spent) and it pays out gold-white ceremony.
			# Walls are terrain, not threats: they never parry (R1 contract —
			# a wall block always costs one pip and shatters one cell).
			var parried: bool = player.parry_active() and not (e is WaveWall)
			if player.try_deflect(hp, parried):
				# R1: the deflector eats frontal hits — no i-frames, the combo
				# survives, and the attacker still dies (a wall doesn't).
				play_sound_at("parry" if parried else "break", hp.x)
				var fcol := Color(1.0, 0.95, 0.7) if parried else Color(1.0, 0.8, 0.4)
				spawn_sparks(hp, fcol, 6)
				spawn_ring(hp, fcol, 13.0 if parried else 9.0)
				add_shake(5.0)
				if parried:
					player.parry_flash = 1.0
					add_hit_stop(2)
					add_flash(Color(1.0, 0.95, 0.7), 0.20)
				if e is WaveWall:
					# The wall SURVIVES a deflect — shatter the contact cell
					# (exactly as a shot would) so it can't re-trigger the
					# deflect every physics step and eat the whole bar in a
					# handful of frames while it grinds along the nose.
					e.check_hit(player.position)
					spawn_sparks(hp, Color(1.0, 0.6, 0.5), 6)
				else:
					Rec.note_kill(e)   # B8: the deflector's kill counts too
					e.queue_free()
					enemies.erase(e)
			elif player.shield_absorb():   # B11: overshield soaks first
				break_combo()   # getting hit costs you the streak
				damage_vignette = 1.0   # #29: red edge pulse
				player.invuln = 60
				play_sound("break")
				add_shake(10.0)
				add_hit_stop(4)
				add_flash(Color(1.0, 0.25, 0.25), 0.30)
				add_bloom_pulse(0.7)
				if player.shield_is_broken():   # #8: shield-break slow-mo beat
					_shield_break_beat()
				if not (e is WaveWall):
					e.queue_free()
					enemies.erase(e)
			elif player.try_laststand():   # B11: once per wave, 1 pip + i-frames
				play_sound("powerup")
				add_flash(Color(0.3, 0.9, 1.0), 0.5)
				add_shake(12.0)
				spawn_sparks(player.position, Color(0.3, 0.9, 1.0), 14)
			else:
				_end_game(true)

	# Enemy bullets (hostile shots from StarNova)
	for eb in enemy_bullets.duplicate():
		eb.update(player.position)
		if eb.life <= 0:
			eb.queue_free()
			enemy_bullets.erase(eb)
			continue
		# R6: phase-shift phantoms soak hostile fire — a bullet inside a
		# phantom's radius is annihilated before it can reach the hull.
		if player.phase_timer > 0.0:
			var soaked := false
			for pp in player.phantom_positions():
				if eb.position.distance_to(pp) < 26.0:
					soaked = true
					break
			if soaked:
				eb.queue_free()
				enemy_bullets.erase(eb)
				play_sound("break")
				spawn_sparks(eb.position, Color(0.75, 0.5, 1.0), 5)
				spawn_ring(eb.position, Color(0.75, 0.5, 1.0), 5.0)
				continue
		if player.invuln == 0 and player.invincible == 0 and not player.airborne() and eb.position.distance_to(player.position) < 18.0:
			# #8: a catch inside the raise-flash window is a PERFECT parry —
			# free (no charge) and the shot is REFLECTED at the nearest threat.
			var parried: bool = player.parry_active()
			if player.try_deflect(eb.position, parried):
				eb.queue_free()
				enemy_bullets.erase(eb)
				if parried:
					_parry_reflect(eb.position, eb.vel)
				else:
					# R1: frontal shot deflected — cheaper sparks, no i-frames
					play_sound("break")
					spawn_sparks(eb.position, Color(1.0, 0.8, 0.4), 5)
				continue
			eb.queue_free()
			enemy_bullets.erase(eb)
			play_sound("break")
			spawn_sparks(eb.position, Color(1.0, 0.4, 0.5), 4)
			if player.shield_absorb():   # B11: overshield soaks first
				break_combo()   # enemy fire costs you the streak too
				damage_vignette = 1.0   # #29: red edge pulse
				player.invuln = 60
				add_shake(10.0)
				add_flash(Color(1.0, 0.25, 0.25), 0.30)
				add_bloom_pulse(0.7)
				if player.shield_is_broken():   # #8: shield-break slow-mo beat
					_shield_break_beat()
			elif player.try_laststand():   # B11: once per wave, 1 pip + i-frames
				play_sound("powerup")
				add_flash(Color(0.3, 0.9, 1.0), 0.5)
				add_shake(12.0)
				spawn_sparks(player.position, Color(0.3, 0.9, 1.0), 14)
			else:
				_end_game(true)
			continue   # #11: a shot that hit is spent - it never also grazes
		# #11: a shot that passed close without hitting is one graze (once per shot)
		if is_instance_valid(eb) and not eb.has_meta("grazed") and eb.position.distance_to(player.position) < Game.GRAZE_RADIUS:
			eb.set_meta("grazed", true)
			_register_graze(eb.position)

	# Boss
	if boss != null:
		boss.update(player.position)
		if not boss.active:
			if boss2 == null:
				stop_boss_music()   # leitmotif fades out under the wave-clear swell
			var boss_weapon: String = boss.weapon_id
			var boss_pos: Vector2 = boss.position   # capture before freeing
			var boss_slot: int = boss.cycle_idx     # N2: capture before freeing
			boss.queue_free()
			boss = null
			register_kill(1000, boss_pos, Color(1.0, 0.9, 0.4))
			_dda_note_boss_kill()   # #17
			Rec.note("boss_kills")
			_mark_fallen(boss_slot)
			level += 1
			Rec.peak("level_peak", level)   # B8
			# R5b: every boss kill drops a guaranteed burst of ITS OWN fuel —
			# the table is the only source, so R8 bosses need no new code here
			spawn_fuel_drop(boss_pos, boss_weapon, 12)
			# re-anchor the next boss to post-reward score so the payout
			# can't instantly summon the next one
			next_boss_from = score   # B13: window starts at zero charge
			next_boss_score = score + boss_gap()
			if Meta.save_autosave(self):  # wave-clear checkpoint
				show_toast("AUTOSAVE", Color(0.55, 0.9, 1.0), 1.4)
			play_sound("level_up")
			add_shake(20.0)
			add_hit_stop(8)
			# #16: boss death cinematic beat (0.3 s slow-mo + shard burst)
			_boss_death_beat(boss_pos, boss_weapon)
			# Duo gate: the wave ceremony fires only when the LAST boss of the
			# pair falls — not on the first of a duo kill. The ceremony itself
			# nukes the field and re-centers the player for the blackout.
			if boss2 == null:
				_wave_ceremony(boss_weapon, boss_pos)
		elif player.invuln == 0 and player.invincible == 0 and not player.airborne() and boss.check_col(player.position):
			_end_game(false)

	# Duo: second boss fights and dies on its own terms - full payout, but the
	# wave ceremony stays with the primary boss
	if boss2 != null:
		boss2.update(player.position)
		if not boss2.active:
			var b2_weapon: String = boss2.weapon_id
			var b2_pos: Vector2 = boss2.position
			var b2_slot: int = boss2.cycle_idx   # N2: capture before freeing
			boss2.queue_free()
			boss2 = null
			register_kill(1000, b2_pos, Color(1.0, 0.9, 0.4))
			_dda_note_boss_kill()   # #17
			Rec.note("boss_kills")
			_mark_fallen(b2_slot)
			level += 1
			Rec.peak("level_peak", level)   # B8
			next_boss_from = score   # B13: window starts at zero charge
			next_boss_score = score + boss_gap()
			Meta.save_autosave(self)
			play_sound("level_up")
			add_shake(16.0)
			add_hit_stop(6)
			# #16: the duo partner gets its own death cinematic beat
			_boss_death_beat(b2_pos, b2_weapon)
			# Bounty BEFORE the ceremony (2026-12-14): the sweep at ceremony
			# time used to run before these shards/fuel existed, so the duo
			# boss's payout floated into the next level untouched.
			spawn_shards(b2_pos, 6, 8, 70.0)
			spawn_fuel_drop(b2_pos, b2_weapon, 8)  # R5b: duo boss pays in kind
			if boss == null:
				stop_boss_music()
				_wave_ceremony(b2_weapon, b2_pos)   # last boss of the duo fell
			else:
				_sync_region()   # L1: a duo kill can cross a region boundary - stay synced
			if world3d != null:  # S9: the secondary boss gets its own bloom
				var w2c: Color = Game.BOSS_WEAPONS[b2_weapon]["color"] \
						if Game.BOSS_WEAPONS.has(b2_weapon) else Color(1.0, 0.85, 0.5)
				world3d.sigil_bloom(b2_pos, w2c, b2_weapon)
			if not Meta.is_weapon_unlocked(b2_weapon):
				Meta.unlock_weapon(b2_weapon)
			_spawn_sigil(b2_pos, b2_weapon)   # SIGIL: the duo partner drops its own relic
		elif player.invuln == 0 and player.invincible == 0 and not player.airborne() and boss2.check_col(player.position):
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
		var pull_r := 340.0 if pu.type == "sigil" else 280.0   # SIGIL: relics reach farther
		if player.has_mod("magnet") or pu.type == "sigil":
			var d: Vector2 = player.position - pu.position
			if d.length() < pull_r:
				pu.position += d.normalized() * (4.5 if pu.type == "sigil" else 3.5)
		if pu.check_collect(player.position):
			_grant_powerup(pu)

	# R5b: fuel cells — drift, magnet pull, collect. Collected cells bank into
	# Meta.fuel (they survive the run) and never touch essence.
	for fp in fuel_pickups.duplicate():
		fp.update()
		if not fp.active:
			fp.queue_free()
			fuel_pickups.erase(fp)
			continue
		if player.has_mod("magnet"):
			var d: Vector2 = player.position - fp.position
			if d.length() < 280.0:
				fp.position += d.normalized() * 3.5
		if fp.check_collect(player.position):
			_tut("fuel")
			Meta.add_fuel(fp.wid, fp.count)
			var fcol: Color = Game.BOSS_WEAPONS[fp.wid]["color"] if Game.BOSS_WEAPONS.has(fp.wid) else Color(0.3, 0.8, 1.0)
			play_sound("pickup")
			# D2 F7: brighten the toast text so dark weapon hues stay readable on
			# the black wormhole screen; the pickup ring keeps the true hue.
			show_toast("+%d %s CELLS" % [fp.count, Game.BOSS_WEAPONS[fp.wid]["name"] if Game.BOSS_WEAPONS.has(fp.wid) else fp.wid], fuel_toast_color(fcol), 1.2)
			spawn_ring(fp.position, fcol, 5.0)
			fp.queue_free()
			fuel_pickups.erase(fp)

	# Black holes: self-driven (blackhole.gd); reap the collapsed ones here.
	# A hole can expire and free itself between reaps (hit-stop/pause skips this
	# tick), so validity-gate before touching .active — otherwise the loop
	# spams "previously freed" property errors on a dangling reference.
	for bh in blackholes.duplicate():
		if not is_instance_valid(bh):
			blackholes.erase(bh)
			continue
		if not bh.active:
			play_sound("hole_collapse")  # #36: audible collapse
			blackholes.erase(bh)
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
		if s.check_collect(player.position, player.shard_collect_radius()):   # #20: LODESTONE radius
			if s.fake:
				# B3: decoy lure — shimmer and pop, no essence
				play_sound("break")
				spawn_sparks(s.position, Color(0.75, 0.95, 1.0), 5)
				spawn_ring(s.position, Color(0.6, 0.85, 1.0), 4.0)
				s.queue_free()
				if shards.has(s):
					shards.erase(s)
			else:
				_collect_shard(s)

	# #21: orbital drone + static field ticks (before particles)
	_step_superpowers()
	# #10: chrono time-trail afterimages (before particles tick down)
	_step_chrono_trails()
	# Particles
	for p in particles.duplicate():
		p.update()
		if p.life <= 0:
			p.queue_free()
			particles.erase(p)
	_daily_after_step()
