extends RefCounted

const ResearchRun := preload("res://game/progression/campaign_run.gd")

const Audio := preload("res://game/audio/game_audio.gd")

const Map := preload("res://game/screens/permanent_research_map.gd")
const Research := preload("res://game/progression/permanent_research.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")

var screen: Control
var map: Map
var return_to_defeat := false
var selected := Research.ROOT
var catalog: Dictionary = Research.DATA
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
	var card: Panel = screen._modal(tr("Permanent Upgrades"), tr("Both constellations strengthen Campaign and Endless."), true, _back)
	for option in [[tr("Normal Research"), Research.DATA], [tr("Endless Research"), Research.ENDLESS]]:
		var selector: Button = screen.button(card, option[0], _switch.bind(option[1]), 1050 if option[1] == Research.DATA else 1400, 103, 330)
		selector.modulate = UI.GOLD if catalog == option[1] else Color.WHITE
	balance = UI.label("", 22, UI.GOLD)
	screen.place(card, Art.image(Art.premium_reward_icon("research")), 35, 125, 32, 32)
	screen.place(card, balance, 75, 124, 1360, 36)
	tabs.clear()
	var filters := [""]
	filters.append_array(catalog.branches.keys())
	var filter_row := UI.stack(false, 8)
	screen.place(card, filter_row, 35, 169, 1758, 61)
	for branch: String in filters:
		var caption: String = "All branches" if branch.is_empty() else catalog.branches[branch].name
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
	map.catalog = catalog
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
	buy = screen.button(details, "Purchase", _buy.bind(map), 24, 353, 500, "gold")
	feedback = UI.label("", 19, UI.MUTED)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(details, feedback, 24, 420, 500, 115)
	var zoom_out: Button = screen.button(card, "− Zoom", func(): map.zoom_by(1.0 / 1.25), 35, 902, 154)
	var zoom_in: Button = screen.button(card, "+ Zoom", func(): map.zoom_by(1.25), 202, 902, 154)
	var center: Button = screen.button(card, "Center view", func(): map.center_view(), 369, 902, 202)
	screen.place(card, UI.label("Drag to pan · Scroll to zoom · + Available · ✓ Purchased", 18, UI.MUTED), 35, 964, 630, 27)
	reset = screen.button(card, "Reset research", open.bind(true), 1244, 902, 549)
	_filter(active_branch)
	if catalog == Research.DATA and catalog.nodes.keys().any(func(id): return profile.research_blocker(id).is_empty()):
		var allowed: Array[Control] = [map, buy, filter_row, zoom_out, zoom_in, center, card.get_node("ModalBack")]
		var readable: Array[Control] = [details, balance]
		screen._guide_action("research_tree", _tutorial_anchor(), allowed, readable)

func _back() -> void:
	if return_to_defeat and screen.run.result == "Defeat":
		screen._results()
	elif screen.battlefield_enabled:
		screen._close()
	else:
		screen._main_menu()

func _switch(next: Dictionary) -> void:
	if catalog == next:
		return
	catalog = next
	selected = Research.ROOT if next == Research.DATA else ""
	active_branch = ""
	open()

func _filter(branch: String) -> void:
	active_branch = branch
	for id: String in tabs:
		tabs[id].set_pressed_no_signal(id == branch)
		tabs[id].modulate = UI.GOLD if id == branch else Color.WHITE
	map.filter_branch(branch)
	_refresh()

func _select(id: String) -> void:
	selected = id
	_refresh()

func _refresh() -> void:
	var profile = screen.profile
	balance.text = "◆ %d Rune Crystals    ·    %d/%d nodes purchased" % [
		profile.crystals, catalog.nodes.keys().filter(func(id): return profile.research_level(id) > 0).size(), catalog.nodes.size()]
	if not map.positions.has(selected):
		selected = ""
	map.selected = selected
	map.queue_redraw()
	reset.disabled = profile.campaign_active or profile.research_ledger.is_empty()
	reset.text = "Reset research · Refund %d ◆" % profile.research_refund()
	_refresh_details()
	if screen.guide.visible and screen.guide.current.get("id", "") == "research_tree":
		screen.guide.target = _tutorial_anchor()

func _refresh_details() -> void:
	if selected.is_empty():
		title.text = tr("Select a research node")
		node_reward_icon.texture = null
		description.text = ""
		buy.text = tr("Purchase")
		buy.disabled = true
		buy.tooltip_text = ""
		feedback.text = ""
		return
	var profile = screen.profile
	var node: Dictionary = catalog.nodes[selected]
	var owned: bool = profile.research_level(selected) > 0
	title.text = node.name
	node_reward_icon.texture = Art.approved_icon("research", node.get("icon", selected))
	var branch_name: String = "Constellation center" if node.branch.is_empty() else catalog.branches[node.branch].name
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
	if node.has("endless_wave"):
		if node.endless_wave > 0:
			description.text += tr("\nRequires Endless Wave %d cleared.") % node.endless_wave
		var parents: Array = node.requires
		if not parents.is_empty():
			description.text += tr("\nRequires %s.") % Research.node(parents[0]).name
	if node.effect.type in ["army_hp", "army_attack", "army_defense", "army_speed", "army_movement", "army_healing", "army_boss_damage", "spin_discount", "capacity", "starting_lives", "starting_gold", "spins", "nudges", "absorb_levels"]:
		var current := float(Research.bonuses(profile.research_ledger).get(node.effect.type, 0))
		var percentage := float(node.effect.amount) < 1.0
		description.text += tr("\nCurrent permanent bonus %s") % ("%s%%" % str(snappedf(current * 100.0, 0.01)) if percentage else str(int(current)))
	var reason: String = profile.research_blocker(selected)
	buy.disabled = not reason.is_empty()
	buy.text = "Purchased" if owned else "Purchase · %d ◆" % Research.cost(selected)
	feedback.text = reason
	buy.tooltip_text = reason

func _buy(source: Map) -> void:
	if map != source or not map.is_visible_in_tree():
		return
	if not map.positions.has(selected) or map.selected != selected:
		_select("")
		return
	# The profile rechecks prerequisites, funds and campaign state before spending.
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
