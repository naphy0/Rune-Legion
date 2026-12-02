extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const MISS := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var profile := Run.Profile.new("")
	var path := "user://economy-%d.json" % Time.get_ticks_usec()
	var run := Run.new(profile, path, false)
	var chapter: String = Run.Campaign.CHAPTERS[0]
	assert(run.start_campaign(chapter, "Easy", true))
	assert(run.gold == 700 and run.lives == 5 and run.capacity == 5 and run.army_count() == 2)
	assert(run.spins_remaining() == 6 and run.nudges_remaining() == 1)
	assert(Run.Campaign.stage_limit(chapter, "Easy") == 10)
	assert(Run.Campaign.stage_limit(chapter, "Normal") == 20)
	assert(Run.Campaign.stage_limit(chapter, "Hard") == 30)
	for price in [100, 150, 200, 250]:
		assert(run.spin_cost() == price and run.spin(MISS).recruited == 0)
	assert(run.gold == 0 and not run.can_spin() and run.losing_streak == 4)
	assert(run.begin_battle())
	var attempt := run.battle_id
	assert(run.complete_battle(false, {}, 0, 0, attempt))
	assert(run.wave == 1 and run.lives == 4 and run.gold == 700 and run.spins == 0 and profile.crystals == 1)
	assert(run.complete_battle(false, {}, 0, 0, attempt) and run.gold == 700 and run.lives == 4)

	run = Run.new(profile, path, false)
	assert(run.resumed_checkpoint and run.losing_streak == 4 and run.stage_misses == 0)
	for index in 3:
		var outcome := run.spin(MISS)
		assert(outcome.recruited == int(index == 2))
		if run.has_core_offer():
			assert(run.request_core_decline() and run.confirm_core_decline())
	assert(run.losing_streak == 0 and run.stage_misses == 2)
	# Checkpoint recovery of Stage 10 after nine cleared stages with no earlier payments.
	var previous := run.snapshot().duplicate(true)
	previous.wave = 10
	previous.highest = 9
	previous.gold = 50
	previous.rewarded_stages = 0
	previous.stage_misses = 1
	previous.spins = 1
	assert(not Run.Store.commit(path, previous, run.saved_run).is_empty())
	run = Run.new(profile, path, false)
	assert(run.wave_kind() == "Final Boss" and run.begin_battle())
	attempt = run.battle_id
	var pending := run.snapshot().duplicate(true)
	pending.pending = {"victory": false, "survivors": {}, "kills": 0, "essence_kills": 0, "attempt_id": attempt}
	assert(not Run.Store.commit(path, pending, run.saved_run).is_empty())
	run = Run.new(profile, path, false)
	assert(run.result == "Defeat" and run.gold == 650 and run.earned == 9 and run.bonuses == 1)
	var after := profile.crystals
	run = Run.new(profile, path, false)
	assert(run.resumed_checkpoint and run.result == "Defeat" and run.stage_misses == 0)
	assert(not Run.Store.commit(path, pending, run.saved_run).is_empty())
	run = Run.new(profile, path, false)
	assert(after == 11 and profile.crystals == after and run.gold == 650 and run.earned == 9)
	assert(not Run.Campaign.available(profile.campaign_records, chapter, "Normal"))

	var discounted_profile := Run.Profile.new("")
	discounted_profile.research_ledger = {"spin_discount_1": [3]}
	var discounted := Run.new(discounted_profile, "", false)
	assert(discounted.start_campaign(chapter, "Easy", true) and discounted._stage_gold_floor() == 666)
	discounted.gold = 0
	assert(discounted.begin_battle())
	assert(discounted.complete_battle(false, {}, 0, 0, discounted.battle_id) and discounted.gold == 666)

	var records := {Run.Campaign.key(chapter, "Easy"): {"clears": 1}}
	assert(Run.Campaign.available(records, chapter, "Normal"))
	assert(not Run.Campaign.discovered(records, Run.Campaign.CHAPTERS[1]))
	records[Run.Campaign.key(chapter, "Normal")] = {"clears": 1}
	assert(Run.Campaign.discovered(records, Run.Campaign.CHAPTERS[1]))
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
	print("Phase 7.7 economy: pricing, retry, persistent protection, terminal partial rewards, recovery and unlocks passed")
	quit()
