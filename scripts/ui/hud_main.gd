extends CanvasLayer

## Main 3D Arena HUD: Vitals, Target Frame, Cast Bar, Action Bar [A][1-5], Wave/Market/Inventory/Telemetry.

@onready var hp_bar: ProgressBar = $TopLeft/HPBar
@onready var res_bar: ProgressBar = $TopLeft/ResBar
@onready var stats_label: Label = $TopLeft/StatsLabel
@onready var target_label: Label = $TopCenter/TargetLabel
@onready var cast_bar: ProgressBar = $TopCenter/CastBar
@onready var wave_label: Label = $TopRight/WaveLabel
@onready var gold_label: Label = $TopRight/GoldLabel
@onready var start_wave_btn: Button = $TopRight/StartWaveBtn
@onready var status_label: Label = $BottomCenter/StatusLabel
@onready var skill_bar: HBoxContainer = $BottomCenter/SkillBar
@onready var market_panel: PanelContainer = $MarketPanel
@onready var market_list: VBoxContainer = $MarketPanel/VBox/OffersBox
@onready var reroll_btn: Button = $MarketPanel/VBox/RerollBtn
@onready var inv_panel: PanelContainer = $InventoryPanel
@onready var inv_label: Label = $InventoryPanel/VBox/InvLabel
@onready var backpack_box: VBoxContainer = $InventoryPanel/VBox/Scroll/BackpackBox
@onready var telemetry_panel: PanelContainer = $TelemetryPanel
@onready var telemetry_label: Label = $TelemetryPanel/VBox/TelemetryLabel
@onready var floating_layer: Control = $FloatingTextLayer

var _wave_mgr: WaveManager = null
var _inv_sys: InventorySys = null
var _market_sys: MarketSys = null
var _skill_buttons: Array[Button] = []
var _current_target: Node3D = null


func bind_systems(wave_mgr: WaveManager, inv_sys: InventorySys, market_sys: MarketSys) -> void:
	_wave_mgr = wave_mgr
	_inv_sys = inv_sys
	_market_sys = market_sys
	start_wave_btn.pressed.connect(_on_start_wave_pressed)
	reroll_btn.pressed.connect(func() -> void: _market_sys.reroll())
	_refresh_market()
	_refresh_inventory()
	if GameState.current_wave == 0:
		market_panel.visible = true


func _ready() -> void:
	EventBus.player_vitals_changed.connect(_on_vitals_changed)
	EventBus.target_changed.connect(_on_target_changed)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.heal_applied.connect(func(_source: Node, target: Node, _amount: float) -> void:
		if target == _current_target:
			_update_target_label()
	)
	EventBus.cast_bar_updated.connect(_on_cast_bar_updated)
	EventBus.skill_cooldowns_updated.connect(_on_cooldowns_updated)
	EventBus.gold_changed.connect(func(g: int) -> void: gold_label.text = "Ouro: %d" % g)
	EventBus.exp_changed.connect(func(lv: int, ex: int, need: int) -> void:
		stats_label.text = "Nv.%d (%d/%d EXP)" % [lv, ex, need]
	)
	EventBus.wave_started.connect(func(w: int) -> void:
		wave_label.text = "Onda %d (Em Combate)" % w
		start_wave_btn.disabled = true
		market_panel.visible = false
	)
	EventBus.wave_completed.connect(func(w: int) -> void:
		wave_label.text = "Onda %d Concluída" % w
		start_wave_btn.disabled = false
		start_wave_btn.text = "INICIAR ONDA %d" % (w + 1)
	)
	EventBus.status_message.connect(func(msg: String) -> void: status_label.text = msg)
	EventBus.market_updated.connect(_refresh_market)
	EventBus.inventory_changed.connect(_refresh_inventory)
	EventBus.show_floating_text.connect(_spawn_floating_text)

	for c in skill_bar.get_children():
		if c is Button:
			var slot := _skill_buttons.size()
			c.focus_mode = Control.FOCUS_NONE
			c.clip_text = true
			c.pressed.connect(func() -> void: get_tree().call_group(&"player", &"use_slot", slot))
			_skill_buttons.append(c as Button)

	gold_label.text = "Ouro: %d" % GameState.gold
	stats_label.text = "Nv.%d (0/%d EXP)" % [GameState.level, CombatMath.xp_for_level(GameState.level)]
	cast_bar.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		inv_panel.visible = not inv_panel.visible
	elif event.is_action_pressed("interact") and not GameState.in_combat:
		market_panel.visible = not market_panel.visible
	elif event.is_action_pressed("toggle_telemetry"):
		telemetry_panel.visible = not telemetry_panel.visible
		if telemetry_panel.visible:
			_refresh_telemetry()


func _on_start_wave_pressed() -> void:
	if _wave_mgr != null:
		_wave_mgr.start_next_wave()


func _on_vitals_changed(hp: float, max_hp: float, res: float, max_res: float, res_name: String) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	res_bar.max_value = max_res
	res_bar.value = res
	res_bar.tooltip_text = res_name


func _on_target_changed(target: Node3D) -> void:
	_current_target = target
	_update_target_label()


func _on_damage_dealt(_src: Node, target: Node, _amt: float, _crit: bool, _el: String) -> void:
	if target == _current_target:
		_update_target_label()


func _update_target_label() -> void:
	if _current_target == null or not is_instance_valid(_current_target):
		target_label.text = "Alvo: nenhum (Clique Esq. ou [Tab])"
	else:
		var t_name: String = str(_current_target.get("mob_name")) if _current_target.get("mob_name") != null else String(_current_target.name)
		var t_hp: Variant = _current_target.get("hp")
		var t_max: Variant = _current_target.get("max_hp")
		if t_hp != null and t_max != null:
			target_label.text = "Alvo: %s (%.0f / %.0f HP)" % [t_name, float(t_hp), float(t_max)]
		else:
			target_label.text = "Alvo: %s" % t_name


func _on_cast_bar_updated(ent: Node, spell_name: String, progress: float, active: bool) -> void:
	if ent != null and not ent.is_in_group(&"player"):
		return
	cast_bar.visible = active
	if active:
		cast_bar.value = progress * 100.0
		cast_bar.tooltip_text = spell_name


func _on_cooldowns_updated(cds: Dictionary, gcd_left: float, _gcd_total: float) -> void:
	var cls := DataDB.get_class_data(GameState.selected_class_id)
	var sp := DataDB.get_spec(GameState.selected_spec_id)
	var ids: Array = cls.get("skill_ids", []).duplicate()
	ids.append(str(sp.get("signature_skill_id", "")))
	for i in range(mini(ids.size(), _skill_buttons.size())):
		var sid := str(ids[i])
		var sk := DataDB.get_skill(sid)
		var cd := float(cds.get(sid, 0.0))
		var label := "[%d] %s" % [i + 1, str(sk.get("name", sid))]
		if cd > 0.0:
			label = "%.1fs  %s" % [cd, label]
		elif gcd_left > 0.0 and bool(sk.get("gcd", true)):
			label = "GCD  " + label
		_skill_buttons[i].text = label
		_skill_buttons[i].tooltip_text = "%s\n%s" % [sk.get("name", sid), sk.get("description", "")]


func _format_item_tooltip(item: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("%s [%s] (iLvl %d)" % [str(item.get("name", "Item")), str(item.get("rarity_name", "Comum")), int(item.get("ilvl", 1))])
	var imp: Dictionary = item.get("implicit", {})
	if not imp.is_empty():
		lines.append("Implícito: +%s %s" % [str(imp.get("value", 0)), str(imp.get("stat", ""))])
	for af in item.get("affixes", []):
		lines.append("[T%d] %s" % [int(af.get("tier", 1)), str(af.get("label", ""))])
	var sid := str(item.get("set_id", ""))
	if not sid.is_empty():
		var sdata := DataDB.get_set_data(sid)
		lines.append("Conjunto: %s" % str(sdata.get("name", sid)))
	return "\n".join(lines)


func _refresh_market() -> void:
	if _market_sys == null:
		return
	for c in market_list.get_children():
		c.queue_free()
	reroll_btn.text = "Reroll (%d Ouro)" % _market_sys.get_reroll_cost()
	for i in range(_market_sys.offers.size()):
		var offer := _market_sys.offers[i]
		var item: Dictionary = offer.get("item", {})
		var row := HBoxContainer.new()
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = _format_item_tooltip(item)
		var col_hex := str(item.get("color_hex", "#FFFFFF"))
		btn.add_theme_color_override("font_color", Color.from_string(col_hex, Color.WHITE))
		var idx := i
		if bool(offer.get("sold", false)):
			btn.text = "[VENDIDO] " + str(item.get("name", ""))
			btn.disabled = true
		else:
			btn.text = "%s (%s) - %d Ouro" % [str(item.get("name", "")), str(item.get("rarity_name", item.get("rarity", ""))), int(offer.get("price", 0))]
			btn.pressed.connect(func() -> void: _market_sys.buy_offer(idx, _inv_sys))
		row.add_child(btn)

		var lock_btn := Button.new()
		lock_btn.text = "🔒" if bool(offer.get("locked", false)) else "🔓"
		lock_btn.disabled = bool(offer.get("sold", false))
		lock_btn.pressed.connect(func() -> void: _market_sys.toggle_lock(idx))
		row.add_child(lock_btn)
		market_list.add_child(row)


func _refresh_inventory() -> void:
	if _inv_sys == null:
		return
	var lines: Array[String] = ["=== Equipado ==="]
	for slot in InventorySys.EQUIP_SLOTS:
		var it: Dictionary = _inv_sys.equipped.get(slot, {})
		lines.append("%s: %s" % [slot.capitalize(), str(it.get("name", "(vazio)"))])
	lines.append("\n=== Mochila (%d/20) - Clique p/ Equipar ===" % _inv_sys.backpack.size())
	inv_label.text = "\n".join(lines)

	for c in backpack_box.get_children():
		c.queue_free()
	for i in range(_inv_sys.backpack.size()):
		var it := _inv_sys.backpack[i]
		var row := HBoxContainer.new()
		var eq_btn := Button.new()
		eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq_btn.text = "%s [%s]" % [str(it.get("name", "Item")), str(it.get("slot", ""))]
		var idx := i
		eq_btn.pressed.connect(func() -> void: _inv_sys.equip_from_backpack(idx))
		row.add_child(eq_btn)

		var sell_btn := Button.new()
		sell_btn.text = "$%d" % int(round(float(it.get("base_price", 40)) * 0.40))
		sell_btn.pressed.connect(func() -> void: _inv_sys.sell_from_backpack(idx))
		row.add_child(sell_btn)
		backpack_box.add_child(row)


func _refresh_telemetry() -> void:
	telemetry_label.text = (
		"=== Telemetria da Run ===\n"
		+ "Onda Atual: %d\n"
		+ "Dano Total: %.0f\n"
		+ "Cura Total: %.0f\n"
		+ "Abates: %d\n"
		+ "Reações Elementais: %d\n"
		+ "Interrupções: %d"
	) % [
		GameState.current_wave,
		GameState.total_damage_dealt,
		GameState.total_healing_done,
		GameState.total_kills,
		GameState.total_reactions,
		GameState.total_interrupts
	]


func _spawn_floating_text(world_pos: Vector3, text: String, color: Color) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(world_pos):
		return
	var screen_pos := cam.unproject_position(world_pos)
	var lbl := Label.new()
	lbl.text = text
	lbl.modulate = color
	lbl.position = screen_pos
	floating_layer.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", screen_pos.y - 36.0, 0.75)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.75)
	tw.tween_callback(lbl.queue_free)
