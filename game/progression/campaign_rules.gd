extends RefCounted

const DATA := preload("res://game/data/campaign.json").data
const CHAPTERS := ["whispering_forest", "fallen_kingdom", "crimson_desert", "frozen_citadel", "abyssal_realm"]
const MODES := ["Easy", "Normal", "Hard", "Nightmare"]
const LEGACY_MODES := ["Normal", "Hard", "Nightmare"]
const ENDLESS := "endless"
const CLEAR_REWARDS := {
	"whispering_forest": [[20, 8], [30, 12], [45, 18]],
	"fallen_kingdom": [[30, 12], [45, 18], [65, 26]],
	"crimson_desert": [[45, 18], [65, 26], [90, 36]],
	"frozen_citadel": [[60, 24], [85, 34], [120, 48]],
	"abyssal_realm": [[80, 32], [110, 44], [160, 64]],
}

static func key(chapter: String, difficulty: String) -> String:
	return chapter + ":" + difficulty

static func discovered(records: Dictionary, chapter: String) -> bool:
	var index := CHAPTERS.find(chapter)
	if index < 0:
		return false
	if index == 0 or (cleared(records, CHAPTERS[index - 1], "Normal") or cleared(records, CHAPTERS[index - 1], "Hard")):
		return true
	for mode: String in MODES:
		var record: Dictionary = records.get(key(chapter, mode), {})
		if record.get("discovered", false) or record.get("highest", 0) > 0 or record.get("clears", 0) > 0:
			return true
	return false

static func available(records: Dictionary, chapter: String, difficulty: String) -> bool:
	var mode := MODES.find(difficulty)
	if chapter == ENDLESS:
		return mode == 0
	if mode < 0 or not discovered(records, chapter):
		return false
	var record: Dictionary = records.get(key(chapter, difficulty), {})
	return mode == 0 or record.get("discovered", false) or record.get("highest", 0) > 0 or record.get("clears", 0) > 0 or cleared(records, chapter, MODES[mode - 1])

static func migrate_difficulty(old: String) -> String:
	var index := LEGACY_MODES.find(old)
	return MODES[index] if index >= 0 else ""

static func cleared(records: Dictionary, chapter: String, difficulty: String) -> bool:
	return records.get(key(chapter, difficulty), {}).get("clears", 0) > 0

static func clear_reward(chapter: String, difficulty: String, first: bool, redesign := false) -> int:
	var mode := MODES.find(difficulty)
	if redesign and CLEAR_REWARDS.has(chapter) and mode in [0, 1, 2]:
		return CLEAR_REWARDS[chapter][mode][0 if first else 1]
	return int(DATA.difficulties[difficulty]["first_clear" if first else "repeat_clear"])

static func stage_limit(chapter: String, difficulty: String) -> int:
	if chapter == ENDLESS:
		return 0
	var map: Dictionary = DATA.chapters[chapter]
	return int(DATA.difficulties[difficulty].get("stages", map.waves))

static func progress_crystals(chapter: String, difficulty: String, cleared_stages: int) -> int:
	var rate := 100 + 15 * CHAPTERS.find(chapter) + 25 * MODES.find(difficulty)
	@warning_ignore("integer_division")
	return cleared_stages * rate / 100

static func reach_bonus(chapter: String, difficulty: String, stage: int) -> int:
	return progress_crystals(chapter, difficulty, stage) - progress_crystals(chapter, difficulty, stage - 1)

static func endless_reward(wave: int) -> int:
	if wave < 1 or wave % 5 != 0:
		return 0
	const EARLY := [5, 10, 5, 15, 10, 20, 10, 25, 10, 30]
	@warning_ignore("integer_division")
	return EARLY[wave / 5 - 1] if wave <= 50 else (30 if wave % 10 == 0 else 10)
