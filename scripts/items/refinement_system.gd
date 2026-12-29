class_name RefinementSystem
extends RefCounted

## Motor de enriquecimento e polimento R0-R10 (sem auto-refine para jogadores).
## Suporta limites seguros, saltos gratuitos de 33% ate +4, protecoes independentes e calculo analitico.

const FREE_JUMP_CHANCE: float = 0.33
const FREE_JUMP_CAP: int = 4


## Executa UMA tentativa de enriquecimento (ou polimento de R0).
## protections: { "break": bool, "downgrade": bool, "components": bool }
static func attempt_refine(
	item: EquipmentInstance,
	protections: Dictionary = {},
	success_bonus_pct: float = 0.0,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var roll01 := func() -> float:
		return rng.randf() if rng != null else randf()

	var result := {
		"instance_id": item.instance_id,
		"from_rank": item.rank,
		"from_ref": item.refinement,
		"to_rank": item.rank,
		"to_ref": item.refinement,
		"outcome": "INVALID",
		"free_jumps": 0,
		"destroyed": false,
		"components_destroyed": 0,
		"chance_used": 0.0
	}

	if item.is_destroyed:
		return result

	# Polimento especial de R0: vira comum R1 (100%) sem somar o primeiro bonus +1,
	# e pode rolar saltos gratuitos de 33% ate +4 (GDD Sec. 7).
	if item.rank == 0 and item.is_r0_recoverable:
		item.rank = 1
		item.is_r0_recoverable = false
		item.refinement = 0
		var jumps := _roll_free_jumps(item, roll01)
		item.record_history("Polido de R0 -> R1 +%d (saltos=%d)" % [item.refinement, jumps])
		result["to_rank"] = item.rank
		result["to_ref"] = item.refinement
		result["free_jumps"] = jumps
		result["outcome"] = "POLISHED_R0"
		result["chance_used"] = 1.0
		return result

	if item.refinement >= 10:
		result["outcome"] = "ALREADY_MAX"
		return result

	var target_ref := item.refinement + 1
	var base_chance := EquipmentInstance.get_base_success_chance(target_ref)
	var final_chance := clampf(base_chance + success_bonus_pct / 100.0, 0.0, 1.0)
	result["chance_used"] = final_chance

	var succeeded := (target_ref <= 3 and base_chance >= 1.0) or (float(roll01.call()) < final_chance)
	if succeeded:
		item.refinement = target_ref
		var jumps := 0
		# Nas primeiras tres etapas garantidas (+1, +2, +3), rola extras consecutivos de 33% ate +4.
		if target_ref <= 3:
			jumps = _roll_free_jumps(item, roll01)
		item.record_history("Enriquecimento sucesso: +%d -> +%d (saltos=%d)" % [result["from_ref"], item.refinement, jumps])
		result["to_ref"] = item.refinement
		result["free_jumps"] = jumps
		result["outcome"] = "SUCCESS"
		return result

	# Falha! Avalia limite seguro do rank.
	var safe_limit := EquipmentInstance.get_safe_limit(item.rank)
	var prot_break := bool(protections.get("break", false))
	var prot_down := bool(protections.get("downgrade", false))
	var prot_comp := bool(protections.get("components", false))

	if result["from_ref"] < safe_limit:
		# Falha dentro do limite seguro: NAO destroi; zera refino (salvo protecao contra perda de nivel).
		if not prot_down:
			item.refinement = 0
			result["outcome"] = "FAIL_RESET_TO_ZERO"
		else:
			result["outcome"] = "FAIL_PROTECTED_KEEP_LEVEL"
		item.record_history("Falha segura (limite +%d): %s -> +%d" % [safe_limit, result["outcome"], item.refinement])
		result["to_ref"] = item.refinement
		return result

	# Falha acima do limite seguro: destroi item e componentes desprotegidos!
	if not prot_break:
		item.is_destroyed = true
		result["destroyed"] = true
		if not prot_comp:
			result["components_destroyed"] = item.components.size()
			item.components.clear()
		item.record_history("Falha crítica acima do limite +%d: DESTRUÍDO (comp. perdidos=%d)" % [safe_limit, result["components_destroyed"]])
		result["outcome"] = "FAIL_DESTROYED"
	else:
		if not prot_down:
			item.refinement = maxi(0, item.refinement - 1)
			result["outcome"] = "FAIL_BREAK_PROTECTED_DOWNGRADE"
		else:
			result["outcome"] = "FAIL_FULLY_PROTECTED"
		if not prot_comp and not prot_down:
			result["components_destroyed"] = item.components.size()
			item.components.clear()
		item.record_history("Falha acima do limite protegida: %s -> +%d" % [result["outcome"], item.refinement])
	result["to_ref"] = item.refinement
	return result


static func _roll_free_jumps(item: EquipmentInstance, roll01: Callable) -> int:
	var jumps := 0
	while item.refinement < FREE_JUMP_CAP:
		if float(roll01.call()) < FREE_JUMP_CHANCE:
			item.refinement += 1
			jumps += 1
		else:
			break
	return jumps


## Calculo analitico exato (evita erro amostral em eventos raros como 0.000139825%!).
static func analytical_probabilities() -> Dictionary:
	# Em um ciclo partindo das etapas garantidas (+1..+3), chance de chegar a +4:
	# 33% (salta direto) + 67% * 70% (tenta etapa +4) = 0.799 (79.9%).
	var p_to_4 := FREE_JUMP_CHANCE + (1.0 - FREE_JUMP_CHANCE) * 0.70
	var p_4_to_10 := 0.50 * 0.35 * 0.20 * 0.10 * 0.05 * 0.01
	var p_single_cycle_to_10 := p_to_4 * p_4_to_10
	var p_final_step := 0.01
	var expected_attempts_9_to_10 := 1.0 / p_final_step
	var attempts_95pct_9_to_10 := int(ceil(log(0.05) / log(1.0 - p_final_step)))
	return {
		"p_cycle_to_plus_4": p_to_4,
		"p_4_to_10": p_4_to_10,
		"p_single_cycle_to_plus_10": p_single_cycle_to_10,
		"p_single_cycle_to_plus_10_pct": p_single_cycle_to_10 * 100.0,
		"expected_attempts_9_to_10": expected_attempts_9_to_10,
		"attempts_for_95pct_9_to_10": attempts_95pct_9_to_10
	}


## Simulacao probabilistica reproduzivel (apenas para testes/balanceamento).
static func simulate_refinement_cost(rank: int, target_ref: int, trials: int, seed_value: int = 20261229, protect_above_safe: bool = true) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var attempt_counts: Array[int] = []
	var destructions := 0
	var safe_limit := EquipmentInstance.get_safe_limit(rank)

	for _t in range(trials):
		var item := EquipmentInstance.create("sim_item", {"rank": rank, "refinement": 0})
		var attempts := 0
		while item.refinement < target_ref and not item.is_destroyed and attempts < 50000:
			attempts += 1
			var prots := {"break": protect_above_safe and item.refinement >= safe_limit, "downgrade": protect_above_safe and item.refinement >= safe_limit, "components": true}
			var r := attempt_refine(item, prots, 0.0, rng)
			if bool(r["destroyed"]):
				destructions += 1
		attempt_counts.append(attempts)

	attempt_counts.sort()
	var sum := 0.0
	for a in attempt_counts:
		sum += float(a)
	var mid := attempt_counts[attempt_counts.size() / 2] if not attempt_counts.is_empty() else 0
	var p95 := attempt_counts[mini(attempt_counts.size() - 1, int(floor(attempt_counts.size() * 0.95)))] if not attempt_counts.is_empty() else 0
	return {
		"rank": rank,
		"target_ref": target_ref,
		"trials": trials,
		"mean_attempts": sum / maxf(1.0, float(attempt_counts.size())),
		"median_attempts": mid,
		"p95_attempts": p95,
		"destructions": destructions
	}
