extends RefCounted

const DATA := preload("res://game/data/character_growth.json").data
const MAX_SKILL_RANK := 3
const LEGACY_NATIVE_MAX_RANK := 5
static var summon_imprints: Array = DATA.imprints.keys().filter(func(id): return DATA.imprints[id].has("ranks"))
const RANK_NAMES := ["I", "II", "III", "IV", "V"]
const STAT_NAMES := {"attack": "Attack", "hp": "Health", "defense": "Defense", "speed": "Speed"}

static func xp_at(level: int) -> int:
	var steps := level - 1
	return steps * int(DATA.experience.base_cost) + (steps * (steps - 1) >> 1) * int(DATA.experience.cost_increase)

static func level_at(xp: int) -> int:
	var upper := 2
	while xp_at(upper) <= xp:
		upper *= 2
	var lower := 1
	while upper - lower > 1:
		var middle := (upper + lower) >> 1
		if xp_at(middle) <= xp:
			lower = middle
		else:
			upper = middle
	return lower

static func milestone(entry: Dictionary) -> int:
	var tier: int = entry.promotions.size()
	return int(DATA.promotion_levels[tier]) if tier < DATA.promotion_levels.size() else 0

static func level(entry: Dictionary) -> int:
	var earned := level_at(entry.xp)
	var threshold := milestone(entry)
	return maxi(int(entry.get("legacy_level", 1)), mini(earned, threshold) if threshold > 0 else earned)

static func unlocked_slots(level_value: int) -> int:
	var count := 0
	for threshold: float in DATA.imprint_slots:
		count += int(level_value >= threshold)
	return count

static func effect_text(effect: Dictionary) -> String:
	var value := float(effect.value)
	match effect.effect:
		"buildup": return "Every %d attacks: +%d%% damage" % [effect.interval, roundi(value * 100)]
		"volley": return "Every %d attacks: +%d strikes" % [effect.interval, int(value)]
		"transfer": return "%d%% damage to one nearby foe" % roundi(value * 100)
		"execution": return "+%d%% damage below %d%% HP" % [roundi(value * 100), roundi(effect.threshold * 100)]
		"fortitude": return "+%d%% max HP" % roundi(value * 100)
		"iron_skin": return "%d%% less incoming damage" % roundi(value * 100)
		"barrier": return "Start with a %d%% max HP shield" % roundi(value * 100)
		"vampirism": return "Heal %d%% of damage dealt" % roundi(value * 100)
		"haste": return "+%d%% attack speed" % roundi(value * 100)
		"sacred_light": return "+%d%% outgoing healing" % roundi(value * 100)
		"hunter": return "+%d%% damage to bosses" % roundi(value * 100)
		"opening_strike": return "+%d%% damage against enemies above 75%% health" % roundi(value * 100)
		"mending": return "+%d%% healing on casts, or recover that share of damage dealt" % roundi(value * 100)
		"pierce": return "Ignores %d%% of enemy armor" % roundi(value * 100)
		"strike": return "+%d%% damage on hits" % roundi(value * 100)
		"chain": return "Echoes %d%% of hit damage to one nearby enemy within %d range" % [roundi(value * 100), DATA.chain_radius]
		"push": return "Hits knock enemies back up to %d distance" % value
		"range": return "+%d attack and healing range" % value
		"motion": return "+%d movement speed" % value
		"heal": return "+%d%% healing per cast" % roundi(value * 100)
		"guard": return "%d%% less direct damage taken" % roundi(value * 100)
	return ""

static func rank_name(rank: int) -> String:
	return RANK_NAMES[clampi(rank, 1, LEGACY_NATIVE_MAX_RANK) - 1]

static func skill_definition(id: String, rank: int) -> Dictionary:
	var skill: Dictionary = DATA.imprints[id].duplicate()
	if skill.has("ranks"):
		skill.value = skill.ranks[clampi(rank, 1, MAX_SKILL_RANK) - 1]
	else:
		skill.value *= 1.0 + (rank - 1) * float(DATA.skill_rank_growth)
	return skill

static func skill_text(id: String, rank: int) -> String:
	return "%s %s  ·  %s" % [DATA.imprints[id].name, rank_name(rank), effect_text(skill_definition(id, rank))]

static func roll_imprint(rarity: String, random: RandomNumberGenerator, chance_bonus := 0.0) -> String:
	var chance: float = DATA.summon_imprint_chance[rarity] + chance_bonus
	if chance < 1.0 and random.randf() >= chance:
		return ""
	return summon_imprints[random.randi_range(0, summon_imprints.size() - 1)]
