class_name InventorySys
extends Node

## Manages 6 equipped slots, 20-slot (4x5) backpack, 4+2 set bonuses, and Mythic/Ancestral triggers.

const EQUIP_SLOTS := ["arma", "offhand", "elmo", "armadura", "amuleto", "anel"]
const MAX_BACKPACK := 20

var equipped: Dictionary = {}
var backpack: Array[Dictionary] = []
var wave_bonuses: Dictionary = {} # consumíveis que duram uma onda


func _ready() -> void:
	add_to_group(&"inventory_sys")
	EventBus.on_element_reaction.connect(_on_element_reaction)
	EventBus.on_interrupt.connect(_on_interrupt)
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.on_mitigation_end.connect(_on_mitigation_end)
	EventBus.wave_completed.connect(func(_w: int) -> void:
		wave_bonuses.clear()
		_recalculate_bonuses()
	)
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
		if item_data.has("stats"):
			for key in item_data["stats"]:
				wave_bonuses[key] = float(wave_bonuses.get(key, 0.0)) + float(item_data["stats"][key])
			_recalculate_bonuses()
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
	var ratio := float(DataDB.item_system.get("schema_meta", {}).get("sell_value_ratio", 0.40))
	var price := int(round(float(item.get("base_price", 40)) * ratio))
	backpack.remove_at(index)
	GameState.add_gold(price)
	EventBus.inventory_changed.emit()
	return price


func _recalculate_bonuses() -> void:
	var totals := {}
	var set_counts: Dictionary = {}
	var specials: Array[Dictionary] = []

	for slot in EQUIP_SLOTS:
		var item: Dictionary = equipped.get(slot, {})
		if item.is_empty():
			continue
		var st: Dictionary = item.get("stats", {})
		for k in st.keys():
			totals[k] = float(totals.get(k, 0.0)) + float(st[k])
		for sp in item.get("special_effects", []):
			specials.append(sp)
		var sid := str(item.get("set_id", ""))
		if not sid.is_empty():
			set_counts[sid] = int(set_counts.get(sid, 0)) + 1

	for key in wave_bonuses:
		totals[key] = float(totals.get(key, 0.0)) + float(wave_bonuses[key])

	var active_4pc: Dictionary = {}
	for sid in set_counts.keys():
		var cnt := int(set_counts[sid])
		var sdata := DataDB.get_set_data(sid)
		if cnt >= 2:
			var b2: Dictionary = sdata.get("bonus_2", {})
			var b2_stats: Dictionary = b2.get("stats", b2)
			for k in b2_stats.keys():
				if k != "label":
					totals[k] = float(totals.get(k, 0.0)) + float(b2_stats[k])
		if cnt >= 4:
			active_4pc[sid] = sdata.get("bonus_4", {})

	GameState.equipment_bonuses = totals
	GameState.set_bonuses = active_4pc
	GameState.active_special_affixes = specials
	for p in get_tree().get_nodes_in_group(&"player"):
		if p.has_method("recalculate_vitals"):
			p.recalculate_vitals(false)


func _on_mitigation_end(entity: Node) -> void:
	if GameState.set_bonuses.has("forja_de_ferro"):
		entity.heal(entity.max_hp * 0.08)


func _on_element_reaction(_reaction_id: String, _pos: Vector3) -> void:
	if GameState.set_bonuses.has("eco_elemental"):
		get_tree().call_group(&"player", &"set_next_skill_bonus", 0.2, 5.0)
	for sp in GameState.active_special_affixes:
		if str(sp.get("trigger", "")) == "on_element_reaction" and str(sp.get("action", "")) == "restore_resource":
			for p in get_tree().get_nodes_in_group(&"player"):
				if p.has_method("gain_resource"):
					p.gain_resource(float(sp.get("value", 8.0)))


func _on_interrupt(_src: Node, _tgt: Node) -> void:
	if GameState.set_bonuses.has("ampulheta_quebrada"):
		for p in get_tree().get_nodes_in_group(&"player"):
			var cds: Dictionary = p.skill_exec.cooldowns
			var longest := ""
			for k in cds:
				if longest == "" or cds[k] > cds[longest]:
					longest = k
			if longest != "":
				cds[longest] = maxf(0.0, float(cds[longest]) - 2.0)
	for sp in GameState.active_special_affixes:
		if str(sp.get("trigger", "")) == "on_interrupt" and str(sp.get("action", "")) == "reduce_all_cd_sec":
			for p in get_tree().get_nodes_in_group(&"player"):
				if p.has_node("SkillExecutor"):
					var exec: SkillExecutor = p.get_node("SkillExecutor")
					for k in exec.cooldowns.keys():
						exec.cooldowns[k] = maxf(0.0, float(exec.cooldowns[k]) - float(sp.get("value", 1.0)))


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if not entity.is_in_group(&"enemies"):
		return
	if GameState.set_bonuses.has("vigia_da_floresta"):
		for p in get_tree().get_nodes_in_group(&"player"):
			if p.has_method("heal"):
				var max_hp := float(GameState.get_computed_player_stats().get("vida_max", 180.0))
				p.heal(max_hp * 0.06)
