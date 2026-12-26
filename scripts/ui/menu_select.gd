extends Control

## Minimal Boot -> Class -> Specialization -> JOGAR menu (GDD Section 1 & 6).

@onready var class_list: ItemList = $Panel/VBox/Columns/ClassCol/ClassList
@onready var spec_list: ItemList = $Panel/VBox/Columns/SpecCol/SpecList
@onready var info_label: Label = $Panel/VBox/Columns/InfoCol/InfoLabel
@onready var play_btn: Button = $Panel/VBox/PlayButton

var _mvp_classes: Array[Dictionary] = []
var _current_specs: Array[Dictionary] = []


func _ready() -> void:
	_mvp_classes = DataDB.get_mvp_classes()
	class_list.clear()
	for c in _mvp_classes:
		class_list.add_item("%s (%s)" % [str(c.get("name", "")), str(c.get("resource_name", ""))])

	class_list.item_selected.connect(_on_class_selected)
	spec_list.item_selected.connect(_on_spec_selected)
	play_btn.pressed.connect(_on_play_pressed)

	if not _mvp_classes.is_empty():
		class_list.select(0)
		_on_class_selected(0)


func _on_class_selected(idx: int) -> void:
	if idx < 0 or idx >= _mvp_classes.size():
		return
	var cls := _mvp_classes[idx]
	GameState.selected_class_id = str(cls.get("id", ""))
	_current_specs = DataDB.get_specs_for_class(GameState.selected_class_id)
	spec_list.clear()
	for sp in _current_specs:
		spec_list.add_item("%s [%s]" % [str(sp.get("name", "")), str(sp.get("archetype_mold", "")).capitalize()])
	if not _current_specs.is_empty():
		spec_list.select(0)
		_on_spec_selected(0)


func _on_spec_selected(idx: int) -> void:
	if idx < 0 or idx >= _current_specs.size():
		return
	var sp := _current_specs[idx]
	GameState.selected_spec_id = str(sp.get("id", ""))
	var cls := DataDB.get_class_data(GameState.selected_class_id)
	var axes: Dictionary = sp.get("axes", {})
	var sig := DataDB.get_skill(str(sp.get("signature_skill_id", "")))

	info_label.text = (
		"Classe: %s (%s)\nRecurso: %s | Alcance: %.1fm\n\n"
		+ "Especialização: %s\nMolde: %s\nAssinatura [5]: %s\n\n"
		+ "Eixos:\nFrente %d | Dano %d | Sustento %d\nControle %d | Apoio %d | Invocação %d"
	) % [
		str(cls.get("name", "")), str(cls.get("role", "")),
		str(cls.get("resource_name", "")), float(cls.get("range", 18.0)),
		str(sp.get("name", "")), str(sp.get("archetype_mold", "")),
		str(sig.get("name", "Assinatura")),
		int(axes.get("frente", 0)), int(axes.get("dano", 0)), int(axes.get("sustento", 0)),
		int(axes.get("controle", 0)), int(axes.get("apoio", 0)), int(axes.get("invocacao", 0))
	]


func _on_play_pressed() -> void:
	GameState.reset_run()
	get_tree().change_scene_to_file("res://scenes/arena_map.tscn")
