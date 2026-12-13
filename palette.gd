class_name Palette
## B9 (v7 T12): colour-blind palette presets. Enemy-family hues remapped at
## bake time — world3d._ent_mat is the single chokepoint (3-D mesh albedo),
## so every semantic family hue there routes through Palette.hsv().
##
## Hue-only remap: saturation/value/luminance are NEVER touched. Luminance
## separation is already good (warm vs cool families, v7 T12) and hit-desat
## readability depends on the value channel staying honest (G3.2).
##
## Preset hues are not vibes: greedy search under Vienot 1999 CVD simulation
## (linear-RGB matrices, sRGB round-trip) maximising the minimum pairwise
## distance between semantically distinct families (default hue distance
## >= 0.06). Measured min distance in simulated sRGB space:
##   identity:   deuter 0.152 / tritan 0.178
##   remapped:   deuter 0.345 / tritan 0.403
## tests/_test_palette.gd re-runs the same simulation and asserts >= 0.28.
##
## Deliberately NOT remapped: "dart" (hue-cycles anyway), "ship" (player
## colour — the cyan anchor must stay put), boss_* (boss_col() overrides),
## bullet/drop (entity-owned), "merkaba" (violet 0.62 — not in the tuned
## set). Shapes and behaviour carry the read regardless.
##
## Materials bake at spawn: changing the preset affects newly spawned
## entities; live enemies keep their old tint until they die. Acceptable
## for an accessibility option (and it re-bakes on every next wave anyway).

const PRESET_NAMES := ["DEFAULT", "RED-GREEN", "BLUE-YELLOW"]

# mode -> family -> replacement hue. Modes absent here are identity.
const OVERRIDES := [
	{},  # 0 default — identity
	{    # 1 red-green (deuteranopia / protanopia)
		"chaser": 0.02, "mine": 0.95, "sniper": 0.95, "ebullet": 0.95,
		"spinner": 0.66, "striker": 0.81, "orbiter": 0.89,
	},
	{    # 2 blue-yellow (tritanopia)
		"skitter": 0.21, "orbiter": 0.71, "bulwark": 0.54, "nova": 0.12,
	},
]

static var mode := 0

# Family-keyed HSV -> possibly-remapped Color. Unknown families pass
# through untouched, so callers can route cosmetic hues through safely.
static func hsv(family: String, h: float, s := 0.9, v := 1.0) -> Color:
	if mode >= 0 and mode < OVERRIDES.size():
		var ov: Dictionary = OVERRIDES[mode]
		if ov.has(family):
			h = float(ov[family])
	return Color.from_hsv(fposmod(h, 1.0), s, v)
