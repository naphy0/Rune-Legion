extends RefCounted

const DATA := preload("res://game/data/permanent_research.json").data

const ENDLESS := preload("res://game/data/endless_research.json").data

const PREVIOUS := preload("res://game/data/phase_8_2_research.json").data
const LEGACY_EFFECTS := preload("res://game/data/legacy_research_effects.json").data
const ROOT := "awakening"

static func node(id: String) -> Dictionary:
	return DATA.nodes.get(id, ENDLESS.nodes.get(id, {}))

static func cost(id: String, _level := 0) -> int:
	return int(node(id).cost)

static func discovered(id: String, ledger: Dictionary) -> bool:
	if id == ROOT or ledger.has(id) or (ENDLESS.nodes.has(id) and node(id).requires.is_empty()) or node(id).get("requires", []).any(func(parent): return ledger.has(parent)):
		return true
	return ledger.keys().any(func(child): return id in node(child).get("requires", []))

static func branch_count(branch: String, ledger: Dictionary) -> int:
	var count := 0
	for id: String in ledger:
		if DATA.nodes.get(id, {}).get("branch") == branch:
			count += 1
	return count

const LEGACY_ABSORPTION_EFFECTS := {
	"absorb_flat": "absorb_levels",
	"absorb_xp": "conversion_levels_rate",
	"awakening_xp": "conversion_levels_rate",
	"training_xp": "conversion_levels_rate",
}

static func _effect_key(effect: Dictionary) -> String:
	var kind: String = LEGACY_ABSORPTION_EFFECTS.get(effect.type, effect.type)
	return "%s:%s" % [kind, effect.get("key", effect.amount if kind == "core_milestone" else "")]

static func migrate(legacy_ledger: Dictionary) -> Dictionary:
	var funds := 0
	var effects := {}
	for id: String in legacy_ledger:
		if not LEGACY_EFFECTS.has(id):
			continue
		var effect: Dictionary = LEGACY_EFFECTS[id]
		var key := _effect_key(effect)
		effects[key] = float(effects.get(key, 0.0)) + float(effect.amount) * legacy_ledger[id].size()
		for payment in legacy_ledger[id]:
			funds += int(payment)
	var ledger := {}
	for id: String in PREVIOUS.nodes:
		if id == ROOT:
			continue
		var effect: Dictionary = PREVIOUS.nodes[id].effect
		var key := _effect_key(effect)
		var amount := float(effect.amount)
		# Legacy purchases were converted under the original 2–6 Crystal prices.
		var price := int(PREVIOUS.nodes[id].tier) + 1
		var root_cost := 1 if ledger.is_empty() else 0
		if funds < price + root_cost or float(effects.get(key, 0.0)) + 0.00001 < amount:
			continue
		if ledger.is_empty():
			ledger[ROOT] = [root_cost]
		ledger[id] = [price]
		funds -= price + root_cost
		effects[key] -= amount
	return {"ledger": ledger, "refund": funds}

static func bonuses(ledger: Dictionary) -> Dictionary:
	var result := {}
	for id: String in ledger:
		var entry := node(id)
		if entry.is_empty() or ledger[id].is_empty():
			continue
		if entry.has("extra_effect"):
			var extra: Dictionary = entry.extra_effect
			result[extra.type] = float(result.get(extra.type, 0.0)) + float(extra.amount) * ledger[id].size()
		var effect: Dictionary = entry.effect
		var kind: String = effect.type
		var amount: float = float(effect.amount) * ledger[id].size()
		match kind:
			"core_unlock", "shop_unlock", "imprint_unlock", "core_milestone":
				if not result.has(kind):
					result[kind] = []
				if kind == "core_milestone":
					result[kind].append(int(amount))
				else:
					var keys: Variant = effect.key
					result[kind].append_array(keys if keys is Array else [keys])
			"legion_mastery":
				result.army_boss_damage = float(result.get("army_boss_damage", 0.0)) + amount
				result.faction_formation = 1.0
			"promoted_mastery":
				result.awakening_access = 1.0
				for stat: String in ["promoted_hp", "promoted_attack"]:
					result[stat] = float(result.get(stat, 0.0)) + amount
			"class_weight", "rarity_points", "rarity_discovery":
				if not result.has(kind):
					result[kind] = {}
				result[kind][effect.key] = float(result[kind].get(effect.key, 0.0)) + amount
			_:
				result[kind] = float(result.get(kind, 0.0)) + amount
	return result
