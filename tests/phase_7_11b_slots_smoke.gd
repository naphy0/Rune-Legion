extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const HEALER_LINES := ["Healer", "Assassin", "Tank", "Healer", "Healer", "Healer", "Healer", "Archer", "Healer"]
const OVERFLOW_FIXTURE := "Overflow · three Healer lines"
const NUDGE_FIXTURE := "Nudge left · retained and new lines"
const BOARDS := {
	"No winning lines": ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"],
	"Single horizontal": ["Healer", "Healer", "Healer", "Healer", "Healer", "Archer", "Archer", "Archer", "Mage"],
	"Single vertical": ["Healer", "Healer", "Archer", "Healer", "Healer", "Archer", "Healer", "Archer", "Mage"],
	"Single diagonal": ["Healer", "Healer", "Archer", "Healer", "Healer", "Archer", "Archer", "Archer", "Healer"],
	"Reported three Healer lines": HEALER_LINES,
	"Five winning lines": ["Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Archer"],
	"Eight-line jackpot": ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"],
	OVERFLOW_FIXTURE: HEALER_LINES,
	NUDGE_FIXTURE: ["Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Archer", "Healer", "Healer"],
	"Near miss": ["Knight", "Knight", "Mage", "Assassin", "Healer", "Knight", "Tank", "Mage", "Archer"],
	"Cross": ["Mage", "Knight", "Archer", "Knight", "Knight", "Knight", "Healer", "Knight", "Mage"]
}

const Screen := preload("res://game/screens/campaign_screen.tscn")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func fresh() -> Run:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.rng.seed = 7112
	return run

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	create_timer(18).timeout.connect(func(): quit(1))
	var expected := {"No winning lines": [], "Single horizontal": [0], "Single vertical": [3],
		"Single diagonal": [6], "Reported three Healer lines": [1, 3, 6],
		"Five winning lines": [0, 1, 3, 4, 7], "Eight-line jackpot": [0, 1, 2, 3, 4, 5, 6, 7]}
	for title: String in expected:
		var run := fresh()
		var outcome := run.spin(BOARDS[title])
		var indices: Array = outcome.lines.map(func(line): return Run.LINES.find(line))
		var essence := 4 if indices.size() == 8 else (2 if indices.size() >= 5 else 0)
		check(indices == expected[title] and outcome.recruited == indices.size(), title + " payout")
		check(outcome.bonus_essence == essence and run.shop.state.essence == essence, title + " Essence")
		if title == "Reported three Healer lines":
			check(outcome.summons.all(func(unit): return unit["class"] == "Healer"), "Three overlapping Healer lines")
		if title == "Eight-line jackpot":
			check(outcome.summons.back().rarity == "UR" and outcome.summons.back().guaranteed_ur, "Final line guarantees UR")
			check(not run.can_spin() and run.army_count() == 8 and run.overflow() == 3, "All jackpot summons deploy before overflow blocks spins")
	var saved_path := "user://slots-smoke-%d.json" % Time.get_ticks_usec()
	var saved_run := Run.new(Run.Profile.new(""), saved_path, false)
	check(saved_run.start_campaign("whispering_forest", "Easy"), "Start checkpoint fixture")
	saved_run.spin(BOARDS["Eight-line jackpot"])
	var resumed := Run.new(saved_run.profile, saved_path, false)
	check(resumed.resumed_checkpoint and resumed.shop.state.essence == 4 and resumed.army_count() == 8,
		"Checkpoint restores the jackpot and Essence together")
	for suffix: String in ["", ".recovery", ".bak"]:
		if FileAccess.file_exists(saved_path + suffix):
			DirAccess.remove_absolute(saved_path + suffix)

	var independent_rarities := false
	for seed_value in 30:
		var run := fresh()
		run.rng.seed = seed_value
		var outcome := run.spin(HEALER_LINES)
		var rarity: String = outcome.summons.front().rarity
		if outcome.summons.any(func(unit): return unit.rarity != rarity):
			independent_rarities = true
			break
	check(independent_rarities, "One spin can roll multiple rarities for the same class")

	var protection := fresh()
	protection.rng.seed = 41
	protection.losing_streak = 6
	var corrected := protection.spin(["Healer", "Assassin", "Tank", "Knight", "Mage", "Assassin", "Healer", "Archer", "Healer"])
	check(protection.grid == HEALER_LINES and corrected.recruited == 3, "Exact reproduction of the reported protection board pays all three")

	var run := fresh()
	run.cores.equip(0, "cycle_rune")
	var initial := run.spin(BOARDS[NUDGE_FIXTURE])
	check(initial.recruited == 5, "Nudge fixture starts with five wins")
	var nudged := run.nudge(0)
	check(nudged.lines == [Run.LINES[1], Run.LINES[2], Run.LINES[7]] and nudged.recruited == 3, "One retained and two new lines pay, unaffected columns do not")
	check(run.nudges_remaining() == 0 and run.nudge(0).is_empty() and run.spins == 1, "Nudge spends its charge without counting as a spin")

	run = fresh()
	run.grid = [Run.Cores.WILD, "Knight", "Knight", Run.Cores.WILD, "Knight", "Knight", Run.Cores.WILD, "Knight", "Knight"]
	var wild_summons := run._resolve_lines(Run.board_lines(run.grid))
	check(wild_summons.size() == 8 and wild_summons.back().rarity == "UR", "Wild supports mixed and all-Wild lines and jackpots")
	check(wild_summons.filter(func(unit): return unit["class"] == Run.Jester.CLASS).size() == 1, "Only the all-Joker column recruits Jester")
	check(run._resolve_lines(Run.board_lines(run.grid)).is_empty(), "Resolved lines cannot pay twice in one settlement")

	run = fresh()
	var screen := Screen.instantiate()
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	await screen.spin_reels(HEALER_LINES)
	check(screen.grid.wins.size() == 3 and screen.summon_rows.get_child_count() == 3, "All three paylines and three rarity rows appear on screen")
	run.reset_reels()
	run.army.fill({})
	run.cores.equip(0, "cycle_rune")
	await screen.spin_reels(BOARDS[NUDGE_FIXTURE])
	screen._nudge(0)
	check(screen.grid.wins == [Run.LINES[1], Run.LINES[2], Run.LINES[7]] and screen.summon_rows.get_child_count() == 3,
		"Nudge highlights and lists only paid lines")
	print("Phase 7.11B slot settlement: %d failures" % failures)
	quit(failures)
