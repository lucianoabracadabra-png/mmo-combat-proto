extends Node

## Testes de integracao real (I01..I20) instanciando cenas e controladores efetivamente usados no jogo.

const ARENA_SCENE := preload("res://scenes/arena_map.tscn")
const ENEMY_SCENE := preload("res://scenes/entities/enemy_base.tscn")
const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")

var passed: int = 0
var failed: int = 0
var results: Array[String] = []


func _ready() -> void:
	call_deferred("_run_integration")


func _check(id: String, label: String, cond: bool, detail: String = "") -> void:
	if cond:
		passed += 1
		results.append("[PASS] %s %s %s" % [id, label, ("(%s)" % detail) if not detail.is_empty() else ""])
	else:
		failed += 1
		results.append("[FAIL] %s %s %s" % [id, label, ("(%s)" % detail) if not detail.is_empty() else ""])


func _run_integration() -> void:
	seed(42123)
	GameState.reset_run()
	GameState.difficulty = DifficultyConfig.Mode.NORMAL
	CombatLog.clear()

	var arena := ARENA_SCENE.instantiate()
	get_tree().root.add_child(arena)
	await get_tree().process_frame
	await get_tree().physics_frame

	var entities: Node3D = arena.get_node("Entities")
	var player: PlayerCtrl = entities.get_node("Player")
	var inv_sys: InventorySys = arena.get_node("Systems/InventorySys")

	# Cria inimigo real na arena
	var enemy: EnemyCtrl = ENEMY_SCENE.instantiate()
	enemy.configure({"id": "int_dummy", "name": "Inimigo Real", "role": "bruiser", "hp": 500, "damage": 20, "defesa": 40, "xp_reward": 50, "gold_reward": 30}, 1)
	entities.add_child(enemy)
	enemy.global_position = player.global_position + Vector3(0, 0, -2.5)
	await get_tree().physics_frame

	# I01. Jogador real atacando inimigo real via ActionSystem + CombatRules
	var hp_before_i01 := enemy.hp
	var log_before := CombatLog.entries.size()
	player.targeting.set_target(enemy)
	player._try_basic_attack()
	var i01_dmg := hp_before_i01 - enemy.hp
	_check("I01", "Jogador real ataca inimigo real e altera HP via ActionSystem", i01_dmg > 0.0 and CombatLog.entries.size() > log_before, "dmg=%.1f" % i01_dmg)

	# I02. Alteracao de STR modifica o dano efetivo real
	var e_str_lo := enemy.entity_state.get_stats()
	var res_lo := ActionSystem.resolve_entity_hit(player.entity_state, enemy.entity_state, {"weapon_min": 20, "weapon_max": 20, "skill_coef": 1.0}, "main_hand", null, {"can_dodge": false, "can_crit": false})
	player.entity_state.attributes.set_natural("STR", 90)
	player.entity_state.recompute_derived_stats(false)
	var res_hi := ActionSystem.resolve_entity_hit(player.entity_state, enemy.entity_state, {"weapon_min": 20, "weapon_max": 20, "skill_coef": 1.0}, "main_hand", null, {"can_dodge": false, "can_crit": false})
	_check("I02", "Alteracao de STR modifica dano efetivo real", float(res_hi["final_damage"]) > float(res_lo["final_damage"]), "lo=%.1f hi=%.1f" % [res_lo["final_damage"], res_hi["final_damage"]])

	# I03. Alteracao de VIT modifica resistencia efetiva (SoftDEF) real
	var vit_lo: float = player.entity_state.get_stats()["soft_def"]
	player.entity_state.attributes.set_natural("VIT", 90)
	player.entity_state.recompute_derived_stats(false)
	var vit_hi: float = player.entity_state.get_stats()["soft_def"]
	_check("I03", "Alteracao de VIT modifica resistencia efetiva (SoftDEF)", float(vit_hi) > float(vit_lo), "lo=%.1f hi=%.1f" % [vit_lo, vit_hi])

	# I04. Equipamento modifica estatisticas reais do jogador via InventorySys
	var pow_before := float(player.entity_state.get_stats()["phys_power"])
	inv_sys.add_item({"id": "int_sword", "name": "Espada Teste", "slot": "arma", "rarity_rank": 4, "stats": {"poder": 45}})
	inv_sys.equip_from_backpack(inv_sys.backpack.size() - 1)
	var pow_after := float(player.entity_state.get_stats()["phys_power"])
	_check("I04", "Equipamento modifica estatisticas reais do jogador", pow_after > pow_before, "before=%.1f after=%.1f" % [pow_before, pow_after])

	# I05. Projetil real colidindo com obstaculo da arena (PillarNW)
	var proj := Projectile.launch_advanced(entities, {"mode": Projectile.Mode.STRAIGHT, "from": Vector3(-18, 2.0, -10.0), "direction": Vector3(0, 0, -1), "speed": 120.0, "collides_world": true})
	proj._physics_process(0.05) # -10 -> -16 atravessa borda do PillarNW (z=-16, size 3.5 -> -14.25)
	_check("I05", "Projetil real bloqueado por pilar da arena", proj.was_blocked_by_wall())

	# I06. Interrupcao real de habilidade do jogador
	player.skill_exec.is_casting = true
	player.skill_exec.cast_skill_id = "bola_fogo"
	var gen_before := player.skill_exec.cast_generation
	player.skill_exec.cancel_cast()
	_check("I06", "Interrupcao real cancela conjuracao e incrementa geracao", not player.skill_exec.is_casting and player.skill_exec.cast_generation == gen_before + 1)

	# I07. Cura real de entidade aliada via PlayerCtrl/EntityState
	var ally_es := EntityState.new("Mercenario Aliado", &"player", {"VIT": 20})
	ally_es.hp = ally_es.max_hp * 0.4
	var healed := ally_es.apply_heal(80.0, player.entity_state)
	_check("I07", "Cura real aplicada em entidade aliada", healed > 0.0 and ally_es.hp <= ally_es.max_hp, "healed=%.1f" % healed)

	# I08. Inimigo controlado pela nova AIController escolhendo acao
	var picked_tgt := enemy._pick_threat_target()
	_check("I08", "Inimigo real usa AIController para escolher alvo e intencao", enemy.ai_ctrl != null and not enemy.ai_ctrl.last_decision.is_empty() and picked_tgt == player, "intent=%s" % str(enemy.ai_ctrl.last_decision.get("reason", "")))

	# I09. Morte real concedendo recompensa apenas uma vez
	var kills_before := GameState.total_kills
	var gold_before := GameState.gold
	enemy._die(player)
	enemy._die(player)
	_check("I21", "Morte direta remove o inimigo", enemy.is_queued_for_deletion())
	_check("I09", "Morte real concede abate e ouro apenas uma vez", GameState.total_kills == kills_before + 1 and GameState.gold == gold_before + enemy.gold_reward)

	# I10. Estado caido e recuperacao na cena jogavel
	player.allow_downed_state = true
	player.entity_state.hp = 1.0
	player._lose_hp(50.0)
	var was_downed := player.entity_state.is_downed()
	_check("I22", "Resgate exige inicio autorizado", not player.entity_state.complete_rescue())
	var res_ok := player.entity_state.begin_rescue(ally_es, true, true) and player.entity_state.complete_rescue(0.5)
	_check("I10", "Estado caido e recuperacao na cena jogavel", was_downed and res_ok and player.entity_state.is_alive())

	# I11. Coleta de equipamento com inventario cheio preserva item no bau
	var chest := Area3D.new()
	chest.set_script(preload("res://scripts/entities/loot_chest.gd"))
	entities.add_child(chest)
	inv_sys.backpack.clear()
	for i in range(InventorySys.MAX_BACKPACK):
		inv_sys.backpack.append({"id": "fill_%d" % i, "name": "Fill", "slot": "anel"})
	chest.interact(player)
	_check("I11", "Bau preserva item quando mochila esta cheia", not chest.is_opened and inv_sys.backpack.size() == InventorySys.MAX_BACKPACK)
	chest.queue_free()

	# I12. Alternancia de equipamentos sem geracao de HP
	player.entity_state.hp = 50.0
	var hp_i12 := player.hp
	inv_sys.equip_from_backpack(0)
	inv_sys.backpack.clear()
	inv_sys.add_item({"id": "hp_ring", "name": "Anel HP", "slot": "anel", "stats": {"vida_max": 300}})
	inv_sys.equip_from_backpack(0)
	_check("I12", "Alternar equipamento de HP nao gera cura gratuita", is_equal_approx(player.hp, hp_i12), "hp=%.1f" % player.hp)

	# I13 & I14. Duas armas com intervalos independentes e efeito local exclusivo
	var dummy2: EnemyCtrl = ENEMY_SCENE.instantiate()
	dummy2.configure({"id": "dw_t", "name": "Dummy DW", "hp": 10000, "defesa": 0}, 1)
	entities.add_child(dummy2)
	await get_tree().physics_frame
	player.entity_state.dual_wield_mastery = true
	player.entity_state.equipment["main_hand"] = EquipmentInstance.create("dl", {"slot": "arma", "category": "adaga", "local_procs": [{"id": "bleed_m", "chance": 1.0, "duration": 3.0, "value": 4.0}]})
	player.entity_state.equipment["off_hand"] = EquipmentInstance.create("sr", {"slot": "arma", "category": "espada", "local_procs": []})
	var prof_m := player.entity_state.get_weapon_profile("main_hand")
	var prof_o := player.entity_state.get_weapon_profile("off_hand")
	_check("I13", "Duas armas reais com intervalos independentes", float(prof_m["cooldown"]) != float(prof_o["cooldown"]), "M=%.2fs O=%.2fs" % [prof_m["cooldown"], prof_o["cooldown"]])

	player.action_sys.hand_timers["off_hand"] = 0.0
	player.action_sys.hand_timers["main_hand"] = 0.0
	player.action_sys.try_weapon_attack("off_hand", dummy2.entity_state, null, {"can_dodge": false})
	var bleed_after_off := dummy2.entity_state.has_effect("bleed_m")
	player.action_sys.try_weapon_attack("main_hand", dummy2.entity_state, null, {"can_dodge": false})
	var bleed_after_main := dummy2.entity_state.has_effect("bleed_m")
	_check("I14", "Efeito local aplicado exclusivamente pela mao correta", not bleed_after_off and bleed_after_main)

	# I15. CombatLog corresponde exatamente a alteracao efetiva de HP
	var log_hp_before := dummy2.entity_state.hp
	var r15 := ActionSystem.resolve_entity_hit(player.entity_state, dummy2.entity_state, {"name": "Auditoria", "weapon_min": 40, "weapon_max": 40, "skill_coef": 1.0}, "main_hand", null, {"can_dodge": false, "can_crit": false})
	var actual_loss := log_hp_before - dummy2.entity_state.hp
	_check("I15", "CombatLog corresponde exatamente ao HP perdido", is_equal_approx(actual_loss, float(r15["final_damage"])), "log=%.2f hp=%.2f" % [r15["final_damage"], actual_loss])

	# I16 & I20. Dois jogadores instanciados simultaneamente sao independentes
	var player2: PlayerCtrl = PLAYER_SCENE.instantiate()
	entities.add_child(player2)
	await get_tree().process_frame
	var p2_res_before := player2.resource
	player.spend_resource(40.0)
	player.entity_state.attributes.set_natural("INT", 88)
	_check("I16", "Entidade nao modifica recursos de outra indevidamente", is_equal_approx(player2.resource, p2_res_before))
	_check("I20", "Dois personagens simultaneos preservam atributos independentes", player.entity_state.attributes.get_natural("INT") == 88 and player2.entity_state.attributes.get_natural("INT") != 88)

	# I17. Enriquecimento real modifica dano efetivo
	var sw0 := EquipmentInstance.create("sw0", {"slot": "arma", "rank": 6, "refinement": 0, "base_value": 40.0})
	var sw7 := EquipmentInstance.create("sw7", {"slot": "arma", "rank": 6, "refinement": 7, "base_value": 40.0})
	player.entity_state.equipment["main_hand"] = sw0
	var paired := RandomNumberGenerator.new()
	paired.seed = 4711
	var dmg0 := float(ActionSystem.resolve_entity_hit(player.entity_state, dummy2.entity_state, {}, "main_hand", paired, {"can_dodge": false, "can_crit": false})["final_damage"])
	player.entity_state.equipment["main_hand"] = sw7
	paired.seed = 4711
	var dmg7 := float(ActionSystem.resolve_entity_hit(player.entity_state, dummy2.entity_state, {}, "main_hand", paired, {"can_dodge": false, "can_crit": false})["final_damage"])
	_check("I17", "Enriquecimento R6 +7 aumenta dano real vs R6 +0", dmg7 > dmg0, "+0=%.1f +7=%.1f" % [dmg0, dmg7])

	# I18. Configuracao de dificuldade altera HP/recompensa do inimigo real
	GameState.difficulty = DifficultyConfig.Mode.NORMAL
	var e_norm: EnemyCtrl = ENEMY_SCENE.instantiate()
	e_norm.configure({"id": "d_n", "name": "Norm", "hp": 100, "damage": 10}, 1)
	GameState.difficulty = DifficultyConfig.Mode.MYTHIC
	var e_myth: EnemyCtrl = ENEMY_SCENE.instantiate()
	e_myth.configure({"id": "d_m", "name": "Myth", "hp": 100, "damage": 10}, 1)
	_check("I18", "Dificuldade Mitica altera HP real do inimigo (2.0x)", is_equal_approx(e_myth._cfg_max_hp, e_norm._cfg_max_hp * 2.0), "N=%.0f M=%.0f" % [e_norm._cfg_max_hp, e_myth._cfg_max_hp])
	e_norm.free()
	e_myth.free()
	GameState.difficulty = DifficultyConfig.Mode.NORMAL

	# I19. Mudanca de alvo durante conjuracao enfileirada preserva alvo original
	var e_a: EnemyCtrl = ENEMY_SCENE.instantiate()
	e_a.configure({"id": "q_a", "name": "AlvoA", "hp": 200}, 1)
	var e_b: EnemyCtrl = ENEMY_SCENE.instantiate()
	e_b.configure({"id": "q_b", "name": "AlvoB", "hp": 200}, 1)
	entities.add_child(e_a)
	entities.add_child(e_b)
	await get_tree().physics_frame
	player.entity_state.resource = 100.0
	player.entity_state.gcd_left = 0.2
	var before_a := e_a.hp
	var before_b := e_b.hp
	player.targeting.set_target(e_a)
	player.action_sys.request_action({"id": "q_bolt", "targeting": "unit_enemy", "base_damage": 35.0, "cost_resource": 10.0, "gcd": true}, e_a.entity_state)
	player.targeting.set_target(e_b) # Troca alvo enquanto enfileirado!
	player.entity_state.gcd_left = 0.0
	paired.seed = 777
	player.action_sys.tick(0.05, paired)
	_check("I19", "Alteracao de alvo durante fila preserva alvo original (AlvoA)", e_a.hp < before_a and e_b.hp == before_b)

	var fixed := {"weapon_min": 30.0, "weapon_max": 30.0}
	var opts := {"attacker_power": 0.0, "target_hard_def": 0.0, "target_soft_def": 0.0, "can_crit": false, "can_dodge": false, "block_chance": 0.0}
	var before_shield := e_b.hp
	e_b.entity_state.shield = 40.0
	ActionSystem.resolve_entity_hit(player.entity_state, e_b.entity_state, fixed, "main_hand", paired, opts)
	_check("I23", "Absorcao total gasta escudo", e_b.hp == before_shield and is_equal_approx(e_b.entity_state.shield, 10.0))
	ActionSystem.resolve_entity_hit(player.entity_state, e_b.entity_state, fixed, "main_hand", paired, opts)
	_check("I24", "Absorcao parcial so uma vez", is_equal_approx(before_shield - e_b.hp, 20.0) and e_b.entity_state.shield == 0.0)
	var kills := GameState.total_kills
	e_b.entity_state.apply_damage(10000, player.entity_state)
	e_b._die(player)
	_check("I25", "Morte por sinal limpa e paga uma vez", e_b.is_queued_for_deletion() and GameState.total_kills == kills + 1)
	var other_weapon: EquipmentInstance = player2.entity_state.equipment["main_hand"]
	inv_sys.backpack.clear()
	inv_sys.add_item({"slot":"offhand", "id":"test_blade", "category":"adaga", "is_weapon":true, "local_procs":[{"id":"bleed"}]})
	inv_sys.equip_from_backpack(0)
	var equipped_off: EquipmentInstance = player.entity_state.equipment["off_hand"]
	var equip_id := equipped_off.instance_id
	inv_sys._recalculate_bonuses()
	_check("I26", "Arma secundaria preserva identidade e efeitos", equipped_off.slot == "arma" and equipped_off.local_procs.size() == 1 and player.entity_state.equipment["off_hand"].instance_id == equip_id)
	_check("I27", "Inventario nao equipa outros jogadores", player2.entity_state.equipment["main_hand"] == other_weapon and player2.entity_state.equipment.get("off_hand") == null)
	_check("I28", "Adaga 18% exige ambos os atributos na referencia natural", CombatRules.weapon_attacks_per_sec(1.1, 99, 98, 18) < 2.0 and CombatRules.weapon_attacks_per_sec(1.1, 98, 99, 18) < 2.0 and is_equal_approx(CombatRules.weapon_attacks_per_sec(1.1, 99, 99, 18), 2.0))
	var panel := arena.get_node("HUD/DevToolsPanel")
	var button: Button = panel.find_child("ShowcaseButton", true, false)
	button.pressed.emit()
	var window: Window = panel.get("_preview")
	_check("I29", "Vitrine isolada preserva arena", window != null and window.own_world_3d and window.get_child_count() == 1 and arena.is_inside_tree())
	window.close_requested.emit()
	var difficulty_btn: Button = panel.find_child("DifficultyButton", true, false)
	difficulty_btn.pressed.emit()
	_check("I30", "Painel altera dificuldade dos proximos inimigos", GameState.difficulty == DifficultyConfig.Mode.HEROIC)
	GameState.difficulty = DifficultyConfig.Mode.NORMAL
	ally_es.free()
	print("=== TESTES DE INTEGRACAO REAL (%d PASS / %d FAIL) ===" % [passed, failed])
	for line in results:
		print(line)

	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failed > 0 else 0)
