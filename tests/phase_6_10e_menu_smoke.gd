extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Campaign := Run.Campaign
const FIRST := "whispering_forest"
const CHECKPOINT := "user://phase_6_10e_menu.json"
const PROFILE := "user://phase_6_10e_profile.json"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_clean()
	root.size = Vector2i(1280, 720)
	var screen := Scene.instantiate()
	screen.profile_path = PROFILE
	screen.campaign_path = CHECKPOINT
	root.add_child(screen)
	await process_frame
	check(button(screen.overlay, "Continue").disabled, "Cold boot without a checkpoint disables Continue")
	check(screen.field.environment == null, "Cold boot leaves the battlefield unloaded")
	check(has_texture(screen.overlay, Art.premium_texture("menu/main_menu.webp")), "Main menu uses the premium background")
	check(has_texture(screen.overlay, Art.premium_texture("branding/rune_legion_logo.png")), "Main menu shares the winged logo")
	await tap(button(screen.overlay, "Help & Tutorials"), false)
	check(button(screen.overlay, "Replay Tutorial") != null, "Mouse opens Help")
	await tap(button(screen.overlay, "Back"), false)
	await tap(button(screen.overlay, "Settings"), true)
	check(button(screen.overlay, "Reset All Progress") != null, "Touch opens Settings")
	await tap(button(screen.overlay, "Back"), true)
	await tap(button(screen.overlay, "Permanent Research"), false)
	check(button(screen.overlay, "Reset research") != null or screen.overlay.find_children("*", "ScrollContainer", true, false).size() > 0, "Research opens from the main menu")
	await tap(button(screen.overlay, "Back"), false)
	await tap(button(screen.overlay, "Campaign"), true)
	check(button(screen.overlay, "Start campaign") != null, "Touch opens Campaign Selection")
	for index in Campaign.CHAPTERS.size():
		var chapter: String = Campaign.CHAPTERS[index]
		var tile: Control = screen.overlay.find_child("Chapter_" + chapter, true, false)
		check(tile != null and has_texture(tile, Art.premium_campaign_art(chapter)), "Chapter artwork matches " + chapter)
		check(label_contains(tile, "%d waves" % Campaign.DATA.chapters[chapter].waves), "Chapter count matches campaign data")
		check(Rect2(Vector2.ZERO, screen.size).encloses(tile.get_global_rect()), "Chapter fits the small landscape layout")
		check(tile.find_children("*", "Button", true, false)[0].disabled == (index > 0), "Opening availability for " + chapter)
	check(button(screen.overlay, "Clear Abyssal Realm on Normal").disabled, "Endless is locked before the clear")
	var modes: OptionButton = screen.overlay.find_children("*", "OptionButton", true, false)[0]
	for index in [1, 2]:
		modes.item_selected.emit(index)
		var tile: Control = screen.overlay.find_child("Chapter_" + FIRST, true, false)
		check(tile.find_children("*", "Button", true, false)[0].disabled and label_contains(tile, Campaign.MODES[index]), "Locked difficulty remains visible")
		modes = screen.overlay.find_children("*", "OptionButton", true, false)[0]

	for chapter: String in Campaign.CHAPTERS:
		screen.profile.campaign_records[Campaign.key(chapter, "Normal")] = {"clears": 1, "highest": Campaign.DATA.chapters[chapter].waves}
	screen._campaign(0)
	check(not button(screen.overlay, "Start Endless").disabled, "Endless unlocks after Abyssal Realm Normal")
	var old_campaign: Control = screen.overlay
	var first: Control = old_campaign.find_child("Chapter_" + FIRST, true, false)
	var start: Button = button(first, "Start campaign")
	start.pressed.emit()
	start.pressed.emit()
	await wait_for_entry(screen)
	check(screen.run.active and screen.run.wave == 1 and screen.run.chapter_id == FIRST, "Campaign start reaches preparation")
	check(screen.field.environment_slot == 0 and not screen.loading_transition and not is_instance_valid(screen.overlay), "Loading completes and installs the first background")

	screen.run.wave = 11
	screen.run.highest = 10
	check(screen.run.save(), "Fixture boundary checkpoint saved")
	screen._main_menu()
	check(not button(screen.overlay, "Continue").disabled and label_contains(screen.overlay, "Wave 11"), "Continue summarizes the live checkpoint")
	await tap(button(screen.overlay, "Campaign"), false)
	await tap(button(screen.overlay.find_child("Chapter_" + FIRST, true, false), "Start campaign"), true)
	check(button(screen.overlay, "Replace and Start") != null, "Starting over still requires confirmation")
	var identity: String = screen.run.run_id
	await tap(button(screen.overlay, "Keep Current Campaign"), false)
	check(screen.run.run_id == identity and screen.field.environment_slot == 1, "Keeping the checkpoint preserves its identity and wave")
	screen.queue_free()
	await process_frame

	screen = Scene.instantiate()
	screen.profile_path = PROFILE
	screen.campaign_path = CHECKPOINT
	root.add_child(screen)
	await process_frame
	check(screen.run.resumed_checkpoint and label_contains(screen.overlay, "Wave 11"), "Cold boot reads the original checkpoint")
	await tap(button(screen.overlay, "Continue"), true)
	await wait_for_entry(screen)
	check(screen.run.run_id == identity and screen.field.environment_slot == 1, "Continue uses the checkpoint and matching art")
	for chapter: String in Campaign.CHAPTERS:
		var progress: ProgressBar = screen._show_loading(chapter, "Normal")
		check(progress.max_value == 1.0 and not progress.show_percentage and has_texture(screen.overlay, Art.premium_campaign_art(chapter, true)),
			"Loading presentation maps " + chapter + " without a fabricated percentage")
	var alternate: ProgressBar = screen._show_loading("endless", "Normal", Art.premium_battlefield_path("endless", 0))
	check(alternate != null and has_texture(screen.overlay, Art.premium_battlefield("endless", 1)), "Endless splash never reloads the pending Astral target")
	var splash: WeakRef = weakref(Art.premium_battlefield("endless", 1))
	screen._main_menu()
	await process_frame
	check(splash.get_ref() == null, "Leaving the transition releases its artwork")
	check(screen.field.environment == null and not screen.loading_transition, "Returning to menu releases the battlefield")
	screen.queue_free()
	await process_frame

	_clean()
	var corrupt := FileAccess.open(CHECKPOINT, FileAccess.WRITE)
	corrupt.store_string("invalid checkpoint")
	corrupt.close()
	screen = Scene.instantiate()
	screen.profile_path = PROFILE
	screen.campaign_path = CHECKPOINT
	root.add_child(screen)
	await process_frame
	check(button(screen.overlay, "Continue").disabled and label_contains(screen.overlay, "could not be read"), "Unreadable checkpoint cannot be continued")
	check(FileAccess.get_file_as_string(CHECKPOINT) == "invalid checkpoint", "Unreadable checkpoint is preserved")
	screen.queue_free()
	await process_frame
	_clean()
	print("Phase 6.10E menus: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func wait_for_entry(screen) -> void:
	var deadline := Time.get_ticks_msec() + 3000
	while screen.loading_transition and Time.get_ticks_msec() < deadline:
		await process_frame

func tap(control: Control, touch: bool) -> void:
	var point := root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size * 0.5))
	for down in [true, false]:
		var event: InputEvent
		if touch:
			event = InputEventScreenTouch.new()
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.global_position = point
		event.position = point
		event.pressed = down
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func button(parent: Node, text: String) -> Button:
	for item: Button in parent.find_children("*", "Button", true, false):
		if item.text == text:
			return item
	return null

func has_texture(parent: Node, texture: Texture2D) -> bool:
	return texture != null and parent.find_children("*", "TextureRect", true, false).any(func(child): return child.texture == texture)

func label_contains(parent: Node, text: String) -> bool:
	return parent.find_children("*", "Label", true, false).any(func(child): return child.text.contains(text))

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _clean() -> void:
	for base in [CHECKPOINT, PROFILE]:
		for suffix in ["", ".bak", ".recovery"]:
			DirAccess.remove_absolute(base + suffix)
