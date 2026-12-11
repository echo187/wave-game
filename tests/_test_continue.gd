extends SceneTree
# Continue-economy tests (run: Godot --headless --path . -s tests/_test_continue.gd)
#   - free continues are spent first, nothing charged
#   - bought continue: charged on CONFIRM (_do_continue), never on the offer
#   - GIVE UP after an offer costs nothing (offer == _end_game leaves state "continue")
#   - price = CONTINUE_COST * (bought_this_run + lifetime_bought + 1)
#   - every continue grants CONTINUE_LIVES extra lives on the normal refill
# Backs up + restores every user:// file it touches (rule 6).

var g; var mt; var main
var fails := 0
var f := 0
var backup := []   # [path, text]

func check(label: String, got, want) -> void:
	var ok = got == want
	if not ok:
		fails += 1
	print("%-50s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	g = root.get_node("Game")
	mt = root.get_node("Meta")
	var names := []
	for slot in range(1, 4):
		names.append("save_%d.save" % slot)
	for lane in range(1, 5):
		names.append("autosave_%d.save" % lane)
	names.append("highscore.save")
	var d := DirAccess.open("user://")
	for n in names:
		var p: String = "user://" + n
		if FileAccess.file_exists(p):
			var fr := FileAccess.open(p, FileAccess.READ)
			if fr:
				backup.append([p, fr.get_as_text()])
				fr.close()
			if d:
				d.remove(n)
	var scene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
		8:
			restore_all()
			quit(1 if fails > 0 else 0)

func restore_all() -> void:
	for b in backup:
		var fw := FileAccess.open(b[0], FileAccess.WRITE)
		if fw:
			fw.store_string(b[1])
			fw.close()

func run_tests() -> void:
	mt.new_game()
	main.start_game()
	var p = main.player
	p.invincible = 999999

	# --- defaults: normal difficulty starts 3 lives / 3 continues -----------
	check("default continues (normal)", main.continues, 3)

	# --- free continue: spends a continue, charges nothing -------------------
	mt.essence = 5000
	main.lives = 1
	main._end_game(false)
	check("offer -> state", main.state, "continue")
	check("offer charges nothing", mt.essence, 5000)
	main._do_continue()
	check("free continue: continues", main.continues, 2)
	check("free continue: essence", mt.essence, 5000)
	check("free continue: +3 lives", main.lives, 6)  # refill(3) + CONTINUE_LIVES(3)
	check("free continue: state", main.state, "game")

	# --- burn remaining free continues ---------------------------------------
	main.continues = 0
	mt.continues_bought = 0

	# --- bought continue: offered, still free, charged on confirm ------------
	mt.essence = 5000
	main.lives = 1
	main._end_game(false)
	check("bought offer -> state", main.state, "continue")
	check("offer still charges nothing", mt.essence, 5000)
	main._do_continue()
	check("confirm charges 1st buy", mt.essence, 5000 - 500)
	check("confirm: lifetime count", mt.continues_bought, 1)
	check("confirm: +3 lives", main.lives, 6)  # refill(3) + CONTINUE_LIVES(3)
	check("confirm: state", main.state, "game")

	# --- 2nd buy prices off lifetime count -----------------------------------
	main.continues = 0
	main.lives = 1
	main._end_game(false)
	check("2nd offer -> state", main.state, "continue")
	main._do_continue()
	check("2nd buy costs 1000", mt.essence, 4500 - 1000)
	check("2nd buy lifetime", mt.continues_bought, 2)

	# --- broke: no offer at all -> straight game over ------------------------
	mt.essence = 0
	main.continues = 0
	main.lives = 1
	main._end_game(false)
	check("broke -> gameover", main.state, "gameover")

	# --- give-up path never charges ------------------------------------------
	mt.essence = 2000
	mt.continues_bought = 0
	main.continues = 0
	main.lives = 1
	main._end_game(false)
	check("bought offer again", main.state, "continue")
	main._game_over(false)  # the GIVE UP branch
	check("give up charges nothing", mt.essence, 2000)
	print("CONTINUE ECONOMY FAILS: %d" % fails)
