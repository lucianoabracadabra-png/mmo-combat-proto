class_name LootChest
extends Area3D

## Interactable reward chest spawned on milestone waves (3, 5, 8, 10).

var is_opened: bool = false
var reward_gold: int = 45
var reward_item_id: String = ""


func _ready() -> void:
	add_to_group(&"interactables")
	collision_layer = 1 << 4 # Layer 5: Interactables
	collision_mask = 1 << 1  # Layer 2: Player
	if reward_item_id.is_empty():
		var all_items := DataDB.get_all_items().keys()
		if not all_items.is_empty():
			reward_item_id = str(all_items[randi() % all_items.size()])


func interact(_player: Node3D) -> void:
	if is_opened:
		return
	var src_key := "chest_rare" if GameState.current_wave == 5 else "chest_normal"
	var item := ItemGenerator.generate_item(src_key, GameState.selected_root_id, GameState.selected_class_id, GameState.current_wave)
	if item.is_empty() and not reward_item_id.is_empty():
		item = DataDB.get_item(reward_item_id)
	var added := false
	if not item.is_empty():
		var inv_nodes := get_tree().get_nodes_in_group(&"inventory_sys")
		if not inv_nodes.is_empty() and inv_nodes[0].has_method("add_item"):
			added = bool(inv_nodes[0].add_item(item))
	if not item.is_empty() and not added:
		# P0.2 FIX: nunca perde item silenciosamente quando mochila esta cheia!
		EventBus.status_message.emit("Mochila cheia! Item '%s' preservado no baú." % str(item.get("name", "Item")))
		return
	is_opened = true
	GameState.add_gold(reward_gold)
	EventBus.status_message.emit("Baú aberto: +%d Ouro e %s (%s)!" % [reward_gold, str(item.get("name", "Item")), str(item.get("rarity_name", "Comum"))])
	queue_free()
