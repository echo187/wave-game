extends Node
# Meta: owns the essence currency + upgrade ranks, the save slots, and stat
# application. Autoload name: Meta.
#
# Save model: the game always starts FRESH (0 essence, 0 upgrades). A save slot
# is a full game - essence + upgrade ranks + run progress (level/score/position).
# You SAVE a run to a slot and LOAD it back. NEW GAME resets to zero; REFUND
# returns spent essence so you can reallocate it. An autosave is kept as a
# safety net (the last state, restored as a fresh respawn).

const SLOT_COUNT := 3

# Ordered catalog. id/name/desc/max/base. Cost of the next rank = base * (rank+1).
const UPGRADES := [
	{"id": "hull",       "name": "HULL PLATING", "desc": "+1 max shield",          "max": 3, "base": 30},
	{"id": "reactor",    "name": "REACTOR",      "desc": "+25 max stamina",        "max": 4, "base": 30},
	{"id": "overcharge", "name": "OVERCHARGE",   "desc": "+1 starting weapon lvl", "max": 2, "base": 90},
	{"id": "damage",     "name": "DAMAGE CORE",  "desc": "+12% bullet damage",     "max": 4, "base": 40},
	{"id": "secondwind", "name": "VITALITY",     "desc": "+1 life",                "max": 3, "base": 130},
	{"id": "attunement", "name": "ATTUNEMENT",   "desc": "+15% essence earned",    "max": 3, "base": 50},
	{"id": "chrono_core","name": "CHRONO CORE",  "desc": "+25 max chrono",         "max": 3, "base": 40},
	{"id": "chrono_flow","name": "CHRONO FLOW",  "desc": "+30% chrono recharge",   "max": 3, "base": 40},
	{"id": "chrono_drag","name": "CHRONO DRAG",  "desc": "slow-mo lasts longer",   "max": 2, "base": 60},
	{"id": "continuum",  "name": "CONTINUUM",    "desc": "+1 continue",            "max": 2, "base": 120},
	{"id": "gravity",    "name": "GRAVITY WELL", "desc": "drops drift to you",     "max": 2, "base": 50},
	{"id": "harvest",    "name": "HARVEST",      "desc": "+15% enemy drop chance", "max": 3, "base": 40},
]

var essence := 0
var ranks := {}  # id -> int
var active_slot := 1  # last slot you manually saved to
var unlocked_weapons: Array = []
var equipped_weapon := ""

func _ready() -> void:
	# Fresh canvas on launch: a new game always starts at zero. Previous games
	# live in the save slots and are restored with LOAD.
	essence = 0
	ranks = {}

func rank_of(id: String) -> int:
	return int(ranks.get(id, 0))

func max_of(id: String) -> int:
	for u in UPGRADES:
		if u["id"] == id:
			return int(u["max"])
	return 0

func _base_of(id: String) -> int:
	for u in UPGRADES:
		if u["id"] == id:
			return int(u["base"])
	return 0

func cost_of(id: String) -> int:
	return _base_of(id) * (rank_of(id) + 1)

func can_buy(id: String) -> bool:
	return rank_of(id) < max_of(id) and essence >= cost_of(id)

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	essence = maxi(0, essence - cost_of(id))
	ranks[id] = rank_of(id) + 1
	return true

# --- Refund: return spent essence so it can be reallocated ---
func refund_cost(id: String) -> int:
	var total := 0
	for r in rank_of(id) + 1:
		total += _base_of(id) * r
	return total

func refund_all() -> int:
	var total := 0
	for u in UPGRADES:
		var id: String = u["id"]
		if rank_of(id) > 0:
			total += refund_cost(id)
			ranks[id] = 0
	essence += total
	return total

# A brand-new game: zero essence, zero upgrades.
func new_game() -> void:
	essence = 0
	ranks = {}
	unlocked_weapons = []
	equipped_weapon = ""

func unlock_weapon(id: String) -> void:
	if not unlocked_weapons.has(id):
		unlocked_weapons.append(id)

func equip_weapon(id: String) -> void:
	if id == "" or unlocked_weapons.has(id):
		equipped_weapon = id

func is_weapon_unlocked(id: String) -> bool:
	return id == "" or unlocked_weapons.has(id)

# --- Save slots ---
func slot_path(slot: int) -> String:
	return "user://save_%d.save" % maxi(1, mini(SLOT_COUNT, slot))

func autosave_path() -> String:
	return "user://autosave.save"

func _capture(game) -> Dictionary:
	var p = game.player if game else null
	return {
		"essence": essence,
		"ranks": ranks,
		"level": p.level if p else 1,
		"score": game.score if game else 0,
		"boss_count": game.boss_count if game else 0,
		"next_boss_score": game.next_boss_score if game else 0,
		"position": [p.position.x, p.position.y] if p else [220.0, 400.0],
		"weapon_powerup": p.weapon_powerup if p else 0,
		"xp": p.xp if p else 0,
		"xp_to_next": p.xp_to_next if p else 60,
		"unlocked_weapons": unlocked_weapons,
		"equipped_weapon": equipped_weapon,
		"timestamp": int(Time.get_unix_time_from_system()),
	}

func save_slot(slot: int, game) -> void:
	active_slot = maxi(1, mini(SLOT_COUNT, slot))
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_capture(game)))
		f.close()

func save_autosave(game) -> void:
	var f := FileAccess.open(autosave_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_capture(game)))
		f.close()

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func _summarize(parsed: Dictionary) -> Dictionary:
	return {
		"empty": false,
		"essence": int(parsed.get("essence", 0)),
		"level": int(parsed.get("level", 1)),
		"score": int(parsed.get("score", 0)),
		"timestamp": int(parsed.get("timestamp", 0)),
	}

func _apply(parsed: Dictionary, game) -> void:
	# restore meta state (essence + ranks)
	var e = parsed.get("essence", 0)
	if typeof(e) == TYPE_INT or typeof(e) == TYPE_FLOAT:
		essence = maxi(0, int(e))
	var r = parsed.get("ranks", {})
	if typeof(r) == TYPE_DICTIONARY:
		var clean := {}
		for id in r:
			var v = r[id]
			if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and v >= 0 and v <= max_of(id):
				clean[id] = int(v)
		ranks = clean
	# restore weapons
	var uw = parsed.get("unlocked_weapons", [])
	if typeof(uw) == TYPE_ARRAY:
		unlocked_weapons = []
		for w in uw:
			if typeof(w) == TYPE_STRING:
				unlocked_weapons.append(w)
	var ew = parsed.get("equipped_weapon", "")
	equipped_weapon = str(ew)
	if equipped_weapon != "" and not unlocked_weapons.has(equipped_weapon):
		equipped_weapon = ""
	# restore run progress into a fresh player (full shield/stamina/revives)
	game.start_game()
	if game.player:
		game.player.level = maxi(1, int(parsed.get("level", 1)))
		game.player.xp = maxi(0, int(parsed.get("xp", 0)))
		game.player.xp_to_next = maxi(1, int(parsed.get("xp_to_next", 60)))
		game.player.weapon_powerup = maxi(0, int(parsed.get("weapon_powerup", 0)))
		recompute(game.player)
		var pos = parsed.get("position", [220.0, 400.0])
		if typeof(pos) == TYPE_ARRAY and pos.size() == 2:
			game.player.position = Vector2(float(pos[0]), float(pos[1]))
	game.score = maxi(0, int(parsed.get("score", 0)))
	game.level = maxi(1, int(parsed.get("level", 1)))
	# boss pacing: restore the threshold + type-cycle position; a stale or
	# missing value must never sit below the restored score (instant chain)
	game.boss_count = maxi(0, int(parsed.get("boss_count", maxi(0, game.level - 1))))
	game.next_boss_score = maxi(game.score + 600, int(parsed.get("next_boss_score", 0)))

func load_slot(slot: int, game) -> bool:
	var parsed := _read(slot_path(slot))
	if parsed.is_empty():
		return false
	_apply(parsed, game)
	return true

func load_autosave(game) -> bool:
	var parsed := _read(autosave_path())
	if parsed.is_empty():
		return false
	_apply(parsed, game)
	return true

func slot_summary(slot: int) -> Dictionary:
	var parsed := _read(slot_path(slot))
	if parsed.is_empty():
		return {"empty": true}
	return _summarize(parsed)

func autosave_summary() -> Dictionary:
	var parsed := _read(autosave_path())
	if parsed.is_empty():
		return {"empty": true}
	return _summarize(parsed)

func delete_slot(slot: int) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))

func delete_autosave() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(autosave_path()))

# --- Stat application (unchanged behavior) ---
# Value of one shard, scaled by wave level (deeper waves pay more) and Attunement.
func shard_value(base: int, level: int) -> int:
	var v := float(base) * (1.0 + 0.10 * (level - 1)) * (1.0 + 0.15 * rank_of("attunement"))
	return maxi(1, int(round(v)))

# Idempotent: sets absolutes on a freshly-created player (start_game makes a new one).
# Purchased gear grows with the player's in-run level: at level 5 the factor is 1.6,
# at level 10 it's 2.35. Continuous stats (shield/stamina/damage/essence) scale by it;
# discrete ones (weapon tier, revives) stay per-rank so they don't break the tiers.
func level_factor(level: int) -> float:
	return 1.0 + 0.15 * (level - 1)

# Recompute the level-scaled stats from ranks + level + weapon pickups.
# Safe to call on level-up and on a weapon pickup: it reads p.weapon_powerup
# (the W-pickup count) so it never clobbers earned weapon tiers.
func recompute(p) -> void:
	var lf := level_factor(p.level)
	p.shield_max = 3 + (p.level - 1) + int(round(rank_of("hull") * lf))
	p.stamina_max = 100.0 + 10.0 * (p.level - 1) + 25.0 * rank_of("reactor") * lf
	p.weapon_level = 1 + rank_of("overcharge") + p.weapon_powerup
	p.damage_mult = 1.0 + 0.12 * rank_of("damage") * lf
	# time dilation (chrono) meter + rates
	p.chrono_max = 100.0 + 25.0 * rank_of("chrono_core")
	p.chrono_recharge = 9.0 * (1.0 + 0.30 * rank_of("chrono_flow"))
	p.chrono_drain = 22.0 * (1.0 - 0.15 * rank_of("chrono_drag"))

# Run start: reset pickup counters, apply stats, full heal, set revives.
func apply_to_player(p) -> void:
	p.weapon_powerup = 0
	recompute(p)
	p.shield_hp = p.shield_max
	p.stamina = p.stamina_max
	p.chrono = p.chrono_max  # start the run with a full chrono meter
	p.equipped_weapon = equipped_weapon
