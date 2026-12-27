class_name ElementalSys
extends RefCounted

## Resolves elemental surface reactions from DataDB reactions.json with reaction_icd.


static func trigger_area_element(tree: SceneTree, center: Vector3, radius: float, incoming_element: String, source: Node3D) -> void:
	if incoming_element.is_empty() or incoming_element == "FISICO":
		return
	var reactions := DataDB.get_reactions()
	var surfaces := tree.get_nodes_in_group(&"surfaces")
	for s_node in surfaces:
		if not (s_node is SurfaceNode) or not is_instance_valid(s_node):
			continue
		var surf := s_node as SurfaceNode
		var dist := CombatMath.effective_xz_distance(center, surf.global_position, radius, surf.radius)
		if dist > 0.2:
			continue

		for rx in reactions:
			var req_ex := str(rx.get("requires_existing", ""))
			var req_in := str(rx.get("requires_incoming", ""))
			if req_in != incoming_element:
				continue
			var match_ex := (req_ex == surf.element) or (req_ex == "ANY_HOSTILE" and surf.owner_team == "enemy")
			if not match_ex:
				continue
			if not surf.can_react_with(surf.get_instance_id()):
				continue

			_apply_reaction(tree, surf, rx, source)
			break


static func _apply_reaction(tree: SceneTree, surf: SurfaceNode, rx: Dictionary, source: Node3D) -> void:
	var rx_name := str(rx.get("name", "Reação"))
	GameState.total_reactions += 1
	EventBus.surface_reaction_triggered.emit(rx_name, surf.global_position)
	EventBus.on_element_reaction.emit(str(rx.get("id", "")), surf.global_position)
	EventBus.show_floating_text.emit(surf.global_position + Vector3(0, 1.5, 0), rx_name + "!", Color(0.4, 0.95, 1.0))

	var stats := GameState.get_computed_player_stats()
	var scale := (1.0 + float(stats.get("poder", 25.0)) / 100.0) * (1.0 + float(stats.get("dano_reacao_pct", 0.0)) / 100.0)
	var bonus_dmg := float(rx.get("bonus_damage", 0.0)) * float(rx.get("damage_multiplier", 1.0)) * scale
	Vfx.burst(surf.get_parent(), surf.global_position, surf.radius, Color(0.6, 0.95, 1.0))
	var stun_dur := float(rx.get("stun_duration", 0.0))
	var do_interrupt := bool(rx.get("interrupt", false))
	var effect_radius := float(rx.get("aoe_radius", surf.radius))

	for enemy in tree.get_nodes_in_group(&"enemies"):
		if not (enemy is Node3D) or not is_instance_valid(enemy):
			continue
		var e_pos := (enemy as Node3D).global_position
		if CombatMath.effective_xz_distance(e_pos, surf.global_position, 0.0, effect_radius) <= 0.5:
			if bonus_dmg > 0.0 and enemy.has_method("take_damage"):
				enemy.take_damage(bonus_dmg, source, str(rx.get("id", "REACAO")), false)
			if stun_dur > 0.0 and enemy.has_method("apply_stun"):
				enemy.apply_stun(stun_dur)
			if float(rx.get("slow_pct", 0.0)) > 0.0 and enemy.has_method("apply_slow"):
				enemy.apply_slow(float(rx.get("slow_pct")), float(rx.get("duration", 3.0)))
			if do_interrupt and enemy.has_method("interrupt_cast"):
				enemy.interrupt_cast()

	if bool(rx.get("consume_surface", false)):
		surf.queue_free()
	elif rx.has("convert_surface_to"):
		var col_arr: Array = rx.get("color", [0.4, 0.85, 1.0, 0.5])
		var new_col := Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), float(col_arr[3]))
		surf.convert_element(
			str(rx.get("convert_surface_to")),
			new_col,
			float(rx.get("duration", 3.0)),
			float(rx.get("slow_pct", -1.0))
		)
