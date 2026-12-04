extends RefCounted

const DATA := preload("res://game/data/character_growth.json").data
const MAX_SKILL_RANK := 5
const RARITIES := ["N", "R", "SR", "SSR", "UR"]
static var summon_imprints: Array = DATA.imprints.keys().filter(func(id): return DATA.imprints[id].get("summon", false))
const RANK_NAMES := ["I", "II", "III", "IV", "V"]
const STAT_NAMES := {"attack": "Attack", "hp": "Health", "defense": "Defense", "speed": "Attack speed"}

# The former XP curve is used solely when migrating an old checkpoint.
static func legacy_level(xp: int) -> int:
	var lower := 1
	var upper := 2
	while _legacy_xp_at(upper) <= xp:
		upper *= 2
	while upper - lower > 1:
		var middle := (upper + lower) >> 1
		if _legacy_xp_at(middle) <= xp:
			lower = middle
		else:
			upper = middle
	return lower

static func _legacy_xp_at(level: int) -> int:
	var steps := level - 1
	return steps * 4 + (steps * (steps - 1) >> 1)

static func milestone(rarity: String, tier: int) -> int:
	var thresholds: Array = DATA.promotion_levels[rarity]
	return int(thresholds[tier]) if tier < thresholds.size() else 0

static func unlocked_slots(rarity: String) -> int:
	return 5 if rarity == "Special" else RARITIES.find(rarity) + 1

static func level_growth(level: int) -> Dictionary:
	var early := clampi(level - 1, 0, 29)
	var late := maxi(0, level - 30)
	var middle_speed := mini(late, 170)
	var formative := mini(early + late, 59)
	return {
		"hp": 1.0 + early * 0.015 + late * 0.0075 + formative * 0.006,
		"attack": 1.0 + early * 0.01 + late * 0.005 + formative * 0.005,
		"defense": 1.0 + formative * 0.004,
		"speed": 1.0 + early * 0.005 + middle_speed * 0.0025 + (late - middle_speed) * 0.0005,
	}

static func effect_text(effect: Dictionary) -> String:
	var value := float(effect.value)
	var percent := String.num(value * 100.0, 2)
	match effect.effect:
		"buildup": return "Every %d attacks: +%s%% damage" % [effect.interval, percent]
		"volley": return "Every %d attacks: +%d strikes" % [effect.interval, int(value)]
		"transfer": return "%s%% damage to one nearby foe" % percent
		"execution": return "+%s%% damage below %d%% HP" % [percent, roundi(effect.threshold * 100)]
		"fortitude": return "+%s%% max HP" % percent
		"iron_skin": return "%s%% less incoming damage" % percent
		"barrier": return "Start with a %s%% max HP shield" % percent
		"vampirism": return "Heal %s%% of damage dealt" % percent
		"haste": return "+%s%% attack speed" % percent
		"sacred_light": return "+%s%% outgoing healing" % percent
		"hunter": return "+%s%% damage to bosses" % percent
		"opening_strike": return "+%s%% damage against enemies above 75%% health" % percent
		"mending": return "+%s%% healing on casts, or recover that share of damage dealt" % percent
		"pierce": return "Ignores %s%% of enemy armor" % percent
		"strike": return "+%s%% damage on hits" % percent
		"chain": return "Echoes %s%% of hit damage to one nearby enemy within %d range" % [percent, DATA.chain_radius]
		"push": return "Hits knock enemies back up to %d distance" % value
		"attack_range": return "+%d ranged attack range" % value
		"healing_range": return "+%d healing range" % value
		"ranged_damage": return "+%s%% ranged damage" % percent
		"motion": return "+%d movement speed" % value
		"heal": return "+%s%% healing per cast" % percent
		"guard": return "%s%% less direct damage taken" % percent
	return ""

static func rank_name(rank: int) -> String:
	return RANK_NAMES[clampi(rank, 1, MAX_SKILL_RANK) - 1]

static func skill_definition(id: String, rank: int) -> Dictionary:
	var skill: Dictionary = DATA.imprints[id].duplicate()
	if skill.has("ranks"):
		skill.value = skill.ranks[clampi(rank, 1, MAX_SKILL_RANK) - 1]
	else:
		skill.value *= 1.0 + (rank - 1) * float(DATA.skill_rank_growth)
	return skill

static func skill_text(id: String, rank: int) -> String:
	return "%s %s  ·  %s" % [DATA.imprints[id].name, rank_name(rank), effect_text(skill_definition(id, rank))]

static func roll_imprint(rarity: String, random: RandomNumberGenerator, chance_bonus := 0.0, unlocked: Array = []) -> String:
	var chance: float = DATA.summon_imprint_chance[rarity] + chance_bonus
	if chance < 1.0 and random.randf() >= chance:
		return ""
	var pool := summon_imprints if unlocked.is_empty() else summon_imprints.filter(func(id): return id in unlocked)
	return "" if pool.is_empty() else pool[random.randi_range(0, pool.size() - 1)]
