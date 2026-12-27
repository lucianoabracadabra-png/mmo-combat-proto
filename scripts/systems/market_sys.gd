class_name MarketSys
extends Node

## Random Market using 7-tier ItemGenerator (3 gear offers + 1 utility), reroll, lock, buy.

var offers: Array[Dictionary] = []
var rerolls_this_wave: int = 0


func _ready() -> void:
	add_to_group(&"market_sys")
	EventBus.wave_completed.connect(func(_w: int) -> void:
		rerolls_this_wave = 0
		roll_offers(true)
	)
	roll_offers(false)


func get_reroll_cost() -> int:
	return 25 + 15 * rerolls_this_wave


func reroll() -> bool:
	var cost := get_reroll_cost()
	if not GameState.spend_gold(cost):
		EventBus.status_message.emit("Ouro insuficiente para reroll (%d Ouro)." % cost)
		return false
	rerolls_this_wave += 1
	roll_offers(true)
	return true


func toggle_lock(idx: int) -> void:
	if idx < 0 or idx >= offers.size():
		return
	offers[idx]["locked"] = not bool(offers[idx].get("locked", false))
	EventBus.market_updated.emit()


func buy_offer(idx: int, inventory: InventorySys) -> bool:
	if idx < 0 or idx >= offers.size():
		return false
	var offer := offers[idx]
	if bool(offer.get("sold", false)):
		return false
	var price := int(offer.get("price", 0))
	if not GameState.spend_gold(price):
		EventBus.status_message.emit("Ouro insuficiente!")
		return false
	if not inventory.add_item(offer.get("item", {})):
		GameState.add_gold(price)
		return false
	offer["sold"] = true
	offer["locked"] = false
	EventBus.market_updated.emit()
	return true


func roll_offers(preserve_locked: bool) -> void:
	var new_offers: Array[Dictionary] = []
	var source_key := _wave_to_drop_table(GameState.current_wave)
	var util_pool: Array[Dictionary] = []
	for it in DataDB.get_all_items().values():
		if str(it.get("slot", "")) == "utilidade":
			util_pool.append(it)

	for i in range(4):
		if preserve_locked and i < offers.size() and bool(offers[i].get("locked", false)) and not bool(offers[i].get("sold", false)):
			new_offers.append(offers[i])
			continue
		if i == 3 and not util_pool.is_empty():
			var util: Dictionary = util_pool[randi() % util_pool.size()]
			var u_price := int(round(float(util.get("base_price", 35)) * (1.0 + 0.12 * float(GameState.current_wave))))
			new_offers.append({"item": util, "price": u_price, "locked": false, "sold": false})
		else:
			var gen := ItemGenerator.generate_item(source_key, GameState.selected_root_id, GameState.selected_class_id, GameState.current_wave)
			if gen.is_empty():
				continue
			new_offers.append({"item": gen, "price": int(gen.get("base_price", 40)), "locked": false, "sold": false})

	offers = new_offers
	EventBus.market_updated.emit()


func _wave_to_drop_table(wave: int) -> String:
	if wave <= 2:
		return "waves_0_2"
	elif wave <= 5:
		return "waves_3_5"
	elif wave <= 9:
		return "waves_6_9"
	elif wave <= 14:
		return "waves_10_14"
	else:
		return "waves_15_plus"
