extends "res://game/progression/profile.gd"

const Access := preload("res://game/developer/access.gd")

var all_prerequisites := false

func research_discovered(id: String) -> bool:
	return (can_edit() and all_prerequisites) or super.research_discovered(id)

func research_requirements(id: String) -> PackedStringArray:
	return PackedStringArray() if can_edit() and all_prerequisites else super.research_requirements(id)

func can_edit() -> bool:
	return Access.available() and path == Access.PROFILE and not unreadable

func change_crystals(amount: int, add: bool) -> bool:
	if not can_edit():
		return false
	var before := _snapshot()
	crystals = clampi((crystals if add else 0) + amount, 0, 1000000000 - research_refund())
	return _commit(before)

func unlock_campaigns() -> bool:
	if not can_edit():
		return false
	var before := _snapshot()
	for chapter: String in Campaign.CHAPTERS:
		for mode: String in Campaign.MODES:
			var key := Campaign.key(chapter, mode)
			var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0, "paid_wave": 0})
			record.discovered = true
			record.clears = maxi(1, int(record.clears))
			campaign_records[key] = record
	return _commit(before)

func grant_research() -> bool:
	if not can_edit():
		return false
	var before := _snapshot()
	for id: String in Research.DATA.nodes:
		if research_level(id) == 0:
			research_ledger[id] = [Research.cost(id)]
	crystals = mini(crystals, 1000000000 - research_refund())
	return _commit(before)

func reset_sandbox_research() -> bool:
	if not can_edit():
		return false
	var previously_active := campaign_active
	campaign_active = false
	var reset_ok := reset_research()
	campaign_active = previously_active
	return reset_ok

func set_test_speeds(two: bool, three: bool) -> bool:
	return can_edit() and _save_speed_unlocks(two, three)
