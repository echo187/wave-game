class_name Hud
extends Node2D

var game
var high_score := 0
var new_record := false
var vignette_tex: ImageTexture
var scan_tex: ImageTexture
var bt_mat: ShaderMaterial
var bt_time := 0.0

# Matrix / Max Payne bullet-time: cold desaturated grade, radial smear, speed lines
# and scanlines. All driven by game.chrono_blend (0..1) so it fades in/out smoothly.
const BT_SPEED_LINES := 96
const BT_GRAIN := 220

func _ready() -> void:
	load_high_score()
	_make_vignette()
	_make_scanlines()
	_make_bullet_time()

func _make_vignette() -> void:
	# radial gradient: clear center, dark edges (depth + focus). Small image, scaled up.
	var w := 160
	var h := 128
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var cx := (w - 1) / 2.0
	var cy := (h - 1) / 2.0
	var maxd := sqrt(cx * cx + cy * cy)
	var inner := 0.42
	for y in h:
		for x in w:
			var dx := float(x) - cx
			var dy := float(y) - cy
			var d := sqrt(dx * dx + dy * dy) / maxd
			var v := clampf((d - inner) / (1.0 - inner), 0.0, 1.0)
			v = v * v
			img.set_pixel(x, y, Color(0.0, 0.0, 0.05, v * 0.62))
	vignette_tex = ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	bt_time += delta
	queue_redraw()

func _make_scanlines() -> void:
	# 2px repeating dark line: the CRT/bullet-time texture over everything.
	var img := Image.create_empty(1, 2, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0, 0, 0, 0.0))
	img.set_pixel(0, 1, Color(0, 0, 0, 0.22))
	scan_tex = ImageTexture.create_from_image(img)

func _make_bullet_time() -> void:
	var sh := load("res://bullet_time.gdshader")
	if sh == null:
		return
	bt_mat = ShaderMaterial.new()
	bt_mat.shader = sh
	bt_mat.set_shader_parameter("intensity", 0.0)

# draw_string's CENTER/RIGHT alignment is unreliable in this Godot build,
# so we measure the text and offset manually (version-proof).
func _center(f: Font, cx: float, y: float, text: String, size: int, col: Color) -> void:
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(f, Vector2(cx - w / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _right(f: Font, rx: float, y: float, text: String, size: int, col: Color) -> void:
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(f, Vector2(rx - w, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _time_ago(ts: int) -> String:
	var d := int(Time.get_unix_time_from_system()) - ts
	if d < 60:
		return "just now"
	if d < 3600:
		return "%dm ago" % (d / 60)
	if d < 86400:
		return "%dh ago" % (d / 3600)
	return "%dd ago" % (d / 86400)

func _draw() -> void:
	match game.state:
		"menu":
			_draw_title_screen()
		"hangar":
			# live run behind the bay (dimmed); from the title there is no run
			if game.player != null:
				_draw_game()
			_draw_hangar()
		"game":
			_draw_game()
		"paused":
			_draw_game()
			_draw_pause()
		"settings":
			# keep the frozen run visible behind the overlay when it was opened
			# mid-game (hangar / pause); from the start menu, plain backdrop
			if game.settings_back != "menu":
				_draw_game()
			_draw_settings()
		"gameover":
			_draw_game()
			_draw_gameover()
		"continue":
			_draw_game()
			_draw_continue()
	# mouse crosshair: the OS cursor is hidden during gameplay, so draw our own
	if game.state == "game" and game.mouse_seen:
		_draw_crosshair()
	# bullet-time overlay: scanlines + speed lines + cool grade vignette
	_draw_bullet_time()
	# vignette over gameplay + hud, under the banner
	if vignette_tex:
		draw_texture_rect(vignette_tex, Rect2(0, 0, float(Game.WIDTH), float(Game.HEIGHT)), false)
	# banner always on top
	_draw_banner()

# --- mouse crosshair ----------------------------------------------------------------
# Reticle at the cursor: bright while the ship tracks it, dim once keyboard
# facing has taken over (mouse idle). mouse_screen is window space; convert
# into HUD-local space so it stays true under fullscreen scale/offset.
func _draw_crosshair() -> void:
	var p: Vector2 = to_local(game.mouse_screen)
	var a := 0.9 if game.mouse_aim else 0.3
	var col := Color(0.55, 0.95, 1.0, a)
	draw_arc(p, 9.0, 0.0, TAU, 28, col, 1.5, true)
	for k in 4:
		var d := Vector2.from_angle(k * PI / 2.0)
		draw_line(p + d * 12.0, p + d * 17.0, col, 1.5, true)
	draw_circle(p, 1.6, col)

# --- bullet-time (chrono) overlay -------------------------------------------------
func _draw_bullet_time() -> void:
	var b: float = game.chrono_blend if "chrono_blend" in game else 0.0
	if b <= 0.001:
		return
	var t := bt_time
	var cx := float(Game.WIDTH) * 0.5
	var cy := float(Game.HEIGHT) * 0.5

	# 1. cold grade wash — desaturating veil, strongest at the edges
	var wash := Color(0.05, 0.10, 0.20)
	wash.a = b * 0.16
	draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), wash)

	# 2. scanlines — subtle CRT texture, drifting slowly downward
	var off := fposmod(t * 18.0, 2.0)
	var y := off - 2.0
	while y < float(Game.HEIGHT):
		draw_line(Vector2(0.0, y), Vector2(float(Game.WIDTH), y), Color(0.0, 0.0, 0.02, b * 0.30), 1.0)
		y += 2.0

	# 3. speed lines radiating from the ship (Max Payne radial streaks)
	var focus := Vector2(cx, cy)
	if game.player:
		focus = game.player.position
	var r0 := 150.0
	for i in BT_SPEED_LINES:
		# deterministic-but-jittered angle so the streaks don't crawl
		var a := TAU * (float(i) / float(BT_SPEED_LINES)) + sin(t * 0.6 + float(i)) * 0.02
		var dir := Vector2.from_angle(a)
		var jitter := 0.5 + 0.5 * sin(t * 3.0 + float(i) * 2.7)
		var len := r0 + 240.0 * jitter
		var p0 := focus + dir * len
		var p1 := focus + dir * (len + 150.0 + 260.0 * jitter)
		# lines fade as they approach the center (keeps the ship readable)
		var la := b * (0.10 + 0.16 * jitter) * clampf((len - r0) / 220.0, 0.0, 1.0)
		var lc := Color(0.55, 0.80, 1.0)
		lc.a = la
		draw_line(p0, p1, lc, 1.0 + jitter * 1.6)

	# 4. grain — cheap static speckle, gives the grade some film tooth
	for i in BT_GRAIN:
		var gx := fposmod(sin(float(i) * 12.9898 + floor(t * 20.0) * 0.37) * 43758.5453, 1.0) * float(Game.WIDTH)
		var gy := fposmod(sin(float(i) * 78.233 + floor(t * 20.0) * 0.71) * 12345.6789, 1.0) * float(Game.HEIGHT)
		var gc := Color(0.7, 0.85, 1.0)
		gc.a = b * 0.045
		draw_rect(Rect2(gx, gy, 1.0, 1.0), gc)

	# 5. bullet-time edge vignette — a tight cool ring that closes in as it engages
	var ev := b * 0.55
	var rings := 16
	for i in rings:
		var f := float(i) / float(rings)
		var rc := Color(0.02, 0.06, 0.16)
		rc.a = ev * (1.0 - f) * 0.5
		var inset := f * 130.0 * b
		_draw_frame_rect(inset, rc)

func _draw_screen_frame() -> void:
	# thin cyan rect + bright corner brackets (hangar framing; gameplay stays clean)
	var cyan := Color(0.45, 0.92, 1.0)
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	_draw_frame_rect(8.0, Color(cyan.r, cyan.g, cyan.b, 0.20))
	var bc := Color(cyan.r, cyan.g, cyan.b, 0.85)
	var L := 24.0
	draw_line(Vector2(8, 8), Vector2(8 + L, 8), bc, 2.5)
	draw_line(Vector2(8, 8), Vector2(8, 8 + L), bc, 2.5)
	draw_line(Vector2(w - 8, 8), Vector2(w - 8 - L, 8), bc, 2.5)
	draw_line(Vector2(w - 8, 8), Vector2(w - 8, 8 + L), bc, 2.5)
	draw_line(Vector2(8, h - 8), Vector2(8 + L, h - 8), bc, 2.5)
	draw_line(Vector2(8, h - 8), Vector2(8, h - 8 - L), bc, 2.5)
	draw_line(Vector2(w - 8, h - 8), Vector2(w - 8 - L, h - 8), bc, 2.5)
	draw_line(Vector2(w - 8, h - 8), Vector2(w - 8, h - 8 - L), bc, 2.5)

func _draw_frame_rect(inset: float, col: Color) -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var r := Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0)
	# only the outer border of the rect, as 4 thin lines
	draw_line(r.position, Vector2(r.end.x, r.position.y), col, 8.0)
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), col, 8.0)
	draw_line(r.position, Vector2(r.position.x, r.end.y), col, 8.0)
	draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), col, 8.0)

func _draw_hangar() -> void:
	# mid-run overlay: dim the paused game behind the menu
	if game.state == "hangar" and game.player != null:
		_draw_screen_frame()
		draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.82))
	match game.menu_mode:
		"shop":
			_draw_menu_shop()
		"load":
			_draw_menu_slots(true)
		"save":
			_draw_menu_slots(false)
		"loadout":
			_draw_menu_loadout()
		"weapons":
			_draw_menu_weapons()
		_:
			_draw_menu_main()

var _hangar_bg: Texture2D = null
var _hangar_bg_tried := false

func _draw_hangar_bg() -> void:
	# procedurally generated backdrop (tools/make_hangar_bg.py -> assets/nebulae/hangar.png);
	# loaded lazily so a missing file can never break the menu
	if not _hangar_bg_tried:
		_hangar_bg_tried = true
		var p := "res://assets/nebulae/hangar.png"
		if ResourceLoader.exists(p):
			_hangar_bg = load(p)
	if _hangar_bg:
		draw_texture(_hangar_bg, Vector2.ZERO)
	else:
		draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.01, 0.02, 0.06))
	# gentle dim so menu text stays readable
	draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.0, 0.0, 0.04, 0.35))

var _title_bg: Texture2D = null
var _title_bg_tried := false

func _draw_title_bg() -> void:
	# a dimmed nebula so the title screen doesn't reuse the hangar bay art
	if not _title_bg_tried:
		_title_bg_tried = true
		var p := "res://assets/nebulae/orion.png"
		if ResourceLoader.exists(p):
			_title_bg = load(p)
	if _title_bg:
		draw_texture(_title_bg, Vector2.ZERO, Color(1, 1, 1, 0.30))
	else:
		draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.01, 0.02, 0.06))
	draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.0, 0.0, 0.04, 0.45))

# --- title screen ----------------------------------------------------------------
# Pure entry point: start/restore a run, tune difficulty, or open the hangar.
# Ship management (equipment / weapons / upgrades / refund) lives in the hangar.
func _draw_title_screen() -> void:
	_draw_title_bg()
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	_draw_title(f, cx)
	_center(f, cx, 132.0, "A  retro  sacred-geometry  shooter", 16, Color(0.7, 0.75, 1.0))
	var opts: Array = game.title_options()
	var labels := {
		"new_game": ["NEW GAME", "start fresh  -  0 essence, 0 upgrades"],
		"load": ["LOAD GAME", "restore a saved run"],
		"hangar": ["HANGAR", "ship bay: equipment / weapons / upgrades"],
		"difficulty": ["DIFFICULTY", "cycle: easy / normal / hard"],
		"mode": ["MODE", "cycle: standard / hyper"],
		"overclock": ["OVERCLOCK", "hyper only: push the speed further"],
		"settings": ["SETTINGS", "graphics: bloom / nebulae / shake / particles / fps"],
	}
	_draw_option_rows(opts, labels, 232.0, 46.0)
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, 592.0, "W/S  select      SPACE  confirm", 18, c)
	if high_score > 0:
		_center(f, cx, 624.0, "HIGH SCORE  %d" % high_score, 15, Color(1.0, 0.85, 0.3))

# shared option-row renderer (title + hangar lists share the same look)
func _draw_option_rows(opts: Array, labels: Dictionary, y0: float, row_h: float) -> void:
	var f := ThemeDB.fallback_font
	var y := y0
	for i in opts.size():
		var opt: String = opts[i]
		var sel: bool = (i == game.menu_index)
		var confirm: bool = (game.confirm_opt == opt)
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			draw_rect(Rect2(170.0, y - 22.0, float(Game.WIDTH) - 340.0, row_h), band)
			_diamond(160.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
			_diamond(float(Game.WIDTH) - 160.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
		var lab: Array = labels[opt]
		var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
		if confirm:
			nc = Color(1.0, 0.6, 0.3)
		draw_string(f, Vector2(192.0, y - 4.0), lab[0], HORIZONTAL_ALIGNMENT_LEFT, 320, 19, nc)
		var desc: String = lab[1]
		if opt == "difficulty":
			desc = "current: %s" % Game.diff_name()
		elif opt == "mode":
			desc = "current: %s" % Game.mode_name()
		elif opt == "overclock":
			desc = ("ON" if Game.overclock else "OFF") + ("  \u00b7  hyper" if Game.mode == "hyper" else "  \u00b7  standard")
		elif opt == "settings":
			desc = "bloom %s  \u00b7  nebulae %s  \u00b7  shake %s  \u00b7  particles %s  \u00b7  %s  \u00b7  fullscreen %s" % [
				("on" if game.set_bloom else "off"),
				("on" if game.set_nebulae else "off"),
				("on" if game.set_shake else "off"),
				("on" if game.set_particles else "off"),
				("fps unlimited" if game.set_fps_cap == 0 else "%d fps cap" % game.set_fps_cap),
				("on" if game.fullscreen_on else "off")]
		elif opt == "refund":
			desc = "essence on hand: %d" % Meta.essence
		if confirm:
			desc = "PRESS AGAIN TO CONFIRM"
		draw_string(f, Vector2(192.0, y + 15.0), desc, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		y += row_h

func _draw_menu_main() -> void:
	# the ship bay: procedurally generated hangar interior with a docked ship
	_draw_hangar_bg()
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_draw_title(f, cx)
	_center(f, cx, 132.0, "HANGAR  -  ship systems and essence", 16, Color(0.7, 0.75, 1.0))
	var eg := Color(0.5, 0.85, 1.0)
	eg.a = 0.25
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, eg)
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, Color(0.85, 0.95, 1.0))
	var opts: Array = game.hangar_options()
	var labels := {
		"resume": ["RESUME RUN", "continue where you left off"],
		"save": ["SAVE GAME", "store this run in a slot"],
		"back": ["BACK", "return to the title screen"],
		"loadout": ["EQUIPMENT", "3 slots  -  cycle the mods on your ship"],
		"refund": ["REFUND ALL", "return spent essence to reallocate"],
		"weapons": ["WEAPONS", "select your blaster"],
		"upgrades": ["UPGRADES", "buy permanent upgrades"],
	}
	_draw_option_rows(opts, labels, 232.0, 46.0)
	var y := 232.0 + opts.size() * 46.0
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y + 18.0, "W/S  select      SPACE  confirm", 18, c)
	if game.state == "hangar" and not game.hangar_from_title:
		_center(f, cx, y + 44.0, "H / ESC  resume the run", 14, Color(0.6, 0.7, 0.85))
	elif game.hangar_from_title:
		_center(f, cx, y + 44.0, "H / ESC  back to the title", 14, Color(0.6, 0.7, 0.85))
	if high_score > 0:
		_center(f, cx, y + (70.0 if game.state == "hangar" else 44.0), "HIGH SCORE  %d" % high_score, 15, Color(1.0, 0.85, 0.3))

# --- equipment screen (moved out of the pause menu into the hangar) ------------
func _draw_menu_loadout() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	_draw_title(f, cx)
	_center(f, cx, 132.0, "EQUIPMENT  -  three slots wired into the ship", 16, Color(0.7, 0.75, 1.0))
	var p: Player = game.player
	var y := 250.0
	var slot_w := 260.0
	var total := 3.0 * slot_w + 2.0 * 26.0
	var x0 := cx - total / 2.0
	for i in 3:
		var sx := x0 + float(i) * (slot_w + 26.0)
		var sel: bool = i == game.equip_index
		var border := Color(0.3, 1.0, 1.0) if sel else Color(0.3, 0.4, 0.6)
		draw_rect(Rect2(sx, y, slot_w, 110), border)
		draw_rect(Rect2(sx + 3, y + 3, slot_w - 6, 104), Color(0.04, 0.07, 0.13, 0.96))
		_center(f, sx + slot_w / 2.0, y + 26.0, "SLOT %d" % (i + 1), 13, Color(0.5, 0.6, 0.75))
		var modid: String = p.loadout[i]
		var label: String = "EMPTY" if modid == "" else Game.MOD_NAME[modid]
		var lcol := Color(0.35, 0.45, 0.55) if modid == "" else Color(1, 1, 1)
		_center(f, sx + slot_w / 2.0, y + 58.0, label, 17, lcol)
		if modid != "":
			_center(f, sx + slot_w / 2.0, y + 86.0, Game.MOD_DESC[modid], 12, Color(0.7, 0.8, 0.9))
	y += 150.0
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y, "A / D  select slot      W / S  cycle mod", 18, c)
	y += 30.0
	_center(f, cx, y, "H / ESC  back", 15, Color(0.6, 0.7, 0.85))
	y += 34.0
	var unlocked := Game.unlocked_mods(p.level)
	if unlocked.is_empty():
		_center(f, cx, y, "Reach higher levels to unlock more mods.", 15, Color(0.5, 0.6, 0.7))
	else:
		var names := []
		for id in unlocked:
			names.append(Game.MOD_NAME[id])
		_center(f, cx, y, "Unlocked:  " + ", ".join(names), 15, Color(0.6, 0.8, 1.0))

func _draw_menu_shop() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_draw_title(f, cx)
	_center(f, cx, 132.0, "UPGRADES  -  permanent  (they grow with your level)", 16, Color(0.7, 0.75, 1.0))
	var eg := Color(0.5, 0.85, 1.0)
	eg.a = 0.25
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, eg)
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, Color(0.85, 0.95, 1.0))
	var list := Meta.UPGRADES
	var y := 224.0
	var row_h := 45.0
	for i in list.size():
		var u: Dictionary = list[i]
		var id: String = u["id"]
		var sel: bool = (i == game.shop_index)
		var rk := Meta.rank_of(id)
		var mx := Meta.max_of(id)
		var maxed := rk >= mx
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			draw_rect(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), band)
			_diamond(160.0, y, 6.0, Color(0.0, 1.0, 1.0))
			_diamond(float(Game.WIDTH) - 160.0, y, 6.0, Color(0.0, 1.0, 1.0))
		var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
		draw_string(f, Vector2(192.0, y - 2.0), u["name"], HORIZONTAL_ALIGNMENT_LEFT, 320, 18, nc)
		draw_string(f, Vector2(192.0, y + 16.0), u["desc"], HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		for k in mx:
			var filled := k < rk
			var pc := Color(0.2, 0.25, 0.35) if not filled else Color(0.4, 0.9, 1.0)
			_diamond(560.0 + k * 18.0, y - 2.0, 5.0, pc)
		var affordable := Meta.can_buy(id)
		var rc := Color(1.0, 0.85, 0.3) if affordable else (Color(0.5, 0.55, 0.65) if maxed else Color(0.9, 0.4, 0.4))
		var rtxt := "MAX" if maxed else ("BUY  %d" % Meta.cost_of(id))
		_right(f, 792.0, y - 2.0, rtxt, 16, rc)
		y += row_h
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y + 20.0, "W/S  select      D / ENTER  buy      H / ESC  back", 18, c)

func _draw_menu_slots(is_load: bool) -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_draw_title(f, cx)
	var heading := "LOAD GAME  -  restore a saved run" if is_load else "SAVE GAME  -  store this run in a slot"
	_center(f, cx, 132.0, heading, 16, Color(0.7, 0.75, 1.0))
	var y := 220.0
	var row_h := 56.0
	var n := Meta.SLOT_COUNT + 1  # 3 slots + autosave (both screens)
	for i in n:
		var sel: bool = (i == game.menu_index)
		var summary: Dictionary
		var label := ""
		if i < Meta.SLOT_COUNT:
			summary = Meta.slot_summary(i + 1)
			label = "SLOT %d" % (i + 1)
		else:
			summary = Meta.autosave_summary()
			label = "AUTOSAVE"
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			draw_rect(Rect2(170.0, y - 24.0, float(Game.WIDTH) - 340.0, row_h), band)
			_diamond(160.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
			_diamond(float(Game.WIDTH) - 160.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
		var confirm_load: bool = sel and is_load and game.confirm_opt == "load"
		var confirm_del: bool = sel and game.confirm_opt == "delete"
		if summary.get("empty", true):
			var ec := Color(0.5, 0.6, 0.7)
			draw_string(f, Vector2(192.0, y - 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, 320, 19, ec)
			var empty_detail := "(empty)"
			if confirm_del:
				empty_detail = "PRESS AGAIN TO DELETE"
			draw_string(f, Vector2(192.0, y + 16.0), empty_detail, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, ec)
		else:
			var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
			if confirm_load:
				nc = Color(1.0, 0.6, 0.3)
			elif confirm_del:
				nc = Color(1.0, 0.4, 0.4)
			draw_string(f, Vector2(192.0, y - 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, 320, 19, nc)
			var detail := "LV %d   SCORE %d   ESSENCE %d   -   %s" % [summary["level"], summary["score"], summary["essence"], _time_ago(summary["timestamp"])]
			if confirm_load:
				detail = "PRESS AGAIN TO CONFIRM LOAD"
			elif confirm_del:
				detail = "PRESS AGAIN TO DELETE"
			draw_string(f, Vector2(192.0, y + 16.0), detail, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		y += row_h
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	var action := "LOAD" if is_load else "SAVE"
	_center(f, cx, y + 18.0, "W/S  select      SPACE  %s      X  delete      H / ESC  back" % action, 18, c)

func _draw_game() -> void:
	var f := ThemeDB.fallback_font
	var p: Player = game.player
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var gold := Color(1.0, 0.84, 0.35)
	var cyan := Color(0.45, 0.92, 1.0)
	var lbl := Color(0.55, 0.85, 1.0)
	# --- top-left panel: score / multiplier / wave+region ---
	_gs(f, Vector2(12, 28), "SCORE:  %s" % _fmt(game.score), 22, Color(0.95, 0.97, 1.0), cyan)
	# multiplier chip: ramps cyan -> gold -> amber -> red as the chain escalates
	var mtxt := "x1"
	var mc := Color(0.55, 0.6, 0.7)
	if game.combo > 0:
		var mult: int = game.combo_mult()
		mtxt = "x%d" % mult
		mc = Color(0.5, 0.95, 1.0)
		if mult >= 5:
			mc = Color(1.0, 0.35, 0.25)
		elif mult >= 3:
			mc = Color(1.0, 0.6, 0.2)
		elif mult >= 2:
			mc = Color(1.0, 0.9, 0.3)
	draw_string(f, Vector2(12, 52), "MULTIPLIER:", HORIZONTAL_ALIGNMENT_LEFT, 200, 13, lbl)
	var pop: float = 1.0 + game.combo_pop * 0.4
	_gs(f, Vector2(106, 52), mtxt, int(15.0 * pop) + 1, mc, mc)
	if game.combo > 0:
		draw_string(f, Vector2(142, 51), "%d" % game.combo, HORIZONTAL_ALIGNMENT_LEFT, 120, 11, Color(0.75, 0.8, 0.95, 0.6))
		# chain window draining - tells you how long you have to land the next kill
		var frac := clampf(game.combo_timer / game.COMBO_WINDOW, 0.0, 1.0)
		draw_rect(Rect2(12.0, 58.0, 100.0, 2.0), Color(0.13, 0.18, 0.3, 0.8))
		draw_rect(Rect2(12.0, 58.0, 100.0 * frac, 2.0), Color(mc.r, mc.g, mc.b, 0.9))
	# wave + region name ("WAVE 42: METATRON'S BELT" treatment from the ref art)
	draw_string(f, Vector2(12, 78), "WAVE %d%s" % [game.level, _region_label()], HORIZONTAL_ALIGNMENT_LEFT, 330, 14, Color(0.85, 0.9, 1.0))
	# essence readout (lives under the panel)
	var ess := Color(0.45, 0.9, 1.0, 0.9)
	draw_string(f, Vector2(6, 104), "ESSENCE  %d" % game.run_essence, HORIZONTAL_ALIGNMENT_LEFT, 240, 14, ess)
	# --- top-right: hi-score + scan radar ---
	_gr(f, w - 16.0, 38.0, "HI-SCORE:  %s" % _fmt(high_score), 20, Color(0.95, 0.97, 1.0), cyan)
	_draw_radar(w - 70.0, 114.0, 58.0)
	_right(f, w - 16.0, 186.0, Game.mode_name() + ("  +OC" if Game.overclock else ""), 13, Game.mode_color())
	_right(f, w - 16.0, 204.0, Game.diff_name(), 13, Game.diff_color())
	# --- left column: active effect chips under the score panel ---
	var ey := 124.0
	if p.invincible > 0:
		draw_string(f, Vector2(12, ey), "INVINCIBLE  %ds" % int(ceil(float(p.invincible) / 60.0)), HORIZONTAL_ALIGNMENT_LEFT, 300, 14, Color(1.0, 0.6, 1.0))
		ey += 19.0
	if p.speed_boost > 0:
		draw_string(f, Vector2(12, ey), "SPEED  %ds" % int(ceil(float(p.speed_boost) / 60.0)), HORIZONTAL_ALIGNMENT_LEFT, 300, 14, Color(0.3, 1.0, 0.5))
	# --- bottom-left panel: shield / weapon / level / essence (compact slab) ---
	var py := h - 80.0
	draw_string(f, Vector2(16, py + 24), "SHIELD", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	for i in p.shield_max:
		var filled: bool = i < p.shield_hp
		var hc := Color(0.15, 0.4, 0.6) if not filled else Color(0.2, 0.8, 1.0)
		_hex(90.0 + i * 18.0, py + 19.0, 6.5, hc, filled)
	if p.shield_hp < p.shield_max:
		var rc := clampf(float(p.shield_recharge) / float(p.shield_recharge_max), 0.0, 1.0)
		_bar(54.0 + p.shield_max * 18.0 + 6.0, py + 13.0, 40.0, 9.0, rc, Color(0.3, 0.9, 0.6))
	draw_string(f, Vector2(16, py + 46), "WEAPON", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var wname := "DEFAULT BLASTER"
	if Meta.equipped_weapon != "" and Game.BOSS_WEAPONS.has(Meta.equipped_weapon):
		wname = str(Game.BOSS_WEAPONS[Meta.equipped_weapon]["name"]).to_upper()
	var maxed := p.weapon_level >= 3
	if maxed:
		wname += " [MAX]"
	var wcol := gold if maxed else Color(0.85, 0.9, 1.0)
	_gs(f, Vector2(86, py + 46), wname, 13, wcol, wcol)
	for i in 3:
		var wf: bool = i < p.weapon_level
		_pip(254.0 + i * 18.0, py + 41.0, 5.5, Color(0.2, 0.2, 0.3) if not wf else Color(1.0, 1.0, 0.0), wf)
	draw_string(f, Vector2(16, py + 68), "LV %d" % p.level, HORIZONTAL_ALIGNMENT_LEFT, 120, 15, gold)
	var xp_f := clampf(float(p.xp) / float(p.xp_to_next), 0.0, 1.0)
	_bar(74.0, py + 58.0, 140.0, 10.0, xp_f, cyan)
	draw_string(f, Vector2(222, py + 68), "%d/%d" % [p.xp, p.xp_to_next], HORIZONTAL_ALIGNMENT_LEFT, 110, 12, Color(0.7, 0.8, 1.0))
	# --- bottom-right panel: lives / chrono / stamina (compact slab) ---
	var qx := w - 232.0
	draw_string(f, Vector2(qx + 6, py + 24), "LIVES", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	for i in game.lives:
		_tri(qx + 72.0 + i * 20.0, py + 19.0, 7.0, Color(0.75, 0.95, 1.0))
	draw_string(f, Vector2(qx + 6, py + 46), "CHRONO", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var ch_f := clampf(float(p.chrono) / float(p.chrono_max), 0.0, 1.0)
	var chc := Color(0.35, 0.75, 1.0)
	if game.chrono_active:
		chc = chc.lerp(Color.WHITE, 0.4 + 0.2 * sin(float(Time.get_ticks_msec()) * 0.02))
	_bar(qx + 68.0, py + 37.0, 148.0, 9.0, ch_f, chc)
	if ch_f >= 0.999:
		var rg := gold
		rg.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
		_right(f, qx + 220.0, py + 46.0, "READY", 12, rg)
	draw_string(f, Vector2(qx + 6, py + 68), "STA", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var st_f := clampf(float(p.stamina) / float(p.stamina_max), 0.0, 1.0)
	var stc := Color(0.3, 1.0, 0.5) if st_f > 0.3 else Color(1.0, 0.6, 0.2)
	_bar(qx + 68.0, py + 59.0, 148.0, 9.0, st_f, stc)
	# hangar hint stays pinned near the right screen edge, independent of the block
	_right(f, w - 12.0, py + 90.0, "H  HANGAR", 12, Color(0.5, 0.75, 0.9))
	if game.state != "game":
		# continue/paused screens: dim the HUD so the overlay stays the focus
		draw_rect(Rect2(0, 0, w, h), Color(0.0, 0.0, 0.03, 0.35))
	# --- boss bar (top centre, gold treatment) ---
	if game.boss:
		var bf := clampf(float(game.boss.hp) / float(game.boss.max_hp), 0.0, 1.0)
		_gc(f, w / 2.0, 44.0, game.boss.boss_name, 18, Color(1.0, 0.55, 0.4), gold)
		var bcol := Color(1.0, 0.0, 1.0).lerp(Color(1, 1, 0), 1.0 - bf)
		_bar(w / 2.0 - 250.0, 54.0, 500.0, 6.0, bf, bcol)
		_diamond(w / 2.0 - 258.0, 57.0, 4.0, bcol)
		_diamond(w / 2.0 + 258.0, 57.0, 4.0, bcol)


func _draw_pause() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	draw_rect(Rect2(0, 0, w, Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.80))
	# the load/save slot picker shares the hangar's screen
	if game.menu_mode == "load":
		_draw_menu_slots(true)
		return
	if game.menu_mode == "save":
		_draw_menu_slots(false)
		return
	var cx := w / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	var y := 120.0
	_center(f, cx, y, "P A U S E D", 38, Color(0.9, 0.9, 1.0))
	y += 40.0
	var p: Player = game.player
	if p != null:
		_center(f, cx, y, "LV %d   \u00b7   SCORE %d   \u00b7   run autosaved" % [p.level, game.score], 15, Color(0.55, 0.7, 0.9))
	var labels := {
		"resume": ["RESUME", "back to the fight"],
		"save": ["SAVE GAME", "store this run in a slot"],
		"load": ["LOAD GAME", "restore a saved run  -  overwrites this one"],
		"new_game": ["NEW GAME", "abandon this run and start fresh"],
		"options": ["OPTIONS", "graphics: bloom / nebulae / shake / particles / fps"],
	}
	_draw_option_rows(game.pause_options(), labels, 288.0, 46.0)
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, 548.0, "W/S  select      SPACE  confirm      H  hangar (equipment)", 17, c)
	_center(f, cx, 576.0, "P / ESC  resume      F11  fullscreen", 14, Color(0.6, 0.7, 0.85))

# --- graphics settings overlay (opened from the hangar or pause with O) --------
func _draw_settings() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var cx := w / 2.0
	draw_rect(Rect2(0, 0, w, Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.9))
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_center(f, cx, 118.0, "S E T T I N G S", 38, title)
	_center(f, cx, 152.0, "graphics options  -  saved automatically", 15, Color(0.7, 0.75, 1.0))
	var rows := [
		["BLOOM", "neon glow post-processing"],
		["SCREEN SHAKE", "camera kick + roll on hits and explosions"],
		["PARTICLES", "sparks, engine trails and shockwave rings"],
		["NEBULA PHOTOS", "NASA deep-space imagery  -  parallax backdrop"],
		["FPS LIMIT", "cycle: off / 60 / 120 / 144"],
		["FULLSCREEN", "exclusive fullscreen  -  also toggled with F11"],
	]
	var y := 232.0
	var row_h := 72.0
	for i in rows.size():
		var sel: bool = i == game.settings_index
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			draw_rect(Rect2(215.0, y - 26.0, w - 430.0, row_h - 10.0), band)
			_diamond(203.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
			_diamond(w - 203.0, y - 4.0, 6.0, Color(0.0, 1.0, 1.0))
		var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
		draw_string(f, Vector2(245.0, y - 4.0), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, 340, 19, nc)
		draw_string(f, Vector2(245.0, y + 15.0), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, 340, 12, Color(0.6, 0.7, 0.85))
		# value: green = on/unlimited, dim grey = off, amber = an active fps cap
		var v: String = game.settings_value(i)
		var vcol := Color(0.45, 1.0, 0.65) if v == "ON" or v == "UNLIMITED" else (Color(0.55, 0.62, 0.75) if v == "OFF" else Color(1.0, 0.85, 0.35))
		_right(f, w - 245.0, y - 4.0, v, 19, vcol)
		y += row_h
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y + 12.0, "W/S  select      SPACE  toggle      H / ESC  back", 17, c)

func _draw_menu_weapons() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.3, 0.8, 1.0)
	title.a = pulse
	_center(f, cx, 96.0, "W E A P O N S", 40, title)
	_center(f, cx, 132.0, "select your blaster", 16, Color(0.7, 0.75, 1.0))
	
	var weapons: Array = [""]
	for wid in Meta.unlocked_weapons:
		weapons.append(wid)
	
	var y := 200.0
	for i in weapons.size():
		var wid: String = weapons[i]
		var sel: bool = (i == game.weapon_menu_index)
		var equipped: bool = (Meta.equipped_weapon == wid)
		
		var label: String = "DEFAULT BLASTER" if wid == "" else str(Game.BOSS_WEAPONS[wid]["name"])
		var desc: String = "standard spread fire" if wid == "" else str(Game.BOSS_WEAPONS[wid]["desc"])
		var col: Color = Color(1.0, 1.0, 0.392) if wid == "" else Game.BOSS_WEAPONS[wid]["color"]
		
		if sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			draw_rect(Rect2(170.0, y - 22.0, float(Game.WIDTH) - 340.0, 48.0), band)
			_diamond(160.0, y - 4.0, 6.0, col)
			_diamond(float(Game.WIDTH) - 160.0, y - 4.0, 6.0, col)
		
		var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
		var prefix := "\u25B6 " if equipped else ""
		draw_string(f, Vector2(192.0, y - 4.0), prefix + label, HORIZONTAL_ALIGNMENT_LEFT, 320, 19, nc)
		draw_string(f, Vector2(192.0, y + 15.0), desc, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		y += 48.0
	
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y + 18.0, "W/S  select      SPACE  equip", 18, c)
	_center(f, cx, y + 44.0, "H / ESC  back to hangar", 14, Color(0.6, 0.7, 0.85))

func _draw_gameover() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	draw_rect(Rect2(0, 0, Game.WIDTH, Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.55))
	var t := Color(1.0, 0.2, 0.3)
	t.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.004)
	_center(f, cx, 360.0, "S H I P   L O S T", 46, t)
	var mode_tag := Game.mode_name() + (" +OC" if Game.overclock else "")
	_center(f, cx, 420.0, "SCORE  %d   [%s \u00b7 %s]" % [game.score, Game.diff_name(), mode_tag], 24, Color.WHITE)
	var ec := Color(0.5, 0.85, 1.0)
	_center(f, cx, 452.0, "+%d ESSENCE" % game.last_essence_earned, 18, ec)
	_center(f, cx, 476.0, "TOTAL ESSENCE  %d" % Meta.essence, 14, Color(0.6, 0.7, 0.85))
	if new_record:
		var r := Color(1.0, 0.85, 0.0)
		r.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006)
		_center(f, cx, 460.0, "* NEW HIGH SCORE *", 20, r)
	_center(f, cx, 520.0, "PRESS  SPACE  TO  RETURN  TO  HANGAR", 20, Color(0.8, 0.8, 1.0))
	_center(f, cx, 548.0, "ENTER  for  instant  retry", 15, Color(0.6, 0.7, 0.85))
	_center(f, cx, 576.0, "run  autosaved  -  recover  it  from  LOAD  GAME", 13, Color(0.55, 0.65, 0.8))

func _draw_continue() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var cx := w * 0.5
	var dim := Color(0.0, 0.0, 0.05)
	dim.a = 0.72
	draw_rect(Rect2(0, 0, w, float(Game.HEIGHT)), dim)
	var panel := Color(0.02, 0.04, 0.10)
	panel.a = 0.85
	draw_rect(Rect2(cx - 260.0, 280.0, 520.0, 240.0), panel)
	var ec := Color(0.4, 0.9, 1.0)
	ec.a = 0.8
	draw_rect(Rect2(cx - 260.0, 280.0, 520.0, 240.0), ec, false, 2.0)
	_center(f, cx, 330.0, "CONTINUE?", 46, Color(1.0, 0.85, 0.3))
	_center(f, cx, 372.0, "OUT OF LIVES  -  %s  \u00b7  %s" % [Game.diff_name(), Game.mode_name()], 18, Color(0.8, 0.5, 0.5))
	_center(f, cx, 412.0, "CONTINUES LEFT   %d" % game.continues, 20, Color(0.6, 0.9, 1.0))
	_center(f, cx, 454.0, "SPACE    CONTINUE", 18, Color(0.9, 0.9, 1.0))
	_center(f, cx, 480.0, "ESC      GIVE UP", 16, Color(0.6, 0.6, 0.8))

func _draw_banner() -> void:
	if game.banner_t <= 0.0:
		return
	var dur: float = game.banner_dur
	var p := clampf(game.banner_t / dur, 0.0, 1.0)  # 1 at start -> 0 at end
	# fade in over first 15%, hold, fade out over last 30%
	var a := 1.0
	if p > 0.85:
		a = (1.0 - p) / 0.15
	elif p < 0.30:
		a = p / 0.30
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var cy := float(Game.HEIGHT) * 0.40
	var col: Color = game.banner_col
	# soft glow band behind
	var band := Color(0.0, 0.0, 0.05)
	band.a = a * 0.35
	draw_rect(Rect2(0.0, cy - 70.0, float(Game.WIDTH), 150.0), band)
	# main text (glow underlay + crisp)
	col.a = a * 0.4
	_center(f, cx, cy, game.banner_text, 52, col)
	col.a = a
	_center(f, cx, cy, game.banner_text, 52, col)
	# accent rules
	var lc := col
	lc.a = a * 0.7
	var lw := 130.0 * a
	draw_line(Vector2(cx - lw, cy + 22.0), Vector2(cx - 24.0, cy + 22.0), lc, 2.0)
	draw_line(Vector2(cx + 24.0, cy + 22.0), Vector2(cx + lw, cy + 22.0), lc, 2.0)
	_diamond(cx - lw, cy + 22.0, 4.0, lc)
	_diamond(cx + lw, cy + 22.0, 4.0, lc)
	# subtitle
	if game.banner_sub != "":
		var sc := Color(0.72, 0.82, 1.0)
		sc.a = a * 0.9
		_center(f, cx, cy + 52.0, game.banner_sub, 17, sc)

func _bar(x: float, y: float, w: float, h: float, frac: float, col: Color) -> void:
	# dark backing + glow + fill + bright diamond end-cap at the fill edge
	draw_rect(Rect2(x, y, w, h), Color(0, 0, 0, 0.55))
	var gl := col
	gl.a = 0.25
	draw_rect(Rect2(x - 2.0, y - 2.0, w + 4.0, h + 4.0), gl)
	var fw := w * clampf(frac, 0.0, 1.0)
	if fw > 0.5:
		draw_rect(Rect2(x, y, fw, h), col)
		if frac > 0.03 and frac < 0.98:
			_diamond(x + fw, y + h * 0.5, h * 0.6, Color(1.0, 1.0, 1.0))

func _pip(x: float, y: float, s: float, c: Color, filled: bool) -> void:
	# diamond pip: filled core when active, outline when empty
	var pts := PackedVector2Array([Vector2(x, y - s), Vector2(x + s, y), Vector2(x, y + s), Vector2(x - s, y)])
	if filled:
		draw_colored_polygon(pts, c)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	var gl := c
	gl.a = 0.3
	draw_polyline(closed, gl, 4.0)
	draw_polyline(closed, c, 1.5)

func _hex(x: float, y: float, s: float, c: Color, filled: bool) -> void:
	# hexagon pip: filled core when active, outline when empty
	var pts := PackedVector2Array()
	for i in 6:
		var ang := deg_to_rad(float(i) * 60.0 - 90.0)
		pts.append(Vector2(x, y) + Vector2.from_angle(ang) * s)
	if filled:
		draw_colored_polygon(pts, c)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	var gl := c
	gl.a = 0.3
	draw_polyline(closed, gl, 4.0)
	draw_polyline(closed, c, 1.5)

func _diamond(x: float, y: float, s: float, c: Color) -> void:
	var a := Vector2(x, y - s)
	var b := Vector2(x + s, y)
	var cc := Vector2(x, y + s)
	var d := Vector2(x - s, y)
	draw_line(a, b, c, 1.5)
	draw_line(b, cc, c, 1.5)
	draw_line(cc, d, c, 1.5)
	draw_line(d, a, c, 1.5)

# ---------------------------------------------------------------------------
# G4 HUD helpers (ref-art pass): bracketed panels, glow text, comma numbers,
# life triangles, title emblem, and the circular scan radar.
# ---------------------------------------------------------------------------

var _bg: Node = null  # cached background node (for the wave/region label)

func _fmt(n: int) -> String:
	# comma-grouped number: 1482900 -> "1,482,900" (ref-art score treatment)
	var s := str(absi(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out

func _gs(f: Font, pos: Vector2, text: String, size: int, col: Color, halo: Color) -> void:
	# crisp text over a soft 4-way offset halo. NB: do NOT bump the halo's font
	# size - a larger underlay spreads past the crisp pass and reads as
	# duplicate characters (the old "[MAX]AX" / "4,0000" ghosting).
	var hg := halo
	hg.a = 0.16
	for d in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
		draw_string(f, pos + d, text, HORIZONTAL_ALIGNMENT_LEFT, 600, size, hg)
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, 600, size, col)

func _gr(f: Font, rx: float, y: float, text: String, size: int, col: Color, halo: Color) -> void:
	var sw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_gs(f, Vector2(rx - sw, y), text, size, col, halo)

func _gc(f: Font, cx: float, y: float, text: String, size: int, col: Color, halo: Color) -> void:
	var sw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_gs(f, Vector2(cx - sw / 2.0, y), text, size, col, halo)

func _tri(x: float, y: float, s: float, c: Color) -> void:
	# upward triangle (life pip — ref art uses triangles, not diamonds)
	var pts := PackedVector2Array([Vector2(x, y - s), Vector2(x - s * 0.9, y + s * 0.7), Vector2(x + s * 0.9, y + s * 0.7)])
	draw_polygon(pts, PackedColorArray([c]))

func _emblem(cx: float, cy: float, s: float, col: Color) -> void:
	# nested diamond sigil with axes — sits behind the menu title (ref art)
	for k in [1.0, 0.5]:
		var d := PackedVector2Array([
			Vector2(cx, cy - s * k), Vector2(cx + s * 0.78 * k, cy),
			Vector2(cx, cy + s * k), Vector2(cx - s * 0.78 * k, cy),
			Vector2(cx, cy - s * k)])
		draw_polyline(d, col, 1.5)
	draw_line(Vector2(cx, cy - s), Vector2(cx, cy + s), col, 1.0)
	draw_line(Vector2(cx - s * 0.78, cy), Vector2(cx + s * 0.78, cy), col, 1.0)

func _draw_title(f: Font, cx: float) -> void:
	# shared menu title: gold spaced capitals + halo + diamond emblem behind
	var gold := Color(1.0, 0.84, 0.35)
	var t := "S A C R E D   G E O M E T R Y"
	_emblem(cx, 82.0, 46.0, Color(gold.r, gold.g, gold.b, 0.35))
	var halo := gold
	halo.a = 0.25 + 0.1 * sin(Time.get_ticks_msec() * 0.003)
	_center(f, cx, 96.0, t, 43, halo)
	_center(f, cx, 96.0, t, 40, gold)

func _region_label() -> String:
	# ": REGION NAME" suffix for the wave line; empty string if unavailable
	if _bg == null or not is_instance_valid(_bg):
		_bg = _find_script(game, "background.gd")
	if _bg != null and _bg.has_method("region_name"):
		return ": " + str(_bg.region_name())
	return ""

func _find_script(n: Node, sname: String) -> Node:
	var sc: Script = n.get_script()
	if sc != null and String(sc.resource_path).ends_with(sname):
		return n
	for c in n.get_children():
		var r := _find_script(c, sname)
		if r != null:
			return r
	return null

func _draw_radar(cx: float, cy: float, r: float) -> void:
	# circular scan radar (ref art): player-centred, 1000-unit scan radius,
	# rotating sweep with fading trail, gold enemy blips, ringed boss blip
	var cyan := Color(0.45, 0.92, 1.0)
	var c := Vector2(cx, cy)
	draw_circle(c, r, Color(0.0, 0.03, 0.08, 0.35))
	draw_arc(c, r, 0.0, TAU, 64, Color(cyan.r, cyan.g, cyan.b, 0.55), 1.5)
	draw_arc(c, r * 0.66, 0.0, TAU, 48, Color(cyan.r, cyan.g, cyan.b, 0.3), 1.0)
	draw_arc(c, r * 0.33, 0.0, TAU, 32, Color(cyan.r, cyan.g, cyan.b, 0.3), 1.0)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(cyan.r, cyan.g, cyan.b, 0.22), 1.0)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(cyan.r, cyan.g, cyan.b, 0.22), 1.0)
	for i in 8:
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
		draw_line(c + dir * (r - 4.0), c + dir * r, Color(cyan.r, cyan.g, cyan.b, 0.6), 1.5)
	# sweep wedge + leading line
	var sa := fposmod(Time.get_ticks_msec() * 0.0018, TAU) - PI / 2.0
	var trail := 0.9
	for i in 12:
		var a0 := sa - float(i) * (trail / 12.0)
		var al := 0.32 * (1.0 - float(i) / 12.0)
		draw_arc(c, r - 2.0, a0 - trail / 12.0 - 0.01, a0 + 0.01, 4, Color(cyan.r, cyan.g, cyan.b, al), 3.0)
	draw_line(c, c + Vector2.RIGHT.rotated(sa) * (r - 2.0), Color(cyan.r, cyan.g, cyan.b, 0.9), 2.0)
	# blips
	var p: Player = game.player
	if p != null and is_instance_valid(p):
		var sc := (r * 0.9) / 1000.0
		for e in game.enemies:
			if not is_instance_valid(e):
				continue
			var off: Vector2 = e.position - p.position
			var bl := off.length()
			if bl > 1000.0:
				continue
			var bp: Vector2 = c + off * sc
			# brighter + slightly larger blips up close
			var near := clampf(1.0 - bl / 1000.0, 0.0, 1.0)
			var bs := 1.5 + near * 1.5
			draw_rect(Rect2(bp - Vector2(bs, bs), Vector2(bs * 2.0, bs * 2.0)), Color(1.0, 0.8, 0.3, 0.55 + near * 0.45))
		if game.boss != null and is_instance_valid(game.boss):
			var bp: Vector2 = c + (game.boss.position - p.position).limit_length(1000.0) * sc
			draw_arc(bp, 6.0, 0.0, TAU, 16, Color(1.0, 0.45, 0.3, 0.9), 1.5)
			_diamond(bp.x, bp.y, 3.5, Color(1.0, 0.5, 0.35))
		# player marker: fixed up-triangle at the centre
		var pts := PackedVector2Array([c + Vector2(0, -6), c + Vector2(-4.5, 4.5), c + Vector2(4.5, 4.5)])
		draw_polygon(pts, PackedColorArray([Color(cyan.r, cyan.g, cyan.b, 0.95)]))

func save_high_score() -> void:
	var f := FileAccess.open("user://highscore.save", FileAccess.WRITE)
	if f:
		f.store_32(high_score)
		f.close()

func load_high_score() -> void:
	if FileAccess.file_exists("user://highscore.save"):
		var f := FileAccess.open("user://highscore.save", FileAccess.READ)
		if f:
			high_score = f.get_32()
			f.close()
