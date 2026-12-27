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

# Complete 8-20-60 architecture & 7-tier item system & abilities core
var tree_82060: Dictionary = {}
var roots_8: Dictionary = {}
var classes_20: Dictionary = {}
var specs_60: Dictionary = {}

var item_system: Dictionary = {}
var rarities_by_id: Dictionary = {}
var sets_by_id: Dictionary = {}

var abilities_core: Dictionary = {}
var core_abilities_by_id: Dictionary = {}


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

	_load_8_20_60()
	_load_item_system()
	_load_abilities_core()


func _load_8_20_60() -> void:
	tree_82060 = _load_json("res://data/classes_8_20_60.json")
	roots_8.clear()
	classes_20.clear()
	specs_60.clear()
	for r in tree_82060.get("roots", []):
		roots_8[str(r.get("id", ""))] = r
	for c in tree_82060.get("classes", []):
		classes_20[str(c.get("id", ""))] = c
	for sp in tree_82060.get("specializations", []):
		specs_60[str(sp.get("id", ""))] = sp


func _load_item_system() -> void:
	item_system = _load_json("res://data/items_system.json")
	rarities_by_id.clear()
	sets_by_id.clear()
	for r in item_system.get("rarities", []):
		rarities_by_id[str(r.get("id", ""))] = r
	for s in item_system.get("sets", []):
		sets_by_id[str(s.get("id", ""))] = s


func _load_abilities_core() -> void:
	abilities_core = _load_json("res://data/abilities_core.json")
	core_abilities_by_id.clear()
	for ab in abilities_core.get("abilities", []):
		core_abilities_by_id[str(ab.get("id", ""))] = ab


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


func get_all_roots_8() -> Array:
	return tree_82060.get("roots", [])


func get_classes_for_root_8(root_id: String) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for c in tree_82060.get("classes", []):
		if str(c.get("root_id", "")) == root_id:
			res.append(c)
	return res


func get_specs_for_class_60(class_id: String) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for sp in tree_82060.get("specializations", []):
		if str(sp.get("class_id", "")) == class_id:
			res.append(sp)
	return res


func get_class_data(class_id: String) -> Dictionary:
	if classes.has(class_id):
		return classes[class_id]
	# Fallback synthesis for any of the 20 classes from classes_8_20_60.json
	var c20: Dictionary = classes_20.get(class_id, {})
	if c20.is_empty():
		return {}
	var range_m := float(c20.get("basic_range_m", 14.0))
	var root_id := str(c20.get("root_id", "mago"))
	var template_id := "cavaleiro" if range_m <= 5.0 else ("cacador" if root_id == "arqueiro" else ("invocador" if root_id == "construtor_ocultista" else ("tecelao_tempo" if root_id == "cronista_psiquico" else "elementalista")))
	var tmpl: Dictionary = classes.get(template_id, {}).duplicate(true)
	tmpl["id"] = class_id
	tmpl["root_id"] = root_id
	tmpl["name"] = str(c20.get("name", class_id))
	tmpl["role"] = str(c20.get("primary_function", "Híbrido"))
	tmpl["resource_name"] = str(c20.get("primary_resource", "Recurso"))
	tmpl["range"] = range_m
	return tmpl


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
	if result.is_empty():
		return get_specs_for_class_60(class_id)
	return result


func get_spec(spec_id: String) -> Dictionary:
	if specs.has(spec_id):
		return specs[spec_id]
	return specs_60.get(spec_id, {})


func get_skill(skill_id: String) -> Dictionary:
	return skills.get(skill_id, {})


func get_core_ability(ability_id: String) -> Dictionary:
	return core_abilities_by_id.get(ability_id, {})


func get_abilities_meta() -> Dictionary:
	return abilities_core.get("schema_meta", {})


func get_monster(monster_id: String) -> Dictionary:
	return monsters.get(monster_id, {})


func get_item(item_id: String) -> Dictionary:
	return items_data.get("items", {}).get(item_id, {})


func get_all_items() -> Dictionary:
	return items_data.get("items", {})


func get_rarity(rarity_id: String) -> Dictionary:
	return rarities_by_id.get(rarity_id, {})


func get_set_data(set_id: String) -> Dictionary:
	if sets_by_id.has(set_id):
		return sets_by_id[set_id]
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
	var template: Dictionary = wave_list[(wave_num - 1) % wave_list.size()].duplicate(true)
	template["wave"] = wave_num
	template["chest"] = (wave_num % 3 == 0)
	return template


func get_endless_scaling() -> Dictionary:
	return waves_data.get("endless_scaling", {})
