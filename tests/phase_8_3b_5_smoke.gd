extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Access := preload("res://game/developer/access.gd")
const JOKERS := [Run.Cores.WILD, Run.Cores.WILD, Run.Cores.WILD, "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func _run() -> void:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.wave = run.wave_limit()
	run._spin_transaction(JOKERS, -1)
	run.army[0].absorb_lv = 12
	for slot in range(1, 5):
		run.army[slot] = Run.new_recruit(run.pools["Knight:N"][0])
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	for id: String in screen.Tutorial.ids():
		screen.tutorial.resolve(id, true)
	screen._resume_campaign()
	await _warning(screen)
	root.size = Vector2i(1920, 1080)
	screen.selected = 1
	screen.refresh()
	screen._toggle_character_stats()
	var absorption: Rect2 = screen.absorb_button.get_global_rect()
	check(absorption.get_center().x > screen.field.get_global_rect().get_center().x
		and not absorption.intersects(screen.character_stats.get_global_rect())
		and not screen.character_stats.get_global_rect().intersects(screen.boss_panel.get_global_rect())
		and not absorption.intersects(screen.summon_panel.get_global_rect()),
		"Upper-right vortex does not overlap details or summons")
	screen._show_summons([{"class": "Knight", "rarity": "N", "basis_points": 10000}])
	await _capture("details-and-absorption")
	var donor := run.unit_key(1)
	var target := run.unit_key(0)
	_drag(screen, 1, 0)
	check(screen.absorb_target == target and screen.source_key == donor and not screen.capacity_notice.visible, "Normal campaign Jester drag opens preview")
	check(not screen.imprint_panel.get_global_rect().intersects(screen.summon_panel.get_global_rect()),
		"Summon results and preview have separate areas")
	await _capture("overflow-preview")
	screen.imprint_cancel.pressed.emit()
	check(run.slot_for(donor) == 1 and screen.forced_absorption and screen.capacity_notice.visible, "Cancel preserves donor and weighted overflow")
	_drag(screen, 1, 0)
	_confirm(screen, target, donor)
	check(screen.growth_dialog, "Normal campaign absorption automatically opens the evolution")
	_press(screen.overlay, "Choose Arcane Showman")
	await process_frame
	check(not screen.capacity_notice.visible and run.occupied_slots() == 5 and not screen.forced_absorption,
		"Resolving overflow removes the warning and absorption requirement")
	await _admin(screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.5 and 8.3B.5.1: %d failures" % failures)
	quit(failures)

func _warning(screen: Control) -> void:
	for resolution in [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1366, 768), Vector2i(1280, 720)]:
		root.size = resolution
		await process_frame
		var banner: Control = screen.capacity_notice
		var transform := banner.get_global_transform_with_canvas()
		var bounds: Rect2 = transform * Rect2(Vector2.ZERO, banner.size)
		check(banner.visible and screen.overflow_label.text.contains("1 slot over capacity") and
			not bounds.intersects(screen.field.get_global_rect()) and bounds.position.y > screen.hud.get_global_rect().position.y and
			Rect2(Vector2.ZERO, screen.size).encloses(bounds), "Compact singular warning at " + str(resolution))
		check(banner.mouse_filter == Control.MOUSE_FILTER_IGNORE and not screen.wave_button.disabled and screen.field.interactive,
			"Warning permits dragging and Fight")
		var directory := OS.get_environment("RUNE_PHASE5_SCREENSHOTS")
		if not directory.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(directory.path_join("overflow-%dx%d.png" % [resolution.x, resolution.y]))

func _capture(name: String) -> void:
	var directory := OS.get_environment("RUNE_PHASE5_SCREENSHOTS")
	if not directory.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory.path_join(name + ".png"))

func _admin(normal: Control) -> void:
	var f12 := InputEventKey.new()
	f12.keycode = KEY_F12
	f12.pressed = true
	root.push_input(f12)
	var admin: Node = normal.get_children().back()
	var screen: Control = admin.get("sandbox")
	if not is_instance_valid(screen) or not Access.isolated(screen.run):
		check(false, "F12 opens isolated Admin session")
		return
	var run: Run = screen.run
	run.start_campaign("whispering_forest", "Easy")
	screen._resume_campaign()
	_summon(admin, Run.Jester.CLASS, 16, 0)
	check(not is_instance_valid(admin.get("sheet")) and screen.growth_dialog, "Admin summon opens the mandatory evolution automatically")
	_press(screen.overlay, "Choose Chaos Harlequin")
	check(run.hero_at(0).subclass == "Chaos Harlequin", "Choose Jester evolution through the shared popup")

	admin.toggle()
	_summon(admin, "Knight", 1, 0)
	_summon(admin, "Knight", 1, 0)
	admin.close()
	screen.absorb_button.pressed.emit()
	var jester_key := run.unit_key(0)
	var donor := run.unit_key(1)
	run.army[1].locked = true
	_drag(screen, 1, 0)
	check(screen.action_notice.body.text.contains("Unlock the source"), "Locked donor explains the block")
	run.army[1].locked = false
	_drag(screen, 1, 0, true)
	check(screen.absorb_target == jester_key, "Dropping on the recipient sprite works above its ground anchor")
	_confirm(screen, jester_key, donor)
	_drag(screen, 2, 0)
	_confirm(screen, jester_key, run.unit_key(2))

	# Every remaining form is tested as a donor to an ordinary recipient.
	for form in [2, 3, 4]:
		admin.toggle()
		_summon(admin, Run.Jester.CLASS, 28 if form in [3, 4] else 16, form)
		_summon(admin, "Knight", 1, 0)
		admin.close()
		var source := 1
		var recipient := 2
		var source_key := run.unit_key(source)
		var recipient_key := run.unit_key(recipient)
		_drag(screen, source, recipient)
		_confirm(screen, recipient_key, source_key)
		for tier in 2:
			if not screen.growth_dialog:
				break
			var promoted: int = screen.selected
			var options := run.promotion_options(promoted)
			if options.is_empty():
				break
			_press(screen.overlay, "Choose " + str(options[0].name))
		check(screen.absorption_mode, "Manual mode survives mandatory evolution after conversion")
		check(run.change_formation("remove", recipient), "Clear recipient for the next developer fixture")

	admin.toggle()
	_summon(admin, Run.Jester.CLASS, 1, 0)
	admin.close()
	var duplicate := run.unit_key(1)
	_drag(screen, 1, 0)
	_confirm(screen, jester_key, duplicate)
	check(run.army_count() == 1 and run.occupied_slots() == 2, "Duplicate Jester transfer frees two slots")
	check(screen.growth_dialog, "Admin absorption automatically opens the evolution")
	if screen.growth_dialog:
		_press(screen.overlay, "Choose Phantom Maestro")

	admin.toggle()
	_summon(admin, "Knight", 1, 0)
	admin.level.value = 12
	_press(admin.sheet, "Apply to selected")
	check(screen.growth_dialog and not is_instance_valid(admin.get("sheet")), "Admin level edit opens the mandatory evolution")
	_press(screen.overlay, "Choose Royal Guardian")
	check(screen.growth_dialog and run.hero_at(1).visual_stage == 1, "Second earned threshold queues immediately")
	_press(screen.overlay, "Choose Divine Guardian")
	check(not screen.growth_dialog and run.hero_at(1).visual_stage == 2 and screen.absorption_mode,
		"Ordinary Admin evolution queue completes and restores manual absorption")
	for button: Button in screen.hero_panel.find_children("*", "Button", true, false):
		check(button.text != "Upgrade", "Inspection has no manual Upgrade button")
	admin.exit_admin()
	await process_frame

func _summon(admin: Node, kind: String, level: int, form: int) -> void:
	admin.kinds.select((Run.CATALOG.classes + [Run.Jester.CLASS]).find(kind))
	admin._fill_forms()
	admin.forms.select(form)
	admin.level.value = level
	_press(admin.sheet, "Summon")

func _press(parent: Control, caption: String) -> void:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == caption:
			button.pressed.emit()
			return
	check(false, "Find " + caption)

func _drag(screen: Control, source: int, target: int, sprite := false) -> void:
	var run: Run = screen.run
	var source_point := Vector2(95, 425)
	var target_point := Vector2(360, 460)
	run.deploy(run.unit_key(source), source_point)
	run.deploy(run.unit_key(target), target_point)
	var field = screen.field
	var from: Vector2 = field.ground_point(source_point)
	var to: Vector2 = field.ground_point(target_point) + (Vector2(0, -49) if sprite else Vector2.ZERO)
	field._begin_pointer(0, from)
	field._move_pointer(to)
	field._release_pointer(to)

func _confirm(screen: Control, target: String, donor: String) -> void:
	var run: Run = screen.run
	var preview := run.preview_absorption(target, donor)
	if preview.is_empty() or screen.absorb_target != target:
		check(false, "Absorption opens an eligible confirmation")
		return
	var expected: int = preview.conversion_level
	screen.imprint_convert.pressed.emit()
	check(run.slot_for(donor) < 0 and run.hero_at(run.slot_for(target)).level == expected,
		"Committed level matches conversion preview")
