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
			_draw_hangar()
		"hangar":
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
	if game.state == "hangar":
		draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.82))
	match game.menu_mode:
		"shop":
			_draw_menu_shop()
		"load":
			_draw_menu_slots(true)
		"save":
			_draw_menu_slots(false)
		"weapons":
			_draw_menu_weapons()
		_:
			_draw_menu_main()

func _draw_menu_main() -> void:
	# title screen: dim the nebula photos behind the menu rows so text stays
	# readable (mid-run hangar gets its full dim in _draw_hangar)
	if game.state == "menu":
		draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.0, 0.0, 0.04, 0.45))
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_center(f, cx, 96.0, "S A C R E D   G E O M E T R Y", 40, title)
	_center(f, cx, 132.0, "HANGAR  -  manage your ship, your run, your essence", 16, Color(0.7, 0.75, 1.0))
	var eg := Color(0.5, 0.85, 1.0)
	eg.a = 0.25
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, eg)
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, Color(0.85, 0.95, 1.0))
	var opts: Array = game.hangar_options()
	var y := 232.0
	var row_h := 42.0  # 11 options must fit above the footer hints (game is 800 tall)
	var labels := {
		"resume": ["RESUME RUN", "continue where you left off"],
		"save": ["SAVE GAME", "store this run in a slot"],
		"new_game": ["NEW GAME", "start fresh  -  0 essence, 0 upgrades"],
		"load": ["LOAD GAME", "restore a saved run"],
		"refund": ["REFUND ALL", "return spent essence to reallocate"],
		"difficulty": ["DIFFICULTY", "cycle: easy / normal / hard"],
		"mode": ["MODE", "cycle: standard / hyper"],
		"overclock": ["OVERCLOCK", "hyper only: push the speed further"],
		"weapons": ["WEAPONS", "select your blaster"],
		"upgrades": ["UPGRADES", "buy permanent upgrades"],
		"settings": ["SETTINGS", "graphics: bloom / nebulae / shake / particles / fps"],
	}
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
		if confirm:
			desc = "PRESS AGAIN TO CONFIRM"
		draw_string(f, Vector2(192.0, y + 15.0), desc, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		y += row_h
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y + 18.0, "W/S  select      SPACE  confirm", 18, c)
	if game.state == "hangar":
		_center(f, cx, y + 44.0, "H / ESC  resume the run", 14, Color(0.6, 0.7, 0.85))
	if high_score > 0:
		_center(f, cx, y + (70.0 if game.state == "hangar" else 44.0), "HIGH SCORE  %d" % high_score, 15, Color(1.0, 0.85, 0.3))

func _draw_menu_shop() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_center(f, cx, 96.0, "S A C R E D   G E O M E T R Y", 40, title)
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
	_center(f, cx, 96.0, "S A C R E D   G E O M E T R Y", 40, title)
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
	# score (soft glow underlay) + wave
	var sg := Color(0.4, 0.9, 1.0)
	sg.a = 0.22
	draw_string(f, Vector2(20, 32), "SCORE  %d" % game.score, HORIZONTAL_ALIGNMENT_LEFT, 300, 20, sg)
	draw_string(f, Vector2(20, 32), "SCORE  %d" % game.score, HORIZONTAL_ALIGNMENT_LEFT, 300, 20, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(20, 56), "WAVE  %d" % game.level, HORIZONTAL_ALIGNMENT_LEFT, 300, 15, Color(0.6, 0.7, 1.0))
	# --- combo / kill-streak: multiplier chip + depleting chain-window bar ---
	if game.combo > 0:
		var mult: int = game.combo_mult()
		# ramp: cyan base -> gold -> amber -> hot red as the chain escalates
		var cc := Color(0.5, 0.95, 1.0)
		if mult >= 5:
			cc = Color(1.0, 0.35, 0.25)
		elif mult >= 3:
			cc = Color(1.0, 0.6, 0.2)
		elif mult >= 2:
			cc = Color(1.0, 0.9, 0.3)
		# the chip swells briefly on each kill so a gained kill reads instantly
		var pop: float = 1.0 + game.combo_pop * 0.4
		var chip := "%dx" % mult
		var sw := f.get_string_size("SCORE  %d" % game.score, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var mx := 20.0 + sw + 14.0
		var cg := cc
		cg.a = 0.25
		draw_string(f, Vector2(mx, 32), chip, HORIZONTAL_ALIGNMENT_LEFT, 200, int(15.0 * pop) + 3, cg)
		draw_string(f, Vector2(mx, 32), chip, HORIZONTAL_ALIGNMENT_LEFT, 200, int(15.0 * pop), cc)
		# raw kill count, quieter, tucked just after the multiplier
		draw_string(f, Vector2(mx + 30.0, 31), "%d" % game.combo, HORIZONTAL_ALIGNMENT_LEFT, 120, 12, Color(0.75, 0.8, 0.95, 0.65))
		# chain window draining - tells you how long you have to land the next kill
		var bw := 90.0
		var frac := clampf(game.combo_timer / game.COMBO_WINDOW, 0.0, 1.0)
		draw_rect(Rect2(20.0, 39.0, bw, 2.0), Color(0.13, 0.18, 0.3, 0.8))
		draw_rect(Rect2(20.0, 39.0, bw * frac, 2.0), Color(cc.r, cc.g, cc.b, 0.9))
	# run essence (banked as you collect shards)
	var er := Color(0.45, 0.9, 1.0)
	er.a = 0.85
	draw_string(f, Vector2(20, 80), "ESSENCE  %d" % game.run_essence, HORIZONTAL_ALIGNMENT_LEFT, 200, 14, er)
	_right(f, w - 20.0, 32.0, "HIGH  %d" % high_score, 17, Color(0.8, 0.8, 1.0))
	_right(f, w - 20.0, 58.0, "H  HANGAR", 13, Color(0.5, 0.75, 0.9))
	_right(f, w - 20.0, 80.0, Game.diff_name(), 14, Game.diff_color())
	var mode_label := Game.mode_name() + ("  +OC" if Game.overclock else "")
	_right(f, w - 20.0, 102.0, mode_label, 14, Game.mode_color())
	# small diamond anchoring the cluster (sacred-geometry framing)
	_diamond(14.0, 26.0, 5.0, Color(0.4, 0.9, 1.0))
	var y := 96.0
	# level + xp (glowing bar with a diamond end-cap)
	draw_string(f, Vector2(20, y), "LV %d" % p.level, HORIZONTAL_ALIGNMENT_LEFT, 200, 19, Color(1.0, 0.85, 0.3))
	var xp_f := clampf(float(p.xp) / float(p.xp_to_next), 0.0, 1.0)
	_bar(80.0, y - 14.0, 130.0, 12.0, xp_f, Color(0.4, 0.9, 1.0))
	draw_string(f, Vector2(216, y), "%d/%d" % [p.xp, p.xp_to_next], HORIZONTAL_ALIGNMENT_LEFT, 200, 13, Color(0.7, 0.8, 1.0))
	y += 30.0
	# weapon pips (diamonds)
	draw_string(f, Vector2(20, y), "WPN", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color(0.7, 0.8, 1.0))
	for i in 3:
		var filled := i < p.weapon_level
		var c := Color(0.2, 0.2, 0.3) if not filled else Color(1.0, 1.0, 0.0)
		_pip(80.0 + i * 22.0, y - 7.0, 7.0, c, filled)
	y += 28.0
	# shield pips (hexagons) + recharge bar
	draw_string(f, Vector2(20, y), "SHD", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color(0.7, 0.8, 1.0))
	for i in p.shield_max:
		var filled: bool = i < p.shield_hp
		var c := Color(0.15, 0.4, 0.6) if not filled else Color(0.2, 0.8, 1.0)
		_hex(79.0 + i * 20.0, y - 7.0, 7.0, c, filled)
	if p.shield_hp < p.shield_max:
		var rc := clampf(float(p.shield_recharge) / float(p.shield_recharge_max), 0.0, 1.0)
		var bx: float = 72.0 + p.shield_max * 20.0 + 10.0
		_bar(bx, y - 12.0, 44.0, 10.0, rc, Color(0.3, 0.9, 0.6))
	y += 28.0
	# lives (diamonds) — top-level health; losing them all opens the continue screen
	draw_string(f, Vector2(20, y), "LIVES", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color(0.7, 0.8, 1.0))
	for i in game.lives:
		_diamond(80.0 + i * 20.0, y - 7.0, 7.0, Color(1.0, 0.3, 0.5))
	y += 28.0
	# stamina (glowing bar)
	draw_string(f, Vector2(20, y), "STA", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color(0.7, 0.8, 1.0))
	var st_f := clampf(float(p.stamina) / float(p.stamina_max), 0.0, 1.0)
	var stc := Color(0.3, 1.0, 0.5) if st_f > 0.3 else Color(1.0, 0.6, 0.2)
	_bar(72.0, y - 12.0, 130.0, 10.0, st_f, stc)
	y += 28.0
	# chrono (time dilation) — hold F; the bar glows while slow-mo is active
	draw_string(f, Vector2(20, y), "CHRONO", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color(0.7, 0.8, 1.0))
	var ch_f := clampf(float(p.chrono) / float(p.chrono_max), 0.0, 1.0)
	var chc := Color(0.35, 0.75, 1.0)
	if game.chrono_active:
		chc = chc.lerp(Color.WHITE, 0.4 + 0.2 * sin(float(Time.get_ticks_msec()) * 0.02))
	_bar(72.0, y - 12.0, 130.0, 10.0, ch_f, chc)
	if ch_f > 0.02:
		_diamond(72.0 + 130.0 * ch_f, y - 7.0, 4.0, chc)
	# active effects
	var ey := y + 28.0
	if p.invincible > 0:
		draw_string(f, Vector2(20, ey), "INVINCIBLE  %ds" % int(ceil(float(p.invincible) / 60.0)), HORIZONTAL_ALIGNMENT_LEFT, 300, 15, Color(1.0, 0.6, 1.0))
		ey += 20.0
	if p.speed_boost > 0:
		draw_string(f, Vector2(20, ey), "SPEED  %ds" % int(ceil(float(p.speed_boost) / 60.0)), HORIZONTAL_ALIGNMENT_LEFT, 300, 15, Color(0.3, 1.0, 0.5))
	# boss bar
	if game.boss:
		var bf := clampf(float(game.boss.hp) / float(game.boss.max_hp), 0.0, 1.0)
		_center(f, w / 2.0, 40.0, game.boss.boss_name, 18, Color(1.0, 0.4, 0.4))
		var bc := Color(1.0, 0.0, 1.0).lerp(Color(1, 1, 0), 1.0 - bf)
		_bar(180.0, 50.0, w - 360.0, 12.0, bf, bc)
		_diamond(172.0, 56.0, 5.0, bc)
		_diamond(w - 172.0, 56.0, 5.0, bc)

func _draw_pause() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	draw_rect(Rect2(0, 0, w, Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.74))
	var cx := w / 2.0
	var p: Player = game.player
	var y := 150.0
	_center(f, cx, y, "PAUSED", 38, Color(0.9, 0.9, 1.0))
	y += 44.0
	_center(f, cx, y, "E Q U I P M E N T", 20, Color(0.5, 0.8, 1.0))
	y += 56.0
	var slot_w := 210.0
	var total := 3.0 * slot_w + 2.0 * 22.0
	var x0 := cx - total / 2.0
	for i in 3:
		var sx := x0 + float(i) * (slot_w + 22.0)
		var sel: bool = i == game.equip_index
		var border := Color(0.3, 1.0, 1.0) if sel else Color(0.3, 0.4, 0.6)
		draw_rect(Rect2(sx, y, slot_w, 74), border)
		draw_rect(Rect2(sx + 3, y + 3, slot_w - 6, 68), Color(0.04, 0.07, 0.13, 0.96))
		var modid: String = p.loadout[i]
		var label: String = "EMPTY" if modid == "" else Game.MOD_NAME[modid]
		var lcol := Color(0.35, 0.45, 0.55) if modid == "" else Color(1, 1, 1)
		_center(f, sx + slot_w / 2.0, y + 30.0, label, 18, lcol)
		if modid != "":
			_center(f, sx + slot_w / 2.0, y + 54.0, Game.MOD_DESC[modid], 12, Color(0.7, 0.8, 0.9))
	y += 110.0
	_center(f, cx, y, "A/D  select slot      W/S  cycle mod      O  options      P / ESC  resume      F11  fullscreen", 16, Color(0.6, 0.7, 0.8))
	y += 34.0
	var unlocked := Game.unlocked_mods(p.level)
	if unlocked.is_empty():
		_center(f, cx, y, "Reach higher levels to unlock more mods.", 15, Color(0.5, 0.6, 0.7))
	else:
		var names := []
		for id in unlocked:
			names.append(Game.MOD_NAME[id])
		_center(f, cx, y, "Unlocked:  " + ", ".join(names), 15, Color(0.6, 0.8, 1.0))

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
