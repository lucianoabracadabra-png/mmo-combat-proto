class_name SkillEffects
extends RefCounted

## Vocabulário único de efeitos. Nenhuma regra por nome de classe ou de habilidade.


static func resolve(player: Node3D, skill: Dictionary, target: Node3D, ground_pos: Vector3, surface_script: Script) -> void:
	var stats := GameState.get_computed_player_stats()
	var element := str(skill.get("element", "FISICO"))
	var color := Vfx.color_of(element)
	var targeting := str(skill.get("targeting", "self"))

	if bool(skill.get("is_rewind", false)):
		player.trigger_rewind()
	_apply_self(player, skill, stats)

	match targeting:
		"unit_enemy":
			if target == null or not is_instance_valid(target):
				return
			var target_ref: WeakRef = weakref(target)
			var player_ref: WeakRef = weakref(player)
			var impact := func() -> void:
				var t: Node3D = target_ref.get_ref()
				var who: Node3D = player_ref.get_ref()
				if t != null and who != null:
					_hit(who, skill, t)
			if bool(skill.get("dash_to_target", false)):
				player.dash_near(target.global_position)
			if skill.has("projectile_speed"):
				Projectile.launch(player.get_parent(), player.global_position + Vector3(0, 1.1, 0), target, float(skill["projectile_speed"]), color, impact)
			else:
				_repeat(player, skill, impact)
		"ground_aoe":
			var radius := float(skill.get("radius", 4.0)) * (1.0 + float(stats.get("raio_superficie_pct", 0.0)))
			if bool(skill.get("dash_to_target", false)):
				player.dash_to_point(ground_pos)
			if skill.has("surface_spawn"):
				var surf := Area3D.new()
				surf.set_script(surface_script)
				surf.configure(skill["surface_spawn"], player, radius, "player")
				player.get_parent().add_child(surf)
				surf.global_position = Vector3(ground_pos.x, 0.0, ground_pos.z)
			var area_ref: WeakRef = weakref(player)
			var area_hit := func() -> void:
				var who: Node3D = area_ref.get_ref()
				if who == null or not who.is_inside_tree():
					return
				Vfx.burst(who.get_parent(), ground_pos, radius, color)
				ElementalSys.trigger_area_element(who.get_tree(), ground_pos, radius, element, who)
				for enemy in _enemies_near(who, ground_pos, radius):
					_hit(who, skill, enemy)
			_repeat(player, skill, area_hit)
		"ground_cone_or_line":
			var dir := ground_pos - player.global_position
			dir.y = 0.0
			if dir.length_squared() < 0.0001:
				var bm := player.get_node_or_null("BodyMesh") as Node3D
				dir = Vector3(sin(bm.rotation.y), 0.0, cos(bm.rotation.y)) if bm != null else Vector3.FORWARD
			else:
				dir = dir.normalized()
			var length := float(skill.get("range", 10.0))
			for enemy in player.get_tree().get_nodes_in_group(&"enemies"):
				if not is_instance_valid(enemy) or not enemy.is_alive():
					continue
				var to: Vector3 = enemy.global_position - player.global_position
				to.y = 0.0
				var inside := false
				if str(skill.get("shape", "cone")) == "cone":
					inside = to.length() - enemy.body_radius <= length and rad_to_deg(dir.angle_to(to)) <= float(skill.get("angle", 90.0)) * 0.5
				else:
					var along := to.dot(dir)
					inside = along >= 0.0 and along <= length and (to - dir * along).length() <= float(skill.get("width", 1.6)) + enemy.body_radius
				if inside:
					_hit(player, skill, enemy)
			for i in range(1, 5):
				var p := player.global_position + dir * (length * i / 4.0)
				Vfx.burst(player.get_parent(), p, 0.6 + i * 0.35, color)
				ElementalSys.trigger_area_element(player.get_tree(), p, 1.2, element, player)
		"unit_ally", "unit_ally_or_self":
			var ally: Node3D = target if (target != null and is_instance_valid(target) and (target.is_in_group(&"pets") or target.is_in_group(&"allies"))) else player
			var heal_amt := float(skill.get("heal_amount", 0.0)) + float(stats.get("poder", 25.0)) * float(skill.get("heal_coef", 0.6))
			if heal_amt > 0.0 and ally.has_method("heal"):
				ally.heal(heal_amt)
			elif heal_amt > 0.0 and ally == player:
				pass # _apply_self ja curou o player
			Vfx.burst(player.get_parent(), ally.global_position, 1.8, Color(0.35, 1.0, 0.55))
		"pet_command":
			for pet in player.get_tree().get_nodes_in_group(&"pets"):
				pet.command_attack(target)
				if skill.has("pet_buff"):
					pet.apply_buff(float(skill["pet_buff"]), float(skill.get("duration", 8.0)))
			if target != null and is_instance_valid(target):
				_hit(player, skill, target)
		_:
			Vfx.burst(player.get_parent(), player.global_position, 2.0, color)
			if float(skill.get("radius", 0.0)) > 0.0:
				for enemy in _enemies_near(player, player.global_position, float(skill["radius"])):
					_hit(player, skill, enemy)


static func _apply_self(player: Node3D, skill: Dictionary, stats: Dictionary) -> void:
	var power := float(stats.get("poder", 25.0))
	var duration := float(skill.get("duration", 6.0))
	var support := 1.0 + float(stats.get("apoio_buff_pct", 0.0)) / 100.0
	if float(skill.get("self_cost_hp_pct", 0.0)) > 0.0:
		player.hp = maxf(1.0, player.hp - player.max_hp * float(skill["self_cost_hp_pct"]))
		player.gain_resource(0.0)
	if float(skill.get("active_mitigation", 0.0)) > 0.0:
		player.apply_active_mitigation(float(skill["active_mitigation"]), duration)
	if float(skill.get("heal_amount", 0.0)) > 0.0:
		player.heal(float(skill["heal_amount"]) + power * float(skill.get("heal_coef", 0.6)))
	if float(skill.get("hot_per_sec", 0.0)) > 0.0:
		player.add_buff("hot", float(skill["hot_per_sec"]) + power * 0.08, duration)
	if float(skill.get("shield", 0.0)) > 0.0:
		player.add_shield((float(skill["shield"]) + power * 0.8) * support, duration)
	for key in ["haste", "power_pct", "speed_pct", "regen", "evasion", "thorns", "stagger", "lifesteal"]:
		if skill.has("buff_" + key):
			player.add_buff(key, float(skill["buff_" + key]) * support, duration)
	if float(skill.get("cdr_sec", 0.0)) > 0.0:
		for k in player.skill_exec.cooldowns.keys():
			if k != str(skill.get("id", "")):
				player.skill_exec.cooldowns[k] = maxf(0.0, float(player.skill_exec.cooldowns[k]) - float(skill["cdr_sec"]))
	if float(skill.get("dash_backward", 0.0)) > 0.0:
		player.dash_backward(float(skill["dash_backward"]))


static func _repeat(player: Node3D, skill: Dictionary, action: Callable) -> void:
	action.call()
	var gen: int = int(player.skill_exec.cast_generation) if player.get("skill_exec") != null else 0
	var p_ref: WeakRef = weakref(player)
	for i in range(1, int(skill.get("hits", 1))):
		# Timer guarda geracao do cast e vida do conjurador: se interrompido ou morto, NAO dispara!
		var timer := Timer.new()
		timer.one_shot = true
		timer.wait_time = i * float(skill.get("hit_interval", 0.3))
		timer.autostart = true
		timer.timeout.connect(func() -> void:
			var who: Node3D = p_ref.get_ref()
			if who == null or not who.is_inside_tree():
				return
			if who.get("_dead") == true:
				return
			if who.get("skill_exec") != null and int(who.skill_exec.cast_generation) != gen:
				return
			action.call()
		)
		timer.timeout.connect(timer.queue_free)
		player.add_child(timer)


static func _enemies_near(player: Node3D, center: Vector3, radius: float) -> Array:
	return player.get_tree().get_nodes_in_group(&"enemies").filter(func(e: Node3D) -> bool:
		return e.is_alive() and CombatMath.effective_xz_distance(center, e.global_position, radius, e.body_radius) <= 0.1
	)


static func _hit(player: Node3D, skill: Dictionary, enemy: Node3D) -> void:
	if not enemy.is_alive():
		return
	var stats := GameState.get_computed_player_stats()
	var power := float(stats.get("poder", 25.0))
	var element := str(skill.get("element", "FISICO"))
	var cc := 1.0 + float(stats.get("duracao_cc_pct", 0.0)) / 100.0
	var was_casting: bool = enemy.is_casting()
	var total_dealt := 0.0

	var base := float(skill.get("base_damage", 0.0))
	if base > 0.0:
		var bonus := float(stats.get("dano_final_pct", 0.0))
		var area := str(skill.get("targeting", "")).begins_with("ground")
		bonus += float(stats.get("dano_aoe_pct" if area else "dano_burst_pct", 0.0))
		if element not in ["FISICO", "ARCANO"]:
			bonus += float(stats.get("dano_elemental_pct", 0.0))
		var mult: float = (1.0 + bonus / 100.0) * player.consume_next_skill_mult()
		if skill.has("execute_below") and enemy.hp / enemy.max_hp <= float(skill["execute_below"]):
			mult *= float(skill.get("execute_mult", 2.0))
		if bool(skill.get("detonate_dots", false)):
			base += enemy.consume_dots() * 1.5
		var crit := 5.0 + float(stats.get("critico", 10.0)) + float(skill.get("crit_bonus", 0.0))
		var p_es: EntityState = player.get("entity_state") if player.get("entity_state") is EntityState else null
		var e_es: EntityState = enemy.get("entity_state") if enemy.get("entity_state") is EntityState else null
		if p_es != null and e_es != null:
			var is_magic := element not in ["FISICO"]
			var resolved := ActionSystem.resolve_entity_hit(p_es, e_es, {
				"name": str(skill.get("name", skill.get("id", "Skill"))),
				"is_magic": is_magic,
				"element": element,
				"weapon_min": base * 0.85,
				"weapon_max": base * 1.15,
				"skill_coef": float(skill.get("coef_poder", 0.8)),
				"crit_bonus": float(skill.get("crit_bonus", 0.0))
			}, "main_hand", null, {"modifiers": [{"mult": mult}]})
			total_dealt = float(resolved["final_damage"])
			if enemy.has_method("sync_from_entity_state"):
				enemy.sync_from_entity_state(resolved, player)
		else:
			var res := CombatMath.compute_damage(base, power, float(skill.get("coef_poder", 0.8)), enemy.defesa, GameState.level, crit, 0.0, 1.0, mult)
			var amount := float(res["damage"])
			if bool(res["is_crit"]):
				amount *= 1.0 + float(stats.get("dano_crit_pct", 0.0)) / 100.0
			total_dealt = amount
			enemy.take_damage(amount, player, element, bool(res["is_crit"]))

	var steal: float = float(skill.get("lifesteal", 0.0)) + player.buff_value("lifesteal") + float(stats.get("roubo_vida_pct", 0.0)) / 100.0
	if steal > 0.0 and total_dealt > 0.0:
		player.heal(total_dealt * steal)
	if not is_instance_valid(enemy) or not enemy.is_alive():
		return

	if bool(skill.get("interrupt", false)):
		enemy.interrupt_cast()
		if was_casting and bool(skill.get("mimic", false)):
			player.add_buff("power_pct", 0.3, 8.0)
			EventBus.show_floating_text.emit(player.global_position + Vector3(0, 2.2, 0), "TÉCNICA ROUBADA!", Vfx.color_of("ARCANO"))
	if float(skill.get("dot_dps", 0.0)) > 0.0:
		var dps := (float(skill["dot_dps"]) + power * 0.12) * (1.0 + float(stats.get("dano_dot_pct", 0.0)) / 100.0)
		enemy.apply_dot(str(skill.get("id", "")), dps, float(skill.get("duration", 6.0)), player, element)
	if float(skill.get("vuln_pct", 0.0)) > 0.0:
		enemy.apply_vulnerability(float(skill["vuln_pct"]), float(skill.get("duration", 6.0)))
	if float(skill.get("weaken_pct", 0.0)) > 0.0:
		enemy.apply_weaken(float(skill["weaken_pct"]), float(skill.get("duration", 6.0)))
	if float(skill.get("taunt_duration", 0.0)) > 0.0:
		enemy.apply_taunt(player, float(skill["taunt_duration"]))
	if float(skill.get("stun_duration", 0.0)) > 0.0:
		enemy.apply_stun(float(skill["stun_duration"]) * cc)
	if float(skill.get("charm_duration", 0.0)) > 0.0:
		enemy.apply_charm(float(skill["charm_duration"]) * cc)
	if float(skill.get("slow_pct", 0.0)) > 0.0:
		enemy.apply_slow(float(skill["slow_pct"]), float(skill.get("slow_duration", 3.0)) * cc)
	if skill.has("knockback"):
		enemy.push_from(player.global_position, float(skill["knockback"]))
