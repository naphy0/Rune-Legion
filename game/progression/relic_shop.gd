extends RefCounted

const DATA := preload("res://game/data/combat_relics.json").data
const Profile := preload("res://game/progression/profile.gd")

var state: Dictionary
var offer_count := int(DATA.offer_count)
var rarity_weights: Dictionary = DATA.rarity_weights
var discount := 0.0

func _init() -> void:
	reset(false)

func reset(active: bool) -> void:
	var slots := []
	slots.resize(int(DATA.max_slots))
	slots.fill({})
	state = {"essence": int(DATA.starting_essence) if active else 0, "slots": slots,
		"unlocked": int(DATA.starting_slots), "stock": [], "refresh_wave": 0, "unread_stock": false, "attempt_receipts": {}}

func definition(id: String) -> Dictionary:
	return DATA.relics.get(id, {})

func price(id: String) -> int:
	return maxi(1, roundi(float(DATA.prices[definition(id).rarity]) * (1.0 - discount)))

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
	state.stock = _roll_stock(period, run_id)
	state.refresh_wave = period
	state.unread_stock = not state.stock.is_empty()

func missing_stock_tail(run_id: String) -> Array:
	if state.stock.is_empty() or state.stock.size() >= offer_count or int(state.refresh_wave) < 1:
		return []
	var sold := {}
	for offer: Dictionary in state.stock:
		if offer.sold:
			sold[offer.id] = true
	var original := _roll_stock(int(state.refresh_wave), run_id, sold)
	if original.size() <= state.stock.size():
		return []
	# Keep the saved ordering and purchases. Restore a suffix only when the saved offers match the replay.
	for index in state.stock.size():
		if state.stock[index].id != original[index].id:
			return []
	return original.slice(state.stock.size())

func _roll_stock(period: int, run_id: String, sold := {}) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s:relics:%d" % [run_id, period])
	var candidates: Array = DATA.relics.keys().filter(func(id):
		return (level(id) < int(DATA.max_level) or sold.has(id)) and float(rarity_weights[definition(id).rarity]) > 0)
	var stock := []
	for draw in mini(offer_count, candidates.size()):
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
	return not offer.sold and level(offer.id) < int(DATA.max_level) and int(state.essence) >= price(offer.id)

func purchase(index: int, replacement: int) -> bool:
	if not can_buy(index):
		return false
	var offer: Dictionary = state.stock[index]
	var slot := slot_of(offer.id)
	var next_level := level(offer.id) + 1
	if slot == -1:
		slot = empty_slot()
	if slot == -1:
		if replacement < 0 or replacement >= int(state.unlocked):
			return false
		slot = replacement
	elif replacement != -1:
		return false
	state.slots[slot] = {"id": offer.id, "level": next_level}
	state.essence -= price(offer.id)
	offer.sold = true
	return true

func valid(value: Variant, wave: int, active: bool) -> bool:
	if not value is Dictionary:
		return false
	for key in ["essence", "unlocked", "refresh_wave"]:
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
	if not value.get("stock") is Array or value.stock.size() > offer_count:
		return false
	if active:
		if value.refresh_wave < 1 or value.refresh_wave > wave or (int(value.refresh_wave) - 1) % int(DATA.refresh_interval) != 0:
			return false
	elif value.essence != 0 or value.refresh_wave != 0 or not value.stock.is_empty():
		return false
	var seen := {}
	for index in value.slots.size():
		var item: Variant = value.slots[index]
		if not item is Dictionary:
			return false
		if item.is_empty():
			continue
		var id: Variant = item.get("id")
		if not active or index >= value.unlocked or not DATA.relics.has(id) or seen.has(id):
			return false
		if not Profile._integer(item.get("level")) or item.level < 1 or item.level > int(DATA.max_level):
			return false
		seen[id] = true
	seen.clear()
	for offer in value.stock:
		if not offer is Dictionary or not DATA.relics.has(offer.get("id")) or seen.has(offer.id) or not offer.get("sold") is bool:
			return false
		seen[offer.id] = true
	return true
