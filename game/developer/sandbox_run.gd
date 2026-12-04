extends "res://game/progression/campaign_run.gd"

const Access := preload("res://game/developer/access.gd")

var unlimited_spins := false
var god_mode := false
var forced_board: Array = []

func force_joker_spin(jackpot: bool) -> Dictionary:
	if not Access.isolated(self) or not can_manage_cores() or has_core_offer():
		return {}
	forced_board = [Cores.WILD, Cores.WILD, Cores.WILD, "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"]
	if jackpot:
		forced_board.fill(Cores.WILD)
	var result := spin_random()
	forced_board.clear()
	return result

func _settlement_grid(board: Array) -> Array:
	return forced_board.duplicate() if Access.isolated(self) and not forced_board.is_empty() else board

func free_spin() -> bool:
	return (unlimited_spins or not forced_board.is_empty()) and Access.isolated(self)

func set_character(kind: String, rarity: String, level: int, evolution: int, branch: int, slot := -1) -> int:
	if not Access.isolated(self) or not can_manage_cores():
		return -1
	var pool: Array = pools.get("%s:%s" % [kind, rarity], [])
	if pool.is_empty() or level < 1 or evolution not in [0, 1, 2] or branch not in [0, 1]:
		return -1
	var previous := snapshot().duplicate(true)
	var new_unit := slot == -1
	if new_unit:
		slot = army.find({})
		if slot < 0:
			slot = army.size()
			army.append({})
	elif unit_key(slot).is_empty() or CATALOG.heroes[army[slot].id]["class"] != kind:
		return -1
	var entry := new_recruit(pool[0]) if new_unit else army[slot]
	entry.id = pool[0] if new_unit or CATALOG.heroes[entry.id].rarity != rarity else entry.id
	entry.promotions = []
	for tier in evolution:
		entry.promotions.append(branch)
		level = maxi(level, Growth.milestone(rarity, tier))
	entry.absorb_lv = level
	if evolution < Growth.DATA.subclasses[kind].size():
		entry.erase("awakenings")
	elif entry.has("awakenings"):
		while not entry.awakenings.is_empty() and level < Awakening.DATA.thresholds[entry.awakenings.size() - 1]:
			entry.awakenings.pop_back()
	army[slot] = entry
	if new_unit:
		_place_new_recruit(entry, slot)
	return slot if save_edit(previous) else -1

func give_imprint(slot: int, id: String, rank: int, replace: int) -> bool:
	if not Access.isolated(self) or not can_manage_cores() or unit_key(slot).is_empty():
		return false
	if not Growth.DATA.imprints.has(id) or rank < 1 or rank > Growth.MAX_SKILL_RANK:
		return false
	var before := snapshot().duplicate(true)
	var entry: Dictionary = army[slot]
	if CATALOG.heroes[entry.id].rarity != Jester.RARITY and id == native_imprint(entry) and id not in entry.imprints:
		entry.native_rank = rank
	else:
		if id not in entry.imprints:
			if entry.imprints.size() >= Growth.unlocked_slots(CATALOG.heroes[entry.id].rarity):
				if replace < 0 or replace >= entry.imprints.size():
					return false
				entry.imprint_ranks.erase(entry.imprints[replace])
				entry.imprints[replace] = id
			else:
				entry.imprints.append(id)
		entry.imprint_ranks[id] = rank
	return save_edit(before)

func change_formation(action: String, value: int) -> bool:
	if not Access.isolated(self) or not can_manage_cores():
		return false
	var before := snapshot().duplicate(true)
	match action:
		"remove":
			if unit_key(value).is_empty():
				return false
			army[value] = {}
		"clear":
			army.fill({})
		"capacity":
			capacity = clampi(value, 5, 12)
			while army.size() < capacity:
				army.append({})
		"heal":
			for entry: Dictionary in army:
				if not entry.is_empty():
					entry.hp_ratio = 1.0
		_:
			return false
	_trim_empty_slots()
	return save_edit(before)

func jump_to(stage_number: int) -> bool:
	if not Access.isolated(self) or not can_manage_cores() or not chapter_id in Campaign.CHAPTERS + [Campaign.ENDLESS]:
		return false
	if stage_number < 1 or (wave_limit() > 0 and stage_number > wave_limit()):
		return false
	var before := snapshot().duplicate(true)
	run_id = Crypto.new().generate_random_bytes(16).hex_encode()
	wave = stage_number
	highest = stage_number - 1
	rewarded_stages = stage_number - 1 if chapter_id != Campaign.ENDLESS else 0
	reset_reels()
	cores.begin_wave()
	cores.state.offer = []
	cores.clear_decision()
	shop.state.refresh_wave = 0
	shop.refresh(wave, run_id)
	_select_modifier()
	return save_edit(before)

func save_edit(before: Dictionary) -> bool:
	if not Access.isolated(self):
		return false
	if save():
		return true
	_restore_snapshot(before)
	return false
