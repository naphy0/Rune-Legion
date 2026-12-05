extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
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
