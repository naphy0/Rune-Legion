extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Settings := preload("res://game/components/visual_settings.gd")
const Tutorial := preload("res://game/progression/tutorial.gd")

var failed := false
var use_touch := false
var captures := OS.get_environment("RUNE_HOTFIX_SCREENSHOTS")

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
	var data_root := OS.get_environment("XDG_DATA_HOME")
	if not check(not data_root.is_empty() and ProjectSettings.globalize_path("user://").begins_with(data_root + "/"),
			"Use disposable Godot user data"):
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	await scenario(true, true)
	use_touch = true
	await scenario(true, false)
	use_touch = false
	await scenario(false, false)
	await layout_scenarios()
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
	if not check(screen.has_method("_resume_campaign"), "Campaign screen script loads"):
		screen.free()
		return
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
	var dark_reference := Vector2i(100, 25)
	var field_reference := Vector2i(1030, 424)
	var off: Image
	if not guided:
		off = await _capture("absorption-off")
		check(not screen.absorb_vortex.is_processing() and not screen.absorption_shade.visible,
			"OFF stops the frame and shader clocks and clears the dimming")
		var still: float = screen.absorb_vortex.elapsed
		var angle: Variant = screen.absorb_vortex.material.get_shader_parameter("angle")
		await create_timer(0.22).timeout
		check(screen.absorb_vortex.elapsed == still and screen.absorb_vortex.material.get_shader_parameter("angle") == angle,
			"The inactive vortex remains stationary")
	await click(screen.absorb_button)
	if not guided:
		var on := await _capture("absorption-on")
		check(screen.absorption_shade.visible and screen.shop_button.disabled and screen.research_button.disabled,
			"ON dims the UI and disables unrelated modal actions")
		check(on.get_pixelv(dark_reference).get_luminance() < off.get_pixelv(dark_reference).get_luminance() * 0.85,
			"Rendered exterior chrome gets darker")
		check(on.get_pixelv(field_reference).is_equal_approx(off.get_pixelv(field_reference)),
			"Rendered battlefield background stays fully illuminated")
		var frame: int = screen.absorb_vortex.index
		var angle: Variant = screen.absorb_vortex.material.get_shader_parameter("angle")
		await create_timer(0.24).timeout
		check(screen.absorb_vortex.index != frame and screen.absorb_vortex.material.get_shader_parameter("angle") != angle,
			"ON advances the vortex frames and turns the inner shader")
		var prior := Settings.reduced
		Settings.reduced = true
		var still: float = screen.absorb_vortex.elapsed
		await create_timer(0.19).timeout
		check(screen.absorb_vortex.elapsed == still, "Reduced Effects freezes the active vortex")
		Settings.reduced = prior
	var ready: bool = screen.absorption_mode and (not guided or screen.guide.absorption_pair == Vector2i(0, 1))
	if check(ready, "Absorption mode highlights the Knight donor and Archer target"):
		var before := run.army.duplicate(true)
		await drag_knight(screen)
		var opened: bool = screen.absorb_target == recipient and screen.source_key == donor and screen.imprint_panel.is_visible_in_tree()
		if check(opened, "Pointer drag opens the Knight's native imprint preview"):
			var screen_bounds: Rect2 = screen.imprint_panel.get_global_rect()
			check(not screen_bounds.intersects(screen.absorb_banner.get_global_rect())
				and not screen_bounds.intersects(screen.wave_indicator.get_global_rect())
				and screen.field.get_global_rect().encloses(screen_bounds), "Preview stays within the field and below the messages")
			if guided and not use_touch:
				check(screen.imprint_panel.size.x == 600, "Standard preview uses the full-width layout")
				await _capture("absorption-preview")
			var dropped: Dictionary = screen.field.preparation_units().back()
			check(dropped.slot == 0 and Vector2(dropped.position).is_equal_approx(run.deployment_position(1))
				and not screen.field.interactive, "Donor stays at the drop point while input is locked")
			if not guided:
				check(screen.imprint_transfer_buttons.all(func(item): return item.visible), "All five full-slot replacements are listed")
				screen.imprint_research.visible = true
				screen.imprint_research.text = "Research +1 LV per absorption · +0 LV on conversion · 0.10 LV carried forward"
				await process_frame
				await process_frame
				await process_frame
				check(screen.imprint_panel.get_global_rect() == screen_bounds,
					"Content changes keep the opened panel anchored")
				await _capture("absorption-replacements")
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
				check(not screen.absorption_mode and not screen.absorption_shade.visible
					and not screen.absorb_vortex.is_processing() and not screen.shop_button.disabled,
					"OFF restores brightness and the shop action after confirm")
	if not guided:
		await click(screen.absorb_button)
		await click(screen.campaign_button)
		check(not screen.battlefield_enabled and not screen.absorption_shade.visible
			and not screen.absorb_vortex.is_processing(), "Leaving for Main Menu removes the dimming and stops the vortex")
	screen.queue_free()
	await process_frame

func layout_scenarios() -> void:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign(Run.Campaign.CHAPTERS[0], "Easy", true)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	await process_frame
	for lesson: String in Tutorial.ids():
		screen.tutorial.resolve(lesson, true)
	screen._resume_campaign()
	var donor := run.unit_key(0)
	var recipient := run.unit_key(1)
	for fixture: Array in [[0.05, 0.20, 0.15], [0.40, 0.60, 0.50], [0.80, 0.98, 0.05]]:
		run.army[0].deployment = [fixture[0], fixture[2]]
		run.army[1].deployment = [fixture[1], fixture[2]]
		screen.manual_absorption = true
		screen.refresh()
		screen._drop_absorption(donor, recipient)
		await process_frame
		var card := Rect2(Vector2(screen.imprint_panel.position), Vector2(screen.imprint_panel.size))
		for slot in [0, 1]:
			var actor: Rect2 = screen._absorption_bounds(screen.field, screen.field.hero_guide_bounds(slot))
			print("V03 layout ", fixture, " slot ", slot, " actor ", actor, " panel ", card)
			check(screen.imprint_panel.visible and not card.intersects(actor), "Layout clears protected actor")
		screen._hover_absorption(recipient, donor)
		await process_frame
		check(screen.absorb_target == recipient and screen.source_key == donor and
			Rect2(screen.imprint_panel.position, screen.imprint_panel.size) == card, "Pointer changes cannot move or retarget open panel")
		root.size = Vector2i(1280, 720)
		await process_frame
		await process_frame
		check(screen.imprint_panel.visible and root.get_visible_rect().encloses(screen.imprint_panel.get_global_rect()),
			"Viewport resize keeps preview in bounds")
		screen._cancel_preview()
		root.size = Vector2i(1600, 900)
		await process_frame

	# Keep the normal deployment and overflow rules in a crowded formation.
	for slot in range(2, run.capacity + 1):
		var extra := Run.new_recruit(run.pools["Knight:N"][0])
		if slot >= run.army.size():
			run.army.append(extra)
		else:
			run.army[slot] = extra
		extra.deployment = [0.20 + slot * 0.09, 0.85]
	screen.refresh()
	screen._drop_absorption(donor, recipient)
	await process_frame
	check(run.overflow() > 0 and screen.forced_absorption and screen.imprint_panel.visible,
		"Overflow formation preserves the absorption preview")
	await _capture("absorption-overflow")
	screen._cancel_preview()
	# Isolate the pair again for the constrained-area fixture.
	for slot in range(2, run.army.size()):
		run.army[slot] = {}

	# Constrain the drawable area after opening to exercise compact and no-fit recovery.
	screen.field.size = Vector2(500, 270)
	screen.refresh()
	screen._drop_absorption(donor, recipient)
	await process_frame
	print("V03 compact ", screen.imprint_panel.get_global_rect())
	check(screen.imprint_panel.visible and screen.imprint_panel.size.x < 600, "Compact layout used when full panel cannot fit")
	check(screen.imprint_convert.size.x >= screen.imprint_convert.custom_minimum_size.x
		and screen.imprint_panel.get_global_rect().encloses(screen.imprint_convert.get_global_rect()),
		"Compact conversion action fits, including the advertised gain")
	await _capture("absorption-compact")
	var before := run.snapshot().duplicate(true)
	screen.field.size = Vector2(80, 80)
	screen._fit_absorption_preview()
	await process_frame
	await process_frame
	print("V03 no-fit ", screen.status_label.text)
	check(not screen.imprint_panel.visible and screen.absorb_target.is_empty()
		and screen.status_label.text.contains("No clear space") and run.snapshot() == before,
		"No-fit refuses without moving, consuming or awarding anything")
	await _capture("absorption-no-fit")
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

func _capture(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not captures.is_empty():
		image.save_png(captures.path_join(name + ".png"))
	return image
