extends RefCounted

const InterfaceLoop := preload("res://game/components/interface_loop.gd")
const Audio := preload("res://game/audio/game_audio.gd")

const Premium := preload("res://game/components/preparation_theme.gd")
const TacticalArt := preload("res://game/components/tactical_art.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const COLORS := {"Common": Color("#aeb4be"), "Uncommon": Color("#9ad49e"), "Rare": Color("#7bbfea"), "Legendary": Color("#f2c479")}

var screen: Control
var feedback: Label

var stock_glow: Panel
var stock_label: Label
var skills_label: Label
var relic_buttons: Array[Button] = []
var bar: Control
var selected_id := ""
var seen_stock := ""
var shop_open := false
var recycling := false
var recycle_slot := -1
var detail_title: Label
var detail_body: Label
var detail_actions: Control
var dice_button: Button
var shop_slots: Array[Button] = []
var rank_badges: Array[Label] = []

func _init(campaign: Control, field_panel: Control) -> void:
	screen = campaign
	bar = field_panel
	stock_glow = screen.panel(field_panel, 869, 12, 169, 63)
	stock_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := UI.surface(Color.TRANSPARENT, UI.GOLD, 8)
	glow.shadow_color = Color("#ffca67ab")
	glow.shadow_size = 11
	stock_glow.add_theme_stylebox_override("panel", glow)
	stock_label = UI.label("NEW", 15, Premium.GOLD)
	stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(field_panel, stock_label, 922, -5, 102, 24)
	skills_label = UI.label("Tactical Skills", 20, Premium.GOLD, true)
	screen.place(field_panel, skills_label, 10, 20, 132, 49)
	for slot in int(Run.Shop.DATA.max_slots):
		var bounds := Rect2(133 + slot * 91, 1, 88, 88)
		var item: Button = screen.prep_button(field_panel, "", _inspect.bind(slot), bounds, "socket")
		Premium.premium_button(item, "relic_socket", Vector2.ZERO)
		item.add_theme_font_size_override("font_size", 23)
		item.expand_icon = true
		var rank := UI.label("", 15, UI.IVORY, true)
		rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rank.add_theme_color_override("font_outline_color", Color.BLACK)
		rank.add_theme_constant_override("outline_size", 6)
		rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.place(item, rank, 4, 64, 77, 21)
		rank_badges.append(rank)
		relic_buttons.append(item)

func _stock_key() -> String:
	return "%s:%d" % [screen.run.run_id, screen.run.shop.state.refresh_wave]

func mark_stock_seen() -> void:
	seen_stock = _stock_key()

func refresh_bar() -> void:
	var shop: Run.Shop = screen.run.shop
	var fresh: bool = not screen.shop_button.disabled and shop.state.unread_stock and seen_stock != _stock_key()
	var unread := fresh and range(shop.state.stock.size()).any(shop.can_buy)
	stock_glow.visible = unread
	stock_label.visible = unread
	if shop.slot_of(selected_id) == -1:
		hide_tooltip()
	for slot in relic_buttons.size():
		var item := relic_buttons[slot]
		var relic: Dictionary = shop.state.slots[slot]
		var locked: bool = slot >= int(shop.state.unlocked)
		item.disabled = screen.absorption_mode or relic.is_empty()
		var definition := shop.definition(relic.get("id", ""))
		item.icon = TacticalArt.shop_icon(relic.id, shop.icon_id(relic.id)) if not relic.is_empty() else Premium.art("lock") if locked else null
		item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.add_theme_constant_override("icon_max_width", 76)
		item.text = "◇" if relic.is_empty() and not locked else ""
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
			rank_badges[index].text = ""
			continue
		var caption: String = ["I", "II", "III", "IV", "V"][int(relic.level) - 1]
		if battle != null:
			var latest: float = battle.relics.activations.get(relic.id, -INF)
			if battle.elapsed - latest < float(Relics.DATA.visuals.flash_duration):
				tint = Color(1.55, 1.27, 0.76)
			if relic.id in ["phoenix_egg", "phoenix_feather"]:
				caption += " ×%d" % battle.relics.phoenix_charges
		item.modulate = tint
		rank_badges[index].text = caption

func _relic_text(relic: Dictionary) -> String:
	var definition: Dictionary = screen.run.shop.definition(relic.id)
	var shop: Run.Shop = screen.run.shop
	var details := shop.describe(relic.id, int(relic.level))
	if not Run.Shop.DATA.relics.has(relic.id):
		details = Relics.describe(definition, int(relic.level), screen.run.research_snapshot.get("bonuses", {}))
	return "%s · Rank %d\n%s" % [definition.name, int(relic.level), details]

func hide_tooltip() -> void:
	selected_id = ""
	screen.context_tooltip.dismiss_inspection()

func _inspect(slot: int) -> void:
	var relic: Dictionary = screen.run.shop.state.slots[slot]
	var id: String = relic.get("id", "")
	if id.is_empty() or (id == selected_id and screen.context_tooltip.pinned_for > 0.0):
		hide_tooltip()
		return
	selected_id = id
	screen.context_tooltip.inspect(relic_buttons[slot], _relic_text(relic), relic_buttons[slot].icon)
	screen._tutorial_event("inspect_relic")

func close_shop() -> void:
	if not shop_open:
		return
	for item in relic_buttons:
		item.show()
	skills_label.show()
	shop_open = false
	recycling = false
	recycle_slot = -1
	shop_slots.clear()

func show_shop() -> void:
	var run: Run = screen.run
	if not run.can_manage_cores() or run.has_core_offer():
		return
	var shop := run.shop
	var card := _dialog()
	var next := shop.next_refresh()
	var stock := "Final stock" if run.wave_limit() > 0 and next > run.wave_limit() else "Stock refreshes at Wave %d" % next
	_label(card, "%d Essence  ·  %s" % [int(shop.state.essence), stock], Rect2(31, 13, 400, 37), 20)
	screen.place(card, InterfaceLoop.new("merchant"), 180, 25, 365, 270)
	screen.place(card, InterfaceLoop.new("cat"), 84, 225, 188, 78)
	screen.button(card, "Back", screen._close, 998, 12, 117).name = "ShopBack"

	detail_title = _label(card, "", Rect2(605, 119, 375, 45), 23, UI.GOLD)
	detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_body = _label(card, "", Rect2(605, 166, 375, 105), 18)
	detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_actions = Control.new()
	detail_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(card, detail_actions, 601, 233, 385, 46)
	var allowed: Array[Control] = []
	var lesson := "buy_relic" if not screen.tutorial.is_done("buy_relic") and screen._has_tutorial_offer(false) else "upgrade"
	for index in shop.state.stock.size():
		var buy := _offer(card, index, Vector2(76 + index * 220, 317))
		if not buy.disabled and (shop.level(shop.state.stock[index].id) > 0) == (lesson == "upgrade"):
			allowed.append(buy)
	var recycle := _art_button(card, "recycle", "Recycle", Vector2(760, 352), _begin_recycling)
	recycle.name = "TacticalRecycle"
	recycle.mouse_entered.connect(_describe_recycling)
	var dice := _art_button(card, "reroll", "%d Essence" % shop.reroll_cost(), Vector2(910, 352), _reroll)
	dice.name = "TacticalReroll"
	dice.mouse_entered.connect(_describe_reroll)
	dice_button = dice
	for slot in shop.state.slots.size():
		var item: Dictionary = shop.state.slots[slot]
		var owned: Button = screen.button(card, "", _select_owned.bind(slot), 143 + slot * 106, 529, 87)
		owned.size.y = 87
		owned.name = "TacticalSlot%d" % slot
		owned.expand_icon = true
		owned.add_theme_constant_override("icon_max_width", 76)
		var locked: bool = slot >= int(shop.state.unlocked)
		owned.disabled = item.is_empty()
		Premium.premium_button(owned, "relic_socket", Vector2.ZERO, COLORS.get(shop.definition(item.get("id", "")).get("rarity"), Color.WHITE))
		if item.is_empty():
			owned.icon = Premium.art("lock") if locked else null
			owned.text = "" if locked else "◇"
			owned.tooltip_text = "Locked slot" if locked else "Empty slot"
		else:
			owned.icon = TacticalArt.shop_icon(item.id, shop.icon_id(item.id))
			owned.tooltip_text = _relic_text(item)
			var rank := _label(owned, ["I", "II", "III", "IV", "V"][int(item.level) - 1], Rect2(55, 63, 30, 20), 16)
			rank.position.x = 57
		shop_slots.append(owned)
	if shop.state.stock.is_empty():
		_set_details("Tactical Skills", "No new offers remain.")
	else:
		_select_offer(0)
	if not allowed.is_empty():
		allowed.append_array([card.get_node("ShopBack"), dice, recycle])
		for preview in card.find_children("RelicPreview*", "Button", true, false):
			allowed.append(preview)
		var readable: Array[Control] = [card]
		screen._guide_action(lesson, allowed[0], allowed, readable)

func _offer(card: Panel, index: int, at: Vector2) -> Button:
	var shop: Run.Shop = screen.run.shop
	var offer: Dictionary = shop.state.stock[index]
	var skill := shop.definition(offer.id)
	var level := shop.level(offer.id)
	var capped := level >= shop.max_rank(offer.id)
	var tint: Color = COLORS[skill.rarity]
	var tile: Panel = screen.panel(card, at.x, at.y, 202, 196)
	var affordable := shop.can_buy(index)
	var surface := UI.surface(Color("#241831f5") if affordable else Color("#171320f5"), tint if affordable else tint.darkened(0.28), 9)
	surface.set_border_width_all(2)
	tile.add_theme_stylebox_override("panel", surface)
	var preview: Button = screen.button(tile, "", _select_offer.bind(index), 5, 5, 192)
	preview.name = "RelicPreview%d" % index
	preview.size.y = 150
	for state in ["normal", "disabled"]:
		preview.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var icon := Art.image(TacticalArt.shop_icon(offer.id, shop.icon_id(offer.id)))
	screen.place(preview, icon, 40, 15, 112, 91)
	var rarity := _label(preview, skill.rarity, Rect2(0, 0, 192, 22), 16, tint)
	rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.mouse_entered.connect(func():
		if not recycling:
			_select_offer(index))
	var name_label := _label(tile, skill.name, Rect2(6, 110, 190, 48), 19, UI.IVORY)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var caption := "Purchased" if offer.sold else "Max Rank" if capped else "%s · %d Essence" % [
		"Upgrade" if level > 0 else "Buy", shop.purchase_price(offer.id)]
	if not (offer.sold or capped or affordable):
		var shortfall := shop.purchase_price(offer.id) - int(shop.state.essence)
		if shortfall > 0:
			caption = "Need %d more Essence" % shortfall
		elif level == 0 and shop.empty_slot() < 0:
			caption = "No free skill slot"
		else:
			caption = "Unavailable"
	var buy: Button = screen.button(tile, caption, _buy.bind(index), 9, 160, 184, "gold")
	buy.custom_minimum_size.y = 29
	buy.size.y = 29
	buy.add_theme_font_size_override("font_size", 15)
	buy.name = "RelicOffer%d" % index
	buy.disabled = not affordable
	buy.mouse_entered.connect(_select_offer.bind(index))
	return buy

func _label(parent: Control, text: String, rect: Rect2, pixels: int, tint := UI.IVORY) -> Label:
	var label := UI.label(text, pixels, tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color("#190b22"))
	label.add_theme_constant_override("outline_size", 4)
	screen.place(parent, label, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	return label

func _art_button(card: Panel, icon: String, caption: String, position: Vector2, action: Callable) -> Button:
	var button: Button = screen.button(card, "", action, position.x, position.y, 115)
	button.size.y = 116
	var view := Art.image(Art.texture("ui_refinement/controls", icon))
	screen.place(button, view, 17, 1, 81, 81)
	var label := _label(button, caption, Rect2(3, 81, 109, 29), 16, UI.GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return button

func _set_details(title: String, description: String) -> void:
	detail_title.text = title
	detail_body.text = description
	for child in detail_actions.get_children():
		detail_actions.remove_child(child)
		child.queue_free()

func _select_offer(index: int) -> void:
	if recycling:
		return
	var shop: Run.Shop = screen.run.shop
	var offer: Dictionary = shop.state.stock[index]
	var skill := shop.definition(offer.id)
	var rank := mini(shop.level(offer.id) + 1, shop.max_rank(offer.id))
	_set_details(skill.name, "%s · Rank %d · %d Essence\n%s" % [
		skill.rarity, rank, shop.purchase_price(offer.id), shop.describe(offer.id, rank)])

func _buy(index: int) -> void:
	if recycling:
		return
	var shop: Run.Shop = screen.run.shop
	var upgrade := shop.level(shop.state.stock[index].id) > 0
	if screen.run.buy_relic(index):
		Audio.instance.sfx("progression/purchase")
		screen._tutorial_event("buy_relic")
		if upgrade:
			screen._tutorial_event("upgrade")
		screen.refresh()
		show_shop()
	else:
		feedback.text = "Purchase unavailable. Essence and stock are unchanged."

func _select_owned(slot: int) -> void:
	var shop: Run.Shop = screen.run.shop
	var item: Dictionary = shop.state.slots[slot]
	if item.is_empty():
		return
	if recycling:
		recycle_slot = slot
		_set_details("Recycle " + shop.definition(item.id).name + "?", "%d%% refund · +%d Essence" % [
			roundi(shop.refund_fraction * 100), shop.refund(slot)])
		var confirm: Button = screen.button(detail_actions, "Confirm recycle", _recycle, 0, 0, 198, "gold")
		confirm.name = "ConfirmRecycle"
		_cancel_action(210)
		return
	var definition := shop.definition(item.id)
	_set_details(definition.name, "%s · Rank %d\n%s" % [definition.rarity, item.level, shop.describe(item.id, int(item.level))])

func _describe_recycling() -> void:
	if not recycling:
		_set_details("Recycle a Tactical Skill", "Select an equipped skill, then confirm. Refund: %d%% of invested Essence." %
			roundi(screen.run.shop.refund_fraction * 100))

func _describe_reroll() -> void:
	if recycling:
		return
	var shop: Run.Shop = screen.run.shop
	var cost := shop.reroll_cost()
	var details := "Refresh the three offers for %d Essence. Each reroll increases the cost." % cost
	if int(shop.state.essence) < cost:
		details += " Not enough Essence."
	_set_details("Reroll offers", details)

func _begin_recycling() -> void:
	if recycling:
		_cancel_recycling()
		return
	recycling = true
	screen.guide.show_lesson({}, null)
	dice_button.disabled = true
	for buy in screen.overlay.find_children("RelicOffer*", "Button", true, false):
		buy.disabled = true
	for button in shop_slots:
		if not button.disabled:
			var outline := UI.surface(Color("#3e251c"), UI.GOLD, 8)
			outline.set_border_width_all(3)
			button.add_theme_stylebox_override("normal", outline)
	_set_details("Recycle a Tactical Skill", "Select a highlighted skill for an Essence refund.")
	_cancel_action(0)

func _cancel_action(x: float) -> void:
	var cancel: Button = screen.button(detail_actions, "Cancel", _cancel_recycling, x, 0, 142)
	cancel.name = "CancelRecycle"

func _cancel_recycling() -> void:
	show_shop()

func _reroll() -> void:
	if recycling:
		return
	var shop: Run.Shop = screen.run.shop
	if int(shop.state.essence) >= shop.reroll_cost():
		if screen.run.reroll_tactical_shop():
			screen.refresh()
			show_shop()
		else:
			feedback.text = "Reroll unavailable. Essence and stock are unchanged."
	_describe_reroll()

func _recycle() -> void:
	if recycling and recycle_slot >= 0 and screen.run.recycle_tactical_skill(recycle_slot):
		Audio.instance.sfx("progression/recycle")
		screen.refresh()
		show_shop()
	else:
		feedback.text = "Recycle unavailable. No Essence was added."

func _dialog() -> Panel:
	screen._close()
	screen._cover_keyboard_focus()
	var shade := ColorRect.new()
	shade.color = Color.TRANSPARENT
	screen.overlay = shade
	screen.place(screen.ui, shade, 0, 0, 1920, 1080)
	var backdrop: Panel = screen.panel(shade, 472, 250, 1412, 642)
	backdrop.add_theme_stylebox_override("panel", UI.surface(Color("#160e21"), Color("#b78149")))
	var card: Panel = screen.panel(backdrop, 136, 0, 1140, 642)
	card.name = "BattlefieldShop"
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	screen.place(card, Art.image(Art.texture("ui_refinement", "shop")), 0, 0, 1140, 642)
	feedback = _label(card, "", Rect2(32, 616, 1060, 25), 18, Color("#ff929d"))
	shop_open = true
	for item in relic_buttons:
		item.hide()
	skills_label.hide()
	screen._update_tutorial()
	return card
