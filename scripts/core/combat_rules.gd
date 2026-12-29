class_name CombatRules
extends RefCounted

## Camada centralizada de formulas de combate de Cidades Perdidas.
## ATENCAO: formulas marcadas [PROVISORIO] exigem balanceamento posterior.

const GCD_DEFAULT_SEC: float = 1.5
const GCD_MIN_SEC: float = 0.75
const MAX_ASPD_PER_WEAPON: float = 2.0 # Maximo absoluto: 2.0 golpes/s por arma (4.0 com dual wield)
const MAX_REFLECTION_DEPTH: int = 4

# [PROVISORIO] Parametros experimentais de defesa/mitigacao
const HARD_DEF_CAP_MITIGATION: float = 0.90
const HARD_DEF_SCALE: float = 400.0
const HARD_MDEF_CAP_MITIGATION: float = 0.90
const HARD_MDEF_SCALE: float = 400.0

# [PROVISORIO] Cadencia base por categoria de arma (ataques/segundo antes de atributos/bonus).
# Apenas armas leves (adaga/manopla) com 99 AGI / 99 DEX + bonus especializado (+18% ASPD) chegam a 2.0/s.
const WEAPON_BASE_APS_BY_CATEGORY := {
	"adaga": 1.10,
	"manopla": 1.05,
	"espada": 0.95,
	"arco": 0.90,
	"lanca": 0.80,
	"machado": 0.72,
	"cajado": 0.70,
	"martelo": 0.65,
	"desarmado": 0.85
}

# [PROVISORIO] Parametros de estabilidade de dano por categoria de arma
const WEAPON_MIN_RATIO_BY_CATEGORY := {
	"adaga": 0.65,
	"espada": 0.55,
	"lanca": 0.50,
	"machado": 0.35,
	"martelo": 0.30,
	"arco": 0.50,
	"cajado": 0.45,
	"desarmado": 0.70
}


## [PROVISORIO] Mitigacao de Hard DEF / Hard MDEF: 0.90 * DEF / (DEF + 400)
static func hard_defense_mitigation(hard_def: float, is_magic: bool = false) -> float:
	var cap := HARD_MDEF_CAP_MITIGATION if is_magic else HARD_DEF_CAP_MITIGATION
	var scale := HARD_MDEF_SCALE if is_magic else HARD_DEF_SCALE
	var safe_def := maxf(0.0, hard_def)
	return clampf(cap * safe_def / (safe_def + scale), 0.0, cap)


## [PROVISORIO] Soft DEF natural: 0.5 * VIT + VIT^2 / 200
static func soft_def_from_vit(vit: float) -> float:
	var v := maxf(0.0, vit)
	return 0.5 * v + (v * v) / 200.0


## [PROVISORIO] Soft MDEF natural equivalente usando VOL: 0.5 * VOL + VOL^2 / 200
static func soft_mdef_from_vol(vol: float) -> float:
	var v := maxf(0.0, vol)
	return 0.5 * v + (v * v) / 200.0


## [PROVISORIO] Tempo de sobrevivencia em estado CAIDO influenciado por VIT
static func downed_survival_seconds(vit: float) -> float:
	return 15.0 + maxf(0.0, vit) * 0.45


## [PROVISORIO] Velocidade de ataque por arma em golpes/segundo (limite absoluto 2.0/s por arma).
## Peso AGI:DEX de 26:7. Calibracao para adaga 1.10 com bonus de 18%.
## Ex.: Adaga 1.10 -> AGI 5/DEX 5 = 1.14/s | AGI 99/DEX 99 sem gear = 1.80/s | AGI 99/DEX 99 + 18% ASPD = 2.00/s.
static func weapon_attacks_per_sec(base_aps: float, agi: float, dex: float, bonus_aspd_pct: float = 0.0, has_offhand_penalty: bool = false) -> float:
	var rating := (maxf(0.0, agi) * 26.0 + maxf(0.0, dex) * 7.0) / (99.0 * 33.0)
	var growth := MAX_ASPD_PER_WEAPON / 1.10 - 1.18
	var raw := base_aps * (1.0 + rating * growth + bonus_aspd_pct / 100.0)
	if has_offhand_penalty:
		raw *= 0.70
	return clampf(raw, 0.2, MAX_ASPD_PER_WEAPON)


static func base_aps_for_category(category: String) -> float:
	return float(WEAPON_BASE_APS_BY_CATEGORY.get(category, 0.90))


## [PROVISORIO] GCD: referencia 1.5s, piso 0.75s escalando com RAC / haste
static func compute_gcd(rac: float, haste_pct: float = 0.0) -> float:
	var total_haste := maxf(0.0, rac * 0.6 + haste_pct)
	return clampf(GCD_DEFAULT_SEC / (1.0 + total_haste / 100.0), GCD_MIN_SEC, GCD_DEFAULT_SEC)


## [PROVISORIO] Tempo de conjuracao variavel reduzido por RAC (com piso de 0.15s se > 0)
static func compute_cast_time(fixed_sec: float, variable_sec: float, rac: float, haste_pct: float = 0.0) -> float:
	if variable_sec <= 0.0:
		return maxf(0.0, fixed_sec)
	var factor := 1.0 / (1.0 + maxf(0.0, rac * 1.1 + haste_pct) / 100.0)
	return maxf(0.0, fixed_sec + variable_sec * factor)


## [PROVISORIO] Faixa minima/maxima de dano da arma; DEX eleva minimo fisico, PER eleva minimo magico.
static func weapon_damage_bounds(
	base_min: float,
	base_max: float,
	category: String,
	stability_stat: float,
	is_magic: bool = false
) -> Vector2:
	var hi := maxf(0.0, base_max)
	var base_ratio := float(WEAPON_MIN_RATIO_BY_CATEGORY.get(category, 0.50))
	if is_magic:
		base_ratio = 0.50
	var stat_lift := clampf(maxf(0.0, stability_stat) * 0.005, 0.0, 0.50)
	var lo := clampf(maxf(base_min, hi * (base_ratio + stat_lift)), 0.0, hi)
	return Vector2(lo, hi)


## Chance efetiva de critico: clamp(crit_atacante - crit_res_alvo, 0, 100).
## Permite investimento nominal acima de 100% (ex: 120% - 40% = 80%).
static func effective_crit_chance(attacker_crit_pct: float, target_crit_res_pct: float) -> float:
	return clampf(attacker_crit_pct - target_crit_res_pct, 0.0, 100.0)


## [PROVISORIO] Esquiva perfeita baseada em LUK (evita inclusive criticos)
static func perfect_dodge_chance(luk: float, bonus_pct: float = 0.0) -> float:
	return clampf(maxf(0.0, luk) * 0.22 + bonus_pct, 0.0, 80.0)


## [PROVISORIO] Esquiva convencional baseada em AGI vs precisao; pode atingir 100% contra oponentes fracos.
## Sofre penalidade de multiplos atacantes, costas e acoes comprometidas.
static func conventional_dodge_chance(
	target_dodge: float,
	attacker_accuracy: float,
	extra_attackers: int = 0,
	is_from_behind: bool = false,
	is_compromised: bool = false
) -> float:
	var multi_penalty := maxf(0, extra_attackers) * 10.0
	var pos_penalty := 25.0 if is_from_behind else 0.0
	var state_penalty := 35.0 if is_compromised else 0.0
	var eff := target_dodge - multi_penalty - pos_penalty - state_penalty
	return clampf(eff - attacker_accuracy + 20.0, 0.0, 100.0)


## Deriva atributos secundarios de um AttributeSystem + bonus de equipamento.
## [PROVISORIO] Todas as escalas estao centralizadas aqui para facil revisao.
static func derive_combat_stats(attrs: AttributeSystem, equip_bonus: Dictionary = {}, class_base: Dictionary = {}) -> Dictionary:
	var s_str := attrs.get_total("STR")
	var s_agi := attrs.get_total("AGI")
	var s_dex := attrs.get_total("DEX")
	var s_int := attrs.get_total("INT")
	var s_rac := attrs.get_total("RAC")
	var s_per := attrs.get_total("PER")
	var s_vit := attrs.get_total("VIT")
	var s_vol := attrs.get_total("VOL")
	var s_luk := attrs.get_total("LUK")

	var base_hp := float(class_base.get("vida_max", 160.0))
	var base_sp := float(class_base.get("recurso_max", 100.0))
	var max_hp := (base_hp + s_vit * 18.0 + s_str * 2.0 + float(equip_bonus.get("vida_max", 0.0)))
	var max_sp := (base_sp + s_vol * 8.0 + s_int * 4.0 + float(equip_bonus.get("recurso_max", 0.0)))

	var phys_power := s_str * 2.4 + s_dex * 0.6 + float(equip_bonus.get("poder", 0.0))
	var mag_power := s_int * 2.6 + s_rac * 0.5 + float(equip_bonus.get("poder_magico", equip_bonus.get("poder", 0.0)))
	var hard_def := float(equip_bonus.get("defesa", 0.0)) + float(equip_bonus.get("hard_def", 0.0))
	var hard_mdef := float(equip_bonus.get("defesa_magica", 0.0)) + float(equip_bonus.get("hard_mdef", 0.0))
	var soft_def := soft_def_from_vit(s_vit)
	var soft_mdef := soft_mdef_from_vol(s_vol)

	var accuracy := 60.0 + s_dex * 1.4 + s_luk * 0.3 + float(equip_bonus.get("precisao", 0.0))
	var mag_accuracy := 60.0 + s_per * 1.4 + s_luk * 0.3 + float(equip_bonus.get("precisao_magica", 0.0))
	var dodge := s_agi * 1.35 + s_luk * 0.25 + float(equip_bonus.get("esquiva", equip_bonus.get("evasao_pct", 0.0)))
	var p_dodge := perfect_dodge_chance(s_luk, float(equip_bonus.get("esquiva_perfeita", 0.0)))
	var crit_nominal := 5.0 + s_luk * 0.85 + s_per * 0.25 + float(equip_bonus.get("chance_crit_pct", equip_bonus.get("critico", 0.0)))
	var crit_res := s_vit * 0.2 + s_luk * 0.2 + float(equip_bonus.get("resistencia_crit", 0.0))

	return {
		"max_hp": maxf(1.0, max_hp),
		"max_sp": maxf(1.0, max_sp),
		"phys_power": maxf(0.0, phys_power),
		"mag_power": maxf(0.0, mag_power),
		"hard_def": maxf(0.0, hard_def),
		"hard_mdef": maxf(0.0, hard_mdef),
		"soft_def": soft_def,
		"soft_mdef": soft_mdef,
		"accuracy": accuracy,
		"mag_accuracy": mag_accuracy,
		"dodge": dodge,
		"perfect_dodge": p_dodge,
		"crit_nominal": crit_nominal,
		"crit_res": crit_res,
		"block_chance": float(equip_bonus.get("bloqueio_pct", 0.0)),
		"block_reduction": clampf(float(equip_bonus.get("bloqueio_red_pct", 40.0)) / 100.0, 0.0, 1.0),
		"parry_chance": float(equip_bonus.get("aparar_pct", 0.0)),
		"gcd": compute_gcd(s_rac, float(equip_bonus.get("aceleracao", 0.0))),
		"move_speed": maxf(2.5, float(class_base.get("velocidade", 6.5)) * (1.0 + float(equip_bonus.get("velocidade_mov_pct", 0.0)) / 100.0) + s_agi * 0.015),
		"downed_time": downed_survival_seconds(s_vit),
		"sp_regen": maxf(1.0, 3.0 + s_vol * 0.18 + float(equip_bonus.get("recurso_regen", 0.0)))
	}


## Resolucao completa e auditavel de ataque (GDD Sec. 4 / 09B).
## Retorna um Dictionary rico para CombatLog explicar exatamente o dano final.
## Nao aplica multiplicador universal de critico (150%/200%).
static func resolve_attack(params: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var roll_f := func(lo: float, hi: float) -> float:
		return rng.randf_range(lo, hi) if rng != null else randf_range(lo, hi)
	var roll_pct := func() -> float:
		return rng.randf() * 100.0 if rng != null else randf() * 100.0

	var is_magic := bool(params.get("is_magic", false))
	var element := str(params.get("element", "FISICO"))
	var weapon_min := float(params.get("weapon_min", 10.0))
	var weapon_max := float(params.get("weapon_max", 20.0))
	var weapon_cat := str(params.get("weapon_category", "espada"))
	var stab_stat := float(params.get("stability_stat", 10.0))
	var flat_power := float(params.get("attacker_power", 0.0))
	var skill_coef := float(params.get("skill_coef", 1.0))
	var crit_bonus_mult := float(params.get("crit_bonus_mult", 1.0)) # Sem 1.5x/2.0x automatico!
	var modifiers: Array = params.get("modifiers", [])

	var attacker_acc := float(params.get("attacker_accuracy", 80.0))
	var attacker_crit := float(params.get("attacker_crit", 10.0))
	var target_crit_res := float(params.get("target_crit_res", 0.0))
	var target_dodge := float(params.get("target_dodge", 0.0))
	var target_pdodge := float(params.get("target_perfect_dodge", 0.0))
	var target_hard_def := float(params.get("target_hard_mdef" if is_magic else "target_hard_def", 0.0))
	var target_soft_def := float(params.get("target_soft_mdef" if is_magic else "target_soft_def", 0.0))
	var elem_res_pct := clampf(float(params.get("element_resist_pct", 0.0)), -100.0, 100.0)
	var active_mit := clampf(float(params.get("active_mitigation", 0.0)), 0.0, 1.0)
	var target_block_chance := clampf(float(params.get("block_chance", 0.0)), 0.0, 100.0)
	var target_block_red := clampf(float(params.get("block_reduction", 0.4)), 0.0, 1.0)
	var target_shield := maxf(0.0, float(params.get("target_shield", 0.0)))
	var can_dodge := bool(params.get("can_dodge", true))
	var can_crit := bool(params.get("can_crit", true))
	var is_blocked_by_wall := bool(params.get("blocked_by_wall", false))
	var extra_attackers := int(params.get("extra_attackers", 0))
	var from_behind := bool(params.get("from_behind", false))
	var compromised := bool(params.get("compromised", false))

	var log := {
		"source_name": str(params.get("source_name", "?")),
		"target_name": str(params.get("target_name", "?")),
		"action_name": str(params.get("action_name", "Ataque")),
		"element": element,
		"is_magic": is_magic,
		"blocked_by_wall": is_blocked_by_wall,
		"perfect_dodge": false,
		"dodged": false,
		"is_crit": false,
		"crit_effective_pct": 0.0,
		"dodge_effective_pct": 0.0,
		"weapon_bounds": [weapon_min, weapon_max],
		"weapon_roll": 0.0,
		"raw_damage": 0.0,
		"modifiers": modifiers.duplicate(true),
		"hard_def_input": target_hard_def,
		"hard_def_applied": 0.0,
		"hard_def_mitigation_pct": 0.0,
		"soft_def_applied": target_soft_def,
		"element_resist_pct": elem_res_pct,
		"active_mitigation_pct": active_mit * 100.0,
		"blocked": false,
		"block_reduction_pct": 0.0,
		"shield_absorbed": 0.0,
		"final_damage": 0.0,
		"outcome": "HIT",
		"causal_id": str(params.get("causal_id", ""))
	}

	# 1. Barreira / parede bloqueia inclusive critico
	if is_blocked_by_wall:
		log["outcome"] = "WALL_BLOCKED"
		return log

	# 2. Esquiva Perfeita (LUK) - evita inclusive criticos
	if can_dodge and target_pdodge > 0.0 and float(roll_pct.call()) < target_pdodge:
		log["perfect_dodge"] = true
		log["outcome"] = "PERFECT_DODGE"
		return log

	# 3. Calculo de critico (subtracao antes de clamp 0..100)
	var eff_crit := effective_crit_chance(attacker_crit, target_crit_res) if can_crit else 0.0
	log["crit_effective_pct"] = eff_crit
	var is_crit := can_crit and eff_crit > 0.0 and (float(roll_pct.call()) < eff_crit)
	log["is_crit"] = is_crit

	# 4. Esquiva convencional (AGI vs precisao) - ignorada por critico!
	if can_dodge and not is_crit:
		var eff_dodge := conventional_dodge_chance(target_dodge, attacker_acc, extra_attackers, from_behind, compromised)
		log["dodge_effective_pct"] = eff_dodge
		if eff_dodge > 0.0 and float(roll_pct.call()) < eff_dodge:
			log["dodged"] = true
			log["outcome"] = "DODGED"
			return log

	# 5. Dano variavel da arma (critico usa o maximo!)
	var bounds := weapon_damage_bounds(weapon_min, weapon_max, weapon_cat, stab_stat, is_magic)
	log["weapon_bounds"] = [bounds.x, bounds.y]
	var w_roll := bounds.y if is_crit else float(roll_f.call(bounds.x, bounds.y))
	log["weapon_roll"] = w_roll

	var raw := (w_roll + flat_power) * skill_coef
	if is_crit:
		raw *= crit_bonus_mult
	for m in modifiers:
		raw *= float(m.get("mult", 1.0))
		raw += float(m.get("flat", 0.0))
	raw = maxf(0.0, raw)
	log["raw_damage"] = raw

	# 6. Hard DEF (ignorada em critico!) e Soft DEF (preservada em critico!)
	var dmg := raw
	if not is_crit:
		var h_mit := hard_defense_mitigation(target_hard_def, is_magic)
		log["hard_def_applied"] = target_hard_def
		log["hard_def_mitigation_pct"] = h_mit * 100.0
		dmg *= (1.0 - h_mit)
	else:
		log["hard_def_applied"] = 0.0
		log["hard_def_mitigation_pct"] = 0.0

	dmg = maxf(0.0, dmg - target_soft_def)

	# 7. Resistencia elemental & mitigacao ativa
	dmg *= (1.0 - elem_res_pct / 100.0)
	dmg *= (1.0 - active_mit)

	# 8. Bloqueio (aplica inclusive em critico conforme GDD)
	if target_block_chance > 0.0 and float(roll_pct.call()) < target_block_chance:
		log["blocked"] = true
		log["block_reduction_pct"] = target_block_red * 100.0
		dmg *= (1.0 - target_block_red)

	# 9. Escudo de absorcao (dano pode ser reduzido a ZERO!)
	dmg = maxf(0.0, dmg)
	var absorbed := minf(target_shield, dmg)
	log["shield_absorbed"] = absorbed
	dmg = maxf(0.0, dmg - absorbed)
	log["final_damage"] = dmg
	log["outcome"] = "CRIT" if is_crit else ("BLOCKED" if log["blocked"] else ("ABSORBED" if dmg == 0.0 and raw > 0.0 else "HIT"))
	return log
