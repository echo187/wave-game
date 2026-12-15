extends SceneTree
# THRUSTER JUMP + POW! (2026-12-14):
#  - Player hop logic: try_jump gating, airborne window, jump_height arc,
#    cooldown outlasting the hop (pure; scripts loaded at runtime - autoload
#    identifiers are not statically resolvable from a -s SceneTree script)
#  - main wiring regression: the four player-hit gates consult airborne(),
#    the SPACE trigger + landing-FX block + pow collect case exist (source)
#  - POW! burst live: enemy bullets in radius vaporise, nearby enemies die,
#    far enemies untouched, HUD glyph armed
#  - POW! drop: spawn/type/colour/label
#  - Controls v3 -> v4 migration: SPACE stripped from fire only, thruster
#    defaults to SPACE, rebound fire keys survive; file backed up/restored

var fails := 0
var f := 0
var main
var kb_backup := ""
var kb_had := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-46s got %-9.4f want %-9.4f %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	# back up the player keybinds before the migration test touches them
	var path := "user://keybinds.json"
	if FileAccess.file_exists(path):
		var bfr := FileAccess.open(path, FileAccess.READ)
		if bfr != null:
			kb_backup = bfr.get_as_text()
			bfr.close()
			kb_had = true
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 2:
		run_checks()
		restore_keybinds()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)

func restore_keybinds() -> void:
	var path := "user://keybinds.json"
	if kb_had:
		var w := FileAccess.open(path, FileAccess.WRITE)
		if w != null:
			w.store_string(kb_backup)
			w.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var ct = root.get_node("Controls")
	if ct != null:
		ct._load()   # reload the restored state so the live binds are sane

func run_checks() -> void:
	var PlayerScr: GDScript = load("res://player.gd")
	var p = PlayerScr.new()

	# --- A. hop logic (pure) ------------------------------------------------
	check("try_jump first tap", p.try_jump(), true)
	check("airborne while in air", p.airborne(), true)
	check("try_jump mid-air blocked", p.try_jump(), false)
	check_near("height at takeoff", p.jump_height(PlayerScr.AIR_TIME), 0.0)
	check_near("height at landing", p.jump_height(0.0), 0.0)
	check_near("height at apex", p.jump_height(PlayerScr.AIR_TIME * 0.5), PlayerScr.HOP_PX)
	check_near("height clamped past landing", p.jump_height(-0.5), 0.0)
	check("cooldown outlasts hop", PlayerScr.AIR_CD > PlayerScr.AIR_TIME, true)
	p.free()

	# --- B. main wiring (source-level regression guard) ----------------------
	var src := ""
	var bfr := FileAccess.open("res://main.gd", FileAccess.READ)
	if bfr != null:
		src = bfr.get_as_text()
		bfr.close()
	var gates := 0
	var idx := src.find("not player.airborne()")
	while idx >= 0:
		gates += 1
		idx = src.find("not player.airborne()", idx + 1)
	check("airborne gates in main.gd", gates, 4)
	check("thruster trigger wired", src.find('just_pressed("thruster")') >= 0, true)
	check("landing FX wired", src.find("player.air_landed") >= 0, true)
	check("pow collect case wired", src.find("\n\t\t\"pow\":") >= 0, true)  # match arm in the pickup-switch, 2-tab indent

	# --- C. NUKE eruption (live, empty-stage fixtures) ------------------------
	# one enemy near, one FAR corner; two bullets near, one far — the eruption
	# is arena-wide now, so distance must not save anything
	var DartScr: GDScript = load("res://octa_dart.gd")
	var near_e = DartScr.new()
	near_e.setup(1)
	near_e.position = Vector2(400.0, 300.0)
	main.enemies.append(near_e)
	var far_e = DartScr.new()
	far_e.setup(1)
	far_e.position = Vector2(1500.0, 80.0)
	main.enemies.append(far_e)
	var EBScr: GDScript = load("res://enemy_bullet.gd")
	var eb_near = EBScr.new()
	eb_near.position = Vector2(430.0, 320.0)
	main.enemy_bullets.append(eb_near)
	var eb_far = EBScr.new()
	eb_far.position = Vector2(1500.0, 80.0)
	main.enemy_bullets.append(eb_far)

	main._pow_burst(Vector2(400.0, 300.0), 1)

	check("near enemy killed", near_e.active, false)
	check("far enemy killed too", far_e.active, false)
	check("near bullet vaporised", main.enemy_bullets.has(eb_near), false)
	check("far bullet vaporised", main.enemy_bullets.has(eb_far), false)
	# wordless: the comic glyph and any "POW" text are gone for good
	var hud_src2 := FileAccess.get_file_as_string("res://hud.gd")
	check("no HUD glyph code", hud_src2.contains("_draw_pow"), false)
	check("no pow_t state", hud_src2.contains("pow_t"), false)
	check("main never touches hud glyph", src.contains("hud.pow_burst"), false)
	check("no POW_R radius const", src.contains("POW_R"), false)

	# --- D. POW! drop ---------------------------------------------------------
	main._spawn_drop("pow", Vector2(500.0, 300.0))
	var PUScr: GDScript = load("res://powerup.gd")
	var found := false
	for pu in main.powerups.duplicate():
		if pu.type == "pow":
			found = true
			check("pow label is wordless", pu._label(), "*")
			var c: Color = pu._color()
			check("pow is yellow-ish", c.r > 0.9 and c.g > 0.7 and c.b < 0.3, true)
			main.powerups.erase(pu)
			pu.queue_free()
	check("pow drop spawned", found, true)

	# clean fixtures (eb_near was queue_free'd by the burst; don't double-free)
	near_e.free(); far_e.free(); eb_far.free()

	# --- E. controls v3 -> v4 migration ---------------------------------------
	var ct = root.get_node("Controls")
	var fake := {
		"ver": 3,
		"binds": {
			"fire": [{"kind": "key", "code": 32}, {"kind": "mouse", "code": 1},
					 {"kind": "key", "code": 66}],   # a player rebound key must survive
			"boost": [{"kind": "key", "code": 4194325}],
		}
	}
	var w := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	w.store_string(JSON.stringify(fake))
	w.close()
	ct._load()
	var fire: Array = ct.binds["fire"]
	var has_space := false
	var has_lmb := false
	var has_rebound := false
	for b in fire:
		if int(b.get("code", -1)) == 32 and str(b.get("kind", "")) == "key":
			has_space = true
		if int(b.get("code", -1)) == 1 and str(b.get("kind", "")) == "mouse":
			has_lmb = true
		if int(b.get("code", -1)) == 66:
			has_rebound = true
	check("migration: SPACE left fire", has_space, false)
	check("migration: LMB kept in fire", has_lmb, true)
	check("migration: rebound key kept", has_rebound, true)
	var thr: Array = ct.binds["thruster"]
	check("migration: thruster defaults SPACE",
		not thr.is_empty() and int(thr[0].get("code", -1)) == 32, true)
	var rf := FileAccess.open("user://keybinds.json", FileAccess.READ)
	check("saved file is ver 4", int(JSON.parse_string(rf.get_as_text()).get("ver", 0)), 4)
	rf.close()
