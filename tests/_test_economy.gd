extends SceneTree
# R4 economy rebalance tests (run: Godot --headless --path . -s tests/_test_economy.gd)
#   - costs follow base * (rank+1)^2 ; full catalog 15k-20k
#   - attunement +10%/rank, shard level-scaling +5%/lvl
#   - enemy shard_base trimmed ~35% (data check, duck-typed via load())
#   - extended ranks (HULL 5 / DAMAGE 6) gated on Meta.best_level
#   - best_level persists through save slots; refund matches squared spend
# Backs up + restores every user:// file it touches (rule 6).

var g; var mt; var main
var fails := 0
var f := 0
var backup := []   # [path, text]

func check(label: String, got, want) -> void:
	var ok = got == want
	if not ok:
		fails += 1
	print("%-46s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_range(label: String, got, lo, hi) -> void:
	var ok = got >= lo and got <= hi
	if not ok:
		fails += 1
	print("%-46s got %-10s want %s-%s   %s" % [label, got, lo, hi, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	g = root.get_node("Game")
	mt = root.get_node("Meta")
	# rule 6: back up + clear save files, restore at exit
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
	mt.essence = 0
	# --- 1. squared cost curve ------------------------------------------------
	# hull base 45: rank0 -> 45, rank1 -> 180, rank2 -> 405
	check("hull cost rank0", mt.cost_of("hull"), 45)
	mt.essence = 1000000000
	check("buy hull r1", mt.buy("hull"), true)
	check("hull cost rank1", mt.cost_of("hull"), 180)
	mt.buy("hull"); mt.buy("hull")
	check("hull cost rank3", mt.cost_of("hull"), 720)  # 45 * 4^2
	# full spend to rank 3 = 45*(1+4+9) = 630; refund must match exactly
	var spent := 45 * (1 + 4 + 9)
	check("refund rank3 == spent", mt.refund_cost("hull"), spent)
	var before = mt.essence
	mt.refund_all()
	check("refund_all restores essence", mt.essence - before, spent)
	# --- 2. catalog total in the 15k-20k band ----------------------------------
	var total := 0
	for u in mt.UPGRADES:
		var mx := int(u["max"])
		var sq := 0
		for r in range(1, mx + 1):
			sq += r * r
		total += int(u["base"]) * sq
	check_range("full catalog cost", total, 15000, 20000)
	# --- 3. attunement +10%/rank, level scaling +5%/lvl ------------------------
	mt.ranks = {}
	check("shard_value flat", mt.shard_value(4, 1), 4)
	mt.ranks["attunement"] = 3
	check("shard_value attunement r3", mt.shard_value(4, 1), 5)  # 4*1.30=5.2
	mt.ranks = {}
	check("shard_value lvl21 (5%/lvl)", mt.shard_value(100, 21), 200)  # was 300 pre-R4
	# --- 4. enemy shard_base trimmed ~35% --------------------------------------
	var expect := {
		"triangle_chaser": 2, "octa_dart": 1, "ico_spinner": 2,
		"merkaba_mine": 3, "prism_striker": 3, "star_nova": 3,
		"tetra_bulwark": 4, "hex_skitter": 4, "dodeca_golem": 4,
	}
	for fname in expect:
		var e = load("res://%s.gd" % fname).new()
		check("shard_base %s" % fname, e.shard_base, expect[fname])
		e.free()
	# --- 5. extended ranks gated on best_level ----------------------------------
	check("hull max extended", mt.max_of("hull"), 5)
	check("damage max extended", mt.max_of("damage"), 6)
	mt.new_game()
	mt.essence = 1000000000
	mt.best_level = 2
	for _i in 3:
		mt.buy("hull")
	# ranks 0-2 are ungated; rank 3 IS the first extended rank (ext_from: 3)
	mt.best_level = 2
	check("hull rank3 gated at lvl2", mt.can_buy("hull"), false)
	mt.buy("hull")  # denied while gated
	check("buy r4 denied -> rank stays", mt.rank_of("hull"), 3)
	mt.best_level = 6
	check("hull r4 opens at lvl6", mt.can_buy("hull"), true)
	mt.buy("hull")
	check("hull now rank4", mt.rank_of("hull"), 4)
	mt.best_level = 5
	check("hull r5 gated at lvl5", mt.can_buy("hull"), false)
	mt.best_level = 9
	check("hull r5 opens at lvl9 (gate 6)", mt.can_buy("hull"), true)
	# --- 6. best_level persists through a slot ----------------------------------
	mt.new_game()  # best_level back to 0 so the save proves persistence, not carry-over
	main.start_game()
	main.player.level = 7
	mt.save_slot(3, main)
	var fr := FileAccess.open("user://save_3.save", FileAccess.READ)
	var saved = JSON.parse_string(fr.get_as_text())
	fr.close()
	check("slot stores best_level", int(saved.get("best_level", -1)), 7)  # JSON numbers parse as float
	mt.new_game()
	check("new_game clears best_level", mt.best_level, 0)
	mt.load_slot(3, main)
	check("load restores best_level", mt.best_level, 7)
	mt.delete_slot(3)
	check("slot deleted", FileAccess.file_exists("user://save_3.save"), false)
