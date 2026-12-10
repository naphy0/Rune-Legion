extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Tutorial := preload("res://game/progression/tutorial.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func open_screen(fixture: String) -> Control:
	var screen := Screen.instantiate()
	screen.profile_path = "user://" + fixture + "-profile.json"
	screen.campaign_path = "user://" + fixture + "-campaign.json"
	root.add_child(screen)
	await process_frame
	return screen

func close_screen(screen: Control) -> void:
	screen.queue_free()
	await process_frame

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func click(button: Button, touch := false) -> void:
	var point := root.get_final_transform() * button.get_global_transform_with_canvas() * (button.size / 2.0)
	for down in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.position = point
			event.pressed = down
			Input.parse_input_event(event)
		else:
			var event := InputEventMouseButton.new()
			event.window_id = root.get_window_id()
			event.position = point
			event.global_position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func starter_pair(screen: Control) -> bool:
	return screen.run.army_count() == 2 and screen.run.hero_at(0).get("class") == "Knight" \
		and screen.run.hero_at(1).get("class") == "Archer"

func start(screen: Control) -> void:
	screen._start_from_map(Run.Campaign.CHAPTERS[0], "Easy", false)
	await process_frame

func _verify() -> void:
	var data_root := OS.get_environment("XDG_DATA_HOME").simplify_path()
	var user_root := ProjectSettings.globalize_path("user://").simplify_path()
	if data_root.is_empty() or not user_root.begins_with(data_root + "/") or DisplayServer.get_name() == "headless":
		printerr("BLOCKED: rendered display and disposable XDG_DATA_HOME required")
		quit(2)
		return
	print("Disposable fixture path ", user_root)
	root.size = Vector2i(1600, 900)

	var normal := await open_screen("normal")
	check(normal.guide.current.get("id") == "campaign_select", "Fresh game starts at campaign selection guidance")
	await start(normal)
	check(starter_pair(normal) and "campaign_select" in normal.profile.tutorial.completed,
		"Normal campaign selection completes its lesson and grants exactly one Knight and Archer")
	check(normal.guide.current.get("id") == Tutorial.ABSORPTION_LESSON, "The next eligible lesson is shown")
	await close_screen(normal)

	var single := await open_screen("single")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() == single.guide.skip_button, "Tab focuses Skip in the tutorial")
	await key(KEY_ENTER)
	check(single.profile.tutorial.skipped == ["campaign_select"] and not single.profile.tutorial.skip_all,
		"Keyboard Skip resolves only the current lesson")
	await close_screen(single)
	single = await open_screen("single")
	check(single.profile.tutorial.skipped == ["campaign_select"] and not single.guide.visible, "Single Skip persists after reload")
	await start(single)
	check(starter_pair(single) and single.guide.current.get("id") == Tutorial.ABSORPTION_LESSON,
		"An individually skipped opening still awards the pair and shows the next lesson")
	await close_screen(single)
	single = await open_screen("single")
	single._resume_campaign()
	await process_frame
	check(starter_pair(single), "Checkpoint reload and Resume do not duplicate the pair")
	var before: Dictionary = single.run.snapshot().duplicate(true)
	single.guide.help()
	await process_frame
	var replay: Button
	for button: Button in single.overlay.find_children("*", "Button", true, false):
		if button.text == "Replay Tutorial":
			replay = button
			break
	var replay_available := replay != null
	if replay_available:
		await click(replay)
	check(replay_available and single.profile.tutorial.skipped.is_empty() and single.profile.tutorial.completed.is_empty()
		and single.guide.current.get("id") == Tutorial.ABSORPTION_LESSON and single.run.snapshot() == before,
		"Replay Tutorial re-enables lessons without modifying campaign or inventory")
	check(single.run.abandon_campaign(), "Disposable campaign can be abandoned")
	await close_screen(single)
	single = await open_screen("single")
	await start(single)
	check(single.run.army_count() == 0, "Replay and a later fresh start do not reissue the original opening grant")
	await close_screen(single)

	var all := await open_screen("all")
	var progress: Dictionary = all.profile.tutorial.duplicate(true)
	await click(all.guide.skip_all_button, true)
	check(all.guide.skip_confirmation.visible and all.profile.tutorial == progress, "Synthetic touch opens confirmation without skipping")
	await key(KEY_ESCAPE)
	check(not all.guide.skip_confirmation.visible and all.profile.tutorial == progress
		and all.guide.current.get("id") == "campaign_select", "Confirmation Cancel leaves tutorial and current lesson intact")
	await click(all.guide.skip_all_button)
	var confirmation: ConfirmationDialog = all.guide.skip_confirmation
	check(confirmation.visible and confirmation.get_viewport().gui_get_focus_owner() == confirmation.get_cancel_button(),
		"Skip All confirmation initially focuses Cancel")
	await key(KEY_TAB)
	await key(KEY_ENTER)
	check(not confirmation.visible and all.profile.tutorial.skip_all and all.profile.tutorial.skipped.size() == Tutorial.ids().size(),
		"Explicit confirmation skips every remaining lesson")
	await close_screen(all)
	all = await open_screen("all")
	await start(all)
	check(starter_pair(all) and all.profile.tutorial.skip_all and not all.guide.visible,
		"Confirmed Skip All persists and still grants exactly two starters")
	await close_screen(all)

	var legacy := await open_screen("legacy")
	check(legacy.profile.save_tutorial({"completed": [], "skipped": ["campaign_select"], "encountered": []}),
		"Partial legacy tutorial fixture saves")
	await close_screen(legacy)
	legacy = await open_screen("legacy")
	await start(legacy)
	check(starter_pair(legacy), "Partial older profile with a skipped opening still receives the pair")
	await close_screen(legacy)

	var played := await open_screen("played")
	check(played.profile.save_tutorial({"completed": ["campaign_select"], "skipped": [], "encountered": []}),
		"Legacy completed opening fixture saves")
	await close_screen(played)
	played = await open_screen("played")
	check(played.tutorial.replay(), "Legacy Replay saves")
	await start(played)
	check(played.run.army_count() == 0, "Replay does not reissue starters for a completed legacy opening")
	await close_screen(played)

	var contextual := await open_screen("contextual")
	await start(contextual)
	contextual.run.shop.state.slots[0] = {"id": "wooden_watchtower", "level": 1}
	contextual.refresh()
	check(contextual.guide.current.get("id") == Tutorial.WATCHTOWER_LESSON, "Equipped Watchtower offers its contextual lesson")
	await click(contextual.guide.skip_button)
	check(contextual.profile.tutorial.skipped == [Tutorial.WATCHTOWER_LESSON]
		and not contextual.profile.tutorial.skip_all and starter_pair(contextual),
		"Skipping contextual Watchtower guidance leaves other lessons and starters intact")
	await close_screen(contextual)
	print("Assignment 04 focused rendered suite: ", "PASS" if failures == 0 else "FAIL")
	quit(int(failures > 0))
