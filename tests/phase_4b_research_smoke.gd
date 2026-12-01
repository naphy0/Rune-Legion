extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Research := preload("res://game/progression/permanent_research.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const PROFILE := "user://phase_4b_profile.json"
const SAVE := "user://phase_4b_run.json"
const MISS := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	clean()
	_ledger()
	_integration()
	_legacy()
	await _interface()
	clean()
	print("Phase 4B permanent research: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func clean() -> void:
	for path in [PROFILE, SAVE]:
		for suffix in ["", ".bak", ".recovery"]:
			DirAccess.remove_absolute(path + suffix)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func purchase_all(player: Profile) -> void:
	var remaining: Array = Research.DATA.nodes.keys()
	while not remaining.is_empty():
		var prior := remaining.size()
		for id: String in remaining.duplicate():
			if not player.research_blocker(id).is_empty():
				continue
			var node: Dictionary = Research.DATA.nodes[id]
			var committed := true
			for rank in int(node.levels):
				committed = player.buy_research(id) and committed
			check(committed and player.research_level(id) == int(node.levels), "Reach all ranks of " + id)
			remaining.erase(id)
		if remaining.size() == prior:
			check(false, "Unreachable research nodes: %s" % [remaining])
			return

func _ledger() -> void:
	var data := Research.DATA
	var counts := {}
	var coordinates := {}
	for id: String in data.nodes:
		var node: Dictionary = data.nodes[id]
		counts[node.branch] = int(counts.get(node.branch, 0)) + 1
		var key := "%s:%s" % [node.branch, node.position]
		check(not coordinates.has(key) and int(node.levels) in [1, 3, 5]
			and int(node.tier) in [1, 2, 3, 4, 5] and node.requires.all(func(parent): return data.nodes.has(parent)),
			"Valid registry row " + id)
		coordinates[key] = true
	check(counts == {"summoning": 20, "economy": 20, "army": 20, "engineering": 30, "combat": 20, "evolution": 20}, "Exactly 130 nodes")
	var player := Profile.new("")
	check(not player.buy_research("rare_fortune") and not player.buy_research("invalid"), "Funds and ID gate purchases")
	player.grant(20000)
	check(not player.buy_research("ssr_discovery") and not player.buy_research("core_socket_4"), "Rarity and socket prerequisite chains")
	check(Research.cost("rare_fortune", 0) == 5 and Research.cost("rare_fortune", 1) == 8 and Research.cost("rare_fortune", 4) == 26,
		"Level costs round up on the 1.5 multiplier")
	purchase_all(player)
	check(not player.buy_research("rare_fortune") and player.research_refund() == 10991 and player.crystals == 9009, "Max level and full-tree spend")
	player.research_ledger.retired_fixture = [19]
	player.crystals -= 19
	check(player.reset_research() and player.crystals == 20000 and not player.reset_research(), "Historical prices and retired IDs refund once")

func _integration() -> void:
	clean()
	var player := Profile.new("")
	player.grant(20000)
	purchase_all(player)
	var run := Run.new(player, SAVE)
	check(run.gold == 800 and run.lives == 7 and run.capacity == 10 and run.shop.state.essence == 250, "Starting economy and army totals")
	check(run.spins_remaining() == 9 and run.nudges_remaining() == 4 and run.spin_cost() == 85, "Spin and Nudge allowances plus discount")
	check(not player.buy_research("rare_fortune") and not player.reset_research() and not player.buy("gold"), "Active campaign locks permanent purchases and reset")
	var all := run.rarity_probabilities()
	check(is_equal_approx(all.reduce(func(a, b): return a + b, 0.0), 1.0)
		and all[4] > 0.0 and all[1] > 0.15 and is_equal_approx(run.symbol_probability(0), 0.20), "Unlocked rarities normalize and all max affinities preserve relative class proportions")
	run.cores.equip(0, "royal")
	check(run.rarity_probabilities()[4] > all[4], "Royal Rune composes with relative research")
	check(run.cores.state.unlocked == 8 and run.shop.state.unlocked == 8 and run.shop.state.stock.size() == 8, "Expanded sockets, relic slots and offers")
	check(is_equal_approx(run.cores.rules.rarity_weights.SSR, 6.5) and is_equal_approx(run.shop.rarity_weights.SSR, 6.5)
		and run.shop.price("flame_orb") == 45, "Higher-rarity weights and fixed price discount")
	check(run.cores.eligible("wild", run.stat_profile()) and not run.cores.eligible("endless", run.stat_profile()), "Researched Cores retain equipped prerequisite rules")
	run.cores.equip(1, "cascade")
	check(run.cores.eligible("endless", run.stat_profile()), "Cascade enables researched Endless eligibility")
	check(run.cores.rules.milestones.map(func(v): return int(v)) == [5, 10, 15, 25, 32, 40, 55, 62, 70], "Additional milestones are sorted and unique")
	run.cores.state.paid = 5
	run.cores.create_offer(run.stat_profile(), run.rng)
	check(run.cores.state.offer.size() == 5, "Research expands Core choices to five")
	run.request_core_decline()
	run.confirm_core_decline()

	run.shop.state.slots[0] = {"id": "divine_barrier", "level": 1}
	run.shop.state.slots[1] = {"id": "meteor_stone", "level": 1}
	run.shop.state.slots[2] = {"id": "healing_spring", "level": 1}
	var knight: int = run.pools["Knight:N"][0]
	run.army[0] = Run.new_recruit(knight)
	run.army[1] = Run.new_recruit(knight)
	run.army[1].xp = 42
	run.army[1].promotions = [0]
	var xp := run.preview_absorption(run.unit_key(0), run.unit_key(1))
	check(xp.experience.accumulated == 42 and xp.gain == 51, "Research multiplies fresh XP only and preview includes the research bonus")
	var battle := Battle.new(run)
	check(is_equal_approx(battle.army_guard, 0.15) and is_equal_approx(battle.army_speed, 0.10)
		and is_equal_approx(battle.army_healing, 0.20), "Army bonuses reach the combat engine")
	check(is_equal_approx(battle.relics.value("shield"), 0.115) and is_equal_approx(battle.relics.meteor_due, 10.8)
		and is_equal_approx(battle.relics.value("meteor"), 1.15) and is_equal_approx(battle.relics.value("health_regeneration"), 0.0138),
		"Relic damage, shield, healing and cooldown masteries reach the combat engine")
	var hero := run.hero_at(0)
	check(hero == run.hero_at(0) and is_equal_approx(hero.combat_effects.strike, float(Run.Growth.DATA.imprints.forge_edge.value) * 1.15), "Imprint scaling and army stats do not compound on repeated reads")
	var opening_gold := run.gold
	var opening_essence: int = run.shop.state.essence
	check(run.complete_battle(true, {}, 1, 2, "research-wave")
		and run.gold == opening_gold + roundi(Run.BALANCE.wave_gold * 1.30)
		and run.shop.state.essence == opening_essence + 29 and is_equal_approx(run.crystal_fraction, 0.15),
		"Battle income uses the research snapshot including fractional Crystals")
	check(run.save(), "Save researched campaign")
	var frozen := run.research_snapshot.duplicate(true)
	player.research_ledger.clear() # Simulates a newer profile or a restored account backup.
	run = Run.new(player, SAVE)
	check(not run.unreadable_checkpoint and run.shop.state.stock.size() == 8 and run.capacity == 10
		and is_equal_approx(run.bonus("army_hp"), float(frozen.bonuses.army_hp)),
		"Reload retains the run snapshot even when permanent profile differs")
	run.wave = 5
	check(run.complete_battle(false, {}, 0) and not player.campaign_active, "Ending the campaign releases the research lock")
	run.start()
	check(run.capacity == 5 and run.shop.state.stock.size() == 6 and not run.rarity_unlocked(2), "A new campaign uses the current ledger")

func _legacy() -> void:
	clean()
	var player := Profile.new(PROFILE)
	player.grant(1000, 2)
	player.buy("gold")
	player.buy("rare")
	player.unlock_core("mirror")
	var run := Run.new(player, SAVE)
	var old := run.snapshot().duplicate(true)
	old.version = 5
	old.erase("research_snapshot")
	old.erase("crystal_fraction")
	DirAccess.remove_absolute(SAVE + ".recovery")
	DirAccess.remove_absolute(SAVE + ".bak")
	player._write_snapshot(SAVE, old)
	player = Profile.new(PROFILE)
	run = Run.new(player, SAVE)
	check(run.resumed_checkpoint and not run.unreadable_checkpoint and player.level("gold") == 1
		and is_equal_approx(run.rarity_probabilities()[1], 0.10) and run.cores.eligible("mirror", run.stat_profile()),
		"Legacy risks are avoided: currency, odds, and advanced Core unlocks are preserved")
	check(player.research_ledger.is_empty() and player.research_refund() == 0, "No unearned legacy refunds or new research")
	run.wave = 5
	run.complete_battle(false, {}, 0)
	player.buy_research("rare_fortune")
	var expected := player.crystals
	player = Profile.new(PROFILE)
	check(player.research_level("rare_fortune") == 1 and player.crystals == expected and player.research_refund() == 5, "Ledger and exact spend survive loading")

func _interface() -> void:
	var player := Profile.new("")
	player.grant(100)
	var run := Run.new(player, "", false)
	var screen := Screen.instantiate()
	screen.profile = player
	screen.run = run
	root.add_child(screen)
	await process_frame
	screen._main_menu()
	check(find_button(screen.overlay, "Permanent Research") != null, "Main menu exposes Permanent Research")
	screen._research()
	await process_frame
	var panel: RefCounted = screen.permanent_research
	check(screen.guide.visible and screen.guide.current.id == "research_tree", "Research opens contextual rune guide")
	check(panel.map.positions.size() == 20 and not panel.buy.disabled, "Summoning branch fits map and shows eligible root purchase")
	panel._filter("engineering")
	check(panel.map.positions.size() == 30, "Branch filter shows all Engineering nodes")
	panel._filter("")
	check(panel.map.positions.size() == 130, "All branches shows the full constellation")
	var prior_zoom: float = panel.map.zoom
	panel.map.zoom_by(1.25)
	check(panel.map.zoom > prior_zoom, "Zoom updates the map transform")
	panel._filter("summoning")
	await tap_node(panel.map, "affinity_knight")
	check(panel.selected == "affinity_knight", "A simulated touch selects a node on the map")
	await tap_node(panel.map, "rare_fortune")
	panel.buy.pressed.emit()
	check(player.research_level("rare_fortune") == 1 and not screen.guide.visible, "Purchasing a node advances research guidance")
	panel.reset.pressed.emit()
	var confirm := find_button(screen.overlay, "Confirm free reset")
	check(confirm != null and player.research_level("rare_fortune") == 1, "Reset preview waits for confirmation")
	if confirm != null:
		confirm.pressed.emit()
	check(player.research_level("rare_fortune") == 0 and player.crystals == 100, "Confirmed UI reset refunds exact spend")
	screen._new_run(1, "Easy")
	screen._research()
	check(screen.permanent_research.buy.disabled and screen.permanent_research.reset.disabled, "Active research map is inspectable and read-only")
	screen.queue_free()
	await process_frame

func find_button(parent: Control, label: String) -> Button:
	for node: Button in parent.find_children("*", "Button", true, false):
		if node.text == label:
			return node
	return null


func tap_node(map: Control, id: String) -> void:
	var local: Vector2 = map.positions[id] * map.zoom + map.offset
	var position := root.get_final_transform() * (map.get_global_transform_with_canvas() * local)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.window_id = root.get_window_id()
		event.position = position
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
