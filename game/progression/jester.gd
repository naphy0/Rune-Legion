extends RefCounted

const CLASS := "Jester"
const RARITY := "Special"
const AREA_RADIUS := 220.0
const RELEASE_FRACTION := 0.5
const ABSORPTION_BASE := {"N": 4, "R": 8, "SR": 16, "SSR": 32, "UR": 64, "Special": 64}
const SPECIALS := {
	"Jester": {"cooldown": 8.0, "text": "Chaos Deck · 8s cooldown\nCrimson: 150% ATK to up to 3 foes\nViolet: −25% enemy damage for 4s\nGolden: +25% ally attack speed for 4s"},
	"Chaos Harlequin": {"cooldown": 7.0, "damage": 1.50, "weakness": 0.20, "slow": 0.20, "duration": 3.0,
		"text": "7s cooldown · 150% ATK area damage, −20% enemy movement and attack damage for 3s"},
	"Phantom Maestro": {"cooldown": 8.0, "damage": 1.80, "weakness": 0.30, "slow": 0.30, "duration": 4.0,
		"text": "8s cooldown · 180% ATK area damage, −30% enemy movement and attack damage for 4s"},
	"Arcane Showman": {"cooldown": 7.0, "haste": 0.25, "duration": 4.0,
		"text": "7s cooldown · +25% nearby ally attack speed for 4s"},
	"Grand Illusionist": {"cooldown": 8.0, "haste": 0.35, "shield": 0.10, "duration": 5.0,
		"text": "8s cooldown · +35% nearby ally attack speed and shield for 10% of each ally’s max HP for 5s"},
}
const CARDS := [
	{"damage": 1.50, "limit": 3, "color": Color("#ff5675")},
	{"weakness": 0.25, "duration": 4.0, "color": Color("#bc7dff")},
	{"haste": 0.25, "duration": 4.0, "color": Color("#ffdb76")},
]

static func absorption_base(rarity: String) -> int:
	return ABSORPTION_BASE[rarity]

static func effect(unit: Dictionary, id: String, time: float) -> float:
	var status: Vector2 = unit.get(id, Vector2.ZERO)
	return status.x if time < status.y else 0.0

static func weaken(unit: Dictionary, id: String, strength: float, duration: float, time: float) -> void:
	if unit.get("structure", false):
		return
	unit[id] = Vector2(strength * (0.5 if unit.boss else 1.0), time + duration)

static func damage_factor(unit: Dictionary, time: float) -> float:
	return 1.0 - maxf(effect(unit, "jester_trick", time), effect(unit, "jester_weakness", time))

static func description(name: String) -> String:
	return SPECIALS[name].text
