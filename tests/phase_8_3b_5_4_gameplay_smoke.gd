extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const MISS := ["Knight", "Archer", "Mage", "Tank", "Healer", "Knight", "Archer", "Mage", "Healer"]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _screen() -> Control:
	var profile := Run.Profile.new("")
	var run := Run.new(profile, "", false)
	run.start_campaign("whispering_forest", "Easy", true)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen.tutorial.skip_all()
	screen._resume_campaign()
	return screen

func _run() -> void:
	var screen := _screen()
	await _note(screen)
	screen.queue_free()
	await process_frame
	screen = _screen()
	_defeats(screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.5.4 gameplay: %d failures" % failures)
	quit(failures)

func _note(screen: Control) -> void:
	var run: Run = screen.run
	run.cores.state.offer = ["tricksters_note"]
	run.cores.state.milestone = 5
	screen.core_panel.show_offer()
	var button := screen.overlay.find_child("Offertricksters_note", true, false) as Button
	check(button != null, "Trickster's Note is selectable in the normal offer")
	if button == null:
		return
	button.pressed.emit()
	check(run.cores.equipped("tricksters_note"), "The offer button equips Trickster's Note")
	run.gold = 10000
	# Exercise the real spin presentation with a paid-spin counter at five.
	run.cores.state.paid = 4
	var before := run.spin(MISS)
	check(not before.is_empty() and before.initial.count(Run.Cores.WILD) == 0 and run.cores.state.paid == 5,
		"The fifth paid spin does not guarantee a Joker")
	var nudge := run.nudge(0)
	check(not nudge.is_empty() and run.cores.state.paid == 5, "A real Nudge leaves the paid counter alone")
	await screen._play_spin(MISS)
	check(not screen.rolling and not run.preparation_locked and run.cores.state.paid == 6,
		"The sixth paid spin completes the UI transaction")
	check(run.cores.notices.any(func(notice): return notice.id == "tricksters_note"),
		"The sixth paid spin activates the equipped Note")
	run.cores.state.paid = 11
	var twelfth := run.spin(MISS)
	check(not twelfth.is_empty() and twelfth.initial.count(Run.Cores.WILD) == 1
		and run.cores.state.paid == 12, "The twelfth paid spin also guarantees one Joker")

func _defeats(screen: Control) -> void:
	var run: Run = screen.run
	run.cores.equip(0, "tricksters_note")
	run.shop.state.slots[0] = {"id": "aegis_charm", "level": 1, "invested": 3}
	run.army[0].hp_ratio = 0.40
	run.gold = 1
	var wave := run.wave
	var lives := run.lives
	var roster := [run.unit_key(0), run.unit_key(1)]
	screen.wave_button.pressed.emit()
	var battle = screen.battle
	check(battle != null, "Fight starts the normal campaign battle")
	if battle == null:
		return
	battle._damage(battle.units[0], 1e6)
	battle.advance(0.016)
	check(not battle.finished and run.lives == lives, "Individual hero death spends no life")
	battle._damage(battle.units[1], 1e6)
	battle.advance(0.016)
	check(battle.finished and not battle.victory, "Army wipe produces one defeat")
	screen._settle()
	check(run.lives == lives - 1 and run.active and run.wave == wave, "One life spent and preparation retries the same wave")
	check(run.unit_key(0) == roster[0] and run.unit_key(1) == roster[1] and run.army[0].hp_ratio == 1.0
		and run.army[1].hp_ratio == 1.0, "The same eligible roster regroups at full health")
	check(run.shop.level("aegis_charm") == 1 and run.cores.equipped("tricksters_note")
		and run.gold >= run._stage_gold_floor(), "Retry keeps the loadout and gold top-up")
	var gold := run.gold
	check(screen.relic_finish_time > 0.1, "Combat has a visual tail while settlement is already committed")
	screen.relic_finish_time -= 0.1
	var finish_time: float = screen.relic_finish_time
	screen._settle()
	check(run.lives == lives - 1 and run.gold == gold and screen.relic_finish_time == finish_time,
		"A duplicate callback cannot deduct a life or resettle presentation")
	screen._finish_battle()
	screen._finish_battle()
	screen.wave_button.pressed.emit()
	check(screen.battle != null and screen.battle != battle and run.wave == wave and run.lives == lives - 1,
		"Fight starts a fresh attempt on the same wave after regrouping")
	for outcome in [[wave, 1, "Wave"], [5, 3, "Judgment"], [10, 3, "Boss"], [20, 3, "Final Boss"]]:
		var terminal := Run.new(Run.Profile.new(""), "", false)
		terminal.profile.campaign_records[Run.Campaign.key("whispering_forest", "Easy")] = {"highest": 10, "clears": 1}
		terminal.start_campaign("whispering_forest", "Normal")
		terminal.wave = outcome[0]
		terminal.lives = outcome[1]
		check(terminal.wave_kind() == outcome[2] and terminal.begin_battle(), "Open " + str(outcome))
		var attempt := terminal.battle_id
		check(terminal.complete_battle(false, {}, 0, 0, attempt)
			and terminal.result == "Defeat" and not terminal.active and terminal.lives == int(outcome[1]) - 1,
			"Terminal defeat rule for " + str(outcome))
