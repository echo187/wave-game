extends SceneTree
# R5a weapon-selector verification (roadmap §2 R5a / finding F5):
#   - RUN-START COPY: Meta.equipped_weapon reaches a fresh player via
#     Meta.apply_to_player (this path already worked — pinned here as a guard)
#   - LIVE PUSH (the R5a fix itself): equipping through the WEAPONS menu while a
#     run is live (pause -> hangar keeps the run alive) must update
#     player.equipped_weapon immediately. Firing reads the PLAYER, not Meta, so
#     before the fix a mid-run equip silently did nothing until the next run.
#   - RUNTIME BEHAVIOUR (roadmap: "verify weapon_id actually changes bullet
#     behaviour in projectile.gd/fire code"): each equipped weapon must actually
#     change what leaves the ship — bullet count, type and weapon_id per fire
#     mode — plus the default-blaster fallback when "" is equipped.
#
# Timing: no phase depends on frame cadence — every phase drives shoot()
# synchronously inside its frame handler and inspects main.bullets immediately
# (process_frame runs before main._process, so nothing can consume the fresh
# bullets between the call and the checks). Facing is pinned before each shot;
# no mouse events are injected, so mouse_aim stays off either way.
# Saves: this test never touches user:// — no menu save actions run, and the
# 30 s autosave interval is far beyond the ~5 frames the script lives.

var fails := 0
var f := 0
var main
var p
var meta
var saved_unlocked: Array = []
var saved_equipped := ""

func check(label: String, got, want) -> void:
	# numeric-aware compare (same as _test_shield.gd)
	var ok: bool
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func clear_bullets() -> void:
	for b in main.bullets:
		b.queue_free()
	main.bullets.clear()

func equip_via_menu(wid: String) -> void:
	# drive the REAL menu path, exactly like pause -> hangar -> WEAPONS:
	# move the cursor to the row, then confirm
	var list: Array = [""]
	for w in meta.unlocked_weapons:
		list.append(w)
	main.weapon_menu_index = list.find(wid)
	main._handle_weapons_acts(["confirm"])

# R5b: boss weapons fire from the SECONDARY action (default E); the primary
# (LMB/SPACE) is always the default blaster. shoot_pinned drives the trigger
# that actually fires the equipped weapon under test.
func shoot_pinned() -> void:
	p.facing = 0.0
	p.mouse_aim = false
	main.mouse_aim = false
	clear_bullets()
	if p.equipped_weapon == "":
		main.shoot()          # default blaster phases
	else:
		main.fire_secondary() # boss weapon phases

func bullet_types() -> Array:
	var t: Array = []
	for b in main.bullets:
		t.append(b.type)
	return t

func first_wid() -> String:
	# never index blindly: a failed size check must report FAIL, not crash
	return main.bullets[0].weapon_id if main.bullets.size() > 0 else "<none>"

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		1:
			main.start_game()
			p = main.player
			meta = root.get_node("Meta")
			saved_unlocked = meta.unlocked_weapons.duplicate()
			saved_equipped = meta.equipped_weapon
		2:
			# --- phase 1: the run-start copy (Meta.apply_to_player) ---
			meta.unlock_weapon("twin_fang")
			meta.equip_weapon("twin_fang")
			# R5b: boss weapons burn fuel cells — stock the tank so the selector
			# (not the dry-fallback) is what this phase tests
			meta.fuel = {"twin_fang": 99, "nova_burst": 99, "homing_lance": 99}
			main.start_game()   # a fresh run copies Meta -> player
			p = main.player
			check("run start copies equip to player", p.equipped_weapon, "twin_fang")
			shoot_pinned()
			check("twin fang: 2 bullets", main.bullets.size(), 2)
			check("twin fang: bullet type", bullet_types().count("twin_fang"), 2)
			check("twin fang: weapon_id on bullet", first_wid(), "twin_fang")
		3:
			# --- phase 2: THE R5a FIX — mid-run equip reaches the LIVE player ---
			# (before the fix this phase fails: the player keeps twin_fang and
			# every nova check below reports the wrong weapon)
			meta.unlock_weapon("nova_burst")
			equip_via_menu("nova_burst")
			check("menu equip updates Meta", meta.equipped_weapon, "nova_burst")
			check("menu equip reaches LIVE player", p.equipped_weapon, "nova_burst")
			shoot_pinned()
			check("nova burst: 8 bullets", main.bullets.size(), 8)
			check("nova burst: bullet type", bullet_types().count("nova_burst"), 8)
			check("nova burst: weapon_id on bullet", first_wid(), "nova_burst")
		4:
			# --- phase 3: homing lance, then the default-blaster fallback ---
			meta.unlock_weapon("homing_lance")
			equip_via_menu("homing_lance")
			check("menu equip reaches LIVE player (lance)", p.equipped_weapon, "homing_lance")
			shoot_pinned()
			check("homing lance: 2 bullets", main.bullets.size(), 2)
			check("homing lance: bullet type", bullet_types().count("homing_lance"), 2)
			check("homing lance: weapon_id on bullet", first_wid(), "homing_lance")
			# back to the default blaster through the same menu path
			equip_via_menu("")
			p.weapon_level = 1   # level 1 = single shot; the selector is what's under test
			shoot_pinned()
			check("default: Meta equip clears", meta.equipped_weapon, "")
			check("default: player clears too", p.equipped_weapon, "")
			check("default blaster: 1 bullet", main.bullets.size(), 1)
			check("default blaster: bullet type", bullet_types().count("normal"), 1)
			check("default blaster: empty weapon_id", first_wid(), "")
		5:
			# restore in-memory Meta state (process exits right after anyway)
			meta.unlocked_weapons = saved_unlocked
			meta.equipped_weapon = saved_equipped
			quit(1 if fails > 0 else 0)
