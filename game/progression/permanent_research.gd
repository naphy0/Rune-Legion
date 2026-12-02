extends RefCounted

const DATA := preload("res://game/data/permanent_research.json").data

const RECOVERY_COMPATIBLE_NODES := [
	"rare_fortune", "nudges_1", "sr_discovery", "spin_discount_1", "sr_fortune",
	"ssr_discovery", "nudges_2", "ssr_fortune", "ur_discovery", "ur_fortune",
	"summoning_master", "spin_discount_2", "army_attack_1", "capacity_1", "capacity_2",
	"capacity_3", "capacity_4", "capacity_5", "army_speed_1", "absorb_xp_1",
	"imprint_power_1", "promoted_hp_1", "promoted_attack_1", "absorb_xp_2", "imprint_power_2",
	"relic_slot_1", "starting_lives_1", "gold_reward_2", "relic_slot_2", "starting_gold_3",
	"core_rarity_1", "unlock_core_wild", "core_socket_1", "core_milestone_1", "unlock_core_memory",
	"core_choices_1", "core_rarity_2", "core_socket_2", "unlock_core_ascension", "core_milestone_2",
	"unlock_core_echo_crystal", "core_socket_3", "core_rarity_3", "core_socket_4", "core_choices_2",
]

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
