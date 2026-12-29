class_name DifficultyConfig
extends RefCounted

## Configuracao de dificuldade (Normal, Heroica, Mitica) de Cidades Perdidas.

enum Mode { NORMAL, HEROIC, MYTHIC }

const CONFIGS := {
	Mode.NORMAL: {
		"id": "normal",
		"name": "Normal",
		"protects_allied_structures": true,
		"friendly_fire": false,
		"corpse_loot_risk": false,
		"enemy_hp_mult": 1.0,
		"enemy_dmg_mult": 1.0,
		"reward_mult": 1.0,
		"elite_chance": 0.0
	},
	Mode.HEROIC: {
		"id": "heroic",
		"name": "Heroica",
		"protects_allied_structures": false,
		"friendly_fire": false,
		"corpse_loot_risk": false,
		"enemy_hp_mult": 1.45,
		"enemy_dmg_mult": 1.30,
		"reward_mult": 1.60,
		"elite_chance": 0.25
	},
	Mode.MYTHIC: {
		"id": "mythic",
		"name": "Mítica",
		"protects_allied_structures": false,
		"friendly_fire": true,
		"corpse_loot_risk": true,
		"enemy_hp_mult": 2.0,
		"enemy_dmg_mult": 1.65,
		"reward_mult": 2.75,
		"elite_chance": 0.50
	}
}


static func get_config(mode: Mode) -> Dictionary:
	return CONFIGS.get(mode, CONFIGS[Mode.NORMAL]).duplicate(true)


static func allows_friendly_fire(mode: Mode) -> bool:
	return bool(CONFIGS.get(mode, CONFIGS[Mode.NORMAL]).get("friendly_fire", false))


static func protects_structures(mode: Mode) -> bool:
	return bool(CONFIGS.get(mode, CONFIGS[Mode.NORMAL]).get("protects_allied_structures", true))


static func has_corpse_loot_risk(mode: Mode) -> bool:
	return bool(CONFIGS.get(mode, CONFIGS[Mode.NORMAL]).get("corpse_loot_risk", false))
