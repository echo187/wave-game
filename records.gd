extends Node
# B8: the RECORD - lifetime stats + achievements, profile-wide, in its own save
# file (user://records.save). Deliberately NOT part of the slot save schema:
# achievements belong to the player, not to a save slot, so loading/deleting a
# slot must never touch them. Same discipline as meta.gd's B7 work: every write
# stamps a ver, loads are junk-tolerant, and a save from a NEWER game is
# refused and never clobbered.

const REC_VER := 1
const PATH := "user://records.save"

# --- the achievement roster --------------------------------------------------
# src picks the counter each achievement is judged on:
#   "life" -> lifetime accumulators (stats)
#   "peak" -> lifetime bests, one per run (peaks)
var ACH := [
	{"id": "first_blood", "name": "FIRST BLOOD", "desc": "destroy your first enemy", "stat": "kills", "goal": 1, "src": "life"},
	{"id": "chain_ace", "name": "CHAIN ACE", "desc": "reach a 15-hit chain", "stat": "combo_peak", "goal": 15, "src": "peak"},
	{"id": "chain_master", "name": "CHAIN MASTER", "desc": "reach a 30-hit chain", "stat": "combo_peak", "goal": 30, "src": "peak"},
	{"id": "boss_slayer", "name": "BOSS SLAYER", "desc": "destroy your first boss", "stat": "boss_kills", "goal": 1, "src": "life"},
	{"id": "roster_clear", "name": "ROSTER CLEAR", "desc": "destroy 8 bosses", "stat": "boss_kills", "goal": 8, "src": "life"},
	{"id": "deep_diver", "name": "DEEP DIVER", "desc": "reach wave 5 in one run", "stat": "level_peak", "goal": 5, "src": "peak"},
	{"id": "abyss_walker", "name": "ABYSS WALKER", "desc": "reach wave 10 in one run", "stat": "level_peak", "goal": 10, "src": "peak"},
	{"id": "score_25k", "name": "SCORE 25K", "desc": "score 25,000 in one run", "stat": "score_peak", "goal": 25000, "src": "peak"},
	{"id": "score_100k", "name": "SCORE 100K", "desc": "score 100,000 in one run", "stat": "score_peak", "goal": 100000, "src": "peak"},
	{"id": "shard_hunter", "name": "SHARD HUNTER", "desc": "collect 300 shards in one run", "stat": "shards", "goal": 300, "src": "run"},
	{"id": "bulwark_bane", "name": "BULWARK BANE", "desc": "destroy 20 tetra bulwarks", "stat": "kills_bulwark", "goal": 20, "src": "life"},
	{"id": "phase_walker", "name": "PHASE WALKER", "desc": "use phase shift 25 times", "stat": "phases", "goal": 25, "src": "life"},
	{"id": "overcharged", "name": "OVERCHARGED", "desc": "fire 50 charge shots", "stat": "charges", "goal": 50, "src": "life"},
	{"id": "veteran", "name": "VETERAN", "desc": "finish 10 runs", "stat": "runs", "goal": 10, "src": "life"},
	{"id": "marathon", "name": "MARATHON", "desc": "play for 30 minutes", "stat": "play_seconds", "goal": 1800, "src": "life"},
]

# enemy script file basenames -> per-type kill stat suffix
const KILL_KEYS := {
	"triangle_chaser": "chaser", "hex_skitter": "skitter", "octa_dart": "dart",
	"tetra_bulwark": "bulwark", "merkaba_mine": "mine", "prism_striker": "striker",
	"star_nova": "nova", "wave_wall": "wall", "dodeca_golem": "golem", "ico_spinner": "spinner",
}

var stats := {}        # lifetime accumulators: kills, boss_kills, phases, ...
var peaks := {}        # lifetime bests, one per run: combo_peak, score_peak, ...
var run := {}          # this-run counters (cleared by run_start), for game-over deltas
var unlocked := {}     # achievement id -> unix timestamp
var pending := []      # unlocked rows not yet toasted by the game
var run_unlocked := [] # rows unlocked during the CURRENT run (game-over screen)
var last_load_error := ""
var frozen := false    # a newer game's file: refuse to load OR write
var save_path := PATH  # tests repoint this; the game never touches it
var _dirty := false

func _ready() -> void:
	load_records()

# --- event API ---------------------------------------------------------------

# Lifetime accumulator only (run counters go through note_run, peaks through
# peak() - the three buckets stay explicitly separate, no mirroring).
func note(key: String, n := 1) -> void:
	if frozen:
		return
	stats[key] = int(stats.get(key, 0)) + n
	_dirty = true
	_check()

# Run-only counter (no lifetime mirror).
func note_run(key: String, n := 1) -> void:
	if frozen:
		return
	run[key] = int(run.get(key, 0)) + n
	_dirty = true
	_check()

# Raise a run peak (and its lifetime best): combo chains, score, wave level.
func peak(key: String, v: int) -> void:
	if frozen:
		return
	peaks[key] = maxi(int(peaks.get(key, 0)), v)
	run[key] = maxi(int(run.get(key, 0)), v)
	_dirty = true
	_check()

# A real enemy death: lifetime total + a counter keyed by the enemy's script
# type (walls and deflect kills included where the game calls this).
func note_kill(e: Node) -> void:
	if frozen or e == null:
		return
	note("kills")
	note_run("kills_run")
	note(kill_key(e))

func kill_key(e: Node) -> String:
	var sp: Script = e.get_script() if e != null else null
	if sp == null:
		return "kills_other"
	var base := String(sp.resource_path).get_file().get_basename()
	return "kills_" + String(KILL_KEYS.get(base, base))

# --- run lifecycle -----------------------------------------------------------

func run_start() -> void:
	run = {}
	run_unlocked = []

# Called once per finished run (ship lost, give-up included).
func run_end() -> void:
	if frozen:
		return
	note("runs")
	save_records()

# --- achievement engine ------------------------------------------------------

# The roster is 15 rows; a full scan per event is free and keeps the
# condition logic in ONE place instead of per-key dispatch tables.
func _check() -> void:
	for a in ACH:
		var id: String = a["id"]
		if unlocked.has(id):
			continue
		var cur := _value(a)
		if cur >= int(a["goal"]):
			unlocked[id] = Time.get_unix_time_from_system()
			pending.append(a)
			run_unlocked.append(a)
			_dirty = true

func _value(a: Dictionary) -> int:
	match String(a["src"]):
		"life":
			return int(stats.get(String(a["stat"]), 0))
		"peak":
			return int(peaks.get(String(a["stat"]), 0))
		"run":
			return int(run.get(String(a["stat"]), 0))
	return 0

# Progress row for the RECORD screen: {row, cur, goal, have}.
func progress(a: Dictionary) -> Dictionary:
	var cur := _value(a)
	return {"cur": mini(cur, int(a["goal"])), "goal": int(a["goal"]), "have": unlocked.has(String(a["id"]))}

# main.gd drains these every step and turns them into golden toasts.
func drain_unlocks() -> Array:
	var out := pending
	pending = []
	if not out.is_empty():
		save_records()
	return out

# --- persistence (B7 discipline: ver stamp, junk-tolerant, never clobber) ----

func save_records() -> void:
	if frozen:
		return
	var d := {"ver": REC_VER, "stats": stats, "peaks": peaks, "unlocked": unlocked}
	var fr := FileAccess.open(save_path, FileAccess.WRITE)
	if fr == null:
		last_load_error = "records: cannot write %s" % save_path
		return
	fr.store_string(JSON.stringify(d))
	fr.close()
	_dirty = false

func load_records() -> void:
	stats = {}
	peaks = {}
	unlocked = {}
	pending = []
	last_load_error = ""
	frozen = false
	if not FileAccess.file_exists(save_path):
		return  # clean zero state, nothing to say
	var fr := FileAccess.open(save_path, FileAccess.READ)
	if fr == null:
		last_load_error = "records: cannot read %s" % save_path
		return
	var text := fr.get_as_text()
	fr.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_load_error = "records: save unreadable - starting fresh"
		return
	var ver := int(parsed.get("ver", 0))
	if ver > REC_VER:
		# a NEWER game's records: refuse to touch them, in either direction
		frozen = true
		last_load_error = "records: saved by a newer game - not loaded"
		return
	for key in ["stats", "peaks", "unlocked"]:
		var src = parsed.get(key, {})
		if typeof(src) != TYPE_DICTIONARY:
			continue
		var dst: Dictionary = stats if key == "stats" else (peaks if key == "peaks" else unlocked)
		for k in src:
			if typeof(k) != TYPE_STRING:
				continue
			var v = src[k]
			if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
				continue
			var iv := int(v)
			if iv < 0:
				continue
			dst[k] = iv

func stat_of(key: String) -> int:
	return int(stats.get(key, 0))
