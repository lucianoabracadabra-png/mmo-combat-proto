extends Node

## Autoload: loads all data-driven JSON contracts from res://data/ on boot.

var roots: Array = []
var classes: Dictionary = {}
var specs: Dictionary = {}
var skills: Dictionary = {}
var reactions_config: Dictionary = {}
var monsters: Dictionary = {}
var items_data: Dictionary = {}
var waves_data: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	var cls_doc := _load_json("res://data/classes.json")
	roots = cls_doc.get("roots", [])
	classes = cls_doc.get("classes", {})
	specs = _load_json("res://data/specs.json")
	skills = _load_json("res://data/skills.json")
	reactions_config = _load_json("res://data/reactions.json")
	monsters = _load_json("res://data/monsters.json")
	items_data = _load_json("res://data/items.json")
	waves_data = _load_json("res://data/waves.json")


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[DataDB] Missing file: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("[DataDB] Cannot open file: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[DataDB] Invalid JSON dictionary in: %s" % path)
		return {}
	return parsed


func get_class_data(class_id: String) -> Dictionary:
	return classes.get(class_id, {})


func get_mvp_classes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c in classes.values():
		if bool(c.get("playable_mvp", false)):
			result.append(c)
	return result


func get_specs_for_class(class_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for sp in specs.values():
		if str(sp.get("class_id", "")) == class_id:
			result.append(sp)
	return result


func get_spec(spec_id: String) -> Dictionary:
	return specs.get(spec_id, {})


func get_skill(skill_id: String) -> Dictionary:
	return skills.get(skill_id, {})


func get_monster(monster_id: String) -> Dictionary:
	return monsters.get(monster_id, {})


func get_item(item_id: String) -> Dictionary:
	return items_data.get("items", {}).get(item_id, {})


func get_all_items() -> Dictionary:
	return items_data.get("items", {})


func get_set_data(set_id: String) -> Dictionary:
	return items_data.get("sets", {}).get(set_id, {})


func get_reactions() -> Array:
	return reactions_config.get("reactions", [])


func get_reaction_icd() -> float:
	return float(reactions_config.get("reaction_icd", 0.75))


func get_wave_config(wave_num: int) -> Dictionary:
	var wave_list: Array = waves_data.get("waves", [])
	for w in wave_list:
		if int(w.get("wave", 0)) == wave_num:
			return w
	if wave_list.is_empty():
		return {}
	# Endless fallback using wave 10 or cyclic wave composition
	var template: Dictionary = wave_list[(wave_num - 1) % wave_list.size()].duplicate(true)
	template["wave"] = wave_num
	template["chest"] = (wave_num % 3 == 0)
	return template


func get_endless_scaling() -> Dictionary:
	return waves_data.get("endless_scaling", {})
