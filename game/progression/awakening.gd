extends RefCounted

const DATA := preload("res://game/data/awakening.json").data

static func options(kind: String, tier: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if tier < 0 or tier >= DATA.thresholds.size():
		return result
	for ability: Dictionary in DATA.classes[kind]:
		result.append({"name": ability.name, "effect": ability.effect, "value": ability.values[tier]})
	return result

static func description(ability: Dictionary) -> String:
	match ability.effect:
		"execution":
			return "+%d%% hit damage below 25%% enemy health" % roundi(ability.value * 100)
		"card_haste":
			return "+%.1f%% card activation rate" % (ability.value * 100)
		"card_power":
			return "+%d%% card damage, haste, shield, weakness and slow" % roundi(ability.value * 100)
		"card_radius":
			return "+%d card radius" % int(ability.value)
	return preload("res://game/progression/character_growth.gd").effect_text(ability)
