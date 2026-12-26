extends Node

## Autoload: holds current run state, selected build, progression, gold, and balance telemetry.

var selected_class_id: String = "elementalista"
var selected_spec_id: String = "arquiteto_superficies"

var level: int = 1
var exp: int = 0
var gold: int = 100
var current_wave: int = 0
var in_combat: bool = false
var endless_mode: bool = false

var total_damage_dealt: float = 0.0
var total_healing_done: float = 0.0
var total_reactions: int = 0
var total_interrupts: int = 0
var total_kills: int = 0

var equipment_bonuses: Dictionary = {}
var set_bonuses: Dictionary = {}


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

	vida_max += float(equipment_bonuses.get("vida_max", 0.0))
	poder += float(equipment_bonuses.get("poder", 0.0))
	defesa += float(equipment_bonuses.get("defesa", 0.0))
	critico += float(equipment_bonuses.get("critico", 0.0))
	aceleracao += float(equipment_bonuses.get("aceleracao", 0.0))
	velocidade += float(equipment_bonuses.get("velocidade", 0.0))

	return {
		"vida_max": vida_max,
		"poder": poder,
		"defesa": defesa,
		"critico": critico,
		"aceleracao": aceleracao,
		"velocidade": velocidade,
		"raio_superficie_pct": float(mods.get("raio_superficie_pct", 0.0))
	}
