extends Control

## Boot -> 8 Roots -> 20 Classes -> 60 Specializations -> JOGAR menu.

@onready var root_list: ItemList = $Panel/VBox/Columns/RootCol/RootList
@onready var class_list: ItemList = $Panel/VBox/Columns/ClassCol/ClassList
@onready var spec_list: ItemList = $Panel/VBox/Columns/SpecCol/SpecList
@onready var info_label: Label = $Panel/VBox/Columns/InfoCol/InfoLabel
@onready var play_btn: Button = $Panel/VBox/PlayButton

var _roots: Array = []
var _classes: Array[Dictionary] = []
var _specs: Array[Dictionary] = []


func _ready() -> void:
	_roots = DataDB.get_all_roots_8()
	root_list.clear()
	for r in _roots:
		root_list.add_item("%s (%s)" % [str(r.get("name", "")), str(r.get("resource_pool", ""))])

	root_list.item_selected.connect(_on_root_selected)
	class_list.item_selected.connect(_on_class_selected)
	spec_list.item_selected.connect(_on_spec_selected)
	play_btn.pressed.connect(_on_play_pressed)

	if not _roots.is_empty():
		root_list.select(0)
		_on_root_selected(0)


func _on_root_selected(idx: int) -> void:
	if idx < 0 or idx >= _roots.size():
		return
	var r: Dictionary = _roots[idx]
	GameState.selected_root_id = str(r.get("id", "mago"))
	_classes = DataDB.get_classes_for_root_8(GameState.selected_root_id)
	class_list.clear()
	for c in _classes:
		class_list.add_item("%s (%.1fm)" % [str(c.get("name", "")), float(c.get("basic_range_m", 14.0))])
	if not _classes.is_empty():
		class_list.select(0)
		_on_class_selected(0)


func _on_class_selected(idx: int) -> void:
	if idx < 0 or idx >= _classes.size():
		return
	var cls: Dictionary = _classes[idx]
	GameState.selected_class_id = str(cls.get("id", ""))
	_specs = DataDB.get_specs_for_class_60(GameState.selected_class_id)
	spec_list.clear()
	for sp in _specs:
		spec_list.add_item("%s [%s]" % [str(sp.get("name", "")), str(sp.get("archetype_mold", "")).capitalize()])
	if not _specs.is_empty():
		spec_list.select(0)
		_on_spec_selected(0)


func _on_spec_selected(idx: int) -> void:
	if idx < 0 or idx >= _specs.size():
		return
	var sp: Dictionary = _specs[idx]
	GameState.selected_spec_id = str(sp.get("id", ""))
	var cls := DataDB.get_class_data(GameState.selected_class_id)
	var axes: Dictionary = sp.get("axes", {})
	var tools: Array = sp.get("tools", [])

	info_label.text = (
		"Raiz: %s\nClasse: %s | Recurso: %s | Alcance: %.1fm\n\n"
		+ "Especialização: %s (%s)\nOrçamento: %d pts\nFerramentas: %s\n\n"
		+ "Eixos:\nFrente %d | Dano %d | Sustento %d\nControle %d | Apoio %d | Invocação %d\n\n"
		+ "%s"
	) % [
		GameState.selected_root_id.capitalize(),
		str(cls.get("name", "")), str(cls.get("resource_name", "")), float(cls.get("range", 14.0)),
		str(sp.get("name", "")), str(sp.get("archetype_mold", "")),
		int(sp.get("budget_total", 250)), ", ".join(tools),
		int(axes.get("frente", 0)), int(axes.get("dano", 0)), int(axes.get("sustento", 0)),
		int(axes.get("controle", 0)), int(axes.get("apoio", 0)), int(axes.get("invocacao", 0)),
		str(sp.get("combat_identity", ""))
	]
	var names: Array[String] = []
	for skill_id in cls.get("skill_ids", []):
		names.append(str(DataDB.get_skill(skill_id).get("name", skill_id)))
	var signature := DataDB.get_skill(str(DataDB.get_spec(GameState.selected_spec_id).get("signature_skill_id", "")))
	info_label.text += "\n\nHabilidades: %s\n[5] %s: %s" % [", ".join(names), signature.get("name", ""), signature.get("description", "")]
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _on_play_pressed() -> void:
	GameState.reset_run()
	get_tree().change_scene_to_file("res://scenes/arena_map.tscn")
