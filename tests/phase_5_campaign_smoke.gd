extends SceneTree

const Profile := preload("res://game/progression/profile.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Campaign := Run.Campaign
const FIRST := "whispering_forest"
const PROFILE_SAVE := "user://phase_5_profile.json"
const RUN_SAVE := "user://phase_5_run.json"
const BOARD := ["Knight", "Knight", "Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Mage"]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_clean()
	_campaign_progress()
	_combat()
	_recovery()
	_legacy()
	await _interface()
	_clean()
	print("Phase 5 campaign: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func _clean() -> void:
	for path in [PROFILE_SAVE, RUN_SAVE]:
		for suffix in ["", ".bak", ".recovery"]:
			DirAccess.remove_absolute(path + suffix)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func resolve(run: Run, victory: bool, essence := 2) -> bool:
	return run.begin_battle() and run.complete_battle(victory, {}, 1, essence, run.battle_id)

func _campaign_progress() -> void:
	var profile := Profile.new("")
	var run := Run.new(profile, "", false)
	check(not run.start_campaign(FIRST, "Hard") and not run.start_campaign(Campaign.CHAPTERS[1], "Normal"), "Only the first Normal chapter is initially available")
	check(not run.start_campaign(Campaign.ENDLESS, "Normal"), "Endless initially locked")
	profile.grant(300)
	profile.research_ledger["rare_fortune"] = [5]
	profile.unlock_core("mirror")
	profile.tutorial = {"completed": ["welcome"], "skipped": [], "encountered": []}
	check(run.start_campaign(FIRST, "Normal") and run.lives == 3 and run.wave_limit() == 30, "Normal starts with three lives and thirty waves")
	check(run.bonus("rarity_relative") > 0 or not run.research_snapshot.bonuses.is_empty(), "Permanent research is captured at the start")
	run.wave = 5
	check(run.wave_kind() == "Elite", "Elite every fifth wave")
	check(resolve(run, false) and run.active and run.lives == 2 and run.wave == 5, "Elite defeat loses a life and retains the wave")
	var essence: int = run.shop.state.essence
	check(resolve(run, false) and run.lives == 1 and run.shop.state.essence == essence, "Same-wave kills cannot farm Essence")
	check(resolve(run, false) and run.result == "Defeat" and not run.active and run.lives == 0 and profile.crystals == 300, "Third defeat ends the run and keeps permanent currency")
	check(profile.campaign_records["whispering_forest:Normal"].highest == 5, "A defeat records the highest wave attempted")
	profile.levels["lives"] = 1
	var expected_waves := [30, 35, 40, 45, 50]
	for index in Campaign.CHAPTERS.size():
		var chapter: String = Campaign.CHAPTERS[index]
		check(run.start_campaign(chapter, "Normal") and run.wave_limit() == expected_waves[index], "Normal clear unlocks chapter %d" % (index + 1))
		check(run.lives == 4 and run.gold == 450 and run.army_count() == 0 and run.cores.state.paid == 0
			and run.shop.state.essence == 100 and run.highest == 0 and run.spins == 0, "New campaign resets temporary progression")
		check(profile.core_unlocks == ["mirror"] and profile.tutorial.completed == ["welcome"], "Permanent unlocks and tutorial survive a new campaign")
		run.wave = 10
		check(run.wave_kind() == "Judgment", "Judgment replaces the wave 10 elite")
		run.wave = run.wave_limit()
		var before := profile.crystals
		check(run.wave_kind() == "Final Boss" and resolve(run, true) and run.result == "Victory", "Final boss takes precedence and settles victory")
		check(run.bonuses >= Campaign.clear_reward(chapter, "Normal", true) and profile.crystals == before + run.earned + run.bonuses, "First clear crystals are credited once")
		if index == 0:
			check(not run.start_campaign(chapter, "Nightmare") and run.start_campaign(chapter, "Hard"), "Normal unlocks Hard, while Nightmare waits for Hard")
			run.wave = run.wave_limit()
			check(resolve(run, true) and run.start_campaign(chapter, "Nightmare"), "Hard unlocks Nightmare")
			check(not run.modifier_id.is_empty(), "Nightmare has a visible encounter modifier")
			check(run.start_campaign(chapter, "Normal"), "Completed chapters are replayable")
			run.wave = run.wave_limit()
			check(resolve(run, true) and run.bonuses == 0 and run.earned == 42, "Repeat clear pays a repeat bonus without another first-clear payout")
	check(run.start_campaign(Campaign.ENDLESS, "Normal") and run.wave_limit() == 0, "Chapter 5 Normal unlocks Endless")
	var before := profile.crystals
	run.wave = 9
	check(resolve(run, true) and profile.crystals == before and run.wave_kind() == "Judgment", "Endless pays no Crystals between boss milestones")
	check(resolve(run, true) and run.wave == 11 and run.active and profile.crystals == before + 14, "Endless continues past a boss and credits its new milestone")
	check(run.start_campaign(Campaign.ENDLESS, "Normal"), "Endless restarts with fresh progress")
	run.wave = 10
	check(resolve(run, true) and profile.crystals == before + 14, "Restarting Endless cannot farm paid milestones")
	run.wave = 20
	check(resolve(run, true) and profile.crystals == before + 30, "A record-setting Endless boss credits its milestone")
	check(profile.campaign_records["endless:Normal"].highest == 20, "Endless personal best survives restarts")

func _combat() -> void:
	var run := Run.new(Profile.new(""), "", false)
	run.start_campaign(FIRST, "Normal")
	run.spin(BOARD)
	run.wave = run.wave_limit()
	run.begin_battle()
	var results := []
	for speed in [1, 2, 3]:
		var battle := Battle.new(run)
		while not battle.finished:
			for tick in speed:
				battle.advance(1.0 / 60.0)
		results.append([battle.elapsed, battle.victory, battle.kills, battle.essence_kills, battle.survivors(), battle.rng.state, battle.relic_rng.state])
	check(results[0] == results[1] and results[1] == results[2], "Fixed ticks produce identical outcomes and RNG at all speeds")
	for chapter: String in Campaign.CHAPTERS:
		run.chapter_id = chapter
		run.wave = run.wave_limit()
		var battle := Battle.new(run)
		var boss: Dictionary = battle.units[-1]
		var target: Dictionary = battle.units[0]
		boss.hp = boss.max_hp * 0.30
		battle.elapsed = 20.0
		battle._enemy_ability(boss)
		check(battle.ability_events.size() == 1 and boss.display_name == run.boss_definition().name, "Chapter boss announces a readable warning")
		battle.elapsed = 21.0
		battle._enemy_ability(boss)
		match boss.definition.ability:
			"regrow":
				check(boss.hp > boss.max_hp * 0.30 and battle.reinforcements.size() == 1, "Forest boss regenerates and summons")
			"curse":
				check(target.weakened_until > battle.elapsed and battle.reinforcements[0].display_name == "Undead Warrior", "King weakens the legion and summons undead")
			"sandstorm":
				check(boss.enemy_shield > 0 and target.hp < target.max_hp, "Pharaoh barriers and damages in an area")
			"freeze":
				check(target.freeze_until > battle.elapsed and target.chilled_until > target.freeze_until, "Dragon freezes then slows")
			"phase":
				check(boss.phase == 2 and boss.period < 0.7 and battle.reinforcements.size() == 1, "Emperor enters its final phase")
		for reinforcement in battle.reinforcements:
			var kills := battle.kills
			battle._damage(reinforcement, reinforcement.max_hp)
			check(battle.kills == kills and battle.essence_kills == 0, "Summoned enemies carry no payout")
	var battle := Battle.new(run)
	var enemy: Dictionary = battle.units[1]
	battle._damage(enemy, enemy.max_hp)
	var first_payout := battle.essence_kills
	var necromancer: Dictionary = battle._enemy(Campaign.DATA.archetypes.necromancer, 12, Vector2(800, 300), 100, 20, 10, 2)
	battle._cast(necromancer, {"ability": "revive", "radius": 0})
	check(enemy.hp > 0 and enemy.enemy_revived, "Necromancer performs a limited revival")
	battle._damage(enemy, enemy.max_hp)
	check(battle.essence_kills == first_payout and battle.kills == 1, "A revived enemy cannot pay twice")
	var roles: Array = Campaign.DATA.archetypes.keys()
	check(roles.size() == 10 and Campaign.DATA.modifiers.size() == 6, "Ten archetypes and six modifiers are configured")

func _recovery() -> void:
	_clean()
	var profile := Profile.new(PROFILE_SAVE)
	var run := Run.new(profile, RUN_SAVE, false)
	run.start_campaign(FIRST, "Normal")
	run.spin(BOARD)
	var uid := run.unit_key(0)
	var gold := run.gold
	var random_state := run.rng.state
	var paid: int = run.cores.state.paid
	FileAccess.open(RUN_SAVE, FileAccess.WRITE).store_string("{broken")
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	check(run.recovered_checkpoint and run.unit_key(0) == uid and run.gold == gold and run.cores.state.paid == paid
		and run.rng.state == random_state, "Corrupt primary recovers the committed spin and exact RNG without charging again")
	run.arrange(0, 2)
	check(run.begin_battle(), "Persist pre-battle checkpoint")
	var attempt := run.battle_id
	var seed_value := run.battle_seed
	var baseline := Battle.new(run)
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	var resumed := Battle.new(run)
	check(run.battle_id == attempt and run.battle_seed == seed_value and run.lives == 3 and run.unit_key(2) == uid
		and resumed.units == baseline.units and resumed.rng.state == baseline.rng.state
		and resumed.relic_rng.state == baseline.relic_rng.state and not run.can_spin(), "Interrupted battle restores exact formation, encounter and RNG without a life loss")
	check(run.complete_battle(false, {}, 1, 2, attempt) and run.lives == 2, "Commit defeat before returning to preparation")
	FileAccess.open(RUN_SAVE, FileAccess.WRITE).store_string("{}")
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	check(run.lives == 2 and run.battle_id.is_empty() and run.wave == 1, "Corrupt primary cannot revert a committed defeat")
	check(run.complete_battle(false, {}, 1, 2, attempt) and run.lives == 2, "Retrying the same settled attempt is idempotent")
	run.begin_battle()
	run.pending = {"victory": true, "survivors": {"2": 0.5}, "kills": 1, "essence_kills": 2, "attempt_id": run.battle_id}
	run.save()
	run.profile.credit_wave(run.run_id, 1, 1, 1, "", 0, FIRST, "Normal")
	FileAccess.open(PROFILE_SAVE, FileAccess.WRITE).store_string("null")
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	check(run.wave == 2 and run.profile.crystals == 1 and run.earned == 1, "Crash between permanent credit and campaign settlement replays only the pending campaign settlement")
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	check(run.wave == 2 and run.profile.crystals == 1 and run.earned == 1, "Reopening a settled wave does not grant rewards twice")
	run.begin_battle()
	var old_primary := FileAccess.get_file_as_string(RUN_SAVE)
	run.complete_battle(false, {}, 0, 0, run.battle_id)
	FileAccess.open(RUN_SAVE, FileAccess.WRITE).store_string(old_primary)
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	check(run.recovered_checkpoint and run.lives == 1, "A newer recovery revision wins over a valid but stale primary")

func _legacy() -> void:
	_clean()
	Profile.Store.write(PROFILE_SAVE, {"version": 1, "crystals": 88, "stage": 2, "levels": {}, "milestones": ["phase4_1_Easy_10"]})
	var profile := Profile.new(PROFILE_SAVE)
	var run := Run.new(profile, RUN_SAVE, false)
	run.start(2, "Easy")
	run.spin(BOARD)
	var legacy := run.snapshot().duplicate(true)
	legacy.version = 6
	for field in ["chapter_id", "modifier_id", "wave_essence", "rng_state", "battle_id", "battle_seed"]:
		legacy.erase(field)
	Profile.Store.write(RUN_SAVE, legacy)
	run = Run.new(Profile.new(PROFILE_SAVE), RUN_SAVE, false)
	check(run.resumed_checkpoint and run.stage == 2 and run.difficulty == "Easy" and run.army_count() == 1
		and run.profile.crystals == 88 and run.wave_limit() == 10, "Legacy campaign retains army, economy and schedule")
	check(Campaign.available(run.profile.campaign_records, Campaign.CHAPTERS[1], "Normal")
		and Campaign.available(run.profile.campaign_records, FIRST, "Hard"), "Legacy clear evidence unlocks equivalent chapters and difficulties")

func _interface() -> void:
	var run := Run.new(Profile.new(""), "", false)
	var screen := Screen.instantiate()
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	screen._main_menu()
	check(_button(screen.overlay, "Continue").disabled, "Main menu disables Continue without a save")
	screen._campaign()
	check(_button(screen.overlay, "Start campaign") != null and _button(screen.overlay, "Clear Whispering Forest on Normal").disabled, "Campaign map shows playable and locked chapters")
	screen._request_new_run(FIRST, "Normal")
	screen._main_menu()
	check(not _button(screen.overlay, "Continue").disabled, "Continue is prominent for active campaigns")
	var active_id := run.run_id
	screen._request_new_run(FIRST, "Normal")
	check(_button(screen.overlay, "Replace and Start") != null and run.run_id == active_id, "Replacing the active campaign requires confirmation")
	_button(screen.overlay, "Keep Current Campaign").pressed.emit()
	check(run.run_id == active_id and not is_instance_valid(screen.overlay), "Keeping the active campaign resumes the original save")
	run.spin(BOARD)
	screen._start_battle()
	screen._pause()
	var paused_at: float = screen.battle.elapsed
	screen._process(0.2)
	check(screen.battle.elapsed == paused_at, "Pause stops simulation ticks")
	screen._pause()
	for speed in [2, 3, 1]:
		screen._speed()
		check(screen.speed == speed, "Speed cycles through ×%d" % speed)
	screen.queue_free()
	await process_frame

func _button(parent: Control, caption: String) -> Button:
	for node: Button in parent.find_children("*", "Button", true, false):
		if node.text == caption:
			return node
	return null
