extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const K := "Knight"
const A := "Archer"
const M := "Mage"
const T := "Tank"
const H := "Healer"
const S := "Assassin"
const W := "Wild"
const MISS := [K, A, M, S, H, T, T, M, K]
const NEAR := [K, K, M, S, H, K, T, M, A]
const ONE := [K, K, K, M, T, A, H, S, M]
const CROSS := [M, K, A, K, K, K, H, K, M]
const ALL := [K, K, K, K, K, K, K, K, K]
const RUN_SAVE := "user://phase_4a3_2_run.json"
const PROFILE_SAVE := "user://phase_4a3_2_profile.json"

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_clean()
	_unlocks()
	_symbols()
	_summons()
	_nudges_and_rewards()
	_harvest()
	await _automatic_screen()
	await _debug()
	_clean()
	print("Phase 4A.3.2 advanced cores: %d checks, %d failures" % [checks, failed])
	quit(int(failed > 0))

func _clean() -> void:
	for path in [RUN_SAVE, PROFILE_SAVE]:
		for suffix in ["", ".recovery", ".bak"]:
			DirAccess.remove_absolute(path + suffix)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: " + label)

func fresh(ids: Array = [], player := Profile.new("")) -> Run:
	var run := Run.new(player, "")
	run.gold = 10000
	run.rng.seed = 624
	run.cores.rules = Run.Cores.DATA.duplicate(true)
	run.cores.state.unlocked = 8
	for slot in ids.size():
		run.cores.equip(slot, ids[slot])
	return run

func force(run: Run, ids: Array) -> void:
	for id: String in ids:
		run.cores.rules.cores[id].parameters.chance = 1.0

func note(outcome: Dictionary, id: String) -> bool:
	return outcome.notices.any(func(entry): return entry.id == id)

func hero_id() -> int:
	return Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == K and hero.rarity == "N")

func _unlocks() -> void:
	var player := Profile.new(PROFILE_SAVE)
	var run := fresh([], player)
	check(Run.Cores.DEFINITIONS.size() == 30, "Thirty definitions")
	var eligible: Array = Run.Cores.DEFINITIONS.keys().filter(func(id): return run.cores.eligible(id, player))
	check(eligible.size() == 12, "Exactly twelve eligible by default")
	run.cores.state.paid = 5
	run.cores.create_offer(player, run.rng)
	check(run.cores.state.offer.size() == 3 and run.cores.state.offer.all(func(id): return id in eligible), "Advanced cores excluded from normal offer")
	check(player.unlock_core("endless") and player.unlock_core("ban"), "Profile unlocks commit")
	player = Profile.new(PROFILE_SAVE)
	check(player.core_unlocks == ["endless", "ban"] and run.cores.eligible("ban", player), "Permanent unlocks survive reload")
	check(not run.cores.eligible("endless", player), "Endless requires Cascade in the offer pool")
	run.cores.equip(0, "cascade")
	check(run.cores.eligible("endless", player), "Equipped Cascade enables Endless offer")
	run = fresh(["ban", "memory", "echo_crystal"], player)
	run.grid = MISS.duplicate()
	check(run.select_ban(K) and run.lock_memory(0), "Select ban and Memory lock in preparation")
	run.save_path = RUN_SAVE
	check(run.save(), "Write advanced campaign checkpoint")
	run = Run.new(player, RUN_SAVE)
	check(run.cores.state.ban == K and run.cores.state.memory_symbol == K and int(run.cores.state.memory_cell) == 0,
		"Restore locked symbol and banned class")
	run.cores.state.offer = ["endless"]
	run.cores.state.milestone = 5
	run.cores.state.paid = 5
	check(not run.choose_core("endless"), "Cannot acquire a dependent core without its prerequisite")
	var previous := fresh(["golden"], player)
	previous.spins = 2
	previous.cores.state.paid = 9
	var legacy := previous.snapshot().duplicate(true)
	legacy.version = 3
	for key in ["ban", "memory_cell", "memory_symbol", "soul_progress", "soul_pending", "wild_classes"]:
		legacy.rune_cores.erase(key)
	DirAccess.remove_absolute(RUN_SAVE + ".recovery")
	DirAccess.remove_absolute(RUN_SAVE + ".bak")
	check(player._write_snapshot(RUN_SAVE, legacy), "Create a phase 4A.3.1 save")
	run = Run.new(player, RUN_SAVE)
	check(run.cores.equipped("golden") and run.cores.state.paid == 9 and run.spins == 2 and run.cores.state.ban == "", "Migrate version 3 without resetting equipped cores or counters")

func _symbols() -> void:
	for line: Array in Run.LINES:
		var board := MISS.duplicate()
		board[line[0]] = W
		board[line[1]] = K
		board[line[2]] = K
		check(line in Run.board_lines(board), "Wild completes line %s" % [line])
		board[line[1]] = A
		check(line not in Run.board_lines(board), "Wild cannot combine mixed classes on %s" % [line])
	var run := fresh(["wild", "memory", "thunder"])
	force(run, ["wild"])
	run.grid = MISS.duplicate()
	check(run.lock_memory(0), "Natural cell can be locked")
	var result := run.spin(MISS)
	check(result.initial[0] == K and result.initial.count(W) == 1 and note(result, "wild") and note(result, "memory"), "Wild and Thunder honor the Memory cell")
	var guarantee := false
	for line: Array in result.lines:
		if line.all(func(cell): return result.initial[cell] == result.initial[line[0]] and result.initial[cell] != W):
			guarantee = true
	check(guarantee and not run.cores.available("memory"), "Wild leaves an intact natural Thunder line")
	run = fresh(["memory", "echo"])
	run.grid = MISS.duplicate()
	run.grid[4] = A
	run.lock_memory(4)
	result = run.spin(MISS)
	check(result.frames[0].kind == "reroll" and result.frames[0].board[4] == A, "Memory survives Echo reroll")

	run = fresh(["mirror", "chaos"])
	result = run.spin(NEAR)
	check(result.recruited >= 1 and note(result, "mirror") and not note(result, "chaos"), "Mirror repairs first and suppresses Chaos")
	run = fresh(["mirror", "chaos"])
	result = run.spin(MISS)
	check(note(result, "chaos") and not note(result, "mirror") and run.cores.available("mirror"), "Impossible Mirror preserves its allowance; Chaos runs")
	check(run.cores.state.paid == 1 and not run.cores.available("chaos"), "Chaos is free and once per wave")

	run = fresh(["magnet", "ban", "blood", "thunder"])
	run.select_magnet(K)
	run.select_ban(K)
	check(run.symbol_probability(0) == 0.0 and is_equal_approx(run.symbol_probability(1), 0.25), "Ban overrides Magnet and normalizes odds")
	for count in 25:
		check(K not in run.roll_grid() and K not in run.cascade_refill(ALL, Run.LINES).board, "Ban applies to fresh boards and refills")
	run.cores.state.blood = K
	result = run.spin(MISS)
	check(result.summons.any(func(member): return member["class"] == K) and note(result, "blood") and note(result, "thunder"),
		"Blood may override a ban and remains compatible with Thunder")

	var corner_board := [K, H, K, M, K, A, K, T, A]
	run = fresh(["corner"])
	result = run.spin(corner_board)
	check(result.initial[8] == K and note(result, "corner"), "Corner converts its fourth natural corner")
	run = fresh(["corner", "ban"])
	run.select_ban(K)
	result = run.spin(corner_board)
	check(result.initial[8] == A and not note(result, "corner"), "Corner respects the banned class")
	run = fresh(["corner", "memory"])
	run.grid = corner_board.duplicate()
	run.lock_memory(8)
	result = run.spin(corner_board)
	check(result.initial[8] == A and not note(result, "corner"), "Corner respects a protected cell")

func _summons() -> void:
	var run := fresh(["cascade", "endless", "triple", "twin", "ascension", "resonance", "cross", "diagonal"])
	force(run, ["triple", "twin", "ascension"])
	run.symbol_weights.fill(0)
	run.symbol_weights[0] = 1
	var result := run.spin(ALL)
	check(result.refills == 6 and result.recruited == 175 and run.overflow() == 170, "Endless resolves seven boards and retains 175 summons")
	check(run.gold == 10600 and run.spins == 1 and run.cores.state.paid == 1, "Seven boards pay Cross and both diagonals once")
	check(note(result, "endless") and note(result, "resonance") and note(result, "triple") and not note(result, "twin"), "Triple suppresses Twin and Resonance adds one per class")
	check(result.summons.any(func(member): return member.original_rarity == "N" and member.rarity == "R"), "Ascension upgrades to next unlocked rarity")
	check(result.summons.all(func(member): return member.rarity == "R"), "Ascension respects the highest unlocked rarity")
	run = fresh(["cascade", "endless"])
	run.symbol_weights.fill(0)
	run.symbol_weights[0] = 1
	run.cores.state.paid = 5
	run.cores.state.milestone = 5
	run.cores.state.offer = ["golden"]
	for slot in range(2, 8):
		run.cores.equip(slot, ["echo", "time", "lucky", "precision", "magnet", "royal"][slot - 2])
	check(run.choose_core("golden") and run.choose_core_replacement(0) and run.confirm_core_replacement(), "Replace prerequisite through normal replacement flow")
	result = run.spin(ALL)
	check(result.refills == 0 and not note(result, "endless"), "Removing Cascade disables equipped Endless")

	run = fresh(["ban"])
	run.select_ban(K)
	run.grid = [W, W, W, M, T, A, H, S, M]
	var wild_summons := run._resolve_lines(Run.board_lines(run.grid))
	check(wild_summons.size() == 1 and wild_summons[0]["class"] != W and wild_summons[0]["class"] != K, "All-Wild line draws an eligible class")
	check(run._resolve_lines(Run.board_lines(run.grid)).is_empty(), "All-Wild resolution cannot reroll its class for duplicate rewards")
	run.save_path = RUN_SAVE
	check(run.save(), "Save Wild board and class decisions")
	run = Run.new(run.profile, RUN_SAVE)
	check(run.grid.size() == 9 and run.grid[0] == W and run._resolve_lines(Run.board_lines(run.grid)).is_empty(), "Reload retains Wild symbols and line credits")
	var falling := run.cascade_refill([W, A, M, S, H, T, K, K, K], [Run.LINES[2]])
	check(falling.board[3] == W and falling.origins[3] == 0, "An uncleared Wild survives cascade gravity")

func _nudges_and_rewards() -> void:
	var run := fresh(["reverse", "free_motion", "rebound", "precision"])
	force(run, ["free_motion"])
	run.grid = ALL.duplicate()
	var result := run.nudge(0, true)
	check(note(result, "reverse") and note(result, "free_motion") and run.nudges_remaining() == 2, "Reverse Nudge shares cost and can trigger Free Motion")
	run.army.resize(run.capacity)
	run.army.fill({})
	run.grid = MISS.duplicate()
	var former := run.grid.duplicate()
	result = run.nudge(1, true)
	check(run.grid[1] == former[4] and run.grid[7] == former[1] and note(result, "rebound"), "Upward rotation is inverse and first loss refunds")
	run.grid = MISS.duplicate()
	run.nudge(1, true)
	run.grid = MISS.duplicate()
	run.nudge(1, true)
	check(run.nudges_remaining() == 0 and run.nudge(1, true).is_empty() and run.cores.state.paid == 0, "Refunds are bounded and never count as spins")
	run = fresh(["golden", "refund", "cross", "diagonal"])
	force(run, ["refund"])
	result = run.spin(CROSS)
	check(run.gold == 10050 and run.spin_cost() == 128 and note(result, "refund") and note(result, "cross"), "Refund returns discounted price and Cross awards once")
	run = fresh(["echo_crystal", "echo", "time", "blood", "rebound"])
	run.cores.state.uses = {"echo": 1, "time": 1, "blood": 1, "rebound": 1}
	run.cores.state.blood = K
	check(not run.restore_core_activation("time") and not run.restore_core_activation("blood") and not run.restore_core_activation("echo_crystal"), "Echo Crystal excludes passive grants, itself and pending Blood")
	check(run.restore_core_activation("echo") and run.cores.available("echo") and not run.restore_core_activation("rebound"), "Echo Crystal restores one spent eligible charge per wave")
	check(run.spins == 0 and run.cores.state.paid == 0 and run.cores.state.wave_paid == 0, "Echo Crystal does not spin")
	run.save_path = RUN_SAVE
	run.save()
	run = Run.new(run.profile, RUN_SAVE)
	check(not run.restore_core_activation("rebound") and run.cores.available("echo"), "Restoration survives reload without resetting Echo Crystal")

func _harvest() -> void:
	var run := fresh(["soul", "ban"])
	run.select_ban(K)
	run.cores.state.soul_progress = 4
	run.army[0] = Run.new_recruit(hero_id())
	run.army[1] = Run.new_recruit(hero_id())
	run.army[2] = Run.new_recruit(hero_id())
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(2), "", -1, true), "Automatic absorption charges Harvester")
	check(run.cores.state.soul_pending == 1 and run.army_count() == 2, "During hold, queued hero is absent from donor roster")
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(1), "", -1, true) and run.army_count() == 1, "Later absorption still sees no queued donor")
	var summons := run.finish_absorption_session()
	check(summons.size() == 1 and summons[0]["class"] != K and run.army_count() == 2 and run.finish_absorption_session().is_empty(),
		"Finishing hold grants one eligible recruit exactly once")
	run.cores.state.soul_progress = 4
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(1)) and run.last_harvest.size() == 1, "Single absorption pays when its action finishes")
	run.cores.state.soul_pending = 1
	run.save_path = RUN_SAVE
	run.save()
	run = Run.new(run.profile, RUN_SAVE)
	check(run.cores.state.soul_progress == 0 and run.cores.state.soul_pending == 0 and run.army_count() == 3, "Reload ends interrupted hold and settles its queued summon")
	run = Run.new(run.profile, RUN_SAVE)
	check(run.army_count() == 3, "Queued summon is not duplicated after another reload")

func _automatic_screen() -> void:
	var screen := Screen.instantiate()
	var run := fresh(["soul"])
	run.cores.state.soul_progress = 4
	for slot in 3:
		run.army[slot] = Run.new_recruit(hero_id())
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	await process_frame
	screen.selected = 0
	screen.authorized_target = run.unit_key(0)
	screen.held_input = InputEventMouseButton.new()
	screen._begin_automatic()
	screen._advance_automatic()
	screen._advance_automatic()
	check(run.army_count() == 2 and run.cores.state.soul_pending == 1, "Campaign hold queues Harvester without creating a donor")
	screen._advance_automatic()
	check(run.army_count() == 2 and not screen.continuous and run.cores.state.soul_pending == 0,
		"Ending automatic absorption grants Harvester through the campaign UI")
	screen.queue_free()
	await process_frame

func _debug() -> void:
	var screen := Screen.instantiate()
	var regular := fresh()
	regular.save_path = RUN_SAVE
	regular.save()
	var regular_file := FileAccess.get_file_as_string(RUN_SAVE)
	screen.run = regular
	screen.profile = regular.profile
	root.add_child(screen)
	await process_frame
	var f8 := InputEventKey.new()
	f8.keycode = KEY_F8
	f8.pressed = true
	screen._unhandled_input(f8)
	check(screen.overlay != null and screen.run != regular and screen.run.save_path.is_empty() and screen.profile.path.is_empty(), "F8 opens isolated debug panel")
	if screen.core_debug != null:
		var options: Array = screen.overlay.find_children("*", "OptionButton", true, false)
		var socket: OptionButton = options[0]
		for index in socket.item_count:
			if socket.get_item_metadata(index) == "wild":
				socket.select(index)
				break
		var buttons: Array = screen.overlay.find_children("*", "Button", true, false)
		for item: Button in buttons:
			if item.text == "Force chance rolls to succeed":
				item.button_pressed = true
			elif item.text == "Apply and set board":
				item.pressed.emit()
				break
		check(screen.run.cores.equipped("wild") and screen.run.cores.definition("wild").parameters.chance == 1.0
			and screen.run.grid.size() == 9, "Debug panel equips an advanced core, forces its chance, and installs a test board")
		screen.run.gold = 42
		screen.run.save()
		screen.core_debug._restore()
	check(screen.run == regular and screen.run.gold == 10000 and FileAccess.get_file_as_string(RUN_SAVE) == regular_file, "Debug mutations never reach regular campaign saves")
	screen.queue_free()
	await process_frame
