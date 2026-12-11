extends SceneTree
# R2 chrono-toggle verification:
#   F engages/disengages bullet-time (one press ON, next press OFF), the meter
#   drains while engaged, an empty meter auto-disengages, RMB no longer mirrors
#   chrono (reserved for R1), and leaving the game drops the toggle.
#
# Headless-input gotcha (learned while writing this): Input.parse_input_event
# injects PHYSICAL key state. Controls.just_pressed() is poll-based (edge of
# the per-frame snapshot), so:
#   - a synthetic F held across frames counts as held EVERY frame -> the edge
#     re-fires every frame -> the toggle flips every frame. A held synthetic
#     key can therefore only ever simulate a 1-frame press; real toggling
#     (press, release, press again) cannot be synthesized faithfully.
#   - press + release in the same frame leaves no trace by snapshot time.
# So this test drives one press per phase (held exactly one frame via the
# _f_window net) and PINS the toggle flag for the paths that only need the
# engaged/disengaged state (drain, auto-OFF, pause). The real F->state edge
# is covered by the engage / toggle-off / RMB checks.

var fails := 0
var f := 0
var main
var p

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

# Synthetic F is held only on the two single-frame press windows; anywhere
# else the net releases it so it can never act as a multi-frame hold.
func _f_window() -> bool:
	return f == 2 or f == 6

func _on_frame() -> void:
	f += 1
	if not _f_window() and Input.is_key_pressed(KEY_F):
		key(KEY_F, false)
	match f:
		1:
			main.start_game()
			p = main.player
			p.invincible = 999999
		2:
			key(KEY_F, true)          # one press = ON
		6:
			check("F engages chrono", main.chrono_on, true)
			check("meter draining", p.chrono < p.chrono_max, true)
		7:
			check("still ON after release", main.chrono_on, true)
		8:
			key(KEY_F, true)          # second press = OFF
		12:
			check("F toggles OFF", main.chrono_on, false)
			# Kill the synthetic F hold NOW: the net skips frames 12-22, and a
			# held key re-fires just_pressed every frame - it would flip the
			# pin below straight back off.
			key(KEY_F, false)
		13:
			# auto-OFF path: pin the engaged flag (a synthetic press cannot
			# re-engage after the OFF press - see header) and let it drain.
			# Headless process_frame deltas are TINY (not real-time), so drain
			# over a few frames is small - start near-empty so the 0.5 threshold
			# is crossed quickly, and only assert the toggle drops (the meter
			# value itself is delta-dependent and not worth pinning exactly).
			p.chrono = 0.9
			main.chrono_on = true
		19:
			check("auto-OFF at empty meter", main.chrono_on, false)
			check("meter drained", p.chrono < 0.9, true)
		20:
			p.chrono = p.chrono_max
			main.chrono_on = false    # pin disengaged pre-condition
			mouse(MOUSE_BUTTON_RIGHT, true)
		24:
			check("RMB does not engage chrono", main.chrono_on, false)
			mouse(MOUSE_BUTTON_RIGHT, false)
		25:
			main.chrono_on = true     # pin engaged, then leave the game
		26:
			main.state = "paused"
		28:
			check("pause drops toggle", main.chrono_on, false)
		29:
			quit(1 if fails > 0 else 0)

func key(kc: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = down
	Input.parse_input_event(ev)

func mouse(btn: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = down
	Input.parse_input_event(ev)
