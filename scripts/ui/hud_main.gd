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
@onready var telemetry_panel: PanelContainer = $TelemetryPanel
@onready var telemetry_label: Label = $TelemetryPanel/VBox/TelemetryLabel
@onready var floating_layer: Control = $FloatingTextLayer

var _wave_mgr: WaveManager = null
var _inv_sys: InventorySys = null
var _market_sys: MarketSys = null
var _skill_buttons: Array[Button] = []


func bind_systems(wave_mgr: WaveManager, inv_sys: InventorySys, market_sys: MarketSys) -> void:
	_wave_mgr = wave_mgr
	_inv_sys = inv_sys
	_market_sys = market_sys
	start_wave_btn.pressed.connect(_on_start_wave_pressed)
	reroll_btn.pressed.connect(func() -> void: _market_sys.reroll())
	_refresh_market()
	_refresh_inventory()


func _ready() -> void:
	EventBus.player_vitals_changed.connect(_on_vitals_changed)
	EventBus.target_changed.connect(_on_target_changed)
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
	if target == null or not is_instance_valid(target):
		target_label.text = "Alvo: nenhum (Clique Esq. ou [Tab])"
	else:
		var t_name := str(target.get("mob_name")) if target.get("mob_name") != null else target.name
		target_label.text = "Alvo: %s" % t_name


func _on_cast_bar_updated(_ent: Node, spell_name: String, progress: float, active: bool) -> void:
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
			label += " (%.1fs)" % cd
		elif gcd_left > 0.0 and bool(sk.get("gcd", true)):
			label += " (GCD)"
		_skill_buttons[i].text = label


func _refresh_market() -> void:
	if _market_sys == null:
		return
	for c in market_list.get_children():
		c.queue_free()
	reroll_btn.text = "Reroll (%d Ouro)" % _market_sys.get_reroll_cost()
	for i in range(_market_sys.offers.size()):
		var offer := _market_sys.offers[i]
		var item: Dictionary = offer.get("item", {})
		var btn := Button.new()
		if bool(offer.get("sold", false)):
			btn.text = "[VENDIDO] " + str(item.get("name", ""))
			btn.disabled = true
		else:
			var lock_tag := " [LOCK]" if bool(offer.get("locked", false)) else ""
			btn.text = "%s (%s) - %d Ouro%s" % [str(item.get("name", "")), str(item.get("rarity", "")), int(offer.get("price", 0)), lock_tag]
			var idx := i
			btn.pressed.connect(func() -> void: _market_sys.buy_offer(idx, _inv_sys))
		market_list.add_child(btn)


func _refresh_inventory() -> void:
	if _inv_sys == null:
		return
	var lines: Array[String] = ["=== Equipado ==="]
	for slot in InventorySys.EQUIP_SLOTS:
		var it: Dictionary = _inv_sys.equipped.get(slot, {})
		lines.append("%s: %s" % [slot.capitalize(), str(it.get("name", "(vazio)"))])
	lines.append("\n=== Mochila (%d/20) ===" % _inv_sys.backpack.size())
	for it in _inv_sys.backpack:
		lines.append("• " + str(it.get("name", "Item")))
	inv_label.text = "\n".join(lines)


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
