extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Access := preload("res://game/developer/access.gd")
const SandboxProfile := preload("res://game/developer/sandbox_profile.gd")
const SandboxRun := preload("res://game/developer/sandbox_run.gd")
const CHECKPOINT := "user://phase873-awakening.json"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
	return condition

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var profile := Run.Profile.new("")
	for id in ["evolution_ascendant_mastery", "army_legion_mastery"]:
		profile.research_ledger[id] = [profile.Research.cost(id)]
	var run := Run.new(profile, CHECKPOINT, false)
	run.start_campaign("whispering_forest", "Easy", true)
	run.army[0].absorb_lv = 24
	run.army[0].promotions = [0, 0]
	run.army[0].imprints = ["iron_skin"]
	run.army[1].absorb_lv = 180
	run.army[1].promotions = [1, 1]
	# A previously evolved donor can be absorbed after resolving its own decisions.
	for tier in 3:
		check(run.choose_awakening(run.unit_key(1), tier, tier), "Select inherited-state fixture donor milestone")
	check(run.awakening_options(0).is_empty(), "Below LV 30 does not qualify")
	var legacy := run.snapshot().duplicate(true)
	legacy.army[0].erase("awakenings")
	check(run._validate_run(legacy), "Existing checkpoint with no Awakening field validates")
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(1)), "Confirm one absorption crossing all milestones")
	check(run.army[0].absorb_lv >= 80 and not run.begin_battle(), "Pending choices block battle after crossing thresholds")
	var key := run.unit_key(0)
	var old_hero := run.hero_at(0)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen.tutorial.skip_all()
	screen._resume_campaign()
	for tier in 3:
		if not check(screen.growth_dialog and not screen.progression_notice.visible and run.awakening_options(0).size() == 3, "Required three-option dialog for milestone %d" % (tier + 1)):
			break
		if tier == 0:
			check(not run.choose_awakening(key, 2, 0), "Cannot skip to a future milestone")
			await _capture()
		var buttons: Array[Node] = screen.overlay.find_children("*", "Button", true, false)
		var chosen: Button
		for button: Button in buttons:
			if button.text == "Choose":
				chosen = button
				break
		if not check(chosen != null, "Awakening action is visible"):
			break
		if DisplayServer.get_name() == "headless":
			chosen.pressed.emit()
		else:
			await _click(chosen, tier == 1)
		check(run.army[0].awakenings.size() == tier + 1, "Selection persisted using the campaign action")
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await process_frame
	var reopened := Run.new(profile, CHECKPOINT, false)
	if check(reopened.resumed_checkpoint and reopened.unit_key(0) == key, "Reload the saved campaign"):
		var hero := reopened.hero_at(0)
		check(hero.subclass == old_hero.subclass and hero.visual_stage == old_hero.visual_stage, "Final appearance stays unchanged")
		check(hero.awakenings.size() == 3 and hero.imprints == ["iron_skin"] and reopened.next_growth_choice() < 0,
			"Choices persist without overwriting native or inherited imprints")
		check(is_equal_approx(hero.combat_effects.pierce - old_hero.combat_effects.get("pierce", 0.0), 0.30), "Selected effect stacks in hero stats")
		check(is_equal_approx(Battle.new(reopened).units[0].modifiers.pierce, hero.combat_effects.pierce), "Battle applies the selected effect")
		reopened.army[0].promotions = [0]
		reopened.army[0].awakenings = []
		check(reopened.awakening_options(0).is_empty(), "Final evolution is mandatory even above LV 80")
		check(reopened.choose_promotion(key, 1, 0) and reopened.awakening_options(0).size() == 3,
			"All earned milestones remain available after final evolution")
		_formation(reopened)
	_admin()
	print("Phase 8.3B.7.3 Awakening: %d failures" % failures)
	quit(failures)

func _formation(run: Run) -> void:
	var faction: String = run.hero_at(0).faction
	var partner := -1
	for id in Run.CATALOG.heroes.size():
		var candidate: Dictionary = Run.CATALOG.heroes[id]
		if candidate.faction == faction and candidate["class"] != "Knight" and candidate.rarity == "N":
			partner = id
			break
	if not check(partner >= 0, "Find an existing complementary faction member"):
		return
	run.army[1] = Run.new_recruit(run.army[0].id)
	check(run.hero_at(0).faction_formation == 0.0, "Duplicate class does not earn formation")
	run.army[1] = Run.new_recruit(partner)
	check(is_equal_approx(run.hero_at(0).faction_formation, 0.05), "Distinct same-faction classes restore formation")

func _admin() -> void:
	if not Access.available():
		return
	DirAccess.make_dir_recursive_absolute(Access.DIRECTORY)
	var profile := SandboxProfile.new(Access.PROFILE)
	check(profile.grant_research(), "Admin research grant")
	var run := SandboxRun.new(profile, Access.CHECKPOINT, false)
	run.start_campaign("whispering_forest", "Easy")
	var slot := run.set_character("Jester", "Special", 80, 2, 0)
	if not check(slot >= 0, "Sandbox summon works"):
		return
	var key := run.unit_key(slot)
	check(run.choose_awakening(key, 0, 0), "Sandbox selects Awakening")
	check(run.occupied_slots() == 2, "Awakened Jester retains two-slot requirement")
	var battle := Battle.new(run)
	check(battle.units[0].jester_due < 8.0, "Awakening affects Jester card cooldown")
	check(run.set_character("Jester", "Special", 29, 2, 0, slot) >= 0 and run.hero_at(slot).awakenings.is_empty(),
		"Admin lowering a level removes only no-longer-qualified selections")

func _click(button: Button, touch: bool) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for down in [true, false]:
		var event: InputEvent
		if touch:
			event = InputEventScreenTouch.new()
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * point
		if event is InputEventMouse:
			event.global_position = event.position
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func _capture() -> void:
	var path := OS.get_environment("RUNE_AWAKENING_CAPTURE")
	if not path.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(path, 0.88)
