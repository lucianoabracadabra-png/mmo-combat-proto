class_name MarketSys
extends Node

## Random Market (4 offers: 3 gear + 1 utility), wave rarity weights, reroll, lock, buy.

var offers: Array[Dictionary] = [] # { "item": Dictionary, "price": int, "locked": bool, "sold": bool }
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
	var all_items := DataDB.get_all_items().values()
	var gear_pool: Array[Dictionary] = []
	var util_pool: Array[Dictionary] = []
	for it in all_items:
		if str(it.get("slot", "")) == "utilidade":
			util_pool.append(it)
		else:
			gear_pool.append(it)

	for i in range(4):
		if preserve_locked and i < offers.size() and bool(offers[i].get("locked", false)) and not bool(offers[i].get("sold", false)):
			new_offers.append(offers[i])
			continue
		var pool := util_pool if i == 3 else gear_pool
		var picked := _pick_weighted_item(pool, GameState.current_wave)
		var base_p := float(picked.get("base_price", 40))
		var price := int(round(base_p * (1.0 + 0.18 * float(GameState.current_wave))))
		new_offers.append({"item": picked, "price": price, "locked": false, "sold": false})

	offers = new_offers
	EventBus.market_updated.emit()


func _pick_weighted_item(pool: Array, wave: int) -> Dictionary:
	if pool.is_empty():
		return {}
	var target_rarity := _roll_rarity(wave)
	var filtered := pool.filter(func(it: Dictionary) -> bool: return str(it.get("rarity", "comum")) == target_rarity)
	if filtered.is_empty():
		filtered = pool
	return filtered[randi() % filtered.size()]


func _roll_rarity(wave: int) -> String:
	var r := randf() * 100.0
	if wave <= 2:
		if r < 65.0: return "comum"
		elif r < 95.0: return "incomum"
		else: return "raro"
	elif wave <= 5:
		if r < 30.0: return "comum"
		elif r < 75.0: return "incomum"
		elif r < 97.0: return "raro"
		else: return "epico"
	elif wave <= 9:
		if r < 10.0: return "comum"
		elif r < 45.0: return "incomum"
		elif r < 85.0: return "raro"
		else: return "epico"
	else:
		if r < 20.0: return "incomum"
		elif r < 65.0: return "raro"
		else: return "epico"
