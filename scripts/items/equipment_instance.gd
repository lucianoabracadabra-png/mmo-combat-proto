class_name EquipmentInstance
extends RefCounted

## Instancia individual de equipamento (R0-R10, qualidade 1-10, excelencia, enriquecimento +0..+10).
## Separada da definicao de catalogo para impedir duplicacao ou estado compartilhado.

# Tabela oficial de eficiencia estrutural e ultimo nivel seguro sem quebra (GDD Sec. 7).
const RANK_TABLE := {
	0: {"efficiency": 0.50, "safe_limit": 0, "label": "R0 (Recuperável)"},
	1: {"efficiency": 1.00, "safe_limit": 2, "label": "R1"},
	2: {"efficiency": 1.15, "safe_limit": 3, "label": "R2"},
	3: {"efficiency": 1.30, "safe_limit": 4, "label": "R3"},
	4: {"efficiency": 1.50, "safe_limit": 5, "label": "R4"},
	5: {"efficiency": 1.75, "safe_limit": 6, "label": "R5"},
	6: {"efficiency": 2.00, "safe_limit": 7, "label": "R6"},
	7: {"efficiency": 2.30, "safe_limit": 8, "label": "R7"},
	8: {"efficiency": 2.65, "safe_limit": 9, "label": "R8"},
	9: {"efficiency": 3.00, "safe_limit": 10, "label": "R9 (Transcendente)"},
	10: {"efficiency": 3.00, "safe_limit": 10, "label": "R10 (Original Mundial)"} # Eficiencia R10 NAO e arbitrariamente maior que R9.
}

# Tabela oficial de bonus acumulado e sucesso basico de enriquecimento (+1..+10).
const REFINEMENT_TABLE := {
	0: {"bonus": 0.00, "base_success": 1.00},
	1: {"bonus": 0.05, "base_success": 1.00},
	2: {"bonus": 0.10, "base_success": 1.00},
	3: {"bonus": 0.15, "base_success": 1.00},
	4: {"bonus": 0.25, "base_success": 0.70},
	5: {"bonus": 0.35, "base_success": 0.50},
	6: {"bonus": 0.50, "base_success": 0.35},
	7: {"bonus": 0.65, "base_success": 0.20},
	8: {"bonus": 0.85, "base_success": 0.10},
	9: {"bonus": 1.10, "base_success": 0.05},
	10: {"bonus": 1.50, "base_success": 0.01}
}

static var _next_uid: int = 1

var instance_id: String = ""
var definition_id: String = ""
var display_name: String = "Equipamento"
var slot: String = "arma" # arma | offhand | elmo | armadura | amuleto | anel
var category: String = "espada"
var level: int = 1
var rank: int = 1 # 0..10
var quality_stars: int = 5 # 1..10 (referencia 85%..120% sobre base material)
var is_excellent: bool = false
var material: String = "aco"
var refinement: int = 0 # 0..10
var base_value: float = 20.0 # dano base ou defesa base
var base_damage_min: float = 14.0
var base_damage_max: float = 26.0
var base_aps: float = 1.0
var native_options: Array[Dictionary] = [] # [{stat, value, eligible_for_excellence}]
var sockets: int = 0 # 0..4
var components: Array[Dictionary] = [] # cartas/gemas/fragmentos
var enchantments: Array[Dictionary] = [] # encantamentos elementais locais (NAO dobrados por excelencia)
var local_procs: Array[Dictionary] = [] # ativacoes locais da arma (ex: veneno 10%)
var durability: float = 100.0
var max_durability: float = 100.0
var weight: float = 2.0
var bound: bool = false
var owner_id: String = ""
var location: String = "inventory"
var is_destroyed: bool = false
var is_r0_recoverable: bool = false
var is_world_unique: bool = false # true apenas para R10
var base_price: int = 100
var history: Array[String] = []


static func create(def_id: String, cfg: Dictionary = {}) -> EquipmentInstance:
	var inst := EquipmentInstance.new()
	inst.instance_id = "eq_%d_%d" % [_next_uid, Time.get_ticks_usec() % 1000000]
	_next_uid += 1
	inst.definition_id = def_id
	inst.display_name = str(cfg.get("name", def_id))
	inst.slot = str(cfg.get("slot", "arma"))
	inst.category = str(cfg.get("category", "espada"))
	inst.level = maxi(1, int(cfg.get("level", 1)))
	inst.rank = clampi(int(cfg.get("rank", 1)), 0, 10)
	inst.quality_stars = clampi(int(cfg.get("quality_stars", 5)), 1, 10)
	inst.is_excellent = bool(cfg.get("is_excellent", false))
	inst.material = str(cfg.get("material", "aco"))
	inst.refinement = clampi(int(cfg.get("refinement", 0)), 0, 10)
	inst.base_value = float(cfg.get("base_value", 20.0))
	inst.base_damage_min = float(cfg.get("base_damage_min", inst.base_value * 0.7))
	inst.base_damage_max = float(cfg.get("base_damage_max", inst.base_value * 1.3))
	inst.base_aps = float(cfg.get("base_aps", CombatRules.base_aps_for_category(inst.category)))
	inst.sockets = clampi(int(cfg.get("sockets", 0)), 0, 4)
	inst.weight = float(cfg.get("weight", 2.0))
	inst.base_price = int(cfg.get("base_price", 100))
	inst.is_r0_recoverable = (inst.rank == 0)
	inst.is_world_unique = (inst.rank == 10)
	inst.owner_id = str(cfg.get("owner_id", ""))
	inst.location = str(cfg.get("location", "inventory"))
	inst.durability = float(cfg.get("durability", 100.0))
	inst.max_durability = float(cfg.get("max_durability", 100.0))
	inst.bound = bool(cfg.get("bound", false))
	for opt in cfg.get("native_options", []):
		inst.native_options.append((opt as Dictionary).duplicate(true))
	for comp in cfg.get("components", []):
		inst.components.append((comp as Dictionary).duplicate(true))
	for ench in cfg.get("enchantments", []):
		inst.enchantments.append((ench as Dictionary).duplicate(true))
	for pr in cfg.get("local_procs", []):
		inst.local_procs.append((pr as Dictionary).duplicate(true))
	inst.history.append("Criada instancia %s (R%d +%d)" % [inst.instance_id, inst.rank, inst.refinement])
	return inst


static func get_rank_efficiency(r: int) -> float:
	return float(RANK_TABLE.get(clampi(r, 0, 10), RANK_TABLE[1])["efficiency"])


static func get_safe_limit(r: int) -> int:
	return int(RANK_TABLE.get(clampi(r, 0, 10), RANK_TABLE[1])["safe_limit"])


static func get_refinement_bonus(ref_lvl: int) -> float:
	return float(REFINEMENT_TABLE.get(clampi(ref_lvl, 0, 10), REFINEMENT_TABLE[0])["bonus"])


static func get_base_success_chance(target_ref: int) -> float:
	return float(REFINEMENT_TABLE.get(clampi(target_ref, 1, 10), REFINEMENT_TABLE[10])["base_success"])


## [PROVISORIO] Qualidade de 1-10 estrelas: 85% (1*) ate 120% (10*) sobre a base material.
func get_quality_multiplier() -> float:
	return 0.85 + float(quality_stars - 1) * (0.35 / 9.0)


## Eficiencia total = Eficiencia do Rank + Bonus do Enriquecimento.
## Exemplos do GDD: R6 +7 = 2.00 + 0.65 = 2.65 (265%); R9 +10 = 3.00 + 1.50 = 4.50 (450%).
func get_total_efficiency() -> float:
	if is_destroyed:
		return 0.0
	return get_rank_efficiency(rank) + get_refinement_bonus(refinement)


## Valor estrutural: Base * Qualidade * (EficienciaRank + BonusEnriquecimento).
## Excelencia NAO multiplica dano estrutural!
func compute_structural_value(apply_quality: bool = false) -> float:
	var q_mult := get_quality_multiplier() if apply_quality else 1.0
	return base_value * q_mult * get_total_efficiency()


## Retorna dano min/max estrutural (sem multiplicar por excelencia).
func compute_weapon_damage_range(apply_quality: bool = false) -> Vector2:
	var eff := get_total_efficiency()
	var q_mult := get_quality_multiplier() if apply_quality else 1.0
	return Vector2(base_damage_min * q_mult * eff, base_damage_max * q_mult * eff)


## Soma opcionais nativos (excelencia dobra APENAS os elegiveis) + componentes + encantamentos.
## Nao multiplica cartas, gemas ou encantamentos externos.
func compute_stat_bonuses(apply_quality: bool = false) -> Dictionary:
	var totals := {}
	if is_destroyed:
		return totals

	var struct_val := compute_structural_value(apply_quality)
	if slot == "arma":
		totals["poder_arma"] = struct_val
	elif slot in ["offhand", "elmo", "armadura"]:
		totals["defesa"] = struct_val

	# Opcionais nativos: excelencia dobra linhas nativas elegiveis.
	for opt in native_options:
		var st := str(opt.get("stat", ""))
		var val := float(opt.get("value", 0.0))
		var elig := bool(opt.get("eligible_for_excellence", true))
		if is_excellent and elig:
			val *= 2.0
		if not st.is_empty():
			totals[st] = float(totals.get(st, 0.0)) + val

	# Componentes (cartas, gemas, fragmentos): NUNCA multiplicados por excelencia.
	for comp in components:
		for st in comp.get("stats", {}).keys():
			totals[st] = float(totals.get(st, 0.0)) + float(comp["stats"][st])

	# Encantamentos: NUNCA multiplicados por excelencia.
	for ench in enchantments:
		for st in ench.get("stats", {}).keys():
			totals[st] = float(totals.get(st, 0.0)) + float(ench["stats"][st])

	return totals


func get_display_title() -> String:
	var prefix := "Excelente " if is_excellent else ""
	var state_tag := " [DESTRUÍDO]" if is_destroyed else (" [R0 RECUPERÁVEL]" if is_r0_recoverable and rank == 0 else "")
	return "%s%s R%d +%d%s" % [prefix, display_name, rank, refinement, state_tag]


func record_history(entry: String) -> void:
	history.append(entry)


func to_dict() -> Dictionary:
	return {
		"instance_id": instance_id,
		"definition_id": definition_id,
		"name": display_name,
		"slot": slot,
		"category": category,
		"level": level,
		"rank": rank,
		"quality_stars": quality_stars,
		"is_excellent": is_excellent,
		"material": material,
		"refinement": refinement,
		"base_value": base_value,
		"native_options": native_options.duplicate(true),
		"sockets": sockets,
		"components": components.duplicate(true),
		"enchantments": enchantments.duplicate(true),
		"is_destroyed": is_destroyed,
		"is_r0_recoverable": is_r0_recoverable,
		"is_world_unique": is_world_unique,
		"owner_id": owner_id,
		"location": location
	}
