extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := Run.Profile
const Research := Profile.Research
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Capture := "RL_ENDLESS_CAPTURE"
const EXPECTED := {"army_hp": .5, "army_attack": .5, "army_defense": .5, "army_speed": .2,
	"army_movement": .1, "army_healing": .25, "army_boss_damage": .25, "capacity": 3,
	"starting_lives": 2, "starting_gold": 350, "spins": 2, "nudges": 2, "spin_discount": .15, "absorb_levels": 3}

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _ledger(nodes: Dictionary) -> Dictionary:
	var ledger := {}
	for id: String in nodes:
		ledger[id] = [Research.cost(id)]
	return ledger

func _fixture_clear(run: Run, wave: int) -> void:
	# Fixture approach deliberately positions a run at a boundary and settles a test victory.
	run.wave = wave
	var started := run.begin_battle()
	_check(started, "Fixture begins wave %d" % wave)
	if not started:
		return
	var action := run.battle_id
	_check(run.complete_battle(true, {0: 1.0}, 1, 0, action), "Fixture settles wave %d" % wave)
	var crystals := run.profile.crystals
	_check(run.complete_battle(true, {0: 1.0}, 1, 0, action), "Settlement receipt remains valid")
	_check(run.profile.crystals == crystals, "Duplicate attempt does not add crystals")

func _capture(name: String) -> void:
	var directory := OS.get_environment(Capture)
	await process_frame
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(name + ".png"))

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var p := Profile.new("user://endless-test-profile.json")
	var run := Run.new(p, "user://endless-test-active.json", false)
	_check(Research.DATA.nodes.size() == 124 and Research.ENDLESS.nodes.size() == 64, "Stable constellation sizes")
	var normal := _ledger(Research.DATA.nodes)
	var endless := _ledger(Research.ENDLESS.nodes)
	var combined := normal.duplicate()
	combined.merge(endless)
	var normal_total := Research.bonuses(normal)
	var endless_total := Research.bonuses(endless)
	var totals := Research.bonuses(combined)
	for key: String in EXPECTED:
		var amount: float = EXPECTED[key]
		_check(is_equal_approx(normal_total.get(key, 0.0), amount), "Normal target: " + key)
		_check(is_equal_approx(endless_total.get(key, 0.0), amount), "Endless target: " + key)
		_check(is_equal_approx(totals.get(key, 0.0), amount * 2.0), "Additive total: " + key)
	_check(Run.Campaign.available({}, "endless", "Easy") and not Run.Campaign.available({}, "abyssal_realm", "Easy"), "Fresh Endless and existing Campaign gate")
	_check(run.start_campaign("endless", "Easy"), "Start Endless with fresh profile")
	run.army[0] = run.new_recruit(run.pools["Archer:N"][0])
	for index in 7:
		run.wave = (index + 1) * 10
		var expected: String = ["judgment", "forest_guardian", "cursed_king", "eternal_pharaoh",
			"frost_dragon", "abyssal_emperor", "judgment"][index]
		var encounter := Battle.new(run)
		var boss: Dictionary = encounter.units.back()
		_check(run.wave_kind() == "Judgment" and boss.boss and boss.art_id == expected and
			boss.definition == Run.Campaign.DATA.bosses[expected], "Endless Wave %d rotates boss and ability" % run.wave)
		if index == 4:
			_check(run.save(), "Save wave 50 before a Frost Dragon fight")
			var resumed := Run.new(p, run.save_path, false)
			_check(resumed.resumed_checkpoint and Battle.new(resumed).units.back().art_id == expected,
				"Checkpoint restores the same boss")
	run.wave = 5
	_check(run.wave_kind() == "Elite" and not Battle.new(run).units.back().boss, "Endless five-wave elites unchanged")
	run.wave = 1
	_check(run.save(), "Persist fixture army")
	for milestone in range(5, 51, 5):
		_fixture_clear(run, milestone)
		if milestone == 40:
			_check(p.crystals == 101, "100 milestone crystals by Wave 40")
	_check(p.crystals == 141 and p.endless_highest_clear() == 50, "140 milestone crystals by Wave 50")
	_check(run.milestone_pending() and not run.begin_battle(), "Wave 51 pauses for checkpoint decision")
	var saved_gold := run.gold
	var saved_essence: int = run.shop.state.essence
	var saved_unit := run.unit_key(0)
	var saved_lives := run.lives
	var saved_position := run.deployment_position(0)
	_check(run.decide_milestone(true) and run.saved_milestone().wave == 51, "Save Wave 51 separately")
	_check(run.start_campaign("endless", "Easy") and run.wave == 1 and run.saved_milestone().wave == 51, "Start over preserves milestone")
	run.army[0] = run.new_recruit(run.pools["Archer:N"][0])
	for milestone in range(5, 41, 5):
		_fixture_clear(run, milestone)
	_check(p.crystals == 241, "A second attempt receives its own 100 crystals")
	run.lives = 1
	var battle_started := run.begin_battle()
	_check(battle_started and run.complete_battle(false, {}, 0, 0, run.battle_id) and p.crystals == 241, "Defeat keeps earned crystals")
	_check(run.saved_milestone().wave == 51 and p.endless_highest_clear() == 50, "Defeat preserves checkpoint and cleared-wave record")
	_check(p.buy_research("awakening") and p.buy_research("endless_hp_01") and p.buy_research("endless_hp_02"), "Shared currency buys both trees")
	_check(not p.buy_research("endless_hp_07"), "Endless tier prerequisites")
	var old_purchase: Array = p.research_ledger["awakening"].duplicate()
	var before := p._snapshot()
	p.research_ledger["endless_lives_01"] = [35]
	p.research_ledger["endless_capacity_01"] = [20]
	p.research_ledger["endless_discount_01"] = [10]
	_check(p._commit(before), "Persist fixture current upgrades")
	var loaded := Profile.new(p.path)
	_check(int(loaded.research_ledger.get("awakening", [0])[0]) == int(old_purchase[0]) and loaded.research_level("endless_hp_02") == 1, "Normal purchases and Endless nodes reload")
	var crystals := p.crystals
	_check(run.restore_milestone() and not run.milestone_pending() and run.wave == 51, "Restore skips a second checkpoint request")
	_check(run.unit_key(0) == saved_unit and run.deployment_position(0).is_equal_approx(saved_position), "Stable army identity and deployment")
	_check(run.gold == saved_gold and run.shop.state.essence == saved_essence and run.lives == saved_lives + 1 and run.capacity == 6, "Preserve resources, apply latest capacity and life delta")
	_check(is_equal_approx(run.bonus("army_hp"), .10) and is_equal_approx(run.bonus("spin_discount"), .03), "Apply latest research snapshot")
	var identity := run.run_id
	_check(run.restore_milestone() and run.run_id != identity and run.lives == saved_lives + 1 and p.crystals == crystals, "Repeated restore is immutable and cannot collect rewards")
	_fixture_clear(run, 100)
	_check(run.milestone_pending() and run.decide_milestone(true), "Wave 101 offers a new save")
	_check(run.start_campaign("endless", "Easy"), "Restart for lower-wave fixture")
	run.army[0] = run.new_recruit(run.pools["Archer:N"][0])
	_fixture_clear(run, 50)
	_check(not run.decide_milestone(true) and run.saved_milestone().wave == 101, "Lower milestone requires separate confirmation")
	_check(run.decide_milestone(false) and run.saved_milestone().wave == 101, "Skipping leaves higher milestone intact")
	_fixture_clear(run, 150)
	_check(run.milestone_pending() and run.decide_milestone(true), "Wave 151 raises checkpoint")
	# Checkpoint recovery falls back to the committed recovery copy.
	DirAccess.remove_absolute(Run.milestone_path(run.save_path))
	_check(run.saved_milestone().wave == 151, "Recover saved milestone after missing primary")
	_check(run.start_campaign("endless", "Easy"), "Begin lower-wave overwrite fixture")
	run.army[0] = run.new_recruit(run.pools["Archer:N"][0])
	_fixture_clear(run, 50)
	_check(run.decide_milestone(true, true) and run.saved_milestone().wave == 51, "Explicitly replace higher checkpoint")
	var motion := Battle.CombatAnimation
	var sent := {"art_id": "judgment", "friendly": false, "kind": "Tank", "hp": 100, "slot": 0,
		"visual_hit_at": 2.0, "visual_action_at": 1.65, "visual_action": "melee"}
	_check(motion.state(sent, 2.0) == "hit", "Judgment's authored hit reaction is restored")
	var actor: String = motion.enemy_actor("judgment")
	for clip: String in ["idle", "walk", "normal_attack", "special_attack", "hit"]:
		_check(motion.sample(actor, clip, 0.0).get("faces_left", false),
			"Judgment uses the same source orientation for " + clip)
	var campaign := Run.new(Profile.new(""), "", false)
	campaign.profile.research_ledger = combined
	_check(campaign.start_campaign("whispering_forest", "Easy") and campaign.gold == 1400 and campaign.capacity == 11 and campaign.lives == 7, "Combined Campaign economy")
	_check(campaign.spins_remaining() == 10 and campaign.nudges_remaining() == 5 and campaign.spin_cost() == 70, "Combined spins, nudges and discount")
	campaign.wave = 5
	_check(Battle.new(campaign).units.back().art_id == "judgment", "Campaign Judgment remains Sentinel")
	campaign.wave = campaign.wave_limit()
	_check(Battle.new(campaign).units.back().art_id == "forest_guardian", "Campaign final boss remains Guardian")
	campaign.wave = 1
	var max_endless := Run.new(Profile.new(""), "", false)
	max_endless.profile.research_ledger = combined
	_check(max_endless.start_campaign("endless", "Easy") and max_endless.capacity == 11 and max_endless.lives == 7 and max_endless.spin_cost() == 70, "Combined Endless strength with its own rules")
	_check(max_endless.gold == 1150 and max_endless.spins_remaining() == 9 and max_endless.nudges_remaining() == 5, "Endless retains its mode-specific starting economy")
	var fresh_run := Run.new(Profile.new(""), "", false)
	fresh_run.start_campaign("whispering_forest", "Easy", true)
	campaign.army[0] = campaign.new_recruit(campaign.pools["Knight:N"][0])
	fresh_run.army[1] = {}
	var hero := campaign.hero_at(0)
	var baseline := fresh_run.hero_at(0)
	_check(hero.hp == baseline.hp * 2 and hero.attack == baseline.attack * 2 and hero.defense == baseline.defense * 2, "Permanent HP, ATK and DEF multiply base once")
	var strong_battle := Battle.new(campaign)
	var fresh_battle := Battle.new(fresh_run)
	_check(is_equal_approx(strong_battle.units[0].motion, fresh_battle.units[0].motion * 1.20)
		and is_equal_approx(strong_battle.army_speed, .40) and is_equal_approx(strong_battle.army_boss_damage, .50)
		and is_equal_approx(strong_battle.army_healing, .50), "Battle consumes movement, haste, boss damage, and healing totals")
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = p
	root.add_child(screen)
	screen.tutorial.skip_all()
	screen._research()
	await _capture("normal-research")
	screen.permanent_research._switch(Research.ENDLESS)
	screen.permanent_research._select("endless_attack_03")
	await _capture("endless-research")
	screen._endless_entry()
	await _capture("endless-entry")
	_fixture_clear(run, 200)
	screen.refresh()
	screen._endless_milestone_prompt()
	await _capture("milestone-reached")
	screen._close()
	run.decide_milestone(false)
	screen._new_run("whispering_forest", "Easy")
	run.lives = 1
	var started := run.begin_battle()
	_check(started and run.complete_battle(false, {}, 0, 0, run.battle_id), "Campaign terminal defeat")
	screen.refresh()
	screen._results()
	await _capture("campaign-defeat")
	_check(is_instance_valid(screen.overlay) and screen.overlay.find_children("*", "Button", true, false).size() == 4, "Defeat offers all four routes")
	_press(screen, "Permanent Upgrades")
	_check(screen.permanent_research.return_to_defeat, "Defeat routes to research")
	_press(screen, "Back")
	_press(screen, "Play Endless")
	_check(_find_button(screen, "Continue from Wave 51") != null, "Defeat routes to Endless checkpoint entry")
	_press(screen, "Cancel")
	_check(_find_button(screen, "Try Again") != null, "Endless cancel returns to Campaign defeat")
	_press(screen, "Try Again")
	for _step in 90:
		if run.active:
			break
		await process_frame
	_check(run.active and run.chapter_id == "whispering_forest" and run.difficulty == "Easy", "Retry starts the same Campaign")
	screen._results()
	screen._main_menu()
	_check(not screen.battlefield_enabled, "Main Menu leaves the battlefield")
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await process_frame
	print("Phase 8.6C fixtures: %d failures" % failures)
	quit(failures)


func _find_button(screen: Control, caption: String) -> Button:
	for button: Button in screen.overlay.find_children("*", "Button", true, false):
		if button.text == caption:
			return button
	return null

func _press(screen: Control, caption: String) -> void:
	var button := _find_button(screen, caption)
	_check(button != null, "Visible route: " + caption)
	if button != null:
		button.pressed.emit()
