extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Tutorial := preload("res://game/progression/tutorial.gd")
const Visuals := preload("res://game/components/visual_settings.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func send(event: InputEvent, point: Vector2) -> void:
	event.position = root.get_final_transform() * point
	if event is InputEventMouse:
		event.global_position = event.position
	event.window_id = root.get_window_id()
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func press(point: Vector2, down: bool, touch: bool) -> void:
	if touch:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.pressed = down
		await send(event, point)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		await send(event, point)

func move(point: Vector2, touch: bool) -> void:
	if touch:
		await send(InputEventScreenDrag.new(), point)
	else:
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		await send(event, point)

func click(control: Control, touch := false) -> void:
	var center := control.get_global_transform_with_canvas() * (control.size / 2)
	await press(center, true, touch)
	await press(center, false, touch)

func capture(name: String) -> void:
	var destination := OS.get_environment("RUNE_CAPTURE_DIR")
	if not destination.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size() == root.size, "Godot captured the requested resolution")
		check(image.save_png(destination.path_join("%s-%dx%d.png" % [name, root.size.x, root.size.y])) == OK, "Saved " + name)

const GRID := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]
const CHAPTER := "whispering_forest"

func control(parent: Node, caption: String) -> Button:
	for item: Button in parent.find_children("*", "Button", true, false):
		if item.text == caption and item.is_visible_in_tree():
			return item
	return null

func field_point(screen: Control, slot: int) -> Vector2:
	return screen.field.get_global_transform_with_canvas() * screen.field.ground_point(screen.run.deployment_position(slot))

func drag(from: Vector2, to: Vector2, touch: bool) -> void:
	await press(from, true, touch)
	await move(to, touch)
	await press(to, false, touch)

func isolate(screen: Control, id: String) -> void:
	screen.tutorial.replay()
	for other: String in Tutorial.ids():
		if other != id:
			screen.tutorial.resolve(other, true)
	screen.refresh()

func lesson(screen: Control, id: String) -> bool:
	return screen.guide.visible and screen.guide.current.get("id", "") == id

func add_hero(run: Run, slot: int, kind: String, rarity: String, position: Array) -> void:
	var id: int = run.pools[kind + ":" + rarity][0]
	run.army[slot] = Run.new_recruit(id)
	run.army[slot].deployment = position

func _run() -> void:
	var touch := OS.get_cmdline_user_args().has("touch")
	root.size = Vector2i(1280, 720) if touch else Vector2i(1920, 1080)
	Visuals.battle_speed = 1
	var player := Run.Profile.new("")
	var run := Run.new(player, "", false)
	var screen := Scene.instantiate()
	screen.run = run
	screen.profile = player
	root.add_child(screen)
	await process_frame

	isolate(screen, "campaign_select")
	screen._main_menu()
	check(lesson(screen, "campaign_select"), "Campaign entry shows actionable guidance")
	await click(control(screen.overlay, "Campaign"), touch)
	check(lesson(screen, "campaign_select"), "Opening the map does not complete campaign selection")
	await click(control(screen.overlay, "Start campaign"), touch)
	await create_timer(0.95).timeout
	check(run.active and screen.tutorial.is_done("campaign_select"), "Starting an available chapter completes campaign selection")

	isolate(screen, "summon")
	check(lesson(screen, "summon") and screen.guide.target == screen.spin_button, "Spin is the first preparation target")
	check(control(screen.guide, "Got it") == null and control(screen.guide, "Skip") != null, "Only Skip is offered")
	await capture("tutorial")
	var prior_speed: int = screen.speed
	await click(screen.speed_button, touch)
	check(screen.speed == prior_speed and lesson(screen, "summon"), "Unrelated gameplay input is blocked")
	await click(screen.spin_button, touch)
	while screen.rolling:
		await process_frame
	check(screen.tutorial.is_done("summon") and run.spins > 0, "A saved spin completes the lesson")

	add_hero(run, 0, "Knight", "N", [0.30, 0.64])
	add_hero(run, 1, "Archer", "R", [0.78, 0.40])
	for slot in range(2, run.capacity):
		run.army[slot] = {}
	isolate(screen, "select_hero")
	var start := field_point(screen, 0)
	await press(start, true, touch)
	await press(start, false, touch)
	check(screen.selected == 0 and screen.tutorial.is_done("select_hero"), "Inspecting a hero completes selection")
	await capture("character-inspection")

	isolate(screen, "formation")
	await click(screen.wave_button, touch)
	check(screen.battle == null and lesson(screen, "formation"), "Fight is blocked even when it overlaps the highlighted field")
	var destination: Vector2 = screen.field.get_global_transform_with_canvas() * screen.field.ground_point(Vector2(220, 490))
	var invalid: Vector2 = screen.field.get_global_transform_with_canvas() * screen.field.ground_point(Vector2(815, 490))
	await drag(start, invalid, touch)
	check(not screen.tutorial.is_done("formation") and field_point(screen, 0).is_equal_approx(start), "Invalid placement neither moves a unit nor advances")
	await drag(start, destination, touch)
	check(screen.tutorial.is_done("formation") and not field_point(screen, 0).is_equal_approx(start), "A valid deployment completes formation")
	screen._show_machine()

	isolate(screen, "nudge")
	run.grid = GRID.duplicate()
	screen.refresh()
	await click(screen.nudge_buttons[1], touch)
	check(screen.tutorial.is_done("nudge"), "A real nudge completes its lesson")

	for slot in range(2, run.capacity):
		run.army[slot] = {}
	isolate(screen, Tutorial.ABSORPTION_LESSON)
	await click(screen.absorb_button, touch)
	var pair: Vector2i = screen.guide.absorption_pair
	check(pair.x >= 0 and pair.y >= 0, "Absorption guidance finds an eligible source and destination")
	await capture("absorption-guide")
	var donor := run.unit_key(pair.x)
	var recipient := run.unit_key(pair.y)
	var before := run.army.duplicate(true)
	await drag(field_point(screen, pair.x), field_point(screen, pair.y), touch)
	check(run.army == before and not screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "A valid drop opens review before mutation")
	await capture("absorption-confirmation")
	await click(control(screen.overlay, "Cancel"), touch)
	check(run.army == before and not screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "Cancel preserves positions and XP")
	await drag(field_point(screen, pair.x), field_point(screen, pair.y), touch)
	var confirm := control(screen.overlay, "Confirm Absorption")
	var gain: int = run.preview_absorption(recipient, donor).gain
	await click(confirm, touch)
	screen._commit_absorption(recipient, donor, "", -1, gain)
	check(run.slot_for(donor) == -1 and run.army[run.slot_for(recipient)].xp == gain, "Confirm consumes the source and applies XP once")
	check(screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "Confirmation completes the absorption lesson")
	await click(screen.absorb_button, touch)

	run.shop.state.stock = [
		{"id": "flame_orb", "sold": false}, {"id": "frost_crystal", "sold": false},
		{"id": "lightning_stone", "sold": false}, {"id": "phoenix_feather", "sold": false}]
	run.shop.state.essence = 0
	run.shop.state.unread_stock = true
	isolate(screen, "buy_relic")
	check(screen.relic_shop_panel.stock_label.text == "NEW", "Fresh stock shows NEW at zero Essence")
	await click(screen.shop_button, touch)
	check(not run.shop.state.unread_stock and not screen.relic_shop_panel.stock_glow.visible, "Inspect clears NEW when purchases are unaffordable")
	screen._close()
	run.shop.state.essence = 999
	screen.refresh()
	check(screen.relic_shop_panel.stock_label.text == "BUY" and screen.relic_shop_panel.stock_glow.visible, "Affordable stock highlights the shop")
	await click(screen.shop_button, touch)
	await capture("skill-shop")
	await click(screen.overlay.find_child("RelicOffer0", true, false), touch)
	check(screen.tutorial.is_done("buy_relic") and run.shop.level("flame_orb") == 1, "Buying an offer completes the lesson")
	screen._close()

	run.shop.state.stock = [{"id": "flame_orb", "sold": false}]
	isolate(screen, "upgrade")
	check(screen.relic_shop_panel.stock_label.text == "UPGRADE", "Eligible duplicate shows UPGRADE")
	await click(screen.shop_button, touch)
	await click(screen.overlay.find_child("RelicOffer0", true, false), touch)
	check(screen.tutorial.is_done("upgrade") and run.shop.level("flame_orb") == 2, "Upgrade applies and completes its lesson")
	check(not screen.relic_shop_panel.stock_glow.visible, "Sold duplicate clears highlight immediately")
	screen._close()
	run.shop.state.stock[0].sold = false
	run.shop.state.slots[0].level = int(Run.Shop.DATA.max_level)
	screen.refresh()
	check(not screen.relic_shop_panel.stock_glow.visible, "Maximum level does not highlight the shop")

	isolate(screen, "relic")
	await click(screen.relic_shop_panel.relic_buttons[0], touch)
	check(screen.tutorial.is_done("relic") and screen.relic_shop_panel.relic_tooltip.visible, "Relic inspection completes the lesson")
	await capture("relic-tooltip")

	run.cores.state.sockets[0] = "golden"
	isolate(screen, "core")
	if not screen.machine.visible:
		await click(screen.return_button, touch)
	await click(screen.core_panel.sockets[0], touch)
	check(screen.tutorial.is_done("core"), "Inspecting an equipped core completes its lesson")
	screen._close()

	var promoted := run.slot_for(recipient)
	run.army[promoted].xp = 25
	isolate(screen, "promotion")
	var unit_point := field_point(screen, promoted)
	await press(unit_point, true, touch)
	await press(unit_point, false, touch)
	await click(screen.promotion_button, touch)
	await capture("promotion")
	var option: String = run.promotion_options(promoted)[0].name
	await click(control(screen.overlay, "Choose " + option), touch)
	check(screen.tutorial.is_done("promotion") and run.hero_at(promoted).subclass == option and run.hero_at(promoted).visual_stage == 1, "Promotion saves the configured subclass and visual stage")

	for slot in run.capacity:
		if run.army[slot].is_empty():
			add_hero(run, slot, "Archer", "N", [0.10 + 0.10 * slot, 0.72])
	run.army.append(Run.new_recruit(run.pools["Knight:N"][0]))
	isolate(screen, "capacity")
	check(run.overflow() == 1 and lesson(screen, "capacity"), "Overflow offers an eligible recovery lesson")
	await click(screen.absorb_button, touch)
	await click(screen.formation_row.get_child(0), touch)
	unit_point = field_point(screen, promoted)
	await press(unit_point, true, touch)
	await press(unit_point, false, touch)
	await click(control(screen.overlay, "Confirm Absorption"), touch)
	check(run.overflow() == 0 and screen.tutorial.is_done("capacity"), "Confirming reserve absorption resolves overflow")
	await click(screen.absorb_button, touch)

	isolate(screen, "battle")
	run.wave = 5
	screen.refresh()
	await click(screen.wave_button, touch)
	check(screen.battle != null and screen.tutorial.is_done("battle"), "Starting a real battle completes guidance")
	check(is_instance_valid(screen.wave_announcement) and not screen.wave_announcement.is_queued_for_deletion(), "Elite encounter has a single banner")
	await capture("elite-wave")
	var banner: Panel = screen.wave_announcement
	await click(screen.pause_button, touch)
	var time: float = screen.battle.elapsed
	await click(screen.speed_button, touch)
	await create_timer(0.15).timeout
	check(screen.battle.elapsed == time and screen.wave_announcement == banner, "Pause stops combat time and speed changes do not restart announcement")
	await create_timer(2.05).timeout
	check(not is_instance_valid(banner), "Elite announcement automatically expires")
	await click(screen.pause_button, touch)
	var action_deadline := Time.get_ticks_msec() + 2500
	while not screen.battle.units.any(func(unit): return unit.has("visual_action")) and Time.get_ticks_msec() < action_deadline:
		await process_frame
	check(screen.battle.units.any(func(unit): return unit.has("visual_action") and unit.has("visual_direction")), "Live combat drives action poses and facing")
	await capture("combat-motion")
	await click(screen.pause_button, touch)
	screen.battle = null
	screen.field.battle = null
	run.preparation_locked = false
	run.battle_id = ""
	run.wave = run.wave_limit()
	screen.refresh()
	await click(screen.wave_button, touch)
	check(is_instance_valid(screen.wave_announcement) and screen.battle.units.any(func(unit): return unit.boss), "The configured final boss encounter displays its own announcement")
	await capture("boss-wave")
	run.wave = 1
	screen._announce_wave()
	await process_frame
	await process_frame
	check(not is_instance_valid(screen.wave_announcement), "Normal wave does not announce")

	screen.battle = null
	screen.field.battle = null
	run.active = false
	player.campaign_active = false
	player.grant(100)
	isolate(screen, "research_tree")
	screen._research()
	var research = screen.permanent_research
	await process_frame
	await click(research.tabs.engineering, touch)
	check(research.map.branch == "engineering" and research.tabs.engineering.button_pressed and not research.tabs.summoning.button_pressed, "Selected research branch remains highlighted")
	await click(research.tabs.summoning, touch)
	var node_point: Vector2 = research.map.get_global_transform_with_canvas() * (research.map.positions.rare_fortune * research.map.zoom + research.map.offset)
	await press(node_point, true, touch)
	await press(node_point, false, touch)
	await capture("permanent-research")
	var balance: int = player.crystals
	await click(research.buy, touch)
	check(player.research_level("rare_fortune") == 1 and player.crystals < balance and screen.tutorial.is_done("research_tree"), "Selecting and purchasing a rank deducts Crystals and completes guidance")
	screen._close()

	isolate(screen, "campaign_select")
	screen._main_menu()
	await click(screen.guide.skip_button, touch)
	check(not screen.guide.visible and player.tutorial.skip_all, "Skip exits the entire course immediately")
	await click(control(screen.overlay, "Help & Tutorials"), touch)
	await click(control(screen.overlay, "Replay Tutorial"), touch)
	check(lesson(screen, "campaign_select") and not player.tutorial.skip_all, "Replay opens the action-guided course")
	print("Phase 7.1A (%s): %d checks, %d failures" % ["touch" if touch else "mouse", checks, failures])
	quit(int(failures > 0))
