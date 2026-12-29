extends PanelContainer

## Painel interno de ferramentas de desenvolvimento [F1] - separado da progressao legitima.

var _info_label: Label = null
var _log_label: Label = null
var _rank_val: int = 6
var _ref_val: int = 7
var _preview: Window


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(440, 420)
	_build_ui()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	var title := Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text = "DEV TOOLS [F1] — Cidades Perdidas (Separado da progressão)"
	vbox.add_child(title)

	var row1 := HFlowContainer.new()
	var btn_ref := Button.new()
	btn_ref.text = "Simular R%d +%d" % [_rank_val, _ref_val]
	btn_ref.pressed.connect(func() -> void:
		var eq := EquipmentInstance.create("dev_sword", {"name": "Espada Dev", "rank": _rank_val, "refinement": _ref_val, "base_value": 100.0})
		_info_label.text = "%s\nEficiência: %.0f%% | Valor estrutural: %.1f" % [eq.get_display_title(), eq.get_total_efficiency() * 100.0, eq.compute_structural_value()]
	)
	row1.add_child(btn_ref)

	var btn_cycle_ref := Button.new()
	btn_cycle_ref.text = "Próx. +Ref"
	btn_cycle_ref.pressed.connect(func() -> void:
		_ref_val = (_ref_val + 1) % 11
		btn_ref.text = "Simular R%d +%d" % [_rank_val, _ref_val]
	)
	row1.add_child(btn_cycle_ref)

	var btn_diff := Button.new()
	btn_diff.name = "DifficultyButton"
	btn_diff.text = "Próximos inimigos: " + str(DifficultyConfig.get_config(GameState.difficulty)["name"])
	btn_diff.pressed.connect(func() -> void:
		GameState.difficulty = ((GameState.difficulty + 1) % 3) as DifficultyConfig.Mode
		btn_diff.text = "Próximos inimigos: " + str(DifficultyConfig.get_config(GameState.difficulty)["name"])
	)
	row1.add_child(btn_diff)
	vbox.add_child(row1)

	var row2 := HFlowContainer.new()
	var btn_showcase := Button.new()
	btn_showcase.name = "ShowcaseButton"
	btn_showcase.text = "Abrir Vitrine +0..+10"
	btn_showcase.pressed.connect(func() -> void:
		if is_instance_valid(_preview):
			_preview.grab_focus()
			return
		_preview = Window.new()
		_preview.title = "Enriquecimento · A arena continua ativa"
		_preview.own_world_3d = true
		_preview.size = Vector2i(960, 540)
		_preview.close_requested.connect(_preview.queue_free)
		add_child(_preview)
		_preview.add_child(preload("res://scenes/dev/enrichment_showcase.tscn").instantiate())
		_preview.popup_centered()
	)
	row2.add_child(btn_showcase)

	var btn_attrs := Button.new()
	btn_attrs.text = "Inspecionar 9 Atributos"
	btn_attrs.pressed.connect(_show_player_attrs)
	row2.add_child(btn_attrs)

	var btn_log := Button.new()
	btn_log.text = "Atualizar CombatLog"
	btn_log.pressed.connect(func() -> void:
		_log_label.text = CombatLog.get_recent_text(12) if CombatLog != null else "(sem log)"
	)
	row2.add_child(btn_log)
	vbox.add_child(row2)

	_info_label = Label.new()
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.text = "Clique em um botão acima para inspecionar atributos, fórmulas ou equipamentos."
	vbox.add_child(_info_label)

	var log_title := Label.new()
	log_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text = "=== Combat Log Detalhado ==="
	vbox.add_child(log_title)

	_log_label = Label.new()
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.text = "(aguardando ações de combate)"
	vbox.add_child(_log_label)


func _show_player_attrs() -> void:
	var players := get_tree().get_nodes_in_group(&"player")
	if players.is_empty() or players[0].get("entity_state") == null:
		_info_label.text = "Nenhum jogador ativo com EntityState."
		return
	var es: EntityState = players[0].entity_state
	var insp := es.attributes.get_full_inspection()
	var lines: Array[String] = ["Pontos gastos: %d (Conv. rest: %d | Transc. rest: %d)" % [insp["spent_points"], insp["remaining_conventional"], insp["remaining_transcendent"]]]
	for s in AttributeSystem.STATS:
		var b: Dictionary = insp["stats"][s]
		lines.append("%s (%s): Nat %d + Eq %.1f + Buff %.1f - Pen %.1f = %.1f" % [s, b["label"], b["natural"], b["equipment"], b["temp_buffs"], b["penalties"], b["total"]])
	var st := es.get_stats()
	lines.append("HardDEF=%.1f | SoftDEF=%.1f | SoftMDEF=%.1f | GCD=%.2fs | Downed=%.1fs" % [st["hard_def"], st["soft_def"], st["soft_mdef"], st["gcd"], st["downed_time"]])
	_info_label.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F1:
		visible = not visible
		if visible:
			_show_player_attrs()
			_log_label.text = CombatLog.get_recent_text(10) if CombatLog != null else ""
