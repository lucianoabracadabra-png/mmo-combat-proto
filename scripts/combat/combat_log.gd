extends Node

## Autoload: Registro estruturado de combate para auditar exatamente cada valor de dano/efeito.

signal entry_added(entry: Dictionary)

const MAX_ENTRIES: int = 250

var entries: Array[Dictionary] = []
var enabled: bool = true


func clear() -> void:
	entries.clear()


func record(entry: Dictionary) -> void:
	if not enabled:
		return
	var stamped := entry.duplicate(true)
	stamped["seq"] = entries.size() + 1
	stamped["time_ms"] = Time.get_ticks_msec()
	entries.append(stamped)
	if entries.size() > MAX_ENTRIES:
		entries.pop_front()
	entry_added.emit(stamped)


func record_event(kind: String, message: String, extra: Dictionary = {}) -> void:
	var e := {"kind": kind, "message": message}
	e.merge(extra, true)
	record(e)


func format_entry(e: Dictionary) -> String:
	if e.has("kind"):
		return "[%s] %s" % [str(e["kind"]), str(e.get("message", ""))]
	var outcome := str(e.get("outcome", "HIT"))
	var src := str(e.get("source_name", "?"))
	var tgt := str(e.get("target_name", "?"))
	var act := str(e.get("action_name", "Ataque"))
	var dmg := float(e.get("final_damage", 0.0))
	var raw := float(e.get("raw_damage", 0.0))
	var w_roll := float(e.get("weapon_roll", 0.0))
	var h_mit := float(e.get("hard_def_mitigation_pct", 0.0))
	var s_def := float(e.get("soft_def_applied", 0.0))
	var shd := float(e.get("shield_absorbed", 0.0))
	return "%s -> %s [%s] %s | arma=%.1f bruto=%.1f hDEF=%.1f%% sDEF=%.1f esc=%.1f FINAL=%.1f (crit=%s res=%.0f%%)" % [
		src, tgt, act, outcome, w_roll, raw, h_mit, s_def, shd, dmg,
		"SIM" if bool(e.get("is_crit", false)) else "não",
		float(e.get("element_resist_pct", 0.0))
	]


func get_recent_text(limit: int = 20) -> String:
	var start := maxi(0, entries.size() - limit)
	var lines: Array[String] = []
	for i in range(start, entries.size()):
		lines.append(format_entry(entries[i]))
	return "\n".join(lines)
