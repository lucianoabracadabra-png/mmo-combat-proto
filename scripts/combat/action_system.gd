class_name ActionSystem
extends RefCounted

## Ciclo de vida explicito de acoes de combate (GDD Sec. 7):
## REQUESTED -> VALIDATED -> PREPARING -> CASTING -> CHANNELING -> INTERRUPTED | RELEASED
## -> IN_FLIGHT -> IMPACT -> RESOLVED -> POST_EFFECTS -> CLOSED
## Inclui suporte a dual-wield independente (limite 2.0/s por mao) e fila preservando alvo original.

enum Phase {
	REQUESTED,
	VALIDATED,
	PREPARING,
	CASTING,
	CHANNELING,
	INTERRUPTED,
	RELEASED,
	IN_FLIGHT,
	IMPACT,
	RESOLVED,
	POST_EFFECTS,
	CLOSED
}

var owner: EntityState = null
var current_action: Dictionary = {}
var queued_action: Dictionary = {}
var hand_timers: Dictionary = {"main_hand": 0.0, "off_hand": 0.0}
var action_history: Array[Dictionary] = []
var _next_action_id: int = 1


func _init(p_owner: EntityState) -> void:
	owner = p_owner


func is_busy() -> bool:
	return not current_action.is_empty() and current_action["phase"] in [Phase.PREPARING, Phase.CASTING, Phase.CHANNELING]


func request_action(cfg: Dictionary, target: EntityState, ground_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var action := {
		"action_id": "act_%d" % _next_action_id,
		"skill_id": str(cfg.get("id", "basic")),
		"name": str(cfg.get("name", "Ação")),
		"phase": Phase.REQUESTED,
		"cfg": cfg.duplicate(true),
		"target_ref": weakref(target) if target != null else null,
		"target_id": target.entity_id if target != null else "",
		"ground_pos": ground_pos,
		"cost": float(cfg.get("cost_resource", 0.0)),
		"cooldown": float(cfg.get("cooldown", 0.0)),
		"uses_gcd": bool(cfg.get("gcd", true)) and not bool(cfg.get("off_gcd", false)),
		"cast_elapsed": 0.0,
		"cast_duration": CombatRules.compute_cast_time(float(cfg.get("fixed_cast", 0.0)), float(cfg.get("cast_time", 0.0)), owner.attributes.get_total("RAC")),
		"can_move": bool(cfg.get("cast_while_moving", false)),
		"lock_facing": bool(cfg.get("lock_facing", false)),
		"cancelled": false,
		"released": false,
		"resolved": false
	}
	_next_action_id += 1

	# Se ocupado ou em GCD, enfileira PRESERVANDO o alvo original!
	if is_busy() or (bool(action["uses_gcd"]) and owner.gcd_left > 0.0):
		queued_action = action
		return {"ok": false, "reason": "QUEUED", "action": action}

	var check := _validate_action(action)
	if not bool(check["ok"]):
		action["phase"] = Phase.CLOSED
		return check # NAO consome recurso nem cooldown em acao invalida!

	action["phase"] = Phase.VALIDATED
	current_action = action
	if float(action["cast_duration"]) > 0.0:
		action["phase"] = Phase.CASTING
		return {"ok": true, "reason": "CASTING", "action": action}

	_release_current_action()
	return {"ok": true, "reason": "RELEASED", "action": action}


func _validate_action(action: Dictionary) -> Dictionary:
	if owner == null or not owner.is_alive():
		return {"ok": false, "reason": "OWNER_NOT_ALIVE"}
	if float(owner.cooldowns.get(action["skill_id"], 0.0)) > 0.0:
		return {"ok": false, "reason": "ON_COOLDOWN"}
	if owner.resource < float(action["cost"]):
		return {"ok": false, "reason": "INSUFFICIENT_RESOURCE"}
	var targeting := str(action["cfg"].get("targeting", "self"))
	var target: EntityState = action["target_ref"].get_ref() if action["target_ref"] != null else null
	if targeting == "unit_enemy":
		if target == null or not target.is_alive() or not owner.is_hostile_to(target):
			return {"ok": false, "reason": "INVALID_ENEMY_TARGET"}
	elif targeting == "unit_ally":
		if target == null or not owner.is_ally_of(target):
			return {"ok": false, "reason": "INVALID_ALLY_TARGET"}
	elif targeting == "unit_ally_or_self":
		if target != null and not owner.is_ally_of(target):
			return {"ok": false, "reason": "INVALID_ALLY_TARGET"}
	return {"ok": true, "reason": "OK"}


func interrupt_current(reason: String = "INTERRUPTED") -> bool:
	if not is_busy():
		return false
	current_action["cancelled"] = true
	current_action["phase"] = Phase.INTERRUPTED
	current_action["interrupt_reason"] = reason
	action_history.append(current_action.duplicate(true))
	# Nao consome recurso nem dispara efeitos!
	current_action = {}
	return true


func on_owner_died() -> void:
	interrupt_current("OWNER_DIED")
	queued_action = {}


func tick(delta: float, rng: RandomNumberGenerator = null) -> void:
	var dt := minf(delta, 0.05)
	for hand in hand_timers.keys():
		hand_timers[hand] = maxf(0.0, float(hand_timers[hand]) - dt)

	if not owner.is_alive():
		on_owner_died()
		return

	if is_busy():
		current_action["cast_elapsed"] = float(current_action["cast_elapsed"]) + dt
		if float(current_action["cast_elapsed"]) >= float(current_action["cast_duration"]):
			_release_current_action(rng)

	# Dispara acao enfileirada PRESERVANDO o target_ref capturado no momento do enfileiramento!
	if not queued_action.is_empty() and not is_busy():
		var can_fire := (not bool(queued_action["uses_gcd"])) or owner.gcd_left <= 0.0
		if can_fire:
			var qa := queued_action
			queued_action = {}
			var check := _validate_action(qa)
			if bool(check["ok"]):
				current_action = qa
				if float(qa["cast_duration"]) > 0.0:
					current_action["phase"] = Phase.CASTING
				else:
					_release_current_action(rng)


func _release_current_action(rng: RandomNumberGenerator = null) -> void:
	if current_action.is_empty() or bool(current_action["cancelled"]) or bool(current_action["released"]):
		return
	# Revalida na liberacao (alvo morreu / recurso insuficiente)
	var check := _validate_action(current_action)
	if not bool(check["ok"]):
		current_action["phase"] = Phase.CLOSED
		action_history.append(current_action.duplicate(true))
		current_action = {}
		return

	current_action["released"] = true
	current_action["phase"] = Phase.RELEASED
	owner.resource = maxf(0.0, owner.resource - float(current_action["cost"]))
	owner.cooldowns[current_action["skill_id"]] = float(current_action["cooldown"])
	if bool(current_action["uses_gcd"]):
		owner.gcd_total = float(owner.get_stats().get("gcd", CombatRules.GCD_DEFAULT_SEC))
		owner.gcd_left = owner.gcd_total

	var target: EntityState = current_action["target_ref"].get_ref() if current_action["target_ref"] != null else null
	var cfg: Dictionary = current_action["cfg"]
	if str(cfg.get("targeting", "")) == "unit_ally" or str(cfg.get("targeting", "")) == "unit_ally_or_self":
		var ally_tgt := target if target != null else owner
		if float(cfg.get("heal_amount", 0.0)) > 0.0:
			ally_tgt.apply_heal(float(cfg["heal_amount"]), owner)
	elif target != null and float(cfg.get("base_damage", 0.0)) > 0.0:
		resolve_entity_hit(owner, target, cfg, "main_hand", rng)

	current_action["resolved"] = true
	current_action["phase"] = Phase.CLOSED
	action_history.append(current_action.duplicate(true))
	current_action = {}


## Ataque basico independente por mao (main_hand / off_hand).
## Cada arma respeita seu proprio cooldown (<= 2.0/s por mao) e efeitos locais!
func try_weapon_attack(hand: String, target: EntityState, rng: RandomNumberGenerator = null, extra_params: Dictionary = {}) -> Dictionary:
	if owner == null or not owner.is_alive() or target == null or not target.is_alive():
		return {"ok": false, "reason": "INVALID_STATE"}
	if not hand_timers.has(hand) or float(hand_timers[hand]) > 0.0:
		return {"ok": false, "reason": "HAND_COOLDOWN"}
	var profile := owner.get_weapon_profile(hand)
	if profile.is_empty():
		return {"ok": false, "reason": "NO_WEAPON"}

	hand_timers[hand] = float(profile["cooldown"])
	var res := resolve_entity_hit(owner, target, {
		"name": str(profile["name"]),
		"is_magic": false,
		"weapon_min": float(profile["min"]),
		"weapon_max": float(profile["max"]),
		"weapon_category": str(profile["category"]),
		"skill_coef": 1.0,
		"local_procs": profile["local_procs"],
		"hand": hand
	}, hand, rng, extra_params)
	return {"ok": true, "resolution": res, "aps": float(profile["aps"])}


## Resolve ataque completo entre duas EntityState com registro no CombatLog e protecao contra loop causal.
static func resolve_entity_hit(
	attacker: EntityState,
	defender: EntityState,
	cfg: Dictionary,
	hand: String = "main_hand",
	rng: RandomNumberGenerator = null,
	extra_params: Dictionary = {}
) -> Dictionary:
	var a_st := attacker.get_stats()
	var d_st := defender.get_stats()
	var is_magic := bool(cfg.get("is_magic", false))
	var causal_id := str(extra_params.get("causal_id", "cid_%d_%d" % [attacker.get_instance_id(), Time.get_ticks_usec()]))
	var w_prof := attacker.get_weapon_profile(hand)
	var w_min := float(cfg.get("weapon_min", w_prof.get("min", 10.0)))
	var w_max := float(cfg.get("weapon_max", w_prof.get("max", 20.0)))
	var w_cat := str(cfg.get("weapon_category", w_prof.get("category", "espada")))

	var params := {
		"source_name": attacker.display_name,
		"target_name": defender.display_name,
		"action_name": str(cfg.get("name", "Ataque")),
		"element": str(cfg.get("element", "FISICO")),
		"is_magic": is_magic,
		"weapon_min": w_min,
		"weapon_max": w_max,
		"weapon_category": w_cat,
		"stability_stat": attacker.attributes.get_total("PER" if is_magic else "DEX"),
		"attacker_power": float(a_st["mag_power" if is_magic else "phys_power"]),
		"skill_coef": float(cfg.get("skill_coef", 1.0)),
		"attacker_accuracy": float(a_st["mag_accuracy" if is_magic else "accuracy"]),
		"attacker_crit": float(a_st["crit_nominal"]) + float(cfg.get("crit_bonus", 0.0)),
		"target_crit_res": float(d_st["crit_res"]),
		"target_dodge": float(d_st["dodge"]),
		"target_perfect_dodge": float(d_st["perfect_dodge"]),
		"target_hard_def": float(d_st["hard_def"]),
		"target_hard_mdef": float(d_st["hard_mdef"]),
		"target_soft_def": float(d_st["soft_def"]),
		"target_soft_mdef": float(d_st["soft_mdef"]),
		"block_chance": float(d_st["block_chance"]),
		"block_reduction": float(d_st["block_reduction"]),
		"target_shield": defender.shield,
		"causal_id": causal_id
	}
	params.merge(extra_params, true)

	var res := CombatRules.resolve_attack(params, rng)
	var procs_triggered: Array[String] = []

	if str(res["outcome"]) in ["HIT", "CRIT", "BLOCKED", "ABSORBED"]:
		# apply_damage consome o escudo. Reconstituir o valor anterior a absorcao.
		var incoming := float(res["final_damage"]) + float(res["shield_absorbed"])
		var before := defender.hp
		defender.apply_damage(incoming, attacker, bool(extra_params.get("allow_downed", false)), causal_id)
		res["final_damage"] = maxf(0.0, before - defender.hp)
		# Procs LOCAIS pertencem exclusivamente a arma usada naquela mao!
		var local_procs: Array = cfg.get("local_procs", [])
		for pr in local_procs:
			var chance := float(pr.get("chance", 0.0))
			var roll := (rng.randf() if rng != null else randf())
			if roll < chance:
				procs_triggered.append(str(pr.get("id", "proc")))
				defender.add_effect({
					"id": str(pr.get("id", "proc")),
					"kind": str(pr.get("kind", "dot")),
					"source_id": attacker.entity_id,
					"causal_id": causal_id + "_" + str(pr.get("id", "")),
					"causal_depth": int(extra_params.get("causal_depth", 0)) + 1,
					"duration": float(pr.get("duration", 4.0)),
					"value": float(pr.get("value", 5.0))
				})
		# Reflexao com guarda anti-loop causal (depth <= MAX_REFLECTION_DEPTH).
		var depth := int(extra_params.get("causal_depth", 0))
		if defender.has_effect("reflect_thorns") and depth < CombatRules.MAX_REFLECTION_DEPTH:
			var ref_dmg := float(res["final_damage"]) * 0.25
			attacker.apply_damage(ref_dmg, defender, false, causal_id + "_ref_%d" % depth)
			procs_triggered.append("reflect_thorns")

	res["effects_triggered"] = procs_triggered
	if CombatLog != null:
		CombatLog.record(res)
	return res
