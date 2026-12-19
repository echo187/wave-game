class_name Hud
extends Node2D

var game
var high_score := 0  # best ever saved (save slots + autosave), never persisted on its own
var new_record := false
var vignette_tex: ImageTexture
var damage_vignette_tex: ImageTexture   # #29: red edge pulse after damage
var scan_tex: ImageTexture
var bt_mat: ShaderMaterial
var bt_time := 0.0

# Matrix / Max Payne bullet-time: cold desaturated grade, radial smear, speed lines
# and scanlines. All driven by game.chrono_blend (0..1) so it fades in/out smoothly.
const BT_SPEED_LINES := 96
const BT_GRAIN := 220

# --- R6: hit-region registry ----------------------------------------------------
# Every menu screen registers invisible clickable rects while it draws (HUD-local
# coords, 0..Game.WIDTH x 0..Game.HEIGHT). main.gd hit-tests window mouse
# positions against these (converted with to_local) so a click runs the same
# handler the keyboard would. Last registration wins, so the CONTROLS page drawn
# over the settings list naturally takes priority.
var _hot: Array[Dictionary] = []
var _hov_ctx := ""           # edge-trigger memory for hover-select
var _hov_index := -999

func _hot_add(rect: Rect2, data: Dictionary) -> void:
	_hot.append({"rect": rect, "data": data})

# Hit-test a HUD-local point; returns the topmost entry's data (or {}).
func hot_at(pos: Vector2) -> Dictionary:
	for i in range(_hot.size() - 1, -1, -1):
		var e: Dictionary = _hot[i]
		if (e["rect"] as Rect2).has_point(pos):
			return e["data"]
	return {}

# Row index under the mouse (-1 = none) - exposed for wheel targeting.
func hovered_row() -> int:
	return int(hot_at(to_local(game.mouse_screen)).get("index", -1))

func _menu_state() -> bool:
	return game.state in ["menu", "hangar", "paused", "settings", "gameover", "continue", "levelup"]

# Hover-select: move the keyboard selection onto the row under the cursor.
# Edge-triggered (fires only when the hovered row/context CHANGES) so a parked
# cursor never fights W/S; a context change (title->hangar, pause->slot tree)
# re-syncs. Capture mode owns the mouse: hovering must not move the row being
# rebound. Silent - no sound on hover.
func _hover_apply() -> void:
	if not _menu_state() or not game.mouse_seen:
		_hov_ctx = ""
		_hov_index = -999
		return
	if game.state == "settings" and game.ctrl_capture:
		return
	var d := hot_at(to_local(game.mouse_screen))
	var list := str(d.get("list", ""))
	var idx := int(d.get("index", -1))
	if list == "":
		_hov_ctx = ""
		_hov_index = -999
		return
	var ctx := "%s:%s" % [game.state, game.menu_mode]
	if game.state == "settings" and game.ctrl_page:
		ctx += ":ctrl"
	if ctx == _hov_ctx and idx == _hov_index:
		return
	_hov_ctx = ctx
	_hov_index = idx
	match list:
		"main", "pause":
			game.menu_index = idx
		"shop":
			game.shop_index = idx
		"slots":
			game.tree_index = idx
		"settings":
			game.settings_index = idx
		"controls":
			game.ctrl_index = idx
		"weapons":
			game.weapon_menu_index = idx
		"equip":
			game.equip_index = idx
		"levelup":
			game.levelup_index = idx
	game.confirm_opt = ""

func _ready() -> void:
	load_high_score()
	# R3: the old user://highscore.save is a legacy artifact (unvalidated 4-byte
	# store_32) that carried a false score which never existed. The high score is
	# now derived from save slots + autosave; silently discard the legacy file.
	if FileAccess.file_exists("user://highscore.save"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://highscore.save"))
	_make_vignette()
	_make_scanlines()
	_make_bullet_time()

func _make_vignette() -> void:
	# radial gradient: clear center, dark edges (depth + focus). Small image, scaled up.
	var w := 160
	var h := 128
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var img_dmg := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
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
			img_dmg.set_pixel(x, y, Color(1.0, 0.12, 0.08, v * 0.72))
	vignette_tex = ImageTexture.create_from_image(img)
	damage_vignette_tex = ImageTexture.create_from_image(img_dmg)

func _process(delta: float) -> void:
	bt_time += delta
	# S10: level-up sigil pulse counts up from 0 while active, then retires
	if level_fx_t >= 0.0:
		level_fx_t += delta
		if level_fx_t > LEVEL_FX_DUR:
			level_fx_t = -1.0
	queue_redraw()

# S10: level-completion transition overlay - fired by main.on_level_up
var level_fx_t := -1.0   # <0 idle; >=0 counts up through LEVEL_FX_DUR
const LEVEL_FX_DUR := 0.9

func level_pulse() -> void:
	level_fx_t = 0.0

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
	_hot.clear()   # R6: hit regions are re-registered every frame below
	match game.state:
		"menu":
			# the title's LOAD/SAVE opens the same slot tree the hangar uses;
			# without this the menu list stayed on screen and the tree never drew
			if game.menu_mode == "load" or game.menu_mode == "save":
				_draw_title_bg()
				_draw_menu_slots(game.menu_mode == "load")
			elif game.menu_mode == "record":
				# B8: the RECORD screen hangs off the title's menu_mode dispatch
				_draw_record()
			elif game.menu_mode == "hints":
				# #37: re-read screen for the one-time hint cards
				_draw_title_bg()
				_draw_hints()
			elif game.menu_mode == "challenge":
				# #24: toggle custom challenge rules
				_draw_title_bg()
				_draw_challenge()
			else:
				_draw_title_screen()
		"hangar":
			# live run behind the bay (dimmed); from the title there is no run
			if hangar_shows_game(game.player != null, bool(game.hangar_from_title)):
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
		"levelup":
			_draw_game()
			_draw_levelup_card()
	# mouse crosshair: the OS cursor is hidden during gameplay, so draw our own
	if game.state == "game" and game.mouse_seen and not game.minimal_hud:
		_draw_crosshair()
	# R6: menu cursor - same motif, drawn whenever a menu screen hides the OS cursor
	if _menu_state() and game.mouse_seen:
		_draw_menu_cursor()
	# bullet-time overlay: scanlines + speed lines + cool grade vignette
	_draw_bullet_time()
	# vignette over gameplay + hud, under the banner
	if vignette_tex:
		draw_texture_rect(vignette_tex, Rect2(0, 0, float(Game.WIDTH), float(Game.HEIGHT)), false)
	# #29: red damage vignette pulse (after the dark vignette, under banners)
	if damage_vignette_tex and game.damage_vignette > 0.001:
		var dva := clampf(game.damage_vignette, 0.0, 1.0)
		draw_texture_rect(damage_vignette_tex, Rect2(0, 0, float(Game.WIDTH), float(Game.HEIGHT)), false, Color(1.0, 1.0, 1.0, dva))
	# Wormhole transition sits UNDER the banner/toast/card so the wave
	# banner reads over the blackout phase (2026-12-14 rework).
	if game.warp_t > 0.0:
		_draw_warp(ThemeDB.fallback_font)
	# banner always on top
	_draw_banner()
	# small autosave toast: top of screen, fades out, never a giant banner.
	if game.toast_t > 0.0:
		var tf := ThemeDB.fallback_font
		var tc: Color = game.toast_col
		tc.a = clampf(game.toast_t / 0.5, 0.0, 1.0)  # fade over the last 0.5s
		_center(tf, float(Game.WIDTH) / 2.0, toast_y(), game.toast_text, 13, tc)
	# one-time tutorial card: over everything
	if game.tut_show != "":
		_draw_tut_card(ThemeDB.fallback_font)
	# R6: hover-select runs last, against the rects registered this frame
	_hover_apply()

# D2 F12: toast baseline. Gameplay keeps it BELOW the run track (ends ~y46) and
# any boss bars (60 / 86) so it never covers them: 66 no boss, 82 one boss,
# 104 duo. Menu screens (title, hangar, shop, hull picker) draw the big logo
# at the top centre, so the toast sits in the clear strip ABOVE the logo (34).
func toast_y() -> float:
	if game.state == "menu" or game.state == "hangar":
		return 34.0
	var ty := 66.0
	if game.boss != null:
		ty = 82.0
	if game.boss2 != null:
		ty = 104.0
	return ty

# --- wormhole transition + tutorial card (2026-12-14) --------------------------------
func _draw_warp(f: Font) -> void:
	# Boss kill -> wormhole, in three acts (game.WARP_DUR seconds total):
	#   act 1 (0-42%): a black hole opens at the centre and SWALLOWS the level -
	#     disk grows with a burning rim while star streaks spiral inward.
	#   act 2 (42-60%): full blackout; the wave banner fires on top (main.gd),
	#     faint accretion arcs and drifting stars keep the dark alive.
	#   act 3 (60-100%): the iris opens - black annulus shrinks off-screen, rim
	#     glow + outward streaks reveal the NEW level underneath (sim already on).
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var c := Vector2(w / 2.0, h / 2.0)
	var cover: float = Vector2(w, h).length() * 0.62 + 60.0   # radius that fully covers the screen
	var prog: float = 1.0 - game.warp_t / float(game.WARP_DUR)   # 0 -> 1 over the transition
	var t := Time.get_ticks_msec() / 1000.0
	if prog < 0.42:
		# --- act 1: the hole opens ---
		var p := prog / 0.42
		var rr := cover * p * p   # ease-in swell: slow then ravenous
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.02, 0.4 * p))
		for i in 64:
			var sa := TAU * i / 64.0 + 0.37 * float(i)
			var ph := fposmod(p * 1.6 + float(i) * 0.0617, 1.0)
			var r0 := cover * (1.15 - 0.95 * ph)
			var r1 := r0 + 26.0 + 150.0 * ph
			var a0 := sa + ph * 2.4      # streaks wind as they fall in
			var a1 := sa + (ph + 0.09) * 2.4
			draw_line(c + Vector2.from_angle(a0) * r0, c + Vector2.from_angle(a1) * r1,
					Color(0.55, 0.8, 1.0, 0.5 * (1.0 - ph) * clampf(p * 3.0, 0.0, 1.0)), 2.0)
		draw_circle(c, rr, Color(0.0, 0.0, 0.03, 0.97))
		for k in 3:
			var rot := t * (1.2 + 0.5 * k) * (1.0 if k % 2 == 0 else -1.0)
			draw_arc(c, rr + 4.0 + 6.0 * k, rot, rot + PI * 1.2, 48,
					Color(0.4, 0.75, 1.0, (0.5 - 0.13 * k) * clampf(p * 2.0, 0.0, 1.0)), 3.0 - 0.7 * k)
		draw_arc(c, rr, 0.0, TAU, 96, Color(0.65, 0.9, 1.0, 0.85 * clampf(p * 2.0, 0.0, 1.0)), 2.0)
	elif prog < 0.60:
		# --- act 2: blackout inside the hole ---
		var q := (prog - 0.42) / 0.18
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.02))
		for k in 4:
			var rot := -t * (0.9 + 0.3 * k)
			draw_arc(c, cover * (0.25 + 0.17 * k), rot, rot + PI * 0.9, 40,
					Color(0.3, 0.55, 0.9, 0.22 * clampf(q * 3.0, 0.0, 1.0)), 2.0)
		for i in 42:
			var sa := TAU * fposmod(float(i) * 0.618 + 0.11, 1.0)
			var sr := cover * (0.15 + 0.8 * fposmod(float(i) * 0.377 + t * 0.04, 1.0))
			draw_circle(c + Vector2.from_angle(sa) * sr, 1.3, Color(0.8, 0.9, 1.0, 0.5))
	else:
		# --- act 3: the iris opens onto the new level ---
		var q := (prog - 0.60) / 0.40
		var hole := cover * (1.0 - pow(1.0 - q, 2.2))   # ease-out: bursts open then settles
		if hole < cover:
			# black annulus: giant stroke width eats everything outside the hole
			draw_arc(c, hole + cover, 0.0, TAU, 160, Color(0.0, 0.0, 0.02), cover * 2.0)
		draw_arc(c, hole, 0.0, TAU, 160, Color(0.65, 0.9, 1.0, 0.9 * (1.0 - q)), 3.0)
		for i in 48:
			var sa := TAU * i / 48.0 + 0.37 * float(i)
			var ph := fposmod(q * 1.5 + float(i) * 0.041, 1.0)
			var r0 := hole + 10.0 + 320.0 * ph
			draw_line(c + Vector2.from_angle(sa) * r0, c + Vector2.from_angle(sa) * (r0 + 30.0 + 130.0 * ph),
					Color(0.7, 0.9, 1.0, 0.45 * (1.0 - ph) * (1.0 - q)), 2.0)

func _draw_tut_card(f: Font) -> void:
	# One-time tutorial card: dims the world lightly (step_game is frozen while
	# it's up), shows the hint, any key dismisses. 2026-12-14 user ask: "cards
	# a little smaller and not block level names" - so the card sits BELOW the
	# wave-banner zone (banner text is at 0.40h) and the dim is lighter. The
	# "ask" card is the start-of-game question (answer LEFT/RIGHT or click a
	# half); its auto-dismiss timeout is longer and counts as a silent skip.
	# #37: slide + fade in (180 ms ease-out), fade out near the timeout,
	# keycap glyphs for bound keys, and a HINT n OF m counter top-right.
	var is_ask: bool = String(game.tut_show) == String(game.TUT_ASK)
	if Time.get_ticks_msec() - game.tut_at > (20000 if is_ask else 9000):
		game.tut_show = ""
		return
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var an: Array = game.tut_anim(Time.get_ticks_msec())
	var alpha := float(an[0])
	var slide := float(an[1])
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.05, 0.30 * alpha))
	var card := Rect2(w / 2.0 - 270.0, h * 0.40 + 95.0 + slide, 540.0, 158.0)
	draw_rect(card, Color(0.02, 0.04, 0.11, 0.96 * alpha))
	draw_rect(card, Color(0.0, 1.0, 1.0, 0.8 * alpha), false, 2.0)
	var data: Dictionary = game.TUT_CARDS[game.tut_show]
	_center(f, w / 2.0, card.position.y + 28.0, "//  " + String(data["title"]) + "  //", 20, Color(0.0, 1.0, 1.0, alpha))
	if not is_ask:
		var cnt: Array = game.tut_counter(game.tut_show)
		if int(cnt[0]) > 0:
			_right(f, card.end.x - 14.0, card.position.y + 24.0, "HINT %d OF %d" % [int(cnt[0]), int(cnt[1])], 10, Color(0.55, 0.7, 0.9, alpha))
	# 2026-12-14: the nuke card names the LIVE binding (rebindable in CONTROLS)
	# as its last line - user ask: "show what button activates the nuke".
	# #37: {action} tokens render as keycap glyphs (see _tut_line).
	var tut_body := String(data["body"])
	if game.tut_show == "pu_pow":
		tut_body += "\nDETONATE KEY:  {nuke}"
	var y := card.position.y + 52.0
	for ln in tut_body.split("\n"):
		_tut_line(f, w / 2.0, y, ln, 13, Color(0.85, 0.9, 1.0, alpha), alpha)
		y += 18.0
	var py := card.position.y + 142.0
	if is_ask:
		_center(f, w / 2.0 - 140.0, py, "\u2190  NO - SKIP", 14, Color(0.55, 0.6, 0.7, alpha))
		_center(f, w / 2.0 + 140.0, py, "YES - SHOW  \u2192", 14, Color(0.35, 1.0, 0.55, alpha))
		return
	var pc := Color(1.0, 1.0, 1.0, 0.45 + 0.3 * sin(Time.get_ticks_msec() / 300.0))
	_tut_line(f, w / 2.0, py, "PRESS {!ANY KEY}", 11, pc, alpha)

# #37: centered tutorial text line with keycap glyphs. {action} tokens draw
# the LIVE binding name (Controls.key_label) inside a keycap box; {!TEXT}
# draws the literal text in a keycap.
func _tut_line(f: Font, cx: float, y: float, text: String, size: int, col: Color, alpha: float) -> void:
	var c := col
	c.a *= alpha
	var parts := []   # [text, is_keycap, width]
	var i := 0
	while i < text.length():
		var o := text.find("{", i)
		if o < 0:
			parts.append([text.substr(i), false, 0.0])
			break
		if o > i:
			parts.append([text.substr(i, o - i), false, 0.0])
		var e := text.find("}", o)
		if e < 0:
			parts.append([text.substr(o), false, 0.0])
			break
		var tok := text.substr(o + 1, e - o - 1)
		var lbl := tok.substr(1) if tok.begins_with("!") else Controls.key_label(tok)
		parts.append([lbl, true, 0.0])
		i = e + 1
	var total := 0.0
	for pi in parts.size():
		var p: Array = parts[pi]
		if bool(p[1]):
			p[2] = f.get_string_size(String(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size - 1).x + 12.0
		else:
			p[2] = f.get_string_size(String(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		total += float(p[2])
	var x := cx - total / 2.0
	for pi in parts.size():
		var p: Array = parts[pi]
		if bool(p[1]):
			var kw := float(p[2])
			var kr := Rect2(x, y - float(size), kw, float(size) + 7.0)
			draw_rect(kr, Color(0.10, 0.17, 0.30, 0.95 * alpha))
			draw_rect(kr, Color(0.5, 0.88, 1.0, c.a), false, 1.3)
			draw_string(f, Vector2(x, y + 1.0), String(p[0]), HORIZONTAL_ALIGNMENT_CENTER, kw, size - 1, c)
		else:
			draw_string(f, Vector2(x, y), String(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
		x += float(p[2])

# #37: plain text version of a card body (keycap tokens resolved to [KEY])
# for the HINTS re-read screen, which draws left-aligned card text.
func _tut_plain(text: String) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var o := text.find("{", i)
		if o < 0:
			out += text.substr(i)
			break
		out += text.substr(i, o - i)
		var e := text.find("}", o)
		if e < 0:
			out += text.substr(o)
			break
		var tok := text.substr(o + 1, e - o - 1)
		if tok.begins_with("!"):
			out += tok.substr(1)
		else:
			out += "[" + Controls.key_label(tok) + "]"
		i = e + 1
	return out

# #12: level-up choice card - 3 run-buff cards side by side. LEFT/RIGHT (or
# UP/DOWN) wraps the selection, CONFIRM picks; mouse hover + click mirror the
# same handlers through the hot-region registry ("levelup" list).
func _draw_levelup_card() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var choices: Array = game.levelup_choices
	if choices.is_empty():
		return
	var cx := w / 2.0
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.05, 0.66))
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	_center(f, cx, 150.0, "L E V E L   U P", 36, Color(0.0, 1.0, 1.0, pulse))
	var lv := int(game.player.level) if game.player != null else 0
	var owed := int(game.levelup_pending)
	var sub := "LV %d   \u00b7   CHOOSE ONE RUN BOOST" % lv
	if owed > 1:
		sub += "   \u00b7   %d PICKS OWED" % owed
	_center(f, cx, 184.0, sub, 14, Color(1.0, 0.85, 0.3))
	var card_w := 300.0
	var card_h := 212.0
	var gap := 30.0
	var x0 := cx - (card_w * 3.0 + gap * 2.0) / 2.0
	var y0 := 240.0
	for i in choices.size():
		var id := str(choices[i])
		var row: Dictionary = Game.LEVEL_BUFFS.get(id, {})
		if row.is_empty():
			continue
		var rect := Rect2(x0 + float(i) * (card_w + gap), y0, card_w, card_h)
		var sel: bool = i == int(game.levelup_index)
		var col: Color = row.get("color", Color(0.0, 1.0, 1.0))
		draw_rect(rect, Color(0.03, 0.05, 0.13, 0.97))
		if sel:
			draw_rect(rect, col.lerp(Color.WHITE, 0.3), false, 3.0)
			draw_rect(Rect2(rect.position.x, rect.position.y, card_w, 4.0), col)
		else:
			draw_rect(rect, Color(col.r, col.g, col.b, 0.35), false, 1.5)
		var mx := rect.position.x + card_w / 2.0
		_center(f, mx, y0 + 34.0, "%d" % (i + 1), 12, Color(0.55, 0.65, 0.8))
		_center(f, mx, y0 + 78.0, str(row.get("name", id.to_upper())), 24, col)
		var ty := y0 + 118.0
		for ln in str(row.get("desc", "")).split("\n"):
			_center(f, mx, ty, ln, 14, Color(0.88, 0.92, 1.0))
			ty += 20.0
		var stacks := 0
		if game.player != null:
			stacks = int(game.player.run_buffs.get(id, 0))
		if stacks > 0:
			_center(f, mx, y0 + 166.0, "TAKEN x%d" % stacks, 12, Color(0.6, 0.7, 0.85))
		if sel:
			var sc := Color.WHITE
			sc.a = 0.55 + 0.35 * sin(Time.get_ticks_msec() / 260.0)
			_center(f, mx, y0 + 188.0, "SELECTED", 12, sc)
		_hot_add(rect, {"list": "levelup", "index": i})
	var hint := Color(1.0, 1.0, 1.0)
	hint.a = pulse
	_center(f, cx, y0 + card_h + 40.0, "%s / %s  select      %s  pick" % [
		Controls.key_label("move_left"), Controls.key_label("move_right"), Controls.key_label("confirm")], 16, hint)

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

# R6: the menu cursor - the cyan aim-crosshair motif (D4) at the mouse position,
# drawn whenever a menu screen hides the OS cursor (MOUSE_MODE_HIDDEN). Brightens
# and grows over a registered hit region so clicks have obvious targets.
func _draw_menu_cursor() -> void:
	var p: Vector2 = to_local(game.mouse_screen)
	var hot := not _hot.is_empty() and not hot_at(p).is_empty()
	var col := Color(0.55, 0.95, 1.0)
	col.a = 0.95 if hot else 0.55
	var r := 8.5 if hot else 6.5
	draw_arc(p, r, 0.0, TAU, 28, col, 1.5, true)
	for k in 4:
		var d := Vector2.from_angle(k * PI / 2.0)
		draw_line(p + d * (r + 3.0), p + d * (r + 8.0), col, 1.5, true)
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

# D2 F6: the frozen run HUD only belongs behind the hangar when the hangar was
# opened from a live run. From the title screen a stale player from the last
# run must not bleed ghost HUD through the translucent panels.
func hangar_shows_game(has_player: bool, from_title: bool) -> bool:
	return has_player and not from_title

func _draw_hangar() -> void:
	# mid-run overlay: dim the paused game behind the menu
	if game.state == "hangar" and hangar_shows_game(game.player != null, bool(game.hangar_from_title)):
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
		"hull":
			_draw_menu_hull()
		"pilot":
			_draw_menu_pilot()
		_:
			_draw_menu_main()

var _hangar_bg: Texture2D = null
var _hangar_bg_tried := false

func _draw_hangar_bg() -> void:
	# Slice C: the title hangar shows the 3-D diorama instead of the bay art
	# (main parks it at z -90 behind this layer); a mid-run pause keeps the nebula
	# because the paused game is the backdrop there.
	if game.state == "hangar" and game.hangar_from_title:
		draw_rect(Rect2(0, 0, float(Game.WIDTH), Game.HEIGHT), Color(0.0, 0.0, 0.04, 0.12))
		_draw_diorama_caption()
		return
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

func _draw_diorama_caption() -> void:
	# Slice C: equipped hull + pilot card in the right column, beside the diorama
	var f := ThemeDB.fallback_font
	var x := float(Game.WIDTH) - 330.0
	var y := 250.0
	var dim := Color(0.55, 0.62, 0.8)
	var cyan := Color(0.2, 0.9, 1.0)
	var white := Color(0.92, 0.95, 1.0)
	draw_string(f, Vector2(x, y), "//  EQUIPPED", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, dim)
	y += 34.0
	var hull: Dictionary = Game.HULL_TRAITS_DEFAULT
	for h in Game.SHIP_HULLS:
		if str(h.get("id")) == Meta.ship_hull:
			hull = h
			break
	draw_string(f, Vector2(x, y), "HULL   " + str(hull.get("name", "LATTICE")), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, cyan)
	y += 20.0
	draw_string(f, Vector2(x, y), str(hull.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, white)
	y += 40.0
	var pilot: Dictionary = {}
	for p in Game.PILOTS:
		if str(p.get("id")) == Meta.ship_pilot:
			pilot = p
			break
	draw_string(f, Vector2(x, y), "PILOT  " + str(pilot.get("name", "ACE")), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, cyan)
	y += 20.0
	draw_string(f, Vector2(x, y), str(pilot.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, white)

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
		"new_game": ["NEW GAME", "start a new run  -  keeps essence + upgrades"],
		"daily": ["DAILY RUN", "seeded daily run  -  local ghost replay"],
		"load": ["LOAD GAME", "restore a saved run"],
		"hangar": ["HANGAR", "ship bay: equipment / weapons / upgrades"],
		"record": ["RECORD", "achievements + lifetime service record"],
		"hints": ["HINT CARDS", "re-read the one-time hints you have met"],
		"difficulty": ["DIFFICULTY", "cycle: easy / normal / hard"],
		"mode": ["MODE", "cycle: standard / hyper"],
		"overclock": ["OVERCLOCK", "hyper only: push the speed further"],
		"challenge": ["CHALLENGE RULES", "toggle optional run modifiers"],
		"settings": ["SETTINGS", "graphics: bloom / nebulae / shake / particles / fps"],
	}
	_draw_option_rows(opts, labels, 190.0, 35.0, "main")   # 11 rows incl. DAILY RUN + CHALLENGE RULES
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, 592.0, "%s/%s  select      %s  confirm" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm")], 18, c)
	if shown_high_score() > 0:
		_center(f, cx, 624.0, "HIGH SCORE  %d" % shown_high_score(), 15, Color(1.0, 0.85, 0.3))

# shared option-row renderer (title + hangar lists share the same look);
# `list` names the row set for the R6 hit-region registry
func _draw_option_rows(opts: Array, labels: Dictionary, y0: float, row_h: float, list: String) -> void:
	var f := ThemeDB.fallback_font
	var y := y0
	for i in opts.size():
		var opt: String = opts[i]
		_hot_add(Rect2(170.0, y - 22.0, float(Game.WIDTH) - 340.0, row_h), {"list": list, "index": i})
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
			if Meta.overclock_tokens > 0:
				desc += "  \u00b7  %d token%s next run" % [Meta.overclock_tokens, "" if Meta.overclock_tokens == 1 else "s"]
		elif opt == "daily":
			desc = game.daily_menu_desc()
		elif opt == "challenge":
			var cn: int = Game.challenge_count()
			desc = "no rules active" if cn <= 0 else "%d active: %s" % [cn, Game.challenge_summary()]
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
		elif opt == "hints":
			var hs := 0
			for id in game.TUT_ORDER:
				if Meta.tut_seen.has(id):
					hs += 1
			desc = "%d of %d hint cards read" % [hs, game.TUT_ORDER.size()]
		if confirm:
			desc = "PRESS AGAIN TO CONFIRM"
		draw_string(f, Vector2(192.0, y + 15.0), desc, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		y += row_h

# progress cell: k-compacted past 10k so "25000/25000" doesn't clip the column
func _fmt_prog(cur: int, goal: int) -> String:
	if goal >= 10000:
		return "%dk/%dk" % [cur / 1000, goal / 1000]
	return "%d/%d" % [cur, goal]

# #37: HINTS re-read screen (title -> HINT CARDS). Every hint card in
# TUT_ORDER: seen cards show their body, unseen ones stay locked until met.
# Read-only; UP/DOWN (or click) selects, BACK/CONFIRM returns to the title.
func _draw_hints() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var cx := w / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var tc := Color(1.0, 1.0, 1.0)
	tc.a = pulse
	_center(f, cx, 76.0, "H I N T   C A R D S", 34, tc)
	var rows: Array = game.hint_rows()
	var seen_n := 0
	for r in rows:
		if bool(r["seen"]):
			seen_n += 1
	_center(f, cx, 104.0, "%d / %d read  -  one-time hints from your runs" % [seen_n, rows.size()], 14, Color(0.7, 0.75, 1.0))
	var y0 := 136.0
	var row_h := 76.0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var sel: bool = i == int(game.hint_index)
		var rect := Rect2(190.0, y0 + float(i) * row_h, w - 380.0, row_h - 8.0)
		_hot_add(rect, {"list": "hints", "index": i})
		if sel:
			draw_rect(rect, Color(0.0, 0.0, 0.09, 0.55))
			_diamond(178.0, rect.position.y + 24.0, 5.0, Color(0.0, 1.0, 1.0))
		var seen: bool = bool(r["seen"])
		var ncol := Color(1.0, 0.85, 0.35) if seen else Color(0.6, 0.66, 0.78)
		if not sel and seen:
			ncol = Color(0.88, 0.92, 1.0)
		draw_string(f, Vector2(212.0, rect.position.y + 22.0), "%d.  " % (i + 1) + str(r["title"]), HORIZONTAL_ALIGNMENT_LEFT, 400, 17, ncol)
		_right(f, rect.end.x - 16.0, rect.position.y + 22.0, "READ" if seen else "NOT MET YET", 11, Color(0.4, 0.95, 0.6) if seen else Color(0.5, 0.55, 0.68))
		if seen:
			var by := rect.position.y + 40.0
			for ln in _tut_plain(str(r["body"])).split("\n"):
				draw_string(f, Vector2(228.0, by), ln, HORIZONTAL_ALIGNMENT_LEFT, w - 440.0, 11, Color(0.62, 0.7, 0.85))
				by += 13.0
		else:
			draw_string(f, Vector2(228.0, rect.position.y + 42.0), "keep playing - this card opens the first time you meet it", HORIZONTAL_ALIGNMENT_LEFT, w - 440.0, 11, Color(0.45, 0.5, 0.62))
	var hc := Color(1.0, 1.0, 1.0)
	hc.a = pulse
	_center(f, cx, 640.0, "%s/%s  select      %s / ESC  back" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm")], 16, hc)

# #24: CHALLENGE RULES screen (title -> CHALLENGE RULES). Each row is one
# optional run rule: UP/DOWN selects, CONFIRM toggles ON/OFF, ESC leaves.
# Every active rule pays bonus essence (Game.challenge_essence_bonus).
func _draw_challenge() -> void:
	var f := ThemeDB.fallback_font
	var w := float(Game.WIDTH)
	var cx := w / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var tc := Color(1.0, 1.0, 1.0)
	tc.a = pulse
	_center(f, cx, 76.0, "C H A L L E N G E   R U L E S", 34, tc)
	var bonus_pct := int(round(Game.CHALLENGE_ESSENCE_BONUS * 100.0))
	var n_act: int = Game.challenge_count()
	_center(f, cx, 106.0, "optional run modifiers  -  each active rule pays +%d%% essence" % bonus_pct, 14, Color(0.7, 0.75, 1.0))
	var rules: Array = Game.CHALLENGE_RULES
	var y0 := 142.0
	var row_h := 78.0
	for i in rules.size():
		var r: Dictionary = rules[i]
		var id: String = str(r["id"])
		var on: bool = Game.challenge_active(id)
		var sel: bool = i == int(game.challenge_index)
		var rect := Rect2(200.0, y0 + float(i) * row_h, w - 400.0, row_h - 10.0)
		_hot_add(rect, {"list": "challenge", "index": i})
		if sel:
			draw_rect(rect, Color(0.0, 0.0, 0.09, 0.55))
			_diamond(188.0, rect.position.y + 26.0, 5.0, Color(0.0, 1.0, 1.0))
		var col: Color = r.get("color", Color(0.8, 0.9, 1.0))
		var ncol: Color = col if on else Color(0.78, 0.84, 1.0)
		draw_string(f, Vector2(222.0, rect.position.y + 26.0), str(r["name"]), HORIZONTAL_ALIGNMENT_LEFT, 420, 19, ncol)
		_right(f, rect.end.x - 16.0, rect.position.y + 26.0, "ON" if on else "OFF", 13, Color(0.4, 0.95, 0.6) if on else Color(0.5, 0.55, 0.68))
		draw_string(f, Vector2(222.0, rect.position.y + 48.0), str(r["desc"]), HORIZONTAL_ALIGNMENT_LEFT, w - 480.0, 12, Color(0.62, 0.7, 0.85))
		if on:
			draw_rect(Rect2(rect.position.x, rect.position.y, 4.0, rect.size.y), col)
	var sum_txt: String = "NO RULES ACTIVE" if n_act == 0 else "%d ACTIVE: %s   +%d%% ESSENCE" % [n_act, Game.challenge_summary(), n_act * bonus_pct]
	_center(f, cx, 566.0, sum_txt, 14, Color(1.0, 0.85, 0.35) if n_act > 0 else Color(0.6, 0.66, 0.78))
	var hc := Color(1.0, 1.0, 1.0)
	hc.a = pulse
	_center(f, cx, 640.0, "%s/%s  select      %s  toggle      ESC  back" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm")], 16, hc)

func _draw_record() -> void:
	# B8: ACHIEVEMENTS + SERVICE RECORD (title -> RECORD). Read-only; BACK
	# returns to the title. Achievement state lives in Rec (user://records.save)
	# and survives NEW GAME — it is a profile record, not a slot record.
	_draw_title_bg()
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var tc := Color(1.0, 1.0, 1.0)
	tc.a = pulse
	_center(f, cx, 92.0, "R E C O R D", 38, tc)
	_center(f, cx, 122.0, "achievements are permanent — they outlive new games and save slots", 14, Color(0.7, 0.75, 1.0))
	var got := 0
	for a in Rec.ACH:
		if bool(Rec.progress(a)["have"]):
			got += 1
	_center(f, cx, 146.0, "%d / %d unlocked" % [got, Rec.ACH.size()], 15, Color(1.0, 0.85, 0.35))
	# left column: the achievement ladder
	draw_string(f, Vector2(120.0, 190.0), "ACHIEVEMENTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.0, 1.0, 1.0))
	var y := 218.0
	for a in Rec.ACH:
		var pr: Dictionary = Rec.progress(a)
		var have: bool = bool(pr["have"])
		var nc := Color(1.0, 0.85, 0.3) if have else Color(0.62, 0.68, 0.8)
		draw_string(f, Vector2(140.0, y), ("★ " if have else "◇ ") + String(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, 320, 15, nc)
		draw_string(f, Vector2(158.0, y + 15.0), String(a["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 300, 12, Color(0.5, 0.58, 0.72))
		var pc := Color(0.55, 0.9, 0.6) if have else Color(0.6, 0.68, 0.82)
		draw_string(f, Vector2(480.0, y), _fmt_prog(int(pr["cur"]), int(pr["goal"])), HORIZONTAL_ALIGNMENT_RIGHT, 90, 14, pc)
		y += 32.0
	# right column: the lifetime service record
	var sx := 640.0
	draw_string(f, Vector2(sx, 190.0), "SERVICE RECORD", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.0, 1.0, 1.0))
	var pk: Dictionary = Rec.peaks
	var mins := int(Rec.stat_of("play_seconds")) / 60
	var secs := int(Rec.stat_of("play_seconds")) % 60
	var rows := [
		["enemies destroyed", str(Rec.stat_of("kills"))],
		["bosses destroyed", str(Rec.stat_of("boss_kills"))],
		["best chain", str(int(pk.get("combo_peak", 0)))],
		["best score", "%d" % int(pk.get("score_peak", 0))],
		["best wave reached", str(int(pk.get("level_peak", 0)))],
		["essence earned", str(Rec.stat_of("essence_total"))],
		["shards recovered", str(Rec.stat_of("shards_total"))],
		["runs flown", str(Rec.stat_of("runs"))],
		["playtime", "%dm %02ds" % [mins, secs]],
		["phase shifts used", str(Rec.stat_of("phases"))],
		["charge shots fired", str(Rec.stat_of("charges"))],
	]
	var ry := 218.0
	for r in rows:
		draw_string(f, Vector2(sx + 20.0, ry), String(r[0]), HORIZONTAL_ALIGNMENT_LEFT, 260, 14, Color(0.62, 0.7, 0.85))
		draw_string(f, Vector2(sx + 420.0, ry), String(r[1]), HORIZONTAL_ALIGNMENT_RIGHT, 100, 14, Color(0.9, 0.95, 1.0))
		ry += 26.0
	if Rec.frozen and Rec.last_load_error != "":
		_center(f, cx, 640.0, "records file from a newer build — achievements paused until you update", 13, Color(1.0, 0.6, 0.4))
	var ic := Color(1.0, 1.0, 1.0)
	ic.a = pulse
	_center(f, cx, 686.0, "%s  BACK  TO  TITLE" % Controls.key_label("back").to_upper(), 16, ic)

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
		"loadout": ["EQUIPMENT", "wire mods - tags trigger synergies (4th slot via MOD CORE)"],
		"hull": ["HULLS", "choose your ship's fractal frame"],
		"pilot": ["PILOTS", "choose your pilot's training"],
		"refund": ["REFUND ALL", "return spent essence to reallocate"],
		"weapons": ["WEAPONS", "select your blaster"],
		"upgrades": ["UPGRADES", "buy permanent upgrades"],
	}
	_draw_option_rows(opts, labels, 232.0, 46.0, "main")
	var y := 232.0 + opts.size() * 46.0
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y + 18.0, "%s/%s  select      %s  confirm" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm")], 18, c)
	if game.state == "hangar" and not game.hangar_from_title:
		_center(f, cx, y + 44.0, "%s / ESC  resume the run" % Controls.key_label("hangar"), 14, Color(0.6, 0.7, 0.85))
	elif game.hangar_from_title:
		_center(f, cx, y + 44.0, "%s / ESC  back to the title" % Controls.key_label("hangar"), 14, Color(0.6, 0.7, 0.85))
	if shown_high_score() > 0:
		_center(f, cx, y + (70.0 if game.state == "hangar" else 44.0), "HIGH SCORE  %d" % shown_high_score(), 15, Color(1.0, 0.85, 0.3))

# --- equipment screen (moved out of the pause menu into the hangar) ------------
func _draw_menu_loadout() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	_draw_title(f, cx)
	var p: Player = game.player
	var n: int = p.equip_slots()   # #13: 3 normally, 4 with a MOD CORE
	var sub := "EQUIPMENT  -  %d slots wired into the ship" % n
	if n > 3:
		sub += "  (MOD CORE active)"
	_center(f, cx, 132.0, sub, 16, Color(0.7, 0.75, 1.0))
	var y := 180.0
	var slot_w := 260.0 if n <= 3 else 206.0
	var gap := 26.0 if n <= 3 else 16.0
	var total := float(n) * slot_w + float(n - 1) * gap
	var x0 := cx - total / 2.0
	for i in n:
		var sx := x0 + float(i) * (slot_w + gap)
		_hot_add(Rect2(sx, y, slot_w, 110.0), {"list": "equip", "index": i})
		var sel: bool = i == game.equip_index
		var border := Color(0.3, 1.0, 1.0) if sel else Color(0.3, 0.4, 0.6)
		draw_rect(Rect2(sx, y, slot_w, 110), border)
		draw_rect(Rect2(sx + 3, y + 3, slot_w - 6, 104), Color(0.04, 0.07, 0.13, 0.96))
		_center(f, sx + slot_w / 2.0, y + 24.0, "SLOT %d" % (i + 1), 13, Color(0.5, 0.6, 0.75))
		var modid: String = p.loadout[i] if i < p.loadout.size() else ""
		var label: String = "EMPTY" if modid == "" else Game.MOD_NAME[modid]
		var lcol := Color(0.35, 0.45, 0.55) if modid == "" else Color(1, 1, 1)
		_center(f, sx + slot_w / 2.0, y + 52.0, label, 17, lcol)
		if modid != "":
			_center(f, sx + slot_w / 2.0, y + 76.0, Game.MOD_DESC[modid], 11, Color(0.7, 0.8, 0.9))
			_center(f, sx + slot_w / 2.0, y + 98.0, " / ".join(PackedStringArray(Game.mod_tags(modid))), 10, Color(0.55, 0.75, 0.95))
	y += 126.0
	# #13: synergy tags - active bonuses matched by the equipped mods
	var syns: Array = Game.active_synergies(p.loadout)
	if syns.is_empty():
		_center(f, cx, y, "No active synergies - match mod tags to trigger one.", 13, Color(0.5, 0.6, 0.7))
	else:
		for s in syns:
			_center(f, cx, y, "SYNERGY  %s  -  %s" % [str(s["name"]), str(s["desc"])], 14, s["color"])
			y += 20.0
	y += 18.0
	# #22: build slot-locker - 3 saved loadouts (lock / load / select)
	_center(f, cx, y + 4.0, "BUILD LOCKER  -  %s lock this build  ·  %s load selected build  ·  %s select" % [Controls.key_label("delete"), Controls.key_label("confirm"), Controls.key_label("phase")], 13, Color(0.55, 0.85, 0.95))
	y += 16.0
	var bw := 200.0
	var bgap := 16.0
	var btotal := float(Meta.BUILD_SLOTS) * bw + float(Meta.BUILD_SLOTS - 1) * bgap
	var bx0 := cx - btotal / 2.0
	for i in Meta.BUILD_SLOTS:
		var bx := bx0 + float(i) * (bw + bgap)
		_hot_add(Rect2(bx, y, bw, 58.0), {"list": "builds", "index": i})
		var bsel: bool = i == game.build_index
		var bborder := Color(0.3, 1.0, 1.0) if bsel else Color(0.3, 0.4, 0.6)
		draw_rect(Rect2(bx, y, bw, 58.0), bborder)
		draw_rect(Rect2(bx + 3.0, y + 3.0, bw - 6.0, 52.0), Color(0.04, 0.07, 0.13, 0.96))
		_center(f, bx + bw / 2.0, y + 16.0, "BUILD %d" % (i + 1), 11, Color(0.5, 0.6, 0.75))
		var bslot: Array = Meta.build_slot(i)
		var blabel := "EMPTY"
		if Meta.build_slot_filled(i):
			var bnames := []
			for m in bslot:
				if str(m) == "":
					bnames.append("--")
				else:
					bnames.append(str(Game.MOD_NAME.get(str(m), str(m))).split(" ")[0])
			blabel = " / ".join(PackedStringArray(bnames.slice(0, 4)))
		_center(f, bx + bw / 2.0, y + 38.0, blabel, 11, Color(0.4, 0.5, 0.6) if blabel == "EMPTY" else Color(1, 1, 1))
	y += 74.0
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, y, "%s / %s  select slot      %s / %s  cycle mod" % [Controls.key_label("move_left"), Controls.key_label("move_right"), Controls.key_label("move_up"), Controls.key_label("move_down")], 17, c)
	y += 26.0
	_center(f, cx, y, "%s / ESC  back" % Controls.key_label("hangar"), 14, Color(0.6, 0.7, 0.85))
	y += 30.0
	var unlocked := Game.unlocked_mods(p.level)
	if unlocked.is_empty():
		_center(f, cx, y, "Reach higher levels to unlock more mods.", 15, Color(0.5, 0.6, 0.7))
	else:
		var names := []
		for id in unlocked:
			names.append(Game.MOD_NAME[id])
		# T1: 12 mods no longer fit one line - wrap into two rows
		var half := int(ceil(float(names.size()) / 2.0))
		_center(f, cx, y, "Unlocked:  " + ", ".join(names.slice(0, half)), 15, Color(0.6, 0.8, 1.0))
		if names.size() > half:
			_center(f, cx, y + 22.0, ", ".join(names.slice(half)), 15, Color(0.6, 0.8, 1.0))

# --- N9 hull picker (title hangar): the three fractal frames, keyboard nav ----
func _draw_menu_hull() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	_draw_title(f, cx)
	_center(f, cx, 132.0, "HULLS  -  pick the fractal frame for your next run", 16, Color(0.7, 0.75, 1.0))
	var y0 := 200.0
	var row_h := 96.0
	var spin_v := float(Time.get_ticks_msec()) * 0.001
	var col := Color(0.2, 1.0, 0.9)
	for i in Game.SHIP_HULLS.size():
		var h: Dictionary = Game.SHIP_HULLS[i]
		var sel: bool = str(h["id"]) == Meta.ship_hull
		# D2 F11: draw the cursor separately from the equipped ACTIVE frame
		var cur: bool = i == int(game.hull_menu_index)
		var ry := y0 + float(i) * row_h
		var border := Color(0.3, 1.0, 1.0) if sel else (Color(1.0, 0.82, 0.35) if cur else Color(0.3, 0.4, 0.6))
		if cur:
			_diamond(cx - 260.0 - 16.0, ry + 42.0, 6.0, Color(1.0, 0.85, 0.3))
		draw_rect(Rect2(cx - 260.0, ry, 520.0, 84.0), border)
		draw_rect(Rect2(cx - 257.0, ry + 3.0, 514.0, 78.0), Color(0.04, 0.07, 0.13, 0.96))
		# live 2-D silhouette preview (same primitives the fallback draw uses)
		var pv := Vector2(cx - 196.0, ry + 42.0)
		match str(h["id"]):
			"merkaba":
				Fx3d.merkaba(self, pv, 26.0, spin_v, 0.0, spin_v * 0.5, col,
					col.lerp(Color.WHITE, 0.35), 1.2, 0.5)
			"stellated":
				Fx3d.stellated(self, pv, 26.0, spin_v, 0.0, spin_v * 0.5, col, 1.2, 0.5)
			_:
				Fx3d.sierp(self, pv, 26.0, spin_v, 0.0, 0.47, 0.85, 0.82, 1.2, 0.5, 0.6, 0.11, 2)
		_center(f, cx + 46.0, ry + 30.0, str(h["name"]), 18, Color(1, 1, 1) if (sel or cur) else Color(0.7, 0.8, 0.9))
		var hdesc: String = str(h["desc"])
		_center(f, cx + 46.0, ry + 50.0, hdesc, 12, Color(0.6, 0.7, 0.85))
		# N9 v2: per-hull stats/traits line
		_center(f, cx + 46.0, ry + 69.0, Game.hull_trait_summary(str(h["id"])), 11, Color(0.95, 0.82, 0.45))
		if sel:
			_center(f, cx + 208.0, ry + 32.0, "ACTIVE", 12, Color(0.3, 1.0, 0.6))
	var yb := y0 + float(Game.SHIP_HULLS.size()) * row_h + 6.0
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, yb, "%s / %s  select      %s  equip      %s / ESC  back" % [
			Controls.key_label("move_up"), Controls.key_label("move_down"),
			Controls.key_label("confirm"), Controls.key_label("hangar")], 16, c)
	_center(f, cx, yb + 28.0, "The frame applies when your next run starts.", 13, Color(0.6, 0.7, 0.85))

# CHAR1 pilot picker (title hangar): the three pilots, keyboard nav. Each card
# carries a colored sigil (the pilot's signature hue), name, desc and the
# compact trait line; the equipped pilot gets an ACTIVE tag, the cursor a diamond.
func _draw_menu_pilot() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	_draw_title(f, cx)
	_center(f, cx, 132.0, "PILOTS  -  pick your pilot for the next run", 16, Color(0.7, 0.75, 1.0))
	var y0 := 200.0
	var row_h := 96.0
	var hues := [Color(1.0, 0.82, 0.35), Color(0.35, 0.75, 1.0), Color(0.8, 0.45, 1.0)]
	for i in Game.PILOTS.size():
		var p: Dictionary = Game.PILOTS[i]
		var sel: bool = str(p["id"]) == Meta.ship_pilot
		var cur: bool = i == int(game.pilot_menu_index)
		var ry := y0 + float(i) * row_h
		var border := Color(0.3, 1.0, 1.0) if sel else (Color(1.0, 0.82, 0.35) if cur else Color(0.3, 0.4, 0.6))
		if cur:
			_diamond(cx - 260.0 - 16.0, ry + 42.0, 6.0, Color(1.0, 0.85, 0.3))
		draw_rect(Rect2(cx - 260.0, ry, 520.0, 84.0), border)
		draw_rect(Rect2(cx - 257.0, ry + 3.0, 514.0, 78.0), Color(0.04, 0.07, 0.13, 0.96))
		# sigil: a hue-tinted chevron trio (cheap, readable, distinct per pilot)
		var hc: Color = hues[i % hues.size()]
		var pc := Vector2(cx - 196.0, ry + 42.0)
		for k in 3:
			var off := Vector2(float(k) * 9.0 - 9.0, 0.0)
			var a := pc + off + Vector2(-7.0, 10.0)
			var b2 := pc + off + Vector2(0.0, -12.0)
			var c2 := pc + off + Vector2(7.0, 10.0)
			draw_line(a, b2, hc, 2.0)
			draw_line(b2, c2, hc, 2.0)
		_center(f, cx + 46.0, ry + 30.0, str(p["name"]), 18, Color(1, 1, 1) if (sel or cur) else Color(0.7, 0.8, 0.9))
		_center(f, cx + 46.0, ry + 50.0, str(p["desc"]), 12, Color(0.6, 0.7, 0.85))
		_center(f, cx + 46.0, ry + 69.0, Game.pilot_summary(str(p["id"])), 11, Color(0.95, 0.82, 0.45))
		if sel:
			_center(f, cx + 208.0, ry + 32.0, "ACTIVE", 12, Color(0.3, 1.0, 0.6))
	var yb := y0 + float(Game.PILOTS.size()) * row_h + 6.0
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, yb, "%s / %s  select      %s  equip      %s / ESC  back" % [
		Controls.key_label("move_up"), Controls.key_label("move_down"),
		Controls.key_label("confirm"), Controls.key_label("hangar")], 16, c)
	_center(f, cx, yb + 28.0, "Pilot traits stack with your hull frame at run start.", 13, Color(0.6, 0.7, 0.85))

func _draw_menu_shop() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_draw_title(f, cx)
	_center(f, cx, 132.0, "UPGRADES + FUEL  -  permanent  (they grow with your level)", 16, Color(0.7, 0.75, 1.0))
	var eg := Color(0.5, 0.85, 1.0)
	eg.a = 0.25
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, eg)
	_center(f, cx, 172.0, "ESSENCE   %d" % Meta.essence, 24, Color(0.85, 0.95, 1.0))
	# #22: rotating stock header — current rotation and sale depth
	var offers: Array = Meta.rotation_offers()
	_center(f, cx, 198.0, "ROTATING STOCK  ·  rotation %d  ·  %d SALE ROWS  -%d%%" % [Meta.shop_rotation, offers.size(), Meta.SALE_DISCOUNT_PCT], 12, Color(0.55, 0.95, 0.7))
	var list := Meta.UPGRADES
	var forge: Array = game._forge_rows()
	var row_h := 45.0
	var n_fuel := Game.FUEL_ROWS.size()
	# Layout pre-pass (2026-12-14): the shop outgrew one screen, so content now
	# scrolls under the fixed header/footer. Row baselines are unscrolled; the
	# draw pass below offsets everything by `sc`.
	var yu0 := 224.0
	var cur := yu0 + list.size() * row_h
	var fu0 := -1.0
	if n_fuel > 0:
		fu0 = cur + 40.0
		cur = fu0 + n_fuel * row_h
	var fo0 := -1.0
	if not forge.is_empty():
		fo0 = cur + 40.0
		cur = fo0 + forge.size() * row_h
	var arsenal_n := 3  # ARSENAL rows: NUKE + #24 OVERCLOCK TOKEN + #22 REROLL STOCK
	var nu0 := cur + 40.0
	var content_bot := nu0 + row_h * arsenal_n + 16.0
	var view_top := 208.0
	var view_bot := float(Game.HEIGHT) - 64.0
	# Keep the selected row on screen; ease toward the target so wheel/keys glide.
	var sel_i := clampi(game.shop_index, 0, list.size() + n_fuel + forge.size() + arsenal_n - 1)
	var sel_y := yu0 + sel_i * row_h
	if sel_i >= list.size() + n_fuel + forge.size():
		sel_y = nu0 + float(sel_i - list.size() - n_fuel - forge.size()) * row_h
	elif sel_i >= list.size() + n_fuel:
		sel_y = fo0 + float(sel_i - list.size() - n_fuel) * row_h
	elif sel_i >= list.size():
		sel_y = fu0 + float(sel_i - list.size()) * row_h
	var target: float = game.shop_scroll
	if sel_y - target < view_top + 26.0:
		target = sel_y - view_top - 26.0
	elif sel_y - target > view_bot - 26.0:
		target = sel_y - view_bot + 26.0
	target = clampf(target, 0.0, maxf(0.0, content_bot - view_bot))
	game.shop_scroll = lerpf(game.shop_scroll, target, 0.45)
	if absf(game.shop_scroll - target) < 0.6:
		game.shop_scroll = target
	var sc: float = game.shop_scroll
	var y := yu0 - sc
	for i in list.size():
		var u: Dictionary = list[i]
		var id: String = u["id"]
		# cull: a row only draws when its whole band fits the scroll window, so
		# nothing bleeds under the fixed header or footer text
		if y - 21.0 < view_top - 4.0 or y + 24.0 > view_bot + 8.0:
			y += row_h
			continue
		_hot_add(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), {"list": "shop", "index": i})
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
		# #22: sale rows show -25% on the desc line and their discounted price
		var on_sale: bool = Meta.rotation_has(id)
		var desc_txt: String = str(u["desc"])
		if on_sale:
			desc_txt += "  ·  SALE -%d%%" % Meta.SALE_DISCOUNT_PCT
		draw_string(f, Vector2(192.0, y + 16.0), desc_txt, HORIZONTAL_ALIGNMENT_LEFT, 370, 13, Color(0.6, 0.7, 0.85))
		for k in mx:
			var filled := k < rk
			var pc := Color(0.2, 0.25, 0.35) if not filled else Color(0.4, 0.9, 1.0)
			_diamond(560.0 + k * 18.0, y - 2.0, 5.0, pc)
		var price: int = Meta.sale_price(id)
		var affordable: bool = Meta.can_buy_shop(id) if on_sale else Meta.can_buy(id)
		var gated := Meta.is_gated(id)
		var rc := Color(1.0, 0.85, 0.3) if affordable else (
				Color(0.5, 0.55, 0.65) if maxed else
				(Color(0.6, 0.5, 0.95) if gated else Color(0.9, 0.4, 0.4)))
		if on_sale and not maxed and not gated:
			rc = Color(0.5, 1.0, 0.6) if affordable else Color(0.9, 0.4, 0.4)
		# R4: extended ranks show the wave gate instead of a price while locked
		# #22: sale rows show SALE + the discounted price
		var rtxt := "MAX" if maxed else (("WAVE %d" % Meta.gate_of(id)) if gated else (("SALE  %d" % price) if on_sale else ("BUY  %d" % price)))
		_right(f, 792.0, y - 2.0, rtxt, 16, rc)
		y += row_h
	# R5b: fuel rows continue the same list — buy packs of cells for the boss
	# weapons (one cell is spent per volley; dry = the default blaster fires)
	if not Game.FUEL_ROWS.is_empty():
		if y + 12.0 >= view_top - 4.0 and y + 12.0 <= view_bot + 8.0:
			_center(f, cx, y + 12.0, "—  FUEL CELLS  -  boss weapons burn one cell per shot  —", 14, Color(0.55, 0.7, 0.9))
		y += 40.0
		var fi := 0
		for row in Game.FUEL_ROWS:
			if y - 21.0 < view_top - 4.0 or y + 24.0 > view_bot + 8.0:
				y += row_h
				fi += 1
				continue
			var wid: String = str(row["id"])
			var idx := Meta.UPGRADES.size() + fi
			_hot_add(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), {"list": "shop", "index": idx})
			var sel: bool = (idx == game.shop_index)
			var maxed: bool = Meta.fuel_maxed(wid)
			if sel:
				var band := Color(0.0, 0.0, 0.09)
				band.a = 0.55
				draw_rect(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), band)
				_diamond(160.0, y, 6.0, Color(0.0, 1.0, 1.0))
				_diamond(float(Game.WIDTH) - 160.0, y, 6.0, Color(0.0, 1.0, 1.0))
			var wcol: Color = Game.BOSS_WEAPONS[wid]["color"] if Game.BOSS_WEAPONS.has(wid) else Color(0.8, 0.85, 1.0)
			var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
			draw_string(f, Vector2(192.0, y - 2.0), str(row["label"]), HORIZONTAL_ALIGNMENT_LEFT, 320, 18, nc)
			var owned := Meta.fuel_count(wid)
			var dry := owned <= 0
			var desc := "+%d cells  ·  stock %d" % [Meta.fuel_pack(wid), owned]
			draw_string(f, Vector2(192.0, y + 16.0), desc, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.9, 0.5, 0.4) if dry else Color(0.6, 0.7, 0.85))
			var rc := Color(1.0, 0.85, 0.3) if not maxed and Meta.essence >= Meta.fuel_cost(wid) else Color(0.5, 0.55, 0.65)
			var rtxt := "MAX" if maxed else ("BUY  %d" % Meta.fuel_cost(wid))
			_right(f, 792.0, y - 2.0, rtxt, 16, rc)
			# stock pips: one diamond per 8 cells, capped at 6
			var pips: int = clampi(int(ceil(float(owned) / 8.0)), 0, 6)
			for k in 6:
				var filled := k < pips
				var pc := Color(0.2, 0.25, 0.35) if not filled else wcol
				_diamond(560.0 + k * 18.0, y - 2.0, 5.0, pc)
			y += row_h
			fi += 1
	# R5c: FORGE rows — convert CELLS into per-weapon POWER / CHARGE ranks.
	# They only exist for unlocked boss weapons and extend the same list.
	# (the forge list itself is computed in the layout pre-pass above)
	if not forge.is_empty():
		if y + 12.0 >= view_top - 4.0 and y + 12.0 <= view_bot + 8.0:
			_center(f, cx, y + 12.0, "—  FORGE  -  convert cells into weapon ranks  -", 14, Color(1.0, 0.65, 0.35))
		y += 40.0
		var gi := 0
		for fr in forge:
			if y - 21.0 < view_top - 4.0 or y + 24.0 > view_bot + 8.0:
				y += row_h
				gi += 1
				continue
			var wid: String = str(fr["id"])
			var kind: String = str(fr["kind"])
			var idx := Meta.UPGRADES.size() + Game.FUEL_ROWS.size() + gi
			_hot_add(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), {"list": "shop", "index": idx})
			var sel: bool = (idx == game.shop_index)
			var maxed: bool = Meta.weapon_up_maxed(wid, kind)
			if sel:
				var band := Color(0.0, 0.09, 0.0)
				band.a = 0.55
				draw_rect(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), band)
				_diamond(160.0, y, 6.0, Color(1.0, 0.7, 0.3))
				_diamond(float(Game.WIDTH) - 160.0, y, 6.0, Color(1.0, 0.7, 0.3))
			var wcol: Color = Game.BOSS_WEAPONS[wid]["color"] if Game.BOSS_WEAPONS.has(wid) else Color(1.0, 0.7, 0.35)
			var nc := Color(1.0, 1.0, 1.0) if sel else Color(0.88, 0.92, 1.0)
			var rnk := Meta.weapon_up_rank(wid, kind)
			var mxc := Meta.weapon_up_max(wid, kind)
			var ftitle := "%s — %s  RANK %d/%d" % [str(Game.BOSS_WEAPONS[wid]["name"]).to_upper(), kind.to_upper(), rnk, mxc]
			draw_string(f, Vector2(192.0, y - 2.0), ftitle, HORIZONTAL_ALIGNMENT_LEFT, 320, 18, nc)
			var desc: String = ("+40%% volley damage per rank  ·  stock %d" % Meta.fuel_count(wid)) if kind == "power" else ("charge shot ×%.0f damage  ·  stock %d" % [Meta.weapon_charge_mult(wid), Meta.fuel_count(wid)])
			draw_string(f, Vector2(192.0, y + 16.0), desc, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
			var cost := Meta.weapon_up_cost(wid, kind)
			var afford: bool = Meta.fuel_count(wid) >= cost
			var rc := Color(1.0, 0.85, 0.3) if afford and not maxed else (Color(0.5, 0.55, 0.65) if maxed else Color(0.9, 0.4, 0.4))
			var rtxt := "MAX" if maxed else ("FORGE  %d" % cost)
			_right(f, 792.0, y - 2.0, rtxt, 16, rc)
			# rank pips: one diamond per forge rank bought
			for k in mxc:
				var filled := k < rnk
				var pc := Color(0.25, 0.2, 0.15) if not filled else Color(1.0, 0.7, 0.3)
				_diamond(560.0 + k * 18.0, y - 2.0, 5.0, pc)
			y += row_h
			gi += 1
	# ARSENAL: essence consumables for the next run — NUKE (key-activated stock)
	# and #24 OVERCLOCK TOKEN (armed + spent at each fresh run start).
	if y + 12.0 >= view_top - 4.0 and y + 12.0 <= view_bot + 8.0:
		_center(f, cx, y + 12.0, "—  ARSENAL  -  consumables for your next run  —", 14, Color(1.0, 0.85, 0.3))
	y += 40.0
	var nidx := list.size() + n_fuel + forge.size()
	var nvis: bool = y - 21.0 >= view_top - 4.0 and y + 24.0 <= view_bot + 8.0
	if nvis:
		_hot_add(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), {"list": "shop", "index": nidx})
	if nvis:
		var nsel: bool = (nidx == game.shop_index)
		var nmaxed: bool = Meta.nuke_stock >= Meta.NUKE_MAX
		if nsel:
			var nband := Color(0.09, 0.06, 0.0)
			nband.a = 0.55
			draw_rect(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), nband)
			_diamond(160.0, y, 6.0, Color(1.0, 0.85, 0.3))
			_diamond(float(Game.WIDTH) - 160.0, y, 6.0, Color(1.0, 0.85, 0.3))
		var nnc := Color(1.0, 1.0, 1.0) if nsel else Color(0.88, 0.92, 1.0)
		draw_string(f, Vector2(192.0, y - 2.0), "NUKE", HORIZONTAL_ALIGNMENT_LEFT, 320, 18, nnc)
		draw_string(f, Vector2(192.0, y + 16.0), "erupts: clears every ship + bullet  ·  stock %d" % Meta.nuke_stock, HORIZONTAL_ALIGNMENT_LEFT, 320, 13, Color(0.6, 0.7, 0.85))
		var nafford: bool = Meta.essence >= Meta.NUKE_PRICE
		var nrc := Color(1.0, 0.85, 0.3) if nafford and not nmaxed else (Color(0.5, 0.55, 0.65) if nmaxed else Color(0.9, 0.4, 0.4))
		var nrtxt := "MAX" if nmaxed else ("BUY  %d" % Meta.NUKE_PRICE)
		_right(f, 792.0, y - 2.0, nrtxt, 16, nrc)
		# stock pips: one diamond per stocked nuke
		for k in Meta.NUKE_MAX:
			var nfilled := k < Meta.nuke_stock
			_diamond(560.0 + k * 18.0, y - 2.0, 5.0, Color(0.2, 0.25, 0.35) if not nfilled else Color(1.0, 0.85, 0.2))
	y += row_h
	# #24: OVERCLOCK TOKEN row (shop index nidx + 1)
	var ovis: bool = y - 21.0 >= view_top - 4.0 and y + 24.0 <= view_bot + 8.0
	if ovis:
		var oidx := nidx + 1
		_hot_add(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), {"list": "shop", "index": oidx})
		var osel: bool = (oidx == game.shop_index)
		var omaxed: bool = Meta.overclock_tokens >= Meta.OVERCLOCK_TOKENS_MAX
		var ocol := Color(1.0, 0.45, 0.9)
		if osel:
			var oband := Color(0.09, 0.0, 0.06)
			oband.a = 0.55
			draw_rect(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), oband)
			_diamond(160.0, y, 6.0, ocol)
			_diamond(float(Game.WIDTH) - 160.0, y, 6.0, ocol)
		var onc := Color(1.0, 1.0, 1.0) if osel else Color(0.88, 0.92, 1.0)
		draw_string(f, Vector2(192.0, y - 2.0), "OVERCLOCK TOKEN", HORIZONTAL_ALIGNMENT_LEFT, 320, 18, onc)
		var epct := int(round((float(Game.OVERCLOCK_TOKEN_MULTS["essence"]) - 1.0) * 100.0))
		draw_string(f, Vector2(192.0, y + 16.0), "harder foes, +%d%% essence each  \u00b7  stock %d" % [epct, Meta.overclock_tokens], HORIZONTAL_ALIGNMENT_LEFT, 360, 13, Color(0.6, 0.7, 0.85))
		var oafford: bool = Meta.essence >= Meta.OVERCLOCK_TOKEN_PRICE
		var orc := Color(1.0, 0.85, 0.3) if oafford and not omaxed else (Color(0.5, 0.55, 0.65) if omaxed else Color(0.9, 0.4, 0.4))
		var ort := "MAX" if omaxed else ("BUY  %d" % Meta.OVERCLOCK_TOKEN_PRICE)
		_right(f, 792.0, y - 2.0, ort, 16, orc)
		for k in Meta.OVERCLOCK_TOKENS_MAX:
			_diamond(560.0 + k * 18.0, y - 2.0, 5.0, Color(0.25, 0.2, 0.25) if k >= Meta.overclock_tokens else ocol)
	y += row_h
	# #22: REROLL STOCK row (shop index nidx + 2) — advance the rotating sales
	var rvis: bool = y - 21.0 >= view_top - 4.0 and y + 24.0 <= view_bot + 8.0
	if rvis:
		var ridx := nidx + 2
		_hot_add(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), {"list": "shop", "index": ridx})
		var rsel: bool = (ridx == game.shop_index)
		var rcol := Color(0.5, 0.95, 0.7)
		if rsel:
			var rband := Color(0.0, 0.08, 0.05)
			rband.a = 0.55
			draw_rect(Rect2(170.0, y - 21.0, float(Game.WIDTH) - 340.0, row_h), rband)
			_diamond(160.0, y, 6.0, rcol)
			_diamond(float(Game.WIDTH) - 160.0, y, 6.0, rcol)
		var rnc := Color(1.0, 1.0, 1.0) if rsel else Color(0.88, 0.92, 1.0)
		draw_string(f, Vector2(192.0, y - 2.0), "REROLL STOCK", HORIZONTAL_ALIGNMENT_LEFT, 320, 18, rnc)
		draw_string(f, Vector2(192.0, y + 16.0), "rotates the sale rows  ·  rotation %d" % Meta.shop_rotation, HORIZONTAL_ALIGNMENT_LEFT, 370, 13, Color(0.6, 0.7, 0.85))
		var rafford: bool = Meta.essence >= Meta.SHOP_REROLL_PRICE
		var rrc := Color(1.0, 0.85, 0.3) if rafford else Color(0.9, 0.4, 0.4)
		_right(f, 792.0, y - 2.0, "BUY  %d" % Meta.SHOP_REROLL_PRICE, 16, rrc)
	y += row_h
	# Scroll thumb: the list always overflows at 12 upgrades, but keep it honest
	if content_bot > view_bot:
		var span := view_bot - view_top
		var frac := span / maxf(1.0, content_bot - view_top + 40.0)
		var th := maxf(36.0, span * frac)
		var ty := view_top + (span - th) * clampf(game.shop_scroll / maxf(1.0, content_bot - view_bot), 0.0, 1.0)
		draw_rect(Rect2(float(Game.WIDTH) - 16.0, view_top, 4.0, span), Color(1.0, 1.0, 1.0, 0.07))
		draw_rect(Rect2(float(Game.WIDTH) - 16.0, ty, 4.0, th), Color(0.0, 0.8, 1.0, 0.45))
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, float(Game.HEIGHT) - 34.0, "%s/%s  select      %s / %s  buy      %s / ESC  back" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("move_right"), Controls.key_label("confirm"), Controls.key_label("hangar")], 18, c)

func _draw_menu_slots(is_load: bool) -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.003)
	var title := Color(0.0, 1.0, 1.0)
	title.a = pulse
	_draw_title(f, cx)
	var heading := "LOAD GAME  -  restore a saved run" if is_load else "SAVE GAME  -  store this run in a slot"
	_center(f, cx, 132.0, heading, 16, Color(0.7, 0.8, 1.0))
	var y := 196.0
	var row_h := 42.0
	var sel: int = game.tree_index
	for i in game.TREE_N:
		var row: Dictionary = game._tree_row(i)
		var kind: String = row["kind"]
		var is_sub: bool = kind == "autosave"
		var is_slot: bool = kind == "slot"
		var is_sel: bool = i == sel
		var indent := 40.0 if is_sub else 0.0
		# the general lane is a top-level row: give it a little breathing room
		if kind == "general" and i > 0:
			y += 16.0
		_hot_add(Rect2(150.0 + indent, y - 16.0, float(Game.WIDTH) - 300.0 - indent, row_h - 6.0), {"list": "slots", "index": i})
		if is_sel:
			var band := Color(0.0, 0.0, 0.09)
			band.a = 0.55
			draw_rect(Rect2(150.0 + indent, y - 16.0, float(Game.WIDTH) - 300.0 - indent, row_h - 6.0), band)
			_diamond(158.0 + indent, y - 2.0, 6.0, Color(0.0, 1.0, 1.0))
			_diamond(float(Game.WIDTH) - 158.0, y - 2.0, 6.0, Color(0.0, 1.0, 1.0))
		var summary: Dictionary
		var label := ""
		if is_slot:
			summary = Meta.slot_summary(row["slot"])
			label = "SAVE %d" % row["slot"]
		else:
			summary = Meta.autosave_summary(row["lane"])
			if kind == "general":
				label = "AUTOSAVE - general (unsaved runs)"
			else:
				label = "|  AUTOSAVE"
		var confirm_load: bool = is_sel and is_load and game.confirm_opt == "load"
		var confirm_del: bool = is_sel and game.confirm_opt == "delete"
		var empty: bool = summary.get("empty", true)
		var base := Color(0.5, 0.6, 0.7)
		if empty:
			base = Color(0.45, 0.52, 0.62)
		elif is_sel:
			if confirm_load:
				base = Color(1.0, 0.6, 0.3)
			elif confirm_del:
				base = Color(1.0, 0.4, 0.4)
			else:
				base = Color(1.0, 1.0, 1.0)
		else:
			base = Color(0.85, 0.9, 1.0) if is_slot else Color(0.7, 0.78, 0.92)
		draw_string(f, Vector2(196.0 + indent, y - 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, 340, 17 if is_sub else 18, base)
		var detail := ""
		if confirm_load:
			detail = "PRESS AGAIN TO CONFIRM LOAD"
		elif confirm_del:
			detail = "PRESS AGAIN TO DELETE"
		elif empty:
			detail = "(empty)"
		else:
			detail = "LV %d   SCORE %d   -   %s%s" % [summary["level"], summary["score"], _time_ago(summary["timestamp"]), "   (BACKUP)" if summary.get("backup", false) else ""]
		draw_string(f, Vector2(560.0 + indent, y - 2.0), detail, HORIZONTAL_ALIGNMENT_LEFT, 380, 13, Color(0.6, 0.7, 0.85))
		y += row_h
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	var action := "load" if is_load else "save"
	_center(f, cx, y + 18.0, "%s/%s  select      %s  %s      %s  delete saves      %s / ESC  back" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm"), action, Controls.key_label("delete"), Controls.key_label("hangar")], 18, c)

# S10: the level-up sigil pulse - three staggered rings bloom outward from the
# ship and six gold spokes spin as they fade. Pure overlay under the HUD
# panels; the sim never sees it. Arena coords == draw coords (the HUD is
# stretched over the 1:1 world render), so the ship's own position anchors it.
func _draw_level_pulse() -> void:
	if level_fx_t < 0.0 or game.player == null:
		return
	var k := clampf(level_fx_t / LEVEL_FX_DUR, 0.0, 1.0)
	var c: Color = game.player.ship_color()
	var ctr: Vector2 = game.player.position
	var a := minf(k / 0.12, 1.0) * (1.0 - k)
	for i in 3:
		var kk := clampf(k * 1.25 - float(i) * 0.14, 0.0, 1.0)
		var r := lerpf(14.0, 120.0, 1.0 - pow(1.0 - kk, 2.2))
		draw_arc(ctr, r, 0.0, TAU, 48,
				Color(c.r, c.g, c.b, 0.75 * a * (1.0 - kk * 0.6)), 2.0, true)
	var spin := k * 2.4
	for s in 6:
		var ang := spin + TAU * float(s) / 6.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(ctr + d * (6.0 + 26.0 * k), ctr + d * (12.0 + 40.0 * k),
				Color(1.0, 0.85, 0.35, 0.8 * a), 2.0)

# D2 F1: bottom-left AEGIS row geometry (shared by the HUD draw + tests).
# Hexes start at x=90, 18 px apart; overshield hexes stack right after the
# shield hexes; SLAM label + recharge bar sit clear of the LAST hex, so 3+
# pips (or an overshield buffer) can never cover the "SL" text or the bar.
const AEGIS_HEX_X0 := 90.0
const AEGIS_HEX_STEP := 18.0
const AEGIS_HEX_R := 6.5
const SLAM_LABEL_W := 34.0
const AEGIS_BAR_GAP := 44.0

func aegis_row_layout(shield_max: int, overshield: int) -> Dictionary:
	var n: int = maxi(1, shield_max) + maxi(0, overshield)
	var hex_end: float = AEGIS_HEX_X0 + float(n - 1) * AEGIS_HEX_STEP + AEGIS_HEX_R
	var slam_x: float = hex_end + 9.5
	return {"hex_end": hex_end, "slam_x": slam_x, "slam_end": slam_x + SLAM_LABEL_W,
		"bar_x": slam_x + AEGIS_BAR_GAP, "bar_w": 40.0}

func _draw_game() -> void:
	# #30: clean-shot minimal HUD (F10) hides the whole gameplay HUD overlay
	if game.minimal_hud:
		return
	var f := ThemeDB.fallback_font
	var p: Player = game.player
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var gold := Color(1.0, 0.84, 0.35)
	var cyan := Color(0.45, 0.92, 1.0)
	var lbl := Color(0.55, 0.85, 1.0)
	# S10: level-up sigil pulse rides UNDER the panels (drawn first)
	_draw_level_pulse()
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
	_gr(f, w - 16.0, 38.0, "HI-SCORE:  %s" % _fmt(shown_high_score()), 20, Color(0.95, 0.97, 1.0), cyan)
	_draw_radar(w - 70.0, 114.0, 58.0)
	_draw_run_track(f, w)   # B13: top-center "where am I in the run" timeline
	_right(f, w - 16.0, 186.0, Game.mode_name() + ("  +OC" if Game.overclock else "") + (("  OC×%d" % Game.overclock_tokens) if Game.overclock_tokens > 0 else ""), 13, Game.mode_color())
	_right(f, w - 16.0, 204.0, Game.diff_name(), 13, Game.diff_color())
	if game.daily_mode:
		var dtag := ("DAILY %s  \u00b7  GHOST %d" % [game.daily_date(), int(game.daily_ghost_score)]) if bool(game.daily_ghost_on) else ("DAILY %s  \u00b7  NO GHOST" % game.daily_date())
		_right(f, w - 16.0, 222.0, dtag, 12, Color(0.55, 0.85, 1.0))
	# --- left column: active effect chips under the score panel ---
	var ey := 124.0
	if p.invincible > 0:
		draw_string(f, Vector2(12, ey), "INVINCIBLE  %ds" % int(ceil(float(p.invincible) / 60.0)), HORIZONTAL_ALIGNMENT_LEFT, 300, 14, Color(1.0, 0.6, 1.0))
		ey += 19.0
	if p.speed_boost > 0:
		draw_string(f, Vector2(12, ey), "SPEED  %ds" % int(ceil(float(p.speed_boost) / 60.0)), HORIZONTAL_ALIGNMENT_LEFT, 300, 14, Color(0.3, 1.0, 0.5))
	# --- bottom-left panel: aegis / deflector / weapon / level (compact slab) ---
	var py := h - 80.0
	# R1: deflector is now a panel ROW between AEGIS and WEAPON (2026-12-14,
	# user ask: "right above weapon") — amber = the hold-RMB front shield.
	# Row grid: baselines py+14 / py+32 / py+50 / py+68 on both sides.
	draw_string(f, Vector2(16, py + 32), "DEFLECTOR", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var defl_up: bool = p.deflector_up()
	var dcol := Color(1.0, 0.72, 0.25)
	if defl_up:
		dcol = dcol.lerp(Color.WHITE, 0.35 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.02))
	var df := clampf(float(p.proj_hp) / float(maxi(1, p.proj_max)), 0.0, 1.0)
	if defl_up and p.proj_hp < 1.0:
		# about to burn out — flash the bar red-white
		var warn := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.025)
		dcol = dcol.lerp(Color(1.0, 0.25, 0.2), warn)
	_bar(104.0, py + 23.0, 150.0, 9.0, df, dcol)
	var khint := Color(0.45, 0.6, 0.8) if not defl_up else Color(1.0, 0.85, 0.5)
	draw_string(f, Vector2(262.0, py + 32), "HOLD " + Controls.key_label("shield"), HORIZONTAL_ALIGNMENT_LEFT, 120, 12, khint)
	draw_string(f, Vector2(16, py + 14), "AEGIS", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var arow: Dictionary = aegis_row_layout(p.shield_max, p.overshield)
	for i in p.shield_max:
		var filled: bool = i < p.shield_hp
		var hc := Color(0.15, 0.4, 0.6) if not filled else Color(0.2, 0.8, 1.0)
		_hex(AEGIS_HEX_X0 + float(i) * AEGIS_HEX_STEP, py + 9.0, AEGIS_HEX_R, hc, filled)
	# B11: overshield buffer — white-blue hexes stack right after the shield pips
	for i in p.overshield:
		_hex(AEGIS_HEX_X0 + float(p.shield_max + i) * AEGIS_HEX_STEP, py + 9.0, AEGIS_HEX_R, Color(0.75, 0.95, 1.0), true)
	# B11 part 2: shield-slam armed light — brightens once the AEGIS is full
	# AND the stamina price is affordable; the release of the shield key then
	# detonates the ring. Dim grey = not armed.
	var slam_armed: bool = p.shield_hp >= p.shield_max and p.stamina >= game.SLAM_STAMINA_COST
	var scol := Color(0.5, 0.9, 1.0) if slam_armed else Color(0.3, 0.35, 0.42)
	if slam_armed:
		scol = scol.lerp(Color.WHITE, 0.25 + 0.2 * sin(float(Time.get_ticks_msec()) * 0.008))
	draw_string(f, Vector2(float(arow["slam_x"]), py + 14.0), "SLAM", HORIZONTAL_ALIGNMENT_LEFT, 60, 12, scol)
	if p.shield_hp < p.shield_max:
		var rc := clampf(float(p.shield_recharge) / float(p.shield_recharge_max), 0.0, 1.0)
		_bar(float(arow["bar_x"]), py + 3.0, float(arow["bar_w"]), 9.0, rc, Color(0.3, 0.9, 0.6))
	draw_string(f, Vector2(16, py + 50), "WEAPON", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var wname := "DEFAULT BLASTER"
	if Meta.equipped_weapon != "" and Game.BOSS_WEAPONS.has(Meta.equipped_weapon):
		wname = str(Game.BOSS_WEAPONS[Meta.equipped_weapon]["name"]).to_upper()
	var maxed := p.weapon_level >= 3
	if maxed:
		wname += " [MAX]"
	var wcol := gold if maxed else Color(0.85, 0.9, 1.0)
	# R5b: the equipped boss weapon is the SECONDARY (default E) — the line
	# shows its key, remaining cells, and dry state right on the name
	if p.equipped_weapon != "" and Game.BOSS_WEAPONS.has(p.equipped_weapon):
		var cells := Meta.fuel_count(p.equipped_weapon)
		var fcol: Color = Game.BOSS_WEAPONS[p.equipped_weapon]["color"]
		wname += "  [%s] ×%d" % [Controls.binding_names("secondary"), cells]
		if cells <= 0:
			wname += " DRY"
			fcol = Color(0.9, 0.45, 0.35)
		else:
			wcol = fcol
		# R5c: charge meter — fills while the secondary is held, white +
		# RELEASE prompt at full (that release spends CHARGE_COST cells)
		if game.sec_charging:
			var cf := clampf(game.sec_charge, 0.0, 1.0)
			_bar(354.0, py + 41.0, 74.0, 8.0, cf, Color(1.0, 0.85, 0.3) if cf < 1.0 else Color(1.0, 1.0, 1.0))
			if cf >= 1.0:
				var rg := Color(1.0, 0.95, 0.6)
				rg.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.02)
				draw_string(f, Vector2(432.0, py + 49.0), "RELEASE", HORIZONTAL_ALIGNMENT_LEFT, 90, 11, rg)
	_gs(f, Vector2(86, py + 50), wname, 13, wcol, wcol)
	for i in 3:
		var wf: bool = i < p.weapon_level
		_pip(254.0 + i * 18.0, py + 45.0, 5.5, Color(0.2, 0.2, 0.3) if not wf else Color(1.0, 1.0, 0.0), wf)
	draw_string(f, Vector2(16, py + 68), "LV %d" % p.level, HORIZONTAL_ALIGNMENT_LEFT, 120, 15, gold)
	var xp_f := clampf(float(p.xp) / float(p.xp_to_next), 0.0, 1.0)
	_bar(74.0, py + 58.0, 140.0, 10.0, xp_f, cyan)
	draw_string(f, Vector2(222, py + 68), "%d/%d" % [p.xp, p.xp_to_next], HORIZONTAL_ALIGNMENT_LEFT, 110, 12, Color(0.7, 0.8, 1.0))
	# R6: phase-shift charges — violet diamonds; the thin bar shows active time
	var ph_on: bool = p.phase_timer > 0.0
	var ph_lbl := Color.WHITE if ph_on else Color(0.75, 0.5, 1.0)
	draw_string(f, Vector2(352.0, py + 68), "PHASE", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, ph_lbl)
	for i in p.phase_max:
		var phf: bool = i < p.phase_charges
		_pip(412.0 + i * 16.0, py + 64.0, 5.0, Color(0.25, 0.2, 0.35) if not phf else Color(0.75, 0.5, 1.0), phf)
	if ph_on:
		_bar(462.0, py + 59.0, 44.0, 9.0, clampf(p.phase_timer / p.PHASE_DUR, 0.0, 1.0), Color(0.75, 0.5, 1.0))
	else:
		# #11: graze meter fills toward the next phase charge
		_bar(462.0, py + 59.0, 44.0, 9.0, clampf(p.graze_meter / float(Game.GRAZE_NEED), 0.0, 1.0), Color(0.55, 0.4, 0.85))
	# NUKE stock (2026-12-14, user request): gold pips + the live detonate key,
	# right of PHASE on the same row. Dim grey when the hold is empty - the key
	# still answers the press with a "buy one in the ARSENAL" toast, so the
	# button is never a dead input.
	var nk_have: bool = Meta.nuke_stock > 0
	draw_string(f, Vector2(520.0, py + 68), "NUKE", HORIZONTAL_ALIGNMENT_LEFT, 60, 13, Color(1.0, 0.85, 0.3) if nk_have else Color(0.4, 0.4, 0.45))
	for i in Meta.NUKE_MAX:
		var nk: bool = i < Meta.nuke_stock
		_pip(574.0 + i * 14.0, py + 64.0, 5.0, Color(0.3, 0.25, 0.12) if not nk else Color(1.0, 0.85, 0.3), nk)
	draw_string(f, Vector2(620.0, py + 68), "[%s]" % Controls.key_label("nuke"), HORIZONTAL_ALIGNMENT_LEFT, 44, 13, Color(0.8, 0.8, 0.85))
	# PILOT SKILL cooldown pip (PS owed polish, 2026-12-19): right of NUKE on the
	# LV row. Violet bar refills over Game.PILOT_SKILL_CD_FRAMES; gold READY tag
	# + white pulse at full, mirroring the CHRONO treatment. Live skill key shown.
	var sk_f := 1.0 - clampf(float(p.skill_cd) / float(Game.PILOT_SKILL_CD_FRAMES), 0.0, 1.0)
	var sk_ready := p.skill_cd <= 0
	var skc := Color(0.8, 0.5, 1.0)
	if sk_ready:
		skc = Color(0.85, 0.65, 1.0).lerp(Color.WHITE, 0.3 + 0.2 * sin(float(Time.get_ticks_msec()) * 0.02))
	draw_string(f, Vector2(690.0, py + 68), "SKILL", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, lbl if not sk_ready else Color(0.85, 0.75, 1.0))
	_bar(756.0, py + 59.0, 120.0, 9.0, sk_f, skc)
	if sk_ready:
		var srg := gold
		srg.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
		_right(f, 940.0, py + 68.0, "READY", 12, srg)
	draw_string(f, Vector2(952.0, py + 68), "[%s]" % Controls.key_label("skill"), HORIZONTAL_ALIGNMENT_LEFT, 44, 13, Color(0.8, 0.8, 0.85))
	# THRUSTER gauge (2026-12-14): hover fuel — right-side panel ROW between
	# LIVES and CHRONO (user ask: "right above chrono"), mirroring DEFLECTOR
	# on the left. Cyan = available, white pulse = burning, red = too low.
	var tfrac := clampf(p.thrust_gauge / p.THRUST_MAX, 0.0, 1.0)
	var tcol := Color(0.4, 0.85, 1.0)
	if p.thrusting:
		tcol = tcol.lerp(Color.WHITE, 0.25 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.03))
	elif tfrac * p.THRUST_MAX < p.THRUST_MIN:
		tcol = tcol.lerp(Color(1.0, 0.35, 0.25), 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02))
	_bar(w - 166.0, py + 23.0, 150.0, 9.0, tfrac, tcol)
	_right(f, w - 174.0, py + 32.0, "THRUSTER", 13, lbl)
	_right(f, w - 254.0, py + 32.0, "3x TAP: SLAM", 12, Color(0.45, 0.6, 0.8))
	# --- bottom-right panel: lives / chrono / stamina (compact slab) ---
	var qx := w - 232.0
	# #14: last-life adrenaline aura readout — hot red label + tag
	var adr: bool = game.adrenaline_active() if game.has_method("adrenaline_active") else false
	var lcol: Color = Color(1.0, 0.35, 0.25) if adr else lbl
	draw_string(f, Vector2(qx + 6, py + 14), "LIVES", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lcol)
	for i in game.lives:
		_tri(qx + 72.0 + i * 20.0, py + 9.0, 7.0, Color(1.0, 0.45, 0.3) if adr else Color(0.75, 0.95, 1.0))
	if adr:
		draw_string(f, Vector2(qx + 6, py + 32), "ADRENALINE", HORIZONTAL_ALIGNMENT_LEFT, 110, 11, lcol)
	draw_string(f, Vector2(qx + 6, py + 50), "CHRONO", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, lbl)
	var ch_f := clampf(float(p.chrono) / float(p.chrono_max), 0.0, 1.0)
	var chc := Color(0.35, 0.75, 1.0)
	if game.chrono_active:
		chc = chc.lerp(Color.WHITE, 0.4 + 0.2 * sin(float(Time.get_ticks_msec()) * 0.02))
	_bar(qx + 68.0, py + 41.0, 148.0, 9.0, ch_f, chc)
	if ch_f >= 0.999:
		var rg := gold
		rg.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
		_right(f, qx + 220.0, py + 50.0, "READY", 12, rg)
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
		var bname: String = str(game.boss.boss_name)
		if game.boss.affixes.size() > 0:
			bname += "  [" + game.boss.affix_names() + "]"   # #16 NG+ affix tag
		_gc(f, w / 2.0, 44.0, bname, 18, Color(1.0, 0.55, 0.4), gold)
		var bcol := Color(1.0, 0.0, 1.0).lerp(Color(1, 1, 0), 1.0 - bf)
		_bar(w / 2.0 - 250.0, 54.0, 500.0, 6.0, bf, bcol)
		_diamond(w / 2.0 - 258.0, 57.0, 4.0, bcol)
		_diamond(w / 2.0 + 258.0, 57.0, 4.0, bcol)
	# duo fights: a second bar stacked under the primary one
	if game.boss2:
		var b2f := clampf(float(game.boss2.hp) / float(game.boss2.max_hp), 0.0, 1.0)
		var bname2: String = str(game.boss2.boss_name)
		if game.boss2.affixes.size() > 0:
			bname2 += "  [" + game.boss2.affix_names() + "]"
		_gc(f, w / 2.0, 70.0, bname2, 18, Color(1.0, 0.55, 0.4), gold)
		var b2col := Color(1.0, 0.0, 1.0).lerp(Color(1, 1, 0), 1.0 - b2f)
		_bar(w / 2.0 - 250.0, 80.0, 500.0, 6.0, b2f, b2col)
		_diamond(w / 2.0 - 258.0, 83.0, 4.0, b2col)
		_diamond(w / 2.0 + 258.0, 83.0, 4.0, b2col)
	# #16: boss entrance name-card (below the boss bars, above the field)
	_draw_boss_card()
	# #17: pacing debug overlay (F3), top-left under the run track
	_draw_pacing_debug()

# #16: boss entrance name-card. Gold glass plate under the boss bars: big boss
# name (with NG+ affix tag) + the drop weapon line. Fades in, holds, fades out;
# slides in from the left during the first 10%.
func _draw_boss_card() -> void:
	if game.boss_card_t <= 0.0 or game.boss_card_name == "":
		return
	var a: float = game.boss_card_alpha()
	if a <= 0.0:
		return
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	var slide: float = (1.0 - game.boss_card_slide()) * -36.0
	var cy := 152.0
	var col: Color = game.boss_card_col
	draw_rect(Rect2(cx - 260.0 + slide, cy - 38.0, 520.0, 76.0), Color(0.02, 0.02, 0.06, 0.62 * a))
	var lc := col
	lc.a = a * 0.75
	draw_line(Vector2(cx - 240.0 + slide, cy - 38.0), Vector2(cx + 240.0 + slide, cy - 38.0), lc, 2.0)
	draw_line(Vector2(cx - 240.0 + slide, cy + 38.0), Vector2(cx + 240.0 + slide, cy + 38.0), lc, 2.0)
	_diamond(cx - 240.0 + slide, cy - 38.0, 4.0, lc)
	_diamond(cx + 240.0 + slide, cy - 38.0, 4.0, lc)
	_diamond(cx - 240.0 + slide, cy + 38.0, 4.0, lc)
	_diamond(cx + 240.0 + slide, cy + 38.0, 4.0, lc)
	var nc := col
	nc.a = a
	_center(f, cx + slide, cy - 5.0, game.boss_card_name, 30, nc)
	if game.boss_card_sub != "":
		var sc := Color(0.78, 0.86, 1.0)
		sc.a = a * 0.9
		_center(f, cx + slide, cy + 25.0, game.boss_card_sub, 13, sc)

# #17: pacing debug overlay (toggle with F3). Small monospace-style readout at
# the top-left under the run track: wave/score/boss distance, field counts, the
# difficulty band and live spawn interval, director timer, world speed.
func _draw_pacing_debug() -> void:
	if not game.pacing_debug:
		return
	var f := ThemeDB.fallback_font
	var lines: Array = game.pacing_debug_lines()
	var x := 16.0
	var y0 := 132.0
	var h := 12.0 + 17.0 * float(lines.size())
	draw_rect(Rect2(x - 6.0, y0 - 16.0, 452.0, h), Color(0.0, 0.02, 0.06, 0.74))
	var i := 0
	for ln in lines:
		var c := Color(1.0, 0.85, 0.35) if i == 0 else Color(0.7, 1.0, 0.85)
		draw_string(f, Vector2(x, y0 + 17.0 * float(i)), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
		i += 1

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
		# B6 part 2: an ascended run wears its NG+ level next to the LV
		var ng_tag := "   \u00b7   NG+%d" % Meta.ng_plus if Meta.ng_plus > 0 else ""
		_center(f, cx, y, "LV %d%s   \u00b7   SCORE %d   \u00b7   run autosaved" % [p.level, ng_tag, game.score], 15, Color(0.55, 0.7, 0.9))
	var labels := {
		"resume": ["RESUME", "back to the fight"],
		"save": ["SAVE GAME", "store this run in a slot"],
		"load": ["LOAD GAME", "restore a saved run  -  overwrites this one"],
		"new_game": ["NEW GAME", "abandon this run and start fresh"],
		"ascend": ["ASCEND", "prestige: keep the profile  -  raise the baseline (lv %d+)" % Game.NG_FROM_LEVEL],
		"options": ["OPTIONS", "graphics: bloom / nebulae / shake / particles / fps"],
	}
	_draw_option_rows(game.pause_options(), labels, 288.0, 46.0, "pause")
	var c := Color(1.0, 1.0, 1.0)
	c.a = pulse
	_center(f, cx, 548.0, "%s/%s  select      %s  confirm      %s  hangar (equipment)" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm"), Controls.key_label("hangar")], 17, c)
	# D2 F4: list the live pause bindings (ESC / P) instead of repeating ESC
	_center(f, cx, 576.0, "%s  resume      %s  fullscreen" % [Controls.binding_names("pause"), Controls.key_label("fullscreen")], 14, Color(0.6, 0.7, 0.85))

# --- graphics settings overlay: drawn by settings_ui.gd (#4 extraction, 2026-12-16) ---
func _draw_settings() -> void:
	if game != null and game.settings_ui != null:
		game.settings_ui.draw_settings(self)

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
		_hot_add(Rect2(170.0, y - 22.0, float(Game.WIDTH) - 340.0, 48.0), {"list": "weapons", "index": i})
		var sel: bool = (i == game.weapon_menu_index)
		var equipped: bool = (Meta.equipped_weapon == wid)
		
		var label: String = "DEFAULT BLASTER" if wid == "" else str(Game.BOSS_WEAPONS[wid]["name"])
		var desc: String = "standard spread fire" if wid == "" else str(Game.BOSS_WEAPONS[wid]["desc"])
		# R5b: boss weapons are the SECONDARY (default E) — say so on the row
		if wid != "":
			desc = "[%s] %s" % [Controls.binding_names("secondary"), desc]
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
	_center(f, cx, y + 18.0, "%s/%s  select      %s  equip" % [Controls.key_label("move_up"), Controls.key_label("move_down"), Controls.key_label("confirm")], 18, c)
	_center(f, cx, y + 44.0, "H / ESC  back to hangar", 14, Color(0.6, 0.7, 0.85))

# #23: rows shown in the end-of-run summary panel (label -> value text).
func run_summary_rows(sum: Dictionary) -> Array:
	var rows: Array = []
	rows.append(["KILLS", str(int(sum.get("kills", 0)))])
	rows.append(["BOSSES", str(int(sum.get("bosses", 0)))])
	rows.append(["WAVE", str(int(sum.get("wave", 1)))])
	rows.append(["SHARDS", str(int(sum.get("shards", 0)))])
	rows.append(["ESSENCE", "+%d" % int(sum.get("essence", 0))])
	var secs := maxi(0, int(sum.get("time", 0)))
	rows.append(["TIME", "%d:%02d" % [secs / 60, secs % 60]])
	rows.append(["BEST CHAIN", str(int(sum.get("combo", 0)))])
	rows.append(["NEW ACHIEVEMENTS", str(int(sum.get("unlocks", 0)))])
	return rows

# #23: map a score history into plot points inside rect (oldest left, newest
# right). Flat histories sit on the vertical centre; one sample is a point.
func sparkline_points(rect: Rect2, hist: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := hist.size()
	if n <= 0:
		return pts
	var lo := 1e18
	var hi := -1e18
	for v in hist:
		var fv := float(int(v))
		lo = minf(lo, fv)
		hi = maxf(hi, fv)
	var span := hi - lo
	for i in n:
		var x := rect.position.x
		if n > 1:
			x = rect.position.x + rect.size.x * float(i) / float(n - 1)
		var y := rect.position.y + rect.size.y * 0.5
		if span > 0.0:
			y = rect.end.y - rect.size.y * (float(int(hist[i])) - lo) / span
		pts.append(Vector2(x, y))
	return pts

func _draw_sparkline(f: Font, rect: Rect2, hist: Array, col: Color) -> void:
	draw_rect(rect, Color(0.0, 0.02, 0.06, 0.75))
	for g in range(1, 4):
		var gy := rect.position.y + rect.size.y * float(g) / 4.0
		draw_line(Vector2(rect.position.x, gy), Vector2(rect.end.x, gy), Color(0.25, 0.35, 0.55, 0.28), 1.0)
	draw_rect(rect, Color(0.3, 0.45, 0.7, 0.55), false, 1.5)
	var pts := sparkline_points(rect, hist)
	if pts.size() >= 2:
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.25), 5.0, true)
		draw_polyline(pts, col, 2.0, true)
	if pts.size() >= 1:
		var tip: Vector2 = pts[pts.size() - 1]
		_diamond(tip.x, tip.y, 4.0, col)
	var lo := 0
	var hi := 0
	if hist.size() > 0:
		lo = int(hist[0])
		hi = lo
		for v in hist:
			lo = mini(lo, int(v))
			hi = maxi(hi, int(v))
	draw_string(f, Vector2(rect.position.x, rect.position.y - 6.0), "LOW %d   HIGH %d" % [lo, hi], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, 11, Color(0.55, 0.7, 0.9))

func _draw_gameover() -> void:
	var f := ThemeDB.fallback_font
	var cx := float(Game.WIDTH) / 2.0
	draw_rect(Rect2(0, 0, Game.WIDTH, Game.HEIGHT), Color(0.0, 0.0, 0.05, 0.62))
	var t := Color(1.0, 0.2, 0.3)
	t.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.004)
	_center(f, cx, 92.0, "S H I P   L O S T", 44, t)
	var mode_tag := Game.mode_name() + (" +OC" if Game.overclock else "") + ((" OC×%d" % Game.overclock_tokens) if Game.overclock_tokens > 0 else "")
	if game.daily_mode:
		mode_tag += "  \u00b7  DAILY " + game.daily_date()
	_center(f, cx, 166.0, "SCORE  %d   [%s \u00b7 %s]" % [game.score, Game.diff_name(), mode_tag], 24, Color.WHITE)
	# #23: personal-best toast - slides in under the title, gold border, fades out
	if game.pb_toast_t > 0.0 or new_record:
		var ptxt: String = game.pb_toast_text
		if ptxt == "":
			ptxt = "NEW PERSONAL BEST  %d" % game.score
		var dur: float = maxf(0.001, game.pb_toast_dur)
		var left: float = clampf(game.pb_toast_t, 0.0, dur)
		var shown: float = dur - left
		var a: float = clampf(shown / 0.25, 0.0, 1.0) * clampf(left / 0.35, 0.0, 1.0)
		if game.pb_toast_t <= 0.0:
			a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006)
		var slide := -12.0 * (1.0 - clampf(shown / 0.25, 0.0, 1.0))
		var tw: float = f.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 56.0
		var tr := Rect2(cx - tw * 0.5, 120.0 + slide, tw, 30.0)
		var gold := Color(1.0, 0.85, 0.3)
		draw_rect(tr, Color(0.16, 0.11, 0.02, 0.9 * a))
		draw_rect(tr, Color(gold.r, gold.g, gold.b, 0.85 * a), false, 2.0)
		_center(f, cx, 141.0 + slide, ptxt, 16, Color(gold.r, gold.g, gold.b, a))
	# #23: end-of-run summary panel + score sparkline
	var sum: Dictionary = game.last_run_summary
	if sum.is_empty():
		sum = {
			"kills": int(Rec.run.get("kills_run", 0)),
			"bosses": game.boss_count,
			"wave": maxi(game.level, int(Rec.run.get("level_peak", 0))),
			"shards": int(Rec.run.get("shards", 0)),
			"essence": game.last_essence_earned,
			"time": game.run_seconds,
			"combo": maxi(game.combo_max, int(Rec.run.get("combo_peak", 0))),
			"unlocks": Rec.run_unlocked.size(),
			"hist": game.score_hist,
		}
	var px := cx - 470.0
	var py := 194.0
	var pw := 940.0
	var ph := 326.0
	draw_rect(Rect2(px, py, pw, ph), Color(0.02, 0.04, 0.10, 0.86))
	draw_rect(Rect2(px, py, pw, ph), Color(0.32, 0.48, 0.72, 0.6), false, 2.0)
	_center(f, px + 240.0, py + 26.0, "RUN SUMMARY", 16, Color(0.55, 0.82, 1.0))
	var rows: Array = run_summary_rows(sum)
	var lx := px + 30.0
	var col_w := 220.0
	for i in rows.size():
		var col := i % 2
		var row_i := i / 2
		var bx := lx + float(col) * col_w
		var ry := py + 66.0 + float(row_i) * 44.0
		draw_string(f, Vector2(bx, ry), str(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, col_w - 14.0, 12, Color(0.55, 0.68, 0.86))
		draw_string(f, Vector2(bx, ry + 20.0), str(rows[i][1]), HORIZONTAL_ALIGNMENT_LEFT, col_w - 14.0, 19, Color(0.95, 0.98, 1.0))
	_center(f, px + 240.0, py + 272.0, "+%d ESSENCE   \u00b7   TOTAL %d" % [int(sum.get("essence", 0)), Meta.essence], 14, Color(0.5, 0.85, 1.0))
	_center(f, px + 240.0, py + 300.0, "BEST SCORE  %d" % maxi(int(sum.get("prev_best", 0)), int(sum.get("score", game.score))), 13, Color(0.65, 0.75, 0.9))
	_center(f, px + 710.0, py + 26.0, "SCORE OVER TIME", 16, Color(0.55, 0.82, 1.0))
	var grect := Rect2(px + 520.0, py + 74.0, 390.0, 190.0)
	var hist_v = sum.get("hist", game.score_hist)
	var hist_arr: Array = hist_v if typeof(hist_v) == TYPE_ARRAY else game.score_hist
	_draw_sparkline(f, grect, hist_arr, Color(0.35, 0.95, 1.0))
	var secs := maxi(0, int(sum.get("time", 0)))
	draw_string(f, Vector2(grect.position.x, grect.end.y + 18.0), "0:00", HORIZONTAL_ALIGNMENT_LEFT, 80.0, 11, Color(0.55, 0.68, 0.86))
	draw_string(f, Vector2(grect.end.x - 80.0, grect.end.y + 18.0), "%d:%02d" % [secs / 60, secs % 60], HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 11, Color(0.55, 0.68, 0.86))
	_center(f, cx, 552.0, "PRESS  %s  TO  RETURN  TO  HANGAR" % Controls.key_label("confirm").to_upper(), 19, Color(0.8, 0.8, 1.0))
	_center(f, cx, 578.0, "%s  for  instant  retry" % Controls.key_label("retry").to_upper(), 15, Color(0.6, 0.7, 0.85))
	_center(f, cx, 602.0, "run  autosaved  -  recover  it  from  LOAD  GAME", 13, Color(0.55, 0.65, 0.8))
	# R6: mouse buttons mirroring the two keyboard exits (confirm -> hangar,
	# retry key -> instant retry)
	var bw := 200.0
	var bh := 32.0
	var by := 616.0
	var bx0 := cx - bw - 14.0
	var mp := to_local(game.mouse_screen)
	for b in 2:
		var act := "hangar" if b == 0 else "retry"
		var lbl := "RETURN TO HANGAR" if b == 0 else "INSTANT RETRY"
		var rect := Rect2(bx0 + float(b) * (bw + 28.0), by, bw, bh)
		var on: bool = game.mouse_seen and rect.has_point(mp)
		var bc := Color(0.3, 1.0, 1.0) if on else Color(0.35, 0.45, 0.6)
		if on:
			draw_rect(rect, Color(0.0, 0.05, 0.12, 0.8))
		draw_rect(rect, bc, false, 2.0)
		var lc := Color.WHITE if on else Color(0.75, 0.82, 0.95)
		_center(f, rect.position.x + bw / 2.0, by + 22.0, lbl, 15, lc)
		_hot_add(rect, {"act": act})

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
	_center(f, cx, 412.0, "CONTINUES LEFT   %d" % maxi(0, game.continues), 20, Color(0.6, 0.9, 1.0))
	# R4: the continue screen always states its price — free while the arcade
	# continues last, essence (charged on CONFIRM, never on GIVE UP) after.
	# A silent deduction reads as a bug, so nothing here stays silent.
	var price_line: String
	if game.continues > 0:
		price_line = "FREE   ·   +%d LIVES   ·   NEXT BUYS: %d" % [Game.CONTINUE_LIVES, Game.CONTINUE_COST * (Meta.continues_bought + 1)]
	else:
		price_line = "+%d LIVES   ·   COST \u2212%d ESSENCE (charged on CONTINUE)" % [Game.CONTINUE_LIVES, Game.CONTINUE_COST * (Meta.continues_bought + 1)]
	_center(f, cx, 431.0, price_line, 13, Color(0.95, 0.75, 0.4))
	# R6: both prompt lines are click targets (hover brightens them)
	var mp := to_local(game.mouse_screen)
	var rc := Rect2(cx - 170.0, 436.0, 340.0, 28.0)
	var rg := Rect2(cx - 170.0, 464.0, 340.0, 26.0)
	var hc: bool = game.mouse_seen and rc.has_point(mp)
	var hg: bool = game.mouse_seen and rg.has_point(mp)
	if hc:
		draw_rect(rc, Color(0.0, 0.05, 0.12, 0.8))
	_center(f, cx, 454.0, "%s    CONTINUE" % Controls.key_label("confirm"), 18, Color.WHITE if hc else Color(0.9, 0.9, 1.0))
	if hg:
		draw_rect(rg, Color(0.0, 0.05, 0.12, 0.8))
	_center(f, cx, 480.0, "%s      GIVE UP" % Controls.key_label("back"), 16, Color(0.85, 0.85, 1.0) if hg else Color(0.6, 0.6, 0.8))
	_hot_add(rc, {"act": "continue"})
	_hot_add(rg, {"act": "giveup"})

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

# --- B13: RUN TRACK (map / progression) ---------------------------------------
# The arena is single-screen, so progression gets read off a timeline instead
# of a star map: one full region cycle wide (20 cells = 10 regions x 2 waves),
# each cell tinted with the palette of the wave it represents (borrowed from
# the Background so it always matches the backdrop on screen). A needle marks
# the current wave; the bar underneath charges toward the next boss threshold;
# the right cap is the NG+ door - ASCEND READY pulses once you can ascend.
# D2 F3: true while the run-track BOSS charge row may draw (no boss bar up).
func run_track_show_boss_bar() -> bool:
	return game.boss == null and game.boss2 == null

func _draw_run_track(f: Font, w: float) -> void:
	var track_w := 420.0
	var x0 := w * 0.5 - track_w * 0.5
	var y0 := 16.0
	var cell := track_w / 20.0
	var lvl: int = game.level
	var cw: int = Game.cycle_wave(lvl)          # 1..20 needle position
	# absolute wave number under each cell (current wave + offset in cycle)
	var base_wave: int = lvl - (cw - 1)
	# region tints, duck-typed off the cached background node
	var bg_ok: bool = _bg != null and is_instance_valid(_bg) and _bg.has_method("region_color")
	for i in 20:
		var wv: int = base_wave + i
		var tint: Color = _bg.region_color(wv) if bg_ok else Color(0.3, 0.7, 0.9)
		var lit: float = 1.0 if i == cw - 1 else 0.38
		draw_rect(Rect2(x0 + float(i) * cell, y0, cell - 1.5, 8.0), Color(tint.r, tint.g, tint.b, lit))
	# needle: white tick riding the current cell
	var nx: float = x0 + float(cw - 1) * cell + cell * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(nx, y0 + 12.0), Vector2(nx - 4.0, y0 + 18.0), Vector2(nx + 4.0, y0 + 18.0)]), Color(0.95, 0.97, 1.0, 0.95))
	draw_string(f, Vector2(nx, y0 - 4.0), "LV %d" % lvl, HORIZONTAL_ALIGNMENT_CENTER, 60, 10, Color(0.85, 0.92, 1.0))
	# D2 F3: the boss-charge row (score window) draws only when NO boss bar is
	# up. A boss bar draws its name at y44 + bar at y54; the run-track row at
	# y38..46 collided with that name. Hidden during a fight, back afterwards.
	if run_track_show_boss_bar():
		var bar_w := track_w - 70.0
		var bx := x0
		var by := y0 + 22.0
		var frac: float = Game.boss_charge(game.score, game.next_boss_from, game.next_boss_score)
		var bcol := Color(0.95, 0.45, 0.35)
		draw_string(f, Vector2(bx, by + 8.0), "BOSS", HORIZONTAL_ALIGNMENT_LEFT, 40, 10, Color(0.95, 0.55, 0.45, 0.9))
		draw_rect(Rect2(bx + 38.0, by, bar_w, 5.0), Color(0.13, 0.18, 0.3, 0.85))
		draw_rect(Rect2(bx + 38.0, by, bar_w * frac, 5.0), Color(bcol.r, bcol.g, bcol.b, 0.9))
	# NG+ door on the right cap
	var chip := ""
	var ccol := Color(0.75, 0.82, 1.0)
	if Game.can_ascend(lvl):
		chip = "ASCEND READY"
		var pulse: float = 0.6 + 0.4 * sin(float(Time.get_ticks_msec()) * 0.006)
		ccol = Color(1.0, 0.85, 0.4, pulse)
	elif Meta.ng_plus >= Game.NG_MAX:
		chip = "NG+%d MAX" % Meta.ng_plus
	elif lvl >= Game.NG_FROM_LEVEL:
		chip = "NG+%d" % Meta.ng_plus
	if chip != "":
		draw_string(f, Vector2(x0 + track_w + 8.0, y0 + 10.0), chip, HORIZONTAL_ALIGNMENT_LEFT, 120, 11, ccol)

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

# The high score is not its own save: it is the best score ever recorded inside
# the save slots + the autosave. No save games -> high score 0. Re-scanned
# whenever a slot is written (or a run dies / a new game resets progress).
# The displayed value (shown_high_score) also folds in the live score.
func load_high_score() -> void:
	var best := 0
	for slot in range(1, Meta.SLOT_COUNT + 1):
		var s: Dictionary = Meta.slot_summary(slot)
		if not s.is_empty():
			best = maxi(best, int(s.get("score", 0)))
	for slot in range(1, Meta.SLOT_COUNT + 1):
		var a: Dictionary = Meta.autosave_summary(slot)
		if not a.is_empty():
			best = maxi(best, int(a.get("score", 0)))
	high_score = best

# What the menus + HUD show as the high score: the saved best, or - when no save
# game exists - the live score, so the readout grows with the current run. Once
# the live score passes the saved best it keeps climbing past it. Simple max:
# that is just how high scores work.
func shown_high_score() -> int:
	return maxi(high_score, game.score if game else 0)
