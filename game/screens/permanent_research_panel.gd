extends RefCounted

const Map := preload("res://game/screens/permanent_research_map.gd")
const Research := preload("res://game/progression/permanent_research.gd")
const Guide := preload("res://game/screens/tutorial_guide.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")

var screen: Control
var map: Map
var selected := ""
var title: Label
var description: Label
var balance: Label
var feedback: Label
var buy: Button
var reset: Button
var coach: Guide

func _init(campaign: Control) -> void:
	screen = campaign

var node_reward_icon: TextureRect

func open(confirm_reset := false) -> void:
	coach = null
	var profile = screen.profile
	if confirm_reset:
		var card: Panel = screen._modal("Reset Permanent Research?", "Full refund · %d Rune Crystals" % profile.research_refund(), true)
		screen.place(card, UI.label("This clears purchased constellation nodes. Legacy unlocks and campaign records are preserved.", 25), 34, 173, 1680, 65)
		screen.button(card, "Cancel", open, 34, 261, 185)
		screen.button(card, "Confirm free reset", func():
			var success: bool = profile.reset_research()
			open()
			if not success:
				feedback.text = "Research could not be reset."
		, 241, 261, 330, "gold")
		return
	var card: Panel = screen._modal("Permanent Research", "Spend Rune Crystals between campaigns. Research bonuses are locked in when you start a run.", true, screen._close if screen.battlefield_enabled else screen._main_menu)
	balance = UI.label("", 22, UI.GOLD)
	screen.place(card, Art.image(Art.premium_reward_icon("research")), 35, 125, 32, 32)
	screen.place(card, balance, 75, 124, 1360, 36)
	var filters := [""]
	filters.append_array(Research.DATA.branches.keys())
	var filter_scroll := ScrollContainer.new()
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var filter_row := UI.stack(false, 16)
	filter_scroll.add_child(filter_row)
	screen.place(card, filter_scroll, 35, 169, 1758, 72)
	for branch: String in filters:
		var label: String = "All branches" if branch.is_empty() else Research.DATA.branches[branch].name
		var item := UI.button(label)
		if not branch.is_empty():
			item.icon = Art.texture("research", branch)
			item.add_theme_constant_override("icon_max_width", 28)
		item.custom_minimum_size.x = 231
		item.pressed.connect(_filter.bind(branch))
		filter_row.add_child(item)
	map = Map.new()
	map.profile = profile
	map.picked.connect(_select)
	screen.place(card, map, 35, 254, 1184, 612)
	var details: Panel = screen.panel(card, 1244, 254, 549, 612)
	title = UI.label("", 31, UI.GOLD, true)
	screen.place(details, title, 24, 18, 448, 55)
	node_reward_icon = Art.image(null)
	screen.place(details, node_reward_icon, 467, 23, 55, 50)
	description = UI.label("", 23, UI.IVORY)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(details, description, 24, 90, 500, 195)
	buy = screen.button(details, "Purchase", _buy, 24, 290, 500, "gold")
	feedback = UI.label("", 19, UI.MUTED)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(details, feedback, 24, 353, 500, 38)
	screen.button(card, "− Zoom", func(): map.zoom_by(1.0 / 1.25), 35, 902, 154)
	screen.button(card, "+ Zoom", func(): map.zoom_by(1.25), 202, 902, 154)
	screen.button(card, "Center view", func(): map.center_view(), 369, 902, 202)
	screen.place(card, UI.label("Drag to pan · Scroll or use Zoom\n· Locked   + Available   # Purchased   ✓ Max", 19, UI.MUTED), 594, 905, 620, 60)
	reset = screen.button(card, "Reset research", open.bind(true), 1244, 902, 549)
	if selected.is_empty():
		selected = Research.DATA.nodes.keys()[0]
	var branch: String = Research.DATA.nodes[selected].branch
	map.filter_branch(branch)
	_select(selected)
	if screen._tutorial_enabled() and not screen.tutorial.is_done("research_tree") and profile.crystals > 0:
		for lesson: Dictionary in screen.tutorial.LESSONS:
			if lesson.id == "research_tree":
				coach = Guide.new(screen, screen.tutorial)
				coach.card_position = Vector2(1295, 647)
				coach.on_dismiss = func(): coach.show_lesson({}, null)
				screen.place(card, coach, 0, 0, 1828, 1000)
				coach.show_lesson(lesson, null)
				break

func _filter(branch: String) -> void:
	map.filter_branch(branch)

func _select(id: String) -> void:
	selected = id
	map.selected = id
	_refresh()

func _refresh() -> void:
	var profile = screen.profile
	var purchased := 0
	var ranked := 0
	var maximum := 0
	for id: String in Research.DATA.nodes:
		var amount: int = profile.research_level(id)
		purchased += int(amount > 0)
		ranked += amount
		maximum += int(Research.DATA.nodes[id].levels)
	balance.text = "◆ %d Rune Crystals    ·    %d/%d nodes    ·    %d/%d ranks" % [profile.crystals, purchased, Research.DATA.nodes.size(), ranked, maximum]
	var node: Dictionary = Research.DATA.nodes[selected]
	var level: int = profile.research_level(selected)
	var prereqs := PackedStringArray()
	for id: String in node.requires:
		prereqs.append(Research.DATA.nodes[id].name + (" ✓" if profile.research_level(id) else ""))
	title.text = node.name
	node_reward_icon.texture = Art.premium_reward_icon("starting_lives") if node.effect.type == "starting_lives" else null
	description.text = "%s · Tier %d\n%s · Level %d/%d\n\n%s\n\nPrerequisites\n%s" % [
		Research.DATA.branches[node.branch].name, int(node.tier), map.node_state(selected), level, int(node.levels),
		node.benefit, "\n".join(prereqs) if not prereqs.is_empty() else "None"]
	var reason: String = profile.research_blocker(selected)
	buy.disabled = not reason.is_empty()
	buy.text = "Max Level" if level >= int(node.levels) else "Purchase Level %d · %d ◆" % [level + 1, Research.cost(selected, level)]
	feedback.text = reason
	reset.disabled = profile.campaign_active or profile.research_ledger.is_empty()
	reset.text = "Reset research · Refund %d ◆" % profile.research_refund()
	map.queue_redraw()

func _buy() -> void:
	var success: bool = screen.profile.buy_research(selected)
	if success:
		screen._tutorial_event("research_purchase")
		if is_instance_valid(coach):
			coach.show_lesson({}, null)
	_refresh()
	if not success and feedback.text.is_empty():
		feedback.text = screen.profile.notice
