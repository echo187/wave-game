extends Node
# SettingsUI (ROADMAP Tier 0 #4, 2026-12-16) — settings model + overlay UI.
# Extracted out of main.gd / hud.gd so the settings overlay, the CONTROLS
# remap page, persistence and value cycling live in one script (debt that
# unblocks #30 "split settings/shop into sub-scripts").
# main.gd owns ONE instance (`settings_ui`) and forwards properties/wrappers
# with the old names, so every existing call site and test keeps working.

const SETTINGS_PATH := "user://settings.json"
const VOL_DB_FLOOR := -60.0
const FPS_CAPS := [0, 60, 120, 144]
const SETTINGS_OPTS := ["bloom", "shake", "particles", "nebulae", "tutorial", "fps", "fullscreen", "palette", "music_vol", "sfx_vol", "master_vol", "profile", "controls"]

var game = null   # main.gd node (back-reference)
# --- persisted values (settings.json) ---
var bloom := true
var shake := true
var particles := true
var nebulae := true
var tutorial := true
var fps_cap := 0
var palette_idx := 0
var fullscreen_on := false
var vol_master := 100
var vol_music := 100
var vol_sfx := 100
# --- overlay state ---
var settings_index := 0
var settings_back := "menu"
var ctrl_page := false
var ctrl_index := 0
var ctrl_capture := false
var ctrl_msg := ""
var ctrl_slot := 0

# --- persistence ---------------------------------------------------------------

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	fullscreen_on = bool(parsed.get("fullscreen", false))
	bloom = bool(parsed.get("bloom", true))
	shake = bool(parsed.get("shake", true))
	particles = bool(parsed.get("particles", true))
	nebulae = bool(parsed.get("nebulae", true))
	tutorial = bool(parsed.get("tutorial", true))
	fps_cap = int(parsed.get("fps_cap", 0))
	vol_master = clampi(int(parsed.get("vol_master", 100)), 0, 100)
	vol_music = clampi(int(parsed.get("vol_music", 100)), 0, 100)
	vol_sfx = clampi(int(parsed.get("vol_sfx", 100)), 0, 100)
	palette_idx = clampi(int(parsed.get("palette", 0)), 0, Palette.OVERRIDES.size() - 1)
	Palette.mode = palette_idx
	# #4: per-monitor windowed bounds, junk-tolerant (old settings lack it)
	if game == null:
		return
	var mb = parsed.get("monitor_bounds", {})
	game.monitor_bounds = {}
	if mb is Dictionary:
		for k in mb:
			var b = mb[k]
			if not (b is Dictionary):
				continue
			var ok := true
			for fld in ["x", "y", "w", "h"]:
				var v = b.get(fld, null)
				if not (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT):
					ok = false
			if ok and int(b["w"]) > 0 and int(b["h"]) > 0:
				game.monitor_bounds[str(k)] = {"x": int(b["x"]), "y": int(b["y"]), "w": int(b["w"]), "h": int(b["h"])}

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"fullscreen": fullscreen_on,
		"bloom": bloom,
		"shake": shake,
		"particles": particles,
		"nebulae": nebulae,
		"tutorial": tutorial,
		"fps_cap": fps_cap,
		"vol_master": vol_master,
		"vol_music": vol_music,
		"vol_sfx": vol_sfx,
		"palette": palette_idx,
		"monitor_bounds": game.monitor_bounds if game != null else {},
	}))

# Push the graphics toggles into the engine: glow on/off + frame-rate cap.
func apply_gfx() -> void:
	if game == null:
		return
	if game.bloom_env != null:
		game.bloom_env.glow_enabled = bloom
	if game.world3d != null and game.world3d.we != null:
		game.world3d.we.environment.glow_enabled = bloom
	Engine.max_fps = fps_cap

# --- overlay model --------------------------------------------------------------

func open_settings(back: String) -> void:
	settings_back = back
	settings_index = 0
	ctrl_page = false
	ctrl_index = 0
	ctrl_capture = false
	ctrl_msg = ""
	if game != null:
		game.state = "settings"
		game.play_sound("pickup")

# Human-readable current value of option i, drawn right-aligned by the HUD.
func settings_value(i: int) -> String:
	match SETTINGS_OPTS[i]:
		"bloom":
			return "ON" if bloom else "OFF"
		"shake":
			return "ON" if shake else "OFF"
		"particles":
			return "ON" if particles else "OFF"
		"nebulae":
			return "ON" if nebulae else "OFF"
		"tutorial":
			return "ON" if tutorial else "OFF"
		"fps":
			return "UNLIMITED" if fps_cap == 0 else "%d FPS" % fps_cap
		"fullscreen":
			return "ON" if fullscreen_on else "OFF"
		"music_vol":
			return "%d%%" % vol_music
		"sfx_vol":
			return "%d%%" % vol_sfx
		"master_vol":
			return "%d%%" % vol_master
		"palette":
			return str(Palette.PRESET_NAMES[palette_idx])
		"profile":
			return Controls.profile_name()
		"controls":
			return "OPEN"
	return "?"

# B2: slider percent -> bus offset dB (100 = 0 dB, quadratic down to the floor).
func vol_db(pct: int) -> float:
	var k := 1.0 - clampf(pct / 100.0, 0.0, 1.0)
	return VOL_DB_FLOOR * k * k

# B2: current music-bus floor (trim + slider). Ducking writes go through this
# so a slider move mid-duck is never clobbered back to the unslid trim.
func music_bus_db() -> float:
	return AudioBus.MUSIC_TRIM_DB + vol_db(vol_music)

func apply_volumes() -> void:
	var mi := AudioServer.get_bus_index("Master")
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, vol_db(vol_master))
	var si := AudioBus.bus_index(AudioBus.SFX_BUS)
	if si >= 0:
		AudioServer.set_bus_volume_db(si, AudioBus.SFX_TRIM_DB + vol_db(vol_sfx))
	var ui := AudioBus.bus_index(AudioBus.MUSIC_BUS)
	if ui >= 0:
		AudioServer.set_bus_volume_db(ui, music_bus_db())

# Cycle option i (toggle / next value / open sub-page). Persists immediately.
func settings_cycle(i: int) -> void:
	match SETTINGS_OPTS[i]:
		"bloom":
			bloom = not bloom
			if game != null and game.bloom_env != null:
				game.bloom_env.glow_enabled = bloom
		"shake":
			shake = not shake
			if not shake and game != null:
				game.shake = 0.0  # kill any in-flight shake immediately
		"particles":
			particles = not particles
		"nebulae":
			nebulae = not nebulae
			if game != null and game.bg != null:
				game.bg.photos_on = nebulae
		"tutorial":
			tutorial = not tutorial
		"fps":
			var idx := FPS_CAPS.find(fps_cap)
			fps_cap = FPS_CAPS[(idx + 1) % FPS_CAPS.size()]
			Engine.max_fps = fps_cap
		"fullscreen":
			if game != null:
				game.set_fullscreen(not fullscreen_on)  # persists itself
				game.play_sound("pickup")
			return
		"palette":
			# B9: cycle colour-blind presets. Materials bake at spawn, so the
			# change lands on the next wave's spawns (live enemies keep tint).
			palette_idx = (palette_idx + 1) % Palette.PRESET_NAMES.size()
			Palette.mode = palette_idx
			if game != null:
				game.play_sound("pickup")
			save_settings()
			return
		"music_vol", "sfx_vol", "master_vol":
			# +10 steps per press, wrapping to 0 (mute) at the top end
			var key: String = SETTINGS_OPTS[i]
			var cur: int = {"music_vol": vol_music, "sfx_vol": vol_sfx, "master_vol": vol_master}[key]
			var nxt := 0 if int(cur) >= 100 else int(cur) + 10
			if key == "music_vol":
				vol_music = nxt
			elif key == "sfx_vol":
				vol_sfx = nxt
			else:
				vol_master = nxt
			apply_volumes()
			if game != null:
				game.play_sound("pickup")
			save_settings()
			return
		"profile":
			# #3: cycle the input-profile presets (binding order only)
			Controls.apply_preset(Controls.next_profile())
			if game != null:
				game.play_sound("pickup")
			save_settings()
			return
		"controls":
			# not a toggle: open the remap sub-page instead
			ctrl_page = true
			ctrl_index = 0
			ctrl_capture = false
			ctrl_msg = ""
			if game != null:
				game.play_sound("pickup")
			return
	if game != null:
		game.play_sound("pickup")
	save_settings()

func handle_settings_input(kc: int) -> void:
	handle_settings_acts(Controls.actions_for_key(kc))

func handle_settings_acts(acts: Array) -> void:
	if ctrl_page:
		handle_controls_input(acts)
		return
	var n := SETTINGS_OPTS.size()
	settings_index = clampi(settings_index, 0, n - 1)
	if acts.has("move_up"):
		settings_index = (settings_index + n - 1) % n
		if game != null:
			game.play_sound("pickup")
	elif acts.has("move_down"):
		settings_index = (settings_index + 1) % n
		if game != null:
			game.play_sound("pickup")
	elif acts.has("confirm") or acts.has("move_right"):
		settings_cycle(settings_index)
	elif acts.has("back"):
		if game != null:
			game.state = settings_back
			game.play_sound("pickup")

# --- CONTROLS remap sub-page (R7) ---------------------------------------------
# Rows = Controls.PAGE + a final RESTORE DEFAULTS row. Confirm starts capture
# mode; raw key/mouse events are then intercepted in _unhandled_input and routed
# to capture_key / capture_button. ESC cancels capture, RMB clears a slot.
func handle_controls_input(acts: Array) -> void:
	var n := Controls.PAGE.size() + 1
	ctrl_index = clampi(ctrl_index, 0, n - 1)
	var confirm_opt = "" if game == null else game.confirm_opt
	if acts.has("move_up"):
		ctrl_index = (ctrl_index + n - 1) % n
		if game != null:
			game.play_sound("pickup")
	elif acts.has("move_down"):
		ctrl_index = (ctrl_index + 1) % n
		if game != null:
			game.play_sound("pickup")
	elif acts.has("confirm") and not ctrl_capture:
		if ctrl_index == n - 1:
			if confirm_opt == "reset":
				if game != null:
					game.confirm_opt = ""
				Controls.restore_defaults()
				if game != null:
					game.play_sound("buy")
			else:
				if game != null:
					game.confirm_opt = "reset"
					game.play_sound("pickup")
		else:
			if game != null:
				game.confirm_opt = ""
				game.play_sound("pickup")
			ctrl_capture = true
			ctrl_slot = 0   # R6: start on the primary binding
			ctrl_msg = ""
	elif acts.has("back"):
		if confirm_opt == "reset":
			if game != null:
				game.confirm_opt = ""
		elif ctrl_page:
			ctrl_page = false
			if game != null:
				game.play_sound("pickup")

# capture-mode sinks - called from _unhandled_input, which consumes the events
func capture_key(kc: int) -> void:
	if kc == KEY_ESCAPE:
		ctrl_capture = false
		ctrl_msg = ""
		if game != null:
			game.play_sound("pickup")
		return
	capture_binding({"kind": Controls.K_KEY, "code": kc})

func capture_button(btn: int) -> void:
	var action: String = Controls.PAGE[ctrl_index][0]
	if btn == MOUSE_BUTTON_RIGHT:
		# R6: clears just the TARGETED slot (per-slot clear replaces the old
		# whole-action unbind now that bindings have slots); RESTORE DEFAULTS
		# and repeated clears still reach fully unbound.
		if Controls.remove_binding(action, ctrl_slot):
			ctrl_capture = false
			ctrl_slot = 0
			ctrl_msg = ""
			if game != null:
				game.play_sound("pickup")
		else:
			ctrl_msg = "NOTHING IN THAT SLOT"
			if game != null:
				game.play_sound("denied")
		return
	capture_binding({"kind": Controls.K_MOUSE, "code": btn})

# Shared bind tail for keys, mouse buttons and gamepad inputs (pad buttons +
# axis directions). ESC cancels a capture, RMB clears a slot.
func capture_binding(binding: Dictionary) -> void:
	var action: String = Controls.PAGE[ctrl_index][0]
	if Controls.rebind_at(action, ctrl_slot, binding):
		ctrl_capture = false
		ctrl_slot = 0
		ctrl_msg = ""
		if game != null:
			game.play_sound("buy")
	else:
		ctrl_msg = "ALREADY BOUND ELSEWHERE - PICK ANOTHER INPUT"
		if game != null:
			game.play_sound("denied")

# R6: cycle the capture target slot: 0..binds_count, where binds_count
# itself is the ADD NEW target (appends a secondary binding).
func ctrl_cycle(dir: int) -> void:
	var action: String = Controls.PAGE[ctrl_index][0]
	var n := Controls.binds_count(action)   # targets: 0 .. n (n = ADD NEW)
	ctrl_slot = (ctrl_slot + dir + n + 1) % (n + 1)
	if game != null:
		game.play_sound("pickup")

# D2 F2: settings overlay row geometry (shared by the draw + tests). 13 rows
# pack at 34 px from y0 220 so the footer (baseline y0 + n*row_h + 12 = 674)
# stays on screen; the description column is wide (560 px) so long lines like
# the CONTROLS blurb are never clipped mid-word.
const ROW_Y0 := 220.0
const DESC_W := 560.0

func settings_row_layout(n: int) -> Dictionary:
	var row_h := 72.0 if n <= 7 else (44.0 if n <= 10 else (40.0 if n <= 12 else 34.0))
	var last_y := ROW_Y0 + float(maxi(0, n - 1)) * row_h
	return {"y0": ROW_Y0, "row_h": row_h, "desc_w": DESC_W, "last_y": last_y,
		"last_desc_bottom": last_y + 18.0, "footer_y": ROW_Y0 + float(n) * row_h + 12.0}

# --- drawing (called from hud._draw_settings; hud is the CanvasItem) -------------

func draw_settings(hud) -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var cx := w / 2.0
	hud.draw_rect(Rect2(0, 0, w, Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.9))
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	hud._center(f, cx, 118.0, "S E T T I N G S", 38, title)
	hud._center(f, cx, 152.0, "graphics + audio options  -  saved automatically", 15, Color(0.7, 0.75, 1.0))
	var rows := [
		["BLOOM", "neon glow post-processing"],
		["SCREEN SHAKE", "camera kick + roll on hits and explosions"],
		["PARTICLES", "sparks, engine trails and shockwave rings"],
		["NEBULA PHOTOS", "NASA deep-space imagery  -  parallax backdrop"],
		["TUTORIAL HINTS", "one-time how-to cards  -  also toggled before a new game"],
		["FPS LIMIT", "cycle: off / 60 / 120 / 144"],
		["FULLSCREEN", "exclusive fullscreen  -  also toggled with F11"],
		["COLOR PALETTE", "colour-blind presets  -  default / red-green / blue-yellow"],
		["MUSIC VOLUME", "music bus level  -  +10% per press, wraps to mute"],
		["SFX VOLUME", "sound-effects bus level  -  +10% per press, wraps to mute"],
		["MASTER VOLUME", "everything, post-mix  -  +10% per press, wraps to mute"],
		["INPUT PROFILE", "device priority: mouse + keyboard / keyboard / gamepad"],
		["CONTROLS", "rebind keys, mouse buttons + gamepad  -  saved automatically"],
	]
	var y := ROW_Y0
	# rows pack tighter as they multiply so the footer always stays on screen
	var lay: Dictionary = settings_row_layout(rows.size())
	var row_h := float(lay["row_h"])
	var desc_w := float(lay["desc_w"])
	for i in rows.size():
		if not ctrl_page:
			hud._hot_add(Rect2(215.0, y - 26.0, w - 430.0, row_h - 10.0), {"list": "settings", "index": i})
		var sel: bool = i == settings_index
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			hud.draw_rect(Rect2(215.0, y - 26.0, w - 430.0, row_h - 10.0), band)
			hud._diamond(203.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
			hud._diamond(w - 203.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
		var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
		hud.draw_string(f, Vector2(245.0, y - 4.0), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, 340, 19, nc)
		hud.draw_string(f, Vector2(245.0, y + 15.0), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, desc_w, 12, Color(0.6, 0.7, 0.85))
		# value: green = on/unlimited/full, dim grey = off/muted, amber = partial
		var v: String = settings_value(i)
		var vcol := Color(0.45, 1.0, 0.65) if v in ["ON", "UNLIMITED", "100%"] else (Color(0.55, 0.62, 0.75) if v in ["OFF", "0%", "DEFAULT"] else Color(1.0, 0.85, 0.35))
		hud._right(f, w - 245.0, y - 4.0, v, 19, vcol)
		y += row_h
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	hud._center(f, cx, float(lay["footer_y"]), "%s/%s  select      %s  toggle      %s / ESC  back" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm"), Controls.key_label("back")], 17, c)
	if ctrl_page:
		draw_controls(hud)

# Drawn ON TOP of the graphics list when ctrl_page is on: every action in two
# columns plus a RESTORE DEFAULTS row, with capture-mode feedback.
func draw_controls(hud) -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var cx := w / 2.0
	hud.draw_rect(Rect2(0, 0, w, Game.HEIGHT), Color(0.0, 0.01, 0.06, 0.97))
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	hud._center(f, cx, 104.0, "C O N T R O L S", 36, title)
	hud._center(f, cx, 134.0, "select an action to rebind  -  keys, mouse buttons and gamepad inputs all bind  -  TAB / WHEEL cycles the slot  -  ESC cancels  -  RMB clears the slot", 14, Color(0.7, 0.75, 1.0))
	var n := Controls.PAGE.size() + 1   # last row = RESTORE DEFAULTS
	var col_x: Array[float] = [110.0, 670.0]
	var y0 := 180.0
	var row_h := 44.0
	for i in n:
		var col := 0 if i < (Controls.PAGE.size() + 1) / 2 else 1
		var row_i := i if col == 0 else i - (Controls.PAGE.size() + 1) / 2
		var x: float = col_x[col]
		var y: float = y0 + row_i * row_h
		hud._hot_add(Rect2(x - 12.0, y - 22.0, 500.0, 34.0), {"list": "controls", "index": i})
		var sel: bool = i == ctrl_index
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.6
			hud.draw_rect(Rect2(x - 12.0, y - 22.0, 500.0, 34.0), band)
		hud._diamond(x, y - 6.0, 5.0, Color(0.0, 1.0, 1.0) if sel else Color(0.0, 0.4, 0.5))
		var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
		if i < n - 1:
			var action: String = Controls.PAGE[i][0]
			hud.draw_string(f, Vector2(x + 14.0, y), Controls.action_label(action), HORIZONTAL_ALIGNMENT_LEFT, 180, 16, nc)
			# the binding being captured blinks amber instead of showing its value
			var btxt: String = Controls.binding_names(action)
			var bcol := Color(1.0, 0.75, 0.25) if (ctrl_capture and ctrl_index == i) else Color(0.35, 0.95, 0.85)
			hud.draw_string(f, Vector2(x + 200.0, y), btxt, HORIZONTAL_ALIGNMENT_LEFT, 250, 16, bcol)
		else:
			hud.draw_string(f, Vector2(x + 14.0, y), "RESTORE DEFAULTS" + ("  (?)" if game != null and game.confirm_opt == "reset" else ""), HORIZONTAL_ALIGNMENT_LEFT, 400, 16, Color(1.0, 0.55, 0.5) if sel else Color(0.85, 0.6, 0.6))
	# capture / feedback lines
	var fl_y := y0 + ((Controls.PAGE.size() + 1) / 2) * row_h + 24.0
	if ctrl_msg != "":
		hud._center(f, cx, fl_y, ctrl_msg, 17, Color(1.0, 0.4, 0.4))
	elif ctrl_capture:
		var a := Color(1.0, 0.85, 0.3)
		a.a = pulse
		var action: String = Controls.PAGE[ctrl_index][0]
		# R6: show which binding slot the next press will land in
		var tgt := Controls.slot_name(action, ctrl_slot)
		hud._center(f, cx, fl_y, "PRESS KEY / BUTTON  \u2014  %s   \u00b7   SLOT: %s   \u00b7   TAB / WHEEL CYCLE" % [Controls.action_label(action), tgt], 15, a)
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	hud._center(f, cx, fl_y + 34.0, "%s/%s  select      %s  rebind / reset      %s  back" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm"), Controls.key_label("back")], 16, c)
