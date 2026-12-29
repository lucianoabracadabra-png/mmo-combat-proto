class_name InventorySys
extends Node

## Manages 6 equipped slots, 20-slot (4x5) backpack, 4+2 set bonuses, and Mythic/Ancestral triggers.

const EQUIP_SLOTS := ["arma", "offhand", "elmo", "armadura", "amuleto", "anel"]
const MAX_BACKPACK := 20

var equipped: Dictionary = {}
var backpack: Array[Dictionary] = []
var wave_bonuses: Dictionary = {} # consumíveis que duram uma onda


# O inventario da arena pertence ao personagem local, nunca a todo o grupo.
@export var actor_path: NodePath = ^"../../Entities/Player"


func _recipients() -> Array:
	var actor := get_node_or_null(actor_path)
	return [actor] if actor != null else []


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
			for p in _recipients():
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
	for p in _recipients():
		var p_es: EntityState = p.get("entity_state") if p.get("entity_state") is EntityState else null
		if p_es != null:
			# Sincroniza instancias reais EquipmentInstance na EntityState do jogador!
			var slot_map := {"arma": "main_hand", "offhand": "off_hand", "elmo": "elmo", "armadura": "armadura", "amuleto": "amuleto", "anel": "anel"}
			for s_key in slot_map.keys():
				var it_d: Dictionary = equipped.get(s_key, {})
				var dest_slot: String = slot_map[s_key]
				if not it_d.is_empty():
					var opts: Array[Dictionary] = []
					var st_d: Dictionary = it_d.get("stats", {})
					var as_weapon: bool = s_key == "arma" or (s_key == "offhand" and bool(it_d.get("is_weapon", false)))
					for k in st_d.keys():
						if k == "defesa" and not as_weapon and s_key in ["offhand", "elmo", "armadura"] and not it_d.has("base_value"):
							continue
						opts.append({"stat": str(k), "value": float(st_d[k]), "eligible_for_excellence": true})
					var cfg := it_d.duplicate(true)
					cfg["slot"] = "arma" if as_weapon else s_key
					cfg["rank"] = int(it_d.get("rarity_rank", it_d.get("rank", 1)))
					cfg["base_value"] = float(it_d.get("base_value", st_d.get("poder" if as_weapon else "defesa", 12.0 if as_weapon else 0.0)))
					cfg["native_options"] = it_d.get("native_options", opts)
					var eq_inst := EquipmentInstance.create(str(it_d.get("base_id", it_d.get("id", s_key))), cfg)
					if not str(it_d.get("instance_id", "")).is_empty():
						eq_inst.instance_id = str(it_d["instance_id"])
					else:
						it_d["instance_id"] = eq_inst.instance_id
					p_es.equipment[dest_slot] = eq_inst
				elif s_key == "arma" and p is PlayerCtrl:
					p_es.equipment[dest_slot] = p.starter_weapon
				else:
					p_es.equipment[dest_slot] = null
		if p.has_method("recalculate_vitals"):
			p.recalculate_vitals(false)


func _on_mitigation_end(entity: Node) -> void:
	if entity in _recipients() and GameState.set_bonuses.has("forja_de_ferro"):
		entity.heal(entity.max_hp * 0.08)


func _on_element_reaction(_reaction_id: String, _pos: Vector3) -> void:
	if GameState.set_bonuses.has("eco_elemental"):
		for p in _recipients():
			p.set_next_skill_bonus(0.2, 5.0)
	for sp in GameState.active_special_affixes:
		if str(sp.get("trigger", "")) == "on_element_reaction" and str(sp.get("action", "")) == "restore_resource":
			for p in _recipients():
				if p.has_method("gain_resource"):
					p.gain_resource(float(sp.get("value", 8.0)))


func _on_interrupt(_src: Node, _tgt: Node) -> void:
	if GameState.set_bonuses.has("ampulheta_quebrada"):
		for p in _recipients():
			var cds: Dictionary = p.skill_exec.cooldowns
			var longest := ""
			for k in cds:
				if longest == "" or cds[k] > cds[longest]:
					longest = k
			if longest != "":
				cds[longest] = maxf(0.0, float(cds[longest]) - 2.0)
	for sp in GameState.active_special_affixes:
		if str(sp.get("trigger", "")) == "on_interrupt" and str(sp.get("action", "")) == "reduce_all_cd_sec":
			for p in _recipients():
				if p.has_node("SkillExecutor"):
					var exec: SkillExecutor = p.get_node("SkillExecutor")
					for k in exec.cooldowns.keys():
						exec.cooldowns[k] = maxf(0.0, float(exec.cooldowns[k]) - float(sp.get("value", 1.0)))


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if not entity.is_in_group(&"enemies"):
		return
	if GameState.set_bonuses.has("vigia_da_floresta"):
		for p in _recipients():
			if p.has_method("heal"):
				var max_hp := float(GameState.get_computed_player_stats().get("vida_max", 180.0))
				p.heal(max_hp * 0.06)
