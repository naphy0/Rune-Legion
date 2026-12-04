extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_check")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _check() -> void:
	var level_one := Run.Growth.level_growth(1)
	var level_sixty := Run.Growth.level_growth(60)
	var level_sixty_one := Run.Growth.level_growth(61)
	_expect(level_one.hp == 1.0 and level_one.attack == 1.0 and level_one.defense == 1.0,
		"New recruit base stats stay intact")
	_expect(is_equal_approx(level_sixty.defense, 1.236) and level_sixty.defense == level_sixty_one.defense,
		"Defense growth caps at level 60")
	_expect(is_equal_approx(level_sixty_one.hp - level_sixty.hp, 0.0075)
		and is_equal_approx(level_sixty_one.attack - level_sixty.attack, 0.005),
		"After the cap, HP and Attack resume their original increments")
	for id: String in Run.Profile.Research.DATA.nodes:
		_expect(not Run.Profile.Research.bonuses({id: [Run.Profile.Research.cost(id)]}).is_empty(),
			"Research contributes to its snapshot: " + id)
	var profile := Run.Profile.new("")
	for chapter: String in Run.Campaign.CHAPTERS:
		for difficulty: String in Run.Campaign.MODES:
			profile.campaign_records[Run.Campaign.key(chapter, difficulty)] = {"highest": 1, "clears": 0}
	var run := Run.new(profile, "", false)
	for chapter: String in Run.Campaign.CHAPTERS:
		for difficulty: String in Run.Campaign.MODES:
			_expect(run.start_campaign(chapter, difficulty), "Start " + chapter + " " + difficulty)
			run.wave = run.wave_limit()
			run.modifier_id = "arcane_storm"
			var local := chapter == "abyssal_realm" and difficulty == "Nightmare"
			_expect(is_equal_approx(run.modifier("magic"), 0.15 if local else 0.30), "Only Abyssal Nightmare modifies Arcane Storm")
			var battle := Battle.new(run)
			_expect(not battle.units.is_empty() and battle.units.back().boss
				and battle.units.all(func(unit): return unit.hp > 0.0 and unit.attack > 0.0),
				"Final encounter builds with positive stats")
			if local:
				_expect(battle.units.size() == 5, "Abyssal Nightmare final has four escorts")
				_expect(is_equal_approx(battle.units.back().attack, 574.67676), "Abyssal Emperor attack follows the authored candidate")
	print("Phase 8.3B.7.2 balance checks: %d failures" % failures)
	quit(failures)
