extends Node

## Autoload: holds current run state, selected 8-20-60 build, progression, gold, and telemetry.

var selected_root_id: String = "mago"
var selected_class_id: String = "elementalista"
var selected_spec_id: String = "arquiteto_de_superficies"

var level: int = 1
var exp: int = 0
var gold: int = 100
var current_wave: int = 0
var in_combat: bool = false
var endless_mode: bool = false
var difficulty: DifficultyConfig.Mode = DifficultyConfig.Mode.NORMAL

var total_damage_dealt: float = 0.0
var total_healing_done: float = 0.0
var total_reactions: int = 0
var total_interrupts: int = 0
var total_kills: int = 0

var equipment_bonuses: Dictionary = {}
var set_bonuses: Dictionary = {}
var active_special_affixes: Array[Dictionary] = []
var combat_buffs: Dictionary = {}


func reset_run() -> void:
	level = 1
	exp = 0
	gold = 100
	current_wave = 0
	in_combat = false
	endless_mode = false
	total_damage_dealt = 0.0
	total_healing_done = 0.0
	total_reactions = 0
	total_interrupts = 0
	total_kills = 0
	equipment_bonuses.clear()
	set_bonuses.clear()
	active_special_affixes.clear()
	combat_buffs.clear()
	EventBus.gold_changed.emit(gold)
	EventBus.exp_changed.emit(level, exp, CombatMath.xp_for_level(level))


func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	EventBus.gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.gold_changed.emit(gold)
	return true


func add_exp(amount: int) -> void:
	exp += amount
	var needed := CombatMath.xp_for_level(level)
	while exp >= needed:
		exp -= needed
		level += 1
		needed = CombatMath.xp_for_level(level)
		EventBus.status_message.emit("Nível %d alcançado! (+12%% HP, +4 Poder, +3 Defesa)" % level)
	EventBus.exp_changed.emit(level, exp, needed)
	get_tree().call_group(&"player", &"recalculate_vitals", false)


func get_computed_player_stats() -> Dictionary:
	var cls := DataDB.get_class_data(selected_class_id)
	var sp := DataDB.get_spec(selected_spec_id)
	var base: Dictionary = cls.get("base_stats", {})

	var vida_max := float(base.get("vida_max", 180)) * pow(1.12, float(level - 1))
	var poder := float(base.get("poder", 25)) + 4.0 * float(level - 1)
	var defesa := float(base.get("defesa", 20)) + 3.0 * float(level - 1)
	var critico := float(base.get("critico", 10))
	var aceleracao := float(base.get("aceleracao", 10))
	var velocidade := float(base.get("velocidade", 6.8))

	var mods: Dictionary = sp.get("stat_mods", {})
	vida_max *= (1.0 + float(mods.get("vida_max_pct", 0.0)))
	poder *= (1.0 + float(mods.get("poder_pct", 0.0)))
	defesa += float(mods.get("defesa_flat", 0.0))
	critico += float(mods.get("critico_flat", 0.0))
	aceleracao += float(mods.get("aceleracao_flat", 0.0))

	var all_pct := float(equipment_bonuses.get("todos_atributos_base_pct", 0.0)) / 100.0
	vida_max = (vida_max + float(equipment_bonuses.get("vida_max", 0.0))) * (1.0 + all_pct)
	poder = (poder + float(equipment_bonuses.get("poder", 0.0))) * (1.0 + float(equipment_bonuses.get("poder_pct", 0.0)) / 100.0 + all_pct)
	defesa = (defesa + float(equipment_bonuses.get("defesa", 0.0))) * (1.0 - float(equipment_bonuses.get("defesa_pct_penalty", 0.0)) / 100.0 + all_pct)
	critico += float(equipment_bonuses.get("critico", 0.0)) + float(equipment_bonuses.get("chance_crit_pct", 0.0))
	aceleracao = (aceleracao + float(equipment_bonuses.get("aceleracao", 0.0))) * (1.0 + all_pct)
	velocidade *= (1.0 + float(equipment_bonuses.get("velocidade_mov_pct", 0.0)) / 100.0)
	velocidade += float(equipment_bonuses.get("velocidade", 0.0))

	poder *= 1.0 + float(combat_buffs.get("power_pct", 0.0)) + float(equipment_bonuses.get("roubo_e_poder_pct", 0.0)) / 100.0
	aceleracao += float(combat_buffs.get("haste", 0.0)) * 100.0

	var out := {}
	for key in equipment_bonuses.keys():
		out[key] = float(equipment_bonuses[key])
	out["roubo_vida_pct"] = float(out.get("roubo_vida_pct", 0.0)) + float(out.get("roubo_e_poder_pct", 0.0))
	out.merge({
		"vida_max": maxf(50.0, vida_max),
		"poder": maxf(5.0, poder),
		"defesa": maxf(0.0, defesa),
		"critico": critico,
		"aceleracao": maxf(0.0, aceleracao),
		"velocidade": maxf(2.5, velocidade),
		"raio_superficie_pct": float(mods.get("raio_superficie_pct", 0.0)) + float(equipment_bonuses.get("raio_terreno_pct", 0.0)) / 100.0,
		"dano_final_pct": float(equipment_bonuses.get("dano_final_pct", 0.0)),
		"reducao_custo_pct": float(equipment_bonuses.get("reducao_custo_pct", 0.0)),
		"custo_recurso_pct": float(equipment_bonuses.get("custo_recurso_pct", 0.0)),
		"recurso_max_bonus": float(equipment_bonuses.get("recurso_max", 0.0)),
		"recurso_regen_bonus": float(equipment_bonuses.get("recurso_regen", 0.0))
	}, true)
	return out
