extends Node

## Autoload singleton that loads res://data/classes_tree.json and validates stat budgets.

const CLASSES_PATH := "res://data/classes_tree.json"

var raw_data: Dictionary = {}
var templates: Dictionary = {}
var roots: Dictionary = {}
var secondaries: Dictionary = {}
var specializations: Dictionary = {}
var validation_errors: Array[String] = []


func _ready() -> void:
	load_classes_tree()


func load_classes_tree(path: String = CLASSES_PATH) -> bool:
	validation_errors.clear()
	roots.clear()
	secondaries.clear()
	specializations.clear()

	if not FileAccess.file_exists(path):
		validation_errors.append("Missing classes file: %s" % path)
		push_error(validation_errors[-1])
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		validation_errors.append("Failed to open classes file: %s" % path)
		push_error(validation_errors[-1])
		return false

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		validation_errors.append("Invalid JSON root in %s" % path)
		push_error(validation_errors[-1])
		return false

	raw_data = parsed
	templates = raw_data.get("templates", {})

	var budgets: Dictionary = templates.get("stat_budgets", {})
	var root_max: int = int(budgets.get("root_max", 100))
	var sec_max: int = int(budgets.get("secondary_max", 140))
	var spec_max: int = int(budgets.get("specialization_max", 180))

	for r in raw_data.get("roots", []):
		var r_id: String = str(r.get("id", ""))
		if r_id.is_empty():
			validation_errors.append("Root entry missing id")
			continue
		var total: int = _sum_stats(r.get("base_stats", {}))
		if total > root_max:
			validation_errors.append("Root '%s' exceeds budget (%d > %d)" % [r_id, total, root_max])
		roots[r_id] = r

	for s in raw_data.get("secondaries", []):
		var s_id: String = str(s.get("id", ""))
		var r_id: String = str(s.get("root_id", ""))
		if s_id.is_empty() or not roots.has(r_id):
			validation_errors.append("Secondary '%s' has invalid root_id '%s'" % [s_id, r_id])
			continue
		var total: int = _sum_stats(s.get("total_stats", {}))
		if total > sec_max:
			validation_errors.append("Secondary '%s' exceeds budget (%d > %d)" % [s_id, total, sec_max])
		secondaries[s_id] = s

	for sp in raw_data.get("specializations", []):
		var sp_id: String = str(sp.get("id", ""))
		var s_id: String = str(sp.get("secondary_id", ""))
		var r_id: String = str(sp.get("root_id", ""))
		if sp_id.is_empty() or not secondaries.has(s_id) or not roots.has(r_id):
			validation_errors.append("Specialization '%s' has invalid parent refs" % sp_id)
			continue
		var total: int = _sum_stats(sp.get("total_stats", {}))
		if total > spec_max:
			validation_errors.append("Specialization '%s' exceeds budget (%d > %d)" % [sp_id, total, spec_max])
		specializations[sp_id] = sp

	if not validation_errors.is_empty():
		for err in validation_errors:
			push_warning("[ClassRegistry] " + err)
	return validation_errors.is_empty()


func _sum_stats(stats: Dictionary) -> int:
	var total := 0
	for k in stats.keys():
		total += int(stats[k])
	return total


func get_root(root_id: String) -> Dictionary:
	return roots.get(root_id, {})


func get_secondary(secondary_id: String) -> Dictionary:
	return secondaries.get(secondary_id, {})


func get_specialization(spec_id: String) -> Dictionary:
	return specializations.get(spec_id, {})


func get_secondaries_for_root(root_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for s in secondaries.values():
		if s.get("root_id", "") == root_id:
			result.append(s)
	return result


func get_specializations_for_secondary(secondary_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for sp in specializations.values():
		if sp.get("secondary_id", "") == secondary_id:
			result.append(sp)
	return result


func validate_build(root_id: String, secondary_id: String, spec_id: String) -> bool:
	if not roots.has(root_id):
		return false
	if not secondary_id.is_empty():
		var sec: Dictionary = secondaries.get(secondary_id, {})
		if sec.is_empty() or sec.get("root_id", "") != root_id:
			return false
	if not spec_id.is_empty():
		var sp: Dictionary = specializations.get(spec_id, {})
		if sp.is_empty() or sp.get("secondary_id", "") != secondary_id or sp.get("root_id", "") != root_id:
			return false
	return true


func calculate_stats(root_id: String, secondary_id: String = "", spec_id: String = "", item_bonuses: Dictionary = {}) -> Dictionary:
	var base: Dictionary = {"hp": 10, "atk": 10, "def": 10, "spd": 10, "arc": 10, "cdr": 0.0}
	if not spec_id.is_empty() and specializations.has(spec_id):
		var sp_stats: Dictionary = specializations[spec_id].get("total_stats", {})
		for k in sp_stats.keys():
			base[k] = sp_stats[k]
	elif not secondary_id.is_empty() and secondaries.has(secondary_id):
		var s_stats: Dictionary = secondaries[secondary_id].get("total_stats", {})
		for k in s_stats.keys():
			base[k] = s_stats[k]
	elif roots.has(root_id):
		var r_stats: Dictionary = roots[root_id].get("base_stats", {})
		for k in r_stats.keys():
			base[k] = r_stats[k]

	for k in item_bonuses.keys():
		base[k] = float(base.get(k, 0.0)) + float(item_bonuses[k])
	return base
