extends SceneTree
# #24 overclock essence sink: Overclock tokens are bought with essence in the
# hangar ARSENAL, then armed + spent at the next run start — stacking the run's
# difficulty mults for +essence gain. Covers: token mult table + stacking +
# clamp, total_mult folding (standard and hyper+OC), Meta buy spend/cap/guard,
# shop row routing (NUKE then token), start_game arm + spend, save round-trip +
# junk restore, new_game reset. user:// saves are backed up and restored.

var fails := 0
var f := 0
var main
const SAVE_FILES := ["save_1.save", "save_2.save", "save_3.save",
	"autosave_1.save", "autosave_2.save", "autosave_3.save", "autosave_4.save",
	"highscore.save",
	"save_1.save.bak", "save_2.save.bak", "save_3.save.bak",
	"autosave_1.save.bak", "autosave_2.save.bak", "autosave_3.save.bak", "autosave_4.save.bak",
	"highscore.save.bak"]
var backup := {}

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-46s %s" % [label, "OK" if cond else "**FAIL**"])

func feq(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001

func backup_user_files() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in SAVE_FILES:
		if d.file_exists(n):
			var fr := FileAccess.open("user://" + n, FileAccess.READ)
			if fr:
				backup[n] = fr.get_as_text()
				fr.close()
				d.remove(n)

func restore_user_files() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in SAVE_FILES:
		if d.file_exists(n):
			d.remove(n)
	for n in backup:
		var fw := FileAccess.open("user://" + n, FileAccess.WRITE)
		if fw:
			fw.store_string(backup[n])
			fw.close()

func _initialize() -> void:
	backup_user_files()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 3:
		run()
	elif f == 6:
		restore_user_files()
		if fails == 0:
			print("ALL PASS")
		else:
			print("%d FAILURES" % fails)
		quit(1 if fails > 0 else 0)

func run() -> void:
	var G = root.get_node("Game")
	var mt = root.get_node("Meta")
	main.set_tutorial = false

	# --- 1. token mult table: pure + stacking + clamp ---
	check("token mult table has 6 keys", G.OVERCLOCK_TOKEN_MULTS.size(), 6)
	check("game/meta token cap agree", G.OVERCLOCK_TOKENS_MAX, mt.OVERCLOCK_TOKENS_MAX)
	check_true("0 tokens: hp neutral", feq(G.overclock_token_mult("enemy_hp", 0), 1.0))
	check_true("1 token: hp = 1.15", feq(G.overclock_token_mult("enemy_hp", 1), 1.15))
	check_true("1 token: essence = 1.25", feq(G.overclock_token_mult("essence", 1), 1.25))
	check_true("2 tokens stack: hp = 1.15^2", feq(G.overclock_token_mult("enemy_hp", 2), 1.15 * 1.15))
	check_true("unknown key neutral", feq(G.overclock_token_mult("lives", 3), 1.0))
	check_true("tokens clamp at max", feq(G.overclock_token_mult("enemy_hp", 99), 1.15 * 1.15 * 1.15))
	check_true("negative tokens neutral", feq(G.overclock_token_mult("essence", -2), 1.0))

	# --- 2. total_mult folds tokens with standard/hyper+OC ---
	G.difficulty = "normal"
	G.mode = "standard"
	G.overclock = false
	G.ng_plus = 0
	G.overclock_tokens = 0
	check_true("standard 0 tok: hp 1.0", feq(G.total_mult("enemy_hp"), 1.0))
	G.overclock_tokens = 2
	check_true("standard 2 tok: hp 1.15^2", feq(G.total_mult("enemy_hp"), 1.15 * 1.15))
	check_true("standard 2 tok: essence 1.25^2", feq(G.total_mult("essence"), 1.25 * 1.25))
	check_true("standard 2 tok: spawn 0.92^2", feq(G.total_mult("spawn_rate"), 0.92 * 0.92))
	G.mode = "hyper"
	G.overclock = true
	G.overclock_tokens = 1
	check_true("hyper+OC+1tok: essence 1.5*1.3*1.25", feq(G.total_mult("essence"), 1.5 * 1.3 * 1.25))
	check_true("hyper+OC+1tok: speed 1.45*1.3*1.08", feq(G.total_mult("enemy_speed"), 1.45 * 1.3 * 1.08))
	G.mode = "standard"
	G.overclock = false
	G.overclock_tokens = 0

	# --- 3. Meta buy: spend, cap, guard ---
	mt.new_game()
	mt.essence = 0
	check("no essence: buy denied", mt.buy_overclock_token(), false)
	check("no essence: stock/essence unchanged", [mt.overclock_tokens, mt.essence], [0, 0])
	mt.essence = 1000
	check("buy 1 accepted", mt.buy_overclock_token(), true)
	check("buy 1: stock 1, essence 750", [mt.overclock_tokens, mt.essence], [1, 750])
	mt.buy_overclock_token()
	mt.buy_overclock_token()
	check("cap at max", mt.overclock_tokens, mt.OVERCLOCK_TOKENS_MAX)
	check("3 buys from 1000: essence 250", mt.essence, 250)
	check("at cap: extra buy denied", mt.buy_overclock_token(), false)
	check("at cap: essence untouched", mt.essence, 250)

	# --- 4. shop row routing: ARSENAL = NUKE then OVERCLOCK TOKEN ---
	mt.new_game()
	mt.essence = 1000
	main.shop_index = mt.UPGRADES.size() + G.FUEL_ROWS.size() + main._forge_rows().size()
	main._handle_shop_acts(["confirm"])
	check("shop row 0 = NUKE", mt.nuke_stock, 1)
	check("nuke bought: essence 600", mt.essence, 600)
	main.shop_index += 1
	main._handle_shop_acts(["confirm"])
	check("shop row 1 = OVERCLOCK TOKEN", mt.overclock_tokens, 1)
	check("token bought: essence 350", mt.essence, 350)
	check("nuke stock kept", mt.nuke_stock, 1)

	# --- 5. start_game arms every stocked token, then spends the stock ---
	mt.new_game()
	G.mode = "standard"
	G.overclock = false
	G.difficulty = "normal"
	G.ng_plus = 0
	mt.overclock_tokens = 2
	main.start_game()
	main.set_tutorial = false
	main.tut_show = ""
	main.tut_queue.clear()
	check("start: Game tokens 2", G.overclock_tokens, 2)
	check("start: stock spent to 0", mt.overclock_tokens, 0)
	check_true("start: hp mult sees 2 tokens", feq(G.total_mult("enemy_hp"), 1.15 * 1.15))
	check_true("start: essence mult sees 2 tokens", feq(G.total_mult("essence"), 1.25 * 1.25))
	mt.overclock_tokens = 0
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	check("start without tokens: Game 0", G.overclock_tokens, 0)
	check_true("start without tokens: hp 1.0", feq(G.total_mult("enemy_hp"), 1.0))
	mt.overclock_tokens = 9
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	check("start clamps stock to max", G.overclock_tokens, G.OVERCLOCK_TOKENS_MAX)

	# --- 6. save round-trip + junk restore ---
	mt.new_game()
	mt.essence = 900
	mt.overclock_tokens = 2
	mt.save_slot(1, main)
	var fr := FileAccess.open("user://save_1.save", FileAccess.READ)
	var saved = JSON.parse_string(fr.get_as_text())
	fr.close()
	check("save stores overclock_tokens", int(saved.get("overclock_tokens", -1)), 2)
	mt.overclock_tokens = 0
	mt.essence = 0
	G.overclock_tokens = 0
	var ok: bool = mt.load_slot(1, main)
	main.set_tutorial = false
	main.tut_show = ""
	main.tut_queue.clear()
	check("load_slot ok", ok, true)
	check("load arms Game tokens (2)", G.overclock_tokens, 2)
	check("load spends stock to 0", mt.overclock_tokens, 0)
	check_true("load: hp mult sees 2 tokens", feq(G.total_mult("enemy_hp"), 1.15 * 1.15))
	mt._apply({"overclock_tokens": 99}, main)
	check("junk: high token armed at cap", G.overclock_tokens, G.OVERCLOCK_TOKENS_MAX)
	check("junk: high token stock spent", mt.overclock_tokens, 0)
	mt._apply({"overclock_tokens": -5}, main)
	check("junk: negative token -> 0", G.overclock_tokens, 0)
	mt._apply({"overclock_tokens": "lots"}, main)
	check("junk: non-numeric token -> 0", G.overclock_tokens, 0)
	mt._apply({}, main)
	check("old save: missing token key -> 0", G.overclock_tokens, 0)
	check("old save: stock 0", mt.overclock_tokens, 0)

	# --- 7. new_game reset ---
	mt.overclock_tokens = 2
	mt.new_game()
	check("new_game clears token stock", mt.overclock_tokens, 0)
	G.overclock_tokens = 0
	G.mode = "standard"
	G.overclock = false
