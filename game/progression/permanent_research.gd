extends RefCounted

const DATA := preload("res://game/data/permanent_research.json").data

static func cost(id: String, level: int) -> int:
	var node: Dictionary = DATA.nodes[id]
	return ceili(float(DATA.tier_costs[int(node.tier) - 1]) * pow(float(DATA.level_multiplier), level))

static func bonuses(ledger: Dictionary) -> Dictionary:
	var result := {}
	for id: String in ledger:
		if not DATA.nodes.has(id) or ledger[id].is_empty():
			continue
		var effect: Dictionary = DATA.nodes[id].effect
		var kind: String = effect.type
		var amount: float = float(effect.amount) * ledger[id].size()
		match kind:
			"core_unlock", "core_milestone":
				if not result.has(kind):
					result[kind] = []
				result[kind].append(effect.key if kind == "core_unlock" else int(amount))
			"class_weight", "rarity_points", "rarity_discovery":
				if not result.has(kind):
					result[kind] = {}
				result[kind][effect.key] = float(result[kind].get(effect.key, 0.0)) + amount
			_:
				result[kind] = float(result.get(kind, 0.0)) + amount
	return result
