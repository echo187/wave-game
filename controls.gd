extends Node
# ============================================================================
# R7 — CONTROLS FOUNDATION (roadmap §0-v8 item 2)
# One action table for every input the game reads. Replaces the ~30 hardcoded
# Input.is_key_pressed(KEY_*) / KEY_* event sites in player.gd + main.gd.
#
# Design (per the roadmap):
#   - Deliberately NOT Godot InputMap actions: settings are hand-rolled, and
#     JSON is simpler to migrate and matches the existing persistence pattern.
#   - Each action maps to an ORDERED LIST of bindings {"kind":"key"|"mouse",
#     "code": int}. Index 0 is the PRIMARY (shown in the CONTROLS page and
#     used for conflict swapping); extra entries are built-in alternates
#     (arrows next to WASD, LMB next to SPACE, ...).
#   - Rebinding replaces the PRIMARY only; alternates survive.
#   - Conflicts: if another action's PRIMARY holds the new binding, the two
#     primaries SWAP (classic rebind behavior). If this action has no primary
#     to swap with, the rebind is REJECTED (returns false).
#   - Changes apply live (every poll reads `binds`) and persist to
#     user://keybinds.json immediately.
#
# R2 (2026-12-10): chrono is a TOGGLE on F alone — the RMB mirror is gone and
#   RMB is reserved for R1's hold-to-project shield. keybinds.json files at
#   ver 1 are migrated on load (mouse bindings dropped from chrono).
# R1 (2026-12-10): the shield is now a DUAL system — a small always-on AEGIS
#   plus a powerful frontal DEFLECTOR projected by HOLDING RMB. The shield
#   action claims RMB by default; keybinds.json files at ver < 3 migrate on
#   load (an empty shield binding takes the RMB default).
# THRUSTER (2026-12-14): the thruster jump claims SPACE. FIRE loses its SPACE
#   primary (LMB remains) so the two actions can never fire together; ver-3
#   files are migrated on load (the SPACE entry is stripped from fire).
# GAMEPAD (2026-12-16, #3+#6): bindings may also be a pad button (K_PAD) or a
#   stick/trigger axis direction (K_AXIS + "dir" -1/1). Keys/mouse stay the
#   primary; pad entries are appended as built-in alternates. ver-4 files get
#   the pad defaults appended once on load (VER 5).
# ============================================================================

const BIND_PATH := "user://keybinds.json"
const VER := 5   # v5: gamepad bindings (pad buttons + axis directions).
                 # ver-1..4 files are migrated on load.

const K_KEY := "key"
const K_MOUSE := "mouse"
const K_PAD := "pad"
const K_AXIS := "axis"
const PAD_DEADZONE := 0.4   # stick/trigger travel needed to count as held

# Ordered action list for the CONTROLS settings page: [action, label, blurb].
const PAGE := [
	["move_up",    "MOVE UP",        "thrust / menu up"],
	["move_down",  "MOVE DOWN",      "thrust / menu down"],
	["move_left",  "MOVE LEFT",      "strafe / menu left"],
	["move_right", "MOVE RIGHT",     "strafe / menu right"],
	["boost",      "BOOST",          "hold while moving (SHIFT) - shows the 8-way dash arrow"],
	["thruster",   "THRUSTER",      "tap: hop - 2nd tap: hover - 3rd tap: SLAM"],
	["fire",       "FIRE / CHARGE",  "hold to charge, release to fire"],
	["secondary",  "SECONDARY FIRE", "tap: volley · hold: charge shot (boss weapon)"],
	["chrono",     "CHRONO",         "toggle bullet-time"],
	["phase",      "PHASE SHIFT",    "spend a charge: phantom duplicates flank you, absorb fire AND shoot"],
	["skill",      "PILOT SKILL",    "your pilot's signature move (ACE lance / BASTION surge / WRAITH dash) - 18s cooldown"],
	["nuke",       "NUKE",           "detonate one stocked nuke: screen-wide wipe - every enemy explodes"],
	["shield",     "DEFLECTOR",      "hold: project the front shield"],
	["pause",      "PAUSE",          "open the pause menu"],
	["confirm",    "CONFIRM",        "menus: select / equip / buy"],
	["back",       "BACK / CANCEL",  "menus: go back"],
	["options",    "OPTIONS",        "open settings (from pause)"],
	["music",      "TOGGLE MUSIC",   "mute / unmute the score"],
	["hangar",     "HANGAR",         "open the ship bay mid-run"],
	["retry",      "INSTANT RETRY",  "game over: skip the hangar"],
	["delete",     "DELETE SAVE",    "save screen: delete a slot"],
	["fullscreen", "FULLSCREEN",     "toggle window / fullscreen"],
]

# Defaults. shield (the R1 deflector) holds RMB; chrono is F-only since R2
# (the RMB mirror was removed so R1 could claim RMB).
const DEFAULTS := {
	"move_up":    [{"kind": K_KEY, "code": KEY_W}, {"kind": K_KEY, "code": KEY_UP},
	               {"kind": K_AXIS, "code": JOY_AXIS_LEFT_Y, "dir": -1}, {"kind": K_PAD, "code": JOY_BUTTON_DPAD_UP}],
	"move_down":  [{"kind": K_KEY, "code": KEY_S}, {"kind": K_KEY, "code": KEY_DOWN},
	               {"kind": K_AXIS, "code": JOY_AXIS_LEFT_Y, "dir": 1}, {"kind": K_PAD, "code": JOY_BUTTON_DPAD_DOWN}],
	"move_left":  [{"kind": K_KEY, "code": KEY_A}, {"kind": K_KEY, "code": KEY_LEFT},
	               {"kind": K_AXIS, "code": JOY_AXIS_LEFT_X, "dir": -1}, {"kind": K_PAD, "code": JOY_BUTTON_DPAD_LEFT}],
	"move_right": [{"kind": K_KEY, "code": KEY_D}, {"kind": K_KEY, "code": KEY_RIGHT},
	               {"kind": K_AXIS, "code": JOY_AXIS_LEFT_X, "dir": 1}, {"kind": K_PAD, "code": JOY_BUTTON_DPAD_RIGHT}],
	"boost":      [{"kind": K_KEY, "code": KEY_SHIFT}, {"kind": K_PAD, "code": JOY_BUTTON_LEFT_SHOULDER}],
	# THRUSTER owns SPACE now; fire is LMB-only so a hop can never also shoot.
	"thruster":   [{"kind": K_KEY, "code": KEY_SPACE}, {"kind": K_PAD, "code": JOY_BUTTON_A}],
	"fire":       [{"kind": K_MOUSE, "code": MOUSE_BUTTON_LEFT}, {"kind": K_AXIS, "code": JOY_AXIS_TRIGGER_RIGHT, "dir": 1}],
	# R5b: the equipped boss weapon fires here — LMB/SPACE stay the PRIMARY
	# blaster. _load() starts from DEFAULTS, so existing keybinds.json files
	# simply pick this up on next launch (no version bump needed).
	"secondary":  [{"kind": K_KEY, "code": KEY_E}, {"kind": K_PAD, "code": JOY_BUTTON_RIGHT_SHOULDER}],
	"chrono":     [{"kind": K_KEY, "code": KEY_F}, {"kind": K_PAD, "code": JOY_BUTTON_Y}],
	# R6: phase shift activation (Q). Added like "secondary" — _load() starts
	# from DEFAULTS, so existing keybinds.json files pick this up automatically.
	"phase":      [{"kind": K_KEY, "code": KEY_Q}, {"kind": K_PAD, "code": JOY_BUTTON_X}],
	# PILOT SKILL (2026-12-19): R on kb. Pad = R3 (right-stick press) - the
	# trigger AXES are already fire (right) / shield (left) and every other
	# digital button is claimed, so R3 is the last free one.
	"skill":      [{"kind": K_KEY, "code": KEY_R}, {"kind": K_PAD, "code": JOY_BUTTON_RIGHT_STICK}],
	# NUKE (2026-12-14): key-activated screen wipe (default N). Like "phase",
	# added straight to DEFAULTS — _load() starts from DEFAULTS, so existing
	# keybinds.json files pick this up automatically (no VER bump needed).
	"nuke":       [{"kind": K_KEY, "code": KEY_N}, {"kind": K_PAD, "code": JOY_BUTTON_LEFT_STICK}],
	"shield":     [{"kind": K_MOUSE, "code": MOUSE_BUTTON_RIGHT}, {"kind": K_AXIS, "code": JOY_AXIS_TRIGGER_LEFT, "dir": 1}],
	"pause":      [{"kind": K_KEY, "code": KEY_ESCAPE}, {"kind": K_KEY, "code": KEY_P}, {"kind": K_PAD, "code": JOY_BUTTON_START}],
	"confirm":    [{"kind": K_KEY, "code": KEY_SPACE}, {"kind": K_KEY, "code": KEY_ENTER}, {"kind": K_PAD, "code": JOY_BUTTON_A}],
	"back":       [{"kind": K_KEY, "code": KEY_H}, {"kind": K_KEY, "code": KEY_ESCAPE},
	               {"kind": K_KEY, "code": KEY_P}, {"kind": K_KEY, "code": KEY_BACKSPACE}, {"kind": K_PAD, "code": JOY_BUTTON_B}],
	"options":    [{"kind": K_KEY, "code": KEY_O}, {"kind": K_PAD, "code": JOY_BUTTON_BACK}],
	"music":      [{"kind": K_KEY, "code": KEY_M}],
	"hangar":     [{"kind": K_KEY, "code": KEY_H}],
	"retry":      [{"kind": K_KEY, "code": KEY_ENTER}],
	"delete":     [{"kind": K_KEY, "code": KEY_X}],
	"fullscreen": [{"kind": K_KEY, "code": KEY_F11}],
}

var binds := {}          # action -> Array[Dictionary]; live, read by every poll
# #3 (2026-12-16): input-profile presets. A profile only changes the ORDER of
# each action's bindings (which device is primary) - it never drops a binding.
#   mouse_kb = keys/mouse first (default order)
#   keyboard = keys before mouse, pad alternates last
#   pad      = gamepad buttons/axes promoted to primary where present
const PROFILES := [
	{"id": "mouse_kb", "name": "MOUSE + KB"},
	{"id": "keyboard", "name": "KEYBOARD"},
	{"id": "pad", "name": "GAMEPAD"},
]
var profile := "mouse_kb"

# per-frame snapshots for edge helpers (just_pressed / released)
var _prev := {}
var _cur := {}

func _ready() -> void:
	_load()
	_prev = _snapshot()
	_cur = _prev

# --- polling helpers ----------------------------------------------------------

func _pad_held(btn: int) -> bool:
	for dev in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev, btn):
			return true
	return false

func _axis_held(axis: int, dir: int) -> bool:
	for dev in Input.get_connected_joypads():
		var v := Input.get_joy_axis(dev, axis)
		if (dir < 0 and v <= -PAD_DEADZONE) or (dir >= 0 and v >= PAD_DEADZONE):
			return true
	return false

func _held(b: Dictionary) -> bool:
	if b.is_empty():
		return false
	match str(b.get("kind", "")):
		K_MOUSE:
			return Input.is_mouse_button_pressed(int(b.get("code", -1)))
		K_PAD:
			return _pad_held(int(b.get("code", -1)))
		K_AXIS:
			return _axis_held(int(b.get("code", -1)), int(b.get("dir", 1)))
	return Input.is_key_pressed(int(b.get("code", -1)))

func pressed(action: String) -> bool:
	for b in binds.get(action, []):
		if _held(b):
			return true
	return false

func _snapshot() -> Dictionary:
	var s := {}
	for a in binds:
		s[a] = pressed(a)
	return s

func _process(_delta: float) -> void:
	_prev = _cur
	_cur = _snapshot()

# Edge helpers (R2's chrono toggle builds on just_pressed). Polling-based:
# a tap shorter than one frame is missed, same as today's is_key_pressed.
func just_pressed(action: String) -> bool:
	return bool(_cur.get(action, false)) and not bool(_prev.get(action, false))

func released(action: String) -> bool:
	return bool(_prev.get(action, false)) and not bool(_cur.get(action, false))

# --- resolution ---------------------------------------------------------------

func matches(action: String, kind: String, code: int) -> bool:
	for b in binds.get(action, []):
		if b.get("kind", "") == kind and int(b.get("code", -1)) == code:
			return true
	return false

# Every action that currently binds this key / mouse button (any slot, not
# just the primary). Handlers check membership, e.g. `if "confirm" in acts`.
func actions_for_key(kc: int) -> Array:
	var out: Array = []
	for a in binds:
		for b in binds[a]:
			if b.get("kind", "") == K_KEY and int(b.get("code", -1)) == kc:
				out.append(a)
				break
	return out

func actions_for_button(btn: int) -> Array:
	return actions_for_code(K_MOUSE, btn)

func actions_for_joy_button(btn: int) -> Array:
	return actions_for_code(K_PAD, btn)

# Axis bindings carry a direction: -1 = negative travel, 1 = positive travel.
func actions_for_axis(axis: int, dir: int) -> Array:
	var out: Array = []
	for a in binds:
		for b in binds[a]:
			if str(b.get("kind", "")) == K_AXIS and int(b.get("code", -1)) == axis and int(b.get("dir", 1)) == dir:
				out.append(a)
				break
	return out

func actions_for_code(kind: String, code: int) -> Array:
	var out: Array = []
	for a in binds:
		for b in binds[a]:
			if b.get("kind", "") == kind and int(b.get("code", -1)) == code:
				out.append(a)
				break
	return out

func is_bound(action: String) -> bool:
	return not binds.get(action, []).is_empty()

func primary(action: String) -> Dictionary:
	var list: Array = binds.get(action, [])
	return list[0] if not list.is_empty() else {}

# --- editing ------------------------------------------------------------------

static func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.get("kind", "") != b.get("kind", "") or int(a.get("code", -1)) != int(b.get("code", -1)):
		return false
	if str(a.get("kind", "")) == K_AXIS:
		return int(a.get("dir", 1)) == int(b.get("dir", 1))
	return true

# Replace an action's PRIMARY binding. Returns false (and changes nothing) if
# the binding is already primary, or if it collides with another action's
# primary and there is no primary here to swap with.
func rebind(action: String, binding: Dictionary) -> bool:
	if not binds.has(action):
		return false
	var list: Array = binds[action]
	# already bound here? promote to primary / no-op
	for i in list.size():
		if _same(list[i], binding):
			if i == 0:
				return true
			list.remove_at(i)
			list.insert(0, binding)
			_save()
			return true
	# conflict: another action's primary holds it -> swap primaries
	for other in binds:
		if other == action or binds[other].is_empty():
			continue
		if _same(binds[other][0], binding):
			if list.is_empty():
				return false   # nothing to swap with - reject
			var old: Dictionary = list[0]
			list[0] = binding
			binds[other][0] = old
			_save()
			return true
	# plain rebind: the old primary is FREED (alternates like the arrow keys
	# stay bound); the new binding becomes primary
	if not list.is_empty():
		list.remove_at(0)
	list.insert(0, binding)
	_save()
	return true

# R6: bind into a specific slot. slot < size replaces that entry (replacing
# the primary frees the old one, same as rebind()); slot == size appends a
# NEW secondary. Rejected if the binding already exists anywhere or another
# action's primary holds it.
func rebind_at(action: String, slot: int, binding: Dictionary) -> bool:
	if not binds.has(action):
		return false
	var list: Array = binds[action]
	for i in list.size():
		if _same(list[i], binding):
			return false   # already bound to this action
	for other in binds:
		if other == action or binds[other].is_empty():
			continue
		if _same(binds[other][0], binding):
			return false   # another action's primary holds it
	if slot < 0:
		slot = 0
	if slot >= list.size():
		list.append(binding)
	else:
		list[slot] = binding
	_save()
	return true

# R6: drop ONE binding (RMB during capture clears the targeted slot).
func remove_binding(action: String, slot: int) -> bool:
	var list: Array = binds.get(action, [])
	if slot < 0 or slot >= list.size():
		return false
	list.remove_at(slot)
	_save()
	return true

# R6: binding count for an action; capture target slots run 0..size, where
# `size` itself means "ADD NEW" (append a secondary).
func binds_count(action: String) -> int:
	return binds.get(action, []).size()

# R6: display name for a capture target slot.
func slot_name(action: String, slot: int) -> String:
	var arr: Array = binds.get(action, [])
	return binding_name(arr[slot]) if slot < arr.size() else "ADD NEW"

# Right-click during capture: the action becomes fully unbound.
func unbind(action: String) -> void:
	if binds.has(action):
		binds[action] = []
		_save()

# --- #3 input-profile presets ---------------------------------------------------
func profile_valid(id: String) -> bool:
	for p in PROFILES:
		if str(p["id"]) == id:
			return true
	return false

func profile_name() -> String:
	for p in PROFILES:
		if str(p["id"]) == profile:
			return str(p["name"])
	return str(PROFILES[0]["name"])

func _profile_rank(kind: String) -> int:
	match profile:
		"pad":
			if kind == K_PAD or kind == K_AXIS:
				return 0
			return 1 if kind == K_KEY else 2
		"keyboard":
			if kind == K_KEY:
				return 0
			return 1 if kind == K_MOUSE else 2
	return 0 if (kind == K_KEY or kind == K_MOUSE) else 1

# Reorder every action's bindings by the profile's device priority (stable:
# bindings of the same rank keep their relative order). Nothing is removed.
func apply_preset(id: String) -> bool:
	if not profile_valid(id):
		return false
	profile = id
	for a in binds:
		var arr: Array = binds[a]
		var out: Array = []
		for rank in 3:
			for b in arr:
				if _profile_rank(str(b.get("kind", ""))) == rank:
					out.append(b)
		binds[a] = out
	_save()
	return true

func next_profile() -> String:
	var idx := 0
	for i in PROFILES.size():
		if str(PROFILES[i]["id"]) == profile:
			idx = i
	return str(PROFILES[(idx + 1) % PROFILES.size()]["id"])

func restore_defaults() -> void:
	binds = _deep_copy(DEFAULTS)
	profile = "mouse_kb"
	_save()

func _deep_copy(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		var arr: Array = []
		for b in src[k]:
			arr.append(_clean_binding(b))
		out[k] = arr
	return out

# Normal shape for a binding: always kind+code; axis bindings also keep dir.
func _clean_binding(b) -> Dictionary:
	var kind := str(b.get("kind", K_KEY))
	var out := {"kind": kind, "code": int(b.get("code", -1))}
	if kind == K_AXIS:
		out["dir"] = -1 if int(b.get("dir", 1)) < 0 else 1
	return out

# --- pretty names (HUD footer hints + the CONTROLS page) ----------------------

const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "WHEEL ^",
	MOUSE_BUTTON_WHEEL_DOWN: "WHEEL v",
}

const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "SELECT", JOY_BUTTON_GUIDE: "GUIDE", JOY_BUTTON_START: "START",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-PAD \u2191", JOY_BUTTON_DPAD_DOWN: "D-PAD \u2193",
	JOY_BUTTON_DPAD_LEFT: "D-PAD \u2190", JOY_BUTTON_DPAD_RIGHT: "D-PAD \u2192",
}

func axis_name(code: int, dir: int) -> String:
	match code:
		JOY_AXIS_LEFT_X: return "LSTICK \u2190" if dir < 0 else "LSTICK \u2192"
		JOY_AXIS_LEFT_Y: return "LSTICK \u2191" if dir < 0 else "LSTICK \u2193"
		JOY_AXIS_RIGHT_X: return "RSTICK \u2190" if dir < 0 else "RSTICK \u2192"
		JOY_AXIS_RIGHT_Y: return "RSTICK \u2191" if dir < 0 else "RSTICK \u2193"
		JOY_AXIS_TRIGGER_LEFT: return "LT"
		JOY_AXIS_TRIGGER_RIGHT: return "RT"
	return "AXIS %d%s" % [code, "+" if dir > 0 else "-"]

func binding_name(b: Dictionary) -> String:
	if b.is_empty():
		return "\u2014"
	var code := int(b.get("code", -1))
	var kind := str(b.get("kind", ""))
	if kind == K_MOUSE:
		return str(MOUSE_NAMES.get(code, "BTN %d" % code))
	if kind == K_PAD:
		return str(PAD_NAMES.get(code, "PAD %d" % code))
	if kind == K_AXIS:
		return axis_name(code, int(b.get("dir", 1)))
	if KEY_NAMES.has(code):
		return str(KEY_NAMES[code])
	if code >= 65 and code <= 90:   # A-Z (ASCII-aligned in Godot)
		return char(code)
	if code >= 48 and code <= 57:   # 0-9
		return char(code)
	return "KEY %d" % code

# "W / \u2191" - every binding of an action, primary first.
func binding_names(action: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for b in binds.get(action, []):
		parts.append(binding_name(b))
	return " / ".join(parts) if parts.size() > 0 else "\u2014"

# Human-readable name for an action (second column of PAGE), e.g. "FIRE / CHARGE".
func action_label(action: String) -> String:
	for row in PAGE:
		if str(row[0]) == action:
			return str(row[1])
	return action.replace("_", " ").to_upper()

# Primary binding only - compact footers: "W/S select" etc.
func key_label(action: String) -> String:
	var arr: Array = binds.get(action, [])
	return binding_name(arr[0]) if arr.size() > 0 else "\u2014"


const KEY_NAMES := {
	KEY_SPACE: "SPACE", KEY_ENTER: "ENTER", KEY_ESCAPE: "ESC", KEY_SHIFT: "SHIFT",
	KEY_CTRL: "CTRL", KEY_ALT: "ALT", KEY_TAB: "TAB", KEY_BACKSPACE: "BKSP",
	KEY_UP: "\u2191", KEY_DOWN: "\u2193", KEY_LEFT: "\u2190", KEY_RIGHT: "\u2192",
	KEY_QUOTELEFT: "'", KEY_MINUS: "-", KEY_PERIOD: ".", KEY_SLASH: "/",
	KEY_SEMICOLON: ";", KEY_COMMA: ",",
	# D2 F5: function keys (F11 FULLSCREEN used to show as raw "KEY 4194342")
	KEY_F1: "F1", KEY_F2: "F2", KEY_F3: "F3", KEY_F4: "F4", KEY_F5: "F5", KEY_F6: "F6",
	KEY_F7: "F7", KEY_F8: "F8", KEY_F9: "F9", KEY_F10: "F10", KEY_F11: "F11", KEY_F12: "F12",
}

# --- persistence: user://keybinds.json ----------------------------------------

func _save() -> void:
	var out := {"ver": VER, "profile": profile, "binds": {}}
	for a in binds:
		var arr: Array = []
		for b in binds[a]:
			arr.append(_clean_binding(b))
		out["binds"][a] = arr
	var f := FileAccess.open(BIND_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out))

func _valid_binding(b) -> bool:
	if not (b is Dictionary):
		return false
	var kind := str(b.get("kind", ""))
	var c := int(b.get("code", -1))
	if kind == K_KEY:
		# plain keys are ASCII (65-90 etc); special keys (ESC, ENTER, SHIFT,
		# arrows, F11, BKSP) live at 1<<22+ - anything positive is a real keycode
		return c > 0
	if kind == K_MOUSE:
		return c >= MOUSE_BUTTON_LEFT and c <= MOUSE_BUTTON_WHEEL_DOWN
	if kind == K_PAD:
		return c >= 0 and c < JOY_BUTTON_MAX
	if kind == K_AXIS:
		var d := int(b.get("dir", 0))
		return c >= 0 and c < JOY_AXIS_MAX and (d == -1 or d == 1)
	return false

func _load() -> void:
	binds = _deep_copy(DEFAULTS)
	if not FileAccess.file_exists(BIND_PATH):
		return
	var f := FileAccess.open(BIND_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var ver := int(parsed.get("ver", 0))
	if ver != VER and ver != 1 and ver != 2 and ver != 3 and ver != 4:
		return   # unknown / future version: keep defaults
	var prof := str(parsed.get("profile", "mouse_kb"))
	profile = prof if profile_valid(prof) else "mouse_kb"
	var src = parsed.get("binds", {})
	if not (src is Dictionary):
		return
	for a in DEFAULTS:
		if not src.has(a):
			continue  # absent -> default already in place
		var arr = src[a]
		if not (arr is Array):
			continue
		var clean: Array = []
		for b in arr:
			if _valid_binding(b):
				clean.append(_clean_binding(b))
		binds[a] = clean
	# v1 -> v2 migration (R2): chrono became an F-only toggle and the old RMB
	# mirror would collide with R1's shield binding. Everything else survives.
	if ver < 2:
		var ch: Array = []
		for b: Dictionary in binds.get("chrono", []):
			if str(b.get("kind", "")) != K_MOUSE:
				ch.append(b)
		binds["chrono"] = ch
	# v2 -> v3 migration (R1): the shield action existed but was deliberately
	# unbound; it now claims RMB. Anything the player already set survives.
	if ver < 3:
		if binds.get("shield", []).is_empty():
			binds["shield"] = [{"kind": K_MOUSE, "code": MOUSE_BUTTON_RIGHT}]
	# v3 -> v4 (THRUSTER): SPACE was demoted from FIRE so the thruster jump can
	# own it. Only the SPACE key entry is stripped - a player-rebound fire key
	# (or LMB) survives untouched.
	if ver < 4:
		var fs: Array = []
		for b: Dictionary in binds.get("fire", []):
			if not (str(b.get("kind", "")) == K_KEY and int(b.get("code", -1)) == KEY_SPACE):
				fs.append(b)
		binds["fire"] = fs
	# v4 -> v5 (gamepad pass): pre-pad files hold key/mouse bindings only, so
	# the default pad bindings are appended once for every action. Anything the
	# file already has (including pad binds) is left alone.
	if ver < 5:
		for a in DEFAULTS:
			for d in DEFAULTS[a]:
				if str(d.get("kind", "")) != K_PAD and str(d.get("kind", "")) != K_AXIS:
					continue
				var have := false
				for b in binds.get(a, []):
					if _same(b, d):
						have = true
						break
				if not have:
					if not binds.has(a):
						binds[a] = []
					binds[a].append(_clean_binding(d))
	_save()   # persist the migrated file so it isn't re-migrated every load
