class_name AttributeSystem
extends RefCounted

## Sistema dos 9 atributos fundamentais de Cidades Perdidas.
## Organizacao conceitual:
##   STR  INT  LUK
##   AGI  RAC  VIT
##   DEX  PER  VOL
## Formulas de derivacao sao provisorias e centralizadas em CombatRules.

const STATS: Array[String] = ["STR", "AGI", "DEX", "INT", "RAC", "PER", "VIT", "VOL", "LUK"]
const STAT_LABELS := {
	"STR": "Força",
	"AGI": "Agilidade",
	"DEX": "Destreza",
	"INT": "Inteligência",
	"RAC": "Raciocínio",
	"PER": "Percepção",
	"VIT": "Vitalidade",
	"VOL": "Vontade",
	"LUK": "Sorte"
}

const MIN_NATURAL: int = 1
const MAX_NATURAL: int = 99
const COST_1_TO_99: int = 628
const BUDGET_CONVENTIONAL: int = 1273
const BUDGET_TRANSCENDENT: int = 1500

var natural: Dictionary = {}
var equipment: Dictionary = {}
var temp_buffs: Dictionary = {}
var penalties: Dictionary = {}
var _modifier_sources: Dictionary = {} # stat -> Array[Dictionary{origin, amount, kind}]


func _init(initial_natural: Dictionary = {}) -> void:
	for s in STATS:
		natural[s] = clampi(int(initial_natural.get(s, 1)), MIN_NATURAL, MAX_NATURAL)
		equipment[s] = 0.0
		temp_buffs[s] = 0.0
		penalties[s] = 0.0
		_modifier_sources[s] = []


static func step_cost(from_value: int) -> int:
	assert(from_value >= MIN_NATURAL and from_value < MAX_NATURAL)
	return 2 + int(floor(float(from_value - 1) / 10.0))


static func cumulative_cost(target_value: int) -> int:
	var clamped := clampi(target_value, MIN_NATURAL, MAX_NATURAL)
	var total := 0
	for v in range(MIN_NATURAL, clamped):
		total += step_cost(v)
	return total


func set_natural(stat: String, value: int) -> bool:
	if not natural.has(stat):
		return false
	natural[stat] = clampi(value, MIN_NATURAL, MAX_NATURAL)
	return true


func get_natural(stat: String) -> int:
	return int(natural.get(stat, MIN_NATURAL))


func get_total(stat: String) -> float:
	if not natural.has(stat):
		return 0.0
	# Sem teto geral adicional para atributos totais/equipados (GDD Sec. 3).
	return maxf(1.0, float(natural[stat]) + float(equipment[stat]) + float(temp_buffs[stat]) - float(penalties[stat]))


func get_all_totals() -> Dictionary:
	var out := {}
	for s in STATS:
		out[s] = get_total(s)
	return out


func get_spent_points() -> int:
	var total := 0
	for s in STATS:
		total += cumulative_cost(int(natural[s]))
	return total


func fits_budget(is_transcendent: bool = false) -> bool:
	var limit := BUDGET_TRANSCENDENT if is_transcendent else BUDGET_CONVENTIONAL
	return get_spent_points() <= limit


func get_remaining_points(is_transcendent: bool = false) -> int:
	var limit := BUDGET_TRANSCENDENT if is_transcendent else BUDGET_CONVENTIONAL
	return limit - get_spent_points()


func clear_kind(kind: String) -> void:
	for s in STATS:
		if kind == "equipment":
			equipment[s] = 0.0
		elif kind == "temp_buffs":
			temp_buffs[s] = 0.0
		elif kind == "penalties":
			penalties[s] = 0.0
		var kept: Array = []
		for entry in _modifier_sources[s]:
			if str(entry.get("kind", "")) != kind:
				kept.append(entry)
		_modifier_sources[s] = kept


func add_modifier(stat: String, amount: float, kind: String, origin: String) -> void:
	if not natural.has(stat) or is_zero_approx(amount):
		return
	match kind:
		"equipment":
			equipment[stat] = float(equipment[stat]) + amount
		"temp_buffs":
			temp_buffs[stat] = float(temp_buffs[stat]) + amount
		"penalties":
			penalties[stat] = float(penalties[stat]) + absf(amount)
		_:
			return
	_modifier_sources[stat].append({"origin": origin, "amount": amount, "kind": kind})


func remove_modifiers_by_origin(origin: String) -> void:
	for s in STATS:
		var kept: Array = []
		for entry in _modifier_sources[s]:
			if str(entry.get("origin", "")) == origin:
				var amt := float(entry.get("amount", 0.0))
				match str(entry.get("kind", "")):
					"equipment":
						equipment[s] = float(equipment[s]) - amt
					"temp_buffs":
						temp_buffs[s] = float(temp_buffs[s]) - amt
					"penalties":
						penalties[s] = maxf(0.0, float(penalties[s]) - absf(amt))
			else:
				kept.append(entry)
		_modifier_sources[s] = kept


func get_breakdown(stat: String) -> Dictionary:
	if not natural.has(stat):
		return {}
	return {
		"stat": stat,
		"label": STAT_LABELS.get(stat, stat),
		"natural": int(natural[stat]),
		"equipment": float(equipment[stat]),
		"temp_buffs": float(temp_buffs[stat]),
		"penalties": float(penalties[stat]),
		"total": get_total(stat),
		"sources": (_modifier_sources[stat] as Array).duplicate(true)
	}


func get_full_inspection() -> Dictionary:
	var out := {
		"spent_points": get_spent_points(),
		"remaining_conventional": get_remaining_points(false),
		"remaining_transcendent": get_remaining_points(true),
		"stats": {}
	}
	for s in STATS:
		out["stats"][s] = get_breakdown(s)
	return out


func meets_requirements(requirements: Dictionary, use_natural: bool = false) -> bool:
	for stat in requirements.keys():
		var req_val := float(requirements[stat])
		var cur_val := float(get_natural(str(stat))) if use_natural else get_total(str(stat))
		if cur_val < req_val:
			return false
	return true


func check_milestones(stat: String, thresholds: Array[int], use_natural: bool = true) -> Array[int]:
	var unlocked: Array[int] = []
	var val := float(get_natural(stat)) if use_natural else get_total(stat)
	for t in thresholds:
		if val >= float(t):
			unlocked.append(t)
	return unlocked


func duplicate_state() -> AttributeSystem:
	var copy := AttributeSystem.new(natural)
	for s in STATS:
		copy.equipment[s] = float(equipment[s])
		copy.temp_buffs[s] = float(temp_buffs[s])
		copy.penalties[s] = float(penalties[s])
		copy._modifier_sources[s] = (_modifier_sources[s] as Array).duplicate(true)
	return copy
