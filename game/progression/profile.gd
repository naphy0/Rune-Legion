extends RefCounted

const CONFIG := preload("res://game/data/progression.json").data
const CATALOG := preload("res://game/data/legion.json").data
const VERSION := 1
const Research := preload("res://game/progression/permanent_research.gd")
const CORE_DATA := preload("res://game/data/rune_cores.json").data
const RARITY_UNLOCKS := ["", "", "sr", "ssr", "ur"]
const ODDS_ORDER := ["start", "rare", "sr", "sr_chance", "ssr", "ssr_chance", "ur", "ur_chance"]

var core_unlocks: Array = []
var tutorial := {}
var research_ledger := {}
var campaign_active := false
var crystals := 0
var stage := 1
var levels: Dictionary = {}
var milestones: Array = []
var wave_receipts: Dictionary = {}
var path: String
var notice := ""

func _init(save_path := "user://legion_profile.json") -> void:
	path = save_path
	if not path.is_empty():
		_load_profile()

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
		milestone: String, first_clear: int) -> Dictionary:
	var receipt: Dictionary = wave_receipts.get(run_id, {})
	if int(receipt.get("wave", 0)) >= wave:
		return receipt if int(receipt.wave) == wave else {"amount": 0, "bonus": 0}
	var previous := _snapshot()
	var bonus := 0
	if not milestone.is_empty() and not milestones.has(milestone):
		milestones.append(milestone)
		bonus = first_clear
	crystals += amount + bonus
	stage = maxi(stage, unlocked_stage)
	receipt = {"wave": wave, "amount": amount, "bonus": bonus}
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

func research_level(id: String) -> int:
	return research_ledger.get(id, []).size()

func research_blocker(id: String) -> String:
	if not Research.DATA.nodes.has(id):
		return "Unknown research"
	if campaign_active:
		return "Available between campaigns"
	var node: Dictionary = Research.DATA.nodes[id]
	if research_level(id) >= int(node.levels):
		return "Max level"
	for parent: String in node.requires:
		if research_level(parent) == 0:
			return "Prerequisites incomplete"
	if crystals < Research.cost(id, research_level(id)):
		return "Insufficient Rune Crystals"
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
	_apply({"crystals": 0, "stage": 1, "levels": {}, "milestones": []})
	return _commit(previous, true)

func _snapshot() -> Dictionary:
	return {"version": VERSION, "core_unlocks": core_unlocks.duplicate(), "tutorial": tutorial.duplicate(true), "research_ledger": research_ledger.duplicate(true), "crystals": crystals, "stage": stage, "levels": levels.duplicate(), "milestones": milestones.duplicate(), "wave_receipts": wave_receipts.duplicate(true)}

func _apply(data: Dictionary) -> void:
	core_unlocks = data.get("core_unlocks", []).duplicate()
	tutorial = data.get("tutorial", {}).duplicate(true)
	research_ledger = data.get("research_ledger", {}).duplicate(true)
	crystals = int(data.crystals)
	stage = int(data.stage)
	levels = data.levels.duplicate()
	milestones = data.milestones.duplicate()
	wave_receipts = data.get("wave_receipts", {}).duplicate(true)

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value))

func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(file_path)) != OK:
		return {}
	var data: Variant = parser.data
	if not data is Dictionary or data.get("version") != VERSION:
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
	for payments in ledger.values():
		if not payments is Array or payments.is_empty():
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
		if not receipt is Dictionary:
			return {}
		for field in ["wave", "amount", "bonus"]:
			if not _integer(receipt.get(field)) or receipt[field] < 0:
				return {}
	var seen := {}
	for milestone: Variant in data.milestones:
		if not milestone is String or not milestone in _valid_milestones() or seen.has(milestone):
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

static func _valid_milestones() -> Array:
	var keys := []
	for index in range(1, CONFIG.stages.size() + 1):
		keys.append("stage_%d" % index)
		for mode in ["Easy", "Normal", "Hard"]:
			for wave in range(5, 31, 5):
				keys.append("phase4_%d_%s_%d" % [index, mode, wave])
	return keys

func _load_profile() -> void:
	var data := _read(path)
	if not data.is_empty():
		_apply(data)
		return
	var backup := _read(path + ".bak")
	if not backup.is_empty():
		_apply(backup)
		notice = "Recovered permanent progress from the backup."
	elif FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
		notice = "Saved progress could not be read. A fresh profile was loaded."

func _write_snapshot(target: String, data: Dictionary) -> bool:
	var file := FileAccess.open(target + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return false
	return DirAccess.rename_absolute(target + ".tmp", target) == OK

func _commit(previous: Dictionary, clear_backup := false) -> bool:
	if path.is_empty():
		return true
	# Back up the last valid state before atomically replacing the primary save.
	var current := _snapshot()
	if _write_snapshot(path + ".bak", current if clear_backup else previous) and _write_snapshot(path, current):
		notice = ""
		return true
	_apply(previous)
	notice = "Progress could not be saved. The change was cancelled."
	return false
