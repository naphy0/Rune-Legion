extends RefCounted

const DATA := preload("res://game/data/campaign.json").data
const CHAPTERS := ["whispering_forest", "fallen_kingdom", "crimson_desert", "frozen_citadel", "abyssal_realm"]
const MODES := ["Normal", "Hard", "Nightmare"]
const ENDLESS := "endless"

static func key(chapter: String, difficulty: String) -> String:
	return chapter + ":" + difficulty

static func available(records: Dictionary, chapter: String, difficulty: String) -> bool:
	var index := CHAPTERS.find(chapter)
	var mode := MODES.find(difficulty)
	if chapter == ENDLESS:
		return mode == 0 and cleared(records, CHAPTERS[-1], MODES[0])
	if index < 0 or mode < 0:
		return false
	if mode > 0:
		return cleared(records, chapter, MODES[mode - 1])
	return index == 0 or cleared(records, CHAPTERS[index - 1], MODES[0])

static func cleared(records: Dictionary, chapter: String, difficulty: String) -> bool:
	return records.get(key(chapter, difficulty), {}).get("clears", 0) > 0

static func clear_reward(chapter: String, difficulty: String, first: bool) -> int:
	return roundi(DATA.chapters[chapter]["first_clear" if first else "repeat_clear"] * DATA.difficulties[difficulty].crystals)
