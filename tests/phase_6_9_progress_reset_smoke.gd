extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := Run.Profile
const Visuals := preload("res://game/components/visual_settings.gd")
const SUFFIXES := ["", ".bak", ".recovery", ".tmp", ".bak.tmp", ".recovery.tmp"]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)

func button(parent: Control, caption: String) -> Button:
	for item: Button in parent.find_children("*", "Button", true, false):
		if item.text == caption:
			return item
	return null

func touch(control: Control) -> void:
	var position := root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size / 2))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = position
		event.pressed = pressed
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func fill(phrase: LineEdit, value: String) -> void:
	phrase.text = value
	phrase.text_changed.emit(value)

func seed_checkpoint(path: String, data: Dictionary) -> void:
	for suffix in SUFFIXES:
		check(Run.Store.write(path + suffix, data), "Seeded test checkpoint " + suffix)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var folder := "user://reset_test_" + Crypto.new().generate_random_bytes(8).hex_encode()
	DirAccess.make_dir_absolute(folder)
	var profile_path := folder.path_join("profile.json")
	var campaign_path := folder.path_join("campaign.json")
	var unrelated := folder.path_join("keep.json")
	var player := Profile.new(profile_path)
	check(player.grant(5000, 3, "stage_2") and player.buy_research("capacity_1"), "Seeded crystals and research")
	player.levels = {"rare": 1}
	player.core_unlocks = ["blood"]
	player.campaign_records = {
		"whispering_forest:Normal": {"highest": 30, "clears": 1},
		"endless:Normal": {"highest": 12, "clears": 0, "paid_wave": 10},
	}
	player.wave_receipts["12345678901234567890123456789012"] = {"wave": 1, "amount": 2, "bonus": 0}
	player.save_tutorial({"completed": ["welcome"], "skipped": ["summon"], "encountered": ["core"]})
	var run := Run.new(player, campaign_path)
	check(run.active and player.campaign_active, "Seeded active campaign")
	seed_checkpoint(profile_path, player._snapshot())
	seed_checkpoint(campaign_path, run.snapshot())
	Run.Store.write(unrelated, {"keep": true})
	var preferences := FileAccess.get_file_as_string(Visuals.PATH)
	var screen := Scene.instantiate()
	screen.profile = player
	screen.run = run
	root.add_child(screen)
	await process_frame
	screen._main_menu()
	await touch(button(screen.overlay, "Settings"))
	await touch(button(screen.overlay, "Reset All Progress"))
	var phrase := screen.overlay.find_child("ResetPhrase", true, false) as LineEdit
	var confirm := screen.overlay.find_child("ConfirmProgressReset", true, false) as Button
	check(confirm.disabled and phrase != null, "Reset requires typing confirmation")
	fill(phrase, "reset")
	check(confirm.disabled, "Confirmation is case-sensitive")
	fill(phrase, "RESET")
	check(not confirm.disabled and run.active and player.crystals > 0, "Typing alone leaves progression intact")
	await touch(button(screen.overlay, "Cancel"))
	check(FileAccess.file_exists(campaign_path + ".bak") and screen.profile == player and screen.run == run,
		"Cancel preserves the live models and backup")
	await touch(button(screen.overlay, "Reset All Progress"))
	phrase = screen.overlay.find_child("ResetPhrase", true, false)
	confirm = screen.overlay.find_child("ConfirmProgressReset", true, false)
	check(confirm.disabled and phrase.text.is_empty(), "Reopening the warning requires fresh confirmation")
	fill(phrase, "RESET")
	await touch(confirm)

	var fresh := Profile.new(profile_path)
	var restored := Run.new(fresh, campaign_path, false)
	check(button(screen.overlay, "Continue").disabled and not screen.run.active and not restored.active,
		"Reset returns to the menu with no resumable campaign, including after reload")
	check(fresh.crystals == 0 and fresh.stage == 1 and fresh.levels.is_empty() and fresh.research_ledger.is_empty(),
		"Reset clears currency, legacy upgrades, and permanent research")
	check(fresh.core_unlocks.is_empty() and fresh.campaign_records.is_empty() and fresh.wave_receipts.is_empty() and fresh.milestones.is_empty(),
		"Reset clears core unlocks, campaign and Endless records, and legacy receipts")
	check(fresh.tutorial.completed.is_empty() and fresh.tutorial.skipped.is_empty() and fresh.tutorial.encountered.is_empty(), "Fresh tutorial records contain no old progress")
	for suffix in SUFFIXES:
		check(not FileAccess.file_exists(campaign_path + suffix), "Campaign checkpoint cannot recover from " + suffix)
		check(not FileAccess.file_exists(profile_path + suffix) or int(Run.Store.read(profile_path + suffix).get("crystals", -1)) == 0,
			"Profile variant is absent or freshly initialized")
	check(Run.Store.read(unrelated).keep and FileAccess.get_file_as_string(Visuals.PATH) == preferences, "Reset preserves unrelated files and display preferences")
	screen._new_run("whispering_forest", "Normal")
	check(screen.guide.current.get("id") == "welcome" and screen.run.lives == 3, "Fresh run gets the tutorial and default lives")
	screen.queue_free()
	await process_frame

	# Leave a survivor behind a failed deletion, then boot through the normal scene.
	check(Run.Store.write(profile_path + ".reset_pending", {"confirmed": true}), "Simulated a durable interrupted reset")
	DirAccess.make_dir_absolute(campaign_path + ".bak")
	check(Run.Store.write(campaign_path + ".recovery", run.snapshot()), "Seeded a surviving recovery file")
	var recovered_screen := Scene.instantiate()
	recovered_screen.profile_path = profile_path
	recovered_screen.campaign_path = campaign_path
	root.add_child(recovered_screen)
	await process_frame
	check(recovered_screen.progress_reset_pending and not recovered_screen.run.active and button(recovered_screen.overlay, "Retry reset") != null,
		"Startup blocks stale recovery until a partial reset can finish")
	DirAccess.remove_absolute(campaign_path + ".bak")
	await touch(button(recovered_screen.overlay, "Retry reset"))
	check(not recovered_screen.progress_reset_pending and button(recovered_screen.overlay, "Continue").disabled
		and not FileAccess.file_exists(campaign_path + ".recovery") and not FileAccess.file_exists(profile_path + ".reset_pending"),
		"Retry clears the survivor before gameplay can resume")
	recovered_screen.queue_free()
	await process_frame
	var directory := DirAccess.open(folder)
	for file in directory.get_files():
		directory.remove(file)
	DirAccess.remove_absolute(folder)
	print("Phase 6.9 progress reset: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
