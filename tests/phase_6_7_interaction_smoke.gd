extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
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

func click(control: Control) -> void:
	var center := control.get_global_transform_with_canvas() * (control.size / 2)
	await press(center, true, false)
	await press(center, false, false)

func capture(name: String) -> void:
	var destination := OS.get_environment("RUNE_CAPTURE_DIR")
	if not destination.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(destination.path_join(name)) == OK, "Saved " + name)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var player := Run.Profile.new("")
	var run := Run.new(player, "", false)
	check(run.start_campaign("whispering_forest", "Normal"), "Starting chapter is available")
	for slot in 3:
		var kind: String = ["Knight", "Archer", "Mage"][slot]
		var id: int = Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == kind and hero.rarity == "N")
		run.army[slot] = Run.new_recruit(id)
		run.army[slot].deployment = [0.42 + slot * 0.23, 0.81 - slot * 0.27]
	run.army[2].locked = true
	var target := run.unit_key(0)
	var donor := run.unit_key(1)
	var protected := run.unit_key(2)
	var screen := Scene.instantiate()
	screen.run = run
	screen.profile = player
	root.add_child(screen)
	await process_frame
	screen.tutorial.event("spin")
	screen.tutorial.resolve("welcome", false)
	screen.refresh()
	check(screen.guide.current.get("id") == "select_hero", "Tutorial asks the player to inspect a recruit")
	var transform: Transform2D = screen.field.get_global_transform_with_canvas()
	var origin := run.deployment_position(0)
	await press(transform * screen.field.ground_point(origin), true, false)
	await move(transform * screen.field.ground_point((origin + Vector2(3, 2))), false)
	await press(transform * screen.field.ground_point((origin + Vector2(3, 2))), false, false)
	check(screen.selected == 0 and screen.hero_panel.visible and not screen.machine.visible and screen.detail.text.contains("Attack"), "Short mouse motion remains a tap and opens the sidebar")
	check(run.deployment_position(0).is_equal_approx(origin) and screen.guide.current.get("id") == "formation", "Tap leaves deployment intact and advances guidance")
	await click(screen.return_button)
	check(screen.machine.visible and not screen.hero_panel.visible, "Returning restores the slot machine")
	var deployed := Vector2(153.25, 333.75)
	await press(transform * screen.field.ground_point(origin), true, false)
	await move(transform * screen.field.ground_point(deployed), false)
	await press(transform * screen.field.ground_point(deployed), false, false)
	check(run.deployment_position(0).is_equal_approx(deployed) and screen.selected == -1, "Mouse drag places a character without selecting or snapping")
	check(player.tutorial.completed.has("formation") and screen.guide.current.get("id") == "battle", "Deployment advances tutorial to battle")
	var outside := Vector2(610, 329)
	await press(transform * screen.field.ground_point(deployed), true, false)
	await move(transform * screen.field.ground_point(outside), false)
	await press(transform * screen.field.ground_point(outside), false, false)
	check(run.deployment_position(0).is_equal_approx(deployed), "Enemy territory rejects a drop")
	var touch_place := Vector2(202.5, 412.25)
	await press(transform * screen.field.ground_point(deployed), true, true)
	await move(transform * screen.field.ground_point(touch_place), true)
	await press(transform * screen.field.ground_point(touch_place), false, true)
	check(run.deployment_position(0).is_equal_approx(touch_place), "Touch drags without duplicate mouse actions")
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
	check(not run.deploy(target, Vector2(INF, 150)) and not run.deploy("missing", touch_place), "Invalid coordinates and missing IDs are rejected")
	run.save_path = path
	check(run.save() and run.begin_battle(), "Saved free deployment and started battle")
	var combat := Battle.new(run)
	check(combat.units[0].position.is_equal_approx(touch_place), "Combat uses the deployed coordinates")
	check(run.complete_battle(false, {}, 1, 2, run.battle_id) and run.lives == 2, "Loss revives heroes and consumes one life")
	check(run.deployment_position(0).is_equal_approx(touch_place), "Revival preserves the starting deployment")
	check(run.begin_battle() and run.complete_battle(true, {0: 1.0}, 2, 4, run.battle_id) and run.wave == 2, "Victory advances the wave")
	var resumed := Run.new(player, path, false)
	check(resumed.resumed_checkpoint and resumed.unit_key(0) == target and resumed.deployment_position(0).is_equal_approx(touch_place), "Continue restores exact free deployment after victory")
	screen.tutorial.event("battle")
	screen.tutorial.skip_all()
	run.grid = ["Knight", "Knight", "Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Mage"]
	screen.refresh()
	await capture("phase-6-7-preparation.png")
	await click(screen.absorb_button)
	check(screen.absorption_mode and screen.absorb_button.button_pressed, "Absorption icon visibly toggles mode")
	var donor_point := run.deployment_position(1)
	var protected_point := run.deployment_position(2)
	await press(transform * screen.field.ground_point(protected_point), true, false)
	await move(transform * screen.field.ground_point(touch_place), false)
	check(screen.field.drop_preview.is_empty(), "Protected character never produces an absorption preview")
	await press(transform * screen.field.ground_point(touch_place), false, false)
	check(run.slot_for(protected) == 2, "Protected character survives a direct drop")
	await press(transform * screen.field.ground_point(donor_point), true, false)
	await move(transform * screen.field.ground_point(touch_place), false)
	var xp := run.absorb_value(1, 0)
	check(xp > 0 and screen.field.drop_preview.get("gain") == xp, "Drag onto another character shows correct XP")
	await capture("phase-6-7-absorption.png")
	await press(transform * screen.field.ground_point(touch_place), false, false)
	check(run.slot_for(donor) == -1 and run.army[0].xp == xp and run.unit_key(0) == target, "Release consumes only the source and transfers XP")
	check(screen.absorption_mode, "Absorption mode stays active for another drag")
	await click(screen.absorb_button)
	check(not screen.absorption_mode and not screen.hold_button.visible, "Toggle restores normal interaction")
	await click(screen.return_button)
	await click(screen.shop_button)
	check(is_instance_valid(screen.overlay) and screen.machine.is_visible_in_tree() and screen.overlay.get_node("BattlefieldShop").position.x > 500, "Shop opens in the battlefield while the reels stay visible")
	check(is_instance_valid(screen.overlay) and screen.overlay.find_child("RelicOffer0", true, false) != null and screen.relic_shop_panel.relic_buttons.size() == 8, "Shop offers and all relic sockets remain accessible")
	screen._close()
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
	var second_donor := Run.new_recruit(run.army[0].id)
	run.army[3] = second_donor
	run.army[4] = Run.new_recruit(run.army[0].id)
	screen._pick(0)
	await click(screen.absorb_button)
	check(screen.hold_button.is_visible_in_tree(), "Hold-to-absorb is contextual to the selected recipient")
	var hold_point: Vector2 = screen.hold_button.get_global_transform_with_canvas() * (screen.hold_button.size / 2)
	await press(hold_point, true, true)
	await create_timer(0.53).timeout
	await press(hold_point, false, true)
	check(is_instance_valid(screen.overlay) and run.army_count() == 5, "First hold requests authorization before consuming anyone")
	if is_instance_valid(screen.overlay):
		for item in screen.overlay.find_children("*", "Button", true, false):
			if item.text == "Enable":
				await click(item)
				break
	await press(hold_point, true, true)
	await create_timer(0.82).timeout
	await press(hold_point, false, true)
	var after_hold := run.army_count()
	await create_timer(0.38).timeout
	check(after_hold < 5 and run.army_count() == after_hold and not screen.continuous, "Touch hold consumes eligible allies and stops immediately on release")
	check(run.slot_for(protected) >= 0, "Automatic absorption also respects protection")
	if screen.absorption_mode:
		await click(screen.absorb_button)
	check(screen.core_panel.sockets.size() == 8, "All eight Rune Core sockets remain accessible")
	run.cores.state.offer = ["blood", "cascade", "corner"]
	run.cores.state.milestone = 5
	screen.core_panel.show_offer()
	check(is_instance_valid(screen.overlay) and screen.overlay.find_child("Offerblood", true, false) != null, "Rune Core rewards use selectable illustrated cards")
	screen._close()
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
	print("Phase 6.7 interactions: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
