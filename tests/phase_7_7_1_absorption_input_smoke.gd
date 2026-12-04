extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Tutorial := preload("res://game/progression/tutorial.gd")

var failed := false
var use_touch := false

func _initialize() -> void:
	call_deferred("_verify")

func check(condition: bool, message: String) -> bool:
	if not condition:
		failed = true
		printerr("FAIL: " + message)
	return condition

func _verify() -> void:
	if not check(DisplayServer.get_name() != "headless", "This smoke test requires a rendered window"):
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	await scenario(true, true)
	use_touch = true
	await scenario(true, false)
	use_touch = false
	await scenario(false, false)
	print("Phase 7.7.1 rendered absorption: ", "FAIL" if failed else "PASS")
	quit(int(failed))

func scenario(guided: bool, inherit_skill: bool) -> void:
	var profile := Run.Profile.new("")
	var run := Run.new(profile, "", false)
	check(run.start_campaign(Run.Campaign.CHAPTERS[0], "Easy", true), "Tutorial-opening Knight and Archer deploy")
	if not guided:
		run.army[1].id = run.pools["Archer:UR"][0]
		run.army[1].imprints = ["buildup", "volley", "pierce", "transfer", "execution"]
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	await process_frame
	for lesson: String in Tutorial.ids():
		if not guided or lesson != Tutorial.ABSORPTION_LESSON:
			screen.tutorial.resolve(lesson, true)
	screen._resume_campaign()
	await RenderingServer.frame_post_draw
	var donor := run.unit_key(0)
	var recipient := run.unit_key(1)
	await click(screen.absorb_button)
	var ready: bool = screen.absorption_mode and (not guided or screen.guide.absorption_pair == Vector2i(0, 1))
	if check(ready, "Absorption mode highlights the Knight donor and Archer target"):
		var before := run.army.duplicate(true)
		await drag_knight(screen)
		var opened: bool = screen.absorb_target == recipient and screen.source_key == donor and screen.imprint_panel.is_visible_in_tree()
		if check(opened, "Pointer drag opens the Knight's native imprint preview"):
			var dropped: Dictionary = screen.field.preparation_units().back()
			check(dropped.slot == 0 and Vector2(dropped.position).is_equal_approx(run.deployment_position(1))
				and not screen.field.interactive, "Donor stays at the drop point while input is locked")
			if not guided:
				check(screen.imprint_transfer_buttons.all(func(item): return item.visible), "All five full-slot replacements are listed")
				screen.imprint_effect.text = ("A long wrapped native skill effect for the scrolling preview. ").repeat(22)
				await process_frame
				await process_frame
				var scrollbar: VScrollBar = screen.imprint_scroll.get_v_scroll_bar()
				check(scrollbar.max_value > scrollbar.page, "Long native descriptions scroll")
				check(screen.imprint_panel.get_global_rect().encloses(screen.imprint_cancel.get_global_rect())
					and screen.imprint_panel.get_global_rect().encloses(screen.imprint_convert.get_global_rect()),
					"Conversion and Cancel stay inside the panel while the description scrolls")
			await click(screen.imprint_cancel)
			check(screen.absorb_target.is_empty() and run.army == before, "Cancel keeps both deployed heroes")
			check(screen.field.absorption_drop_slot == -1 and screen.field.interactive,
				"Cancel restores the donor's normal placement and field input")
			if guided:
				check(not screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "Cancel leaves the tutorial step open")
			await drag_knight(screen)
			if check(screen.absorb_target == recipient, "The same drag works again after Cancel"):
				var review := run.preview_absorption(recipient, donor)
				var action: Button = screen.imprint_transfer_buttons[0] if inherit_skill else screen.imprint_convert
				await click(action)
				var hero := run.hero_at(run.slot_for(recipient))
				var gain: int = review.gain if inherit_skill else review.conversion_gain
				check(run.slot_for(donor) == -1 and hero.get("level", 0) == 1 + gain,
					"Confirm consumes only the Knight and applies the previewed Absorb LV")
				check(("forge_edge" in hero.get("imprints", [])) == inherit_skill, "Only imprint transfer equips Forge Edge")
				if guided:
					check(screen.tutorial.is_done(Tutorial.ABSORPTION_LESSON), "Confirmation advances the tutorial")
					await click(screen.absorb_button)
					check(not screen.absorption_mode, "The tutorial returns to placement mode")
	screen.queue_free()
	await process_frame

func drag_knight(screen: Control) -> void:
	var field: Control = screen.field
	var to_canvas := field.get_global_transform_with_canvas()
	var from: Vector2 = to_canvas * field.ground_point(screen.run.deployment_position(0))
	var to: Vector2 = to_canvas * field.ground_point(screen.run.deployment_position(1))
	await press(from, true)
	for weight in [0.25, 0.5, 0.75, 1.0]:
		var motion: InputEvent
		if use_touch:
			motion = InputEventScreenDrag.new()
		else:
			motion = InputEventMouseMotion.new()
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		await send(motion, from.lerp(to, weight))
	await press(to, false)

func click(control: Control) -> void:
	var center := control.get_global_transform_with_canvas() * (control.size / 2.0)
	await press(center, true)
	await press(center, false)

func press(point: Vector2, down: bool) -> void:
	if use_touch:
		var touch := InputEventScreenTouch.new()
		touch.pressed = down
		await send(touch, point)
		return
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	await send(event, point)

func send(event: InputEvent, point: Vector2) -> void:
	event.position = root.get_final_transform() * point
	if event is InputEventMouse:
		event.global_position = event.position
	event.window_id = root.get_window_id()
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
