extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Cores := Run.Cores
const MISS := ["Knight", "Archer", "Mage", "Tank", "Healer", "Knight", "Archer", "Mage", "Healer"]
const WIN := ["Knight", "Knight", "Knight", "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"]
const FULL := ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"]
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func fixture(ids: Array = [], path := "") -> Run:
	var run := Run.new(Run.Profile.new(""), path, false)
	run.start_campaign("whispering_forest", "Easy")
	for index in ids.size():
		run.cores.equip(index, ids[index])
	run.gold = 10000
	run.capacity = 50
	run.army.resize(50)
	for index in run.army.size():
		if run.army[index] == null:
			run.army[index] = {}
	run.rng.seed = 181
	return run

func _initialize() -> void:
	var tally := {}
	var locked := 0
	for core: Dictionary in Cores.DEFINITIONS.values():
		tally[core.rarity] = tally.get(core.rarity, 0) + 1
		locked += int(core.get("locked", false))
	check(tally == {"Common": 12, "Rare": 16, "SR": 12, "SSR": 8} and locked == 26, "48 unique cores, 22 available")
	_jokers()
	_economy()
	_manual()
	_checkpoint()
	print("Phase 8.3B.1–B.3 Rune Cores: %d failures" % failures)
	quit(failures)

func _jokers() -> void:
	var run := fixture()
	var result := run.spin(FULL)
	check(result.recruited == 8 and result.bonus_essence == 4 and result.summons.back().rarity == "UR", "Paid jackpot grants eighth UR and four Essence")
	check(result.summons.slice(0, 7).all(func(hero): return hero.rarity in ["N", "R"]), "Ordinary rarity restrictions")
	for index in 100:
		check(Cores.WILD not in run.roll_grid(), "Natural generators exclude Joker")
	run = fixture(["joker_seed", "wild", "dark_note", "tricksters_note"])
	check(is_equal_approx(run.cores.joker_chance(), 0.035), "Additive 3.5 percent per cell")
	run.cores.state.paid = 5
	result = run.spin(FULL)
	check(result.initial.count(Cores.WILD) >= 2 and result.recruited > 8 and result.bonus_essence == 4, "Both guarantees activate and Wild adds summons without recursion")
	var board := FULL.duplicate()
	run.cores.place_jokers(board, [3], run.rng)
	check(board.slice(0, 3) == FULL.slice(0, 3), "Protected cells are untouched")
	run = fixture(["cycle_rune", "joker_candle", "jokers_blessing"])
	run.grid = FULL.duplicate()
	run.grid[1] = "Mage"
	run.cores.state.candle = 1
	var before := run.rng.state
	check(run.incoming_nudge(1) == Cores.WILD and run.rng.state == before, "Candle preview is nonmutating")
	result = run.nudge(1, false)
	# A downward Nudge moves the middle-column blocker to cell 4.
	check(run.grid[1] == Cores.WILD and run.cores.state.candle == -1 and run.grid[4] == "Mage", "Candle one-shot replacement and reel shift")
	run = fixture(["cycle_rune", "joker_candle", "jokers_blessing"])
	run.grid = FULL.duplicate()
	run.grid[7] = "Mage"
	run.cores.state.candle = 1
	result = run.nudge(1)
	check(result.recruited == 8 and result.bonus_essence == 4 and result.summons.back().guaranteed_ur, "Joker completes a Nudge jackpot")
	check(int(run.cores.state.uses.get("jokers_blessing", 0)) == 1, "Blessing consumes one wave use")
	check(run.nudge(1).is_empty(), "Spent Nudge cannot settle again")

func _economy() -> void:
	var run := fixture(["binding_nail", "rewind_clock", "foresight_lens", "golden_chalice"])
	var miss := run.spin(MISS)
	check(miss.recruited == 0 and run.cores.state.bound.size() == 2 and run.cores.state.foresight and run.spin_cost() == run.base_spin_cost() - 25, "Failed spin binds symbols, exposes Foresight and primes Rewind")
	var preview := run.incoming_nudge(0)
	var state := run.rng.state
	check(preview == run.incoming_nudge(0) and state == run.rng.state, "Foresight peeks without consuming RNG")
	run.nudge(0)
	check(run.grid[0] == preview, "Foresight matches actual incoming symbol")
	var bound: Dictionary = run.cores.state.bound.duplicate()
	var win := run.spin(WIN)
	for cell: String in bound:
		check(win.initial[int(cell)] == bound[cell], "Held symbol survives next paid spin")
	run = fixture(["golden_chalice", "merchant_purse", "essence_leaf"])
	run.cores.dispatch(Cores.Event.ABSORPTION_COMPLETED, {"class": "Knight"})
	check(run.spin_cost() == roundi(run.base_spin_cost() * 0.5), "Essence Leaf halves next price")
	run.spin(WIN)
	check(not run.cores.state.leaf and run.cores.state.chalice == 100, "Discount is consumed and Chalice credits paid win")
	var gold := run.gold
	check(run.begin_battle() and run.gold == gold + 100 and run.begin_battle() and run.gold == gold + 100, "Chalice settles once")
	var peer := fixture()
	peer.spin(WIN)
	peer.begin_battle()
	var before_victory := run.gold
	var peer_gold := peer.gold
	var remaining := run.spins_remaining()
	check(run.complete_battle(true, {}, 0, 0, run.battle_id) and peer.complete_battle(true, {}, 0, 0, peer.battle_id) and (run.gold - before_victory) - (peer.gold - peer_gold) == 20 * remaining, "Merchant pays exact unused-spin victory bonus")

func _manual() -> void:
	var run := fixture(["mercenary_contract", "tricksters_cube", "fortune_clover", "echo_lantern"])
	var options := run.mercenary_choices()
	var gold := run.gold
	check(options.size() == 3 and run.hire_mercenary(options[0]) and run.gold == gold - 200, "Hire one of three Common heroes")
	check(run.hire_mercenary(run.mercenary_choices()[0]) and run.mercenary_choices().is_empty() and not run.hire_mercenary("Knight"), "Two-contract limit")
	run.cores.state.clover = 0
	var result := run.spin(FULL)
	check(result.recruited == 11 and result.summons.filter(func(hero): return hero.extra).size() == 3, "Clover adds two, Echo adds one")
	run.grid = MISS.duplicate()
	var first: String = run.grid[3]
	result = run.rotate_core_section(0)
	check(not result.is_empty() and run.grid[0] == first and run.rotate_core_section(0).is_empty(), "Cube rotates clockwise once per wave")
	run = fixture(["mystic_torch", "golden_destiny", "cycle_rune"])
	run.cores.state.paid = 4
	result = run.spin(WIN)
	check(result.recruited >= 1 and result.recruited <= 8 and int(run.cores.state.uses.get("mystic_torch", 0)) == 1, "Mystic Torch resolves only fresh lines")
	run = fixture(["golden_destiny", "cycle_rune"])
	run.cores.state.paid = 4
	run.spin(MISS)
	check(run.cores.state.destiny >= 0, "Fifth paid spin creates a persistent Golden Destiny mark")
	check(run.request_core_decline() and run.confirm_core_decline(), "Settle fifth-spin Core offer before Nudging")
	run.cores.state.destiny = 0
	run.grid = FULL.duplicate()
	run.grid[8] = "Mage"
	var bottom: String = run.grid[6]
	run.rng.seed = 181
	result = run.nudge(0)
	check(run.grid[0] == bottom and run.cores.state.destiny == -1 and result.summons[0].rarity == "R", "Cycle retains the outgoing symbol and Golden Destiny uses the next unlocked tier")

func _checkpoint() -> void:
	var path := "user://core-expansion-smoke.json"
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
	var run := fixture(["golden_chalice"], path)
	run.cores.state.paid = 5
	run.cores.create_offer(run.stat_profile(), run.rng)
	run.cores.state.free_rerolls = 2
	run.cores.state.chalice = 200
	check(run.core_reroll_cost() == 0 and run.reroll_core_offer(), "First Core offer reroll is free")
	var random := run.rng.state
	var resumed := Run.new(Run.Profile.new(""), path, false)
	check(resumed.resumed_checkpoint and resumed.rng.state == random and resumed.cores.state.free_rerolls == 1 and resumed.cores.state.chalice == 200, "Checkpoint preserves RNG and Core state")
	check(resumed.reroll_core_offer() and resumed.core_reroll_cost() == 5, "Second free reroll preserves initial paid price")
	resumed.shop.state.essence = 20
	check(resumed.reroll_core_offer() and not resumed.reroll_core_offer() and resumed.shop.state.essence == 15, "Shared safety cap and paid price")
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
