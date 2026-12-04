extends RefCounted

const DATA := preload("res://game/data/rune_cores.json").data
const WILD := "Wild" # On-disk compatibility key. The UI calls it Joker.
const EXPANSION := ["merchant_purse", "binding_nail", "mercenary_contract", "essence_leaf",
	"foresight_lens", "joker_seed", "tricksters_note", "rewind_clock", "echo_lantern",
	"mystic_torch", "golden_chalice", "jokers_blessing", "cycle_rune", "dark_note",
	"tricksters_cube", "fortune_clover", "joker_candle", "golden_destiny"]
const EXPANSION_DEFAULTS := {"free_rerolls": 0, "chalice": 0, "rewind": false,
	"leaf": false, "bound": {}, "foresight": false, "candle": -1, "clover": -1,
	"destiny": -1, "contracts": 0, "jackpot_paid": false}
const DEFINITIONS: Dictionary = DATA.cores

enum Event {
	WAVE_PREPARATION_STARTED, BEFORE_PAID_SPIN, AFTER_INITIAL_SYMBOLS_GENERATED,
	MATCHING_LINES_EVALUATED, FAILED_SPIN, SUCCESSFUL_MATCHING_LINE,
	CHARACTER_SUMMONED, ABSORPTION_COMPLETED, NUDGE_PERFORMED, CASCADE_STARTED,
	CASCADE_COMPLETED, SPIN_TRANSACTION_COMPLETED, INITIAL_BOARD_TRANSFORMED,
	CHARACTER_RARITY_ROLLED, BOARD_RESOLVED
}

var state: Dictionary
var spin_uses := {}
var notices: Array[Dictionary] = []
var rules: Dictionary = DATA
var base_nudges := 1
var handlers := {}

func _init() -> void:
	handlers = {
		"grant": _grant, "discount": _discount, "guarantee": _guarantee,
		"absorption_guarantee": _absorption_guarantee, "reroll": _reroll,
		"gold": _gold, "twin": _twin, "cascade": _cascade,
		"class_weight": _class_notice, "rarity_weight": _rarity_notice,
		"class_ban": _ban_notice, "memory": _memory, "corner": _corner,
		"repair": _repair, "cascade_limit": _endless, "triple": _triple,
		"ascend": _ascend, "resonance": _resonance, "harvest": _harvest,
		"reverse": _reverse, "nudge_refund": _nudge_refund, "spin_refund": _spin_refund, "essence_leaf": _essence_leaf,
		"cross": _cross, "diagonal": _diagonal
	}
	reset()

func reset(legacy_nudged := false, legacy_spins := 0) -> void:
	var sockets := []
	sockets.resize(int(rules.sockets))
	sockets.fill("")
	state = {
		"sockets": sockets, "unlocked": int(rules.starting_sockets), "paid": 0,
		"wave_paid": legacy_spins, "receipts": {}, "offer": [], "milestone": 0,
		"incoming": "", "replace": -1, "declining": false,
		"magnet": "", "blood": "", "ban": "", "memory_cell": -1, "memory_symbol": "",
		"soul_progress": 0, "soul_pending": 0, "wild_classes": {}, "uses": {}, "grants": {"spin": 0, "nudge": 0},
		"spent": {"spin": 0, "nudge": 0}, "base_nudges_spent": int(legacy_nudged)
	}
	state.merge(EXPANSION_DEFAULTS.duplicate(true))
	begin_action()

func begin_wave() -> void:
	state.wave_paid = 0
	state.uses = {}
	state.grants = {"spin": 0, "nudge": 0}
	state.spent = {"spin": 0, "nudge": 0}
	state.base_nudges_spent = 0
	state.blood = ""
	clear_memory()
	state.wild_classes = {}
	for field: String in ["chalice", "rewind", "leaf", "bound", "foresight", "candle", "clover", "destiny", "jackpot_paid"]:
		state[field] = EXPANSION_DEFAULTS.duplicate(true)[field]
	begin_action()
	dispatch(Event.WAVE_PREPARATION_STARTED)

func begin_action() -> void:
	spin_uses.clear()
	notices.clear()

func equipped(id: String) -> bool:
	return id in state.sockets

func definition(id: String) -> Dictionary:
	return rules.cores.get(id, {})

func eligible(id: String, profile) -> bool:
	var core := definition(id)
	if id in EXPANSION and not rules.get("expansion", false):
		return false
	if core.is_empty() or equipped(id) or not core.get("eligible", true):
		return false
	if core.get("locked", false) and id not in profile.core_unlocks:
		return false
	if core.has("requires_core") and not equipped(core.requires_core):
		return false
	for research: String in core.get("research", {}):
		if profile.level(research) < int(core.research[research]):
			return false
	return rules.rarity_weights.get(offer_rarity(id), 0) > 0

func offer_rarity(id: String) -> String:
	return "Rare" if id == "cross" and not rules.get("expansion", false) else definition(id).rarity

func effects(category: String) -> Array:
	return state.sockets.filter(func(id): return definition(id).get("effect") == category)

func adjusted_cost(cost: int) -> int:
	var price := float(cost)
	for id: String in effects("discount"):
		price *= float(definition(id).parameters.multiplier)
	return maxi(0, roundi(price))

func paid_cost(cost: int) -> int:
	var price := adjusted_cost(cost)
	if state.rewind and equipped("rewind_clock"):
		price -= 25
	if state.leaf and equipped("essence_leaf"):
		price = roundi(maxi(0, price) * 0.5)
	return maxi(0, price)

func _essence_leaf(id: String, _parameters: Dictionary, _context: Dictionary) -> void:
	state.leaf = true
	activate(id, "Next paid spin costs half.")

func joker_chance() -> float:
	return (0.015 if equipped("joker_seed") else 0.0) + (0.02 if equipped("wild") else 0.0)

func place_jokers(board: Array, free: Array, random: RandomNumberGenerator) -> void:
	var chance := joker_chance()
	var forced := []
	if equipped("dark_note") and state.wave_paid == 1:
		forced.append("dark_note")
	if equipped("tricksters_note") and int(state.paid) % 6 == 0:
		forced.append("tricksters_note")
	for id: String in forced:
		if free.is_empty():
			break
		var cell: int = free.pop_at(random.randi_range(0, free.size() - 1))
		board[cell] = WILD
		activate(id, "Joker in cell %d." % (cell + 1))
	if chance <= 0.0:
		return
	for cell: int in free:
		if board[cell] != WILD and random.randf() < chance:
			board[cell] = WILD
			notices.append({"id": "wild" if equipped("wild") else "joker_seed", "message": "Joker in cell %d." % (cell + 1)})

func effective_classes(base: PackedFloat32Array, classes: Array) -> PackedFloat32Array:
	var result := base.duplicate()
	var index := classes.find(state.magnet)
	if index >= 0:
		for id: String in effects("class_weight"):
			result[index] *= float(definition(id).parameters.multiplier)
	var excluded := classes.find(banned_class())
	if excluded >= 0:
		result[excluded] = 0.0
		# An edited weight table may leave every eligible class at zero.
		if result.count(0.0) == result.size():
			result.fill(1.0)
			result[excluded] = 0.0
	return result

func banned_class() -> String:
	return state.ban if not effects("class_ban").is_empty() else ""

func effective_rarities(base: Array) -> Array:
	var weights := base.duplicate()
	for id: String in effects("rarity_weight"):
		for index in range(1, weights.size()):
			weights[index] *= float(definition(id).parameters.multiplier)
	var total := 0.0
	for weight in weights:
		total += float(weight)
	var normalized := []
	for weight in weights:
		normalized.append(float(weight) / total)
	return normalized

func dispatch(event: Event, context: Dictionary = {}, only_id := "") -> void:
	var trigger: String = Event.find_key(event).to_lower()
	var ids: Array = state.sockets.filter(func(id):
		return (only_id.is_empty() or id == only_id) and definition(id).get("trigger") == trigger)
	ids.sort_custom(func(a, b):
		var first := int(definition(a).get("priority", 100))
		var second := int(definition(b).get("priority", 100))
		return a < b if first == second else first < second)
	for id: String in ids:
		var core := definition(id)
		if not available(id) or (core.has("requires_core") and not equipped(core.requires_core)):
			continue
		if context.get("special", false) and core.effect in ["twin", "triple", "absorption_guarantee"]:
			continue
		var conditions: Dictionary = core.get("conditions", {})
		if conditions.has("paid_spin") and int(conditions.paid_spin) != state.wave_paid:
			continue
		if handlers.has(core.effect):
			var handler: Callable = handlers[core.effect]
			handler.call(id, core.parameters, context)

func available(id: String) -> bool:
	var core := definition(id)
	return (int(core.get("wave_limit", 0)) == 0 or int(state.uses.get(id, 0)) < int(core.wave_limit)) and (
		int(core.get("spin_limit", 0)) == 0 or int(spin_uses.get(id, 0)) < int(core.spin_limit))

func activate(id: String, message: String) -> void:
	var core := definition(id)
	if core.has("wave_limit"):
		state.uses[id] = int(state.uses.get(id, 0)) + 1
	if core.has("spin_limit"):
		spin_uses[id] = int(spin_uses.get(id, 0)) + 1
	notices.append({"id": id, "message": message})

func _grant(id: String, parameters: Dictionary, _context: Dictionary) -> void:
	var resource: String = parameters.resource
	state.grants[resource] += int(parameters.amount)
	activate(id, "+%d %s this wave." % [int(parameters.amount), "paid spin" if resource == "spin" else "Nudge"])

func allowance(resource: String) -> int:
	var enabled := effects("grant").any(func(id): return definition(id).parameters.resource == resource)
	return maxi(0, int(state.grants[resource]) - int(state.spent[resource])) if enabled else 0

func _discount(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	if context.base_cost > context.cost:
		activate(id, "Saved %d Gold." % (context.base_cost - context.cost))

func _absorption_guarantee(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	state.blood = context["class"]
	activate(id, "%s line primed for the next paid spin." % state.blood)

func consume_blood(context: Dictionary) -> void:
	if state.blood.is_empty() or effects("absorption_guarantee").is_empty():
		return
	context.guaranteed = state.blood
	state.blood = ""
	for id: String in effects("absorption_guarantee"):
		notices.append({"id": id, "message": "%s line guaranteed." % context.guaranteed})

func _guarantee(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	if context.guaranteed.is_empty():
		context.guaranteed = context.pick_class.call()
	activate(id, "%s line guaranteed." % context.guaranteed)

func _reroll(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if not context.lines.is_empty() or context.remaining <= 0:
		return
	activate(id, "Free reroll sequence started.")
	for attempt in mini(int(parameters.attempts), int(context.remaining)):
		context.remaining -= 1
		context.reroll.call(id, attempt + 1, context)
		if not context.lines.is_empty():
			break

func _gold(id: String, parameters: Dictionary, context: Dictionary) -> void:
	context.gold += int(parameters.amount)
	activate(id, "+%d Gold for the matching line." % int(parameters.amount))

func _twin(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if context.count == 1 and context.random.randf() < float(parameters.chance):
		context.count = 2
		activate(id, "An extra %s joins the army." % context["class"])

func _cascade(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if not context.paid or context.lines.is_empty() or context.refills >= cascade_limit(int(parameters.refills)):
		return
	context.cascade = true
	activate(id, "Cascade %d · winning symbols cleared." % (context.refills + 1))

func _class_notice(id: String, _parameters: Dictionary, _context: Dictionary) -> void:
	if not state.magnet.is_empty():
		_notice_once(id, "%s symbol weight increased." % state.magnet)

func _rarity_notice(id: String, _parameters: Dictionary, _context: Dictionary) -> void:
	_notice_once(id, "Non-Common rarity weights increased.")

func _notice_once(id: String, message: String) -> void:
	if not notices.any(func(notice): return notice.id == id):
		activate(id, message)

func next_milestone() -> int:
	for threshold in rules.milestones:
		if not state.receipts.has(str(int(threshold))):
			return int(threshold)
	return 0

func create_offer(profile, random: RandomNumberGenerator) -> void:
	var threshold := next_milestone()
	if not state.offer.is_empty() or threshold == 0 or state.paid < threshold:
		return
	state.offer = roll_offer(profile, random)
	if state.offer.is_empty():
		state.receipts[str(threshold)] = "unavailable"
	else:
		state.milestone = threshold

func roll_offer(profile, random: RandomNumberGenerator) -> Array:
	var offer := []
	var available_ids: Array = rules.cores.keys().filter(func(id): return eligible(id, profile))
	for _choice in mini(available_ids.size(), int(rules.offer_size)):
		var counts := {}
		for id: String in available_ids:
			var rarity := offer_rarity(id)
			counts[rarity] = int(counts.get(rarity, 0)) + 1
		var weights := PackedFloat32Array()
		for id: String in available_ids:
			var rarity := offer_rarity(id)
			weights.append(float(rules.rarity_weights[rarity]) / int(counts[rarity]))
		var index := random.rand_weighted(weights)
		offer.append(available_ids.pop_at(index))
	return offer

func close_offer(receipt: String) -> void:
	state.receipts[str(int(state.milestone))] = receipt
	state.offer = []
	state.erase("offer_rerolls")
	state.erase("offer_attempts")
	state.milestone = 0
	clear_decision()

func clear_decision() -> void:
	state.incoming = ""
	state.replace = -1
	state.declining = false

func equip(socket: int, id: String) -> void:
	var old: String = state.sockets[socket]
	if definition(old).get("effect") == "absorption_guarantee":
		state.blood = ""
	if definition(old).get("effect") == "memory":
		clear_memory()
	var transient := {"golden_chalice": "chalice", "rewind_clock": "rewind", "essence_leaf": "leaf",
		"foresight_lens": "foresight", "joker_candle": "candle", "binding_nail": "bound",
		"fortune_clover": "clover", "golden_destiny": "destiny"}
	if transient.has(old):
		var field: String = transient[old]
		state[field] = EXPANSION_DEFAULTS.duplicate(true)[field]
	state.sockets[socket] = id
	dispatch(Event.WAVE_PREPARATION_STARTED, {}, id)

func status(id: String) -> String:
	var core := definition(id)
	if core.has("requires_core") and not equipped(core.requires_core):
		return "Needs Cascade"
	match core.effect:
		"golden_chalice":
			return "%d Gold banked" % int(state.chalice)
		"mercenary_contract":
			return "%d/2 contracts used" % int(state.contracts)
		"tricksters_note", "golden_destiny":
			var interval := 6 if id == "tricksters_note" else 5
			return "%d/%d paid spins" % [int(state.paid) % interval, interval]
		"essence_leaf", "rewind_clock":
			if (id == "essence_leaf" and state.leaf) or (id == "rewind_clock" and state.rewind):
				return "Next spin discounted"
		"joker_candle":
			if state.candle >= 0:
				return "Joker → Reel %d" % (int(state.candle) + 1)
		"foresight_lens":
			if state.foresight:
				return "Reel 1 preview ready"
		"class_ban":
			return state.ban if not state.ban.is_empty() else "Choose class"
		"memory":
			if int(state.memory_cell) >= 0:
				return "Cell %d locked" % (int(state.memory_cell) + 1)
		"harvest":
			return "%d/%d absorbed" % [int(state.soul_progress), int(core.parameters.threshold)]
		"absorption_guarantee":
			if not state.blood.is_empty():
				return "%s primed" % state.blood
		"class_weight":
			return "Class · %s" % state.magnet if not state.magnet.is_empty() else "Choose class"
	if int(core.get("wave_limit", 0)) > 0 and int(state.uses.get(id, 0)) >= int(core.wave_limit):
		return "Used this wave"
	if core.get("conditions", {}).has("paid_spin") and state.wave_paid >= int(core.conditions.paid_spin):
		return "Window passed"
	return "Ready" if core.has("wave_limit") or core.has("spin_limit") else "Active"

func valid_state(data: Variant, classes: Array) -> bool:
	if not data is Dictionary:
		return false
	for field in state:
		if field == "offer_rerolls":
			continue
		if not data.has(field) or (typeof(data[field]) != typeof(state[field]) and not (
			state[field] is int and data[field] is float and data[field] == floor(data[field]))):
			return false
	for field in ["unlocked", "paid", "wave_paid", "milestone", "base_nudges_spent"]:
		if data[field] < 0:
			return false
	if data.unlocked > int(rules.sockets) or data.unlocked < int(rules.starting_sockets) or data.sockets.size() != int(rules.sockets):
		return false
	var seen := {}
	for index in data.sockets.size():
		var id: Variant = data.sockets[index]
		if not id is String:
			return false
		if id.is_empty():
			continue
		if index >= data.unlocked or not rules.cores.has(id) or seen.has(id):
			return false
		seen[id] = true
	for id in data.offer:
		if not id is String or not rules.cores.has(id) or seen.has(id):
			return false
		seen[id] = true
	for field in ["magnet", "blood", "ban", "memory_symbol"]:
		if data[field] != "" and data[field] not in classes:
			return false
	for field: String in ["candle", "clover", "destiny"]:
		if data[field] < -1 or data[field] >= (3 if field == "candle" else 9):
			return false
	if data.contracts < 0 or data.contracts > 2 or data.free_rerolls < 0 or data.free_rerolls > 2 or int(data.chalice) not in [0, 100, 200, 300]:
		return false
	for cell: String in data.bound:
		if not cell.is_valid_int() or int(cell) not in range(9) or data.bound[cell] not in classes:
			return false
	var offer_rerolls: Variant = data.get("offer_rerolls", 0)
	var offer_attempts: Variant = data.get("offer_attempts", offer_rerolls)
	if not _count(offer_attempts) or offer_attempts < offer_rerolls or (data.offer.is_empty() and offer_attempts != 0):
		return false
	if not _count(offer_rerolls) or (data.offer.is_empty() and offer_rerolls != 0):
		return false
	if data.offer.is_empty():
		if data.milestone != 0 or data.incoming != "" or data.replace != -1 or data.declining:
			return false
	elif not rules.milestones.any(func(threshold): return int(threshold) == int(data.milestone)) or data.paid < data.milestone or data.receipts.has(str(int(data.milestone))):
		return false
	if data.incoming != "" and (data.incoming not in data.offer or data.declining):
		return false
	if data.replace != -1 and (data.incoming == "" or data.replace < 0 or data.replace >= data.unlocked or data.sockets[int(data.replace)] == ""):
		return false
	for field in ["grants", "spent"]:
		for resource in ["spin", "nudge"]:
			if not _count(data[field].get(resource)):
				return false
	for id in data.uses:
		if not rules.cores.has(id) or not _count(data.uses[id]):
			return false
	if not _count(data.soul_progress) or not _count(data.soul_pending) or data.memory_cell < -1 or data.memory_cell >= 9:
		return false
	if (data.memory_cell == -1) != data.memory_symbol.is_empty():
		return false
	for symbol in data.wild_classes.values():
		if symbol not in classes:
			return false
	return data.base_nudges_spent <= base_nudges and data.spent.spin <= data.grants.spin and data.spent.nudge <= data.grants.nudge

static func _count(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == floor(value)

func clear_memory() -> void:
	state.memory_cell = -1
	state.memory_symbol = ""

func _memory(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	if int(state.memory_cell) >= 0:
		context.memory_cell = int(state.memory_cell)
		context.memory_symbol = state.memory_symbol
		activate(id, "Held %s in cell %d." % [state.memory_symbol, int(state.memory_cell) + 1])
		clear_memory()

func _ban_notice(id: String, _parameters: Dictionary, _context: Dictionary) -> void:
	if not state.ban.is_empty():
		_notice_once(id, "%s excluded from random symbols." % state.ban)

func _corner(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	var corners := [0, 2, 6, 8]
	for cell: int in corners:
		if cell not in context.free:
			continue
		var others := corners.filter(func(index): return index != cell)
		var symbol: String = context.board[others[0]]
		if symbol == WILD or symbol == banned_class() or context.board[cell] == symbol:
			continue
		if others.all(func(index): return context.board[index] == symbol):
			context.board[cell] = symbol
			activate(id, "Matched the fourth corner to %s." % symbol)
			return

func _repair(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if not context.lines.is_empty():
		return
	var board: Array = context.repair.call(parameters)
	if board.is_empty():
		return
	activate(id, "Copied an adjacent symbol." if not parameters.has("cells") else "Regenerated %d cells." % int(parameters.cells))
	context.apply_board.call(id, board, context)

func cascade_limit(base: int) -> int:
	for id: String in effects("cascade_limit"):
		var core := definition(id)
		if equipped(core.requires_core):
			base = maxi(base, int(core.parameters.refills))
	return mini(base, int(rules.cascade_safety_limit))

func _endless(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	if context.refill > int(definition("cascade").parameters.refills):
		_notice_once(id, "Extended the cascade chain.")

func _triple(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if context.random.randf() < float(parameters.chance):
		context.count = 3
		activate(id, "Three %s recruits from one line." % context["class"])

func _ascend(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if context.next_rarity >= 0 and context.random.randf() < float(parameters.chance):
		context.rarity = context.next_rarity
		activate(id, "Upgraded a %s recruit." % context["class"])

func _resonance(id: String, parameters: Dictionary, context: Dictionary) -> void:
	for symbol: String in context.classes:
		if int(context.classes[symbol]) >= int(parameters.threshold):
			context.bonus.append(symbol)
			activate(id, "Resonance summoned one more %s." % symbol)

func _harvest(id: String, parameters: Dictionary, _context: Dictionary) -> void:
	state.soul_progress += 1
	if state.soul_progress >= int(parameters.threshold):
		state.soul_progress -= int(parameters.threshold)
		state.soul_pending += 1
		activate(id, "Free summon charged.")

func _reverse(id: String, _parameters: Dictionary, context: Dictionary) -> void:
	if context.reverse:
		activate(id, "Nudged upward.")

func _nudge_refund(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if context.success == parameters.success and not context.refunded and context.random.randf() < float(parameters.chance):
		context.refunded = true
		activate(id, "Nudge charge refunded.")

func _spin_refund(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if context.random.randf() < float(parameters.chance):
		context.refund = context.cost
		activate(id, "Refunded %d Gold." % int(context.cost))

func _cross(id: String, parameters: Dictionary, context: Dictionary) -> void:
	var rows: Array = context.lines.filter(func(index): return index < 3)
	var columns: Array = context.lines.filter(func(index): return index >= 3 and index < 6)
	if rows.is_empty() or columns.is_empty() or not context.fresh.any(func(index): return index < 6):
		return
	context.gold += int(parameters.gold)
	activate(id, "+%d Gold for intersecting lines." % int(parameters.gold))

func _diagonal(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if context.line_index >= 6:
		_gold(id, parameters, context)

func can_restore(id: String) -> bool:
	return equipped("echo_crystal") and available("echo_crystal") and equipped(id) and (
		id in definition("echo_crystal").parameters.targets and int(state.uses.get(id, 0)) > 0
		and (id != "blood" or state.blood.is_empty()))

func restore_activation(id: String) -> bool:
	if not can_restore(id):
		return false
	state.uses[id] -= 1
	activate("echo_crystal", "%s activation restored." % definition(id).name)
	return true
