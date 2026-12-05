extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Tutorial := preload("res://game/progression/tutorial.gd")
const LESSON := Tutorial.WATCHTOWER_LESSON
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _campaign(profile: Run.Profile) -> Control:
	var run := Run.new(profile, "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.army.fill({})
	run.army[0] = Run.new_recruit(run.pools["Knight:N"][0])
	run.army[0].deployment = [0.24, 0.76]
	run.shop.state.slots[0] = {"id": "wooden_watchtower", "level": 1}
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen._resume_campaign()
	return screen

func _run() -> void:
	var restarting := "--restart" in OS.get_cmdline_user_args()
	for use_touch in [false, true]:
		var profile := Run.Profile.new("user://watchtower-lesson-%s.dat" % str(use_touch))
		if not restarting:
			check(profile.save_tutorial({
				"completed": Tutorial.ids().filter(func(id): return id != LESSON),
				"skipped": [], "encountered": [], "skip_all": false
			}), "Store an existing tutorial record")
		var screen := _campaign(profile)
		await process_frame
		check(screen.guide.current.get("id") != LESSON, "Defer when only a Knight is deployed")
		var archer := Run.new_recruit(screen.run.pools["Archer:N"][0])
		archer.deployment = [0.66, 0.78]
		if use_touch:
			archer.promotions = [1, 1]
		screen.run.army[1] = archer
		screen.refresh()
		if restarting:
			var record: String = "skipped" if use_touch else "completed"
			check(LESSON in profile.tutorial[record] and "summon" in profile.tutorial.completed,
				"Restart preserves Watchtower resolution and prior tutorial records")
			check(screen.guide.current.get("id") != LESSON, "A new campaign does not repeat the lesson")
			check(screen.tutorial.replay(), "Replay Tutorial resets the progress through the existing API")
			screen.refresh()
			check(screen.guide.current.get("id") == LESSON, "Replay re-enables the Watchtower lesson")
			for id in Tutorial.ids():
				if id != LESSON:
					screen.tutorial.resolve(id, true)
			screen.refresh()
		check(screen.guide.current.get("id") == LESSON and screen.guide.watchtower_archer == 1,
			"The lesson activates for a deployed Archer and highlights two targets")
		check(screen.guide._watchtower_holes().size() == 2, "The Archer and cabin have separate cutouts")
		if use_touch and not restarting:
			screen.guide.skip_button.pressed.emit()
			check(LESSON in profile.tutorial.skipped and "summon" in profile.tutorial.completed,
				"Skip persists only this lesson and preserves earlier progress")
		else:
			await _drag(screen, 0, use_touch)
			check(screen.run.watchtower_slot() < 0 and not screen.tutorial.is_done(LESSON),
				"An unsuccessful Knight drop does not finish the lesson")
			var bounds: Rect2 = screen.field.watchtower_drop_bounds()
			var cabin: Rect2 = screen.field.watchtower_cabin_bounds()
			check(bounds.get_center().is_equal_approx(cabin.get_center()) and bounds.size.is_equal_approx(cabin.size * 1.5),
				"The hidden drop region is centered and 50 percent larger")
			await _drag(screen, 1, use_touch, bounds.end + Vector2(8, 8))
			check(screen.run.watchtower_slot() == -1, "Dragging outside the hitbox never mounts")
			for fraction in [Vector2(0.05, 0.05), Vector2(0.95, 0.05), Vector2(0.05, 0.95), Vector2(0.95, 0.95)]:
				await _drag(screen, 1, use_touch, bounds.position + bounds.size * fraction)
				check(screen.run.watchtower_slot() == 1 and LESSON in profile.tutorial.completed,
					"A cabin corner mounts the Archer and completes the lesson")
				var field: Control = screen.field
				var from: Vector2 = field._tower_platform() - Vector2(0, 28)
				var to: Vector2 = field.ground_point(screen.run.deployment_position(1))
				await _drag_between(field, from, to, use_touch)
				check(screen.run.watchtower_slot() == -1, "The mounted Archer can dismount")
		check(screen.guide.current.get("id") != LESSON, "A resolved lesson closes")
		screen.queue_free()
		await process_frame
	root.get_node("GameAudio").stop_all()
	# Let deferred UI cleanup finish before quitting the fixture.
	await create_timer(0.25).timeout
	print("Watchtower tutorial (restart=%s): %d failures" % [restarting, failures])
	quit(failures)

func _drag(screen: Control, slot: int, use_touch: bool, destination := Vector2.INF) -> void:
	var field: Control = screen.field
	var from: Vector2 = field.ground_point(screen.run.deployment_position(slot))
	var to: Vector2 = destination if destination.is_finite() else field.watchtower_drop_bounds().get_center()
	await _drag_between(field, from, to, use_touch)
	if slot == 0:
		check(not field.tower_hover, "An ineligible drop leaves no preview")

func _drag_between(field: Control, from: Vector2, to: Vector2, use_touch: bool) -> void:
	var to_canvas := field.get_global_transform_with_canvas()
	await _pointer(to_canvas * from, use_touch, true)
	var motion: InputEvent
	if use_touch:
		motion = InputEventScreenDrag.new()
	else:
		motion = InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	await _send(motion, to_canvas * to)
	if field.tower_hover:
		var preview: Dictionary = field.preparation_units().back()
		var copies: Array = field.preparation_units().filter(func(unit): return unit.slot == preview.slot)
		check(copies.size() == 1 and preview.visual_tower_preview and preview.position == Run.FIXED_STRUCTURES.wooden_watchtower,
			"Hover only shows the small Archer in the cabin")
		var captures := OS.get_environment("RUNE_WATCHTOWER_PREVIEW")
		if not captures.is_empty() and not FileAccess.file_exists(captures):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(captures)
	await _pointer(to_canvas * to, use_touch, false)

func _pointer(point: Vector2, touch: bool, pressed: bool) -> void:
	if touch:
		var event := InputEventScreenTouch.new()
		event.pressed = pressed
		await _send(event, point)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		await _send(event, point)

func _send(event: InputEvent, point: Vector2) -> void:
	event.position = root.get_final_transform() * point
	if event is InputEventMouse:
		event.global_position = event.position
	event.window_id = root.get_window_id()
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
