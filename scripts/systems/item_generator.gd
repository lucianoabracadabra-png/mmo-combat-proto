class_name ItemGenerator
extends RefCounted

## 7-tier procedural item generator implementing the 5-step pipeline from items_system.json.


static func generate_item(source_key: String, root_id: String, class_id: String, wave: int) -> Dictionary:
	var sys := DataDB.item_system
	if sys.is_empty():
		return {}

	var ilvl := maxi(1, wave)
	var rarity := roll_rarity(source_key)
	if rarity.is_empty():
		return {}

	var base_item := pick_base_item(root_id)
	if base_item.is_empty():
		return {}

	var slot := str(base_item.get("slot", "arma"))
	var slot_mult := float(sys.get("slot_multipliers", {}).get(slot, 1.0))
	var imp_def: Dictionary = base_item.get("implicit", {})
	var imp_val := _round_stat(
		float(imp_def.get("base", 5.0)) * (1.0 + 0.12 * float(ilvl - 1)) * float(rarity.get("implicit_mult", 1.0)),
		str(imp_def.get("unit", "flat"))
	)
	var implicit := {
		"stat": str(imp_def.get("stat", "poder")),
		"value": imp_val,
		"unit": str(imp_def.get("unit", "flat"))
	}

	var set_id := roll_set_tag(rarity, root_id)
	var lines := roll_bonus_lines(rarity, base_item, root_id, class_id, ilvl, slot_mult)

	var item := {
		"id": "%s_%s_%d" % [str(base_item.get("id", "item")), str(rarity.get("id", "comum")), randi() % 100000],
		"base_id": str(base_item.get("id", "")),
		"name": str(base_item.get("name", "Item")),
		"slot": slot,
		"ilvl": ilvl,
		"rarity": str(rarity.get("id", "comum")),
		"rarity_name": str(rarity.get("name", "Comum")),
		"rarity_rank": int(rarity.get("rank", 1)),
		"color_hex": str(rarity.get("color_hex", "#9CA3AF")),
		"set_id": set_id,
		"implicit": implicit,
		"affixes": lines,
		"stats": _aggregate_stats(implicit, lines),
		"special_effects": _extract_specials(lines)
	}
	compute_name_and_price(item, rarity, wave)
	return item


static func roll_rarity(source_key: String) -> Dictionary:
	var sys := DataDB.item_system
	var drop_tables: Dictionary = sys.get("drop_tables", {})
	var table: Dictionary = drop_tables.get(source_key, drop_tables.get("waves_0_2", {}))
	if table.is_empty():
		return DataDB.get_rarity("comum")

	var total := 0.0
	for w in table.values():
		total += float(w)
	var roll := randf() * maxf(total, 0.01)
	var acc := 0.0
	var chosen_id := "comum"
	for r_id in table.keys():
		acc += float(table[r_id])
		if roll <= acc:
			chosen_id = str(r_id)
			break
	return DataDB.get_rarity(chosen_id)


static func pick_base_item(root_id: String) -> Dictionary:
	var bases: Array = DataDB.item_system.get("base_items", [])
	if bases.is_empty():
		return {}
	var bias := float(DataDB.item_system.get("schema_meta", {}).get("smart_drop_root_bias", 0.60))
	if randf() <= bias:
		var matched: Array = bases.filter(func(b: Dictionary) -> bool:
			return root_id in b.get("root_bias", [])
		)
		if not matched.is_empty():
			return matched[randi() % matched.size()]
	return bases[randi() % bases.size()]


static func roll_set_tag(rarity: Dictionary, root_id: String) -> String:
	if not bool(rarity.get("set_eligible", false)):
		return ""
	var rank := int(rarity.get("rank", 1))
	var chance := clampf(0.15 * float(rank - 1), 0.15, 0.85)
	if randf() > chance:
		return ""
	var sets_list: Array = DataDB.item_system.get("sets", [])
	if sets_list.is_empty():
		return ""
	var matched: Array = sets_list.filter(func(s: Dictionary) -> bool:
		return root_id in s.get("root_bias", [])
	)
	var pool := matched if (not matched.is_empty() and randf() <= 0.70) else sets_list
	return str(pool[randi() % pool.size()].get("id", ""))


static func roll_bonus_lines(
	rarity: Dictionary,
	base_item: Dictionary,
	root_id: String,
	class_id: String,
	ilvl: int,
	slot_mult: float
) -> Array[Dictionary]:
	var target_lines := int(rarity.get("bonus_lines", 0))
	if target_lines <= 0:
		return []

	var affixes_cfg: Dictionary = DataDB.item_system.get("affixes", {})
	var slot := str(base_item.get("slot", "arma"))
	var used_stats: Array[String] = [str(base_item.get("implicit", {}).get("stat", ""))]
	var result: Array[Dictionary] = []

	var guaranteed_min_tier := int(rarity.get("guaranteed_min_tier", 1))
	var has_min_tier := false

	# Special pool roll (Mythic -> assinatura, Ancestral -> ancestral)
	var special_pool_var: Variant = rarity.get("guaranteed_special_pool", null)
	if special_pool_var != null and not str(special_pool_var).is_empty():
		var pool_key := "signature_pool" if str(special_pool_var) == "assinatura" else "ancestral_pool"
		var s_pool: Array = affixes_cfg.get(pool_key, []).filter(func(a: Dictionary) -> bool:
			return slot in a.get("slots", [])
		)
		if not s_pool.is_empty():
			var picked_sp: Dictionary = _pick_weighted_affix(s_pool, root_id)
			var sp_line := _materialize_special_affix(picked_sp, guaranteed_min_tier)
			result.append(sp_line)
			if int(sp_line.get("tier", 1)) >= guaranteed_min_tier:
				has_min_tier = true

	var max_p := int(rarity.get("max_prefixes", 0))
	var max_s := int(rarity.get("max_suffixes", 0))
	var p_count := 0
	var s_count := 0
	var ilvl_scale := float(DataDB.item_system.get("schema_meta", {}).get("ilvl_scale_per_level", 0.06))
	var tier_weights: Dictionary = rarity.get("affix_tier_weights", {})

	while result.size() < target_lines:
		var use_prefix := (p_count <= s_count and p_count < max_p) or (s_count >= max_s)
		if use_prefix and p_count >= max_p:
			break
		var pool_raw: Array = affixes_cfg.get("prefixes" if use_prefix else "suffixes", [])
		var candidates: Array = pool_raw.filter(func(a: Dictionary) -> bool:
			if not (slot in a.get("slots", [])):
				return false
			if str(a.get("stat", "")) in used_stats:
				return false
			var req_cls: Array = a.get("required_class_ids", [])
			if not req_cls.is_empty() and not (class_id in req_cls):
				return false
			return true
		)
		if candidates.is_empty():
			if use_prefix:
				p_count = max_p
			else:
				s_count = max_s
			if p_count >= max_p and s_count >= max_s:
				break
			continue

		var affix := _pick_weighted_affix(candidates, root_id)
		used_stats.append(str(affix.get("stat", "")))
		if use_prefix:
			p_count += 1
		else:
			s_count += 1

		var tier := _roll_tier(tier_weights)
		if result.size() == target_lines - 1 and not has_min_tier and tier < guaranteed_min_tier:
			tier = guaranteed_min_tier
		if tier >= guaranteed_min_tier:
			has_min_tier = true

		var tiers_map: Dictionary = affix.get("tiers", {})
		var bounds: Array = tiers_map.get(str(tier), [1, 2])
		var raw_val := randf_range(float(bounds[0]), float(bounds[1]))
		var final_val := _round_stat(raw_val * (1.0 + ilvl_scale * float(ilvl - 1)) * slot_mult, str(affix.get("unit", "flat")))

		result.append({
			"id": str(affix.get("id", "")),
			"kind": "prefix" if use_prefix else "suffix",
			"stat": str(affix.get("stat", "")),
			"unit": str(affix.get("unit", "flat")),
			"tier": tier,
			"value": final_val,
			"label": str(affix.get("label", "")).replace("{val}", str(final_val))
		})

	return result


static func _pick_weighted_affix(candidates: Array, root_id: String) -> Dictionary:
	var total := 0.0
	var weights: Array[float] = []
	for c in candidates:
		var w := 2.5 if (root_id in c.get("root_bias", [])) else 1.0
		weights.append(w)
		total += w
	var roll := randf() * maxf(total, 0.01)
	var acc := 0.0
	for i in range(candidates.size()):
		acc += weights[i]
		if roll <= acc:
			return candidates[i]
	return candidates[-1]


static func _roll_tier(weights: Dictionary) -> int:
	if weights.is_empty():
		return 1
	var total := 0.0
	for w in weights.values():
		total += float(w)
	var roll := randf() * maxf(total, 0.01)
	var acc := 0.0
	for k in weights.keys():
		acc += float(weights[k])
		if roll <= acc:
			return int(k)
	return 1


static func _materialize_special_affix(affix: Dictionary, min_tier: int) -> Dictionary:
	var tiers_map: Dictionary = affix.get("tiers", {})
	var tier := maxi(min_tier, 4)
	if not tiers_map.has(str(tier)) and not tiers_map.is_empty():
		tier = int(tiers_map.keys()[-1])
	var bounds: Array = tiers_map.get(str(tier), [10, 15])
	var val := _round_stat(randf_range(float(bounds[0]), float(bounds[1])), str(affix.get("unit", "pct")))
	var lbl := str(affix.get("label", "")).replace("{val}", str(val))

	var pen_val := 0.0
	if affix.has("penalty_tiers"):
		var p_bounds: Array = affix.get("penalty_tiers", {}).get(str(tier), [8, 12])
		pen_val = _round_stat(randf_range(float(p_bounds[0]), float(p_bounds[1])), "pct")
		lbl = lbl.replace("{pen}", str(pen_val))

	return {
		"id": str(affix.get("id", "")),
		"kind": "special",
		"tier": tier,
		"value": val,
		"penalty_value": pen_val,
		"positive_stat": str(affix.get("positive_stat", "")),
		"negative_stat": str(affix.get("negative_stat", "")) if affix.get("negative_stat", null) != null else "",
		"trigger": str(affix.get("trigger", "")),
		"action": str(affix.get("action", "")),
		"label": lbl
	}


static func _aggregate_stats(implicit: Dictionary, lines: Array[Dictionary]) -> Dictionary:
	var st := {}
	var imp_stat := str(implicit.get("stat", ""))
	if not imp_stat.is_empty():
		st[imp_stat] = float(implicit.get("value", 0.0))
	for l in lines:
		if str(l.get("kind", "")) == "special":
			var pos_s := str(l.get("positive_stat", ""))
			if not pos_s.is_empty():
				st[pos_s] = float(st.get(pos_s, 0.0)) + float(l.get("value", 0.0))
			var neg_s := str(l.get("negative_stat", ""))
			if not neg_s.is_empty():
				st[neg_s + "_penalty"] = float(st.get(neg_s + "_penalty", 0.0)) + float(l.get("penalty_value", 0.0))
		else:
			var s_key := str(l.get("stat", ""))
			if not s_key.is_empty():
				st[s_key] = float(st.get(s_key, 0.0)) + float(l.get("value", 0.0))
	return st


static func _extract_specials(lines: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l in lines:
		if str(l.get("kind", "")) == "special":
			out.append(l)
	return out


static func compute_name_and_price(item: Dictionary, rarity: Dictionary, wave: int) -> void:
	var lines: Array = item.get("affixes", [])
	var tier_sum := 0.0
	for l in lines:
		tier_sum += float(l.get("tier", 1))
	var avg_tier := tier_sum / maxf(1.0, float(lines.size()))
	var base_p := float(rarity.get("base_price", 35))
	var price := int(round(base_p * (1.0 + 0.18 * float(wave)) * (1.0 + 0.08 * avg_tier)))
	item["avg_affix_tier"] = avg_tier
	item["item_score"] = int(round(tier_sum * 10.0 + float(item.get("rarity_rank", 1)) * 25.0))
	item["base_price"] = price


static func _round_stat(val: float, unit: String) -> float:
	if unit == "flat":
		return round(val * 10.0) / 10.0 if val < 10.0 else float(int(round(val)))
	return round(val * 10.0) / 10.0
