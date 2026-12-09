extends Node
var main
var p

func _ready() -> void:
	main = get_node("Main")
	await get_tree().process_frame
	main.start_game()
	p = main.player
	p.invincible = 999999
	await get_tree().process_frame

	# ============ LIVES / CONTINUES ============
	print("L1 start: lives=%d continues=%d (expect 3 / 3)" % [main.lives, main.continues])

	main.lives = 3
	main._end_game(true)
	print("L2 death lives>1: lives=%d state=%s shield=%d/%d (expect 2 / game / full)" % [main.lives, main.state, p.shield_hp, p.shield_max])

	main.lives = 1
	main._end_game(true)
	print("L3 last life: state=%s (expect continue)" % main.state)

	main._do_continue()
	print("L4 continued: lives=%d continues=%d state=%s (expect 3 / 2 / game)" % [main.lives, main.continues, main.state])

	main.continues = 0
	main.lives = 1
	main._end_game(true)
	print("L5 no continues: state=%s (expect gameover)" % main.state)

	# ============ CHRONO ============
	main.start_game()
	p = main.player
	p.invincible = 999999
	await get_tree().process_frame
	print("C1 chrono start: chrono=%.0f max=%.0f (expect 100 / 100)" % [p.chrono, p.chrono_max])
	p.chrono = 50.0
	for _i in 30:
		await get_tree().process_frame
	print("C2 recharge: chrono=%.0f (expect > 50)" % p.chrono)

	Meta.essence = 100000
	Meta.buy("chrono_core"); Meta.recompute(p)
	print("C3 chrono_core: max=%.0f (expect 125)" % p.chrono_max)
	Meta.buy("chrono_flow"); Meta.recompute(p)
	print("C4 chrono_flow: recharge=%.1f (expect ~11.7)" % p.chrono_recharge)
	Meta.buy("chrono_drag"); Meta.recompute(p)
	print("C5 chrono_drag: drain=%.1f (expect ~18.7)" % p.chrono_drain)

	# ============ NEW DROPS ============
	main.start_game()
	p = main.player
	p.invincible = 999999
	await get_tree().process_frame

	p.shield_hp = 1
	var hd := PowerUp.new(); hd.type = "health"
	main.add_child(hd); main.powerups.append(hd); hd.position = p.position
	for _i in 8: await get_tree().process_frame
	print("D1 health: shield=%d (expect 2)" % p.shield_hp)

	p.chrono = 10.0
	var ed := PowerUp.new(); ed.type = "energy"
	main.add_child(ed); main.powerups.append(ed); ed.position = p.position
	for _i in 8: await get_tree().process_frame
	print("D2 energy: chrono=%.0f (expect ~50)" % p.chrono)

	p.stamina = 10.0
	var sd := PowerUp.new(); sd.type = "stamina"
	main.add_child(sd); main.powerups.append(sd); sd.position = p.position
	for _i in 8: await get_tree().process_frame
	print("D3 stamina: stamina=%.0f (expect full=%.0f)" % [p.stamina, p.stamina_max])

	# ============ SHOP: VITALITY + CONTINUUM ============
	Meta.new_game()
	Meta.essence = 100000
	Meta.buy("secondwind")
	Meta.buy("continuum")
	main.start_game()
	print("S1 VITALITY+CONTINUUM: lives=%d continues=%d (expect 4 / 4)" % [main.lives, main.continues])

	print("ALL DONE")
	get_tree().quit()
