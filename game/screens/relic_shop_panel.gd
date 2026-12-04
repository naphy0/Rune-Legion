extends RefCounted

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
var relic_buttons: Array[Button] = []
var bar: Control
var selected_id := ""
var seen_stock := ""
var selected_shop_slot := -1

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
	screen.place(field_panel, UI.label("Tactical Skills", 20, Premium.GOLD, true), 10, 12, 132, 49)
	for slot in int(Run.Shop.DATA.max_slots):
		var bounds := Rect2(154 + slot * 61, 12, 53, 51)
		var item: Button = screen.prep_button(field_panel, "", _inspect.bind(slot), bounds, "socket")
		Premium.premium_button(item, "relic_socket", Vector2.ZERO)
		item.add_theme_font_size_override("font_size", 16)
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
		item.disabled = relic.is_empty()
		var definition := shop.definition(relic.get("id", ""))
		item.icon = TacticalArt.shop_icon(relic.id, shop.icon_id(relic.id)) if not relic.is_empty() else Premium.art("lock") if locked else null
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
		var caption: String = ["I", "II", "III", "IV", "V"][int(relic.level) - 1]
		if battle != null:
			var latest: float = battle.relics.activations.get(relic.id, -INF)
			if battle.elapsed - latest < float(Relics.DATA.visuals.flash_duration):
				tint = Color(1.55, 1.27, 0.76)
			if relic.id in ["phoenix_egg", "phoenix_feather"]:
				caption += " ×%d" % battle.relics.phoenix_charges
		item.modulate = tint
		item.text = caption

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

func show_shop() -> void:
	var run: Run = screen.run
	if not run.can_manage_cores() or run.has_core_offer():
		return
	var shop := run.shop
	var next := shop.next_refresh()
	var refresh_text := "Final stock" if run.wave_limit() > 0 and next > run.wave_limit() else "Stock refreshes at Wave %d" % next
	var card := _dialog("Tactical Skill Shop", "%d Essence  ·  %s" % [int(shop.state.essence), refresh_text], screen._close)
	var allowed: Array[Control] = []
	var lesson := "buy_relic" if not screen.tutorial.is_done("buy_relic") and screen._has_tutorial_offer(false) else "upgrade"
	for index in shop.state.stock.size():
		var buy := _offer(card, index, Vector2(28 + index * 386, 112), 372.0)
		if not buy.disabled and (shop.level(shop.state.stock[index].id) > 0) == (lesson == "upgrade"):
			allowed.append(buy)
	screen.place(card, UI.label("Owned Skills", 25, UI.GOLD, true), 28, 359, 550, 34)
	var reroll: Button = screen.button(card, "Reroll · %d Essence" % shop.reroll_cost(), _reroll, 865, 350, 300, "gold")
	reroll.name = "TacticalReroll"
	reroll.disabled = int(shop.state.essence) < shop.reroll_cost()
	if reroll.disabled:
		reroll.tooltip_text = "Not enough Essence for this reroll."
	for slot in shop.state.slots.size():
		var item: Dictionary = shop.state.slots[slot]
		var title := "Locked" if slot >= shop.state.unlocked else "Empty slot"
		if not item.is_empty():
			title = "%s · %s" % [shop.definition(item.id).name, ["I", "II", "III", "IV", "V"][int(item.level) - 1]]
		var owned: Button = screen.button(card, title, _select_owned.bind(slot),
			28 + (slot % 4) * 288, 414 + floori(slot / 4.0) * 63, 275, "gold" if slot == selected_shop_slot else "secondary")
		owned.name = "TacticalSlot%d" % slot
		owned.add_theme_font_size_override("font_size", 16)
		owned.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		owned.disabled = item.is_empty()
		if not item.is_empty():
			owned.icon = TacticalArt.shop_icon(item.id, shop.icon_id(item.id))
			owned.add_theme_constant_override("icon_max_width", 26)
			owned.tooltip_text = _relic_text(item)
	if selected_shop_slot >= 0 and not shop.state.slots[selected_shop_slot].is_empty():
		var selected: Dictionary = shop.state.slots[selected_shop_slot]
		var recycle: Button = screen.button(card, "Recycle · +%d Essence" % shop.refund(selected_shop_slot), _recycle, 28, 556, 300)
		recycle.name = "TacticalRecycle"
		if selected.id in Run.FIXED_STRUCTURES:
			var placement_hint := "Drag an Archer onto the platform." if selected.id == "wooden_watchtower" else "Deploys automatically."
			screen.place(card, UI.label(placement_hint, 19, UI.IVORY), 345, 565, 450, 38)
		elif shop.definition(selected.id).get("structure", false):
			var placement: Button = screen.button(card, "Move on battlefield" if selected.has("position") else "Place on battlefield",
				_place.bind(selected.id), 345, 556, 300, "gold")
			placement.name = "TacticalPlace"
	if not allowed.is_empty():
		allowed.append(card.get_node("ShopBack"))
		allowed.append(reroll)
		var readable: Array[Control] = [card]
		screen._guide_action(lesson, allowed[0], allowed, readable)

func _offer(card: Panel, index: int, pos: Vector2, width: float) -> Button:
	var shop: Run.Shop = screen.run.shop
	var offer: Dictionary = shop.state.stock[index]
	var skill := shop.definition(offer.id)
	var level := shop.level(offer.id)
	var capped := level >= shop.max_rank(offer.id)
	var tint: Color = COLORS[skill.rarity]
	var tile := _tile(card, pos, Vector2(width, 231), tint)
	screen.place(tile, Art.image(TacticalArt.shop_icon(offer.id, shop.icon_id(offer.id))), 16, 15, 36, 36)
	screen.place(tile, UI.label(skill.name, 22, UI.IVORY, true), 62, 13, width - 74, 42)
	screen.place(tile, UI.label("%s · %d Essence" % [skill.rarity, shop.purchase_price(offer.id)], 20, tint), 17, 57, width - 35, 25)
	var details := UI.label(shop.describe(offer.id, mini(level + 1, shop.max_rank(offer.id))), 18, UI.IVORY)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(tile, details, 17, 85, width - 35, 79)
	var caption := "Purchased" if offer.sold else "Max Rank" if capped else "Upgrade to Rank %s" % ["I", "II", "III"][level] if level > 0 else "Buy"
	if not offer.sold and level == 0 and shop.empty_slot() == -1:
		caption = "Recycle a skill to free a slot"
	var buy: Button = screen.button(tile, caption, _buy.bind(index), 17, 167, width - 35, "gold")
	buy.add_theme_font_size_override("font_size", 19)
	buy.name = "RelicOffer%d" % index
	buy.disabled = not shop.can_buy(index)
	if buy.disabled and not offer.sold and not capped and int(shop.state.essence) < shop.purchase_price(offer.id):
		buy.tooltip_text = "Not enough Essence. This purchase costs %d Essence." % shop.purchase_price(offer.id)
	return buy

func _buy(index: int) -> void:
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
	selected_shop_slot = slot
	show_shop()

func _reroll() -> void:
	if screen.run.reroll_tactical_shop():
		screen.refresh()
		show_shop()
	else:
		feedback.text = "Reroll unavailable. Essence and stock are unchanged."

func _recycle() -> void:
	if screen.run.recycle_tactical_skill(selected_shop_slot):
		Audio.instance.sfx("progression/recycle")
		selected_shop_slot = -1
		screen.refresh()
		show_shop()
	else:
		feedback.text = "Recycle unavailable. No Essence was added."

func _place(id: String) -> void:
	screen.begin_structure_placement(id)

func _dialog(title: String, subtitle: String, back: Callable) -> Panel:
	screen._close()
	screen._cover_keyboard_focus()
	var shade := ColorRect.new()
	shade.color = Color.TRANSPARENT
	screen.overlay = shade
	screen.place(screen.ui, shade, 0, 0, 1920, 1080)
	var size := Vector2(1200, 665)
	var origin: Vector2 = (screen.DESIGN - size) * 0.5
	var card: Panel = screen.panel(shade, origin.x, origin.y, size.x, size.y)
	card.name = "BattlefieldShop"
	screen.place(card, UI.label(title, 43, UI.GOLD, true), 28, 14, 875, 52)
	screen.place(card, UI.label(subtitle, 22, UI.MUTED), 28, 67, 1130, 34)
	screen.button(card, "Back", back, 1032, 19, 140).name = "ShopBack"
	feedback = UI.label("", 18, Color("#ff929d"))
	screen.place(card, feedback, 28, 624, 1144, 27)
	screen._update_tutorial()
	return card

func _tile(parent: Control, pos: Vector2, size: Vector2, tint: Color) -> Panel:
	var tile: Panel = screen.panel(parent, pos.x, pos.y, size.x, size.y)
	var surface := UI.surface(Color("#211830"), tint, 10)
	surface.set_border_width_all(3)
	tile.add_theme_stylebox_override("panel", surface)
	return tile
