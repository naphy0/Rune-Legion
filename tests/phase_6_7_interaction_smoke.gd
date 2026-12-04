extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Tutorial := preload("res://game/progression/tutorial.gd")
const Display := preload("res://game/components/unit_display.gd")
const Visuals := preload("res://game/components/visual_settings.gd")
const Battle := preload("res://game/progression/auto_battle.gd")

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
		check(image.save_png(destination.path_join(name)) == OK, "Saved " + name)
		if name == "phase-6-8-preparation.png":
			_check_outline_colors(image)

func _check_outline_colors(image: Image) -> void:
	var dimensions := image.get_size()
	var palette := Display.RARITIES.values()
	var counts := [0, 0, 0, 0, 0]
	for y in range(roundi(dimensions.y * 0.52), roundi(dimensions.y * 0.86)):
		for x in range(roundi(dimensions.x * 0.29), roundi(dimensions.x * 0.61)):
			var pixel := image.get_pixel(x, y)
			for rarity in palette.size():
				var tint := Color(palette[rarity][1])
				if absf(pixel.r - tint.r) + absf(pixel.g - tint.g) + absf(pixel.b - tint.b) < 0.1:
					counts[rarity] += 1
	for rarity in palette.size():
		check(counts[rarity] >= 35, "%s outline renders in reduced-effects mode (%d matching pixels)" % [palette[rarity][0], counts[rarity]])

func confirm_absorption(screen: Control) -> Button:
	return screen.imprint_convert if screen.imprint_panel.is_visible_in_tree() else null

func _tutorial_migration() -> void:
	var player := Run.Profile.new("")
	var facts := {"safe": true, "absorb_drag_v2": true}
	var model := Tutorial.new(player, false)
	check(model.next_lesson(facts).id == Tutorial.ABSORPTION_LESSON, "New players receive the practical lesson once eligible")
	model.resolve("absorb", false)
	model.resolve("absorb_mode", false)
	check(model.next_lesson(facts).id == Tutorial.ABSORPTION_LESSON, "Completion of both obsolete steps does not skip the new lesson")
	player.tutorial = {"completed": ["welcome"], "skipped": Tutorial.ids().filter(func(id): return id not in ["welcome", Tutorial.ABSORPTION_LESSON]), "encountered": []}
	check(model.next_lesson(facts).is_empty(), "Legacy Skip All is respected")
	model.replay()
	check(model.next_lesson(facts).id == Tutorial.ABSORPTION_LESSON, "Replay makes the practical lesson available again")
	model.skip_all()
	check(model.next_lesson(facts).is_empty(), "Current Skip All suppresses the practical lesson")

func _run() -> void:
	_tutorial_migration()
	Visuals.battle_speed = 1
	root.size = Vector2i(1280, 720)
	var player := Run.Profile.new("")
	var run := Run.new(player, "", false)
	check(run.start_campaign("whispering_forest", "Normal"), "Starting chapter is available")
	for slot in 5:
		var kind: String = ["Knight", "Archer", "Mage", "Tank", "Healer"][slot]
		var rarity: String = ["N", "R", "SR", "SSR", "UR"][slot]
		var id: int = Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == kind and hero.rarity == rarity)
		run.army[slot] = Run.new_recruit(id)
		run.army[slot].deployment = [[0.42, 0.81], [0.81, 0.20], [0.96, 0.67], [0.59, 0.44], [0.09, 0.19]][slot]
		run.army[slot].locked = slot >= 2
	var target := run.unit_key(0)
	var donor := run.unit_key(1)
	var protected := run.unit_key(2)
	var screen := Scene.instantiate()
	screen.run = run
	screen.profile = player
	root.add_child(screen)
	await process_frame
	check(screen.guide.target == screen.absorb_button and screen.guide.skip_button.visible, "A valid pair highlights absorption with Skip as the only lesson control")
	screen.tutorial.skip_all()
	screen.refresh()
	var transform: Transform2D = screen.field.get_global_transform_with_canvas()
	var origin := run.deployment_position(0)
	await press(transform * screen.field.ground_point(origin), true, false)
	await move(transform * screen.field.ground_point((origin + Vector2(3, 2))), false)
	await press(transform * screen.field.ground_point((origin + Vector2(3, 2))), false, false)
	check(screen.selected == 0 and screen.hero_panel.visible and not screen.machine.visible and not screen.character_stats.visible, "Short mouse motion remains a tap and opens the sidebar")
	check(run.deployment_position(0).is_equal_approx(origin), "Tap leaves deployment intact")
	check(screen.inspection_cards.size() == 5 and screen.inspection_cards[4].title.text.contains("Locked")
		and screen.inspection_absorb_button.visible, "Inspection includes five vertical Imprint cards")
	screen._toggle_character_stats()
	check(screen.character_stats.visible and screen.detail.text.contains("Attack"), "Info reveals detailed stats")
	await click(screen.return_button)
	check(screen.machine.visible and not screen.hero_panel.visible, "Returning restores the slot machine")
	var deployed := Vector2(153.25, 592.75)
	await press(transform * screen.field.ground_point(origin), true, false)
	await move(transform * screen.field.ground_point(deployed), false)
	await press(transform * screen.field.ground_point(deployed), false, false)
	check(run.deployment_position(0).is_equal_approx(deployed) and screen.selected == -1, "Mouse drag places a character without selecting or snapping")
	var outside := Vector2(610, 329)
	await press(transform * screen.field.ground_point(deployed), true, false)
	await move(transform * screen.field.ground_point(outside), false)
	var clamped := outside.clamp(Run.DEPLOYMENT.position, Run.DEPLOYMENT.end)
	check(screen.field.drag_point.is_equal_approx(clamped), "Mouse preview stays on friendly ground")
	await press(transform * screen.field.ground_point(outside), false, false)
	check(run.deployment_position(0).is_equal_approx(clamped), "Mouse release outside saves the clamped position")
	var touch_place := Vector2(212.5, 595.0)
	await press(transform * screen.field.ground_point(clamped), true, true)
	await move(transform * screen.field.ground_point(touch_place), true)
	await press(transform * screen.field.ground_point(touch_place), false, true)
	check(run.deployment_position(0).is_equal_approx(touch_place), "Touch reaches the expanded bottom edge")
	var below := Vector2(235.0, Run.DEPLOYMENT.end.y + 24)
	await press(transform * screen.field.ground_point(touch_place), true, true)
	await move(transform * screen.field.ground_point(below), true)
	await press(transform * screen.field.ground_point(below), false, true)
	touch_place = below.clamp(Run.DEPLOYMENT.position, Run.DEPLOYMENT.end)
	check(run.deployment_position(0).is_equal_approx(touch_place), "Touch release outside saves the clamped position")
	await press(transform * screen.field.ground_point(touch_place), true, true)
	await move(transform * screen.field.ground_point(outside), true)
	var canceled := InputEventScreenTouch.new()
	canceled.canceled = true
	await send(canceled, transform * screen.field.ground_point(outside))
	check(run.deployment_position(0).is_equal_approx(touch_place) and not screen.field.dragging, "Canceled touch restores its starting position")
	var legacy := run.snapshot()
	for member in legacy.army:
		member.erase("deployment")
	var path := "user://phase_6_7_%s.json" % run.run_id
	check(Run.Store.write(path, legacy), "Wrote the legacy checkpoint fixture")
	var migrated := Run.new(player, path, false)
	check(migrated.resumed_checkpoint and migrated.unit_key(0) == target and migrated.deployment_position(0).is_equal_approx(Run.default_deployment(0)), "Continue migrates a fixed legacy formation by character ID")
	var old_path := path + ".v7"
	var old := run.snapshot()
	old.version = 7
	old.army[0].deployment = [0.35, 0.80]
	check(Run.Store.write(old_path, old), "Wrote Phase 6.7 normalized coordinates")
	var migrated_v7 := Run.new(player, old_path, false)
	var old_point := Run.DEPLOYMENT.position + Vector2(0.35 * Run.DEPLOYMENT.size.x, 0.80 * Run.LEGACY_DEPLOYMENT_HEIGHT)
	check(migrated_v7.resumed_checkpoint and migrated_v7.deployment_position(0).is_equal_approx(old_point), "Expanded bounds migrate Phase 6.7 placements without shifting their world positions")
	check(not run.deploy(target, Vector2(INF, 150)) and not run.deploy("missing", touch_place), "Invalid coordinates and missing IDs are rejected")
	run.save_path = path
	check(run.save(), "Saved free deployment")
	await click(screen.speed_button)
	check(screen.speed == 2 and screen.speed_button.text == "Speed ×2", "Speed can change in preparation")
	Visuals.battle_speed = 1
	Visuals.restore()
	check(Visuals.battle_speed == 2, "Speed preference survives settings reload")
	await click(screen.pause_button)
	check(screen.paused and not screen.spin_button.disabled and screen.pause_button.text == "Resume", "Preparation pause leaves gameplay controls usable")
	await click(screen.wave_button)
	var combat: Battle = screen.battle
	check(combat != null and screen.paused and combat.elapsed == 0.0, "Battle starts paused at the selected speed")
	check(combat.units[0].position.is_equal_approx(touch_place), "Combat uses the deployed coordinates")
	screen.set_process(false)
	screen._process(0.1)
	check(combat.elapsed == 0.0, "Paused combat has no simulation steps")
	await click(screen.pause_button)
	screen._process(0.15)
	check(not screen.paused and is_equal_approx(combat.elapsed, 0.2), "Resuming immediately uses the prepared ×2 speed")
	var outcomes := []
	var checkpoint := run.snapshot().duplicate(true)
	for speed in [1, 2, 3]:
		var trial_run := Run.new(Run.Profile.new(""), "", false)
		trial_run._restore_snapshot(checkpoint)
		var trial := Battle.new(trial_run)
		screen.run = trial_run
		screen.field.run = trial_run
		screen.speed = speed
		check(is_equal_approx(screen._combat_delta(0.12), 0.08 * speed), "Combat clock uses the corrected speed")
		screen.battle = trial
		screen.field.battle = trial
		screen.accumulator = 0.0
		while not trial.finished:
			screen._process(1.0 / 60.0)
		outcomes.append([trial.elapsed, trial.victory, trial.kills, trial.survivors(), trial.rng.state])
	check(outcomes[0] == outcomes[1] and outcomes[1] == outcomes[2], "The same encounter yields identical combat outcomes at ×1, ×2 and ×3")
	screen.run = run
	screen.field.run = run
	screen.battle = null
	screen.field.battle = null
	run.preparation_locked = false
	screen.speed = 2
	screen.set_process(true)
	screen.status("Drag characters to deploy them.")
	check(run.complete_battle(false, {}, 1, 2, run.battle_id) and run.lives == 2, "Loss revives heroes and consumes one life")
	check(run.deployment_position(0).is_equal_approx(touch_place), "Revival preserves the starting deployment")
	check(run.begin_battle() and run.complete_battle(true, {0: 1.0}, 2, 4, run.battle_id) and run.wave == 2, "Victory advances the wave")
	var resumed := Run.new(player, path, false)
	check(resumed.resumed_checkpoint and resumed.unit_key(0) == target and resumed.deployment_position(0).is_equal_approx(touch_place), "Continue restores exact free deployment after victory")
	screen.tutorial.event("battle")
	screen.tutorial.replay()
	for id in Tutorial.ids():
		if id != Tutorial.ABSORPTION_LESSON:
			screen.tutorial.resolve(id, true)
	Visuals.reduced = true
	run.grid = ["Knight", "Knight", "Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Mage"]
	screen.refresh()
	check(run.deploy(donor, touch_place + Vector2(85.0, -8.0)), "Position the tutorial donor near its intended target")
	run.army[0].locked = true
	screen.refresh()
	var prep_source: Vector2 = transform * screen.field.ground_point(touch_place)
	await press(prep_source, true, false)
	await move(prep_source + Vector2(35, -18), false)
	await capture("phase-6-8-preparation.png")
	await press(prep_source, false, false)
	await click(screen.absorb_button)
	check(screen.absorption_mode and screen.absorb_button.button_pressed and screen.absorb_button.get_theme_constant("icon_max_width") == 82 and screen.absorb_halo.visible
		and screen.absorb_indicator.visible and screen.absorb_instruction.is_visible_in_tree(), "Active absorption icon is larger and has a visible caption")
	check(screen.guide.absorption_pair.x >= 0 and screen.guide.absorption_pair.y >= 0 and screen.guide.current.id == Tutorial.ABSORPTION_LESSON, "Mode activation shows a valid drag demonstration")
	var phase: float = screen.absorb_clock
	screen._process(0.1)
	check(not is_equal_approx(phase, screen.absorb_clock), "Active portal rotates")
	var donor_point := run.deployment_position(1)
	var protected_point := run.deployment_position(2)
	await press(transform * screen.field.ground_point(protected_point), true, false)
	await move(transform * screen.field.ground_point(touch_place), false)
	check(screen.field.drop_preview.is_empty(), "Protected character never produces an absorption preview")
	await press(transform * screen.field.ground_point(touch_place), false, false)
	check(run.slot_for(protected) == 2, "Protected character survives a direct drop")
	var original: Vector2 = transform * screen.field.ground_point(donor_point)
	var invalid: Vector2 = transform * screen.field.ground_point(Vector2(520, 400))
	for attempt in 2:
		await press(original, true, true)
		await move(invalid, true)
		var moving: Array = screen.field.preparation_units().filter(func(unit): return unit.slot == 1)
		check(moving.size() == 1 and not moving[0].position.is_equal_approx(donor_point), "Only the moving source is rendered during a drag")
		await press(invalid, false, true)
		var restored: Array = screen.field.preparation_units().filter(func(unit): return unit.slot == 1)
		check(restored.size() == 1 and restored[0].position.is_equal_approx(donor_point) and not screen.field.dragging, "Invalid drop restores exactly one source")
	check(not screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "Invalid releases never complete the lesson")
	await press(original, true, false)
	await move(transform * screen.field.ground_point(touch_place), false)
	var xp := run.absorb_value(1, 0)
	check(xp > 0 and screen.field.drop_preview.get("gain") == xp, "Drag onto another character shows correct XP")
	check(screen.imprint_panel.visible and screen.imprint_convert.disabled and screen.character_name.text.begins_with("Knight"), "Hover previews the recipient and source inline")
	await capture("phase-6-8-absorption.png")
	await press(transform * screen.field.ground_point(touch_place), false, false)
	check(run.slot_for(donor) == 1 and not screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "Release opens review with the source intact")
	var confirm := confirm_absorption(screen)
	check(confirm != null and screen.overlay == null and confirm.text.ends_with("+%d XP" % xp), "Valid guided drop shows inline conversion and exact XP")
	if confirm != null:
		await click(confirm)
	check(run.slot_for(donor) == -1 and run.army[0].xp == xp and run.unit_key(0) == target, "Confirmation consumes only the source and transfers XP")
	check(screen.absorption_mode, "Absorption mode stays active for another drag")
	check(screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON) and screen.guide.current.get("feedback", false) and screen.guide.title.text.contains(str(xp)), "Confirmation teaches the earned XP and how to exit")
	var survivors: Array = screen.field.preparation_units()
	check(survivors.size() == 4 and survivors.any(func(unit): return unit.slot == 0 and unit.position.is_equal_approx(touch_place))
		and not survivors.any(func(unit): return unit.slot == 1), "Target remains at its saved position with the source and drag preview removed")
	check(not screen.has_method("_begin_automatic") and not screen.has_method("_advance_automatic"), "Bulk absorption UI paths are removed")
	await click(screen.absorb_button)
	check(not screen.absorption_mode and not screen.absorb_instruction.is_visible_in_tree(), "Toggle restores normal interaction")
	await click(screen.return_button)
	await click(screen.shop_button)
	check(is_instance_valid(screen.overlay) and screen.machine.is_visible_in_tree() and screen.overlay.get_node("BattlefieldShop").get_rect().get_center().is_equal_approx(screen.DESIGN * 0.5), "Centered shop keeps the reels visible behind it")
	check(is_instance_valid(screen.overlay) and screen.overlay.find_child("RelicOffer0", true, false) != null and screen.relic_shop_panel.relic_buttons.size() == 8, "Shop offers and all relic sockets remain accessible")
	screen._close()
	run.shop.state.slots[0] = {"id": "war_drum", "level": 1}
	screen.refresh()
	var shop_bar: RefCounted = screen.relic_shop_panel
	await click(shop_bar.relic_buttons[0], true)
	check(screen.context_tooltip.visible and screen.context_tooltip.heading.text.contains("War Drum"), "Touch opens a floating relic tooltip")
	await click(shop_bar.relic_buttons[0], true)
	check(not screen.context_tooltip.visible, "Second touch dismisses the floating tooltip")
	var extra := Run.new_recruit(run.army[0].id)
	run.army[1] = extra
	screen.refresh()
	var overlap := run.deployment_position(0)
	check(run.deploy(extra.uid, overlap), "Multiple characters can share the same deployment point")
	screen.refresh()
	var overlap_screen: Vector2 = transform * screen.field.ground_point(overlap)
	await press(overlap_screen, true, true)
	await press(overlap_screen, false, true)
	var first_selection: int = screen.selected
	await press(overlap_screen, true, true)
	await press(overlap_screen, false, true)
	check(first_selection >= 0 and screen.selected >= 0 and screen.selected != first_selection, "Repeated touch taps cycle between overlapping characters")
	var second_source := Vector2(145.0, 320.0)
	check(run.deploy(extra.uid, second_source), "Repositioned the second source before another absorption")
	screen.refresh()
	await click(screen.absorb_button, true)
	await press(transform * screen.field.ground_point(second_source), true, true)
	await move(transform * screen.field.ground_point(touch_place), true)
	var canceled_absorption := InputEventScreenTouch.new()
	canceled_absorption.canceled = true
	await send(canceled_absorption, transform * screen.field.ground_point(touch_place))
	check(not screen.field.dragging and run.slot_for(extra.uid) == 1, "Interrupted absorption restores the source")
	await press(transform * screen.field.ground_point(second_source), true, true)
	await move(transform * screen.field.ground_point(touch_place), true)
	await press(transform * screen.field.ground_point(touch_place), false, true)
	confirm = confirm_absorption(screen)
	check(confirm != null, "Valid second drop opens confirmation")
	if confirm != null:
		await click(confirm, true)
	check(run.slot_for(extra.uid) == -1 and run.slot_for(target) == 0 and screen.field.preparation_units().size() == 4
		and run.deployment_position(0).is_equal_approx(touch_place), "A second successful drag on touch leaves only the correct survivors")
	await click(screen.absorb_button)
	check(screen.core_panel.sockets.size() == 8, "All eight Rune Core sockets remain accessible")
	run.cores.state.offer = ["blood", "cascade", "corner"]
	run.cores.state.milestone = 5
	screen.core_panel.show_offer()
	check(is_instance_valid(screen.overlay) and screen.overlay.find_child("Offerblood", true, false) != null, "Rune Core rewards use selectable illustrated cards")
	screen._close()
	for prefix in [path, old_path]:
		for suffix in ["", ".bak", ".recovery"]:
			DirAccess.remove_absolute(prefix + suffix)
	print("Phase 6.8 interactions: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
