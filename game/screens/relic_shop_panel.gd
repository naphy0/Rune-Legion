extends RefCounted

const Premium := preload("res://game/components/preparation_theme.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const COLORS := {"Common": Color("#aeb4be"), "Rare": Color("#7bbfea"), "SR": Color("#c49af5"), "SSR": Color("#f2c479"), "UR": Color("#ff737e")}

var screen: Control
var feedback: Label

var stock_glow: Panel
var stock_label: Label
var relic_buttons: Array[Button] = []
var relic_tooltip: Panel
var relic_tooltip_text: Label
var tooltip_timer: Timer
var bar: Control
var selected_id := ""
var seen_stock := ""

func _init(campaign: Control, field_panel: Control) -> void:
	screen = campaign
	bar = field_panel
	stock_glow = screen.panel(field_panel, 753, 7, 183, 61)
	stock_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := UI.surface(Color.TRANSPARENT, UI.GOLD, 8)
	glow.shadow_color = Color("#ffca67ab")
	glow.shadow_size = 11
	stock_glow.add_theme_stylebox_override("panel", glow)
	stock_label = UI.label("NEW", 15, Premium.GOLD)
	stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(field_panel, stock_label, 644, 18, 102, 30)
	screen.place(field_panel, UI.label("Combat Relics", 20, Premium.GOLD, true), 10, 12, 132, 49)
	for slot in int(Run.Shop.DATA.max_slots):
		var bounds := Rect2(154 + slot * 61, 12, 53, 51)
		var item: Button = screen.prep_button(field_panel, "", _inspect.bind(slot), bounds, "socket")
		Premium.premium_button(item, "relic_socket", Vector2.ZERO)
		item.add_theme_font_size_override("font_size", 16)
		relic_buttons.append(item)
	relic_tooltip = screen.prep_panel(field_panel, Rect2(18, -119, 460, 114), "foundry", 38, 36)
	relic_tooltip.hide()
	relic_tooltip.z_index = 1
	relic_tooltip_text = UI.label("", 19, UI.IVORY)
	relic_tooltip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	relic_tooltip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(relic_tooltip, relic_tooltip_text, 15, 6, 430, 101)
	tooltip_timer = Timer.new()
	tooltip_timer.one_shot = true
	tooltip_timer.timeout.connect(hide_tooltip)
	field_panel.add_child(tooltip_timer)

func _stock_key() -> String:
	return "%s:%d" % [screen.run.run_id, screen.run.shop.state.refresh_wave]

func mark_stock_seen() -> void:
	seen_stock = _stock_key()

func refresh_bar() -> void:
	var shop: Run.Shop = screen.run.shop
	var unread: bool = not screen.shop_button.disabled and shop.state.unread_stock and seen_stock != _stock_key()
	stock_glow.visible = unread
	stock_label.visible = unread
	if shop.slot_of(selected_id) == -1:
		hide_tooltip()
	for slot in relic_buttons.size():
		var item := relic_buttons[slot]
		var relic: Dictionary = shop.state.slots[slot]
		var locked: bool = slot >= int(shop.state.unlocked)
		item.disabled = relic.is_empty()
		var definition := shop.definition(relic.get("id", ""))
		item.icon = Art.texture("relics", relic.id) if not relic.is_empty() else Premium.art("lock") if locked else null
		item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if relic.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_constant_override("icon_max_width", 21)
		if relic.is_empty():
			item.text = "" if locked else "◇"
		item.tooltip_text = "Locked relic slot" if locked else "Empty relic slot" if relic.is_empty() else _relic_text(relic)
		var tint: Color = COLORS.get(definition.get("rarity"), Color("#b3a592"))
		item.add_theme_stylebox_override("normal", Premium.premium_patch("relic_socket", Vector2.ZERO, Color.WHITE.lerp(tint, 0.30)))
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
	_update_tooltip()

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

func hide_tooltip() -> void:
	selected_id = ""
	relic_tooltip.hide()
	relic_tooltip_text.text = ""
	tooltip_timer.stop()

func _inspect(slot: int) -> void:
	var id: String = screen.run.shop.state.slots[slot].get("id", "")
	if id.is_empty() or id == selected_id:
		hide_tooltip()
		return
	selected_id = id
	relic_tooltip.position.x = clampf(relic_buttons[slot].position.x - 32, 24, bar.size.x - relic_tooltip.size.x - 24)
	relic_tooltip.show()
	tooltip_timer.start(4.0)
	_update_tooltip()
	screen._tutorial_event("inspect_relic")

func _update_tooltip() -> void:
	if not relic_tooltip.visible:
		return
	var shop: Run.Shop = screen.run.shop
	var slot := shop.slot_of(selected_id)
	if slot >= 0:
		relic_tooltip_text.text = _relic_text(shop.state.slots[slot])

func show_shop() -> void:
	var run: Run = screen.run
	if not run.can_manage_cores() or run.has_core_offer():
		return
	var shop := run.shop
	var next := shop.next_refresh()
	var refresh_text := "Next refresh · Wave %d" % next if (run.wave_limit() == 0 or next <= run.wave_limit()) else "Final stock for this campaign"
	var card := _dialog("Character Skill Shop", "%d Essence    ·    %d offers    ·    %s" % [int(shop.state.essence), shop.state.stock.size(), refresh_text], screen._close)
	screen.place(card, Art.image(Art.premium_reward_icon("combat_relic")), 460, 20, 38, 38)
	var columns := 4 if shop.state.stock.size() > 6 else 3
	var step := (card.size.x - 42.0) / columns
	var allowed: Array[Control] = []
	var lesson := "buy_relic" if not screen.tutorial.is_done("buy_relic") and screen._has_tutorial_offer(false) else "upgrade"
	for index in shop.state.stock.size():
		var buy := _offer(card, index, Vector2(28 + (index % columns) * step, 108 + floori(float(index) / columns) * 246), step - 14)
		if not buy.disabled and (shop.level(shop.state.stock[index].id) > 0) == (lesson == "upgrade"):
			allowed.append(buy)
	if not allowed.is_empty():
		allowed.append(card.get_node("ShopBack"))
		var readable: Array[Control] = [card]
		screen._guide_action(lesson, allowed[0], allowed, readable)

func _offer(card: Panel, index: int, pos: Vector2, width: float) -> Button:
	var shop: Run.Shop = screen.run.shop
	var offer: Dictionary = shop.state.stock[index]
	var relic := shop.definition(offer.id)
	var level := shop.level(offer.id)
	var capped := level >= int(Run.Shop.DATA.max_level)
	var tint: Color = COLORS[relic.rarity]
	var tile := _tile(card, pos, Vector2(width, 235), tint)
	var icon := Art.texture("relics", offer.id)
	if icon != null:
		screen.place(tile, Art.image(icon), 18, 23, 32, 32)
	var heading := UI.label(relic.name, 22 if width < 300 else 25, UI.IVORY, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, heading, 58 if icon != null else 18, 12, width - 74 if icon != null else width - 36, 50)
	screen.place(tile, UI.label("%s  ·  %d Essence" % [relic.rarity, shop.price(offer.id)], 21, tint), 18, 58, width - 36, 25)
	var copy := UI.label(Relics.describe(relic, maxi(1, level), screen.run.research_snapshot.get("bonuses", {})), 17 if width < 300 else 20, UI.MUTED)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, copy, 18, 86, width - 36, 81)
	var action := "SOLD" if offer.sold else "Max Level" if capped else "Upgrade to %d" % (level + 1) if level > 0 else "Buy"
	var buy := UI.button(action, "gold")
	buy.custom_minimum_size.y = 36
	buy.add_theme_font_size_override("font_size", 20)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var style := buy.get_theme_stylebox(state) as StyleBoxFlat
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		style.shadow_size = 2
		style.shadow_offset = Vector2(0, 2)
	buy.pressed.connect(_choose_offer.bind(index))
	screen.place(tile, buy, 18, 191, width - 36, 36)
	buy.name = "RelicOffer%d" % index
	buy.disabled = not shop.can_buy(index)
	var detail := "Max Level · %d" % level if capped else "Level %d" % level if level > 0 else "New · Level 1"
	if buy.disabled and not offer.sold and not capped and shop.price(offer.id) > int(shop.state.essence):
		detail += " · Need %d more" % (shop.price(offer.id) - int(shop.state.essence))
	var detail_label := UI.label(detail, 17 if width < 500 else 18, UI.MUTED)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, detail_label, 18, 169, width - 36, 24)
	return buy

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
			_confirm.bind(index, slot), 28 + (slot % 2) * 578, 146 + floori(slot / 2.0) * 82, 550)

func _confirm(index: int, slot: int) -> void:
	var shop: Run.Shop = screen.run.shop
	var outgoing: Dictionary = shop.state.slots[slot]
	var incoming: Dictionary = shop.state.stock[index]
	var card := _dialog("Confirm replacement", "%d Essence · The equipped relic and its levels will be discarded." % shop.price(incoming.id), _choose_offer.bind(index))
	_compare(card, Vector2(28, 146), "Discard", outgoing.id, int(outgoing.level))
	_compare(card, Vector2(606, 146), "Equip", incoming.id, 1)
	screen.button(card, "Confirm purchase", _buy.bind(index, slot), 606, 406, 320, "gold").name = "ConfirmRelicPurchase"
	screen.button(card, "Cancel", show_shop, 946, 406, 210)

func _compare(card: Panel, pos: Vector2, action: String, id: String, level: int) -> void:
	var relic: Dictionary = screen.run.shop.definition(id)
	var tile := _tile(card, pos, Vector2(550, 220), COLORS[relic.rarity])
	screen.place(tile, UI.label("%s · Level %d" % [action, level], 23, COLORS[relic.rarity]), 20, 14, 510, 40)
	screen.place(tile, UI.label(relic.name, 33, UI.IVORY, true), 20, 66, 510, 50)
	var ability := UI.label(Relics.describe(relic, level, screen.run.research_snapshot.get("bonuses", {})), 20, UI.MUTED)
	ability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, ability, 20, 136, 510, 65)

func _buy(index: int, replacement := -1) -> void:
	var shop: Run.Shop = screen.run.shop
	if not shop.can_buy(index):
		return
	var upgrade := shop.level(shop.state.stock[index].id) > 0
	if screen.run.buy_relic(index, replacement):
		screen._tutorial_event("buy_relic")
		if upgrade:
			screen._tutorial_event("upgrade")
		screen.refresh()
		show_shop()
	else:
		feedback.text = "Purchase unavailable. Essence and stock are unchanged."

func _dialog(title: String, subtitle: String, back: Callable) -> Panel:
	screen._close()
	screen._cover_keyboard_focus()
	var shade := ColorRect.new()
	shade.color = Color.TRANSPARENT
	screen.overlay = shade
	screen.place(screen.ui, shade, 0, 0, 1920, 1080)
	var size := Vector2(1200, 628)
	var origin: Vector2 = (screen.DESIGN - size) * 0.5
	var card: Panel = screen.panel(shade, origin.x, origin.y, size.x, size.y)
	card.name = "BattlefieldShop"
	screen.place(card, UI.label(title, 43, UI.GOLD, true), 28, 14, 875, 52)
	screen.place(card, UI.label(subtitle, 22, UI.MUTED), 28, 67, 1130, 34)
	screen.button(card, "Back", back, 1032, 19, 140).name = "ShopBack"
	feedback = UI.label("", 18, Color("#ff929d"))
	screen.place(card, feedback, 28, 597, 1144, 23)
	screen._update_tutorial()
	return card

func _tile(parent: Control, pos: Vector2, size: Vector2, tint: Color) -> Panel:
	var tile: Panel = screen.panel(parent, pos.x, pos.y, size.x, size.y)
	var surface := UI.surface(Color("#211830"), tint, 10)
	surface.set_border_width_all(3)
	tile.add_theme_stylebox_override("panel", surface)
	return tile
