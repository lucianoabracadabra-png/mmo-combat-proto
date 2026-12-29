class_name AIController
extends RefCounted

## Controlador de IA compartilhando regras fundamentais de EntityState e ActionSystem.
## Suporta 3 arquetipos distintos: MELEE_FIGHTER, RANGED_ATTACKER, SUPPORT.
## Usa percepcao limitada (alcance + LOS) e marcas taticas sem onisciencia.

enum Archetype { MELEE_FIGHTER, RANGED_ATTACKER, SUPPORT }
enum Intent { IDLE, APPROACH, MAINTAIN_RANGE, ATTACK, HEAL_ALLY, PROTECT_ALLY, INTERRUPT_TARGET, RETREAT }

const MARKS := ["FOCAR", "PROTEGER", "CURAR", "INTERROMPER", "CONTROLAR", "RECUAR", "ALERTAR"]

var entity: EntityState = null
var archetype: Archetype = Archetype.MELEE_FIGHTER
var perception_range: float = 22.0
var preferred_range: float = 3.5
var retreat_hp_ratio: float = 0.25
var enabled: bool = true

var threat_table: Dictionary = {} # entity_id -> float
var last_known_positions: Dictionary = {} # entity_id -> Vector3
var last_decision: Dictionary = {}


func _init(p_entity: EntityState, p_archetype: Archetype = Archetype.MELEE_FIGHTER) -> void:
	entity = p_entity
	archetype = p_archetype
	match archetype:
		Archetype.MELEE_FIGHTER:
			preferred_range = 3.5
			retreat_hp_ratio = 0.15
		Archetype.RANGED_ATTACKER:
			preferred_range = 14.0
			retreat_hp_ratio = 0.30
		Archetype.SUPPORT:
			preferred_range = 12.0
			retreat_hp_ratio = 0.35


func add_threat(source_id: String, amount: float) -> void:
	threat_table[source_id] = float(threat_table.get(source_id, 0.0)) + amount


func can_perceive(my_pos: Vector3, other: EntityState, other_pos: Vector3, has_los: bool = true) -> bool:
	if other == null or other == entity:
		return false
	if my_pos.distance_to(other_pos) > perception_range:
		return false
	if not has_los:
		return false
	last_known_positions[other.entity_id] = other_pos
	return true


## Avalia mundo visivel e decide intencao tatica (nao usa apenas distancia!).
## candidates: Array[Dictionary] -> { "entity": EntityState, "pos": Vector3, "los": bool, "is_casting": bool }
func evaluate(my_pos: Vector3, candidates: Array[Dictionary]) -> Dictionary:
	if not enabled or entity == null or not entity.is_alive():
		last_decision = {"intent": Intent.IDLE, "target": null, "reason": "DISABLED_OR_DEAD"}
		return last_decision

	# Marca RECUAR ou HP critico
	if entity.tactical_mark == &"RECUAR" or (entity.hp / maxf(1.0, entity.max_hp) <= retreat_hp_ratio and archetype != Archetype.MELEE_FIGHTER):
		last_decision = {"intent": Intent.RETREAT, "target": null, "reason": "RETREAT_LOW_HP_OR_MARK"}
		return last_decision

	var visible_allies: Array[Dictionary] = []
	var visible_hostiles: Array[Dictionary] = []

	for c in candidates:
		var other: EntityState = c.get("entity", null)
		var pos: Vector3 = c.get("pos", Vector3.ZERO)
		var has_los := bool(c.get("los", true))
		if not can_perceive(my_pos, other, pos, has_los):
			continue
		if entity.is_ally_of(other):
			visible_allies.append(c)
		elif entity.is_hostile_to(other) and other.is_alive():
			visible_hostiles.append(c)

	# 1. Arquetipo SUPPORT: prioriza cura de aliados feridos / marca CURAR / PROTEGER
	if archetype == Archetype.SUPPORT:
		var hurt_ally := _pick_most_urgent_ally(visible_allies)
		if hurt_ally != null:
			last_decision = {"intent": Intent.HEAL_ALLY, "target": hurt_ally, "reason": "SUPPORT_HEAL_URGENT_ALLY"}
			return last_decision
		var protect_ally := _find_marked(visible_allies, &"PROTEGER")
		if protect_ally != null:
			last_decision = {"intent": Intent.PROTECT_ALLY, "target": protect_ally, "reason": "SUPPORT_PROTECT_MARK"}
			return last_decision

	# 2. Busca alvo hostil usando pontuacao multicriterio (ameaca + marca + conjuracao + distancia)
	var target_entry := _pick_best_hostile_entry(my_pos, visible_hostiles)
	if target_entry.is_empty():
		last_decision = {"intent": Intent.IDLE, "target": null, "reason": "NO_VISIBLE_HOSTILE"}
		return last_decision

	var target: EntityState = target_entry["entity"]
	var t_pos: Vector3 = target_entry["pos"]
	var dist := my_pos.distance_to(t_pos)

	if bool(target_entry.get("is_casting", false)) and target.tactical_mark == &"INTERROMPER":
		last_decision = {"intent": Intent.INTERRUPT_TARGET, "target": target, "distance": dist, "reason": "MARK_INTERRUPT_CAST"}
		return last_decision

	if archetype == Archetype.RANGED_ATTACKER and dist < preferred_range * 0.45:
		last_decision = {"intent": Intent.MAINTAIN_RANGE, "target": target, "distance": dist, "reason": "RANGED_KITE_BACK"}
		return last_decision

	if dist > preferred_range:
		last_decision = {"intent": Intent.APPROACH, "target": target, "distance": dist, "reason": "CLOSE_TO_RANGE"}
		return last_decision

	last_decision = {"intent": Intent.ATTACK, "target": target, "distance": dist, "reason": "HOSTILE_SCORE_WINNER"}
	return last_decision


func _pick_most_urgent_ally(allies: Array[Dictionary]) -> EntityState:
	var best: EntityState = null
	var best_score := 0.0
	for a in allies:
		var e: EntityState = a["entity"]
		var missing_ratio := 1.0 - (e.hp / maxf(1.0, e.max_hp))
		var mark_bonus := 0.5 if e.tactical_mark == &"CURAR" else 0.0
		var score := missing_ratio + mark_bonus
		if (missing_ratio >= 0.25 or mark_bonus > 0.0) and score > best_score:
			best_score = score
			best = e
	return best


func _find_marked(entries: Array[Dictionary], mark: StringName) -> EntityState:
	for a in entries:
		var e: EntityState = a["entity"]
		if e.tactical_mark == mark:
			return e
	return null


func _pick_best_hostile_entry(my_pos: Vector3, hostiles: Array[Dictionary]) -> Dictionary:
	var best_entry := {}
	var best_score := -9999.0
	for h in hostiles:
		var e: EntityState = h["entity"]
		var pos: Vector3 = h["pos"]
		var dist := maxf(0.5, my_pos.distance_to(pos))
		var threat := float(threat_table.get(e.entity_id, 0.0))
		var score := threat * 1.2 + (20.0 / dist)
		if e.tactical_mark == &"FOCAR":
			score += 120.0
		elif e.tactical_mark == &"INTERROMPER" and bool(h.get("is_casting", false)):
			score += 150.0
		elif e.tactical_mark == &"CONTROLAR":
			score += 80.0
		# Nao depende exclusivamente da distancia: conjuradores/suportes recebem peso tatico
		if bool(h.get("is_casting", false)):
			score += 35.0
		if archetype == Archetype.RANGED_ATTACKER and (e.hp / maxf(1.0, e.max_hp)) < 0.35:
			score += 30.0 # Finaliza alvo ferido
		if score > best_score:
			best_score = score
			best_entry = h
	return best_entry
