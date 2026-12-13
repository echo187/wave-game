extends SceneTree
# B9 (v7 T12): colour-blind palette presets.
#   Pure:        default identity + per-mode override application.
#   Simulation:  Vienot 1999 CVD matrices — every semantically distinct
#                family pair (default hue distance >= 0.06) must stay
#                >= 0.28 apart in simulated sRGB under each preset
#                (tuned values: 0.345 deuter / 0.403 tritan).
#   Integration: SETTINGS "palette" row cycles + persists to settings.json,
#                _load_settings restores Palette.mode. Any pre-existing
#                user://settings.json is backed up and restored on exit.

const FAM := {
	"chaser": [0.07, 0.9, 1.0], "mine": [0.99, 0.9, 1.0],
	"spinner": [0.75, 0.85, 1.0], "striker": [0.55, 0.85, 1.0],
	"skitter": [0.45, 0.85, 1.0], "orbiter": [0.87, 0.85, 1.0],
	"splitter": [0.09, 0.9, 1.0], "bulwark": [0.5917, 0.4, 1.0],
	"nova": [0.13, 0.9, 1.0],
}
const MAT := {
	1: [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413],
		[-0.011820, 0.042940, 0.968881]],
	2: [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602],
		[0.004733, 0.691367, 0.303900]],
}

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-12s want %-12s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

static func _s2l(x: float) -> float:
	return x / 12.92 if x <= 0.04045 else pow((x + 0.055) / 1.055, 2.4)

static func _l2s(x: float) -> float:
	return 12.92 * x if x <= 0.0031308 else 1.055 * pow(x, 1.0 / 2.4) - 0.055

static func sim_col(mode: int, c: Color) -> Color:
	var lin := [_s2l(c.r), _s2l(c.g), _s2l(c.b)]
	var m: Array = MAT[mode]
	var out := []
	for r in 3:
		var acc := 0.0
		for k in 3:
			acc += float(m[r][k]) * lin[k]
		out.append(clampf(acc, 0.0, 1.0))
	return Color(_l2s(out[0]), _l2s(out[1]), _l2s(out[2]))

static func distinct_pairs() -> Array:
	var names: Array = FAM.keys()
	names.sort()
	var ps := []
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: float = FAM[names[i]][0]
			var b: float = FAM[names[j]][0]
			if absf(fposmod(a - b + 0.5, 1.0) - 0.5) >= 0.06:
				ps.append([names[i], names[j]])
	return ps

func _initialize() -> void:
	var path := "user://settings.json"
	if FileAccess.file_exists(path):
		had_file = true
		var fr := FileAccess.open(path, FileAccess.READ)
		if fr:
			backup = fr.get_as_text()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
		6:
			restore_file()
			quit(1 if fails > 0 else 0)

func restore_file() -> void:
	Palette.mode = 0
	main.set_palette_idx = 0
	var d := DirAccess.open("user://")
	if d == null:
		return
	if had_file:
		var fw := FileAccess.open("user://settings.json", FileAccess.WRITE)
		if fw:
			fw.store_string(backup)
	elif d.file_exists("settings.json"):
		d.remove("settings.json")

func run_tests() -> void:
	print("=== palette (B9) ===")
	# --- pure: identity + overrides ---
	Palette.mode = 0
	check("default identity",
		Palette.hsv("chaser", 0.07, 0.9, 1.0), Color.from_hsv(0.07, 0.9, 1.0))
	check("unknown family passes through",
		Palette.hsv("dart", 0.5, 0.9, 1.0), Color.from_hsv(0.5, 0.9, 1.0))
	Palette.mode = 1
	check("deuter chaser -> 0.02",
		Palette.hsv("chaser", 0.07, 0.9, 1.0), Color.from_hsv(0.02, 0.9, 1.0))
	check("deuter mine -> 0.95",
		Palette.hsv("mine", 0.99, 0.9, 1.0), Color.from_hsv(0.95, 0.9, 1.0))
	check("deuter striker -> 0.81",
		Palette.hsv("striker", 0.55, 0.85, 1.0), Color.from_hsv(0.81, 0.85, 1.0))
	Palette.mode = 2
	check("tritan skitter -> 0.21",
		Palette.hsv("skitter", 0.45, 0.85, 1.0), Color.from_hsv(0.21, 0.85, 1.0))
	check("tritan keeps chaser hue",
		Palette.hsv("chaser", 0.07, 0.9, 1.0), Color.from_hsv(0.07, 0.9, 1.0))
	# --- simulation separation ---
	for m in [1, 2]:
		Palette.mode = m
		var cols := {}
		for fam in FAM:
			var fs: Array = FAM[fam]
			cols[fam] = sim_col(m, Palette.hsv(fam, fs[0], fs[1], fs[2]))
		var worst := 9.0
		var wpair := ""
		for p in distinct_pairs():
			var ca: Color = cols[p[0]]
			var cb: Color = cols[p[1]]
			var d: float = sqrt(pow(ca.r - cb.r, 2) + pow(ca.g - cb.g, 2) + pow(ca.b - cb.b, 2))
			if d < worst:
				worst = d
				wpair = "%s/%s" % [p[0], p[1]]
		check("mode %d min pair dist >= 0.28 (worst %s)" % [m, wpair],
			worst >= 0.28, true)
	# --- integration: overlay cycle + persistence ---
	Palette.mode = 0
	main.set_palette_idx = 0
	var i_pal: int = main.SETTINGS_OPTS.find("palette")
	check("palette in SETTINGS_OPTS", i_pal >= 0, true)
	check("value label DEFAULT", main.settings_value(i_pal), "DEFAULT")
	main._settings_cycle(i_pal)
	check("cycle -> 1", main.set_palette_idx, 1)
	check("Palette.mode 1", Palette.mode, 1)
	check("value label RED-GREEN", main.settings_value(i_pal), "RED-GREEN")
	main._settings_cycle(i_pal)
	main._settings_cycle(i_pal)
	check("cycle wraps -> 0", main.set_palette_idx, 0)
	check("Palette.mode wraps -> 0", Palette.mode, 0)
	main.set_palette_idx = 2
	Palette.mode = 2
	main._save_settings()
	main.set_palette_idx = 0
	Palette.mode = 0
	main._load_settings()
	check("load restores idx 2", main.set_palette_idx, 2)
	check("load applies Palette.mode 2", Palette.mode, 2)
	Palette.mode = 0
	print("=== palette: %d fail ===" % fails)
