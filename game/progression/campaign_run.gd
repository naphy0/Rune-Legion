extends "res://game/progression/run.gd"

const BALANCE := preload("res://game/data/phase_4_balance.json").data
const Growth := preload("res://game/progression/character_growth.gd")
const SAVE_VERSION := 2

var save_path := ""
var run_id := ""
var spins := 0
var nudged := false
var credited_lines := {}
var highest := 0
var defeated := 0
var bosses := 0
var earned := 0
var bonuses := 0
var result := ""
var capacity := 0
var save_failed := false
var unreadable_checkpoint := false
var pending: Dictionary = {}
var symbol_weights := PackedFloat32Array()

func _init(player: Profile, checkpoint := "user://legion_active_run.json") -> void:
	super(player)
	for symbol: String in CATALOG.classes:
		symbol_weights.append(float(BALANCE.symbol_weights[symbol]))
	save_path = checkpoint
	if load_run():
		if not pending.is_empty():
			settle_pending()
	else:
		start(1, "Easy")
		unreadable_checkpoint = FileAccess.file_exists(save_path) and not save_path.is_empty()
		if not unreadable_checkpoint:
			save()

func start(next_stage := 1, mode := "Easy") -> bool:
	if not super.start(next_stage, mode):
		return false
	run_id = Crypto.new().generate_random_bytes(16).hex_encode()
	gold = economy_value("starting_gold")
	lives = economy_value("starting_lives")
	capacity = economy_value("capacity")
	army.resize(capacity)
	army.fill({})
	highest = 0
	defeated = 0
	bosses = 0
	earned = 0
	bonuses = 0
	result = ""
	pending = {}
	reset_reels()
	return true

func reset_reels() -> void:
	spins = 0
	nudged = false
	grid = []
	credited_lines = {}

func economy_value(setting: String) -> int:
	var value := int(BALANCE[setting])
	var modifiers: Dictionary = BALANCE.economy_research[setting]
	for id: String in modifiers:
		value += int(modifiers[id]) * profile.level(id)
	return value

func spins_remaining() -> int:
	return maxi(0, economy_value("spins") - spins)

func spin_cost() -> int:
	return maxi(1, economy_value("spin_cost") + spins * economy_value("spin_step"))

func can_spin() -> bool:
	return active and pending.is_empty() and overflow() == 0 and gold >= spin_cost() and spins_remaining() > 0

func army_count() -> int:
	return army.size() - army.count({})

func overflow() -> int:
	return maxi(0, army_count() - capacity)

func symbol_probability(index: int) -> float:
	var total := 0.0
	for weight in symbol_weights:
		total += weight
	return float(symbol_weights[index]) / total

func roll_grid() -> Array:
	return roll_symbols(rng)

func roll_symbols(random: RandomNumberGenerator) -> Array:
	var symbols := []
	for cell in 9:
		symbols.append(CATALOG.classes[random.rand_weighted(symbol_weights)])
	return symbols

static func valid_grid(symbols: Array) -> bool:
	return symbols.size() == 9 and not symbols.any(func(symbol): return not symbol in CATALOG.classes)

func spin(symbols: Array, preferred := -1) -> Dictionary:
	if not can_spin() or not valid_grid(symbols):
		return {}
	gold -= spin_cost()
	spins += 1
	grid = symbols.duplicate()
	credited_lines = {}
	return recruit(preferred)

func can_call_starter() -> bool:
	return active and pending.is_empty() and stage == 1 and wave == 1 and army_count() == 0 and not can_spin()

func call_starter() -> bool:
	if not can_call_starter():
		return false
	var pool: Array = pools["Knight:N"]
	for id: int in pool:
		if profile.faction_unlocked(CATALOG.heroes[id].faction):
			army[0] = new_recruit(id)
			save()
			return true
	return false

static func new_recruit(id: int) -> Dictionary:
	return {
		"id": id, "uid": Crypto.new().generate_random_bytes(16).hex_encode(),
		"xp": 0, "locked": false, "hp_ratio": 1.0, "stars": 0,
		"imprints": [], "promotions": []
	}

func nudge(reel: int) -> Dictionary:
	if not active or not pending.is_empty() or nudged or grid.size() != 9 or overflow() > 0 or reel < 0 or reel > 2:
		return {}
	nudged = true
	var bottom: String = grid[reel + 6]
	grid[reel + 6] = grid[reel + 3]
	grid[reel + 3] = grid[reel]
	grid[reel] = bottom
	return recruit()

func recruit(preferred := -1) -> Dictionary:
	var wins := winning_lines(grid)
	var summons: Array[Dictionary] = []
	var weights := profile.odds()
	for line: Array in wins:
		var symbol: String = grid[line[0]]
		var key := "%d:%s" % [LINES.find(line), symbol]
		if credited_lines.has(key):
			continue
		credited_lines[key] = true
		var rarity := rarity_for_roll(weights, rng.randi_range(1, 10000))
		var pool: Array = pools["%s:%s" % [symbol, rarity]].filter(
			func(id: int): return profile.faction_unlocked(CATALOG.heroes[id].faction))
		var entry := new_recruit(pool[rng.randi_range(0, pool.size() - 1)])
		var slot := preferred if _valid_slot(preferred) and army[preferred].is_empty() else army.find({})
		if slot < 0:
			army.append(entry)
		else:
			army[slot] = entry
		summons.append({"class": symbol, "role": CATALOG.heroes[entry.id].role, "rarity": rarity, "basis_points": int(weights[CONFIG.rarities.find(rarity)])})
	save()
	return {"lines": wins, "recruited": summons.size(), "summons": summons}

func arrange(source: int, target: int) -> void:
	if source == target or not _valid_slot(source) or not _valid_slot(target) or army[source].is_empty():
		return
	var entry := army[source]
	army[source] = army[target]
	army[target] = entry
	compact_reserves()
	save()

func compact_reserves() -> void:
	for index in range(capacity, army.size()):
		if army[index].is_empty():
			continue
		var free_slot := army.find({})
		if free_slot >= 0 and free_slot < capacity:
			army[free_slot] = army[index]
			army[index] = {}
	for index in range(army.size() - 1, capacity - 1, -1):
		if army[index].is_empty():
			army.remove_at(index)

func unit_key(slot: int) -> String:
	return army[slot].get("uid", "") if _valid_slot(slot) else ""

func slot_for(key: String) -> int:
	if key.is_empty():
		return -1
	return army.find_custom(func(entry): return entry.get("uid", "") == key)

func native_imprint(entry: Dictionary) -> String:
	return Growth.DATA.native_imprints.get(CATALOG.heroes[entry.id]["class"], "")

func promotion_options(slot: int) -> Array:
	if unit_key(slot).is_empty():
		return []
	var entry := army[slot]
	var threshold := Growth.milestone(entry)
	if threshold == 0 or entry.xp < Growth.xp_at(threshold):
		return []
	return Growth.DATA.subclasses[CATALOG.heroes[entry.id]["class"]][entry.promotions.size()]

func next_promotion() -> int:
	for slot in army.size():
		if not promotion_options(slot).is_empty():
			return slot
	return -1

func choose_promotion(target_key: String, tier: int, option: int) -> bool:
	var slot := slot_for(target_key)
	if not active or not pending.is_empty() or slot < 0 or option < 0 or option >= promotion_options(slot).size():
		return false
	var entry := army[slot]
	if entry.promotions.size() != tier:
		return false
	entry.promotions.append(option)
	if save():
		return true
	entry.promotions.pop_back()
	return false

func absorb_value(source: int, target: int) -> int:
	return int(_absorption_experience(source, target).get("total", 0))

func _absorption_experience(source: int, target: int) -> Dictionary:
	if not active or not pending.is_empty() or source == target or unit_key(source).is_empty() or unit_key(target).is_empty():
		return {}
	if army[source].locked or not promotion_options(target).is_empty() or not promotion_options(source).is_empty():
		return {}
	var donor := army[source]
	var rarity: String = CATALOG.heroes[donor.id].rarity
	var balance: Dictionary = Growth.DATA.experience
	var base := int(balance.source_base_by_rarity[rarity])
	@warning_ignore("integer_division")
	var transferred := int(donor.xp) * int(balance.source_transfer_percent) / 100
	var awakening := int(balance.awakening_bonus) * profile.level("awakening")
	return {"rarity": rarity, "base": base, "accumulated": transferred,
		"awakening": awakening, "total": base + transferred + awakening}

# The UI and scripted tutorial both use stable instance keys and this preview/commit pair.
func preview_absorption(target_key: String, source_key: String) -> Dictionary:
	var target := slot_for(target_key)
	var source := slot_for(source_key)
	var experience := _absorption_experience(source, target)
	if experience.is_empty() or experience.total <= 0:
		return {}
	var recipient := army[target]
	var donor := army[source]
	var projected := recipient.duplicate()
	projected.xp += experience.total
	var candidates: Array = donor.imprints.duplicate()
	var native := native_imprint(donor)
	if not native.is_empty():
		candidates.append(native)
	candidates = candidates.filter(func(id): return id != native_imprint(recipient) and id not in recipient.imprints)
	return {"gain": experience.total, "experience": experience, "level": Growth.level(projected), "imprints": candidates,
		"slots": Growth.unlocked_slots(Growth.level(projected))}

func confirm_absorption(target_key: String, source_key: String, imprint := "", replace := -1) -> bool:
	var preview := preview_absorption(target_key, source_key)
	if preview.is_empty():
		return false
	var target := slot_for(target_key)
	var source := slot_for(source_key)
	var recipient := army[target]
	var full: bool = recipient.imprints.size() >= preview.slots
	if not imprint.is_empty():
		if imprint not in preview.imprints or preview.slots == 0:
			return false
		if (full and (replace < 0 or replace >= recipient.imprints.size())) or (not full and replace != -1):
			return false
	var previous := army.duplicate(true)
	recipient.xp += preview.gain
	if not imprint.is_empty():
		if full:
			recipient.imprints[replace] = imprint
		else:
			recipient.imprints.append(imprint)
	army[source] = {}
	compact_reserves()
	if save():
		return true
	army.assign(previous)
	return false

func stat_growth(entry: Dictionary) -> Dictionary:
	var multiplier := {}
	var level := Growth.level(entry)
	for stat: String in Growth.DATA.growth_per_level:
		multiplier[stat] = 1.0 + float(Growth.DATA.growth_per_level[stat]) * (level - 1)
	multiplier.speed = maxf(multiplier.speed, 1.0 + 0.25 * (int(entry.get("legacy_level", 1)) - 1))
	var options: Array = Growth.DATA.subclasses[CATALOG.heroes[entry.id]["class"]]
	for tier in entry.promotions.size():
		var choice: Dictionary = options[tier][entry.promotions[tier]]
		multiplier[choice.stat] *= 1.0 + float(choice.bonus)
	return multiplier

func hero_at(slot: int) -> Dictionary:
	var hero := super.hero_at(slot)
	if hero.is_empty():
		return hero
	var entry := army[slot]
	hero.level = Growth.level(entry)
	hero.native_imprint = native_imprint(entry)
	hero.subclass = hero["class"]
	hero.combat_effects = {}
	var imprint_ids: Array = entry.imprints.duplicate()
	if not hero.native_imprint.is_empty():
		imprint_ids.append(hero.native_imprint)
	for id: String in imprint_ids:
		_add_effect(hero.combat_effects, Growth.DATA.imprints[id])
	for tier in entry.promotions.size():
		var choice: Dictionary = Growth.DATA.subclasses[hero["class"]][tier][entry.promotions[tier]]
		hero.subclass = choice.name
		_add_effect(hero.combat_effects, choice)
	return hero

static func _add_effect(effects: Dictionary, definition: Dictionary) -> void:
	effects[definition.effect] = effects.get(definition.effect, 0.0) + float(definition.value)

func promotion(hero: Dictionary) -> String:
	return hero.get("subclass", hero["class"])

func wave_limit() -> int:
	return int(BALANCE.waves[difficulty])

func wave_kind() -> String:
	if wave % 10 == 0:
		return "Boss"
	return "Judgment" if wave % 10 == 5 else "Wave"

func complete_battle(victory: bool, survivors: Dictionary, kills: int) -> bool:
	if not active:
		return false
	# Persist the outcome before touching permanent currency so a restart
	# can finish the same transaction without replaying the fight.
	if pending.is_empty():
		var ratios := {}
		for slot: int in survivors:
			ratios[str(slot)] = survivors[slot]
		pending = {"victory": victory, "survivors": ratios, "kills": kills}
	if not save():
		return false
	return settle_pending()

func settle_pending() -> bool:
	var victory: bool = pending.victory
	var before := snapshot().duplicate(true)
	var kills: int = int(pending.kills)
	var kind := wave_kind()
	var bonus := 0
	var amount := 0
	if victory:
		var last := wave == wave_limit()
		var unlock := mini(stage + 1, CONFIG.stages.size()) if last else stage
		var milestone := "phase4_%d_%s_%d" % [stage, difficulty, wave] if kind != "Wave" else ""
		var reward := int(BALANCE.crystals.get(str(wave), BALANCE.participation)) + profile.level("crystals")
		var receipt := profile.credit_wave(run_id, wave, reward, unlock, milestone, int(BALANCE.first_clear))
		if receipt.is_empty():
			return false
		amount = int(receipt.amount)
		bonus = int(receipt.bonus)
		var payout := float(BALANCE.wave_gold if kind == "Wave" else BALANCE.milestone_gold)
		gold += roundi(payout * (1.0 + 0.20 * profile.level("reward")))
		earned += amount
		bonuses += bonus
		bosses += int(kind == "Boss")
		if last:
			result = "Victory"
	else:
		lives = maxi(0, lives - 1)
		if kind != "Wave" or lives == 0:
			result = "Defeat"
		elif army.count({}) == army.size():
			gold = maxi(gold, maxi(1, economy_value("spin_cost")))
	highest = maxi(highest, wave)
	defeated += kills
	active = result.is_empty()
	if victory or active:
		for entry in army:
			if not entry.is_empty():
				entry.hp_ratio = 1.0
	if victory and active:
		wave += 1
	reset_reels()
	pending = {}
	if save():
		return true
	_restore_snapshot(before)
	return false

func snapshot() -> Dictionary:
	return {
		"version": SAVE_VERSION, "run_id": run_id, "army": army, "grid": grid,
		"credited_lines": credited_lines, "stage": stage, "difficulty": difficulty,
		"wave": wave, "capacity": capacity, "gold": gold, "lives": lives,
		"spins": spins, "nudged": nudged, "highest": highest, "defeated": defeated,
		"bosses": bosses, "earned": earned, "bonuses": bonuses, "result": result, "pending": pending
	}

func save() -> bool:
	save_failed = unreadable_checkpoint or not save_path.is_empty() and not profile._write_snapshot(save_path, snapshot())
	return not save_failed

func load_run() -> bool:
	if save_path.is_empty() or not FileAccess.file_exists(save_path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or (data.get("version") != 1 and data.get("version") != SAVE_VERSION):
		return false
	if not data.get("run_id") is String or data.run_id.length() != 32:
		return false
	if not data.get("result") in ["", "Victory", "Defeat"] or not BALANCE.waves.has(data.get("difficulty")):
		return false
	for field in ["stage", "wave", "capacity", "gold", "lives", "spins", "highest", "defeated", "bosses", "earned", "bonuses"]:
		if not Profile._integer(data.get(field)) or data[field] < 0:
			return false
	if data.stage < 1 or data.stage > profile.stage or data.wave < 1 or data.wave > BALANCE.waves[data.difficulty]:
		return false
	if not data.get("army") is Array or data.capacity < 5 or data.army.size() < data.capacity:
		return false
	var keys := {}
	for slot in data.army.size():
		var entry: Variant = data.army[slot]
		if not entry is Dictionary:
			return false
		if entry.is_empty():
			continue
		if not Profile._integer(entry.get("id")) or entry.id < 0 or entry.id >= CATALOG.heroes.size():
			return false
		if not Profile._integer(entry.get("xp")) or entry.xp < 0 or not entry.get("locked") is bool:
			return false
		if not (entry.get("hp_ratio") is float or entry.get("hp_ratio") is int) or entry.hp_ratio <= 0 or entry.hp_ratio > 1:
			return false
		entry.id = int(entry.id)
		entry.xp = int(entry.xp)
		if data.version == 1:
			if not Profile._integer(entry.get("rank")) or entry.rank < 1:
				return false
			var migrated := new_recruit(entry.id)
			migrated.merge(entry, true)
			migrated.legacy_level = int(entry.rank)
			migrated.erase("rank")
			entry = migrated
			data.army[slot] = entry
		if not entry.get("uid") is String or entry.uid.length() != 32 or keys.has(entry.uid):
			return false
		keys[entry.uid] = true
		if not Profile._integer(entry.get("stars")) or entry.stars < 0:
			return false
		entry.stars = int(entry.stars)
		if not Profile._integer(entry.get("legacy_level", 1)) or entry.get("legacy_level", 1) < 1:
			return false
		if not entry.get("promotions") is Array or entry.promotions.size() > Growth.DATA.promotion_levels.size():
			return false
		for tier in entry.promotions.size():
			var option: Variant = entry.promotions[tier]
			if not Profile._integer(option) or option < 0 or option >= Growth.DATA.subclasses[CATALOG.heroes[entry.id]["class"]][tier].size():
				return false
			if entry.xp < Growth.xp_at(int(Growth.DATA.promotion_levels[tier])):
				return false
			entry.promotions[tier] = int(option)
		if not entry.get("imprints") is Array or entry.imprints.size() > Growth.unlocked_slots(Growth.level(entry)):
			return false
		var seen := {}
		for id: Variant in entry.imprints:
			if not id is String or not Growth.DATA.imprints.has(id) or seen.has(id) or id == native_imprint(entry):
				return false
			seen[id] = true
	if not data.get("grid") is Array or not data.grid.size() in [0, 9] or data.grid.any(func(symbol): return not symbol in CATALOG.classes):
		return false
	if not data.get("credited_lines") is Dictionary or not data.get("nudged") is bool:
		return false
	var outcome: Variant = data.get("pending", {})
	if not outcome is Dictionary:
		return false
	if not outcome.is_empty():
		if not outcome.get("victory") is bool or not outcome.get("survivors") is Dictionary:
			return false
		if not Profile._integer(outcome.get("kills")) or outcome.kills < 0 or not data.result.is_empty():
			return false
		for slot: String in outcome.survivors:
			var ratio: Variant = outcome.survivors[slot]
			if not slot.is_valid_int() or int(slot) < 0 or int(slot) >= data.capacity or data.army[int(slot)].is_empty():
				return false
			if not (ratio is float or ratio is int) or ratio <= 0 or ratio > 1:
				return false
	data.pending = outcome
	_restore_snapshot(data)
	if pending.is_empty():
		compact_reserves()
	if data.version == 1:
		save()
	return true

func _restore_snapshot(data: Dictionary) -> void:
	army.assign(data.army)
	for field in snapshot():
		if field not in ["version", "army"]:
			set(field, int(data[field]) if typeof(get(field)) == TYPE_INT else data[field])
	active = result.is_empty()
