extends Node

const WIDTH := 1280
# --- P1 deck + play-area constants (2026-12-13 #3) ---
# The arena floor slab is CUT to a band (world3d reads these), and the player's
# movement area follows as a TRAPEZOID traced from the user's red arrows.
# 2026-12-13 (v2, user-drawn lines on a 1080p capture): the deck no longer
# fills the frame. The floor is CUT to the band between the user's two red
# lines - far edge at arena y=144 (screen y~436 vs the drawn 430), near edge
# at arena y=784 (screen y~977 vs the drawn 985). Both ends land exactly on
# 64px grid lines (grid phase is set by the NEAR extension alone: y0 =
# -360-ext_n must stay 24 mod 64, so ext_n in multiples of 64; the far end
# 360+ext_f=216 = -424+64*10 also lands on a line). Negative FAR ext = the
# deck starts INSIDE the arena; above it is dome/starfield void, and so is the
# strip below the near edge (behind the HUD).
const FLOOR_FAR_EXT := -144.0  # deck far edge cuts INTO the arena (arena y=144)
const FLOOR_NEAR_EXT := 64.0   # deck near edge (arena y=784), just shy of screen bottom
# Ship trapezoid follows the user's red arrows (screen x~25/1900, y~450/930):
# solved through the pinhole camera (eye (0,7.6,-6.4), vfov 62, F~899px@1080p)
# -> half-width ~1140 at the top row, ~744 at the bottom row of the arrows.
const PLAY_TOP := 180.0        # ship centre limit, far end (deck edge + 36 px)
const PLAY_BOTTOM := 750.0     # ship centre limit, near end (arrow bottom, on deck)
const PLAY_HW_TOP := 1140.0    # trapezoid half-width at PLAY_TOP (arena px)
const PLAY_HW_BOT := 744.0     # trapezoid half-width at PLAY_BOTTOM (arena px)
# --- Boss pacing (tuned 2026-12-09: bosses appeared too early) ---
# Score the first boss needs, the gap between bosses (grows with level), and
# the run level where bosses start drawing escort enemies.
# 2026-12-09 retune #2: triple shot racks score fast, so the gaps grew again
const BOSS_FIRST := 1400
const BOSS_GAP_BASE := 1400
const BOSS_GAP_STEP := 150
const BOSS_GAP_CAP := 6000
# Boss-fight escalation (2026-12-09 playtest #2):
#   - bosses 1-3 fight alone; escorts join from the 4th boss onward
#   - duos (2-boss fights) start at wave BOSS_DUO_LEVEL (10); the FIRST duo
#     is escort-free, duos after it draw escorts
#   - from wave BOSS_ELITE_LEVEL (15) the boss archetypes also roam the
#     standard spawn pool as elites
const BOSS_DUO_LEVEL := 10
const BOSS_ESCORT_COUNT := 4
const BOSS_ELITE_LEVEL := 15
const HEIGHT := 720
# R3: absolute sanity cap for a run's score - makes overflow impossible and
# bounds what the derived high score can ever show.
const SCORE_CAP := 999999999
const CENTER := Vector2(640, 360)
const FOV := 800.0

# --- Equipment (mods) unlocked by player level, equipped in the pause menu ---
const MOD_NAME := {
	"sharpshot": "SHARPSHOT",
	"overdrive": "OVERDRIVE",
	"aegis": "AEGIS",
	"afterburner": "AFTERBURNER",
	"magnet": "MAGNET",
	# T1: tradeoff mods - every one gives up something for its edge
	"glass": "GLASS CANNON",
	"heavy": "HEAVY HULL",
	"chronovore": "CHRONOVORE",
	"berserk": "BERSERK",
	"scavenger": "SCAVENGER",
	"scholar": "SCHOLAR",
	"runner": "RUNNER",
	"laststand": "LAST STAND",
}
const MOD_DESC := {
	"sharpshot": "+1 damage to every shot",
	"overdrive": "+1 extra bullet per shot",
	"aegis": "shield recharges 2x faster",
	"afterburner": "stamina drains 40% slower",
	"magnet": "powerups drift toward you",
	"glass": "+50% damage, max shield -1",
	"heavy": "+2 max shield, -20% speed",
	"chronovore": "+50 chrono meter, 30% slower recharge",
	"berserk": "+50% damage while shield is 1 or less",
	"scavenger": "+50% essence, -40% powerup drops",
	"scholar": "+50% XP, -15% damage",
	"runner": "+20% speed, stamina drains 50% faster",
	"laststand": "once per wave, survive a lethal hit at 1 shield",
}
# Insertion order == ascending unlock level; unlocked_mods() relies on it.
const MOD_UNLOCK := {
	"sharpshot": 2,
	"aegis": 3,
	"overdrive": 4,
	"afterburner": 5,
	"magnet": 6,
	"glass": 7,
	"heavy": 8,
	"chronovore": 9,
	"berserk": 10,
	"scavenger": 11,
	"scholar": 12,
	"runner": 13,
	"laststand": 14,
}

# --- #12: level-up run buffs (2026-12-15) -----------------------------------
# The level-up choice card offers 3 of these at random; the pick applies for
# the rest of THIS run (stacks; cleared with the player on every new run/load).
# Effects: power -> player.dmg_mult() x1.15 per stack, swift -> speed_mult()
# x1.10, aegis/stamina/chrono caps -> Meta.recompute (+1 shield pip / +20
# stamina / +25 chrono), vital -> +1 life in main. Ids are save-validated.
const LEVEL_BUFFS := {
	"power":   {"name": "POWER",      "desc": "+15% bullet damage",  "color": Color(1.0, 0.55, 0.3)},
	"swift":   {"name": "SWIFT",      "desc": "+10% move speed",     "color": Color(0.4, 0.9, 1.0)},
	"aegis":   {"name": "AEGIS +1",   "desc": "+1 max shield pip",   "color": Color(0.4, 1.0, 0.6)},
	"chrono":  {"name": "CHRONO +25", "desc": "+25 max chrono meter", "color": Color(0.75, 0.55, 1.0)},
	"stamina": {"name": "ENDURANCE",  "desc": "+20 max stamina",     "color": Color(1.0, 0.85, 0.35)},
	"vital":   {"name": "VITALITY",   "desc": "+1 life",             "color": Color(1.0, 0.5, 0.75)},
	# #7 alt-fire variants (2026-12-16): run-buff mods that change HOW a
	# weapon fires. burst: every 3rd primary tap fires a fan of (3 + stacks)
	# bolts. charge_mod: +25% charge speed per stack (primary + secondary).
	"burst":   {"name": "BURST MOD",  "desc": "every 3rd tap fires a fan of 3+ bolts", "color": Color(1.0, 0.7, 0.35)},
	"charge_mod": {"name": "CHARGE MOD", "desc": "+25% charge speed per stack",     "color": Color(0.5, 0.9, 1.0)},
}

# N9: ship hull table — the fractal frames selectable in the title hangar.
# ids map onto world3d._ship_mesh(hull) (3-D proxy) and the player's 2-D draw
# dispatch; save restore validates against these (junk -> default).
const SHIP_HULLS := [
	{"id": "sierpinski", "name": "LATTICE", "desc": "Sierpinski frame - the original, balanced"},
	{"id": "merkaba", "name": "MERKABA", "desc": "Twin tetrahedra - the light sigil hull"},
	{"id": "stellated", "name": "THORN", "desc": "Stellated dodeca - spiked attack frame"},
]
const SHIP_HULL_DEFAULT := "sierpinski"

func hull_valid(id: String) -> bool:
	for h in SHIP_HULLS:
		if str(h["id"]) == id:
			return true
	return false

func hull_name(id: String) -> String:
	for h in SHIP_HULLS:
		if str(h["id"]) == id:
			return str(h["name"])
	return SHIP_HULL_DEFAULT.to_upper()

func unlocked_mods(level: int) -> Array:
	# Data-driven off MOD_UNLOCK (single source of truth) instead of a
	# hardcoded id list - new mods are dict entries only.
	var out := []
	for id in MOD_UNLOCK:
		if level >= int(MOD_UNLOCK[id]):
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

# --- #24 Overclock tokens: essence sink. Bought in the hangar ARSENAL, armed
# and spent at the next run start (main.start_game mirrors them here). Each
# token stacks the run's difficulty mults and pays more essence income. ---
const OVERCLOCK_TOKENS_MAX := 3
const OVERCLOCK_TOKEN_MULTS := {
	"enemy_hp": 1.15, "enemy_speed": 1.08, "bullet_speed": 1.06,
	"spawn_rate": 0.92, "player_speed": 1.05, "essence": 1.25,
}
var overclock_tokens := 0  # tokens armed for THIS run (0..OVERCLOCK_TOKENS_MAX)

func overclock_token_mult(key: String, n: int = -1) -> float:
	var t: int = clampi(overclock_tokens if n < 0 else n, 0, OVERCLOCK_TOKENS_MAX)
	if t <= 0 or not OVERCLOCK_TOKEN_MULTS.has(key):
		return 1.0
	return pow(float(OVERCLOCK_TOKEN_MULTS[key]), float(t))

func overclock_mult(key: String) -> float:
	var m := 1.0
	if mode == "hyper" and overclock:
		m *= float(OVERCLOCK_MULTS.get(key, 1.0))
	return m * overclock_token_mult(key)

func total_mult(key: String) -> float:
	return diff_mult(key) * mode_mult(key) * overclock_mult(key) * ng_mult(ng_plus, key)

# --- B6 part 2 (v7 T10): NG+ / ascension. Ascending keeps the meta profile
# (essence, ranks, weapons, fuel) but raises the baseline: enemy hp climbs
# NG_HP_STEP per level, essence income climbs NG_ESSENCE_STEP to pay for it,
# and the spawn INTERVAL shrinks NG_SPAWN_STEP per level (floor 0.6x). The
# level lives on Meta (it rides the save, schema v2) and is mirrored here by
# main.start_game() so total_mult picks it up with zero other call-site churn.
var ng_plus := 0
const NG_MAX := 9
const NG_FROM_LEVEL := 20  # matches ELITE_FROM_LEVEL: endless elites are the NG+ door
const NG_HP_STEP := 0.35
const NG_ESSENCE_STEP := 0.20
const NG_SPAWN_STEP := 0.06
const NG_SPAWN_FLOOR := 0.6

# Pure: multiplier for (ng level, key). Unknown keys are 1.0 - NG+ only bends
# hp / essence / spawn pressure, never lives, continues or speed.
func ng_mult(ng: int, key: String) -> float:
	var n := maxi(0, mini(ng, NG_MAX))
	match key:
		"enemy_hp":
			return 1.0 + NG_HP_STEP * float(n)
		"essence":
			return 1.0 + NG_ESSENCE_STEP * float(n)
		"spawn_rate":
			return maxf(NG_SPAWN_FLOOR, 1.0 - NG_SPAWN_STEP * float(n))
	return 1.0

func can_ascend(level: int) -> bool:
	return level >= NG_FROM_LEVEL and ng_plus < NG_MAX

# --- #16 NG+ boss affixes: from NG+1 on every boss spawns with 1-3 affixes ---
# Data-driven id -> {name, desc}; the effects live in the BossBase hooks
# (attack_cd / telegraph wind-up / damage taken / max hp).
const BOSS_AFFIXES := {
	"frenzy":  {"name": "FRENZY",  "desc": "attacks come faster"},
	"armored": {"name": "ARMORED", "desc": "takes 30% less damage"},
	"vital":   {"name": "VITAL",   "desc": "more hp"},
	"haste":   {"name": "HASTE",   "desc": "shorter wind-up"},
}
const BOSS_AFFIX_MAX := 3
const AFFIX_FRENZY_CD := 0.78      # attack-pause multiplier
const AFFIX_ARMORED_TAKEN := 0.7   # incoming-damage multiplier
const AFFIX_VITAL_HP := 1.35       # max-hp multiplier
const AFFIX_HASTE_WINDUP := 0.8    # telegraph-frames multiplier

# Affix count per NG+ level: 0 at NG+0, 1 at NG+1..3, 2 at NG+4..6, 3 at NG+7+.
func boss_affix_count(ng: int) -> int:
	if ng <= 0:
		return 0
	return clampi(1 + (mini(ng, NG_MAX) - 1) / 3, 0, BOSS_AFFIX_MAX)

# Pick `boss_affix_count(ng)` distinct affix ids. Pass a seeded RNG for a
# deterministic roll; the default uses the global RNG.
func roll_boss_affixes(ng: int, rng: RandomNumberGenerator = null) -> Array:
	var n := boss_affix_count(ng)
	var pool: Array = BOSS_AFFIXES.keys()
	var out: Array = []
	while out.size() < n and pool.size() > 0:
		var i: int = (rng.randi() % pool.size()) if rng != null else (randi() % pool.size())
		out.append(pool[i])
		pool.remove_at(i)
	return out

# --- B6 (v7 T10): endless escalation. From ELITE_FROM_LEVEL on, ordinary
# spawns may roll as an ELITE variant: ARMORED (2x hp) or CHAMPION (1.3x hp,
# 25% faster). The chance climbs by ELITE_P_STEP per level
# past the floor, capped at ELITE_P_CAP. Elites pay double essence.
const ELITE_FROM_LEVEL := 20
const ELITE_P_BASE := 0.10
const ELITE_P_STEP := 0.02
const ELITE_P_CAP := 0.50
const ELITE_ARMORED_HP := 2.0
const ELITE_CHAMP_HP := 1.3
const ELITE_CHAMP_SPEED := 1.25

func elite_chance(level: int) -> float:
	if level < ELITE_FROM_LEVEL:
		return 0.0
	return minf(ELITE_P_CAP, ELITE_P_BASE + ELITE_P_STEP * float(level - ELITE_FROM_LEVEL))

# Pure given (level, r, force): the test hook pins a kind for deterministic
# checks; r in [0,1) is the roll against the escalating chance.
func elite_roll(level: int, r: float, force := "") -> String:
	if force == "armored" or force == "champion":
		return force
	if r >= elite_chance(level):
		return ""
	return "armored" if randf() < 0.5 else "champion"

# B6 elite tint at the _ent_mat chokepoint: armored sinks to ember-red,
# champion goes gold. Hue-shift only; luminance family stays readable.
func elite_tint(base: Color, kind: String) -> Color:
	if kind == "armored":
		return base.lerp(Color(0.55, 0.12, 0.12), 0.55)
	if kind == "champion":
		return base.lerp(Color(1.0, 0.78, 0.15), 0.60)
	return base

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
	# --- R8 roster (bosses 4-8) -------------------------------------------------
	"hydra_volley": {
		"name": "HYDRA VOLLEY",
		"desc": "five-fang spread · 2× vs. the Fractal Hydra",
		"color": Color(0.7, 0.95, 0.25),
	},
	"lattice_beam": {
		"name": "LATTICE BEAM",
		"desc": "slow heavy beam · 2× vs. the Lattice Titan",
		"color": Color(0.6, 0.78, 1.0),
	},
	"prism_spiral": {
		"name": "PRISM SPIRAL",
		"desc": "refracting arc volley · 2× vs. the Vortex Prism",
		"color": Color(1.0, 0.35, 0.85),
	},
	"shard_chorus": {
		"name": "SHARD CHORUS",
		"desc": "cross of ringing shards · 2× vs. the Shard Choir",
		"color": Color(0.8, 0.7, 1.0),
	},
	"null_void": {
		"name": "NULL VOID",
		"desc": "seeking void orbs · 2× vs. Monolith Null",
		"color": Color(0.55, 0.3, 0.9),
	},
}

# N6 (weapon balance pass): per-weapon IDENTITY WEIGHT applied to BOTH tap
# and charge-volley damage on top of the FORGE ranks. 1.0 = baseline (4 dmg
# per bolt before ranks/player mults). lattice_beam runs 3x because the
# measured table said so: its projectile is the slowest in the game and its
# tap DPS was 1/8th of nova's while its cells cost the second most — the
# retune is 3x dmg + piercing tap bolts (the beam drills a line). See
# tests/_test_n6.gd for the live DPS/TTK harness that found the outlier.
const BOSS_WPN_DMG := {
	"twin_fang": 1.0,
	"nova_burst": 1.0,
	"homing_lance": 1.0,
	"hydra_volley": 1.0,
	"lattice_beam": 3.0,
	"prism_spiral": 1.0,
	"shard_chorus": 1.0,
	"null_void": 1.0,
}

func boss_wpn_dmg(id: String) -> float:
	return float(BOSS_WPN_DMG.get(id, 1.0))

# --- #7 (2026-12-16): per-weapon muzzle FX -------------------------------------
# Every weapon has its own muzzle profile: color (the sigil hue for the boss
# weapons), stray spark count, forward spark-cone count, shockwave ring radii,
# floor flash strength and camera-shake punch. Presentational only - consumed
# by main._muzzle_fx().
const MUZZLE_FX := {
	"blaster":      {"color": Color(1.0, 0.95, 0.6),  "sparks": 2, "cone": 0, "rings": [],           "flash": 0.0,  "shake": 0.0},
	"twin_fang":    {"color": Color(0.3, 0.8, 1.0),   "sparks": 4, "cone": 4, "rings": [8.0],        "flash": 0.25, "shake": 1.5},
	"nova_burst":   {"color": Color(0.7, 0.3, 1.0),   "sparks": 6, "cone": 0, "rings": [10.0],       "flash": 0.30, "shake": 2.0},
	"homing_lance": {"color": Color(0.2, 0.95, 0.6),  "sparks": 3, "cone": 5, "rings": [7.0],        "flash": 0.20, "shake": 1.5},
	"hydra_volley": {"color": Color(0.7, 0.95, 0.25), "sparks": 5, "cone": 5, "rings": [9.0],        "flash": 0.30, "shake": 2.0},
	"lattice_beam": {"color": Color(0.6, 0.78, 1.0),  "sparks": 4, "cone": 0, "rings": [6.0, 11.0],  "flash": 0.35, "shake": 3.0},
	"prism_spiral": {"color": Color(1.0, 0.35, 0.85), "sparks": 6, "cone": 0, "rings": [8.0, 12.0],  "flash": 0.30, "shake": 2.0},
	"shard_chorus": {"color": Color(0.8, 0.7, 1.0),   "sparks": 5, "cone": 0, "rings": [9.0],        "flash": 0.25, "shake": 2.0},
	"null_void":    {"color": Color(0.55, 0.3, 0.9),  "sparks": 4, "cone": 0, "rings": [7.0, 12.0],  "flash": 0.25, "shake": 1.5},
}
const MUZZLE_FX_DEFAULT := {"color": Color(1.0, 0.95, 0.6), "sparks": 2, "cone": 0, "rings": [], "flash": 0.0, "shake": 0.0}

func muzzle_fx(id: String) -> Dictionary:
	if MUZZLE_FX.has(id):
		return MUZZLE_FX[id]
	return MUZZLE_FX_DEFAULT

# --- #8 (2026-12-16): shield-break slow-mo beat --------------------------------
# A hit that empties the last shield layer (AEGIS/overshield) - or a deflector
# that burns out to empty - gets a short automatic slow-motion beat:
# BREAK_SLOWMO_DUR real seconds at BREAK_SLOWMO_SCALE world speed. Free: it
# never touches the chrono meter or the chrono toggle.
const BREAK_SLOWMO_DUR := 0.45
const BREAK_SLOWMO_SCALE := 0.35

# --- #7 (2026-12-16): weapon mastery (per run) ---------------------------------
# Using a weapon builds mastery xp for THAT weapon during a run: damage dealt
# converts to xp (MASTERY_XP_PER_DMG), ranks up at the MASTERY_XP thresholds
# and each rank adds +8% damage for that weapon. "blaster" = the primary
# (normal / hyper / spread / charge bolts).
const MASTERY_BLASTER := "blaster"
const MASTERY_XP := [0, 50, 150, 350]   # cumulative xp for rank 0 / 1 / 2 / 3
const MASTERY_MAX_RANK := 3
const MASTERY_DMG_PER_RANK := 0.08
const MASTERY_XP_PER_DMG := 0.5
const MASTERY_XP_CAP := 999999

func mastery_valid(id: String) -> bool:
	return id == MASTERY_BLASTER or BOSS_WEAPONS.has(id)

# Which mastery track a bullet type belongs to ("" = untracked, e.g. parry).
func mastery_weapon_key(type: String) -> String:
	if BOSS_WEAPONS.has(type):
		return type
	if type == "normal" or type == "hyper" or type == "spread" or type == "charge":
		return MASTERY_BLASTER
	return ""

# R5b: boss-weapon fuel is table-driven, one row per cell — the same shape as
# Meta.UPGRADES, so R8's new bosses are data rows: add the row + the drop
# source and the shop, persistence and HUD pick it up for free.
#   fuel_base  cells in the first (cheapest) pack
#   fuel_step  extra cells per rank bought (rank 0/1/2/3 -> base/+1/+2/+3)
#   fuel_price essence per rank (rank r costs base_price * (r + 1))
const FUEL_ROWS := [
	{"id": "twin_fang", "label": "TWIN FANG CELLS", "base": 24, "step": 8, "price": 30},
	{"id": "nova_burst", "label": "NOVA BURST CELLS", "base": 16, "step": 6, "price": 40},
	{"id": "homing_lance", "label": "LANCE CELLS", "base": 16, "step": 6, "price": 40},
	# R8: heavy hitters carry fewer, pricier cells; spreads carry more.
	{"id": "hydra_volley", "label": "HYDRA FANGS", "base": 20, "step": 8, "price": 35},
	{"id": "lattice_beam", "label": "BEAM CELLS", "base": 12, "step": 4, "price": 50},
	{"id": "prism_spiral", "label": "PRISM CELLS", "base": 18, "step": 6, "price": 40},
	{"id": "shard_chorus", "label": "CHORUS CELLS", "base": 16, "step": 6, "price": 45},
	{"id": "null_void", "label": "VOID CELLS", "base": 12, "step": 4, "price": 55},
]

# --- R5c: boss-weapon recharge + charge shot + FORGE -------------------------
# Cells trickle back during a run (one per REGEN_EVERY seconds, up to
# REGEN_CAP — drops and purchases stack on top). HOLDING the secondary winds
# the charge shot (same 0.9 s as the primary, 54 fixed steps); releasing at
# full spends CHARGE_COST cells on a heavy piercing volley. The hangar FORGE
# converts cells into per-weapon POWER (volley damage) and CHARGE ranks.
const REGEN_EVERY := 2.5   # seconds per recharged cell
const REGEN_CAP := 12      # the trickle stops here; drops/packs stack above it
const CHARGE_COST := 5     # cells per charge volley (rank does not lower it)
const CONTINUE_COST := 500 # R4 essence sink: base price of a bought continue (doubles per buy)
const CONTINUE_LIVES := 3  # extra lives a continue grants on top of the normal refill
const POWER_MAX := 3       # forge ranks per weapon
const CHARGE_MAX := 3
# F4: PHANTOM VOLLEY - while phase shift burns down, the two duplicates fire
# with the player (fixed-step ticks between their volleys; 42 = ~0.7 s).
const PHANTOM_FIRE_EVERY := 42
const PHANTOM_DMG := 1     # each phantom bullet's fixed damage

# --- B14: new enemy families (torus + stellated) -----------------------------
# HALO (torus family): the ring warden's hole is GENUINE empty space - the
# pure zone test decides safe passage (inside the hole), ring contact (the
# band) and misses (outside). Both player contact and bullet authority route
# through it, so bullets visibly fly through the hole too.
const HALO_HOLE_R := 34.0   # clear inner radius (arena px)
const HALO_TUBE := 13.0     # ring band half-width
func halo_zone(dist: float, hole_r: float = HALO_HOLE_R, tube: float = HALO_TUBE) -> String:
	if dist < hole_r:
		return "safe"
	if dist < hole_r + tube:
		return "hit"
	return "outside"

# STELLA (stellated family): spike cycle. The warden hangs SOFT (vulnerable)
# for most of the cycle, then locks its thorns out - bullets shatter off the
# spikes and its contact radius grows. Pure so the cadence is testable and
# renders/audio can telegraph off the same clock.
const STELLA_PERIOD := 240.0     # frames per full cycle (~4 s at 60 fps)
const STELLA_SPIKE_FRAC := 0.40  # share of the cycle spent spiked
func stella_spiked(frame: float) -> bool:
	return fposmod(frame, STELLA_PERIOD) < STELLA_PERIOD * STELLA_SPIKE_FRAC

# --- B13: run track (map / progression) --------------------------------------
# The arena is single-screen, so "where am I in the run" gets a HUD timeline:
# one full region cycle wide (10 regions x 2 waves = 20), needle at the current
# wave, boss-charge bar under it. Pure helpers so the geometry is testable and
# the draw code stays dumb.
const TRACK_CYCLE := 20  # mirrors Background: WAVES_PER_REGION x REGIONS.size()

# Position of a level inside the repeating region cycle, 1..cycle.
func cycle_wave(level: int, cycle: int = TRACK_CYCLE) -> int:
	return ((level - 1) % maxi(1, cycle)) + 1

# 0..1 progress toward the next boss: score window [from, to). Pure; guards
# both a zero span and an inverted span so the HUD can never divide by it.
func boss_charge(score: int, from: int, to: int) -> float:
	var span := to - from
	if span <= 0:
		return 0.0
	return clampf(float(score - from) / float(span), 0.0, 1.0)
