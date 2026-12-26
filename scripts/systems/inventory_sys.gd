class_name InventorySys
extends Node

## Manages 6 equipped slots, 20-slot (4x5) backpack, stat recalculation, and 2/4-piece Set Bonuses.

const EQUIP_SLOTS := ["arma", "offhand", "elmo", "armadura", "amuleto", "anel"]
const MAX_BACKPACK := 20

var equipped: Dictionary = {}
var backpack: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(&"inventory_sys")
	reset()


func reset() -> void:
	equipped.clear()
	for s in EQUIP_SLOTS:
		equipped[s] = {}
	backpack.clear()
	_recalculate_bonuses()


func add_item(item_data: Dictionary) -> bool:
	if item_data.is_empty():
		return false
	if str(item_data.get("slot", "")) == "utilidade":
		# Apply utility immediately for prototype simplicity
		if item_data.has("heal_pct"):
			for p in get_tree().get_nodes_in_group(&"player"):
				if p.has_method("heal"):
					var max_hp := float(GameState.get_computed_player_stats().get("vida_max", 180.0))
					p.heal(max_hp * float(item_data["heal_pct"]))
		return true

	if backpack.size() >= MAX_BACKPACK:
		EventBus.status_message.emit("Mochila cheia (20/20)!")
		return false
	backpack.append(item_data.duplicate(true))
	EventBus.inventory_changed.emit()
	return true


func equip_from_backpack(index: int) -> void:
	if index < 0 or index >= backpack.size():
		return
	var item := backpack[index]
	var slot := str(item.get("slot", ""))
	if not equipped.has(slot):
		return
	var prev: Dictionary = equipped[slot]
	equipped[slot] = item
	backpack.remove_at(index)
	if not prev.is_empty():
		backpack.append(prev)
	_recalculate_bonuses()
	EventBus.inventory_changed.emit()


func sell_from_backpack(index: int) -> int:
	if index < 0 or index >= backpack.size():
		return 0
	var item := backpack[index]
	var price := int(round(float(item.get("base_price", 40)) * 0.40))
	backpack.remove_at(index)
	GameState.add_gold(price)
	EventBus.inventory_changed.emit()
	return price


func _recalculate_bonuses() -> void:
	var totals := {"vida_max": 0.0, "poder": 0.0, "defesa": 0.0, "critico": 0.0, "aceleracao": 0.0, "velocidade": 0.0}
	var set_counts: Dictionary = {}

	for slot in EQUIP_SLOTS:
		var item: Dictionary = equipped.get(slot, {})
		if item.is_empty():
			continue
		var st: Dictionary = item.get("stats", {})
		for k in st.keys():
			totals[k] = float(totals.get(k, 0.0)) + float(st[k])
		var sid := str(item.get("set_id", ""))
		if not sid.is_empty():
			set_counts[sid] = int(set_counts.get(sid, 0)) + 1

	var active_4pc: Dictionary = {}
	for sid in set_counts.keys():
		var cnt := int(set_counts[sid])
		var sdata := DataDB.get_set_data(sid)
		if cnt >= 2:
			var b2: Dictionary = sdata.get("bonus_2", {})
			for k in b2.keys():
				totals[k] = float(totals.get(k, 0.0)) + float(b2[k])
		if cnt >= 4:
			active_4pc[sid] = sdata.get("bonus_4", "")

	GameState.equipment_bonuses = totals
	GameState.set_bonuses = active_4pc
	for p in get_tree().get_nodes_in_group(&"player"):
		if p.has_method("recalculate_vitals"):
			p.recalculate_vitals(false)
