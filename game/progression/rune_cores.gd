extends RefCounted

const DATA := preload("res://game/data/rune_cores.json").data
const DEFINITIONS: Dictionary = DATA.cores

enum Event {
	WAVE_PREPARATION_STARTED, BEFORE_PAID_SPIN, AFTER_INITIAL_SYMBOLS_GENERATED,
	MATCHING_LINES_EVALUATED, FAILED_SPIN, SUCCESSFUL_MATCHING_LINE,
	CHARACTER_SUMMONED, ABSORPTION_COMPLETED, NUDGE_PERFORMED, CASCADE_STARTED,
	CASCADE_COMPLETED, SPIN_TRANSACTION_COMPLETED
}

var state: Dictionary
var spin_uses := {}
var notices: Array[Dictionary] = []
var rules: Dictionary = DATA
var handlers := {}

func _init() -> void:
	handlers = {
		"grant": _grant, "discount": _discount, "guarantee": _guarantee,
		"absorption_guarantee": _absorption_guarantee, "reroll": _reroll,
		"gold": _gold, "twin": _twin, "cascade": _cascade,
		"class_weight": _class_notice, "rarity_weight": _rarity_notice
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
		"magnet": "", "blood": "", "uses": {}, "grants": {"spin": 0, "nudge": 0},
		"spent": {"spin": 0, "nudge": 0}, "base_nudges_spent": int(legacy_nudged)
	}
	begin_action()

func begin_wave() -> void:
	state.wave_paid = 0
	state.uses = {}
	state.grants = {"spin": 0, "nudge": 0}
	state.spent = {"spin": 0, "nudge": 0}
	state.base_nudges_spent = 0
	state.blood = ""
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
	if core.is_empty() or equipped(id) or not core.get("eligible", true):
		return false
	for research: String in core.get("research", {}):
		if profile.level(research) < int(core.research[research]):
			return false
	return rules.rarity_weights.get(core.rarity, 0) > 0

func effects(category: String) -> Array:
	return state.sockets.filter(func(id): return definition(id).get("effect") == category)

func adjusted_cost(cost: int) -> int:
	var price := float(cost)
	for id: String in effects("discount"):
		price *= float(definition(id).parameters.multiplier)
	return maxi(0, roundi(price))

func effective_classes(base: PackedFloat32Array, classes: Array) -> PackedFloat32Array:
	var result := base.duplicate()
	var index := classes.find(state.magnet)
	if index >= 0:
		for id: String in effects("class_weight"):
			result[index] *= float(definition(id).parameters.multiplier)
	return result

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
		if not available(id):
			continue
		var conditions: Dictionary = core.get("conditions", {})
		if conditions.has("paid_spin") and int(conditions.paid_spin) != state.wave_paid:
			continue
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
	if context.random.randf() < float(parameters.chance):
		context.extra = true
		activate(id, "An extra %s joins the army." % context["class"])

func _cascade(id: String, parameters: Dictionary, context: Dictionary) -> void:
	if not context.paid or context.lines.is_empty() or context.refills >= mini(int(parameters.refills), int(rules.cascade_safety_limit)):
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
	var available_ids: Array = rules.cores.keys().filter(func(id): return eligible(id, profile))
	for _choice in mini(available_ids.size(), int(rules.offer_size)):
		var counts := {}
		for id: String in available_ids:
			var rarity: String = definition(id).rarity
			counts[rarity] = int(counts.get(rarity, 0)) + 1
		var weights := PackedFloat32Array()
		for id: String in available_ids:
			var rarity: String = definition(id).rarity
			weights.append(float(rules.rarity_weights[rarity]) / int(counts[rarity]))
		var index := random.rand_weighted(weights)
		state.offer.append(available_ids.pop_at(index))
	if state.offer.is_empty():
		state.receipts[str(threshold)] = "unavailable"
	else:
		state.milestone = threshold

func close_offer(receipt: String) -> void:
	state.receipts[str(int(state.milestone))] = receipt
	state.offer = []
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
	state.sockets[socket] = id
	dispatch(Event.WAVE_PREPARATION_STARTED, {}, id)

func status(id: String) -> String:
	var core := definition(id)
	match core.effect:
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
	for field in ["magnet", "blood"]:
		if data[field] != "" and data[field] not in classes:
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
	return data.base_nudges_spent <= 1 and data.spent.spin <= data.grants.spin and data.spent.nudge <= data.grants.nudge

static func _count(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == floor(value)
