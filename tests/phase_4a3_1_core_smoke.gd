extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const MISS := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]
const ONE := ["Knight", "Knight", "Knight", "Mage", "Tank", "Archer", "Healer", "Assassin", "Mage"]
const ALL := ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"]
const OVERLAP := ["Knight", "Knight", "Knight", "Knight", "Mage", "Tank", "Knight", "Tank", "Archer"]
const PATH := "user://phase_4a3_1_automated.json"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	_allowances()
	_rerolls()
	_guarantees()
	_cascades()
	_offers()
	_rollback_and_migration()
	_unequipped_and_research()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	print("Phase 4A.3.1 engine: %d checks, %d failure(s)" % [checks, failures])
	quit(int(failures > 0))

func fresh(ids: Array = [], path := "") -> Run:
	var run := Run.new(Profile.new(""), path)
	run.gold = 100000
	run.rng.seed = 641
	for index in ids.size():
		run.cores.equip(index, ids[index])
	return run

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func noticed(notices: Array, id: String) -> bool:
	return notices.any(func(entry): return entry.id == id and not entry.message.is_empty())

func _allowances() -> void:
	var run := fresh(["golden", "time", "precision"])
	check(run.spin_cost() == 85 and run.spins_remaining() == 7 and run.nudges_remaining() == 2, "Golden and Time combine and Precision adds a charge")
	check(noticed(run.cores.notices, "time") and noticed(run.cores.notices, "precision"), "Allowance grant notifications")
	var first := run.spin(MISS)
	check(run.spin_cost() == 128 and run.gold == 99915 and noticed(first.notices, "golden"), "Discount escalation and nearest integer pricing")
	check(not run.nudge(0).is_empty() and not run.nudge(1).is_empty() and run.nudge(2).is_empty(), "Exactly two nudges")
	check(run.cores.state.paid == 1 and run.cores.state.wave_paid == 1, "Nudges do not increment progress")
	run.spins = 6
	var extra := run.spin(MISS)
	check(not extra.is_empty() and run.spins_remaining() == 0, "Time supplies an actual seventh paid spin")
	run.cores.equip(1, "lucky")
	run.cores.equip(2, "echo")
	check(run.spins_remaining() == 0 and run.nudges_remaining() == 0, "Removing grant cores updates allowances")
	run.cores.equip(1, "time")
	run.cores.equip(2, "precision")
	check(run.spins_remaining() == 0 and run.nudges_remaining() == 0, "Reacquisition cannot replenish spent charges")
	run.cores.equip(0, "royal")
	check(run.spin_cost() == run.base_spin_cost(), "Removing a discount updates the displayed and charged cost")
	check(run.complete_battle(false, {}, 0) and run.wave == 1 and run.spins_remaining() == 6 and run.nudges_remaining() == 1, "A rematch resets base resources without repeating granted bonuses")
	check(run.complete_battle(true, {}, 0) and run.wave == 2 and run.spins_remaining() == 7 and run.nudges_remaining() == 2, "Next actual wave resets grant history")
	run.save_path = PATH
	check(run.save(), "Save grant history")
	var restored := Run.new(run.profile, PATH)
	check(restored.spins_remaining() == 7 and restored.nudges_remaining() == 2 and int(restored.cores.state.uses.precision) == 1, "Reloaded allowances are granted once")
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")

func _rerolls() -> void:
	var run := fresh(["echo", "fortune"])
	run.cores.state.wave_paid = 2
	var seeded := false
	for candidate in 1000:
		run.rng.seed = candidate
		if Run.winning_lines(run.roll_grid()).is_empty() and Run.winning_lines(run.roll_grid()).is_empty():
			run.rng.seed = candidate
			seeded = true
			break
	check(seeded, "Seed with two failed free boards")
	var outcome := run.spin(MISS)
	var retries: Array = outcome.frames.filter(func(frame): return frame.kind == "reroll")
	check(retries.size() == 3 and retries.map(func(frame): return frame.id) == ["echo", "fortune", "fortune"], "Echo resolves before Fortune, with two Fortune attempts")
	check(run.gold == 99900 and run.spins == 1 and run.cores.state.paid == 1 and run.cores.state.wave_paid == 3, "Free rolls do not charge or count")
	check(noticed(outcome.notices, "echo") and noticed(outcome.notices, "fortune"), "Both reroll cores notify")
	run.army.fill({})
	run.army.resize(run.capacity)
	outcome = run.spin(MISS)
	check(not noticed(outcome.notices, "echo") and not noticed(outcome.notices, "fortune"), "Wave limits survive later failed boards")
	run = fresh(["echo", "fortune"])
	run.cores.state.wave_paid = 2
	for candidate in 1000:
		run.rng.seed = candidate
		if not Run.winning_lines(run.roll_grid()).is_empty():
			run.rng.seed = candidate
			break
	outcome = run.spin(MISS)
	check(outcome.frames.filter(func(frame): return frame.kind == "reroll").size() == 1 and not noticed(outcome.notices, "fortune"), "Successful Echo prevents Fortune")
	run = fresh(["fortune"])
	outcome = run.spin(MISS)
	check(outcome.frames.size() == 1 and not noticed(outcome.notices, "fortune"), "Fortune ignores the first paid spin")
	run = fresh(["echo"])
	run.save_path = PATH
	outcome = run.spin(MISS)
	var restored := Run.new(run.profile, PATH)
	check(restored.cores.state.uses.get("echo") == 1, "Echo consumption persists")
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")

func _guarantees() -> void:
	var run := fresh(["blood", "thunder", "magnet", "royal"])
	run.army[0] = Run.new_recruit(_hero("Mage"))
	run.army[1] = Run.new_recruit(_hero("Archer"))
	run.army[1].absorb_lv = run.promotion_threshold(1)
	run.army[1].promotions.append(0)
	run.army[0].absorb_lv = 2
	var target := run.unit_key(0)
	var donor := run.unit_key(1)
	run.army[1].locked = true
	check(not run.confirm_absorption(target, donor) and run.cores.state.blood.is_empty(), "Invalid absorption does not prime Blood")
	run.army[1].locked = false
	check(run.confirm_absorption(target, donor) and run.cores.state.blood == "Archer" and noticed(run.cores.notices, "blood"), "Evolved source primes its base class")
	check(run.choose_promotion(target, 0, 0), "Resolve recipient promotion before continuing absorption")
	run.army[1] = Run.new_recruit(_hero("Tank"))
	check(run.confirm_absorption(target, run.unit_key(1)) and run.cores.state.blood == "Archer", "Later absorption preserves the first class")
	check(run.select_magnet("Knight") and is_equal_approx(run.symbol_probability(0), 30.0 / 110.0), "Class Magnet adjusts and normalizes relative class weight")
	var rarity := run.rarity_probabilities()
	check(is_equal_approx(rarity[1], 6.25 / 101.25) and rarity.slice(2) == [0.0, 0.0, 0.0], "Royal boosts Rare without unlocking other rarities")
	run.save_path = PATH
	check(run.save(), "Save pending Blood and Class Magnet choice")
	run = Run.new(run.profile, PATH)
	check(run.cores.state.blood == "Archer" and run.cores.state.magnet == "Knight", "Guarantee and selection restore")
	run.army.fill({})
	var result := run.spin(MISS)
	check(result.recruited == 1 and result.summons[0]["class"] == "Archer" and run.cores.state.blood.is_empty(), "Blood and Thunder share one guarantee and one resulting summon")
	for id in ["blood", "thunder", "magnet", "royal"]:
		check(noticed(result.notices, id), "Combined spin notifies: " + id)
	run.army.fill({})
	result = run.spin(MISS)
	check(result.recruited == 0 and not noticed(result.notices, "thunder"), "Second Thunder spin uses the supplied losing board")
	check(run.complete_battle(true, {}, 0), "Advance wave for guarantee reset")
	run.symbol_weights.fill(0)
	run.symbol_weights[Run.CATALOG.classes.find("Knight")] = 1
	result = run.spin(MISS)
	check(result.recruited > 0 and result.summons[0]["class"] == "Knight", "Thunder selects using the effective class distribution")
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	run = fresh(["blood"])
	run.cores.state.blood = "Mage"
	run.cores.state.uses.blood = 1
	run.cores.equip(0, "royal")
	run.cores.equip(0, "blood")
	check(run.cores.state.blood.is_empty() and run.cores.status("blood") == "Used this wave", "Replacing Blood discards its pending class and retains the consumed activation")
	run.cores.state.blood = "Mage"
	check(run.complete_battle(true, {}, 0) and run.cores.state.blood.is_empty() and run.cores.available("blood"), "Unused Blood expires and resets on the next wave")

func _hero(symbol: String) -> int:
	return Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == symbol and hero.rarity == "N")

func _cascades() -> void:
	var run := fresh()
	for line: Array in Run.LINES:
		var board := MISS.duplicate()
		for cell: int in line:
			board[cell] = "Healer"
		check(Run.winning_lines(board).has(line), "Line recognized: %s" % [line])
	var overlap := Run.winning_lines(OVERLAP)
	var refill := run.cascade_refill(OVERLAP, overlap)
	check(overlap.size() == 2 and refill.removed.size() == 5, "Overlapping lines remove shared symbols once")
	check(refill.board[4] == "Mage" and refill.board[7] == "Tank" and refill.board[5] == "Tank" and refill.board[8] == "Archer", "Gravity preserves stable column order")
	check(refill.origins == [-3, -1, -1, -2, 1, 1, -1, 2, 2], "Only empty slots are filled from above")
	run = fresh(["cascade", "twin", "lucky", "royal"])
	run.cores.rules = Run.Cores.DATA.duplicate(true)
	run.cores.rules.cores.twin.parameters.chance = 1.0
	run.symbol_weights.fill(0)
	run.symbol_weights[Run.CATALOG.classes.find("Knight")] = 1
	var result := run.spin(ALL)
	var stages: Array = result.frames.filter(func(frame): return frame.kind == "resolve")
	check(stages.size() == 4 and result.refills == 3 and stages[3].lines.size() == 8, "Three refills, including evaluation of final board")
	check(result.recruited == 64 and stages.all(func(frame): return frame.summons.size() == 16), "Cascade and Twin pay each line once and each Twin summons exactly once")
	check(run.gold == 100220 and run.spins == 1 and run.cores.state.paid == 1, "Cascade and Lucky pay 32 line rewards against one paid spin")
	check(run.overflow() == 59 and run.army_count() == 64 and not run.can_spin(), "All overflow is retained and the next spin is blocked")
	var ids := {}
	for member in run.army:
		ids[member.uid] = true
	check(ids.size() == 64, "Every summon is a unique army instance")
	check(result.summons.all(func(hero): return hero.guaranteed_ur or hero.basis_points in [9383, 617]), "Cascade uses Royal odds for regular and Twin summons")
	check(noticed(result.notices, "cascade") and noticed(result.notices, "twin") and noticed(result.notices, "lucky"), "Cascade and line activations are reported")
	run.save_path = PATH
	check(run.save(), "Save completed cascade")
	var restored := Run.new(run.profile, PATH)
	check(restored.army_count() == 64 and restored.gold == 100220 and restored.cores.state.paid == 1, "Reload does not replay any summons or payouts")
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")

	run = fresh(["cascade", "magnet"])
	run.select_magnet("Knight")
	var test_rng := RandomNumberGenerator.new()
	var modified := run.symbol_weights.duplicate()
	modified[Run.CATALOG.classes.find("Knight")] *= 1.5
	for seed_value in 32:
		run.rng.seed = seed_value
		test_rng.seed = seed_value
		var expected := ALL.duplicate()
		for column in 3:
			for row in range(2, -1, -1):
				expected[row * 3 + column] = Run.CATALOG.classes[test_rng.rand_weighted(modified)]
		refill = run.cascade_refill(ALL, Run.winning_lines(ALL))
		check(refill.board == expected, "Cascade refill uses Class Magnet weights for all empty positions")
	result = run.spin(MISS)
	check(result.refills == 0 and result.recruited == 0, "A losing paid spin never cascades")
	var ended_on_miss := false
	for seed_value in 50:
		run = fresh(["cascade"])
		run.rng.seed = seed_value
		result = run.spin(ONE)
		if result.refills == 1 and result.lines.is_empty():
			ended_on_miss = result.recruited == 1
			break
	check(ended_on_miss, "A losing refill stops the chain after the initial reward")
	run = fresh(["cascade", "lucky", "precision"])
	run.grid = ALL.duplicate()
	run.cores.state.jackpot_paid = true
	result = run.nudge(0)
	check(result.recruited == 6 and run.gold == 100060 and run.cores.state.paid == 0, "Nudge resolves line effects but never cascades or counts toward milestones")
	run.army.fill({})
	run.army.resize(run.capacity)
	result = run.nudge(0)
	check(result.recruited == 6 and run.gold == 100120, "Each Nudge pays only matches touching its reel")

func _offers() -> void:
	var run := fresh()
	check(run.cores.state.unlocked == 4 and run.cores.state.sockets.size() == 8 and run.cores.state.sockets.count("") == 8, "Four unlocked sockets and no starter core")
	for threshold in Run.Cores.DATA.milestones:
		while run.cores.state.paid < threshold:
			run.spins = 0
			run.stage_misses = 0
			run.spin(MISS)
			check(run.has_core_offer() == (run.cores.state.paid == threshold), "Milestone creates an offer at the exact paid spin")
		var seen := {}
		for id: String in run.cores.state.offer:
			seen[id] = true
			check(not run.cores.equipped(id), "Offer excludes currently equipped cores")
		check(seen.size() == 3 and run.cores.state.milestone == threshold, "Milestone gives three distinct choices")
		check(not run.can_spin() and not run.complete_battle(true, {}, 0), "Pending selection gates progression")
		if threshold == 5:
			var first_offer: Array = run.cores.state.offer.duplicate()
			run.save_path = PATH
			check(run.save(), "Save milestone offer")
			run = Run.new(run.profile, PATH)
			check(run.cores.state.offer == first_offer, "Offer survives reload in the same order")
		check(run.request_core_decline() and run.confirm_core_decline() and not run.confirm_core_decline(), "Explicit decline consumes one milestone")
		check(run.cores.state.receipts[str(int(threshold))] == "declined", "Decline receipt recorded")
	check(run.cores.next_milestone() == 0 and run.cores.state.receipts.size() == 6, "All six milestones settle once")
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")

	run = fresh()
	for id in ["golden", "time", "precision", "echo"]:
		_offer(run, id)
		check(run.choose_core(id) and run.cores.equipped(id), "Equip into an empty socket")
	for index in 4:
		var old: String = run.cores.state.sockets[index]
		var id: String = ["lucky", "royal", "magnet", "thunder"][index]
		_offer(run, id)
		check(run.choose_core(id) and run.choose_core_replacement(index) and run.cores.equipped(old), "Outgoing core remains pending confirmation")
		check(run.cancel_core_decision() and run.cores.state.incoming.is_empty() and run.cores.equipped(old), "Cancel returns to same offer")
		check(run.choose_core(id) and run.choose_core_replacement(index), "Can choose the same socket after cancel")
		if index == 0:
			run.save_path = PATH
			check(run.save(), "Save pending replacement confirmation")
			run = Run.new(run.profile, PATH)
			check(run.cores.state.replace == index and run.cores.state.incoming == id, "Reload restores replacement confirmation")
		check(run.confirm_core_replacement() and run.cores.state.sockets[index] == id and not run.cores.equipped(old), "Replace chosen socket and discard outgoing core")
		check(run.cores.eligible(old, run.profile), "Discarded core becomes eligible again")
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	run = fresh(["time", "precision", "echo", "golden"])
	run.spins = 6
	run.spin(MISS)
	run.army.fill({})
	run.army.resize(run.capacity)
	run.grid = MISS.duplicate()
	run.nudge(0)
	run.army.fill({})
	run.army.resize(run.capacity)
	run.nudge(0)
	for entry in [[0, "time", "royal"], [1, "precision", "lucky"], [2, "echo", "magnet"]]:
		_replace(run, entry[0], entry[2])
		_replace(run, entry[0], entry[1])
	check(run.spins_remaining() == 0 and run.nudges_remaining() == 0 and not run.cores.available("echo"), "Replacement and reacquisition preserve spent wave resources and effect limits")
	check(run.start() and run.cores.state.paid == 0 and run.cores.state.sockets.count("") == 8, "New campaign resets core state")

func _offer(run: Run, id: String) -> void:
	var threshold := run.cores.next_milestone()
	if threshold == 0:
		run.cores.state.receipts.clear()
		threshold = run.cores.next_milestone()
	run.cores.state.paid = threshold
	run.cores.state.milestone = threshold
	run.cores.state.offer = [id]

func _replace(run: Run, socket: int, id: String) -> void:
	_offer(run, id)
	check(run.choose_core(id) and run.choose_core_replacement(socket) and run.confirm_core_replacement(), "Replacement completes atomically")

func _rollback_and_migration() -> void:
	var run := fresh(["echo", "lucky", "cascade"])
	var before := run.snapshot().duplicate(true)
	var random_state := run.rng.state
	run.save_path = "user://missing_phase4a31_directory/failure.json"
	check(run.spin(MISS).is_empty() and run.save_failed, "Failed spin save returns no result")
	check(run.snapshot() == before and run.rng.state == random_state, "Failed save restores all spin state and RNG")
	run.save_path = PATH
	var legacy := run.snapshot().duplicate(true)
	legacy.erase("rune_cores")
	legacy.version = 2
	legacy.spins = 3
	legacy.nudged = true
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	check(run.profile._write_snapshot(PATH, legacy), "Write a version-two save fixture")
	var restored := Run.new(run.profile, PATH)
	check(not restored.unreadable_checkpoint and restored.cores.state.paid == 0 and restored.cores.state.wave_paid == 3 and restored.nudges_remaining() == 0,
		"Legacy migration preserves reliable wave progress and avoids inventing campaign progress")


func _unequipped_and_research() -> void:
	var run := fresh()
	var expected_odds: Array
	check(run.spin_cost() == 100 and run.spins_remaining() == 6 and run.nudges_remaining() == 1, "Unequipped resources use original values")
	check(is_equal_approx(run.symbol_probability(0), 0.2) and is_equal_approx(run.rarity_probabilities()[1], 0.05), "Unequipped probability modifiers leave original odds")
	var result := run.spin(MISS)
	check(result.recruited == 0 and result.frames.size() == 1 and result.notices.is_empty(), "Unequipped guarantees and rerolls do not resolve")
	result = run.spin(ONE)
	check(result.recruited == 1 and result.refills == 0 and result.notices.is_empty() and run.gold == 99750, "Unequipped line cores do not affect winnings")
	run.army[1] = Run.new_recruit(_hero("Mage"))
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(1)) and run.cores.state.blood.is_empty(), "Absorption cannot prime an unequipped Blood Rune")
	check(not run.select_magnet("Mage"), "Class choice requires an equipped Class Magnet")
	var researched := Profile.new("")
	researched.grant(1000, 2)
	var forest := Run.Campaign.key("whispering_forest", "Easy")
	researched.campaign_records[forest] = {"highest": Run.Campaign.stage_limit("whispering_forest", "Easy"), "clears": 1}
	check(researched.buy_research("awakening") and researched.buy_research("summoning_silver_discovery"), "Unlock SR through the current constellation")
	run = Run.new(researched, "")
	run.start_campaign("whispering_forest", "Easy")
	expected_odds = run.rarity_probabilities()
	run.cores.equip(0, "royal")
	var total := float(expected_odds[0]) + (1.0 - float(expected_odds[0])) * 1.25
	var actual := run.rarity_probabilities()
	check(is_equal_approx(actual[2], float(expected_odds[2]) * 1.25 / total) and actual[2] > 0.0 and actual[3] == 0.0,
		"Royal composes with unlocked SR research and keeps SSR locked")
	run.cores.equip(0, "echo")
	check(is_equal_approx(run.rarity_probabilities()[2], float(expected_odds[2])), "Removing Royal restores researched odds")
