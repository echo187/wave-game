extends Node
# Meta: owns the essence currency + upgrade ranks, the save slots, and stat
# application. Autoload name: Meta.
#
# Save model: the game always starts FRESH (0 essence, 0 upgrades). A save slot
# is a full game - essence + upgrade ranks + run progress (level/score/position).
# You SAVE a run to a slot and LOAD it back. Title NEW GAME starts a new run with
# the current profile (D2 F9: title HANGAR purchases carry over); the pause menu's
# NEW GAME resets to zero; REFUND returns spent essence so you can reallocate it.
# An autosave is kept as a safety net (the last state, restored as a fresh respawn).

const SLOT_COUNT := 3

# Ordered catalog. id/name/desc/max/base. Cost of the next rank = base * (rank+1)^2
# (R4 rebalance 2026-12-10: squared curve + bases ~x1.5 -> full catalog ~17.2k;
# #9 RECOVERY row adds 840 -> ~18.1k; #20 LODESTONE row adds 700 -> ~18.8k).
# ext_from/ext_level: ranks at/after ext_from are gated on Meta.best_level (the
# deepest player level ever saved) - long-term sinks for deep runs.
const UPGRADES := [
	{"id": "hull",       "name": "HULL PLATING", "desc": "+1 max shield",          "max": 5, "base": 45, "ext_from": 3, "ext_level": 6},
	{"id": "reactor",    "name": "REACTOR",      "desc": "+25 max stamina",        "max": 4, "base": 45},
	{"id": "stamina_regen","name": "RECOVERY",    "desc": "+25% stamina regen",     "max": 3, "base": 60},
	{"id": "overcharge", "name": "OVERCHARGE",   "desc": "+1 starting weapon lvl", "max": 2, "base": 135},
	{"id": "damage",     "name": "DAMAGE CORE",  "desc": "+12% bullet damage",     "max": 6, "base": 50, "ext_from": 4, "ext_level": 9},
	{"id": "secondwind", "name": "VITALITY",     "desc": "+1 life",                "max": 3, "base": 200},
	{"id": "attunement", "name": "ATTUNEMENT",   "desc": "+10% essence earned",    "max": 3, "base": 80},
	{"id": "chrono_core","name": "CHRONO CORE",  "desc": "+25 max chrono",         "max": 3, "base": 60},
	{"id": "chrono_flow","name": "CHRONO FLOW",  "desc": "+30% chrono recharge",   "max": 3, "base": 60},
	{"id": "chrono_drag","name": "CHRONO DRAG",  "desc": "slow-mo lasts longer",   "max": 2, "base": 90},
	{"id": "continuum",  "name": "CONTINUUM",    "desc": "+1 continue",            "max": 2, "base": 180},
	{"id": "gravity",    "name": "GRAVITY WELL", "desc": "drops drift to you",     "max": 2, "base": 80},
	{"id": "harvest",    "name": "HARVEST",      "desc": "+15% enemy drop chance", "max": 3, "base": 60},
	{"id": "lodestone",  "name": "LODESTONE",    "desc": "+25% shard pickup radius", "max": 3, "base": 50},
	{"id": "graviton",   "name": "GRAVITON LENS","desc": "+10% singularity radius", "max": 3, "base": 60},
]

var essence := 0
var ranks := {}  # id -> int
var best_level := 0  # deepest player level ever saved (gates extended ranks, R4)
var active_slot := 1  # last slot you manually saved to (0 = never saved: unsaved game)
var autosave_lane := 0  # the lane this session checkpoints into (0 = not chosen yet)
var unlocked_weapons: Array = []
var equipped_weapon := ""
var fuel := {}  # R5b: wid -> cells remaining (only keys present are owned)
var fuel_ranks := {}  # R5b: wid -> packs bought; scales pack size + price

# NUKE (2026-12-14): consumable arena-clear drops bought with essence. Stock
# rides the save and is spent at every fresh run start: each unit materialises
# as a grabbable "pow" drop just ahead of the spawn point. Deliberately pricey.
var nuke_stock := 0
var ship_hull := "sierpinski"  # N9: chosen fractal frame (an id from Game.SHIP_HULLS)
var ship_pilot := "ace"        # CHAR1: chosen pilot (an id from Game.PILOTS)
var hole_pull_mult := 1.0  # #36: GRAVITON LENS singularity pull-radius scale
const NUKE_MAX := 3
# One-shot tutorial cards already shown this profile (ids from main.TUT_CARDS).
# Deliberately per-save: a fresh profile (launch or pause NEW GAME) gets its hints back.
var tut_seen := {}
const NUKE_PRICE := 400

func buy_nuke() -> bool:
	if nuke_stock >= NUKE_MAX or essence < NUKE_PRICE:
		return false
	essence -= NUKE_PRICE
	nuke_stock += 1
	return true

# #24 (2026-12-16): Overclock tokens - essence sink. Stock rides the save;
# main.start_game() arms and spends every token on the next fresh run.
var overclock_tokens := 0
const OVERCLOCK_TOKEN_PRICE := 250
const OVERCLOCK_TOKENS_MAX := 3

func buy_overclock_token() -> bool:
	if overclock_tokens >= OVERCLOCK_TOKENS_MAX or essence < OVERCLOCK_TOKEN_PRICE:
		return false
	essence -= OVERCLOCK_TOKEN_PRICE
	overclock_tokens += 1
	return true

# --- #22 (2026-12-16): rotating shop stock / sale rows -------------------------
# Every rotation picks SALE_COUNT catalog upgrades and puts them on sale for
# SALE_DISCOUNT_PCT off. The offer set is a pure deterministic function of the
# rotation id, so every screen and save sees the same deals. A reroll costs
# SHOP_REROLL_PRICE essence and advances the rotation.
const SALE_COUNT := 3
const SALE_DISCOUNT_PCT := 25
const SHOP_REROLL_PRICE := 40
const SHOP_ROTATION_MAX := 99999
var shop_rotation := 0

func rotation_offers(rot: int = -1) -> Array:
	var r: int = shop_rotation if rot < 0 else rot
	var n: int = UPGRADES.size()
	var want: int = mini(SALE_COUNT, n)
	var out: Array = []
	if want <= 0:
		return out
	var state: int = (absi(r) * 104729 + 17) & 0x7fffffff
	var guard := 0
	while out.size() < want and guard < 64:
		guard += 1
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var idx: int = (state >> 8) % n
		var id: String = str(UPGRADES[idx]["id"])
		if not out.has(id):
			out.append(id)
	if out.size() < want:
		for u in UPGRADES:
			var id2: String = str(u["id"])
			if not out.has(id2):
				out.append(id2)
				if out.size() >= want:
					break
	return out

func rotation_has(id: String, rot: int = -1) -> bool:
	return rotation_offers(rot).has(id)

func sale_price(id: String) -> int:
	var base := cost_of(id)
	if base <= 0 or not rotation_has(id):
		return base
	return maxi(1, (base * (100 - SALE_DISCOUNT_PCT) + 99) / 100)

func can_buy_shop(id: String) -> bool:
	if rank_of(id) >= max_of(id):
		return false
	if is_gated(id):
		return false
	return essence >= sale_price(id)

func buy_shop(id: String) -> bool:
	if not can_buy_shop(id):
		return false
	essence = maxi(0, essence - sale_price(id))
	ranks[id] = rank_of(id) + 1
	return true

func reroll_shop() -> bool:
	if essence < SHOP_REROLL_PRICE:
		return false
	essence -= SHOP_REROLL_PRICE
	shop_rotation = (shop_rotation + 1) % (SHOP_ROTATION_MAX + 1)
	return true

# --- #22 (2026-12-16): build slot-locker ---------------------------------------
# Three saved loadouts (favorite builds) per profile. Each slot stores up to
# BUILD_MAX_MODS mod ids ("" = empty). Rides the save with junk discipline.
const BUILD_SLOTS := 3
const BUILD_MAX_MODS := 4
var builds: Array = []

func _ensure_builds() -> void:
	if typeof(builds) != TYPE_ARRAY:
		builds = []
	while builds.size() < BUILD_SLOTS:
		builds.append([])
	if builds.size() > BUILD_SLOTS:
		builds = builds.slice(0, BUILD_SLOTS)

func _norm_build(loadout) -> Array:
	var out: Array = []
	if typeof(loadout) != TYPE_ARRAY:
		return out
	for i in mini(loadout.size(), BUILD_MAX_MODS):
		var m = loadout[i]
		if typeof(m) == TYPE_STRING and Game.MOD_NAME.has(str(m)):
			out.append(str(m))
		else:
			out.append("")
	return out

func build_slot(i: int) -> Array:
	_ensure_builds()
	if i < 0 or i >= BUILD_SLOTS:
		return []
	var b = builds[i]
	if typeof(b) != TYPE_ARRAY:
		return []
	return b.duplicate()

func build_slot_filled(i: int) -> bool:
	for m in build_slot(i):
		if str(m) != "" and Game.MOD_NAME.has(str(m)):
			return true
	return false

func save_build(i: int, loadout) -> bool:
	_ensure_builds()
	if i < 0 or i >= BUILD_SLOTS:
		return false
	var norm := _norm_build(loadout)
	var any := false
	for m in norm:
		if str(m) != "":
			any = true
	if not any:
		return false
	while norm.size() < BUILD_MAX_MODS:
		norm.append("")
	builds[i] = norm
	return true

func apply_build(i: int, p) -> bool:
	_ensure_builds()
	if p == null or i < 0 or i >= BUILD_SLOTS:
		return false
	var slot := build_slot(i)
	if slot.is_empty() or not build_slot_filled(i):
		return false
	var n: int = int(p.equip_slots()) if p.has_method("equip_slots") else 3
	var unlocked: Array = Game.unlocked_mods(int(p.level))
	while p.loadout.size() < n:
		p.loadout.append("")
	for k in n:
		var m: String = str(slot[k]) if k < slot.size() else ""
		if m != "" and not unlocked.has(m):
			m = ""
		p.loadout[k] = m
	return true
var weapon_up := {}  # R5c: wid -> {"power": rank, "charge": rank} (bought with cells)
var continues_bought := 0  # R4: essence-bought continues this run (scales the price)
var ng_plus := 0  # B6 part 2: ascension level. Rides the save (schema v2); mirrored
# onto Game.ng_plus by main.start_game() so the difficulty multipliers see it.

# B7: save schema versioning. Every write stamps "ver": SAVE_VER; loads run the
# migration chain (_migrate) and REFUSE saves from a newer game than this one
# (last_load_error gets a friendly line the menu can toast). Save files written
# before B7 carry no ver field and are read as ver 0.
const SAVE_VER := 2  # v2 (B6 part 2): adds "ng_plus"; old saves migrate to it
var last_load_error := ""  # set by the load path when a save can't be used
# #2 (2026-12-16): last-good backup copy. If the main file is unreadable, load
# falls back to `<path>.bak` and sets this flag (main shows a toast).
var last_load_used_backup := false
const BACKUP_SUFFIX := ".bak"
# #1 (2026-12-16): crash-safe writes + boot watchdog. Saves are staged to
# `<path>.tmp` and renamed over the target, so a crash mid-write leaves the old
# file intact. boot_watchdog() heals a corrupt main file from its backup.
const TMP_SUFFIX := ".tmp"
var last_load_report: Array = []   # #2: corruption diff report from the last load
var last_watchdog_repairs: Array = []  # #1: paths repaired by boot_watchdog()

func _ready() -> void:
	# Fresh canvas on launch: a new game always starts at zero. Previous games
	# live in the save slots and are restored with LOAD.
	essence = 0
	ranks = {}
	# One-time migration: the old single user://autosave.save becomes lane 1.
	var legacy := "user://autosave.save"
	if FileAccess.file_exists(legacy) and not FileAccess.file_exists(autosave_path(1)):
		var src := FileAccess.open(legacy, FileAccess.READ)
		if src:
			var txt := src.get_as_text()
			src.close()
			var dst := FileAccess.open(autosave_path(1), FileAccess.WRITE)
			if dst:
				dst.store_string(txt)
				dst.close()
			DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy))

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
	var r := rank_of(id) + 1
	return _base_of(id) * r * r  # squared curve (R4)

func _ext_from_of(id: String) -> int:
	for u in UPGRADES:
		if u["id"] == id:
			return int(u.get("ext_from", 0))
	return 0

func gate_of(id: String) -> int:
	for u in UPGRADES:
		if u["id"] == id:
			return int(u.get("ext_level", 0))
	return 0

# True when the NEXT rank is an extended rank the player hasn't earned yet.
func is_gated(id: String) -> bool:
	var xf := _ext_from_of(id)
	return xf > 0 and rank_of(id) >= xf and best_level < gate_of(id)

func can_buy(id: String) -> bool:
	if rank_of(id) >= max_of(id):
		return false
	if is_gated(id):
		return false
	return essence >= cost_of(id)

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
		total += _base_of(id) * r * r  # matches the squared spend (R4)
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
	best_level = 0
	unlocked_weapons = []
	equipped_weapon = ""
	fuel = {}
	fuel_ranks = {}
	nuke_stock = 0
	overclock_tokens = 0
	shop_rotation = 0  # #22: fresh profile starts on rotation 0
	builds = [[], [], []]  # #22: empty build locker
	ship_hull = "sierpinski"  # N9: a brand-new profile flies the default frame
	ship_pilot = "ace"       # CHAR1: a brand-new profile flies as ACE
	hole_pull_mult = 1.0  # #36: no ranks = base singularity radius
	tut_seen = {}
	weapon_up = {}
	continues_bought = 0
	ng_plus = 0  # ascension is earned per profile: NEW GAME wipes it
	active_slot = 0  # a brand-new game is unsaved: it checkpoints into the general lane
	autosave_lane = 0  # the lane is re-picked at the first checkpoint

# B6 part 2: ASCEND - prestige the current run. Guard: the run must have
# reached the endless floor and the profile must be below the NG+ cap. Keeps
# the whole meta profile (essence / ranks / weapons / fuel ride along through
# the next start_game); resets only run-scoped counters. The caller owns the
# UI: confirm, sound, toast, then start_game() (which mirrors ng_plus onto
# Game). Pure meta-state transform so tests can drive it directly.
func ascend(game) -> bool:
	var lvl := int(game.player.level) if game and game.player else 0
	# guard against THIS profile's ng_plus (Game.ng_plus is only a mirrored copy
	# for the multiplier path - Meta owns the truth)
	if lvl < Game.NG_FROM_LEVEL or ng_plus >= Game.NG_MAX:
		return false
	ng_plus += 1
	continues_bought = 0
	active_slot = 0  # the ascended run is a fresh unsaved game again
	autosave_lane = 0
	return true

func unlock_weapon(id: String) -> void:
	if not unlocked_weapons.has(id):
		unlocked_weapons.append(id)
		# R5b: a fresh unlock stocks the weapon's starter pack (one base pack
		# at the current rank) so it is usable the moment it drops — no forced
		# hangar trip before the first shot.
		add_fuel(id, fuel_pack(id))

func equip_weapon(id: String) -> void:
	if id == "" or unlocked_weapons.has(id):
		equipped_weapon = id

func is_weapon_unlocked(id: String) -> bool:
	return id == "" or unlocked_weapons.has(id)

# --- R5b: boss-weapon fuel (table-driven, Game.FUEL_ROWS) -------------------
# Every boss drop is a fuel cell for ITS weapon; firing a boss weapon spends
# one cell per volley and falls back to the default blaster at zero.

func fuel_count(id: String) -> int:
	return int(fuel.get(id, 0))

func add_fuel(id: String, n: int) -> void:
	fuel[id] = maxi(0, fuel_count(id) + n)

func fuel_pack(id: String) -> int:
	for r in Game.FUEL_ROWS:
		if str(r["id"]) == id:
			return int(r["base"]) + fuel_rank_of(id) * int(r["step"])
	return 0

func fuel_rank_of(id: String) -> int:
	return int(fuel_ranks.get(id, 0))

func fuel_max_rank(id: String) -> int:
	return 3

func fuel_cost(id: String) -> int:
	for r in Game.FUEL_ROWS:
		if str(r["id"]) == id:
			return int(r["price"]) * (fuel_rank_of(id) + 1)
	return 0

func fuel_maxed(id: String) -> bool:
	return fuel_rank_of(id) >= fuel_max_rank(id)

# --- R5c: FORGE — convert cells into per-weapon ranks ------------------------
# POWER raises volley damage (+40% per rank); CHARGE raises the charge-shot
# damage multiplier (3x base, +2x per rank). Both are bought with CELLS of
# that weapon in the hangar forge — essence never touches these.

func weapon_up_dict(id: String) -> Dictionary:
	var d = weapon_up.get(id, {})
	return d if typeof(d) == TYPE_DICTIONARY else {}

func weapon_power_rank(id: String) -> int:
	return int(weapon_up_dict(id).get("power", 0))

func weapon_charge_rank(id: String) -> int:
	return int(weapon_up_dict(id).get("charge", 0))

func weapon_up_max(id: String, kind: String) -> int:
	return Game.POWER_MAX if kind == "power" else Game.CHARGE_MAX

func weapon_up_rank(id: String, kind: String) -> int:
	return weapon_power_rank(id) if kind == "power" else weapon_charge_rank(id)

func weapon_up_maxed(id: String, kind: String) -> bool:
	return weapon_up_rank(id, kind) >= weapon_up_max(id, kind)

func weapon_up_cost(id: String, kind: String) -> int:
	# 20/40/80 cells for POWER, 25/50/100 for CHARGE (doubling per rank)
	var c := 20 if kind == "power" else 25
	for _i in weapon_up_rank(id, kind):
		c *= 2
	return c

func weapon_dmg_mult(id: String) -> float:
	return 1.0 + 0.4 * float(weapon_power_rank(id))

func weapon_charge_mult(id: String) -> float:
	return 3.0 + 2.0 * float(weapon_charge_rank(id))

func buy_weapon_up(id: String, kind: String) -> bool:
	if not Game.BOSS_WEAPONS.has(id) or not unlocked_weapons.has(id):
		return false
	if kind != "power" and kind != "charge":
		return false
	if weapon_up_maxed(id, kind):
		return false
	var cost := weapon_up_cost(id, kind)
	if fuel_count(id) < cost:
		return false
	add_fuel(id, -cost)
	var d := weapon_up_dict(id)
	d[kind] = weapon_up_rank(id, kind) + 1
	weapon_up[id] = d
	return true

func buy_fuel(id: String) -> bool:
	if fuel_maxed(id):
		return false
	var cost := fuel_cost(id)
	if essence < cost:
		return false
	essence -= cost
	var pack := fuel_pack(id)  # the pack you're buying is priced at the CURRENT rank
	fuel_ranks[id] = fuel_rank_of(id) + 1
	add_fuel(id, pack)
	return true

func _is_fuel_row(id: String) -> bool:
	for r in Game.FUEL_ROWS:
		if str(r["id"]) == id:
			return true
	return false

# --- Save slots ---
func slot_path(slot: int) -> String:
	return "user://save_%d.save" % maxi(1, mini(SLOT_COUNT, slot))

# Autosave lanes: each save slot has its own autosave lane (autosave_1..3, shown
# as a sub-entry under the slot in the save/load screen) plus a 4th GENERAL lane
# used by games that were never saved to a slot. A session checkpoints into ONE
# lane, picked at the first checkpoint. Automatic overwrites only happen when
# the new checkpoint scores at least as high as what is there; a lane CAN still
# be deleted from the save/load tree (same two-press confirm as save slots).
const AUTOSAVE_GENERAL := SLOT_COUNT + 1

func _lane(slot: int) -> int:
	return maxi(1, mini(SLOT_COUNT + 1, slot))

func autosave_path(slot: int = 0) -> String:
	var lane: int = AUTOSAVE_GENERAL if slot == 0 else _lane(slot)
	return "user://autosave_%d.save" % lane

# The lane this session checkpoints into: the general lane for unsaved games,
# the slot's own lane once the run belongs to a save slot.
func current_autosave_lane() -> int:
	if autosave_lane > 0:
		return autosave_lane
	return AUTOSAVE_GENERAL if active_slot == 0 else active_slot

# Only true when the lane is empty or the new checkpoint scores at least as high
# as the checkpoint already sitting in it.
func can_overwrite_autosave(lane: int, s: int) -> bool:
	var p := _read(autosave_path(lane))
	if p.is_empty():
		return true
	# never clobber a checkpoint this game can't even read (B7 refusal guard)
	if _ver_of(p) > SAVE_VER:
		return false
	return s >= int(p.get("score", 0))

func _capture(game) -> Dictionary:
	var p = game.player if game else null
	return {
		"essence": essence,
		"ranks": ranks,
		"level": p.level if p else 1,
		"score": game.score if game else 0,
		"boss_count": game.boss_count if game else 0,
		"next_boss_score": game.next_boss_score if game else 0,
		"next_boss_from": game.next_boss_from if game else 0,  # B13 run-track window
		"fallen_bosses": game.fallen_bosses if game else [],  # N2 per-run fallen-champion registry
		"position": [p.position.x, p.position.y] if p else [220.0, 400.0],
		"weapon_powerup": p.weapon_powerup if p else 0,
		"run_buffs": p.run_buffs if p else {},   # #12 level-up run buffs
		"weapon_mastery": p.weapon_mastery if p else {},   # #7 per-run weapon mastery xp
		"xp": p.xp if p else 0,
		"xp_to_next": p.xp_to_next if p else 60,
		"unlocked_weapons": unlocked_weapons,
		"equipped_weapon": equipped_weapon,
		"fuel": fuel,
		"fuel_ranks": fuel_ranks,
		"nuke_stock": nuke_stock,
		"overclock_tokens": overclock_tokens,  # #24
		"shop_rotation": shop_rotation,  # #22 rotating sale stock
		"builds": builds,  # #22 build slot-locker
		"ship_hull": ship_hull,  # N9
		"ship_pilot": ship_pilot,  # CHAR1
		"tut_seen": tut_seen,
		"weapon_up": weapon_up,
		"continues_bought": continues_bought,
		"ng_plus": ng_plus,
		"best_level": maxi(best_level, int(p.level if p else 1)),
		"timestamp": int(Time.get_unix_time_from_system()),
		"ver": SAVE_VER,
	}

# --- #2 last-good backup copy ------------------------------------------------
func backup_path(path: String) -> String:
	return path + BACKUP_SUFFIX

# Before a write replaces an existing file, keep that file as the backup -
# but only when it is readable and not from a newer game (a corrupt or too-new
# file must never clobber a good backup).
func _backup_before_write(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed := _read(path)
	if parsed.is_empty() or _ver_of(parsed) > SAVE_VER:
		return
	var src := FileAccess.open(path, FileAccess.READ)
	if not src:
		return
	var txt := src.get_as_text()
	src.close()
	var dst := FileAccess.open(backup_path(path), FileAccess.WRITE)
	if dst:
		dst.store_string(txt)
		dst.close()

func save_slot(slot: int, game) -> void:
	active_slot = maxi(1, mini(SLOT_COUNT, slot))
	autosave_lane = 0  # the run now belongs to the slot: its lane becomes autosave_<slot>
	var path := slot_path(slot)
	_backup_before_write(path)
	_write_atomic(path, JSON.stringify(_capture(game)))

# #1: crash-safe file write. Stage the text in `<path>.tmp`, check it parses
# as a save, then rename it over the target. A crash before the rename leaves
# the previous main file untouched (only a stale .tmp, removed by the watchdog).
func _write_atomic(path: String, text: String) -> bool:
	var tmp := path + TMP_SUFFIX
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(text)
	f.close()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if not (parsed is Dictionary):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	return true

# #1: boot watchdog. Runs at launch (main._ready): removes stale .tmp files
# left by an interrupted write, and heals a corrupt main save from its valid
# last-good backup. A too-new main file stays refused (never auto-replaced),
# and a missing main is left alone (delete removes both files).
func boot_watchdog() -> Array:
	var repaired: Array = []
	var paths: Array = []
	for s in range(1, SLOT_COUNT + 1):
		paths.append(slot_path(s))
	for lane in range(1, SLOT_COUNT + 2):
		paths.append(autosave_path(lane))
	for path in paths:
		var g := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(g + TMP_SUFFIX):
			DirAccess.remove_absolute(g + TMP_SUFFIX)
		if not FileAccess.file_exists(path):
			continue
		var raw := _read(path)
		if not raw.is_empty():
			continue   # healthy main, or a too-new one (kept refused on purpose)
		var bak := _read(backup_path(path))
		if bak.is_empty() or _ver_of(bak) > SAVE_VER:
			continue
		var bf := FileAccess.open(backup_path(path), FileAccess.READ)
		if bf == null:
			continue
		var txt := bf.get_as_text()
		bf.close()
		if _write_atomic(path, txt):
			repaired.append(path)
	last_watchdog_repairs = repaired
	return repaired

# Returns true when the checkpoint was written. The lane this session uses is
# only overwritten when the new score is at least as high as what is there; a
# lane holding a higher score is never touched (and lanes are never deleted).
func save_autosave(game, slot: int = 0, force := false) -> bool:
	var cap := _capture(game)
	var s := int(cap.get("score", 0))
	var lane: int = current_autosave_lane() if slot == 0 else _lane(slot)
	# force: callers that changed REAL persistent state (e.g. the essence
	# continue buy) must not let the score-guard silently drop the write
	if not force and not can_overwrite_autosave(lane, s):
		return false
	var path := autosave_path(lane)
	_backup_before_write(path)
	if not _write_atomic(path, JSON.stringify(cap)):
		return false
	if slot == 0:
		autosave_lane = lane
	return true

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
	var v := _ver_of(parsed)
	return {
		"empty": false,
		"essence": int(parsed.get("essence", 0)),
		"level": int(parsed.get("level", 1)),
		"score": int(parsed.get("score", 0)),
		"timestamp": int(parsed.get("timestamp", 0)),
		"ver": v,
		"too_new": v > SAVE_VER,  # B7: written by a future game — menu may flag it
	}

# Version of a save: missing/garbage ver means ver 0 (pre-B7 writes).
func _ver_of(parsed: Dictionary) -> int:
	var v = parsed.get("ver", 0)
	return int(v) if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) else 0

# Migration chain (B7): walks a save up one schema step at a time until it is
# at SAVE_VER. Returns {} when the save is NEWER than this game — callers treat
# that as refuse-to-load. Each future schema bump adds a step below; keep them
# pure dict transforms so the chain stays testable.
func _migrate(parsed: Dictionary) -> Dictionary:
	var v := _ver_of(parsed)
	if v > SAVE_VER:
		return {}
	while v < SAVE_VER:
		# step v -> v+1. v0->v1: pre-versioning saves; every field already
		# restores leniently in _apply (defaults + junk guards), so the only
		# required transform is tagging it. v1->v2 (B6 part 2) added "ng_plus";
		# _apply defaults a missing field to 0, so tagging is again the whole
		# step. Future steps live here.
		parsed["ver"] = v + 1
		v += 1
	return parsed

# Shared load gate: returns the migrated save, or {} when unusable (unreadable,
# corrupt, or newer than this game). Sets last_load_error on refusal.
func _usable(parsed: Dictionary) -> Dictionary:
	last_load_error = ""
	if parsed.is_empty():
		return {}
	var v := _ver_of(parsed)
	if v > SAVE_VER:
		last_load_error = "SAVE FROM A NEWER GAME (v%d) - THIS BUILD READS UP TO v%d" % [v, SAVE_VER]
		return {}
	return _migrate(parsed)

func _apply(parsed: Dictionary, game) -> void:
	# B6 part 2: restore ascension BEFORE start_game() runs (below) - the fresh
	# run must already sit on the raised baseline. Junk defaults/clamps like the
	# rest of the lenient restores; missing field (pre-v2 save) reads as 0.
	var ng = parsed.get("ng_plus", 0)
	if typeof(ng) == TYPE_INT or typeof(ng) == TYPE_FLOAT:
		ng_plus = maxi(0, mini(int(ng), Game.NG_MAX))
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
	# R4: extended-rank gate progress (monotonic - old saves without it keep ours)
	var bl = parsed.get("best_level", 0)
	if typeof(bl) == TYPE_INT or typeof(bl) == TYPE_FLOAT:
		best_level = maxi(best_level, int(bl))
	if equipped_weapon != "" and not unlocked_weapons.has(equipped_weapon):
		equipped_weapon = ""
	# R5b: fuel rides the save; junk (negatives, non-ints, unknown cells) is
	# dropped or clamped, same discipline as the upgrade-rank restore above
	var fl = parsed.get("fuel", {})
	var clean_fuel := {}
	if typeof(fl) == TYPE_DICTIONARY:
		for k in fl:
			var v = fl[k]
			# JSON parses every number as FLOAT — accept both, like the ranks restore
			if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and v > 0 and _is_fuel_row(str(k)):
				clean_fuel[str(k)] = int(v)
	fuel = clean_fuel
	var fr = parsed.get("fuel_ranks", {})
	var clean_fr := {}
	if typeof(fr) == TYPE_DICTIONARY:
		for k in fr:
			var v = fr[k]
			if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and v >= 0 and int(v) <= fuel_max_rank(str(k)) and _is_fuel_row(str(k)):
				clean_fr[str(k)] = int(v)
	fuel_ranks = clean_fr
	# NUKE stock rides the save with the same junk discipline; old saves without
	# the key simply start at zero (no migration needed)
	var nsk = parsed.get("nuke_stock", 0)
	if typeof(nsk) == TYPE_INT or typeof(nsk) == TYPE_FLOAT:
		nuke_stock = clampi(int(nsk), 0, NUKE_MAX)
	else:
		nuke_stock = 0
	# #24: overclock token stock rides the save, junk-tolerant like nuke_stock
	var ock = parsed.get("overclock_tokens", 0)
	if typeof(ock) == TYPE_INT or typeof(ock) == TYPE_FLOAT:
		overclock_tokens = clampi(int(ock), 0, OVERCLOCK_TOKENS_MAX)
	else:
		overclock_tokens = 0
	# #22: shop rotation + build locker ride the save, junk-tolerant
	var sr = parsed.get("shop_rotation", 0)
	if typeof(sr) == TYPE_INT or typeof(sr) == TYPE_FLOAT:
		shop_rotation = clampi(int(sr), 0, SHOP_ROTATION_MAX)
	else:
		shop_rotation = 0
	var raw_b = parsed.get("builds", [])
	var clean_b: Array = []
	if typeof(raw_b) == TYPE_ARRAY:
		for bi in mini(raw_b.size(), BUILD_SLOTS):
			var ent = raw_b[bi]
			var cb: Array = []
			if typeof(ent) == TYPE_ARRAY:
				cb = _norm_build(ent)
				while cb.size() < BUILD_MAX_MODS:
					cb.append("")
			clean_b.append(cb)
	builds = clean_b
	_ensure_builds()
	# Tutorial seen-list rides the save the same way (junk-tolerant)
	var ts = parsed.get("tut_seen", {})
	tut_seen = ts if ts is Dictionary else {}
	# R4: bought-continue count rides the save (reload can't re-buy it free)
	var cb = parsed.get("continues_bought", 0)
	if typeof(cb) == TYPE_INT or typeof(cb) == TYPE_FLOAT:
		continues_bought = maxi(0, int(cb))
	# R5c: forge ranks ride the save with the same junk discipline — known
	# weapons only, ints (JSON floats accepted), clamped to the rank caps
	var wu = parsed.get("weapon_up", {})
	var clean_wu := {}
	if typeof(wu) == TYPE_DICTIONARY:
		for k in wu:
			if not _is_fuel_row(str(k)):
				continue
			var d = wu[k]
			if typeof(d) != TYPE_DICTIONARY:
				continue
			var cd := {}
			for kind in ["power", "charge"]:
				var v = d.get(kind, 0)
				if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and v >= 0:
					cd[kind] = mini(int(v), Game.POWER_MAX if kind == "power" else Game.CHARGE_MAX)
			if not cd.is_empty():
				clean_wu[str(k)] = cd
	weapon_up = clean_wu
	# N9: the hull frame rides the save with the same junk discipline — known
	# ids only (strings), missing key (pre-N9 save) or junk reads as default.
	var sh = parsed.get("ship_hull", "")
	ship_hull = str(sh) if typeof(sh) == TYPE_STRING and Game.hull_valid(str(sh)) else "sierpinski"
	# CHAR1: same junk discipline for the pilot pick
	var sp = parsed.get("ship_pilot", "")
	ship_pilot = str(sp) if typeof(sp) == TYPE_STRING and Game.pilot_valid(str(sp)) else "ace"
	# restore run progress into a fresh player (full shield/stamina/revives)
	game.start_game()
	if game.player:
		game.player.level = maxi(1, int(parsed.get("level", 1)))
		game.player.xp = maxi(0, int(parsed.get("xp", 0)))
		game.player.xp_to_next = maxi(1, int(parsed.get("xp_to_next", 60)))
		game.player.weapon_powerup = maxi(0, int(parsed.get("weapon_powerup", 0)))
		# #12: level-up run buff picks (per-run): known ids only, junk dropped
		var rb_raw = parsed.get("run_buffs", {})
		var rb := {}
		if typeof(rb_raw) == TYPE_DICTIONARY:
			for k in rb_raw:
				var v = rb_raw[k]
				if Game.LEVEL_BUFFS.has(str(k)) and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and int(v) > 0:
					rb[str(k)] = mini(int(v), 99)
		game.player.run_buffs = rb
		# #7: weapon mastery xp (per-run): known weapon keys only, positive ints
		var wm_raw = parsed.get("weapon_mastery", {})
		var wm := {}
		if typeof(wm_raw) == TYPE_DICTIONARY:
			for k in wm_raw:
				var v = wm_raw[k]
				if Game.mastery_valid(str(k)) and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and int(v) > 0:
					wm[str(k)] = mini(int(v), Game.MASTERY_XP_CAP)
		game.player.weapon_mastery = wm
		recompute(game.player)
		var pos = parsed.get("position", [220.0, 400.0])
		if typeof(pos) == TYPE_ARRAY and pos.size() == 2:
			game.player.position = Vector2(float(pos[0]), float(pos[1]))
	game.score = maxi(0, int(parsed.get("score", 0)))
	game.level = maxi(1, int(parsed.get("level", 1)))
	# boss pacing: restore the threshold + type-cycle position; a stale or
	# missing value must never sit below the restored score (instant chain)
	game.boss_count = maxi(0, int(parsed.get("boss_count", maxi(0, game.level - 1))))
	# legacy floor: at least one full base gap ahead of live score (synced
	# with Game.BOSS_GAP_BASE after the 2026-12-09 pacing retune)
	game.next_boss_score = maxi(game.score + Game.BOSS_GAP_BASE, int(parsed.get("next_boss_score", 0)))
	# B13: run-track window anchor. Old saves lack the key -> fall back to a
	# sane window just below the threshold; charge is clamped either way.
	game.next_boss_from = maxi(0, mini(game.next_boss_score, int(parsed.get("next_boss_from", maxi(0, game.next_boss_score - 900)))))
	# N2: the fallen-champion registry (per-run): junk-tolerant - only ints
	# 0..7, deduped; a missing key (pre-N2 save) reads as nobody fallen yet.
	var fb: Array = []
	var raw_fb = parsed.get("fallen_bosses", [])
	if typeof(raw_fb) == TYPE_ARRAY:
		for v in raw_fb:
			if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) \
					and int(v) >= 0 and int(v) <= 7 and not fb.has(int(v)):
				fb.append(int(v))
	game.fallen_bosses = fb

# #2: shared main-or-backup parse for the load paths. Only a PRESENT but
# corrupt/unreadable main file falls back to its backup; a newer-version main
# file is still refused (no silent load of an older backup). Missing main =
# empty slot, never a backup load.
func _load_parse(path: String) -> Dictionary:
	last_load_used_backup = false
	last_load_report = []
	var main_present := FileAccess.file_exists(path)
	# #2: structural report on the main file (empty = clean / missing)
	var report := diagnose_save(path)
	var raw := _read(path)
	var parsed := _usable(raw)
	if not parsed.is_empty():
		last_load_report = report
		return parsed
	if main_present and _ver_of(raw) <= SAVE_VER:
		last_load_error = ""
		last_load_report = report.duplicate()
		parsed = _usable(_read(backup_path(path)))
		if not parsed.is_empty():
			last_load_used_backup = true
			last_load_report.append("LOADED LAST-GOOD BACKUP COPY")
			return parsed
	return {}

# --- #2 corruption diff report on load ---------------------------------------
# Static structural check of a save file: returns human-readable findings
# (unreadable JSON, too-new version, missing/ill-typed fields, junk entries
# that _apply would drop, out-of-range values, unknown top-level fields).
# It never mutates anything: the lenient _apply still decides what loads.
func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT

func diagnose_save(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ["FILE IS NOT READABLE"]
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return ["FILE IS NOT VALID JSON"]
	var p: Dictionary = parsed
	var v := _ver_of(p)
	if v > SAVE_VER:
		out.append("SAVE IS FROM A NEWER GAME (v%d > v%d)" % [v, SAVE_VER])
	elif not p.has("ver"):
		out.append("MISSING VERSION TAG (READ AS v0)")
	# unknown top-level fields (schema drift / hand edits)
	var known := {"essence": true, "ranks": true, "level": true, "score": true,
		"boss_count": true, "next_boss_score": true, "next_boss_from": true,
		"fallen_bosses": true, "position": true, "weapon_powerup": true,
		"run_buffs": true, "weapon_mastery": true, "xp": true, "xp_to_next": true, "unlocked_weapons": true,
		"equipped_weapon": true, "fuel": true, "fuel_ranks": true, "nuke_stock": true,
		"overclock_tokens": true, "ship_hull": true, "ship_pilot": true, "tut_seen": true, "weapon_up": true,
		"shop_rotation": true, "builds": true,
		"continues_bought": true, "ng_plus": true, "best_level": true,
		"timestamp": true, "ver": true}
	for k in p:
		if not known.has(str(k)):
			out.append("UNKNOWN FIELD: %s" % str(k))
	# scalar ranges
	if p.has("essence") and not (_is_num(p["essence"]) and float(p["essence"]) >= 0.0):
		out.append("ESSENCE IS NOT A NON-NEGATIVE NUMBER")
	if p.has("level") and not (_is_num(p["level"]) and float(p["level"]) >= 1.0):
		out.append("LEVEL IS NOT >= 1")
	if p.has("score") and not (_is_num(p["score"]) and float(p["score"]) >= 0.0):
		out.append("SCORE IS NOT A NON-NEGATIVE NUMBER")
	if p.has("position"):
		var pos = p["position"]
		if typeof(pos) != TYPE_ARRAY or pos.size() != 2 or not _is_num(pos[0]) or not _is_num(pos[1]):
			out.append("POSITION IS MALFORMED")
	if p.has("nuke_stock") and not (_is_num(p["nuke_stock"]) and int(p["nuke_stock"]) >= 0 and int(p["nuke_stock"]) <= NUKE_MAX):
		out.append("NUKE_STOCK OUT OF RANGE")
	if p.has("overclock_tokens") and not (_is_num(p["overclock_tokens"]) and int(p["overclock_tokens"]) >= 0 and int(p["overclock_tokens"]) <= OVERCLOCK_TOKENS_MAX):
		out.append("OVERCLOCK_TOKENS OUT OF RANGE")
	if p.has("shop_rotation") and not (_is_num(p["shop_rotation"]) and int(p["shop_rotation"]) >= 0 and int(p["shop_rotation"]) <= SHOP_ROTATION_MAX):
		out.append("SHOP_ROTATION OUT OF RANGE")
	if p.has("builds"):
		var bd = p["builds"]
		if typeof(bd) != TYPE_ARRAY:
			out.append("BUILDS IS NOT A LIST")
		else:
			var bad_b := 0
			for ent in bd:
				if typeof(ent) != TYPE_ARRAY:
					bad_b += 1
					continue
				if ent.size() > BUILD_MAX_MODS:
					bad_b += 1
				for m in ent:
					if typeof(m) != TYPE_STRING or (str(m) != "" and not Game.MOD_NAME.has(str(m))):
						bad_b += 1
						break
			if bad_b > 0:
				out.append("BUILDS: %d BAD ENTRIES" % bad_b)
	if p.has("ng_plus") and not (_is_num(p["ng_plus"]) and int(p["ng_plus"]) >= 0 and int(p["ng_plus"]) <= Game.NG_MAX):
		out.append("NG_PLUS OUT OF RANGE")
	if p.has("ship_hull") and not (typeof(p["ship_hull"]) == TYPE_STRING and Game.hull_valid(str(p["ship_hull"]))):
		out.append("SHIP_HULL IS UNKNOWN")
	# tables with lenient restores: report how many entries _apply would drop
	if p.has("ranks"):
		var r = p["ranks"]
		if typeof(r) != TYPE_DICTIONARY:
			out.append("RANKS IS NOT A TABLE")
		else:
			var bad := 0
			for id in r:
				var rv = r[id]
				if not _is_num(rv) or float(rv) < 0.0 or float(rv) > max_of(str(id)) or max_of(str(id)) == 0:
					bad += 1
			if bad > 0:
				out.append("RANKS: %d BAD ENTRIES" % bad)
	if p.has("fuel"):
		var fl = p["fuel"]
		if typeof(fl) != TYPE_DICTIONARY:
			out.append("FUEL IS NOT A TABLE")
		else:
			var bad := 0
			for id in fl:
				if not _is_num(fl[id]) or float(fl[id]) <= 0.0 or not _is_fuel_row(str(id)):
					bad += 1
			if bad > 0:
				out.append("FUEL: %d BAD ENTRIES" % bad)
	if p.has("fuel_ranks"):
		var fr = p["fuel_ranks"]
		if typeof(fr) != TYPE_DICTIONARY:
			out.append("FUEL_RANKS IS NOT A TABLE")
		else:
			var bad := 0
			for id in fr:
				if not _is_num(fr[id]) or int(fr[id]) < 0 or int(fr[id]) > fuel_max_rank(str(id)) or not _is_fuel_row(str(id)):
					bad += 1
			if bad > 0:
				out.append("FUEL_RANKS: %d BAD ENTRIES" % bad)
	if p.has("weapon_up"):
		var wu = p["weapon_up"]
		if typeof(wu) != TYPE_DICTIONARY:
			out.append("WEAPON_UP IS NOT A TABLE")
		else:
			var bad := 0
			for id in wu:
				if not _is_fuel_row(str(id)) or typeof(wu[id]) != TYPE_DICTIONARY:
					bad += 1
			if bad > 0:
				out.append("WEAPON_UP: %d BAD ENTRIES" % bad)
	if p.has("unlocked_weapons"):
		var uw = p["unlocked_weapons"]
		if typeof(uw) != TYPE_ARRAY:
			out.append("UNLOCKED_WEAPONS IS NOT A LIST")
		else:
			for w in uw:
				if typeof(w) != TYPE_STRING:
					out.append("UNLOCKED_WEAPONS HAS A NON-STRING ENTRY")
					break
	if p.has("tut_seen") and typeof(p["tut_seen"]) != TYPE_DICTIONARY:
		out.append("TUT_SEEN IS NOT A TABLE")
	if p.has("fallen_bosses"):
		var fb = p["fallen_bosses"]
		if typeof(fb) != TYPE_ARRAY:
			out.append("FALLEN_BOSSES IS NOT A LIST")
		else:
			var bad := 0
			for e in fb:
				if not _is_num(e) or int(e) < 0 or int(e) > 7:
					bad += 1
			if bad > 0:
				out.append("FALLEN_BOSSES: %d BAD ENTRIES" % bad)
	if p.has("run_buffs"):
		var rb = p["run_buffs"]
		if typeof(rb) != TYPE_DICTIONARY:
			out.append("RUN_BUFFS IS NOT A TABLE")
		else:
			var bad := 0
			for id in rb:
				var bv = rb[id]
				if not Game.LEVEL_BUFFS.has(str(id)) or not _is_num(bv) or int(bv) <= 0:
					bad += 1
			if bad > 0:
				out.append("RUN_BUFFS: %d BAD ENTRIES" % bad)
	if p.has("weapon_mastery"):
		var wm = p["weapon_mastery"]
		if typeof(wm) != TYPE_DICTIONARY:
			out.append("WEAPON_MASTERY IS NOT A TABLE")
		else:
			var bad := 0
			for id in wm:
				var mv = wm[id]
				if not Game.mastery_valid(str(id)) or not _is_num(mv) or int(mv) <= 0:
					bad += 1
			if bad > 0:
				out.append("WEAPON_MASTERY: %d BAD ENTRIES" % bad)
	return out

func load_slot(slot: int, game) -> bool:
	var path := slot_path(slot)
	var parsed := _load_parse(path)
	if parsed.is_empty():
		if last_load_error == "" and FileAccess.file_exists(path):
			last_load_error = "SAVE FILE IS CORRUPTED - CANNOT BE READ"
		return false
	active_slot = maxi(1, mini(SLOT_COUNT, slot))  # the run now belongs to this slot's lane
	autosave_lane = 0  # checkpoint lane re-picked on the next checkpoint
	_apply(parsed, game)
	return true

func load_autosave(game, slot: int = 0) -> bool:
	var path := autosave_path(slot if slot > 0 else current_autosave_lane())
	var parsed := _load_parse(path)
	if parsed.is_empty():
		if last_load_error == "" and FileAccess.file_exists(path):
			last_load_error = "AUTOSAVE IS CORRUPTED - CANNOT BE READ"
		return false
	# the loaded run checkpoints back into its own lane from now on
	autosave_lane = _lane(slot) if slot > 0 else current_autosave_lane()
	if slot > 0:
		active_slot = 0  # loaded from an autosave lane, not a save slot
	_apply(parsed, game)
	return true

func slot_summary(slot: int) -> Dictionary:
	return _summary_of(slot_path(slot))

func autosave_summary(slot: int = 0) -> Dictionary:
	return _summary_of(autosave_path(slot))

# #2: a corrupt main file falls back to the backup summary (flagged "backup":
# true) so a recoverable slot never looks empty.
func _summary_of(path: String) -> Dictionary:
	var parsed := _read(path)
	if parsed.is_empty():
		var b := _read(backup_path(path))
		if not b.is_empty() and _ver_of(b) <= SAVE_VER:
			var sb := _summarize(b)
			sb["backup"] = true
			return sb
		return {"empty": true}
	return _summarize(parsed)

func delete_slot(slot: int) -> void:
	var path := slot_path(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path(path)))

# Autosave lanes CAN be deleted (same as save slots, behind a confirm). Pass
# the lane number; 0 maps to the general lane.
func delete_autosave(slot: int = 0) -> void:
	var path := autosave_path(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path(path)))

# --- Stat application (unchanged behavior) ---
# Value of one shard, scaled by wave level (deeper waves pay more) and Attunement.
# R4 rebalance 2026-12-10: level scaling 10%/lvl -> 5%/lvl, attunement 15% -> 10%
# per rank (income was outrunning the ~3.8k catalog by ~wave 15).
func shard_value(base: int, level: int) -> int:
	var v := float(base) * (1.0 + 0.05 * (level - 1)) * (1.0 + 0.10 * rank_of("attunement"))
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
	p.hull_rank = rank_of("hull")
	# R1: holding the deflector drains it — SLOW burn (base 0.45/s ≈ 13s of
	# open projection on a full bar). HULL PLATING slows the burn further
	# (−12% per rank, floor −36%): a fortified ship can park the arc longer.
	p.proj_drain = 0.45 * maxf(0.64, 1.0 - 0.12 * p.hull_rank)
	# R1/F1: dual shields, both capped. AEGIS (always-on pips) base 3; the
	# DEFLECTOR (hold-RMB front arc) base 6. Only HULL PLATING grows them —
	# the old +(level-1) term is gone (F1: ~19 aegis pips by LV14).
	# N9 v2: the chosen hull frame contributes a shield trait (THORN -1).
	var hb: int = int(p.hull_shield_bonus()) if p.has_method("hull_shield_bonus") else 0
	p.shield_max = maxi(1, 3 + int(round(rank_of("hull") * lf)) + hb)
	p.proj_max = maxi(2, 6 + int(round(rank_of("hull") * lf)) + hb)
	# T1: loadout tradeoffs that change stat ceilings (glass/heavy)
	if p.has_mod("glass"):
		p.shield_max = maxi(1, p.shield_max - 1)
		p.proj_max = maxi(2, p.proj_max - 1)
	if p.has_mod("heavy"):
		p.shield_max += 2
		p.proj_max += 2
	# #13: FORTRESS synergy (2+ DEFENSE-tagged mods) adds +1 max shield
	if Game.synergy_active(p.loadout, "fortress"):
		p.shield_max += Game.SYNERGY_SHIELD_BONUS
	p.proj_hp = minf(p.proj_hp, p.proj_max)   # proj_hp is FLOAT: mini() would truncate it
	p.stamina_max = 100.0 + 10.0 * (p.level - 1) + 25.0 * rank_of("reactor") * lf
	# #9: RECOVERY meta rank scales the post-boost stamina regen rate (+25%/rank)
	p.stamina_regen = p.STAMINA_REGEN_BASE * (1.0 + 0.25 * rank_of("stamina_regen"))
	p.weapon_level = 1 + rank_of("overcharge") + p.weapon_powerup
	p.damage_mult = 1.0 + 0.12 * rank_of("damage") * lf
	# time dilation (chrono) meter + rates (R2/D2: 180 pool, 20/s drain = ~9s full bar)
	p.chrono_max = 180.0 + 25.0 * rank_of("chrono_core")
	# #20: LODESTONE meta rank widens the shard pickup radius (+25%/rank)
	p.shard_pickup_mult = 1.0 + 0.25 * rank_of("lodestone")
	# #36: GRAVITON LENS meta rank widens the singularity pull radius (+10%/rank)
	hole_pull_mult = 1.0 + 0.10 * rank_of("graviton")
	p.chrono_recharge = 16.0 * (1.0 + 0.30 * rank_of("chrono_flow"))
	p.chrono_drain = 20.0 * (1.0 - 0.15 * rank_of("chrono_drag"))
	# T1: chronovore widens the meter but slows its recovery
	if p.has_mod("chronovore"):
		p.chrono_max += 50.0
		p.chrono_recharge *= 0.7
	# #12 level-up run buffs (stackable, per-run; read from the player so they
	# survive this recompute on every level-up). Damage + speed multiply in
	# player.dmg_mult()/speed_mult(); these three raise the caps here.
	p.shield_max += int(p.run_buffs.get("aegis", 0))
	p.stamina_max += 20.0 * float(p.run_buffs.get("stamina", 0))
	p.chrono_max += 25.0 * float(p.run_buffs.get("chrono", 0))
	p.shield_max = maxi(1, p.shield_max)
	p.proj_max = maxi(2, p.proj_max)

# Run start: reset pickup counters, apply stats, full heal, set revives.
func apply_to_player(p) -> void:
	p.weapon_powerup = 0
	p.hull = ship_hull  # N9 v2: set BEFORE recompute so hull shield trait applies
	p.pilot = ship_pilot  # CHAR1: same discipline - pilot shield pips ride the recompute
	recompute(p)
	p.shield_hp = p.shield_max
	p.proj_hp = p.proj_max   # R1: run starts with a full deflector too
	p.stamina = p.stamina_max
	p.chrono = p.chrono_max  # start the run with a full chrono meter
	p.equipped_weapon = equipped_weapon
