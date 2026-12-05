extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Profile := preload("res://game/progression/profile.gd")
const ALL_KNIGHTS := ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"]
const TWO_LINES := ["Knight", "Knight", "Knight", "Mage", "Mage", "Mage", "Tank", "Archer", "Healer"]
const ROLES := ["Tank", "Tank", "Tank", "Healer", "Healer", "Healer", "Mage", "Mage", "Mage"]

var screen: Control
var checks := 0
var failures := 0
var capture_dir := ""
var checkpoint := "user://phase_4_smoke_run.json"
var profile_path := "user://phase_4_smoke_profile.json"
var restart_mode := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg in ["--write-checkpoint", "--read-checkpoint"]:
			restart_mode = arg
	call_deferred("_run" if restart_mode.is_empty() else "_restart_check")

func _run() -> void:
	for path in [checkpoint, profile_path, profile_path + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var profile := Profile.new(profile_path)
	var run := Run.new(profile, checkpoint)
	screen = Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	check(run.gold == 450 and run.capacity == 5 and run.lives == 5 and run.difficulty == "Easy", "Fresh Easy defaults")
	check(profile.odds().map(func(value): return int(value)) == [9500, 500, 0, 0, 0], "Existing rarity research defaults")
	run.rng.seed = 41
	await click(screen.spin_button)
	while screen.rolling:
		await process_frame
	check(run.spins == 1 and run.gold == 350 and run.spin_cost() == 150, "Rendered spin path and increasing cost")
	screen.nudge_buttons[0].pressed.emit()
	check(run.nudged and run.gold == 350 and run.nudge(1).is_empty(), "One free nudge per wave")
	run.spin(ALL_KNIGHTS)
	screen.refresh()
	check(run.overflow() >= 3 and screen.spin_button.disabled and not screen.wave_button.disabled, "Overflow blocks paid spins and allows battle")
	await capture("01-rune-reels.png")
	var source := run.army.size() - 1
	screen._pick(source)
	screen.lock_button.pressed.emit()
	check(run.absorb_value(source, 0) == 0, "Locked heroes protected")
	screen.lock_button.pressed.emit()
	var target_key := run.unit_key(0)
	screen._drop_absorption(run.unit_key(source), target_key)
	var preview := run.preview_absorption(target_key, run.unit_key(source))
	check(not screen.absorb_target.is_empty(), "Absorption opens a preview for the deployed donor")
	screen.imprint_convert.pressed.emit()
	check(run.army[0].absorb_lv == 1 + int(preview.get("conversion_gain", 0)), "Confirmed absorption applies the previewed Absorb LV")
	for slot in range(run.army.size() - 1, run.capacity - 1, -1):
		resolve_promotions(run)
		run.confirm_absorption(target_key, run.unit_key(slot))
	check(run.overflow() == 0, "Absorbing deployed allies resolves overflow")
	var hero_id: int = run.army[0].id
	run.arrange(0, 2)
	check(run.army[2].id == hero_id and run.army[2].absorb_lv > 1, "Formation rearrangement preserves progression")
	for slot in [1, 3, 4]:
		run.confirm_absorption(run.unit_key(2), run.unit_key(slot))
		resolve_promotions(run)
	run.spin(ROLES)
	check(run.army.filter(func(entry): return not entry.is_empty()).size() == 5, "Mixed-role formation deployed")
	if run.overflow() > 0:
		for slot in range(run.army.size() - 1, run.capacity - 1, -1):
			run.confirm_absorption(run.unit_key(2), run.unit_key(slot))
		resolve_promotions(run)
	screen.refresh()
	check(run.gold < run.spin_cost() and not screen.wave_button.disabled, "Next wave is available without spin gold")
	var first_gold := run.gold
	await fight("02-automatic-battle.png")
	check(run.wave == 2 and run.gold > first_gold and run.spins == 0 and not run.nudged, "Battle grants gold and resets reels")
	var before_purchase := run.gold
	screen._show_recruits(run.spin(TWO_LINES))
	check(run.gold == before_purchase - 100, "Spend earned gold between waves")
	for slot in range(run.army.size() - 1, run.capacity - 1, -1):
		run.confirm_absorption(run.unit_key(2), run.unit_key(slot))
		resolve_promotions(run)

	for wave in range(2, 11):
		if run.wave != wave:
			break
		var prior_crystals := profile.crystals
		await fight("03-judgment.png" if wave == 5 else ("04-final-boss.png" if wave == 10 else ""))
		if wave == 5:
			check(run.wave == 6 and profile.crystals - prior_crystals == 8, "Wave 5 Judgment grants 5 crystals plus first clear")
	check(run.result == "Victory" and run.bosses == 1 and run.highest == 10, "Easy campaign defeated the wave 10 boss")
	check(run.earned == 23 and run.bonuses == 6 and profile.stage == 2, "Clear rewards and stage unlock")
	await capture("05-victory.png")

	var persisted := Run.new(Profile.new(profile_path), checkpoint)
	check(persisted.run_id == run.run_id and persisted.result == "Victory" and persisted.profile.crystals == profile.crystals, "Completed run and crystals persist")
	var balance := profile.crystals
	screen._new_run(1, "Easy")
	await fight()
	check(run.active and run.wave == 1 and run.lives == 4, "Normal defeat consumes one life")
	run.wave = 10
	screen.refresh()
	await fight()
	check(run.active and run.wave == 10 and run.lives == 3 and profile.crystals == balance,
		"Boss defeat consumes one life and allows a rematch")
	run.lives = 1
	await fight()
	check(run.result == "Defeat" and profile.crystals == balance, "Exhausting lives ends the run and retains crystals")
	await capture("06-defeat.png")
	screen._research()
	screen.permanent_research._select("starting_gold_1")
	screen.permanent_research.buy.pressed.emit()
	check(profile.research_level("starting_gold_1") == 1, "Permanent research accepts earned crystals")
	screen._new_run(1, "Easy")
	check(run.gold == 550 and run.wave == 1 and run.earned == 0, "Retry applies starting gold research")
	checkpoint_recovery()
	difficulty_schedule(profile)
	role_checks(profile)

	print("Phase 4 smoke test: %d checks, %d failure(s)" % [checks, failures])
	quit(int(failures > 0))

func _restart_check() -> void:
	var profile := Profile.new("user://restart_test_profile.json")
	var run := Run.new(profile, "user://restart_test_run.json")
	if restart_mode == "--write-checkpoint":
		run.spin(TWO_LINES)
		run.pending = {"victory": true, "survivors": {"0": 0.6}, "kills": 1}
		check(run.save(), "Write pending result")
		check(not profile.credit_wave(run.run_id, 1, 1, 1, "", 0).is_empty(), "Credit before simulated interruption")
	else:
		check(run.wave == 2 and run.gold == 595 and run.earned == 1, "New process restores the completed wave")
		check(profile.crystals == 1 and run.army_count() == 2 and run.army.all(func(hero): return hero.is_empty() or hero.hp_ratio == 1.0), "New process retained one reward and revived the full roster")
	print("Phase 4 restart (%s): %d checks, %d failure(s)" % [restart_mode, checks, failures])
	quit(int(failures > 0))

func click(button: Button) -> void:
	var local := button.size * 0.5
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = button.get_global_transform_with_canvas() * local
		root.push_input(event, true)
		await process_frame

func resolve_promotions(run: Run) -> void:
	while run.next_promotion() >= 0:
		var slot := run.next_promotion()
		if not run.choose_promotion(run.unit_key(slot), run.army[slot].promotions.size(), 0):
			break

func fight(filename := "") -> void:
	resolve_promotions(screen.run)
	screen.refresh()
	screen.wave_button.pressed.emit()
	check(screen.battle != null, "Battle starts for wave %d" % screen.run.wave)
	if screen.battle == null:
		return
	if not filename.is_empty():
		screen.pause_button.pressed.emit()
		var elapsed: float = screen.battle.elapsed
		screen._process(0.2)
		check(screen.battle.elapsed == elapsed, "Pause freezes combat")
		screen.pause_button.pressed.emit()
	screen.speed = 4
	var captured := false
	for frame in 450:
		if screen.battle == null:
			break
		screen._process(0.05)
		if not filename.is_empty() and not captured and screen.battle != null and (not screen.battle.effects.is_empty() or screen.battle.elapsed >= 2.3):
			await capture(filename)
			captured = true
	check(screen.battle == null, "Battle settles")
	if not filename.is_empty() and not capture_dir.is_empty():
		check(captured, "Battle frame reached for " + filename)

func checkpoint_recovery() -> void:
	var run := Run.new(Profile.new(profile_path), checkpoint)
	run.spin(TWO_LINES)
	var before := run.profile.crystals
	var saved_id := run.run_id
	var expected_gold := run.gold + int(Run.BALANCE.wave_gold)
	# Simulate exit between the permanent award and active checkpoint replacement.
	run.pending = {"victory": true, "survivors": {"0": 0.5}, "kills": 1}
	run.save()
	run.profile.credit_wave(run.run_id, 1, 1, 1, "", 0)
	var restored := Run.new(Profile.new(profile_path), checkpoint)
	check(restored.run_id == saved_id and restored.wave == 2 and restored.earned == 1, "Resume settles an interrupted battle")
	check(restored.profile.crystals == before + 1 and restored.gold == expected_gold, "Resuming credits gold and never duplicates crystals")
	var reopened := Run.new(Profile.new(profile_path), checkpoint)
	check(reopened.wave == 2 and reopened.profile.crystals == before + 1, "Repeated resume retains a single reward")

func difficulty_schedule(profile: Profile) -> void:
	var run := Run.new(profile, "")
	var expected := {"Easy": 10, "Normal": 20, "Hard": 30}
	for difficulty: String in expected:
		run.start(1, difficulty)
		check(run.wave_limit() == expected[difficulty], difficulty + " wave count")
		for wave in range(5, run.wave_limit() + 1, 5):
			run.wave = wave
			check(run.wave_kind() == ("Boss" if wave % 10 == 0 else "Judgment"), difficulty + " milestone %d" % wave)

func role_checks(profile: Profile) -> void:
	var run := Run.new(profile, "")
	run.spin(ROLES)
	var tank := run.hero_at(0)
	check(run.promotion(tank) == "Tank", "Starting class has no promotion")
	run.army[0].absorb_lv = Run.Growth.milestone(tank.rarity, 1)
	for tier in 2:
		var options := run.promotion_options(0)
		check(options.size() == (2 if tier == 0 else 1) and run.choose_promotion(run.unit_key(0), tier, 1),
			"Data-driven promotion choice at tier %d" % (tier + 1))
	var battle := Battle.new(run)
	battle.units[0].hp *= 0.5
	var hp: float = battle.units[0].hp
	for step in 45:
		battle.advance(1.0 / 60.0)
	check(battle.units[0].hp > hp and battle.units[0].range < battle.units[2].range, "Healer restores health and Mage fights from range")

func capture(filename: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	check(shot.save_png(capture_dir.path_join(filename)) == OK, "Screenshot " + filename)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
