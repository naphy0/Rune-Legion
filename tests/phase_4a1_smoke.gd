extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const THREE_LINES := ["Knight", "Knight", "Knight", "Archer", "Archer", "Archer", "Mage", "Mage", "Mage"]
const NO_LINES := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]
const SINGLE_LINE := ["Knight", "Knight", "Knight", "Mage", "Archer", "Tank", "Tank", "Mage", "Healer"]
const NUDGE_LINE := ["Knight", "Knight", "Mage", "Mage", "Archer", "Tank", "Tank", "Mage", "Knight"]

var screen: Control
var checks := 0
var failures := 0
var capture_dir := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	call_deferred("_run")

func _run() -> void:
	var profile := Profile.new("")
	var run := Run.new(profile, "")
	statistics(run)
	opening()
	legacy_save()
	check(profile.grant(1000) and profile.buy("capacity"), "Buy capacity through existing research")
	check(run.start() and run.capacity == 6, "Research modifies new run capacity")
	screen = Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	check(Run.winning_lines(THREE_LINES).size() == 3 and Run.winning_lines(NO_LINES).is_empty(), "Reel line detection")
	check(not Run.valid_grid(["Knight"]), "Malformed scripted outcome is rejected")
	for slot in 5:
		run.army[slot] = Run.new_recruit(run.pools["Knight:N"][0])
	run.gold = 450
	screen.refresh()

	await click(screen.info_button)
	check(screen.odds_panel.visible and screen.odds_text.text.contains("95.00%") and screen.odds_text.text.contains("UR   0.00%  · Locked"), "Skull opens odds with default and locked rarities")
	check(profile.buy("rare"), "Buy Rare Chance")
	screen.refresh()
	check(screen.odds_text.text.contains("90.00%") and screen.odds_text.text.contains("10.00%") and screen.odds_text.text.contains("Rare Chance"), "Live researched rarity odds and modifier")
	for index in Run.CATALOG.classes.size():
		var name: String = Run.CATALOG.classes[index]
		check(screen.odds_text.text.contains("%s   %.2f%%" % [name, run.symbol_probability(index) * 100]), "Odds panel uses actual symbol weight for " + name)
	await capture("02-foundry-odds.png")

	screen._show_machine()
	screen.spin_reels(THREE_LINES)
	await process_frame
	check(screen.rolling and screen.spin_button.disabled and screen.grid.motion != null, "Scripted reel animation starts and gates input")
	while screen.rolling:
		await process_frame
	check(run.grid == THREE_LINES and run.spins == 1 and run.gold == 350, "Scripted result settles through the live spin pipeline")
	check(run.army_count() == 8 and run.overflow() == 2 and screen.overflow_label.text.contains("8/6"), "Five of six plus three recruits displays eight of six")
	check(screen.spin_button.disabled and run.spin(SINGLE_LINE).is_empty(), "Overflow blocks spin in model and interface")
	check(screen.formation_row.get_child_count() == 8, "All eight heroes are accessible")
	await capture("04-army-overflow.png")

	await click_at(screen.field, Battle.formation(0))
	check(screen.selected == 0 and screen.hero_panel.visible and screen.field.visible, "Click a battlefield hero while the army remains visible")
	check(screen.detail.text.contains("Attack speed") and screen.detail.text.contains("Imprint slot"), "Character information is populated")
	await capture("03-character-info.png")
	await click_at(screen.field, Battle.formation(1))
	check(screen.selected == 1 and run.army_count() == 8 and int(run.army[1].xp) == 0, "Clicking another hero switches character without arranging")
	await click(screen.return_button)
	check(screen.machine.visible and not screen.hero_panel.visible, "Return button restores machine")
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(7)) and run.confirm_absorption(run.unit_key(0), run.unit_key(6)), "Resolve reserve overflow through existing absorption")
	screen.refresh()
	check(run.army_count() == 6 and not screen.spin_button.disabled, "Spinning returns once overflow is resolved")
	await capture("01-rune-foundry.png")

	run.start()
	await screen.spin_reels(NUDGE_LINE)
	check(Run.winning_lines(run.grid).is_empty() and run.army_count() == 0, "Nudge test starts with no lines")
	await click(screen.nudge_buttons[2])
	check(run.nudged and run.army_count() == 1 and run.gold == 350 and run.grid[2] == "Knight", "Nudge rotates the selected reel and recruits without charging")
	check(run.nudge(0).is_empty(), "Further nudges are unavailable this wave")
	print("Phase 4A.1 smoke test: %d checks, %d failure(s)" % [checks, failures])
	quit(int(failures > 0))

func statistics(run: Run) -> void:
	run.rng.seed = 90210
	var counts := {}
	const GRIDS := 12000
	const SAMPLES := GRIDS * 9
	for index in GRIDS:
		for symbol: String in run.roll_grid():
			counts[symbol] = int(counts.get(symbol, 0)) + 1
	for index in Run.CATALOG.classes.size():
		var symbol: String = Run.CATALOG.classes[index]
		var actual := float(counts.get(symbol, 0)) / SAMPLES
		check(absf(actual - run.symbol_probability(index)) < 0.005, "Empirical frequency within 0.5 percentage points for " + symbol)
		print("%s: %d/%d (%.3f%%, expected %.2f%%)" % [symbol, counts.get(symbol, 0), SAMPLES, actual * 100, run.symbol_probability(index) * 100])

func opening() -> void:
	var run := Run.new(Profile.new(""), "")
	for index in 3:
		run.spin(NO_LINES)
	check(run.gold == 0 and run.spins == 3 and run.can_call_starter(), "An empty starting army can recover after all initial gold is spent")
	check(run.call_starter() and run.army_count() == 1 and not run.call_starter(), "Explicit starter recruitment supplies exactly one knight")
	var wins := 0
	for seed in 20:
		var battle := Battle.new(run)
		battle.rng.seed = seed
		while not battle.finished:
			battle.advance(1.0 / 60.0)
		wins += int(battle.victory)
	check(wins >= 15, "Opening knight wins most Easy opening battles")
	print("Starter knight won %d/20 seeded Easy opening battles" % wins)

func legacy_save() -> void:
	const PATH := "user://phase_4a1_legacy_fixture.json"
	var fixture := {
		"version": 1, "run_id": "0123456789abcdef0123456789abcdef",
		"army": [{"id": 0, "rank": 2, "xp": 4, "locked": true, "hp_ratio": 0.75}, {}, {}, {}, {}],
		"grid": SINGLE_LINE, "credited_lines": {"0:Knight": true}, "stage": 1, "difficulty": "Easy",
		"wave": 2, "capacity": 5, "gold": 420, "lives": 4, "spins": 1, "nudged": true,
		"highest": 1, "defeated": 1, "bosses": 0, "earned": 1, "bonuses": 0, "result": "", "pending": {}
	}
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		check(false, "Write legacy fixture")
		return
	file.store_string(JSON.stringify(fixture))
	file.close()
	var run := Run.new(Profile.new(""), PATH)
	check(run.gold == 420 and run.wave == 2 and run.nudged and run.grid == SINGLE_LINE, "Loads original version-one campaign checkpoint")
	var hero := run.hero_at(0)
	check(hero.id == 0 and hero.xp == 4 and hero.level == 2 and hero.locked and hero.hp_ratio == 0.75
		and run.credited_lines == fixture.credited_lines, "Preserves deployed hero and prior line credits")
	DirAccess.remove_absolute(PATH)

func click(button: Button) -> void:
	await click_at(button, button.size * 0.5)

func click_at(control: Control, point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = control.get_global_transform_with_canvas() * point
		root.push_input(event, true)
		await process_frame

func capture(filename: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture_dir.path_join(filename)) == OK, "Capture " + filename)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
