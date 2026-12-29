class_name EntityState
extends Node

## Estado independente por entidade (jogador, aliado, mercenario, pet ou inimigo).
## Elimina contaminacao por estado global compartilhado entre personagens.

enum LifeState { ALIVE, DOWNED, BEING_RESCUED, DEAD, RESURRECTING }
enum StackRule { REPLACE, REFRESH, STACK, INDEPENDENT }

signal vitals_changed(entity: EntityState)
signal life_state_changed(entity: EntityState, new_state: LifeState)
signal died_once(entity: EntityState, killer: EntityState)
signal effect_applied(entity: EntityState, effect: Dictionary)
signal effect_expired(entity: EntityState, effect: Dictionary)

static var _next_entity_uid: int = 1

var entity_id: String = ""
var display_name: String = "Entidade"
var faction: StringName = &"neutral"
var relations: Dictionary = {} # faction -> &"friendly" | &"hostile" | &"neutral"
var controller_type: StringName = &"ai" # &"human" | &"ai"
var tactical_mark: StringName = &"" # FOCAR | PROTEGER | CURAR | INTERROMPER | CONTROLAR | RECUAR | ALERTAR

var attributes: AttributeSystem = null
var class_base_stats: Dictionary = {}
var derived_stats: Dictionary = {}
var _stats_dirty: bool = true

var life_state: LifeState = LifeState.ALIVE
var death_rewarded: bool = false
var downed_timer: float = 0.0
var downed_max_time: float = 20.0
var dragged_by_id: String = ""
var rescued_by_id: String = ""

var hp: float = 100.0
var max_hp: float = 100.0
var sp: float = 100.0
var max_sp: float = 100.0
var resource_name: String = "Recurso"
var resource_mode: String = "spend"
var resource: float = 100.0
var max_resource: float = 100.0
var shield: float = 0.0

var equipment: Dictionary = {
	"main_hand": null,
	"off_hand": null,
	"elmo": null,
	"armadura": null,
	"amuleto": null,
	"anel": null
}
var dual_wield_mastery: bool = false
var inventory_items: Array = []
var inventory_capacity: int = 20
var max_weight: float = 120.0

var known_skills: Array[String] = []
var cooldowns: Dictionary = {}
var gcd_left: float = 0.0
var gcd_total: float = CombatRules.GCD_DEFAULT_SEC
var active_effects: Array[Dictionary] = []
var _effect_icds: Dictionary = {} # effect_id -> last_trigger_sec
var _seen_causal_ids: Dictionary = {} # previne recursao infinita/reflexao circular

var target_entity: EntityState = null
var is_in_combat: bool = false
var exp_points: int = 0
var level: int = 1
var gold: int = 0
var exp_reward: int = 25


func _init(p_name: String = "Entidade", p_faction: StringName = &"neutral", initial_attrs: Dictionary = {}) -> void:
	entity_id = "ent_%d_%d" % [_next_entity_uid, randi() % 99999]
	_next_entity_uid += 1
	display_name = p_name
	faction = p_faction
	attributes = AttributeSystem.new(initial_attrs)
	recompute_derived_stats(true)


func is_hostile_to(other: EntityState) -> bool:
	if other == null or other == self:
		return false
	if relations.has(other.faction):
		return relations[other.faction] == &"hostile"
	return faction != other.faction and faction != &"neutral" and other.faction != &"neutral"


func is_ally_of(other: EntityState) -> bool:
	if other == null:
		return false
	if other == self:
		return true
	if relations.has(other.faction):
		return relations[other.faction] == &"friendly"
	return faction == other.faction


func is_alive() -> bool:
	return life_state == LifeState.ALIVE


func is_downed() -> bool:
	return life_state == LifeState.DOWNED or life_state == LifeState.BEING_RESCUED


func current_weight() -> float:
	var total := 0.0
	for it in inventory_items:
		if it is EquipmentInstance:
			total += (it as EquipmentInstance).weight
	return total


func mark_stats_dirty() -> void:
	_stats_dirty = true


func get_equipment_bonuses() -> Dictionary:
	var totals := {}
	for slot in equipment.keys():
		var eq: Variant = equipment[slot]
		if eq is EquipmentInstance:
			var b := (eq as EquipmentInstance).compute_stat_bonuses(true)
			for k in b.keys():
				totals[k] = float(totals.get(k, 0.0)) + float(b[k])
	return totals


## Recalcula atributos derivados. NUNCA gera cura gratuita ao subir/descer max_hp!
func recompute_derived_stats(reset_vitals_to_full: bool = false) -> void:
	var eq_b := get_equipment_bonuses()
	derived_stats = CombatRules.derive_combat_stats(attributes, eq_b, class_base_stats)
	max_hp = float(derived_stats["max_hp"])
	max_sp = float(derived_stats["max_sp"])
	downed_max_time = float(derived_stats["downed_time"])
	if reset_vitals_to_full:
		hp = max_hp
		sp = max_sp
		resource = 0.0 if resource_mode == "heat" else max_resource
	else:
		# Garantido: equipar/desequipar NAO aumenta hp atual!
		hp = minf(hp, max_hp)
		sp = minf(sp, max_sp)
		resource = clampf(resource, 0.0, max_resource)
	_stats_dirty = false
	vitals_changed.emit(self)


func get_stats() -> Dictionary:
	if _stats_dirty:
		recompute_derived_stats(false)
	return derived_stats


func get_weapon_profile(hand: String = "main_hand") -> Dictionary:
	var eq: Variant = equipment.get(hand, null)
	if eq is EquipmentInstance and not (eq as EquipmentInstance).is_destroyed:
		var w := eq as EquipmentInstance
		var dmg := w.compute_weapon_damage_range(true)
		var is_off := (hand == "off_hand")
		var bonus_aspd := float(get_equipment_bonuses().get("aspd_pct", 0.0)) + float(get_equipment_bonuses().get("aceleracao", 0.0)) * 0.2
		var aps := CombatRules.weapon_attacks_per_sec(
			w.base_aps,
			attributes.get_total("AGI"),
			attributes.get_total("DEX"),
			bonus_aspd,
			is_off and not dual_wield_mastery
		)
		return {
			"hand": hand,
			"instance": w,
			"name": w.display_name,
			"category": w.category,
			"min": dmg.x,
			"max": dmg.y,
			"aps": aps,
			"cooldown": 1.0 / aps,
			"enchantments": w.enchantments,
			"components": w.components,
			"local_procs": w.local_procs
		}
	# Desarmado (mao principal)
	if hand == "main_hand":
		var aps := CombatRules.weapon_attacks_per_sec(1.0, attributes.get_total("AGI"), attributes.get_total("DEX"), 0.0, false)
		return {
			"hand": "main_hand",
			"instance": null,
			"name": "Desarmado",
			"category": "desarmado",
			"min": 4.0,
			"max": 8.0,
			"aps": aps,
			"cooldown": 1.0 / aps,
			"enchantments": [],
			"components": [],
			"local_procs": []
		}
	return {}


func apply_damage(amount: float, source: EntityState = null, allow_downed: bool = false, causal_id: String = "") -> float:
	if life_state == LifeState.DEAD or life_state == LifeState.RESURRECTING:
		return 0.0
	if not causal_id.is_empty() and _seen_causal_ids.has(causal_id):
		return 0.0 # Previne aplicacao duplicada ou reflexao circular com mesma origem causal!
	if not causal_id.is_empty():
		_seen_causal_ids[causal_id] = Time.get_ticks_msec()

	var safe_amt := maxf(0.0, amount)
	var absorbed := minf(shield, safe_amt)
	shield -= absorbed
	var hp_loss := safe_amt - absorbed
	hp = maxf(0.0, hp - hp_loss)
	vitals_changed.emit(self)

	if hp <= 0.0:
		if allow_downed and life_state == LifeState.ALIVE:
			enter_downed()
		else:
			finalize_death(source)
	return hp_loss


func apply_heal(amount: float, _source: EntityState = null) -> float:
	if life_state != LifeState.ALIVE:
		return 0.0 # Nao cura morto/caido sem ressurreicao/resgate!
	var before := hp
	hp = minf(max_hp, hp + maxf(0.0, amount))
	var healed := hp - before
	vitals_changed.emit(self)
	return healed


func enter_downed() -> void:
	if life_state != LifeState.ALIVE:
		return
	life_state = LifeState.DOWNED
	downed_timer = float(get_stats().get("downed_time", 20.0))
	life_state_changed.emit(self, life_state)


func begin_rescue(rescuer: EntityState, in_safe_zone: bool, has_support_skill: bool) -> bool:
	if not is_downed() or rescuer == null or not rescuer.is_alive():
		return false
	if is_in_combat and not in_safe_zone and not has_support_skill:
		return false # Em combate, atendimento e reservado a suporte (ou arrastar ate local seguro).
	rescued_by_id = rescuer.entity_id
	life_state = LifeState.BEING_RESCUED
	life_state_changed.emit(self, life_state)
	return true


func complete_rescue(hp_pct: float = 0.35) -> bool:
	if life_state != LifeState.BEING_RESCUED and life_state != LifeState.DOWNED:
		return false
	life_state = LifeState.ALIVE
	hp = maxf(1.0, max_hp * clampf(hp_pct, 0.05, 1.0))
	rescued_by_id = ""
	dragged_by_id = ""
	life_state_changed.emit(self, life_state)
	vitals_changed.emit(self)
	return true


func finalize_death(killer: EntityState = null) -> bool:
	if life_state == LifeState.DEAD:
		return false
	life_state = LifeState.DEAD
	hp = 0.0
	life_state_changed.emit(self, life_state)
	if not death_rewarded:
		death_rewarded = true
		if killer != null:
			killer.exp_points += exp_reward
		died_once.emit(self, killer)
	return true


func resurrect(hp_pct: float = 0.5) -> bool:
	if life_state != LifeState.DEAD:
		return false
	life_state = LifeState.ALIVE
	hp = maxf(1.0, max_hp * clampf(hp_pct, 0.1, 1.0))
	death_rewarded = false
	life_state_changed.emit(self, life_state)
	vitals_changed.emit(self)
	return true


## Adiciona efeito com origem, duracao, regra de acumulo, ICD e guarda contra recursao infinita.
func add_effect(cfg: Dictionary, stack_rule: StackRule = StackRule.REFRESH) -> bool:
	var eff_id := str(cfg.get("id", "effect"))
	var depth := int(cfg.get("causal_depth", 0))
	if depth > CombatRules.MAX_REFLECTION_DEPTH:
		return false # Bloqueia loop infinito de efeitos/reflexoes!

	var icd := float(cfg.get("icd_sec", 0.0))
	var now_s := Time.get_ticks_msec() / 1000.0
	if icd > 0.0 and (now_s - float(_effect_icds.get(eff_id, -99.0))) < icd:
		return false
	if icd > 0.0:
		_effect_icds[eff_id] = now_s

	var entry := {
		"id": eff_id,
		"kind": str(cfg.get("kind", "buff")), # buff | debuff | dot | hot | shield | cc | elemental
		"source_id": str(cfg.get("source_id", "")),
		"causal_id": str(cfg.get("causal_id", "")),
		"causal_depth": depth,
		"remaining": float(cfg.get("duration", 5.0)),
		"duration": float(cfg.get("duration", 5.0)),
		"tick_interval": float(cfg.get("tick_interval", 1.0)),
		"tick_timer": 0.0,
		"value": float(cfg.get("value", 0.0)),
		"stacks": 1,
		"max_stacks": int(cfg.get("max_stacks", 5)),
		"stat_mods": (cfg.get("stat_mods", {}) as Dictionary).duplicate(true)
	}

	if stack_rule != StackRule.INDEPENDENT:
		for existing in active_effects:
			if str(existing["id"]) == eff_id:
				match stack_rule:
					StackRule.REPLACE:
						existing.merge(entry, true)
					StackRule.REFRESH:
						existing["remaining"] = entry["duration"]
					StackRule.STACK:
						existing["stacks"] = mini(int(existing["max_stacks"]), int(existing["stacks"]) + 1)
						existing["remaining"] = entry["duration"]
				effect_applied.emit(self, existing)
				return true

	active_effects.append(entry)
	if not (entry["stat_mods"] as Dictionary).is_empty():
		for st in entry["stat_mods"].keys():
			attributes.add_modifier(str(st), float(entry["stat_mods"][st]), "temp_buffs", "eff:" + eff_id)
		mark_stats_dirty()
	if entry["kind"] == "shield":
		shield += float(entry["value"])
	effect_applied.emit(self, entry)
	return true


func tick_effects(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if life_state == LifeState.DOWNED:
		downed_timer -= dt
		if downed_timer <= 0.0:
			finalize_death(null)
		return

	gcd_left = maxf(0.0, gcd_left - dt)
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, float(cooldowns[k]) - dt)

	var keep: Array[Dictionary] = []
	for eff in active_effects:
		eff["remaining"] = float(eff["remaining"]) - dt
		if eff["kind"] == "dot" or eff["kind"] == "hot":
			eff["tick_timer"] = float(eff["tick_timer"]) + dt
			var iv := maxf(0.1, float(eff["tick_interval"]))
			if float(eff["tick_timer"]) >= iv:
				eff["tick_timer"] = float(eff["tick_timer"]) - iv
				var amt := float(eff["value"]) * float(eff["stacks"])
				if eff["kind"] == "dot":
					apply_damage(amt, null, false, "%s_tick_%d" % [eff["id"], Time.get_ticks_usec()])
				else:
					apply_heal(amt)
		if float(eff["remaining"]) > 0.0:
			keep.append(eff)
		else:
			if not (eff["stat_mods"] as Dictionary).is_empty():
				attributes.remove_modifiers_by_origin("eff:" + str(eff["id"]))
				mark_stats_dirty()
			effect_expired.emit(self, eff)
	active_effects = keep


func has_effect(eff_id: String) -> bool:
	for eff in active_effects:
		if str(eff["id"]) == eff_id:
			return true
	return false
