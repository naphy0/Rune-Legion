extends RefCounted

const ADMIN_SKILLS := preload("res://game/data/tactical_skills.json").data.relics
const DEFAULT_PATH := "user://legion_profile.json"
const CONFIG := preload("res://game/data/progression.json").data
const CATALOG := preload("res://game/data/legion.json").data
const VERSION := 7
const ACTIVE_RUN_PATH := "user://legion_active_run.json"
const ACTIVE_RUN_VERSION := 14
const NEWER_SAVE_NOTICE := "A newer game version made this save. No progress was changed."
const Campaign := preload("res://game/progression/campaign_rules.gd")
const Store := preload("res://game/progression/checkpoint_store.gd")
const Research := preload("res://game/progression/permanent_research.gd")
const CORE_DATA := preload("res://game/data/rune_cores.json").data
const RARITY_UNLOCKS := ["", "", "sr", "ssr", "ur"]
const ODDS_ORDER := ["start", "rare", "sr", "sr_chance", "ssr", "ssr_chance", "ur", "ur_chance"]

var admin_assisted := false
var admin_shop_unlocks: Array = []
var admin_core_unlocks: Array = []
var core_unlocks: Array = []
var tutorial := {}
var research_ledger := {}
var campaign_active := false
var crystals := 1
var stage := 1
var levels: Dictionary = {}
var milestones: Array = []
var campaign_records := {}
var speed_two_unlocked := false
var speed_three_unlocked := false
var saved_profile := {}
var unreadable := false
var wave_receipts: Dictionary = {}
var path: String
var active_run_path: String
var newer_save := false
var notice := ""

func _init(save_path := DEFAULT_PATH, checkpoint: Variant = null) -> void:
	path = save_path
	# Callers using a custom pair supply its checkpoint before profile migration.
	active_run_path = ACTIVE_RUN_PATH if path == DEFAULT_PATH else ""
	if checkpoint != null:
		active_run_path = String(checkpoint)
	if not path.is_empty():
		_load_profile()

func progress_protected() -> bool:
	if not newer_save:
		newer_save = Store.has_newer_schema(path, VERSION) or Store.has_newer_schema(active_run_path, ACTIVE_RUN_VERSION)
	if newer_save:
		notice = NEWER_SAVE_NOTICE
	return newer_save

func level(id: String) -> int:
	return int(levels.get(id, 0))

func faction_unlocked(faction: String) -> bool:
	var index: int = CATALOG.factions.find(faction)
	return index >= 0 and stage > index

func rarity_unlocked(index: int) -> bool:
	return index < 2 or level(RARITY_UNLOCKS[index]) > 0

func rarity_modifier() -> String:
	var selected := "start"
	for id in ODDS_ORDER:
		if level(id) > 0:
			selected = id
	return selected

func odds() -> Array:
	var selected := rarity_modifier()
	var weights: Array = CONFIG.odds[selected]
	var total := 0
	for weight in weights:
		total += int(weight)
	if weights.size() != CONFIG.rarities.size() or total != 10000 or weights.any(func(weight): return not _integer(weight) or weight < 0):
		push_error("Invalid rarity weights for " + selected)
		return [9500, 500, 0, 0, 0]
	weights = weights.duplicate()
	for index in range(2, weights.size()):
		if not rarity_unlocked(index):
			weights[0] += int(weights[index])
			weights[index] = 0
	return weights

func requirement(id: String) -> String:
	if not CONFIG.upgrades.has(id):
		return "Unknown upgrade"
	var node: Dictionary = CONFIG.upgrades[id]
	if level(id) >= node.costs.size():
		return "Fully researched"
	var missing := PackedStringArray()
	if stage < int(node.stage):
		missing.append("Unlock Stage %d" % node.stage)
	for prerequisite: String in node.requires:
		if level(prerequisite) == 0:
			missing.append(str(CONFIG.upgrades[prerequisite].name))
	return " • ".join(missing)

func cost(id: String) -> int:
	if not CONFIG.upgrades.has(id) or level(id) >= CONFIG.upgrades[id].costs.size():
		return 0
	return int(CONFIG.upgrades[id].costs[level(id)])

func can_buy(id: String) -> bool:
	return not campaign_active and requirement(id).is_empty() and crystals >= cost(id)

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var previous := _snapshot()
	crystals -= cost(id)
	levels[id] = level(id) + 1
	return _commit(previous)

func grant(amount: int, unlocked_stage := 1, milestone := "") -> bool:
	if amount < 0 or unlocked_stage < 1 or unlocked_stage > CONFIG.stages.size():
		return false
	var previous := _snapshot()
	crystals += amount
	stage = maxi(stage, unlocked_stage)
	if not milestone.is_empty() and not milestone in milestones:
		milestones.append(milestone)
		crystals += 3
	return _commit(previous)

# Credit and its receipt share one atomic profile replacement. Replaying an
# older run checkpoint can advance the run without issuing the reward again.
func credit_wave(run_id: String, wave: int, amount: int, unlocked_stage: int,
		milestone: String, first_clear: int, chapter := "", difficulty := "", cleared := false, repeat_clear := 0, clear_bonus := 0, legacy_endless := true) -> Dictionary:
	var receipt: Dictionary = wave_receipts.get(run_id, {})
	if receipt.get("terminal", false) or int(receipt.get("wave", 0)) >= wave:
		return receipt if int(receipt.wave) == wave and not receipt.get("defeat", false) else {"amount": 0, "bonus": 0}
	var previous := _snapshot()
	if wave >= 5 and chapter == Campaign.CHAPTERS[0]:
		speed_two_unlocked = true
	var bonus := 0
	if not chapter.is_empty():
		var key := Campaign.key(chapter, difficulty)
		var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0})
		if legacy_endless and chapter == Campaign.ENDLESS and wave <= int(record.get("paid_wave", 0)):
			amount = 0
		if legacy_endless and chapter == Campaign.ENDLESS and amount > 0:
			record.paid_wave = wave
		var reached := wave
		if not cleared and chapter in Campaign.CHAPTERS:
			reached = mini(wave + 1, int(Campaign.DATA.chapters[chapter].waves))
		record.highest = maxi(reached, int(record.highest))
		if chapter == Campaign.ENDLESS:
			record.highest_cleared = maxi(wave, endless_highest_clear())
		if cleared:
			if int(record.clears) == 0:
				bonus = clear_bonus
			else:
				amount += repeat_clear
			record.clears = int(record.clears) + 1
		campaign_records[key] = record
		if cleared and difficulty == "Normal" and clear_bonus == 0:
			var normal_key := Campaign.key(chapter, "Easy")
			var normal: Dictionary = campaign_records.get(normal_key, {"highest": 0, "clears": 0})
			normal.clears = maxi(1, int(normal.clears))
			campaign_records[normal_key] = normal
	if not milestone.is_empty() and not milestones.has(milestone):
		milestones.append(milestone)
		bonus += first_clear
	crystals += amount + bonus
	stage = maxi(stage, unlocked_stage)
	receipt = {"wave": wave, "amount": amount, "bonus": bonus, "terminal": cleared}
	wave_receipts[run_id] = receipt
	return receipt if _commit(previous) else {}

func record_attempt(chapter: String, difficulty: String, wave: int) -> bool:
	var key := Campaign.key(chapter, difficulty)
	var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0})
	if wave <= int(record.highest):
		return true
	var previous := _snapshot()
	if chapter == Campaign.ENDLESS:
		record.highest_cleared = endless_highest_clear()
	record.highest = wave
	campaign_records[key] = record
	return _commit(previous)

func credit_defeat(run_id: String, chapter: String, difficulty: String, wave: int, progress := 0, milestone := "", reach_bonus := 0) -> Dictionary:
	var prior: Dictionary = wave_receipts.get(run_id, {})
	if prior.get("terminal", false) or int(prior.get("wave", 0)) >= wave:
		return prior if int(prior.wave) == wave and prior.get("defeat", false) else {"amount": 0, "bonus": 0}
	var previous := _snapshot()
	var key := Campaign.key(chapter, difficulty)
	var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0})
	var bonus := 0
	if not milestone.is_empty() and not milestones.has(milestone):
		milestones.append(milestone)
		bonus = reach_bonus
	if chapter == Campaign.ENDLESS:
		record.highest_cleared = endless_highest_clear()
	record.highest = maxi(wave, int(record.highest))
	campaign_records[key] = record
	crystals += progress + bonus
	var receipt := {"wave": wave, "amount": progress, "bonus": bonus, "defeat": true, "terminal": true}
	wave_receipts[run_id] = receipt
	return receipt if _commit(previous) else {}

func unlock_core(id: String) -> bool:
	if not CORE_DATA.cores.has(id):
		return false
	if id in core_unlocks or not CORE_DATA.cores[id].get("locked", false):
		return true
	var previous := _snapshot()
	core_unlocks.append(id)
	return _commit(previous)

func endless_highest_clear() -> int:
	var record: Dictionary = campaign_records.get(Campaign.key(Campaign.ENDLESS, "Easy"), {})
	# Old records give greatest wave reached, including defeats.
	return int(record.get("highest_cleared", maxi(0, int(record.get("highest", 0)) - 1)))

func research_level(id: String) -> int:
	return research_ledger.get(id, []).size()

func research_requirements(id: String) -> PackedStringArray:
	var missing := PackedStringArray()
	var node := Research.node(id)
	for parent: String in node.requires:
		if research_level(parent) == 0 and Research.discovered(parent, research_ledger):
			missing.append("Purchase %s." % Research.node(parent).name)
	var undiscovered: Array = node.requires.filter(func(parent): return not Research.discovered(parent, research_ledger))
	if not undiscovered.is_empty():
		missing.append("Discover and purchase %d connected prerequisite%s." % [
			undiscovered.size(), "" if undiscovered.size() == 1 else "s"])
	var wave := int(node.get("endless_wave", 0))
	if wave > 0 and endless_highest_clear() < wave:
		missing.append(tr("Clear Endless Wave %d.") % wave)
	if node.has("clear") and not Campaign.cleared(campaign_records, node.clear.chapter, node.clear.difficulty):
		missing.append("Clear %s on %s." % [Campaign.DATA.chapters[node.clear.chapter].name, node.clear.difficulty])
	if node.has("branch_requirement"):
		var requirement: Dictionary = node.branch_requirement
		var count := Research.branch_count(requirement.branch, research_ledger)
		if count < int(requirement.count):
			missing.append("%s research · %d/%d purchased." % [Research.DATA.branches[requirement.branch].name, count, int(requirement.count)])
	return missing

func research_discovered(id: String) -> bool:
	return Research.discovered(id, research_ledger)

func research_blocker(id: String) -> String:
	if Research.node(id).is_empty() or (Research.DATA.nodes.has(id) and not research_discovered(id)):
		return "Undiscovered research."
	if research_level(id) > 0:
		return "Already purchased."
	var requirements := research_requirements(id)
	if not requirements.is_empty():
		return "\n".join(requirements)
	if campaign_active:
		return "Purchases unlock when the active campaign ends."
	if crystals < Research.cost(id):
		return "Need %d more Rune Crystals." % (Research.cost(id) - crystals)
	return ""

func buy_research(id: String) -> bool:
	if not research_blocker(id).is_empty():
		return false
	var previous := _snapshot()
	var paid := Research.cost(id, research_level(id))
	if not research_ledger.has(id):
		research_ledger[id] = []
	research_ledger[id].append(paid)
	crystals -= paid
	return _commit(previous)

func research_refund() -> int:
	var total := 0
	for payments: Array in research_ledger.values():
		for paid in payments:
			total += int(paid)
	return total

func reset_research() -> bool:
	if campaign_active or research_ledger.is_empty():
		return false
	var previous := _snapshot()
	crystals += research_refund()
	research_ledger.clear()
	return _commit(previous)

func save_tutorial(state: Dictionary) -> bool:
	var previous := _snapshot()
	tutorial = state.duplicate(true)
	return _commit(previous)

func reset() -> bool:
	if campaign_active:
		return false
	var previous := _snapshot()
	_apply({"crystals": 1, "stage": 1, "levels": {}, "milestones": [], "speed_three_unlocked": speed_three_unlocked})
	return _commit(previous, true)

func apply_verified_speed_purchase(result: Dictionary) -> bool:
	if result.get("status") != "verified" or result.get("product") != "rune_legion_speed_x3":
		return false
	if speed_three_unlocked:
		return true
	return _save_speed_unlocks(speed_two_unlocked, true)

func _save_speed_unlocks(two: bool, three: bool) -> bool:
	var previous := _snapshot()
	speed_two_unlocked = two
	speed_three_unlocked = three
	return _commit(previous)

func _has_qualifying_campaign_record() -> bool:
	var chapter: String = Campaign.CHAPTERS[0]
	for mode: String in Campaign.MODES:
		var record: Dictionary = campaign_records.get(Campaign.key(chapter, mode), {})
		if int(record.get("highest", 0)) > 5 or (int(record.get("clears", 0)) > 0 and Campaign.stage_limit(chapter, mode) >= 5):
			return true
	return false

func _snapshot() -> Dictionary:
	return {"version": VERSION, "admin_assisted": admin_assisted, "admin_shop_unlocks": admin_shop_unlocks.duplicate(), "admin_core_unlocks": admin_core_unlocks.duplicate(), "core_unlocks": core_unlocks.duplicate(), "tutorial": tutorial.duplicate(true), "research_ledger": research_ledger.duplicate(true), "crystals": crystals, "stage": stage, "levels": levels.duplicate(), "milestones": milestones.duplicate(), "campaign_records": campaign_records.duplicate(true), "speed_two_unlocked": speed_two_unlocked, "speed_three_unlocked": speed_three_unlocked, "wave_receipts": wave_receipts.duplicate(true)}

func _apply(data: Dictionary) -> void:
	admin_assisted = data.get("admin_assisted", false) == true
	admin_shop_unlocks = data.get("admin_shop_unlocks", []).duplicate()
	admin_core_unlocks = data.get("admin_core_unlocks", []).duplicate()
	core_unlocks = data.get("core_unlocks", []).duplicate()
	tutorial = data.get("tutorial", {}).duplicate(true)
	research_ledger = data.get("research_ledger", {}).duplicate(true)
	crystals = int(data.crystals)
	stage = int(data.stage)
	levels = data.levels.duplicate()
	milestones = data.milestones.duplicate()
	campaign_records = data.get("campaign_records", {}).duplicate(true)
	wave_receipts = data.get("wave_receipts", {}).duplicate(true)
	speed_two_unlocked = data.get("speed_two_unlocked", false) == true
	speed_three_unlocked = data.get("speed_three_unlocked", false) == true

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value))

func _read(file_path: String) -> Dictionary:
	return _validate(Store.read(file_path))

func _validate(data: Dictionary) -> Dictionary:
	if not _integer(data.get("version")) or int(data.version) not in [1, 2, 3, 4, 5, 6, VERSION]:
		return {}
	var shop_unlocks: Variant = data.get("admin_shop_unlocks", [])
	if not data.get("admin_assisted", false) is bool or not shop_unlocks is Array:
		return {}
	for id in shop_unlocks:
		if not id is String or not ADMIN_SKILLS.has(id):
			return {}
	var granted_cores: Variant = data.get("admin_core_unlocks", [])
	if not granted_cores is Array or granted_cores.any(func(id): return not id is String or not CORE_DATA.cores.has(id)):
		return {}
	var modes := Campaign.LEGACY_MODES if data.version < 3 else Campaign.MODES
	var records: Variant = data.get("campaign_records", {})
	if not records is Dictionary:
		return {}
	for key: String in records:
		var parts := key.split(":")
		if parts.size() != 2 or parts[1] not in modes:
			return {}
		var chapter: String = parts[0]
		if chapter not in Campaign.CHAPTERS and chapter != Campaign.ENDLESS:
			return {}
		var record: Variant = records[key]
		if not record is Dictionary or not record.get("discovered", false) is bool or not record.get("defeat_paid", false) is bool:
			return {}
		for field in ["highest", "clears", "paid_wave"]:
			var value: Variant = record.get(field, 0 if field == "paid_wave" else null)
			if not _integer(value) or value < 0:
				return {}
		if chapter == Campaign.ENDLESS:
			var highest_clear: Variant = record.get("highest_cleared", 0)
			if not _integer(highest_clear) or highest_clear < 0 or highest_clear > record.highest:
				return {}
			if parts[1] != modes[0] or record.clears != 0 or record.get("paid_wave", 0) > record.highest:
				return {}
		elif record.highest > Campaign.DATA.chapters[chapter].waves:
			return {}
	if not _integer(data.get("crystals")) or data.crystals < 0 or data.crystals > 1000000000:
		return {}
	if not _integer(data.get("stage")) or data.stage < 1 or data.stage > CONFIG.stages.size():
		return {}
	if not data.get("levels") is Dictionary or not data.get("milestones") is Array:
		return {}
	var ledger: Variant = data.get("research_ledger", {})
	if not ledger is Dictionary:
		return {}
	var spent := 0.0
	for id: String in ledger:
		var payments: Variant = ledger[id]
		if not payments is Array or payments.is_empty():
			return {}
		var known := not Research.node(id).is_empty() if data.version == VERSION else Research.PREVIOUS.nodes.has(id)
		if data.version in [4, 6, VERSION] and (not known or payments.size() != 1):
			return {}
		for payment in payments:
			if not _integer(payment) or payment <= 0:
				return {}
			spent += payment
	if spent + float(data.crystals) > 1000000000:
		return {}
	var tutorial_data: Variant = data.get("tutorial", {})
	if not tutorial_data is Dictionary:
		data.erase("tutorial")
	elif not tutorial_data.is_empty():
		for key in ["completed", "skipped", "encountered"]:
			var entries: Variant = tutorial_data.get(key)
			if not entries is Array or entries.any(func(id): return not id is String):
				data.erase("tutorial")
				break
	var unlocks: Variant = data.get("core_unlocks", [])
	if not unlocks is Array or unlocks.any(func(id): return not id is String or not CORE_DATA.cores.has(id)):
		return {}
	var receipts: Variant = data.get("wave_receipts", {})
	if not receipts is Dictionary:
		return {}
	for receipt: Variant in receipts.values():
		if not receipt is Dictionary or not receipt.get("defeat", false) is bool or not receipt.get("terminal", false) is bool:
			return {}
		for field in ["wave", "amount", "bonus"]:
			if not _integer(receipt.get(field)) or receipt[field] < 0:
				return {}
	var seen := {}
	var valid_milestones := _valid_milestones(modes)
	for milestone: Variant in data.milestones:
		if not milestone is String or not milestone in valid_milestones or seen.has(milestone):
			return {}
		seen[milestone] = true
	for id: String in data.levels:
		if not CONFIG.upgrades.has(id) or not _integer(data.levels[id]):
			return {}
		var node: Dictionary = CONFIG.upgrades[id]
		if data.levels[id] < 1 or data.levels[id] > node.costs.size() or data.stage < node.stage:
			return {}
		for parent: String in node.requires:
			if not _integer(data.levels.get(parent)) or data.levels[parent] < 1:
				return {}
	return data

static func _valid_milestones(modes := Campaign.MODES) -> Array:
	var keys := []
	for index in range(1, CONFIG.stages.size() + 1):
		keys.append("stage_%d" % index)
		for mode in ["Easy", "Normal", "Hard"]:
			for wave in range(5, 31, 5):
				keys.append("phase4_%d_%s_%d" % [index, mode, wave])
	for chapter: String in Campaign.CHAPTERS:
		for mode: String in modes:
			for wave in range(5, int(Campaign.DATA.chapters[chapter].waves) + 1, 5):
				keys.append("phase5_%s_%s_%d" % [chapter, mode, wave])
	return keys

func _load_profile() -> void:
	if progress_protected():
		return
	for candidate in Store.candidates(path):
		var data := _validate(candidate.data.duplicate(true))
		if data.is_empty():
			continue
		saved_profile = candidate.data
		_apply(data)
		if candidate.path != path:
			notice = "Recovered permanent progress from a backup."
		if data.version == 1:
			_migrate_legacy_stage_records()
		if data.version < 3:
			_migrate_campaign_difficulties()
		var migrate_speed := not data.has("speed_two_unlocked") and _has_qualifying_campaign_record()
		if migrate_speed and data.version < VERSION:
			speed_two_unlocked = true
		if data.version < VERSION:
			var before := _snapshot()
			var refund := research_refund()
			crystals += refund
			research_ledger.clear()
			if not _commit(before):
				unreadable = true
				notice = "Research migration could not be saved. Existing progress has been preserved."
				return
			if refund > 0:
				notice = "%d Rune Crystals refunded from previous research." % refund
		elif migrate_speed:
			_save_speed_unlocks(true, speed_three_unlocked)
		return
	if Store.exists(path):
		unreadable = true
		notice = "Permanent progress could not be read. Existing saves have been preserved."

func _migrate_legacy_stage_records() -> void:
	for index in range(1, CONFIG.stages.size() + 1):
		var chapter: String = Campaign.CHAPTERS[index - 1]
		for legacy in ["Easy", "Normal", "Hard"]:
			var limit: int = {"Easy": 10, "Normal": 20, "Hard": 30}[legacy]
			var mode := "Hard" if legacy == "Hard" else "Normal"
			for wave in range(5, limit + 1, 5):
				if "phase4_%d_%s_%d" % [index, legacy, wave] in milestones:
					var key := Campaign.key(chapter, mode)
					var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0})
					record.highest = maxi(int(record.highest), wave)
					record.clears = maxi(int(record.clears), int(wave == limit))
					campaign_records[key] = record
		if index < stage or Campaign.cleared(campaign_records, chapter, "Hard") or "stage_%d" % index in milestones:
			var key := Campaign.key(chapter, "Normal")
			var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0})
			record.clears = maxi(int(record.clears), 1)
			campaign_records[key] = record

func _migrate_campaign_difficulties() -> void:
	var old_records := campaign_records
	campaign_records = {}
	for key: String in old_records:
		var parts := key.split(":")
		campaign_records[Campaign.key(parts[0], Campaign.migrate_difficulty(parts[1]))] = old_records[key]
	# Preserve maps made available by the former Normal-clear rule.
	for index in range(1, Campaign.CHAPTERS.size()):
		if Campaign.cleared(old_records, Campaign.CHAPTERS[index - 1], "Normal"):
			var key := Campaign.key(Campaign.CHAPTERS[index], "Easy")
			var record: Dictionary = campaign_records.get(key, {"highest": 0, "clears": 0})
			record.discovered = true
			campaign_records[key] = record
	for index in milestones.size():
		var parts := String(milestones[index]).split("_")
		if parts[0] == "phase5":
			var mode_index := parts.size() - 2
			parts[mode_index] = Campaign.migrate_difficulty(parts[mode_index])
			milestones[index] = "_".join(parts)

func _write_snapshot(target: String, data: Dictionary) -> bool:
	return Store.write(target, data)

func _commit(previous: Dictionary, clear_backup := false) -> bool:
	if progress_protected():
		_apply(previous)
		return false
	if path.is_empty():
		return true
	if not unreadable:
		var committed := Store.commit(path, _snapshot(), saved_profile, clear_backup)
		if not committed.is_empty():
			saved_profile = committed
			notice = ""
			return true
	_apply(previous)
	notice = "Progress could not be saved. The change was cancelled."
	return false
