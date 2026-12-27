class_name CombatMath
extends RefCounted

## Pure deterministic combat math formulas (GDD Section 5).


static func effective_xz_distance(a_pos: Vector3, b_pos: Vector3, radius_a: float = 0.5, radius_b: float = 0.5) -> float:
	var dx := a_pos.x - b_pos.x
	var dz := a_pos.z - b_pos.z
	var raw := sqrt(dx * dx + dz * dz)
	return maxf(0.0, raw - radius_a - radius_b)


static func compute_defense_mitigation(defesa: float, attacker_level: int = 1) -> float:
	var denom := maxf(1.0, defesa + 100.0 + 15.0 * float(attacker_level))
	return minf(0.75, maxf(0.0, defesa / denom))


static func compute_damage(
	base_skill: float,
	poder: float,
	coef_poder: float,
	target_defesa: float,
	attacker_level: int = 1,
	crit_chance_pct: float = 5.0,
	active_mitigation: float = 0.0,
	mult_vuln: float = 1.0,
	mult_combo: float = 1.0
) -> Dictionary:
	var raw := (base_skill + poder * coef_poder) * mult_vuln * mult_combo
	var capped_crit := minf(75.0, maxf(0.0, crit_chance_pct))
	var is_crit := (randf() * 100.0) < capped_crit
	if is_crit:
		raw *= 1.75
	var red_def := compute_defense_mitigation(target_defesa, attacker_level)
	var red_act := clampf(active_mitigation, 0.0, 0.90)
	var final_dmg := maxf(1.0, raw * (1.0 - red_def) * (1.0 - red_act))
	return {"damage": final_dmg, "is_crit": is_crit}


static func compute_real_cooldown(base_cd: float, aceleracao: float, floor_cd: float = 0.4) -> float:
	var haste_div := 1.0 + maxf(0.0, aceleracao) / 100.0
	return maxf(floor_cd, base_cd / haste_div)


static func compute_gcd(aceleracao: float) -> float:
	var meta := DataDB.get_abilities_meta()
	var base_gcd := float(meta.get("gcd_base_sec", 0.80))
	var min_gcd := float(meta.get("gcd_min_sec", 0.45))
	return compute_real_cooldown(base_gcd, aceleracao, min_gcd)


static func xp_for_level(lv: int) -> int:
	return int(round(100.0 * pow(float(maxi(1, lv)), 1.45)))


static func dr_multiplier(cc_count_in_window: int) -> float:
	match cc_count_in_window:
		0:
			return 1.0
		1:
			return 0.5
		2:
			return 0.25
		_:
			return 0.0
