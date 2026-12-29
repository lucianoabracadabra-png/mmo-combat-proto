class_name InventoryService
extends RefCounted

## Operacoes atomicas de inventario/equipamento sobre EntityState.
## Impede perda silenciosa, duplicacao e cura gratuita ao equipar/desequipar.

enum LootMode { ROUND_ROBIN, RANDOM, BALANCED }

static var _round_robin_cursor: int = 0


static func equip(entity: EntityState, bag_index: int, target_slot: String = "") -> Dictionary:
	if entity == null or bag_index < 0 or bag_index >= entity.inventory_items.size():
		return {"ok": false, "reason": "INVALID_INDEX"}

	var item_var: Variant = entity.inventory_items[bag_index]
	if not (item_var is EquipmentInstance):
		return {"ok": false, "reason": "NOT_EQUIPPABLE"}

	var item := item_var as EquipmentInstance
	if item.is_destroyed:
		return {"ok": false, "reason": "ITEM_DESTROYED"}

	var slot := target_slot if not target_slot.is_empty() else item.slot
	if not entity.equipment.has(slot):
		return {"ok": false, "reason": "INVALID_SLOT"}

	var prev: EquipmentInstance = entity.equipment[slot]
	# Troca atomica sem alterar quantidade total de instancias e sem gerar HP gratuito.
	entity.inventory_items.remove_at(bag_index)
	entity.equipment[slot] = item
	item.owner_id = entity.entity_id
	item.location = "equipped:" + slot
	if prev != null:
		prev.location = "inventory"
		entity.inventory_items.append(prev)
	entity.recompute_derived_stats(false) # NUNCA cura ao equipar!
	return {"ok": true, "equipped": item.instance_id, "swapped": prev.instance_id if prev != null else ""}


static func unequip(entity: EntityState, slot: String) -> Dictionary:
	if entity == null or not entity.equipment.has(slot):
		return {"ok": false, "reason": "INVALID_SLOT"}
	var current: EquipmentInstance = entity.equipment[slot]
	if current == null:
		return {"ok": false, "reason": "EMPTY_SLOT"}
	if entity.inventory_items.size() >= entity.inventory_capacity:
		return {"ok": false, "reason": "INVENTORY_FULL"}

	entity.equipment[slot] = null
	current.location = "inventory"
	entity.inventory_items.append(current)
	entity.recompute_derived_stats(false) # NUNCA gera HP!
	return {"ok": true, "item_id": current.instance_id}


static func transfer(from_entity: EntityState, to_entity: EntityState, instance_id: String) -> Dictionary:
	if from_entity == null or to_entity == null or from_entity == to_entity:
		return {"ok": false, "reason": "INVALID_ENTITIES"}
	if to_entity.inventory_items.size() >= to_entity.inventory_capacity:
		return {"ok": false, "reason": "DEST_FULL"}

	var found_idx := -1
	for i in range(from_entity.inventory_items.size()):
		var obj: Variant = from_entity.inventory_items[i]
		if obj is EquipmentInstance and (obj as EquipmentInstance).instance_id == instance_id:
			found_idx = i
			break
	if found_idx == -1:
		return {"ok": false, "reason": "NOT_FOUND"}

	var item := from_entity.inventory_items[found_idx] as EquipmentInstance
	from_entity.inventory_items.remove_at(found_idx)
	item.owner_id = to_entity.entity_id
	item.location = "inventory"
	to_entity.inventory_items.append(item)
	return {"ok": true, "item_id": instance_id}


## Coleta atomica: se a mochila estiver cheia, o item fica preservado em fallback_container (ZERO perda).
static func loot_item(entity: EntityState, item: Variant, fallback_container: Array) -> Dictionary:
	if entity == null or item == null:
		return {"ok": false, "reason": "INVALID"}
	var weight_add := (item as EquipmentInstance).weight if item is EquipmentInstance else 0.0
	if entity.inventory_items.size() >= entity.inventory_capacity or (entity.current_weight() + weight_add > entity.max_weight):
		fallback_container.append(item)
		if item is EquipmentInstance:
			(item as EquipmentInstance).location = "reserved_ground"
		return {"ok": false, "reason": "INVENTORY_FULL", "preserved_in_fallback": true}
	if item is EquipmentInstance:
		(item as EquipmentInstance).owner_id = entity.entity_id
		(item as EquipmentInstance).location = "inventory"
	entity.inventory_items.append(item)
	return {"ok": true, "reason": "LOOTED"}


## Distribuicao atomica sem duplicacao: cada instancia vai para UM unico dono ou para o fallback.
static func distribute_loot(
	eligible: Array[EntityState],
	items: Array,
	mode: LootMode,
	fallback_container: Array,
	rng: RandomNumberGenerator = null
) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	if eligible.is_empty():
		for it in items:
			fallback_container.append(it)
			log.append({"item": it, "recipient": "", "status": "FALLBACK_NO_RECIPIENT"})
		return log

	var pool := items.duplicate()
	items.clear() # Garante atomicidade: origem esvaziada ao distribuir!
	for it in pool:
		var recipient: EntityState = null
		match mode:
			LootMode.ROUND_ROBIN:
				recipient = eligible[_round_robin_cursor % eligible.size()]
				_round_robin_cursor += 1
			LootMode.RANDOM:
				var idx := rng.randi() % eligible.size() if rng != null else randi() % eligible.size()
				recipient = eligible[idx]
			LootMode.BALANCED:
				eligible.sort_custom(func(a: EntityState, b: EntityState) -> bool: return a.inventory_items.size() < b.inventory_items.size())
				recipient = eligible[0]
		var res := loot_item(recipient, it, fallback_container)
		log.append({
			"item_id": (it as EquipmentInstance).instance_id if it is EquipmentInstance else str(it),
			"recipient": recipient.entity_id,
			"status": "DELIVERED" if bool(res["ok"]) else "RESERVED_FALLBACK"
		})
	return log
