extends RefCounted

const UI := preload("res://game/components/ui_kit.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const COLORS := {"Common": Color("#aeb4be"), "Rare": Color("#7bbfea"), "SR": Color("#c49af5"), "SSR": Color("#f2c479")}

var screen: Control
var feedback: Label

func _init(campaign: Control) -> void:
	screen = campaign

func show_shop() -> void:
	var run: Run = screen.run
	if not run.can_manage_cores() or run.has_core_offer():
		return
	var shop := run.shop
	var next := shop.next_refresh()
	var refresh_text := "Next refresh · Wave %d" % next if next <= run.wave_limit() else "Final stock for this campaign"
	var card := _dialog("Character Skill Shop", "%d Essence    ·    %s" % [int(shop.state.essence), refresh_text], screen._close)
	screen.place(card, UI.label("Army-wide relic abilities become active in Phase 4A.3.4.", 22, UI.MUTED), 30, 131, 1730, 34)
	for index in shop.state.stock.size():
		_offer(card, index, Vector2(30 + (index % 3) * 592, 175 + floori(index / 3.0) * 254))
	screen.place(card, UI.label("Equipped Combat Relics", 28, UI.GOLD, true), 30, 690, 1100, 45)
	for slot in shop.state.slots.size():
		var relic: Dictionary = shop.state.slots[slot]
		var locked: bool = slot >= int(shop.state.unlocked)
		var title: String = "Locked" if locked else "Empty" if relic.is_empty() else shop.definition(relic.id).name
		var detail := "Future research" if locked else "Available" if relic.is_empty() else "Level %d" % int(relic.level)
		var part := _tile(card, Vector2(30 + 221 * slot, 746), Vector2(210, 112),
			UI.LINE if relic.is_empty() else COLORS[shop.definition(relic.id).rarity])
		var label := UI.label(title, 20, UI.IVORY)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		screen.place(part, label, 10, 9, 190, 57)
		screen.place(part, UI.label(detail, 18, UI.MUTED), 10, 71, 190, 33)

func _offer(card: Panel, index: int, pos: Vector2) -> void:
	var shop: Run.Shop = screen.run.shop
	var offer: Dictionary = shop.state.stock[index]
	var relic := shop.definition(offer.id)
	var level := shop.level(offer.id)
	var capped := level >= int(Run.Shop.DATA.max_level)
	var tint: Color = COLORS[relic.rarity]
	var tile := _tile(card, pos, Vector2(568, 233), tint)
	screen.place(tile, UI.label(relic.name, 33, UI.IVORY, true), 20, 10, 520, 47)
	screen.place(tile, UI.label("%s  ·  %d Essence" % [relic.rarity, shop.price(offer.id)], 21, tint), 20, 58, 520, 37)
	var copy := UI.label(relic.description, 22, UI.MUTED)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, copy, 20, 100, 528, 61)
	var action := "SOLD" if offer.sold else "Max Level" if capped else "Upgrade to %d" % (level + 1) if level > 0 else "Buy"
	var buy: Button = screen.button(tile, action, _choose_offer.bind(index), 20, 161, 258, "gold")
	buy.name = "RelicOffer%d" % index
	buy.disabled = not shop.can_buy(index)
	var detail := "Max Level · %d" % level if capped else "Level %d" % level if level > 0 else "New · Level 1"
	if buy.disabled and not offer.sold and not capped:
		detail += " · Need %d more" % (shop.price(offer.id) - int(shop.state.essence))
	screen.place(tile, UI.label(detail, 18, UI.MUTED), 293, 172, 255, 35)

func _choose_offer(index: int) -> void:
	var shop: Run.Shop = screen.run.shop
	if not shop.can_buy(index):
		return
	var offer: Dictionary = shop.state.stock[index]
	if shop.level(offer.id) > 0 or shop.empty_slot() >= 0:
		_buy(index)
		return
	var card := _dialog("Replace a Combat Relic", "Choose a slot for %s." % shop.definition(offer.id).name, show_shop)
	for slot in int(shop.state.unlocked):
		var outgoing: Dictionary = shop.state.slots[slot]
		screen.button(card, "%s · Level %d" % [shop.definition(outgoing.id).name, int(outgoing.level)],
			_confirm.bind(index, slot), 30 + (slot % 2) * 570, 180 + floori(slot / 2.0) * 90, 530)

func _confirm(index: int, slot: int) -> void:
	var shop: Run.Shop = screen.run.shop
	var outgoing: Dictionary = shop.state.slots[slot]
	var incoming: Dictionary = shop.state.stock[index]
	var card := _dialog("Confirm replacement", "%d Essence · The equipped relic and its levels will be discarded." % shop.price(incoming.id), _choose_offer.bind(index))
	_compare(card, Vector2(30, 180), "Discard", outgoing.id, int(outgoing.level))
	_compare(card, Vector2(695, 180), "Equip", incoming.id, 1)
	screen.button(card, "Confirm purchase", _buy.bind(index, slot), 695, 451, 340, "gold").name = "ConfirmRelicPurchase"
	screen.button(card, "Cancel", show_shop, 1050, 451, 220)

func _compare(card: Panel, pos: Vector2, action: String, id: String, level: int) -> void:
	var relic: Dictionary = screen.run.shop.definition(id)
	var tile := _tile(card, pos, Vector2(625, 220), COLORS[relic.rarity])
	screen.place(tile, UI.label("%s · Level %d" % [action, level], 23, COLORS[relic.rarity]), 20, 14, 565, 40)
	screen.place(tile, UI.label(relic.name, 33, UI.IVORY, true), 20, 66, 565, 50)
	screen.place(tile, UI.label(relic.description, 22, UI.MUTED), 20, 136, 565, 58)

func _buy(index: int, replacement := -1) -> void:
	if screen.run.buy_relic(index, replacement):
		screen.refresh()
		show_shop()
	else:
		feedback.text = "Purchase unavailable. Essence and stock are unchanged."

func _dialog(title: String, subtitle: String, back: Callable) -> Panel:
	var card: Panel = screen._modal(title, subtitle, true, back)
	feedback = UI.label("", 23, Color("#ff929d"))
	screen.place(card, feedback, 30, 895, 1710, 52)
	return card

func _tile(parent: Control, pos: Vector2, size: Vector2, tint: Color) -> Panel:
	var tile: Panel = screen.panel(parent, pos.x, pos.y, size.x, size.y)
	tile.add_theme_stylebox_override("panel", UI.surface(Color("#211830"), tint))
	return tile
