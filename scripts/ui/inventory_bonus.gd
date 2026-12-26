class_name InventoryBonus
extends PanelContainer

## Inventory panel tracking looted items and summing their stat bonuses.

signal bonuses_updated(totals: Dictionary)

@export var max_slots: int = 12

var items: Array[Dictionary] = []
var _summary_label: Label = null


func _ready() -> void:
	_summary_label = get_node_or_null("VBox/SummaryLabel") as Label
	_refresh_ui()


func add_item(item_data: Dictionary) -> bool:
	if items.size() >= max_slots:
		return false
	items.append(item_data.duplicate(true))
	_refresh_ui()
	emit_signal("bonuses_updated", get_total_bonuses())
	return true


func remove_item(item_id: String) -> bool:
	for i in range(items.size()):
		if str(items[i].get("item_id", "")) == item_id:
			items.remove_at(i)
			_refresh_ui()
			emit_signal("bonuses_updated", get_total_bonuses())
			return true
	return false


func get_total_bonuses() -> Dictionary:
	var totals := {"hp": 0.0, "atk": 0.0, "def": 0.0, "spd": 0.0, "arc": 0.0, "cdr": 0.0}
	for item in items:
		var bonuses: Dictionary = item.get("bonuses", {})
		for k in bonuses.keys():
			totals[k] = float(totals.get(k, 0.0)) + float(bonuses[k])
	return totals


func export_items() -> Array[Dictionary]:
	return items.duplicate(true)


func import_items(saved_items: Array) -> void:
	items.clear()
	for entry in saved_items:
		if typeof(entry) == TYPE_DICTIONARY:
			items.append(entry)
	_refresh_ui()
	emit_signal("bonuses_updated", get_total_bonuses())


func _refresh_ui() -> void:
	if _summary_label == null:
		return
	var totals := get_total_bonuses()
	var lines: Array[String] = ["Inventário (%d/%d)" % [items.size(), max_slots]]
	lines.append("Bônus: HP+%.0f ATK+%.0f DEF+%.0f SPD+%.0f ARC+%.0f CDR+%.0f%%" % [
		totals["hp"], totals["atk"], totals["def"], totals["spd"], totals["arc"], totals["cdr"] * 100.0
	])
	for item in items:
		lines.append("• " + str(item.get("name", item.get("item_id", "Item"))))
	_summary_label.text = "\n".join(lines)
