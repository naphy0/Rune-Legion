extends RefCounted

const DATA := preload("res://game/data/tactical_skills.json").data
const LEGACY := preload("res://game/data/combat_relics.json").data
const LEGACY_METEOR := "legacy_meteor_stone"
const NEW_LEGACY_COLLISIONS := ["war_drum", "ricochet_crystal"]
const Profile := preload("res://game/progression/profile.gd")

var state: Dictionary
var price_discount := 0
var first_purchase_discount := 0
var reroll_discount := 0
var refund_fraction := 0.5
var allowed: Array = []
var rarity_weights: Dictionary = DATA.rarity_weights

func _init() -> void:
	reset(false)

func reset(_active: bool) -> void:
	var slots := []
	slots.resize(int(DATA.max_slots))
	slots.fill({})
	state = {"tactical_meteor_catalog": true, "tactical_batch_2d": true, "essence": 0, "slots": slots,
		"unlocked": int(DATA.starting_slots), "stock": [], "refresh_wave": 0, "unread_stock": false, "attempt_receipts": {}, "rerolls": 0}

func definition(id: String) -> Dictionary:
	return DATA.relics.get(id, LEGACY.relics.get(legacy_id(id), {}))

static func legacy_id(id: String) -> String:
	var original := id.trim_prefix("legacy_")
	return original if id == LEGACY_METEOR or original in NEW_LEGACY_COLLISIONS else id

static func migrate_catalog(shop_state: Variant) -> void:
	if not shop_state is Dictionary or not shop_state.get("slots") is Array:
		return
	for item: Variant in shop_state.slots:
		if not item is Dictionary:
			continue
		var id: String = str(item.get("id", ""))
		if (id == "meteor_stone" and not shop_state.get("tactical_meteor_catalog", false)) or (
			id in NEW_LEGACY_COLLISIONS and not shop_state.get("tactical_batch_2d", false)):
			item.id = "legacy_" + id
	shop_state.tactical_meteor_catalog = true
	shop_state.tactical_batch_2d = true

func price(id: String) -> int:
	return maxi(1, int(definition(id).price) - price_discount) if DATA.relics.has(id) else 0

func purchase_price(id: String) -> int:
	return price(id) if state.get("first_discount_used", false) else maxi(1, price(id) - first_purchase_discount)

func max_rank(id: String) -> int:
	return int(DATA.rank_limits[definition(id).rarity]) if DATA.relics.has(id) else int(LEGACY.max_level)

func reroll_cost() -> int:
	return maxi(1, 2 + int(state.rerolls) - reroll_discount)

static func skill_value(id: String, rank: int) -> float:
	return float(DATA.relics[id].values[rank - 1])

func describe(id: String, rank: int) -> String:
	var item := definition(id)
	if not DATA.relics.has(id):
		return item.description
	var value := skill_value(id, rank)
	if "%d" not in item.description:
		return item.description
	return item.description % roundi(value if id in ["decoy_dummy", "reinforced_barricade"] else value * 100.0)

func icon_id(id: String) -> String:
	return definition(id).icon if DATA.relics.has(id) else legacy_id(id)

func refund(slot: int) -> int:
	return floori(float(state.slots[slot].invested) * refund_fraction + 0.000001)

func recycle(slot: int) -> bool:
	if slot < 0 or slot >= int(state.unlocked) or state.slots[slot].is_empty():
		return false
	state.essence += refund(slot)
	state.slots[slot] = {}
	return true

func reroll(run_id: String) -> bool:
	var cost := reroll_cost()
	if int(state.essence) < cost:
		return false
	state.essence -= cost
	state.rerolls += 1
	state.stock = _roll_stock(int(state.refresh_wave), run_id)
	state.unread_stock = false
	return true

func migrate(value: Dictionary, active: bool, wave: int, run_id: String, legacy_discount: float) -> void:
	reset(active)
	state.essence = value.get("essence", 0)
	state.attempt_receipts = value.get("attempt_receipts", {})
	if not active:
		return
	var saved_slots: Variant = value.get("slots", [])
	var slots: Array = saved_slots if saved_slots is Array else []
	state.unlocked = clampi(int(value.get("unlocked", DATA.starting_slots)), int(DATA.starting_slots), int(DATA.max_slots))
	for index in mini(slots.size(), int(state.unlocked)):
		var item: Variant = slots[index]
		if not item is Dictionary or item.is_empty() or not LEGACY.relics.has(item.get("id")):
			continue
		if not Profile._integer(item.get("level")) or item.level < 1 or item.level > int(LEGACY.max_level):
			continue
		var old_price := maxi(1, roundi(float(LEGACY.prices[LEGACY.relics[item.id].rarity]) * (1.0 - legacy_discount)))
		state.slots[index] = {"id": "legacy_" + item.id if item.id == "meteor_stone" or item.id in NEW_LEGACY_COLLISIONS else item.id, "level": item.level, "invested": old_price * int(item.level)}
	refresh(wave, run_id)

func slot_of(id: String) -> int:
	return state.slots.find_custom(func(relic): return relic.get("id") == id)

func level(id: String) -> int:
	var slot := slot_of(id)
	return int(state.slots[slot].level) if slot >= 0 else 0

func empty_slot() -> int:
	var slot: int = state.slots.find({})
	return slot if slot < int(state.unlocked) else -1

func next_refresh() -> int:
	return int(state.refresh_wave) + int(DATA.refresh_interval)

func refresh(wave: int, run_id: String) -> void:
	@warning_ignore("integer_division")
	var period := 1 + ((wave - 1) / int(DATA.refresh_interval)) * int(DATA.refresh_interval)
	if period <= int(state.refresh_wave):
		return
	state.rerolls = 0
	state.stock = _roll_stock(period, run_id)
	state.refresh_wave = period
	state.unread_stock = not state.stock.is_empty()

func _roll_stock(period: int, run_id: String) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s:tactical:%d:%d" % [run_id, period, int(state.rerolls)])
	var candidates: Array = DATA.relics.keys().filter(func(id): return (allowed.is_empty() or id in allowed) and level(id) < max_rank(id))
	var stock := []
	for draw in mini(int(DATA.offer_count), candidates.size()):
		var counts := {}
		for id: String in candidates:
			var rarity: String = definition(id).rarity
			counts[rarity] = counts.get(rarity, 0) + 1
		var weights := PackedFloat32Array()
		for id: String in candidates:
			var rarity: String = definition(id).rarity
			weights.append(float(rarity_weights[rarity]) / int(counts[rarity]))
		stock.append({"id": candidates.pop_at(random.rand_weighted(weights)), "sold": false})
	return stock

func can_buy(index: int) -> bool:
	if index < 0 or index >= state.stock.size():
		return false
	var offer: Dictionary = state.stock[index]
	return not offer.sold and level(offer.id) < max_rank(offer.id) and int(state.essence) >= purchase_price(offer.id) and (allowed.is_empty() or offer.id in allowed) and (level(offer.id) > 0 or empty_slot() >= 0)

func purchase(index: int, replacement: int) -> bool:
	if not can_buy(index):
		return false
	var offer: Dictionary = state.stock[index]
	var slot := slot_of(offer.id)
	var next_level := level(offer.id) + 1
	if slot == -1:
		slot = empty_slot()
	if slot == -1 or replacement != -1:
		return false
	var paid := purchase_price(offer.id)
	var next := {"id": offer.id, "level": next_level, "invested": int(state.slots[slot].get("invested", 0)) + paid}
	if state.slots[slot].get("checkpoint_cost", false):
		next.checkpoint_cost = true
	if state.slots[slot].has("admin_granted"):
		next.admin_granted = state.slots[slot].admin_granted
	if paid < price(offer.id) or state.slots[slot].get("discounted", false):
		next.discounted = true
	if first_purchase_discount > 0:
		state.first_discount_used = true
	if state.slots[slot].has("position"):
		next.position = state.slots[slot].position
	state.slots[slot] = next
	state.essence -= paid
	offer.sold = true
	return true

func preserve_checkpoint_investments() -> void:
	for item: Dictionary in state.slots:
		if not item.is_empty() and DATA.relics.has(item.id):
			item.checkpoint_cost = true
			item.erase("discounted")

func valid(value: Variant, wave: int, active: bool) -> bool:
	if not value is Dictionary:
		return false
	for key in ["essence", "unlocked", "refresh_wave", "rerolls"]:
		if not Profile._integer(value.get(key)) or value[key] < 0:
			return false
	if not value.get("unread_stock", false) is bool:
		return false
	if not value.get("attempt_receipts") is Dictionary or value.attempt_receipts.values().any(func(receipt): return receipt != true):
		return false
	if value.unlocked < int(DATA.starting_slots) or value.unlocked > int(DATA.max_slots):
		return false
	if not value.get("slots") is Array or value.slots.size() != int(DATA.max_slots):
		return false
	if not value.get("stock") is Array or value.stock.size() > (int(DATA.offer_count) if active else 0):
		return false
	if active:
		if value.refresh_wave < 1 or value.refresh_wave > wave or (int(value.refresh_wave) - 1) % int(DATA.refresh_interval) != 0:
			return false
	elif value.refresh_wave != 0 or not value.stock.is_empty():
		return false
	if not value.get("first_discount_used", false) is bool:
		return false
	var discounted_slots := 0
	var seen := {}
	for index in value.slots.size():
		var item: Variant = value.slots[index]
		if not item is Dictionary:
			return false
		if item.is_empty():
			continue
		var id: Variant = item.get("id")
		if not active or index >= value.unlocked or not id is String or definition(id).is_empty() or seen.has(id):
			return false
		if not Profile._integer(item.get("level")) or item.level < 1 or item.level > max_rank(id):
			return false
		if not Profile._integer(item.get("invested")) or item.invested < 0:
			return false
		if DATA.relics.has(id):
			if not item.get("discounted", false) is bool:
				return false
			var discount := 0
			if item.get("discounted", false):
				discount = price(id) - maxi(1, price(id) - first_purchase_discount)
				discounted_slots += 1
				if discount <= 0 or discounted_slots > 1 or not value.get("first_discount_used", false):
					return false
			var granted: Variant = item.get("admin_granted", 0)
			if not Profile._integer(granted) or granted < 0 or granted > item.level:
				return false
			if not item.get("checkpoint_cost", false) is bool:
				return false
			if item.get("checkpoint_cost", false):
				if item.invested > int(definition(id).price) * (item.level - granted):
					return false
			elif item.invested != price(id) * (item.level - granted) - discount:
				return false
		elif item.invested > int(LEGACY.prices[definition(id).rarity]) * item.level:
			return false
		if item.has("position") and (not definition(id).get("structure", false) or not _valid_position(item.position)):
			return false
		seen[id] = true
	seen.clear()
	for offer in value.stock:
		if not offer is Dictionary or not DATA.relics.has(offer.get("id")) or seen.has(offer.id) or not offer.get("sold") is bool:
			return false
		seen[offer.id] = true
	return true

static func _valid_position(point: Variant) -> bool:
	return point is Array and point.size() == 2 and point.all(
		func(axis): return (axis is float or axis is int) and is_finite(axis) and axis >= 0.0 and axis <= 1.0)
