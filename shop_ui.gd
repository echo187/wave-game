extends RefCounted
# Shop list acts (ROADMAP §2 #30): split out of main.gd alongside settings_ui.gd.
# Owns the shop list navigation + purchase dispatch; the draw stays in hud.gd
# (_draw_menu_shop) and the row index lives on main (game.shop_index).
# main.gd keeps thin _forge_rows() / _handle_shop_acts() delegators so existing
# callers and tests do not change.
var game = null

# R5c: the FORGE — one POWER row + one CHARGE row per UNLOCKED boss weapon,
# bought with CELLS (never essence). Order follows FUEL_ROWS so the list is
# stable as weapons unlock mid-campaign.
func forge_rows() -> Array:
	var rows: Array = []
	for r in Game.FUEL_ROWS:
		var wid: String = str(r["id"])
		if Meta.unlocked_weapons.has(wid):
			rows.append({"id": wid, "kind": "power"})
			rows.append({"id": wid, "kind": "charge"})
	return rows

func handle_acts(acts: Array) -> void:
	if game == null:
		return
	# R5b/R5c: the shop is one list — the upgrades, the fuel rows, then the
	# forge rows for whatever boss weapons are unlocked, then the 3 ARSENAL rows
	# (NUKE, #24 OVERCLOCK TOKEN, #22 REROLL STOCK)
	var frows := forge_rows()
	var n := Meta.UPGRADES.size() + Game.FUEL_ROWS.size() + frows.size() + 3
	game.shop_index = clampi(game.shop_index, 0, n - 1)
	if acts.has("move_up"):
		game.shop_index = (game.shop_index + n - 1) % n
		game.play_sound("ui_hover")
	elif acts.has("move_down"):
		game.shop_index = (game.shop_index + 1) % n
		game.play_sound("ui_hover")
	elif acts.has("move_right") or acts.has("confirm"):
		var si: int = game.shop_index
		if si < Meta.UPGRADES.size():
			var id: String = Meta.UPGRADES[si]["id"]
			# #22: shop purchases use the rotating sale price when the row is on sale
			if Meta.buy_shop(id):
				game.play_sound("buy")
				if game.state == "hangar" and game.player:
					Meta.recompute(game.player)  # apply live to the paused run
			else:
				game.play_sound("denied")
		elif si < Meta.UPGRADES.size() + Game.FUEL_ROWS.size():
			var row: Dictionary = Game.FUEL_ROWS[si - Meta.UPGRADES.size()]
			if Meta.buy_fuel(str(row["id"])):
				game.play_sound("buy")
			else:
				game.play_sound("denied")
		elif si < Meta.UPGRADES.size() + Game.FUEL_ROWS.size() + frows.size():
			var frow: Dictionary = frows[si - Meta.UPGRADES.size() - Game.FUEL_ROWS.size()]
			var fid: String = str(frow["id"])
			var kind: String = str(frow["kind"])
			if Meta.buy_weapon_up(fid, kind):
				game.play_sound("buy")
				game.show_toast("%s %s RANK %d" % [Game.BOSS_WEAPONS[fid]["name"], kind.to_upper(), Meta.weapon_up_rank(fid, kind)], Game.BOSS_WEAPONS[fid]["color"], 1.8)
			else:
				game.play_sound("denied")
		else:
			var ai := si - (Meta.UPGRADES.size() + Game.FUEL_ROWS.size() + frows.size())
			if ai == 0:
				# NUKE: stock a consumable arena-clearer
				if Meta.buy_nuke():
					game.play_sound("buy")
					game.show_toast("NUKE STOCKED  %d/%d — press [%s] in flight" % [Meta.nuke_stock, Meta.NUKE_MAX, Controls.key_label("nuke")], Color(1.0, 0.85, 0.3), 2.2)
					game._tut("pu_pow")   # teach the detonate key the moment one is bought
				else:
					game.play_sound("denied")
			elif ai == 1:
				# #24 OVERCLOCK TOKEN: stocked here, armed + spent at next start_game
				if Meta.buy_overclock_token():
					game.play_sound("buy")
					game.show_toast("OVERCLOCK TOKEN STOCKED  %d/%d — armed on your next run" % [Meta.overclock_tokens, Meta.OVERCLOCK_TOKENS_MAX], Color(1.0, 0.45, 0.9), 2.2)
				else:
					game.play_sound("denied")
			else:
				# #22 REROLL STOCK: advance the rotating sale rows
				if Meta.reroll_shop():
					game.play_sound("buy")
					game.show_toast("SHOP STOCK ROTATED — NEW SALE ROWS", Color(0.5, 0.95, 0.7), 1.8)
				else:
					game.play_sound("denied")
	elif acts.has("back"):
		game.menu_mode = "main"
		game.play_sound("pickup")
