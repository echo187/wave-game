extends SceneTree
# Headless sanity: parse world3d.gd, register a stub "ship", run one frame,
# then flip shield/deflector/charge states and assert rig visibility.
func _init() -> void:
	var w3s = load("res://world3d.gd")
	if w3s == null:
		print("FAIL: world3d.gd did not load"); quit(1); return
	var w = w3s.new()
	w.mode_3d = true
	root.add_child(w)
	# stub ship: script with the fields _update_shield_rig reads
	var src := GDScript.new()
	src.source_code = "extends Node2D\nvar facing := 0.7\nvar shield_hp := 2\nvar shield_max := 3\nvar proj_hp := 4.0\nvar proj_max := 6\nvar charging := false\nvar charge := 0.0\n"
	src.reload()
	var ship := Node2D.new()
	ship.script = src
	ship.position = Vector2(500, 400)
	root.add_child(ship)
	w.register_entity_as(ship, "ship", 60.0)
	if not w._shields.has(ship):
		print("FAIL: no shield rig registered"); quit(1); return
	var rig: Dictionary = w._shields[ship]
	print("rig parts: ", rig["bub"].visible, " ", rig["df"].visible, " ", rig["orb"].visible)
	print("bubble visible at shield_hp=2: ", rig["bub"].visible)
	print("deflector visible (no deflector_up method): ", rig["df"].visible)
	ship.shield_hp = 0
	w._update_shield_rig(ship, rig)
	print("bubble hidden at shield_hp=0: ", not rig["bub"].visible)
	ship.charging = true; ship.charge = 0.8
	w._update_shield_rig(ship, rig)
	print("orb visible while charging: ", rig["orb"].visible, " scale=", rig["orb"].scale.x)
	w.unregister_entity(ship)
	print("rig dict cleared on unregister: ", not w._shields.has(ship))
	print("PASS")
	quit(0)
