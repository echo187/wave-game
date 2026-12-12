extends SceneTree
# B8 records/achievement verification:
#   - unlock fires exactly once at threshold, drains through pending
#   - run counters isolate per run; unlocks persist across run_start
#   - peak() dual-writes peaks + run and never lowers
#   - persistence round-trip; junk-tolerant load (negatives/strings skipped)
#   - a NEWER game's file freezes the records both ways (no load, no write)
#   - note_kill maps enemy script basenames to kill_ counters
# Operates on its own save file (records_test.save) via a fresh instance, so
# the live Rec autoload and real records.save are never touched.
# NOTE: autoloads are not statically resolvable from a SceneTree script.

const TEST_PATH := "user://records_test.save"

var fails := 0
var f := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fr := FileAccess.open(path, FileAccess.WRITE)
	fr.store_string(text)
	fr.close()

func _fresh() -> Node:
	var rec = load("res://records.gd").new()
	rec.save_path = TEST_PATH
	rec.load_records()
	return rec

func _initialize() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.open("user://").remove(TEST_PATH)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f != 3:
		return
	run_tests()
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.open("user://").remove(TEST_PATH)
	quit(1 if fails > 0 else 0)

func run_tests() -> void:
	# 1. clean zero state
	var rec = _fresh()
	check("fresh: no stats", rec.stats.is_empty(), true)
	check("fresh: no error line", rec.last_load_error, "")
	check("fresh: not frozen", rec.frozen, false)

	# 2. first_blood unlocks once, at threshold
	rec.note("kills")
	check("first_blood unlocked at 1 kill", rec.unlocked.has("first_blood"), true)
	check("unlock queued for toast", rec.pending.size(), 1)
	check("unlock queued in run list", rec.run_unlocked.size(), 1)
	var drained: Array = rec.drain_unlocks()
	check("drain returns queued row", drained.size(), 1)
	check("drain names first_blood", drained[0]["id"], "first_blood")
	check("drain empties pending", rec.pending.is_empty(), true)
	rec.note("kills")
	check("no re-unlock above threshold", rec.unlocked.size(), 1)
	check("no second toast", rec.pending.is_empty(), true)

	# 3. run counters isolate; lifetime does not
	rec.note_run("shards", 120)
	check("run counter accrues", rec.run.get("shards", 0), 120)
	rec.run_start()
	check("run_start clears run bucket", rec.run.is_empty(), true)
	check("run_start clears run unlocks", rec.run_unlocked.is_empty(), true)
	check("lifetime untouched by run_start", rec.stat_of("kills"), 2)

	# 4. shard_hunter: run-scoped goal, unlock persists after reset
	for i in 2:
		rec.note_run("shards", 100)
	check("shard_hunter not yet (300 goal)", rec.unlocked.has("shard_hunter"), false)
	rec.note_run("shards", 100)
	check("shard_hunter unlocks at 300/run", rec.unlocked.has("shard_hunter"), true)
	rec.run_start()
	check("unlock survives run_start", rec.unlocked.has("shard_hunter"), true)

	# 5. peak dual-write, never lowers
	rec.peak("score_peak", 25000)
	check("peak writes peaks bucket", rec.peaks.get("score_peak", 0), 25000)
	check("peak writes run bucket", rec.run.get("score_peak", 0), 25000)
	check("score_25k unlocked", rec.unlocked.has("score_25k"), true)
	check("score_100k still locked", rec.unlocked.has("score_100k"), false)
	rec.peak("score_peak", 999)
	check("peak never lowers", rec.peaks.get("score_peak", 0), 25000)

	# 6. persistence round-trip
	rec.save_records()
	var rec2 = _fresh()
	check("round-trip: kills", rec2.stat_of("kills"), 2)
	check("round-trip: score_peak", rec2.peaks.get("score_peak", 0), 25000)
	check("round-trip: unlock kept", rec2.unlocked.has("first_blood"), true)
	check("round-trip: no pending replays", rec2.pending.is_empty(), true)

	# 7. junk tolerance
	_write(TEST_PATH, JSON.stringify({"ver": 1,
		"stats": {"kills": -3, "runs": "abc", "boss_kills": 7.0},
		"peaks": "junk", "unlocked": {"first_blood": 123}}))
	rec2 = _fresh()
	check("negative stat skipped", rec2.stat_of("kills"), 0)
	check("string stat skipped", rec2.stat_of("runs"), 0)
	check("float stat accepted", rec2.stat_of("boss_kills"), 7)
	check("non-dict bucket skipped", rec2.peaks.is_empty(), true)
	check("bad file: no error line", rec2.last_load_error, "")
	check("valid unlock row loaded", rec2.unlocked.get("first_blood", 0), 123)

	# 8. unreadable file: friendly error, clean state
	_write(TEST_PATH, "{not json!!")
	rec2 = _fresh()
	check("corrupt: friendly error", rec2.last_load_error != "", true)
	check("corrupt: clean stats", rec2.stats.is_empty(), true)

	# 9. newer game's file freezes both directions
	_write(TEST_PATH, JSON.stringify({"ver": rec.REC_VER + 9, "stats": {"kills": 5}}))
	rec2 = _fresh()
	check("too-new: frozen", rec2.frozen, true)
	check("too-new: names newer game", rec2.last_load_error.find("newer") >= 0, true)
	rec2.note("kills")
	rec2.peak("score_peak", 1)
	rec2.note_run("shards", 1)
	check("frozen: note ignored", rec2.stats.is_empty(), true)
	rec2.save_records()
	var disk = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	check("frozen: file never clobbered", int(disk.get("ver", 0)), rec.REC_VER + 9)

	# 10. note_kill maps script basenames (bulwark_bane depends on this)
	DirAccess.open("user://").remove(TEST_PATH)  # drop the too-new file first
	rec = _fresh()
	var bulwark = load("res://tetra_bulwark.gd").new()
	var chaser = load("res://triangle_chaser.gd").new()
	rec.note_kill(bulwark)
	rec.note_kill(chaser)
	check("kill maps bulwark type", rec.stat_of("kills_bulwark"), 1)
	check("kill maps chaser type", rec.stat_of("kills_chaser"), 1)
	check("kill totals lifetime", rec.stat_of("kills"), 2)
	check("kill totals run", rec.run.get("kills_run", 0), 2)
	check("first kill = first_blood", rec.unlocked.has("first_blood"), true)

	# 11. run_end counts + progress rows
	rec.run_end()
	check("run_end counts runs", rec.stat_of("runs"), 1)
	var p = rec.progress(rec.ACH[0])  # first_blood
	check("progress: have flagged", p["have"], true)
	check("progress: cur clamped to goal", p["cur"], p["goal"])
	var ph: Dictionary = rec.ACH[9]   # shard_hunter
	check("shard_hunter row id", ph["id"], "shard_hunter")

	print("FAILS: %d" % fails)
