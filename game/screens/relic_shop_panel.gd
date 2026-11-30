extends RefCounted

const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const COLORS := {"Common": Color("#aeb4be"), "Rare": Color("#7bbfea"), "SR": Color("#c49af5"), "SSR": Color("#f2c479")}

var screen: Control
var feedback: Label

var stock_glow: Panel
var stock_label: Label
var relic_buttons: Array[Button] = []
var relic_detail: Label
var hovered := -1
var selected_id := ""

func _init(campaign: Control, header: Control) -> void:
	screen = campaign
	stock_glow = screen.panel(header, 1258, 25, 174, 62)
	var glow := UI.surface(Color("#60452a"), UI.GOLD, 11)
	glow.shadow_color = Color("#f5be65b0")
	glow.shadow_size = 12
	stock_glow.add_theme_stylebox_override("panel", glow)
	stock_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stock_label = UI.label("NEW STOCK", 15, UI.GOLD)
	stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.place(header, stock_label, 1260, 88, 170, 20)
	screen.place(header, UI.label("Combat Relics", 19, UI.GOLD, true), 300, 59, 125, 34)
	for slot in int(Run.Shop.DATA.max_slots):
		var item := UI.button("")
		item.custom_minimum_size = Vector2(0, 36)
		item.add_theme_font_size_override("font_size", 16)
		item.pressed.connect(_inspect.bind(slot))
		item.mouse_entered.connect(_hover.bind(slot))
		item.mouse_exited.connect(_hover.bind(-1))
		screen.place(header, item, 428 + slot * 50, 57, 46, 38)
		relic_buttons.append(item)
	relic_detail = UI.label("", 15, UI.IVORY)
	relic_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	relic_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(header, relic_detail, 838, 48, 409, 60)

func refresh_bar() -> void:
	var shop: Run.Shop = screen.run.shop
	stock_glow.visible = shop.state.unread_stock
	stock_label.visible = shop.state.unread_stock
	if shop.slot_of(selected_id) == -1:
		selected_id = ""
	for slot in relic_buttons.size():
		var item := relic_buttons[slot]
		var relic: Dictionary = shop.state.slots[slot]
		var locked: bool = slot >= int(shop.state.unlocked)
		item.disabled = relic.is_empty()
		var definition := shop.definition(relic.get("id", ""))
		item.icon = Art.texture("relics", relic.id) if not relic.is_empty() else null
		item.add_theme_constant_override("icon_max_width", 17)
		if relic.is_empty():
			item.text = "🔒" if locked else "◇"
		item.tooltip_text = "Locked relic slot" if locked else "Empty relic slot" if relic.is_empty() else _relic_text(relic)
		var tint: Color = COLORS.get(definition.get("rarity"), UI.LINE if locked else UI.MUTED)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var style := UI.surface(Color("#2b2041") if state == "hover" else Color("#211830"), tint, 7)
			style.content_margin_left = 2
			style.content_margin_right = 2
			style.content_margin_top = 2
			style.content_margin_bottom = 2
			style.draw_center = state != "focus"
			item.add_theme_stylebox_override(state, style)
	update_relic_activity()

func update_relic_activity() -> void:
	var battle = screen.battle
	var slots: Array = screen.run.shop.state.slots
	for index in relic_buttons.size():
		var item := relic_buttons[index]
		var relic: Dictionary = slots[index]
		var tint := Color.WHITE
		if relic.is_empty():
			item.modulate = tint
			continue
		var definition: Dictionary = screen.run.shop.definition(relic.id)
		var caption := str(int(relic.level)) if item.icon != null else "%s %d" % [definition.icon, int(relic.level)]
		if battle != null:
			var kind: String = definition.effect.type
			var elapsed: float = battle.elapsed
			var latest: float = battle.relics.activations.get(relic.id, -INF)
			if elapsed - latest < float(Relics.DATA.visuals.flash_duration):
				tint = Color(1.55, 1.27, 0.76)
			elif battle.relics.active(kind, battle):
				tint = Color(1.16, 1.13, 1.1)
			match kind:
				"meteor":
					caption += "\n%ds" % maxi(0, ceili(battle.relics.meteor_due - elapsed))
				"revive":
					caption += "\n×%d" % battle.relics.phoenix_charges
		item.modulate = tint
		if item.text != caption:
			item.text = caption
			item.add_theme_font_size_override("font_size", 13 if "\n" in caption else 16)
		if battle != null and definition.effect.type in ["meteor", "revive"]:
			item.tooltip_text = _relic_text(relic)
	_update_detail()

func _relic_text(relic: Dictionary) -> String:
	var definition: Dictionary = screen.run.shop.definition(relic.id)
	var suffix := ""
	if screen.battle != null:
		var relics = screen.battle.relics
		if definition.effect.type == "meteor":
			suffix = " · Impact in %ds" % maxi(0, ceili(relics.meteor_due - screen.battle.elapsed))
		elif definition.effect.type == "revive":
			suffix = " · %d charges left" % relics.phoenix_charges
	return "%s · Level %d%s\n%s" % [definition.name, int(relic.level), suffix, Relics.describe(definition, int(relic.level), screen.run.research_snapshot.get("bonuses", {}))]

func _hover(slot: int) -> void:
	hovered = slot
	_update_detail()

func _inspect(slot: int) -> void:
	var id: String = screen.run.shop.state.slots[slot].get("id", "")
	selected_id = "" if selected_id == id else id
	_update_detail()
	if not id.is_empty():
		screen._tutorial_event("inspect_relic")

func _update_detail() -> void:
	var shop: Run.Shop = screen.run.shop
	var slot := shop.slot_of(selected_id)
	if hovered >= 0 and not shop.state.slots[hovered].is_empty():
		slot = hovered
	relic_detail.text = _relic_text(shop.state.slots[slot]) if slot >= 0 else ""

func show_shop() -> void:
	var run: Run = screen.run
	if not run.can_manage_cores() or run.has_core_offer():
		return
	var shop := run.shop
	var next := shop.next_refresh()
	var refresh_text := "Next refresh · Wave %d" % next if (run.wave_limit() == 0 or next <= run.wave_limit()) else "Final stock for this campaign"
	var card := _dialog("Character Skill Shop", "%d Essence    ·    %s" % [int(shop.state.essence), refresh_text], screen._close)
	screen.place(card, UI.label("Equipped relics grant army-wide combat abilities.", 22, UI.MUTED), 30, 131, 1730, 34)
	var columns := 4 if shop.state.stock.size() > 6 else 3
	var step := 1776.0 / columns
	for index in shop.state.stock.size():
		_offer(card, index, Vector2(30 + (index % columns) * step, 175 + floori(float(index) / columns) * 254), step - 21)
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

func _offer(card: Panel, index: int, pos: Vector2, width: float) -> void:
	var shop: Run.Shop = screen.run.shop
	var offer: Dictionary = shop.state.stock[index]
	var relic := shop.definition(offer.id)
	var level := shop.level(offer.id)
	var capped := level >= int(Run.Shop.DATA.max_level)
	var tint: Color = COLORS[relic.rarity]
	var tile := _tile(card, pos, Vector2(width, 233), tint)
	var icon := Art.texture("relics", offer.id)
	if icon != null:
		screen.place(tile, Art.image(icon), 17, 12, 43, 43)
	var heading := UI.label(relic.name, 26 if width < 500 else 30, UI.IVORY, true)
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	screen.place(tile, heading, 68 if icon != null else 20, 10, width - 87 if icon != null else width - 40, 47)
	screen.place(tile, UI.label("%s  ·  %d Essence" % [relic.rarity, shop.price(offer.id)], 21, tint), 20, 58, width - 40, 37)
	var copy := UI.label(Relics.describe(relic, maxi(1, level), screen.run.research_snapshot.get("bonuses", {})), 20, UI.MUTED)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, copy, 20, 100, width - 40, 61)
	var action := "SOLD" if offer.sold else "Max Level" if capped else "Upgrade to %d" % (level + 1) if level > 0 else "Buy"
	var buy: Button = screen.button(tile, action, _choose_offer.bind(index), 20, 161, 178 if width < 500 else 258, "gold")
	buy.name = "RelicOffer%d" % index
	buy.disabled = not shop.can_buy(index)
	var detail := "Max Level · %d" % level if capped else "Level %d" % level if level > 0 else "New · Level 1"
	if buy.disabled and not offer.sold and not capped:
		detail += " · Need %d more" % (shop.price(offer.id) - int(shop.state.essence))
	var detail_label := UI.label(detail, 17 if width < 500 else 18, UI.MUTED)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, detail_label, 210 if width < 500 else 293, 168, width - (220 if width < 500 else 303), 51)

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
	var ability := UI.label(Relics.describe(relic, level, screen.run.research_snapshot.get("bonuses", {})), 20, UI.MUTED)
	ability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, ability, 20, 136, 565, 65)

func _buy(index: int, replacement := -1) -> void:
	var shop: Run.Shop = screen.run.shop
	if not shop.can_buy(index):
		return
	var upgrade := shop.level(shop.state.stock[index].id) > 0
	if screen.run.buy_relic(index, replacement):
		if upgrade:
			screen._tutorial_event("upgrade")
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
