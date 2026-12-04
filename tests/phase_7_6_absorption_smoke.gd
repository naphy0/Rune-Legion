extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func recruit(run: Run, kind: String, rarity: String) -> Dictionary:
	return Run.new_recruit(run.pools[kind + ":" + rarity][0])

func _run() -> void:
	var profile := Run.Profile.new("")
	var run := Run.new(profile, "", false)
	check(run.start_campaign("whispering_forest", "Easy"), "Start a campaign")
	var ids := {}
	var rarities := Run.Growth.RARITIES
	for kind: String in Run.CATALOG.classes:
		for index in rarities.size():
			var rarity: String = rarities[index]
			run.army[0] = recruit(run, "Knight", "N")
			run.army[1] = recruit(run, kind, rarity)
			var offered := run.native_imprint(run.army[1])
			ids[offered] = true
			var preview := run.preview_absorption(run.unit_key(0), run.unit_key(1))
			check(preview.gain == 1 and preview.conversion_gain == [2, 3, 4, 6, 9][index], "Fresh transfer and conversion for " + kind + ":" + rarity)
			var hero := run.hero_at(1)
			check(hero.level == 1 and not hero.combat_effects.is_empty() and Run.Growth.DATA.imprints[offered].rarity == rarity,
				"Native effect reaches combat for " + kind + ":" + rarity)
	check(ids.size() == 30, "All native identities are distinct")
	check(is_equal_approx(Run.Growth.level_growth(31).hp, 1.4425), "HP growth changes after level 30")
	check(is_equal_approx(Run.Growth.level_growth(31).attack, 1.295), "Attack growth changes after level 30")
	check(is_equal_approx(Run.Growth.level_growth(201).speed - Run.Growth.level_growth(200).speed, 0.0005), "Attack speed growth changes after level 200")
	for rarity: String in rarities:
		run.army[0] = recruit(run, "Knight", rarity)
		var key := run.unit_key(0)
		var native := run.native_imprint(run.army[0])
		var gates: Array = Run.Growth.DATA.promotion_levels[rarity]
		run.army[0].absorb_lv = int(gates[0]) - 1
		check(run.promotion_options(0).is_empty(), rarity + " threshold respects rarity")
		run.army[0].absorb_lv = int(gates[1]) + 1
		check(run.promotion_options(0).size() == 2 and run.choose_promotion(key, 0, 1), "First branch is still required")
		check(run.promotion_options(0).size() == 1 and run.choose_promotion(key, 1, 1), "Final evolution follows the chosen branch")
		check(run.hero_at(0).stars == 3 and run.hero_at(0).level == int(gates[1]) + 1 and run.hero_at(0).native_imprint == native,
			"Evolution retains level and native identity")

	run.army[0] = recruit(run, "Mage", "UR")
	run.army[0].absorb_lv = 35
	run.army[0].promotions = [0, 0]
	var target := run.unit_key(0)
	for rank in range(1, 6):
		run.army[1] = recruit(run, "Knight", "N")
		var donor := run.unit_key(1)
		var preview := run.preview_absorption(target, donor)
		check(preview.skill_options.size() == 1 and preview.skill_options[0].rank == rank, "One inherited slot upgrades to rank " + str(rank))
		check(run.confirm_absorption(target, donor, preview.offered) and run.army[0].imprints.size() == 1, "Transfer commits")
	run.army[1] = recruit(run, "Knight", "N")
	check(run.preview_absorption(target, run.unit_key(1)).skill_options.is_empty(), "Rank V permits conversion without duplicates")
	var effect := run.imprint_effect("forge_edge", 5)
	var battle := Battle.new(run, true)
	check(is_equal_approx(battle.units[0].modifiers.strike, effect.value), "Rank V reaches the combat solver")
	var attacker: Dictionary = battle.units[0]
	var enemy: Dictionary = battle.units.back()
	attacker.position = enemy.position
	attacker.cooldown = 0.0
	attacker.critical = 0
	enemy.hp = 100000.0
	enemy.max_hp = enemy.hp
	var full_health: float = enemy.hp
	battle._act(attacker, 0.0)
	var hit: float = full_health - enemy.hp
	enemy.hp = full_health
	attacker.cooldown = 0.0
	attacker.modifiers.erase("strike")
	battle._act(attacker, 0.0)
	check(hit > full_health - enemy.hp and full_health > enemy.hp, "Inherited Strike changes actual damage")
	run.army[0] = recruit(run, "Archer", "N")
	run.army[0].imprints = ["haste"]
	run.army[0].imprint_ranks = {"haste": 2}
	run.army[1] = recruit(run, "Tank", "SR")
	run.army[1].absorb_lv = 6
	run.army[1].imprints = ["rune_citadel", "volley"]
	run.army[1].imprint_ranks = {"rune_citadel": 2, "volley": 3}
	var weighted := run.preview_absorption(run.unit_key(0), run.unit_key(1))
	check(weighted.gain == 13 and weighted.conversion_gain == 16, "Weighted LV uses equipped rarity, rank and floor(LV/3)")
	check(weighted.skill_options.size() == 1 and weighted.skill_options[0].replace == 0, "Full inherited slots offer replacement")

	await _overflow()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 7.6: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _overflow() -> void:
	var path := "user://phase-76-%d.json" % Time.get_ticks_usec()
	var profile := Run.Profile.new("")
	var run := Run.new(profile, path, false)
	check(run.start_campaign("whispering_forest", "Easy"), "Start saved campaign")
	var outcome := run.spin(["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"])
	check(outcome.get("recruited", 0) >= 8 and run.army_count() >= 8 and not run.can_spin(), "Winning spin finishes and blocks further spins")
	var deployed := {}
	for slot in run.army.size():
		if not run.army[slot].is_empty():
			deployed[run.deployment_position(slot)] = true
	check(deployed.size() == run.army_count(), "Overflow recruits have distinct initial battlefield positions")
	var old := run.snapshot()
	old.version = 11
	for slot in old.army.size():
		var entry: Dictionary = old.army[slot]
		if not entry.is_empty():
			entry.erase("absorb_lv")
			entry.xp = 9
			if slot >= run.capacity:
				entry.erase("deployment")
	check(Run.Store.commit(path, old, run.saved_run).size() > 0, "Create an old-format reserve checkpoint")
	run = Run.new(profile, path, false)
	check(run.resumed_checkpoint and run.army_count() >= 8 and run.hero_at(7).level == 3, "Old reserves and XP migrate into deployed Absorb LV")
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	await process_frame
	screen.tutorial.replay()
	for id: String in screen.Tutorial.ids():
		screen.tutorial.resolve(id, true)
	screen._resume_campaign()
	check(screen.forced_absorption and screen.absorption_mode and not screen.wave_button.disabled, "Overflow activates absorption without blocking Fight")
	screen.wave_button.pressed.emit()
	check(screen.battle != null and screen.battle.survivors().size() == run.army_count(), "Battle uses the entire overflow army")
	var recovered := Run.new(profile, path, false)
	check(recovered.resumed_checkpoint and not recovered.battle_id.is_empty() and recovered.army_count() == run.army_count(), "Overflow battle recovers from checkpoint")
	var survivors: Dictionary = screen.battle.survivors()
	check(recovered.complete_battle(true, survivors, 1, 1, recovered.battle_id), "Overflow battle settles")
	recovered = Run.new(profile, path, false)
	check(recovered.wave == 2 and recovered.army_count() == run.army_count(), "Battle settlement persists overflow survivors")
	screen.queue_free()
	await process_frame
	var last: int = recovered.army.size() - 1
	for index in range(recovered.overflow() - 1):
		check(recovered.confirm_absorption(recovered.unit_key(index), recovered.unit_key(last)), "Resolve an overflow recruit")
		if not recovered.promotion_options(index).is_empty():
			check(recovered.choose_promotion(recovered.unit_key(index), 0, 0), "Resolve earned evolution during overflow")
		last = recovered.army.size() - 1
	var review_screen := Screen.instantiate()
	review_screen.run = recovered
	review_screen.profile = profile
	root.add_child(review_screen)
	await process_frame
	for id: String in review_screen.Tutorial.ids():
		review_screen.tutorial.resolve(id, true)
	review_screen._resume_campaign()
	# The legacy fixture can resume with multiple earned evolutions. Resolve the
	# mandatory choices before exercising the independent absorption controls.
	for step in recovered.army_count() * 2:
		var slot := recovered.next_promotion()
		if slot < 0:
			break
		var tier: int = recovered.army[slot].promotions.size()
		var branch: int = recovered.army[slot].promotions[0] if tier > 0 else 0
		review_screen._commit_promotion(recovered.unit_key(slot), tier, branch)
	check(recovered.next_promotion() < 0, "Finish queued evolutions before testing absorption")
	var target := recovered.unit_key(recovered.capacity - 1)
	var source := recovered.unit_key(last)
	var preview := recovered.preview_absorption(target, source)
	review_screen._drop_absorption(source, target)
	check(recovered.overflow() == 1 and review_screen.imprint_cancel.is_visible_in_tree(), "Preview leaves both heroes intact and offers Cancel")
	review_screen.imprint_cancel.pressed.emit()
	check(recovered.overflow() == 1 and review_screen.absorb_target.is_empty(), "Cancel leaves the donor intact")
	review_screen._drop_absorption(source, target)
	check("+%d LV" % preview.conversion_gain in review_screen.imprint_convert.text, "Conversion button shows the exact LV gain")
	review_screen.imprint_convert.pressed.emit()
	check(recovered.overflow() == 0 and not review_screen.forced_absorption and not review_screen.absorption_mode, "Resolving capacity ends forced Absorption Mode")
	review_screen.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
