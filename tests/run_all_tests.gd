extends Node

## Suite completa de testes automatizados (40 cenarios obrigatorios + regressao de recurso),
## simulacao de 10 builds com semente controlada, simulacao analitica/probabilistica de refino
## e benchmark progressivo de CPU (1v1, 5v10, 20, 50, 100 entidades).

var passed: int = 0
var failed: int = 0
var results: Array[String] = []


var _fixtures: Array[EntityState] = []


func _entity(label: String, faction: StringName, attrs: Dictionary = {}) -> EntityState:
	var entity := EntityState.new(label, faction, attrs)
	_fixtures.append(entity)
	return entity


func _ready() -> void:
	call_deferred("_run_all")


func _check(id: String, name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passed += 1
		results.append("[PASS] %s %s %s" % [id, name, ("(%s)" % detail) if not detail.is_empty() else ""])
	else:
		failed += 1
		results.append("[FAIL] %s %s %s" % [id, name, ("(%s)" % detail) if not detail.is_empty() else ""])


func _run_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229

	# --- 01..03 Independência entre duas entidades ---
	var a := _entity("HeroiA", &"player", {"STR": 30, "VIT": 20})
	var b := _entity("HeroiB", &"player", {"STR": 10, "VIT": 10})
	a.attributes.set_natural("STR", 55)
	_check("T01", "Independencia de atributos entre duas entidades", a.attributes.get_natural("STR") == 55 and b.attributes.get_natural("STR") == 10, "A=55 B=10")

	a.cooldowns["golpe"] = 5.0
	_check("T02", "Independencia de cooldowns", float(a.cooldowns.get("golpe", 0.0)) == 5.0 and float(b.cooldowns.get("golpe", 0.0)) == 0.0)

	a.resource = 15.0
	_check("T03", "Independencia de recursos", a.resource == 15.0 and b.resource == 100.0)

	# --- 04..06 Conjuracao, cancelamento, morte e fila preservando alvo ---
	var enemy1 := _entity("Inimigo1", &"enemy", {"VIT": 15})
	var enemy2 := _entity("Inimigo2", &"enemy", {"VIT": 15})
	var act_a := ActionSystem.new(a)
	var hp_e1_before := enemy1.hp
	var denied := act_a.request_action({"id": "sem_recurso", "cost_resource": 20, "cast_time": 1.5}, enemy1)
	_check("T41", "Sem recurso nao inicia cast", denied.get("reason") == "INSUFFICIENT_RESOURCE" and not act_a.is_busy() and a.resource == 15.0)
	a.resource = 100.0
	var req := act_a.request_action({"id": "bola", "name": "Bola", "targeting": "unit_enemy", "cast_time": 1.5, "cost_resource": 20, "base_damage": 60}, enemy1)
	var res_before_cancel := 100.0
	var interrupted := act_a.interrupt_current("STUN")
	act_a.tick(2.0, rng)
	_check("T04", "Cancelamento de conjuracao sem efeito ou gasto", req["ok"] and interrupted and enemy1.hp == hp_e1_before and a.resource == res_before_cancel)

	act_a.request_action({"id": "meteoro", "name": "Meteoro", "targeting": "unit_enemy", "cast_time": 1.0, "cost_resource": 10, "base_damage": 80}, enemy1)
	a.finalize_death(enemy1)
	act_a.tick(1.5, rng)
	_check("T05", "Morte durante conjuracao cancela efeito", enemy1.hp == hp_e1_before and not act_a.is_busy())

	# Revive para proximos testes
	a.resurrect(1.0)
	a.resource = 100.0
	a.gcd_left = 0.5
	a.target_entity = enemy1
	act_a.request_action({"id": "tiro_fila", "name": "TiroFila", "targeting": "unit_enemy", "cost_resource": 10, "base_damage": 40, "gcd": true}, enemy1)
	a.target_entity = enemy2 # Muda alvo atual durante a fila!
	a.gcd_left = 0.0
	act_a.tick(0.05, rng)
	_check("T06", "Mudanca de alvo durante fila preserva alvo original", enemy1.hp < hp_e1_before and enemy2.hp == enemy2.max_hp)

	# --- 07..08 Habilidade contra aliado e cura limitada a HP max ---
	b.hp = b.max_hp * 0.5
	var heal_req := act_a.request_action({"id": "cura_aliada", "name": "Cura", "targeting": "unit_ally", "off_gcd": true, "heal_amount": 50.0, "cost_resource": 0}, b)
	_check("T07", "Habilidade contra aliado executada corretamente", bool(heal_req["ok"]) and b.hp > b.max_hp * 0.5)

	var healed := b.apply_heal(99999.0, a)
	_check("T08", "Cura limitada a vida maxima", b.hp == b.max_hp and healed >= 0.0)

	# --- 09 Equipar e desequipar sem geracao de HP ---
	var vit_armor := EquipmentInstance.create("armor_vit", {"name": "Peitoral VIT", "slot": "armadura", "base_value": 20.0, "native_options": [{"stat": "vida_max", "value": 200.0}]})
	a.inventory_items.append(vit_armor)
	a.hp = 100.0
	var hp_start := a.hp
	for _i in range(20):
		InventoryService.equip(a, a.inventory_items.size() - 1, "armadura")
		InventoryService.unequip(a, "armadura")
	_check("T09", "Equipar/desequipar 20x sem geracao de HP gratuito", is_equal_approx(a.hp, hp_start), "hp=%.1f" % a.hp)

	# --- 10..11 Inventario cheio sem perda & distribuicao sem duplicacao ---
	a.inventory_items.clear()
	a.inventory_capacity = 2
	var fallback: Array = []
	for i in range(3):
		InventoryService.loot_item(a, EquipmentInstance.create("loot_%d" % i, {"weight": 1.0}), fallback)
	_check("T10", "Inventario cheio preserva item no fallback sem perda", a.inventory_items.size() == 2 and fallback.size() == 1)

	var dist_a := _entity("DistA", &"player")
	var dist_b := _entity("DistB", &"player")
	dist_a.inventory_capacity = 5
	dist_b.inventory_capacity = 5
	var loot_pool: Array = []
	var ids_created := {}
	for i in range(4):
		var it := EquipmentInstance.create("dist_%d" % i, {"weight": 1.0})
		ids_created[it.instance_id] = true
		loot_pool.append(it)
	var dist_fb: Array = []
	InventoryService.distribute_loot([dist_a, dist_b], loot_pool, InventoryService.LootMode.ROUND_ROBIN, dist_fb, rng)
	var seen_ids := {}
	var dup := false
	for ent in [dist_a, dist_b]:
		for obj in ent.inventory_items:
			var oid := (obj as EquipmentInstance).instance_id
			if seen_ids.has(oid):
				dup = true
			seen_ids[oid] = true
	_check("T11", "Distribuicao atomica sem duplicacao", not dup and loot_pool.is_empty() and seen_ids.size() == 4)

	# --- 12..15 Projeteis (parede, guiado, perfurante, multiplas entidades) ---
	var arena := Node3D.new()
	get_tree().root.add_child(arena)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var w_col := CollisionShape3D.new()
	var w_box := BoxShape3D.new()
	w_box.size = Vector3(6, 6, 1)
	w_col.shape = w_box
	wall.add_child(w_col)
	wall.position = Vector3(0, 1, -5)
	arena.add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var p_wall := Projectile.launch_advanced(arena, {"mode": Projectile.Mode.STRAIGHT, "from": Vector3(0, 1, 0), "direction": Vector3(0, 0, -1), "speed": 100.0, "collides_world": true})
	p_wall._physics_process(0.05) # segment (0,1,0)->(0,1,-5) hits wall!
	_check("T12", "Projetil rapido bloqueado por parede (raycast continuo)", p_wall.was_blocked_by_wall())

	var mob_group := Node3D.new()
	mob_group.position = Vector3(0, 0, 8)
	mob_group.add_to_group(&"test_mobs_t13")
	arena.add_child(mob_group)
	var p_homing := Projectile.launch(arena, Vector3(0, 1, 0), mob_group, 40.0, Color.CYAN, Callable())
	for _s in range(15):
		if is_instance_valid(p_homing) and not p_homing.is_queued_for_deletion():
			p_homing._physics_process(0.03)
	_check("T13", "Projetil guiado acompanha e atinge alvo", p_homing.get_hit_count() == 1)

	var mobs_multi: Array[Node3D] = []
	for z_off in [3.0, 6.0, 9.0]:
		var mm := Node3D.new()
		mm.position = Vector3(20, 0, z_off)
		mm.add_to_group(&"test_pierce")
		arena.add_child(mm)
		mobs_multi.append(mm)
	var hits_pierce := []
	var p_pierce := Projectile.launch_advanced(arena, {
		"mode": Projectile.Mode.PIERCING,
		"from": Vector3(20, 1, 0),
		"direction": Vector3(0, 0, 1),
		"speed": 60.0,
		"radius": 0.9,
		"max_pierces": 3,
		"collides_world": false,
		"target_group": &"test_pierce",
		"on_entity_hit": func(n: Node3D) -> void: hits_pierce.append(n)
	})
	for _s in range(8):
		if is_instance_valid(p_pierce) and not p_pierce.is_queued_for_deletion():
			p_pierce._physics_process(0.05)
	_check("T14", "Projetil perfurante atravessa e respeita limite", hits_pierce.size() == 3)
	_check("T15", "Projetil atinge multiplas entidades distintas", mobs_multi.size() == 3 and hits_pierce[0] != hits_pierce[1] and hits_pierce[1] != hits_pierce[2])
	arena.queue_free()

	# --- 16..20 Critico >100%, esquiva perfeita, Hard DEF ignorada, Soft DEF preservada, dano 0 ---
	var eff_crit := CombatRules.effective_crit_chance(120.0, 40.0)
	_check("T16", "Critico superior a 100% contra resistencia (120-40=80%)", is_equal_approx(eff_crit, 80.0))

	var pd_res := CombatRules.resolve_attack({"attacker_crit": 200.0, "target_crit_res": 0.0, "target_perfect_dodge": 100.0, "weapon_min": 50, "weapon_max": 100, "can_dodge": true}, rng)
	_check("T17", "Esquiva perfeita evita inclusive critico", str(pd_res["outcome"]) == "PERFECT_DODGE" and float(pd_res["final_damage"]) == 0.0)

	var crit_hd := CombatRules.resolve_attack({"attacker_crit": 200.0, "target_hard_def": 400.0, "target_soft_def": 0.0, "weapon_min": 10, "weapon_max": 100, "can_dodge": false}, rng)
	_check("T18", "Critico usa dano maximo da arma e ignora Hard DEF", bool(crit_hd["is_crit"]) and float(crit_hd["hard_def_applied"]) == 0.0 and float(crit_hd["weapon_roll"]) == 100.0)

	var crit_sd := CombatRules.resolve_attack({"attacker_crit": 200.0, "target_hard_def": 400.0, "target_soft_def": 25.0, "weapon_min": 100, "weapon_max": 100, "can_dodge": false}, rng)
	_check("T19", "Soft DEF permanece contra critico", bool(crit_sd["is_crit"]) and is_equal_approx(float(crit_sd["soft_def_applied"]), 25.0) and float(crit_sd["final_damage"]) < 100.0)

	var zero_res := CombatRules.resolve_attack({"weapon_min": 10, "weapon_max": 10, "target_soft_def": 999.0, "can_crit": false, "can_dodge": false}, rng)
	_check("T20", "Dano pode ser reduzido a zero", float(zero_res["final_damage"]) == 0.0)

	# --- 21..23 Duas armas independentes, curva calibrada, limite 2/s por arma, efeito local isolado ---
	var dw := _entity("DualWielder", &"player", {"AGI": 5, "DEX": 5})
	dw.dual_wield_mastery = true
	dw.equipment["main_hand"] = EquipmentInstance.create("dagger_l", {"slot": "arma", "category": "adaga", "local_procs": [{"id": "poison_left", "chance": 1.0, "duration": 4.0, "value": 5.0}]})
	dw.equipment["off_hand"] = EquipmentInstance.create("sword_r", {"slot": "arma", "category": "espada", "local_procs": []})
	var p_main := dw.get_weapon_profile("main_hand")
	var p_off := dw.get_weapon_profile("off_hand")
	_check("T21", "Duas armas com velocidades independentes abaixo do teto",
		float(p_main["aps"]) > float(p_off["aps"]) and float(p_main["aps"]) < 1.30 and float(p_off["aps"]) < 1.15,
		"M=%.2f O=%.2f" % [p_main["aps"], p_off["aps"]]
	)
	# Sem gear especializado, mesmo 99/99 NAO alcanca 2.0/s!
	dw.attributes.set_natural("AGI", 99)
	dw.attributes.set_natural("DEX", 99)
	var no_gear_aps := float(dw.get_weapon_profile("main_hand")["aps"])
	var low_stat_gear_aps := CombatRules.weapon_attacks_per_sec(1.10, 40, 40, 18.0, false)
	var heavy_max_aps := CombatRules.weapon_attacks_per_sec(0.65, 99, 99, 18.0, false)
	var capped_pen_aps := CombatRules.weapon_attacks_per_sec(1.10, 99, 99, 18.0, true)
	var capped_ok_aps := CombatRules.weapon_attacks_per_sec(1.10, 99, 99, 18.0, false)
	_check("T22", "Teto 2.0/s exige arma leve + 99/99 + bonus especializado + sem penalidade",
		no_gear_aps < 2.0 and low_stat_gear_aps < 2.0 and heavy_max_aps < 2.0 and capped_pen_aps < 2.0 and capped_ok_aps == 2.0,
		"noGear=%.2f lowStat=%.2f heavy=%.2f offPen=%.2f max=%.2f" % [no_gear_aps, low_stat_gear_aps, heavy_max_aps, capped_pen_aps, capped_ok_aps]
	)

	var dw_dummy := _entity("DummyDW", &"enemy", {"VIT": 10})
	dw_dummy.max_hp = 5000.0; dw_dummy.hp = 5000.0
	var dw_act := ActionSystem.new(dw)
	dw_act.try_weapon_attack("off_hand", dw_dummy, rng, {"can_dodge": false})
	var off_poison := dw_dummy.has_effect("poison_left")
	dw_act.try_weapon_attack("main_hand", dw_dummy, rng, {"can_dodge": false})
	var main_poison := dw_dummy.has_effect("poison_left")
	_check("T23", "Ativacao exclusiva de efeitos locais da arma correta", not off_poison and main_poison)

	# --- 24..25 Prevencao de loop de reflexao e acumulo/expiracao ---
	var rec_ent := _entity("LoopGuard", &"player")
	var ok_deep := rec_ent.add_effect({"id": "deep_ref", "causal_depth": CombatRules.MAX_REFLECTION_DEPTH + 1})
	var ok_norm := rec_ent.add_effect({"id": "norm_ref", "causal_depth": 0, "duration": 1.0})
	_check("T24", "Prevencao de ciclos infinitos de reflexao", not ok_deep and ok_norm)

	var st_ent := _entity("StackEnt", &"player")
	st_ent.add_effect({"id": "bleed", "kind": "buff", "duration": 0.1, "max_stacks": 3}, EntityState.StackRule.STACK)
	st_ent.add_effect({"id": "bleed", "kind": "buff", "duration": 0.1, "max_stacks": 3}, EntityState.StackRule.STACK)
	var stacked := int(st_ent.active_effects[0]["stacks"]) == 2
	st_ent.tick_effects(0.05)
	st_ent.tick_effects(0.05)
	st_ent.tick_effects(0.05)
	_check("T25", "Acumulo e expiracao de efeitos", stacked and not st_ent.has_effect("bleed"))

	# --- 26..28 Morte XP unico, caido recuperado, regras de dificuldade ---
	var killer := _entity("Killer", &"player")
	var victim := _entity("Victim", &"enemy")
	victim.exp_reward = 100
	victim.finalize_death(killer)
	victim.finalize_death(killer)
	_check("T26", "Morte concedendo experiencia uma unica vez", killer.exp_points == 100)

	var downed_ally := _entity("Ally", &"player")
	downed_ally.enter_downed()
	var rescued := downed_ally.begin_rescue(killer, true, false) and downed_ally.complete_rescue(0.4)
	_check("T27", "Personagem caido sendo recuperado", rescued and downed_ally.is_alive())

	_check("T28", "Regras basicas de dificuldade (Normal/Heroica/Mitica)",
		DifficultyConfig.protects_structures(DifficultyConfig.Mode.NORMAL)
		and not DifficultyConfig.allows_friendly_fire(DifficultyConfig.Mode.NORMAL)
		and DifficultyConfig.allows_friendly_fire(DifficultyConfig.Mode.MYTHIC)
		and DifficultyConfig.has_corpse_loot_risk(DifficultyConfig.Mode.MYTHIC)
	)

	# --- 29..30 Custo 628 e orcamentos ---
	var c99 := AttributeSystem.cumulative_cost(99)
	_check("T29", "Custo acumulado de 1 ate 99 igual a 628 pontos", c99 == 628, "cost=%d" % c99)

	var conv_build := AttributeSystem.new({"STR": 99, "AGI": 99, "DEX": 9, "INT": 1, "RAC": 1, "PER": 1, "VIT": 1, "VOL": 1, "LUK": 1})
	var transc_build := AttributeSystem.new({"STR": 99, "AGI": 99, "DEX": 57, "INT": 1, "RAC": 1, "PER": 1, "VIT": 1, "VOL": 1, "LUK": 1})
	_check("T30", "Orcamentos convencional (1273) e transcendente (1500)", conv_build.fits_budget(false) and transc_build.fits_budget(true), "conv=%d transc=%d" % [conv_build.get_spent_points(), transc_build.get_spent_points()])

	# --- 31..39 Equipamentos R0-R10, eficiencia, excelencia, refino ---
	var r0 := EquipmentInstance.create("r0_sw", {"rank": 0, "base_value": 100.0})
	_check("T31", "Calculo de eficiencia R0 (50%)", is_equal_approx(r0.get_total_efficiency(), 0.50))

	var r6_7 := EquipmentInstance.create("r6_sw", {"rank": 6, "refinement": 7, "base_value": 100.0})
	_check("T32", "R6 +7 resultando em 265%", is_equal_approx(r6_7.get_total_efficiency(), 2.65), "%.0f%%" % (r6_7.get_total_efficiency() * 100.0))

	var r9_10 := EquipmentInstance.create("r9_sw", {"rank": 9, "refinement": 10, "base_value": 100.0})
	_check("T33", "R9 +10 resultando em 450%", is_equal_approx(r9_10.get_total_efficiency(), 4.50), "%.0f%%" % (r9_10.get_total_efficiency() * 100.0))

	var ex_sw := EquipmentInstance.create("ex_sw", {
		"slot": "arma", "rank": 1, "refinement": 0, "base_value": 100.0, "is_excellent": true,
		"native_options": [{"stat": "poder", "value": 10.0, "eligible_for_excellence": true}],
		"components": [{"stats": {"poder": 15.0}}],
		"enchantments": [{"stats": {"poder": 20.0}}]
	})
	var ex_bon := ex_sw.compute_stat_bonuses(false)
	_check("T34", "Excelencia dobra opcional nativo sem multiplicar dano estrutural/comp/enc",
		is_equal_approx(float(ex_bon["poder_arma"]), 100.0) and is_equal_approx(float(ex_bon["poder"]), 55.0))

	var safe_fail_rng := RandomNumberGenerator.new()
	safe_fail_rng.seed = 42
	var r3_safe := EquipmentInstance.create("r3_s", {"rank": 3, "refinement": 3}) # safe_limit=4, 3<4
	var fail_res := RefinementSystem.attempt_refine(r3_safe, {}, -100.0, safe_fail_rng)
	_check("T35", "Falha dentro do limite seguro zera refino sem destruir", not r3_safe.is_destroyed and r3_safe.refinement == 0 and str(fail_res["outcome"]) == "FAIL_RESET_TO_ZERO")

	var r3_risk := EquipmentInstance.create("r3_r", {"rank": 3, "refinement": 4, "components": [{"id": "card_a"}]}) # safe_limit=4, 4>=4
	RefinementSystem.attempt_refine(r3_risk, {}, -100.0, safe_fail_rng)
	_check("T36", "Falha acima do limite seguro destroi peca", r3_risk.is_destroyed)

	var jump_rng := RandomNumberGenerator.new()
	jump_rng.seed = 777
	var max_jump_seen := 0
	for _t in range(40):
		var jt := EquipmentInstance.create("j", {"rank": 9, "refinement": 0})
		RefinementSystem.attempt_refine(jt, {}, 0.0, jump_rng)
		max_jump_seen = maxi(max_jump_seen, jt.refinement)
	_check("T37", "Saltos gratuitos respeitando o teto +4", max_jump_seen <= 4, "max=%d" % max_jump_seen)

	var r3_prot := EquipmentInstance.create("r3_p", {"rank": 3, "refinement": 4, "components": [{"id": "card_x"}]})
	RefinementSystem.attempt_refine(r3_prot, {"components": true}, -100.0, safe_fail_rng)
	_check("T38", "Componentes protegidos conforme protecao (e destruidos sem protecao)", r3_risk.components.size() == 0 and r3_prot.components.size() == 1)

	var eq1 := EquipmentInstance.create("esp", {"rank": 1})
	var eq2 := EquipmentInstance.create("esp", {"rank": 1})
	eq1.refinement = 5
	_check("T39", "Integridade de instâncias individuais de equipamentos", eq1.instance_id != eq2.instance_id and eq2.refinement == 0)

	# --- 40 Ausencia de dependencias circulares nas operacoes fundamentais ---
	var env_rx := EnvironmentInteraction.resolve_element_pair("AGUA", "RAIO")
	var ai_test := AIController.new(_entity("SupAI", &"player"), AIController.Archetype.SUPPORT)
	var hurt := _entity("Hurt", &"player")
	hurt.hp = hurt.max_hp * 0.2
	var ai_dec := ai_test.evaluate(Vector3.ZERO, [{"entity": hurt, "pos": Vector3(5, 0, 0), "los": true}])
	_check("T40", "Integracao limpa (Ambiente + IA + Sistemas fundamentais)", str(env_rx["reaction"]) == "ELETRIFICADA" and ai_dec["intent"] == AIController.Intent.HEAL_ALLY)

	# Print test summary
	print("=== TESTES AUTOMATIZADOS (%d PASS / %d FAIL) ===" % [passed, failed])
	for line in results:
		print(line)

	# --- Simulacao Analitica & Probabilistica de Refino ---
	var ana := RefinementSystem.analytical_probabilities()
	print("\n=== ANALITICO DE REFINO (GDD 09B) ===")
	print("Probabilidade ciclo -> +4: %.3f (esperado ~0.799)" % ana["p_cycle_to_plus_4"])
	print("Probabilidade ciclo unico -> +10: %.7f%% (esperado ~0.0001398%%)" % ana["p_single_cycle_to_plus_10_pct"])
	print("Etapa final +9->+10 (1%%): media=%.1f tentativas | 95%% acumulado=%d tentativas" % [ana["expected_attempts_9_to_10"], ana["attempts_for_95pct_9_to_10"]])
	var sim_ref := RefinementSystem.simulate_refinement_cost(9, 7, 200, 20261229, true)
	print("Simulacao R9 +0->+7 (200 trials protegidos): media=%.1f mediana=%d p95=%d" % [sim_ref["mean_attempts"], sim_ref["median_attempts"], sim_ref["p95_attempts"]])

	# --- Simulacao de 10 Builds Representativas ---
	_run_10_build_simulation(rng)

	# --- Benchmark Progressivo de CPU (Headless, NAO e FPS GPU!) ---
	_run_cpu_benchmarks()

	for fixture in _fixtures:
		if is_instance_valid(fixture):
			fixture.free()
	_fixtures.clear()
	get_tree().quit(1 if failed > 0 else 0)


func _run_10_build_simulation(rng: RandomNumberGenerator) -> void:
	print("\n=== SIMULACAO DE 10 BUILDS (SEED=20261229, alvo treino 2000 HP) ===")
	var builds := [
		{"name": "Guerreiro Equilibrado", "attrs": {"STR": 55, "AGI": 40, "DEX": 45, "INT": 15, "RAC": 20, "PER": 20, "VIT": 55, "VOL": 30, "LUK": 20}, "magic": false, "aps": 1.1, "wmin": 22, "wmax": 34},
		{"name": "Tanque de VIT", "attrs": {"STR": 30, "AGI": 20, "DEX": 30, "INT": 10, "RAC": 15, "PER": 15, "VIT": 95, "VOL": 50, "LUK": 15}, "magic": false, "aps": 0.9, "wmin": 18, "wmax": 28},
		{"name": "Assassino AGI/DEX", "attrs": {"STR": 35, "AGI": 85, "DEX": 75, "INT": 10, "RAC": 15, "PER": 20, "VIT": 25, "VOL": 15, "LUK": 25}, "magic": false, "aps": 1.8, "wmin": 14, "wmax": 20},
		{"name": "Critico LUK", "attrs": {"STR": 45, "AGI": 50, "DEX": 35, "INT": 10, "RAC": 10, "PER": 35, "VIT": 25, "VOL": 15, "LUK": 95}, "magic": false, "aps": 1.4, "wmin": 15, "wmax": 32},
		{"name": "Arqueiro Precisao", "attrs": {"STR": 30, "AGI": 50, "DEX": 90, "INT": 10, "RAC": 20, "PER": 45, "VIT": 25, "VOL": 20, "LUK": 35}, "magic": false, "aps": 1.5, "wmin": 20, "wmax": 32},
		{"name": "Mago INT", "attrs": {"STR": 10, "AGI": 15, "DEX": 15, "INT": 95, "RAC": 55, "PER": 45, "VIT": 20, "VOL": 40, "LUK": 15}, "magic": true, "aps": 0.9, "wmin": 26, "wmax": 44},
		{"name": "Mago RAC Rapido", "attrs": {"STR": 10, "AGI": 20, "DEX": 15, "INT": 65, "RAC": 95, "PER": 40, "VIT": 20, "VOL": 35, "LUK": 15}, "magic": true, "aps": 1.25, "wmin": 22, "wmax": 36},
		{"name": "Resistencia Mental", "attrs": {"STR": 20, "AGI": 25, "DEX": 20, "INT": 35, "RAC": 45, "PER": 40, "VIT": 45, "VOL": 95, "LUK": 20}, "magic": true, "aps": 1.0, "wmin": 16, "wmax": 26},
		{"name": "Suporte", "attrs": {"STR": 15, "AGI": 20, "DEX": 20, "INT": 65, "RAC": 55, "PER": 30, "VIT": 55, "VOL": 70, "LUK": 20}, "magic": true, "aps": 0.95, "wmin": 14, "wmax": 22},
		{"name": "Hibrido", "attrs": {"STR": 40, "AGI": 40, "DEX": 40, "INT": 40, "RAC": 35, "PER": 35, "VIT": 40, "VOL": 35, "LUK": 35}, "magic": false, "aps": 1.2, "wmin": 20, "wmax": 30}
	]
	for b in builds:
		var ent := _entity(b["name"], &"player", b["attrs"])
		var dummy := _entity("Alvo", &"enemy", {"STR": 35, "VIT": 35, "VOL": 25, "AGI": 25, "DEX": 40, "LUK": 15})
		var st := ent.get_stats()
		var d_st := dummy.get_stats()
		var total_dmg := 0.0
		var hits := 0
		var crits := 0
		var duration := 30.0
		var n_attacks := int(floor(duration * float(b["aps"])))
		for _i in range(n_attacks):
			var r := CombatRules.resolve_attack({
				"is_magic": bool(b["magic"]),
				"weapon_min": float(b["wmin"]),
				"weapon_max": float(b["wmax"]),
				"stability_stat": ent.attributes.get_total("PER" if bool(b["magic"]) else "DEX"),
				"attacker_power": float(st["mag_power" if bool(b["magic"]) else "phys_power"]),
				"attacker_accuracy": float(st["mag_accuracy" if bool(b["magic"]) else "accuracy"]),
				"attacker_crit": float(st["crit_nominal"]),
				"target_crit_res": float(d_st["crit_res"]),
				"target_dodge": float(d_st["dodge"]),
				"target_perfect_dodge": float(d_st["perfect_dodge"]),
				"target_hard_def": 120.0,
				"target_hard_mdef": 100.0,
				"target_soft_def": float(d_st["soft_def"]),
				"target_soft_mdef": float(d_st["soft_mdef"])
			}, rng)
			if str(r["outcome"]) in ["HIT", "CRIT", "BLOCKED"]:
				hits += 1
				total_dmg += float(r["final_damage"])
				if bool(r["is_crit"]):
					crits += 1
		var dps := total_dmg / duration
		var ttk := 2000.0 / maxf(1.0, dps)
		var crit_pct := 100.0 * float(crits) / maxf(1.0, float(n_attacks))
		print("%-22s | DPS=%6.1f | TTK=%.1fs | Crit=%4.1f%% | HP=%5.0f | sDEF=%4.1f | sMDEF=%4.1f | GCD=%.2fs" % [
			b["name"], dps, ttk, crit_pct, st["max_hp"], st["soft_def"], st["soft_mdef"], st["gcd"]
		])


func _run_cpu_benchmarks() -> void:
	print("\n=== BENCHMARK CPU HEADLESS: ANTES (O(N^2)) vs DEPOIS (SpatialGrid + Throttle) ===")
	var counts := [2, 15, 20, 50, 100]
	for n in counts:
		var ents: Array[EntityState] = []
		var ais_old: Array[AIController] = []
		var ais_new: Array[AIController] = []
		var cands: Array[Dictionary] = []
		var grid := SpatialGrid.new(22.0)
		for i in range(n):
			var fac := &"player" if (i < maxi(1, n / 3)) else &"enemy"
			var e := _entity("E%d" % i, fac, {"STR": 20, "AGI": 20, "VIT": 20})
			e.add_effect({"id": "bench_dot", "kind": "hot", "duration": 10.0, "value": 2.0})
			ents.append(e)
			ais_old.append(AIController.new(e, (i % 3) as AIController.Archetype, 0.0))
			ais_new.append(AIController.new(e, (i % 3) as AIController.Archetype, float(i % 9) * 0.016))
			cands.append({"entity": e, "pos": Vector3(float(i % 10) * 6.0, 0.0, float(i / 10) * 6.0), "los": true, "is_casting": false})
		grid.rebuild(cands)

		var t0 := Time.get_ticks_usec()
		for _tick in range(10):
			for i in range(n):
				ents[i].tick_effects(0.016)
				ais_old[i].evaluate(cands[i]["pos"], cands)
		var old_ms := float(Time.get_ticks_usec() - t0) / 1000.0

		var t1 := Time.get_ticks_usec()
		for _tick in range(10):
			grid.rebuild(cands)
			for i in range(n):
				ents[i].tick_effects(0.016)
				ais_new[i].evaluate_indexed(cands[i]["pos"], grid, 0.016)
		var new_ms := float(Time.get_ticks_usec() - t1) / 1000.0
		var speedup := old_ms / maxf(0.001, new_ms)
		var mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
		print("N=%3d | ANTES=%.3f ms/tick | DEPOIS=%.3f ms/tick | Ganho=%.1fx | Mem=%.2f MB" % [n, old_ms / 10.0, new_ms / 10.0, speedup, mem_mb])
