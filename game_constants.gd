extends Node

const WIDTH := 1000
const HEIGHT := 800
const CENTER := Vector2(500, 400)
const FOV := 800.0

# --- Equipment (mods) unlocked by player level, equipped in the pause menu ---
const MOD_NAME := {
	"sharpshot": "SHARPSHOT",
	"overdrive": "OVERDRIVE",
	"aegis": "AEGIS",
	"afterburner": "AFTERBURNER",
	"magnet": "MAGNET",
}
const MOD_DESC := {
	"sharpshot": "+1 damage to every shot",
	"overdrive": "+1 extra bullet per shot",
	"aegis": "shield recharges 2x faster",
	"afterburner": "stamina drains 40% slower",
	"magnet": "powerups drift toward you",
}
const MOD_UNLOCK := {
	"sharpshot": 2,
	"aegis": 3,
	"overdrive": 4,
	"afterburner": 5,
	"magnet": 6,
}

func unlocked_mods(level: int) -> Array:
	var out := []
	var ids := ["sharpshot", "aegis", "overdrive", "afterburner", "magnet"]
	for id in ids:
		if level >= MOD_UNLOCK[id]:
			out.append(id)
	return out

func wrap(p: Vector2) -> Vector2:
	var out := p
	if out.x < 0.0:
		out.x = float(WIDTH)
	elif out.x > float(WIDTH):
		out.x = 0.0
	if out.y < 0.0:
		out.y = float(HEIGHT)
	elif out.y > float(HEIGHT):
		out.y = 0.0
	return out

# --- Difficulty ---
var difficulty := "normal"  # "easy" | "normal" | "hard"
const DIFF_ORDER := ["easy", "normal", "hard"]
const DIFF_MULTS := {
	"easy":   {"lives": 5, "continues": 5, "enemy_hp": 0.7,  "spawn_rate": 1.3,  "drop_chance": 1.5, "essence": 1.25, "shield_bonus": 1},
	"normal": {"lives": 3, "continues": 3, "enemy_hp": 1.0,  "spawn_rate": 1.0,  "drop_chance": 1.0, "essence": 1.0,  "shield_bonus": 0},
	"hard":   {"lives": 2, "continues": 1, "enemy_hp": 1.5,  "spawn_rate": 0.75, "drop_chance": 0.7, "essence": 1.5,  "shield_bonus": -1},
}

func diff_mult(key: String) -> float:
	var d: Dictionary = DIFF_MULTS[difficulty]
	return float(d.get(key, 1.0))

# --- Hyper mode: a faster, more dangerous pace. Has its own easy/normal/hard
# (difficulty) on top, plus an OVERCLOCK toggle that pushes the speed further. ---
var mode := "standard"  # "standard" | "hyper"
var overclock := false  # extra speed, only active while mode == "hyper"
const MODE_ORDER := ["standard", "hyper"]
const MODE_MULTS := {
	"standard": {"enemy_speed": 1.0,  "bullet_speed": 1.0,  "spawn_rate": 1.0,  "player_speed": 1.0,  "essence": 1.0},
	"hyper":    {"enemy_speed": 1.45, "bullet_speed": 1.35, "spawn_rate": 0.7,  "player_speed": 1.25, "essence": 1.5},
}
const OVERCLOCK_MULTS := {"enemy_speed": 1.3, "bullet_speed": 1.2, "spawn_rate": 0.8, "player_speed": 1.2, "essence": 1.3}

func mode_mult(key: String) -> float:
	var m: Dictionary = MODE_MULTS[mode]
	return float(m.get(key, 1.0))

func overclock_mult(key: String) -> float:
	if mode == "hyper" and overclock:
		return float(OVERCLOCK_MULTS.get(key, 1.0))
	return 1.0

func total_mult(key: String) -> float:
	return diff_mult(key) * mode_mult(key) * overclock_mult(key)

func cycle_mode() -> void:
	var idx := MODE_ORDER.find(mode)
	mode = MODE_ORDER[(idx + 1) % MODE_ORDER.size()]
	if mode == "standard":
		overclock = false

func mode_name() -> String:
	return mode.to_upper()

func mode_color() -> Color:
	if mode == "hyper":
		return Color(1.0, 0.3, 0.85) if overclock else Color(1.0, 0.45, 0.65)
	return Color(0.8, 0.8, 1.0)

func cycle_difficulty() -> void:
	var idx := DIFF_ORDER.find(difficulty)
	difficulty = DIFF_ORDER[(idx + 1) % DIFF_ORDER.size()]

func diff_name() -> String:
	return difficulty.to_upper()

func diff_color() -> Color:
	match difficulty:
		"easy":
			return Color(0.3, 0.9, 0.5)
		"hard":
			return Color(1.0, 0.3, 0.3)
	return Color(0.8, 0.8, 1.0)

# --- Boss Weapons (Mega Man style: beat the boss, take their blaster) ---
const BOSS_WEAPONS := {
	"twin_fang": {
		"name": "TWIN FANG",
		"desc": "dual parallel bolts · 2× vs. the Solstice",
		"color": Color(0.3, 0.8, 1.0),
	},
	"nova_burst": {
		"name": "NOVA BURST",
		"desc": "8-way radial burst · 2× vs. the Merkaba Warden",
		"color": Color(0.7, 0.3, 1.0),
	},
	"homing_lance": {
		"name": "HOMING LANCE",
		"desc": "self-seeking lances · 2× vs. Aegis Prime",
		"color": Color(0.2, 0.95, 0.6),
	},
}
