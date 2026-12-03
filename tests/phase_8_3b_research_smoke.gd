extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := Run.Profile
const Research := Profile.Research
const Campaign := Run.Campaign
var failures := 0

func _initialize() -> void:
	var player := _catalog()
	_effects(player)
	_discount_checkpoint(player)
	_rewards()
	_migration()
	print("Phase 8.3B research: %d failures" % failures)
	quit(failures)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _catalog() -> Profile:
	var player := Profile.new("")
	check(player.crystals == 1 and not player.research_discovered("summoning_rare_fortune_i"), "Fresh profile reveals only Awakening")
	check(player.buy_research("awakening") and player.crystals == 0 and player.research_discovered("summoning_rare_fortune_i"), "Awakening unlocks branch")
	check(not player.buy_research("awakening"), "Awakening is single purchase")
	check(not player.research_requirements("summoning_silver_discovery").is_empty(), "SR needs Forest Easy")
	var counts := {}
	var total := 0
	var shop: Array = Research.DATA.starting_shop.duplicate()
	var imprints: Array = Research.DATA.starting_imprints.duplicate()
	var cores: Array = Run.Cores.DEFINITIONS.keys().filter(func(id): return not Run.Cores.DEFINITIONS[id].get("locked", false))
	for id: String in Research.DATA.nodes:
		var node: Dictionary = Research.DATA.nodes[id]
		counts[node.branch] = counts.get(node.branch, 0) + 1
		total += int(node.cost)
		check(node.levels == 1 and node.cost > 0, "Single purchase and positive price: " + id)
		for parent: String in node.requires:
			check(Research.DATA.nodes.has(parent) and parent != id, "Valid prerequisite for " + id)
		match node.effect.type:
			"shop_unlock":
				shop.append_array(node.effect.key)
			"imprint_unlock":
				imprints.append_array(node.effect.key)
			"core_unlock":
				cores.append_array(node.effect.key)
	check(counts == {"": 1, "summoning": 16, "army": 12, "tactical": 35, "engineering": 20,
		"evolution": 18, "economy": 12, "slots": 10} and total == 5794, "124 nodes and exact cost total")
	check(shop.size() == 63 and _same_pool(shop, Run.Shop.DATA.relics.keys()), "All shop items accounted for once")
	check(cores.size() == 30 and _same_pool(cores, Run.Cores.DEFINITIONS.keys()), "All Cores accounted for once")
	check(imprints.size() == 12 and _same_pool(imprints, Run.Growth.summon_imprints), "All imprints accounted for once")
	player.crystals = 10000
	for chapter: String in Campaign.CHAPTERS:
		for mode: String in ["Easy", "Normal", "Hard"]:
			player.campaign_records[Campaign.key(chapter, mode)] = {"highest": Campaign.stage_limit(chapter, mode), "clears": 1}
	var purchased := true
	while purchased:
		purchased = false
		for id: String in Research.DATA.nodes:
			if player.buy_research(id):
				purchased = true
	check(player.research_ledger.size() == 122 and player.research_refund() == total - 200, "All available nodes purchasable through their graph")
	check(player.research_blocker("slots_jackpot_mastery_i").contains("no Gold"), "Missing jackpot Gold is explicit")
	return player

func _same_pool(actual: Array, expected: Array) -> bool:
	actual.sort()
	expected.sort()
	return actual == expected

func _effects(player: Profile) -> void:
	var starter := Run.new(Profile.new(""), "", false)
	check(starter.start_campaign("whispering_forest", "Easy"), "Start fresh campaign")
	check(starter.capacity == 5 and starter.lives == 3 and starter.gold == 700 and starter.shop.state.essence == 0, "Fresh economy")
	check(starter.shop.allowed.size() == 20 and starter.shop.rarity_weights.Rare == 15, "Starting pool and odds")
	for i in 20:
		for offer: Dictionary in starter.shop._roll_stock(i + 1, starter.run_id):
			check(offer.id in Research.DATA.starting_shop, "Offers exclude locked items")
	var stock: Array = starter.shop._roll_stock(1, starter.run_id)
	check(stock.size() == 3 and stock.all(func(offer): return starter.shop.definition(offer.id).rarity in ["Common", "Uncommon"]),
		"Empty Rare and Legendary groups normalize to valid offers")
	var jackpot := starter.spin(["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"])
	check(jackpot.recruited == 8 and starter.overflow() == 3 and not starter.can_spin(), "Locked jackpot still pays every line and overflow blocks next spin")
	check(jackpot.summons.all(func(unit): return unit.rarity in ["N", "R"] and not unit.guaranteed_ur), "Locked UR cannot come from jackpots")
	for entry: Dictionary in starter.army:
		check(entry.imprints.all(func(id): return id in Research.DATA.starting_imprints), "Random imprints respect starter unlocks")
	var run := Run.new(player, "", false)
	check(run.start_campaign("whispering_forest", "Easy"), "Start fully researched campaign")
	check(run.capacity == 8 and run.lives == 5 and run.gold == 875 and run.shop.state.essence == 2, "Research applies to starting capacity, lives, Gold and Essence")
	check(run.cores.state.unlocked == 8 and run.cores.rules.offer_size == 4 and 10 in run.cores.rules.milestones
		and run.stat_profile().core_unlocks.size() == 18, "Core sockets, pool, milestone and choices")
	check(run.shop.allowed.size() == 63 and run.shop.state.unlocked == 8 and run.shop.reroll_cost() == 1, "Shop tier, slots and reroll unlocks")
	check(is_equal_approx(run.shop.rarity_weights.Rare, 17.25) and is_equal_approx(run.shop.rarity_weights.Legendary, 6.0), "Exact tier-weight research")
	check(run.nudges_remaining() == 3 and run.spins_remaining() == 8 and run.spin_cost() == 90, "Reel research effects")
	check(run.rarity_unlocked(4) and is_equal_approx(run._rarity_weights()[4], 11.0), "UR decimal points and relative weight")
	check(run.bonus("absorb_levels") == 3 and is_equal_approx(run.bonus("conversion_levels_rate"), 0.10)
		and is_equal_approx(run.bonus("imprint_chance"), 0.06) and is_equal_approx(run.bonus("promoted_hp"), 0.05), "Absorption, conversion, imprints and promotion")
	check(run._payline_gold(10) == 11, "Payline Gold modifier")
	run.shop.state.essence = 0
	run.shop.state.stock = [{"id": "iron_gauntlet", "sold": false}]
	check(not run.buy_relic(0) and not run.shop.state.get("first_discount_used", false), "Failed purchase keeps discount")
	run.shop.state.essence = 20
	check(run.buy_relic(0) and run.shop.state.essence == 18, "First purchase discounted by exactly one")
	run.shop.state.stock[0].sold = false
	check(run.buy_relic(0) and run.shop.state.essence == 15, "Rank upgrade pays full price")
	check(run.shop.state.slots[0].invested == 5 and run.shop.refund(0) == 4, "80% refund uses recorded invested price")
	check(run.recycle_tactical_skill(0) and run.shop.state.essence == 19 and run.shop.purchase_price("iron_gauntlet") == 3,
		"Recycling consumes Essence and does not reset the discount")

func _discount_checkpoint(player: Profile) -> void:
	var path := "user://83b-shop-%d.json" % Time.get_ticks_usec()
	var run := Run.new(player, path, false)
	run.start_campaign("whispering_forest", "Easy")
	run.shop.state.stock = [{"id":"iron_gauntlet","sold":false}, {"id":"phoenix_egg","sold":false}, {"id":"tank_manual","sold":false}]
	check(run.buy_relic(0), "Save discounted purchase")
	var resumed := Run.new(player, path, false)
	check(resumed.resumed_checkpoint and resumed.shop.level("iron_gauntlet") == 1 and resumed.shop.state.slots[0].invested == 2
		and resumed.shop.purchase_price("phoenix_egg") == 10, "Checkpoint preserves discount use and actual investment")
	for suffix: String in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)

func _settle(run: Run, wave: int, won := true) -> bool:
	run.wave = wave
	if not run.begin_battle():
		return false
	var attempt := run.battle_id
	var completed := run.complete_battle(won, {}, 0, 0, attempt)
	var balance := run.profile.crystals
	check(run.complete_battle(won, {}, 0, 0, attempt) and run.profile.crystals == balance, "Repeated result does not pay twice")
	return completed

func _rewards() -> void:
	var player := Profile.new("")
	var run := Run.new(player, "", false)
	run.start_campaign("whispering_forest", "Easy")
	check(_settle(run, 1) and player.crystals == 1, "Ordinary wave awards zero")
	check(_settle(run, 5) and player.crystals == 2, "Judgment awards one")
	check(_settle(run, 10) and player.crystals == 22, "Final boss awards first-clear amount only")
	check(run.start_campaign("whispering_forest", "Normal"), "Easy clear unlocks Normal")
	check(_settle(run, 10) and player.crystals == 24, "Intermediate boss awards two")
	check(_settle(run, 20) and player.crystals == 54, "Normal completion pays 30")
	check(run.start_campaign("fallen_kingdom", "Easy"), "Forest Normal opens Fallen Kingdom")
	check(_settle(run, 5, false) and player.crystals == 54, "Terminal defeat pays no new Crystals")
	run.start_campaign("whispering_forest", "Easy")
	check(_settle(run, 10) and player.crystals == 62, "Repeat clear pays eight")
	player.campaign_records["abyssal_realm:Hard"] = {"highest": 30, "clears": 1}
	run.start_campaign(Campaign.ENDLESS, "Easy")
	check(_settle(run, 5) and player.crystals == 62, "Endless Elite is not a Crystal milestone")
	check(_settle(run, 10) and player.crystals == 67, "Endless wave 10 pays five")
	check(_settle(run, 20) and player.crystals == 77 and _settle(run, 60) and player.crystals == 102, "Endless rewards scale and cap at 25")
	run.start_campaign(Campaign.ENDLESS, "Easy")
	check(_settle(run, 10) and player.crystals == 107, "A separate Endless run has its own receipts")

func _migration() -> void:
	var prefix := "user://83b-smoke-%d" % Time.get_ticks_usec()
	var path := prefix + "-profile.json"
	var checkpoint := prefix + "-run.json"
	var old := Profile.new("")
	old.crystals = 30
	var previous := old._snapshot()
	previous.version = 6
	previous.research_ledger = {"awakening": [1], "rare_fortune": [17]}
	previous.campaign_records = {"whispering_forest:Easy": {"highest": 10, "clears": 1}}
	check(Run.Store.write(path, previous), "Write historical ledger")
	var legacy := Run.new(old, checkpoint, false)
	legacy.start_campaign("whispering_forest", "Easy")
	legacy._configure_research({"stage": 1, "levels": {}, "core_unlocks": [], "bonuses": {"capacity": 5, "absorb_levels": 2}})
	legacy.capacity = 10
	legacy.army.resize(10)
	legacy.army.fill({})
	legacy.army[9] = Run.new_recruit(legacy.pools["Knight:N"][0])
	check(legacy.save(), "Write old active checkpoint")
	var migrated := Profile.new(path)
	check(not migrated.unreadable and migrated.crystals == 48 and migrated.research_ledger.is_empty()
		and Campaign.cleared(migrated.campaign_records, "whispering_forest", "Easy"), "Refund actual historical payments and preserve records")
	check(Profile.new(path).crystals == 48, "Reload does not refund again")
	DirAccess.remove_absolute(path)
	var recovered := Profile.new(path)
	check(recovered.crystals == 48 and recovered.research_ledger.is_empty(), "Recovery copy survives an interrupted primary write")
	var resumed := Run.new(recovered, checkpoint, false)
	check(resumed.resumed_checkpoint and not resumed.redesigned() and resumed.capacity == 10 and not resumed.army[9].is_empty()
		and resumed.shop.allowed.is_empty() and resumed.bonus("absorb_levels") == 2, "Legacy run keeps original snapshot, army and shop")
	check(_settle(resumed, 1) and recovered.crystals == 49, "Legacy run preserves its old reward rule")
	for file: String in [path, checkpoint]:
		for suffix: String in ["", ".bak", ".recovery"]:
			if FileAccess.file_exists(file + suffix):
				DirAccess.remove_absolute(file + suffix)
