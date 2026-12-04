extends RefCounted

const ResearchRun := preload("res://game/progression/campaign_run.gd")

const Audio := preload("res://game/audio/game_audio.gd")

const Map := preload("res://game/screens/permanent_research_map.gd")
const Research := preload("res://game/progression/permanent_research.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")

var screen: Control
var map: Map
var selected := ""
var active_branch := ""
var tabs := {}
var title: Label
var description: Label
var balance: Label
var feedback: Label
var buy: Button
var reset: Button

func _init(campaign: Control) -> void:
	screen = campaign

var node_reward_icon: TextureRect

const CATEGORY_ART := {"": "all_branches", "summoning": "summoning", "army": "army", "tactical": "tactical_shop",
	"engineering": "rune_cores", "evolution": "evolution_imprints", "economy": "supply", "slots": "slot_mastery"}

func open(confirm_reset := false) -> void:
	var profile = screen.profile
	if confirm_reset:
		var message := "Full refund · %d Rune Crystals\nThis clears constellation purchases. Legacy unlocks and campaign records are preserved." % profile.research_refund()
		var card: Panel = screen._confirmation("Reset Permanent Research?", message, Vector2(700, 300))
		screen.button(card, "Cancel", open, 34, 205, 185)
		screen.button(card, "Confirm free reset", func():
			var success: bool = profile.reset_research()
			open()
			if not success:
				feedback.text = "Research could not be reset."
		, 241, 205, 330, "gold")
		return
	var card: Panel = screen._modal("Research Constellation", "Spend Rune Crystals between campaigns. Research bonuses are locked in when you start a run.", true, screen._close if screen.battlefield_enabled else screen._main_menu)
	balance = UI.label("", 22, UI.GOLD)
	screen.place(card, Art.image(Art.premium_reward_icon("research")), 35, 125, 32, 32)
	screen.place(card, balance, 75, 124, 1360, 36)
	tabs.clear()
	var filters := [""]
	filters.append_array(Research.DATA.branches.keys())
	var filter_row := UI.stack(false, 8)
	screen.place(card, filter_row, 35, 169, 1758, 61)
	for branch: String in filters:
		var caption: String = "All branches" if branch.is_empty() else Research.DATA.branches[branch].name
		var item := UI.button("")
		item.custom_minimum_size.x = 0
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.toggle_mode = true
		item.tooltip_text = caption
		item.pressed.connect(_filter.bind(branch))
		tabs[branch] = item
		filter_row.add_child(item)
		var content := UI.stack(false, 5)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		item.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 7
		content.offset_right = -7
		var category := Art.image(Art.texture("ui_refinement/categories", CATEGORY_ART[branch]))
		category.custom_minimum_size = Vector2(46, 46)
		category.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(category)
		var label := UI.label("Evolution and\nImprints" if branch == "evolution" else caption, 18, UI.IVORY)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		content.add_child(label)
	map = Map.new()
	map.profile = profile
	map.picked.connect(_select)
	screen.place(card, map, 35, 254, 1184, 562)
	var details: Panel = screen.panel(card, 1244, 254, 549, 612)
	title = UI.label("", 31, UI.GOLD, true)
	screen.place(details, title, 24, 18, 448, 55)
	node_reward_icon = Art.image(null)
	screen.place(details, node_reward_icon, 467, 23, 55, 50)
	description = UI.label("", 23, UI.IVORY)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(details, description, 24, 90, 500, 245)
	buy = screen.button(details, "Purchase", _buy, 24, 353, 500, "gold")
	feedback = UI.label("", 19, UI.MUTED)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(details, feedback, 24, 420, 500, 115)
	var zoom_out: Button = screen.button(card, "− Zoom", func(): map.zoom_by(1.0 / 1.25), 35, 902, 154)
	var zoom_in: Button = screen.button(card, "+ Zoom", func(): map.zoom_by(1.25), 202, 902, 154)
	var center: Button = screen.button(card, "Center view", func(): map.center_view(), 369, 902, 202)
	screen.place(card, UI.label("Drag to pan · Scroll to zoom · + Available · ✓ Purchased", 18, UI.MUTED), 35, 964, 630, 27)
	reset = screen.button(card, "Reset research", open.bind(true), 1244, 902, 549)
	if selected.is_empty():
		selected = Research.ROOT
	_filter(active_branch)
	if Research.DATA.nodes.keys().any(func(id): return profile.research_blocker(id).is_empty()):
		var allowed: Array[Control] = [map, buy, filter_row, zoom_out, zoom_in, center, card.get_node("ModalBack")]
		var readable: Array[Control] = [details, balance]
		screen._guide_action("research_tree", _tutorial_anchor(), allowed, readable)

func _filter(branch: String) -> void:
	active_branch = branch
	for id: String in tabs:
		tabs[id].set_pressed_no_signal(id == branch)
		tabs[id].modulate = UI.GOLD if id == branch else Color.WHITE
	map.filter_branch(branch)
	if not map.positions.has(selected):
		selected = Research.ROOT
	_select(selected)

func _select(id: String) -> void:
	selected = id
	map.selected = id
	_refresh()

func _refresh() -> void:
	var profile = screen.profile
	balance.text = "◆ %d Rune Crystals    ·    %d/%d nodes purchased" % [
		profile.crystals, profile.research_ledger.size(), Research.DATA.nodes.size()]
	var node: Dictionary = Research.DATA.nodes[selected]
	var owned: bool = profile.research_level(selected) > 0
	title.text = node.name
	node_reward_icon.texture = Art.approved_icon("research", selected)
	var branch_name: String = "Constellation center" if node.branch.is_empty() else Research.DATA.branches[node.branch].name
	description.text = "%s · Tier %d\n%s\n\n%s" % [branch_name, int(node.tier), map.node_state(selected), node.benefit]
	var names := PackedStringArray()
	match node.effect.type:
		"shop_unlock":
			for id: String in node.effect.key:
				names.append(ResearchRun.Shop.DATA.relics[id].name)
		"core_unlock":
			for id: String in node.effect.key:
				names.append(ResearchRun.Cores.DEFINITIONS[id].name)
		"imprint_unlock":
			for id: String in node.effect.key:
				names.append(ResearchRun.Growth.DATA.imprints[id].name)
	if not names.is_empty():
		description.text += "\n\nUnlocks: " + ", ".join(names)
	if node.effect.type == "conversion_levels_rate":
		description.text += "\n\nFractions carry over between conversions."
	var reason: String = profile.research_blocker(selected)
	buy.disabled = not reason.is_empty()
	buy.text = "Purchased" if owned else "Purchase · %d ◆" % Research.cost(selected)
	feedback.text = reason
	buy.tooltip_text = reason
	if screen.guide.visible and screen.guide.current.get("id", "") == "research_tree":
		screen.guide.target = _tutorial_anchor()
	reset.disabled = profile.campaign_active or profile.research_ledger.is_empty()
	reset.text = "Reset research · Refund %d ◆" % profile.research_refund()
	map.queue_redraw()

func _buy() -> void:
	var success: bool = screen.profile.buy_research(selected)
	if success:
		Audio.instance.sfx("progression/research")
		map.reveal_connections()
		screen._tutorial_event("research_purchase")
		if screen.guide.current.get("id", "") == "research_tree":
			screen.guide.show_lesson({}, null)
	_refresh()
	if not success and feedback.text.is_empty():
		feedback.text = screen.profile.notice

func _tutorial_anchor() -> Control:
	if buy.disabled:
		return map
	return buy
