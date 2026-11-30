extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Display := preload("res://game/components/unit_display.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const Growth := Run.Growth
const CHECKPOINT := "user://phase_4a2_smoke.json"
const NO_LINES := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]

var checks := 0
var failures := 0
var capture_dir := ""

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	call_deferred("_run")

func _run() -> void:
	DirAccess.remove_absolute(CHECKPOINT)
	DirAccess.remove_absolute(CHECKPOINT + ".recovery")
	DirAccess.remove_absolute(CHECKPOINT + ".bak")
	var profile := Profile.new("")
	profile.grant(1000)
	profile.buy("capacity")
	var run := Run.new(profile, CHECKPOINT)
	for id in [15, 12, 28, 19, 21, 25, 12, 29]:
		var member := Run.new_recruit(id)
		var empty := run.army.find({})
		if empty < 0:
			run.army.append(member)
		else:
			run.army[empty] = member
	var screen := Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	var target := run.unit_key(0)
	var knight := run.unit_key(6)
	var tank := run.unit_key(7)
	run.army[0].stars = 2
	var original := run.hero_at(0)
	screen.refresh()
	check(run.army_count() == 8 and run.capacity == 6 and not run.can_spin() and screen.wave_button.disabled, "8/6 blocks spinning and battle")
	check(Run.CATALOG.heroes[14].role == "Spearman", "Scripted tutorial fixture uses the Rune Legion Spearman")
	check(screen.absorb_button.disabled and run.preview_absorption(target, target).is_empty(), "A target is required and self-absorption is rejected")

	await mouse(screen.field, Battle.formation(0))
	await mouse(screen.absorb_button)
	await capture("01-absorption-selection.png")
	check(screen.absorb_target == target and not screen.continuous and run.army_count() == 8, "Mouse selects the target and starts single absorption")
	await mouse(screen.formation_row.get_child(6))
	check(screen.growth_dialog and screen.source_key == knight and run.army_count() == 8, "Reserve source is highlighted and must be confirmed")
	var choice := screen.overlay.find_children("*", "OptionButton", true, false)[0] as OptionButton
	check(choice.item_count == 2 and choice.get_item_text(1).contains("Forge Edge"), "Knight offers its attack imprint")
	choice.select(1)
	choice.item_selected.emit(1)
	await capture("02-imprint-inheritance.png")
	await mouse(find_button(screen.overlay, "Absorb source"))
	check(run.army_count() == 7 and run.slot_for(knight) == -1 and run.unit_key(0) == target, "Single cross-class absorb consumes the source and preserves target")
	check(run.hero_at(0).attack > original.attack and run.hero_at(0).level == 2 and run.army[0].imprints == ["forge_edge"], "XP grows attack and stores inherited imprint")
	var recipient := run.hero_at(0)
	check(recipient.id == original.id and recipient["class"] == original["class"] and recipient.rarity == original.rarity
		and recipient.stars == original.stars and recipient.ability == original.ability, "Absorption preserves identity, rarity, class, stars, and base skill")
	check(not run.confirm_absorption(target, knight), "Repeated confirmation does not consume a replacement unit")

	await touch(screen.absorb_button, 0.60)
	check(screen.growth_dialog and find_button(screen.overlay, "Enable") != null and run.army_count() == 7,
		"Touch hold opens a single warning before consuming anything")
	await mouse(find_button(screen.overlay, "Enable"))
	await touch(screen.absorb_button, 0.90)
	check(screen.continuous and screen.source_key == tank and run.army_count() == 7,
		"Automatic absorption pauses for the reserve's imprint decision")
	await capture("03-continuous-absorption.png")
	choice = screen.overlay.find_children("*", "OptionButton", true, false)[0] as OptionButton
	check(choice.get_item_text(1).contains("Stone Rebuff replaces Forge Edge"), "A full imprint slot shows the imprint that will be replaced")
	check(not run.confirm_absorption(target, tank, "stone_rebuff"), "Full imprint slots require an explicit replacement")
	choice.select(1)
	choice.item_selected.emit(1)
	await mouse(find_button(screen.overlay, "Apply choice"))
	check(run.army_count() == 7 and not screen.continuous, "An imprint choice after release waits for another hold")
	await touch(screen.absorb_button, 0.90)
	check(run.army_count() == 6 and run.can_spin() and run.army[0].imprints == ["stone_rebuff"],
		"Next touch hold applies the chosen imprint without repeating the warning")
	screen._show_machine()
	check(run.can_spin() and not screen.spin_button.disabled, "Resolving overflow unlocks the foundry")
	check(not run.spin(NO_LINES).is_empty(), "A spin can actually run after overflow")
	screen._pick(0)

	var donor := run.unit_key(1)
	run.army[1].xp = Growth.xp_at(23)
	run.army[1].promotions = [0, 0]
	check(run.preview_absorption(target, donor).gain == int(run.army[1].xp) + 4, "Preview transfers configured source growth")
	await mouse(screen.absorb_button)
	await mouse(screen.formation_row.get_child(1))
	await mouse(find_button(screen.overlay, "Absorb source"))
	check(run.hero_at(0).level == 5 and run.promotion_options(0).size() == 2, "A large absorb pauses at the first promotion")
	await capture("04-promotion-options.png")
	var reopened := Run.new(profile, CHECKPOINT)
	check(reopened.unit_key(0) == target and reopened.slot_for(donor) == -1 and reopened.army[0].imprints == ["stone_rebuff"] and reopened.hero_at(0).level == 5, "Save restores XP, pending choice, and imprint without restoring the source")
	await mouse(find_button(screen.overlay, "Choose Briar Marksman"))
	check(run.hero_at(0).subclass == "Briar Marksman" and run.hero_at(0).level == 12 and run.promotion_options(0).size() == 2, "First choice updates subclass and surfaces next decision")
	await mouse(find_button(screen.overlay, "Choose Dusk Volley"))
	reopened = Run.new(profile, CHECKPOINT)
	check(reopened.hero_at(0).level > 12 and reopened.hero_at(0).subclass == "Dusk Volley" and reopened.army[0].promotions == [0, 1], "Sequential promotion choices and uncapped level persist")
	check(not reopened.confirm_absorption(target, donor) and not reopened.choose_promotion(target, 0, 0), "Replaying committed requests after reload cannot duplicate them")

	var restored_attacker := Battle.new(reopened).units[0]
	check(restored_attacker.modifiers.has("push") and restored_attacker.modifiers.has("range") and restored_attacker.modifiers.has("chain"),
		"Restored imprints and both promotions reach the combat model")
	effect_checks()
	promotion_checks()
	promotion_outcomes()
	save_failure_checks()
	root.remove_child(screen)
	screen.queue_free()
	await appearance_checks()
	await automatic_hold_checks()
	await rarity_experience_checks()
	await battle_recovery_checks()
	DirAccess.remove_absolute(CHECKPOINT)
	DirAccess.remove_absolute(CHECKPOINT + ".recovery")
	DirAccess.remove_absolute(CHECKPOINT + ".bak")
	print("Phase 4A.2 smoke test: %d checks, %d failure(s)" % [checks, failures])
	quit(int(failures > 0))

func appearance_checks() -> void:
	var profile := Profile.new("")
	profile.stage = 3
	profile.levels = {"capacity": 1, "rare": 1, "sr": 1, "ssr": 1, "ur": 1, "ur_chance": 1}
	var run := Run.new(profile, "")
	var screen := Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	var weights := profile.odds()
	var all_knights := ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"]
	run.rng.seed = 42
	var outcome := run.spin(all_knights)
	screen._show_recruits(outcome)
	check(outcome.summons.size() == 8 and screen.summon_rows.get_child_count() == 8 and screen.summon_panel.visible,
		"All eight winning lines display a result")
	for index in outcome.summons.size():
		var result: Dictionary = outcome.summons[index]
		var labels: VBoxContainer = screen.summon_rows.get_child(index).get_child(1)
		var expected: int = weights[Run.CONFIG.rarities.find(result.rarity)]
		check(result.basis_points == expected and labels.get_child(0).text == "Knight"
			and labels.get_child(1).text.contains(Display.chance(expected)), "Summon entry uses the live basis points and class name")
	await capture("07-summon-results.png")
	run.start()
	var keys := {}
	var image := Sprites.ATLAS.get_image()
	var outline_sizes := []
	for index in Sprites.RARITIES.size():
		var rarity: String = Sprites.RARITIES[index]
		run.army[index] = Run.new_recruit(run.pools["Knight:" + rarity][0])
		keys[run.unit_key(index)] = true
		check(Display.unit_name(run.hero_at(index)) == "Knight", "Same-class units share their displayed name across rarities")
		var sprite := image.get_region(Rect2i(Sprites.region("Knight", "", rarity)))
		var outline := Color(Display.RARITIES[rarity][1])
		var colored := 0
		for y in sprite.get_height():
			for x in sprite.get_width():
				var pixel := sprite.get_pixel(x, y)
				if pixel.a > 0.04 and absf(pixel.r - outline.r) + absf(pixel.g - outline.g) + absf(pixel.b - outline.b) < 0.025:
					colored += 1
		outline_sizes.append(colored)
		check(colored > 0, "The baked %s silhouette contains its rarity color" % rarity)
	check(keys.size() == 5, "Same-class units keep five unique instance IDs")
	var sorted_sizes := outline_sizes.duplicate()
	sorted_sizes.sort()
	check(outline_sizes == sorted_sizes and outline_sizes[0] < outline_sizes[4], "Silhouette glow grows across rarity tiers")
	run.army[5] = Run.new_recruit(run.pools["Archer:SSR"][0])
	run.army.append(Run.new_recruit(run.pools["Mage:UR"][0]))
	screen.refresh()
	await mouse(screen.field, Battle.formation(4))
	check(screen.detail.text.contains("Ultra Rare (UR)") and screen.formation_row.get_child(6).icon != null,
		"Inspection identifies rarity separately and the reserve shows a silhouette sprite")
	await capture("05-mixed-rarity-formation.png")
	var target := run.unit_key(4)
	var source := run.unit_key(6)
	check(run.confirm_absorption(target, source) and run.hero_at(4).rarity == "UR",
		"The target retains its rarity when consuming a reserve")
	run.army[4].xp = Growth.xp_at(5)
	check(run.choose_promotion(target, 0, 0) and Display.unit_name(run.hero_at(4)) == "Oathwarden"
		and run.hero_at(4).rarity == "UR", "Promotion changes the display name while retaining rarity")
	screen.refresh()
	screen._start_battle()
	check(screen.battle != null and screen.battle.units[4].rarity == "UR" and screen.battle.units[4].display_name == "Oathwarden",
		"Combat receives the promoted display name and original rarity")
	if screen.battle != null:
		screen.paused = true
		screen.battle.advance(0.25)
		screen.field.queue_redraw()
		await capture("06-mixed-rarity-combat.png")
	root.remove_child(screen)
	screen.queue_free()

func automatic_hold_checks() -> void:
	var profile := Profile.new("")
	profile.levels.capacity = 1
	var run := Run.new(profile, "")
	for slot in 8:
		var recruit := Run.new_recruit(12)
		if slot >= run.capacity:
			run.army.append(recruit)
		else:
			run.army[slot] = recruit
	run.army[2].locked = true
	var locked := run.unit_key(2)
	var target := run.unit_key(0)
	var reserves := [run.unit_key(6), run.unit_key(7)]
	var screen := Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	await mouse(screen.field, Battle.formation(0))
	await mouse(screen.absorb_button, Vector2.ZERO, 0.6)
	check(run.army_count() == 8 and find_button(screen.overlay, "Enable") != null, "Mouse hold warns once before starting")
	await mouse(find_button(screen.overlay, "Enable"))
	var point: Vector2 = screen.absorb_button.get_global_transform_with_canvas() * (screen.absorb_button.size * 0.5)
	push_mouse(point, true)
	var deadline := Time.get_ticks_msec() + 3000
	while run.army_count() > 5 and Time.get_ticks_msec() < deadline:
		await process_frame
	check(run.army_count() == 5 and screen.overlay == null and screen.continuous,
		"Held mouse consumes three sources sequentially without confirmations and continues below capacity")
	push_mouse(point, false)
	await create_timer(0.56).timeout
	check(run.army_count() == 5 and not screen.continuous and run.slot_for(locked) == 2 and run.slot_for(target) == 0
		and run.slot_for(reserves[0]) < 0 and run.slot_for(reserves[1]) < 0,
		"Release stops future ticks, while target and locked ally survive and both reserves are consumed")

	# A stronger source reaches the first promotion, leaving another eligible donor untouched.
	var milestone_source := run.unit_key(4)
	run.army[4].xp = 28
	run.army[4].promotions = [0]
	screen.absorb_button.grab_focus()
	await key(KEY_ENTER, 1.05)
	check(run.army_count() == 4 and run.slot_for(milestone_source) < 0 and screen.growth_dialog
		and not run.promotion_options(0).is_empty(), "Keyboard hold resumes without a second warning and pauses for promotion")
	await mouse(find_button(screen.overlay, "Choose Oathwarden"))
	check(run.army_count() == 4 and not screen.continuous, "Making a promotion choice after release does not restart consumption")
	await mouse(screen.absorb_button, Vector2.ZERO, 1.20)
	check(run.army_count() == 2 and run.slot_for(locked) == 2 and run.slot_for(target) == 0, "Automatic absorption exhausts only eligible units")
	root.remove_child(screen)
	screen.queue_free()

func rarity_experience_checks() -> void:
	const PATH := "user://phase_4a2_rarity_experience.json"
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	var profile := Profile.new("")
	profile.levels.awakening = 2
	var run := Run.new(profile, PATH)
	run.army[0] = Run.new_recruit(run.pools["Knight:SR"][0])
	run.army[0].xp = Growth.xp_at(12)
	run.army[0].promotions = [0, 1]
	run.army[0].imprints = ["stone_rebuff"]
	var target := run.unit_key(0)
	var original := run.hero_at(0)
	var base_by_rarity := {"N": 4, "R": 8, "SR": 16, "SSR": 32, "UR": 64}
	for rarity: String in base_by_rarity:
		run.army[1] = Run.new_recruit(run.pools["Knight:" + rarity][0])
		var source := run.unit_key(1)
		var base: int = base_by_rarity[rarity]
		check(run.preview_absorption(target, source).gain == base + 2, "%s base XP plus Awakening" % rarity)
		run.army[1].xp = 29
		run.army[1].promotions = [1]
		var before: int = run.army[0].xp
		var preview := run.preview_absorption(target, source)
		check(preview.experience == {"rarity": rarity, "base": base, "accumulated": 29, "awakening": 2, "total": base + 31},
			"%s previews the exact rarity, upgraded source XP and research components" % rarity)
		check(run.confirm_absorption(target, source) and run.army[0].xp == before + base + 31,
			"%s grants the full preview once" % rarity)
		var reopened := Run.new(profile, PATH)
		check(not run.confirm_absorption(target, source) and not reopened.confirm_absorption(target, source)
			and reopened.army[0].xp == run.army[0].xp, "%s cannot grant XP again, even after reloading" % rarity)
	var recipient := run.hero_at(0)
	check(recipient.rarity == original.rarity and recipient.ability == original.ability
		and recipient.imprints == original.imprints and recipient.promotions == original.promotions,
		"Target retains rarity, skills, imprints and promotions across all five rarities")

	run.army[1] = Run.new_recruit(run.pools["Knight:UR"][0])
	run.army[1].xp = 29
	run.army[1].promotions = [0]
	var before: int = run.army[0].xp
	var screen := Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	await mouse(screen.field, Battle.formation(0))
	await mouse(screen.absorb_button)
	await mouse(screen.formation_row.get_child(1))
	check(screen.overlay.find_children("*", "Label", true, false).any(
		func(label): return label.text.contains("64 UR base + 29 accumulated + 2 Awakening")),
		"Single absorption displays the exact XP breakdown")
	await capture("10-rarity-experience-preview.png")
	await mouse(find_button(screen.overlay, "Cancel"))
	await key(KEY_ESCAPE)
	await mouse(screen.absorb_button, Vector2.ZERO, 0.60)
	await mouse(find_button(screen.overlay, "Enable"))
	var point: Vector2 = screen.absorb_button.get_global_transform_with_canvas() * (screen.absorb_button.size * 0.5)
	push_mouse(point, true)
	var deadline := Time.get_ticks_msec() + 2500
	while screen.source_key.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(run.army[0].xp == before and screen.status_label.text.contains("+95 XP (64 UR base + 29 accumulated + 2 Awakening)"),
		"Automatic mode shows the exact breakdown before granting XP")
	push_mouse(point, false)
	await create_timer(0.38).timeout
	check(run.army[0].xp == before and run.army_count() == 2, "Release during the automatic preview prevents the XP grant")
	await mouse(screen.absorb_button, Vector2.ZERO, 1.0)
	check(run.army[0].xp == before + 95 and run.army_count() == 1, "A complete hold grants the same formula exactly once")
	root.remove_child(screen)
	screen.queue_free()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")

func battle_recovery_checks() -> void:
	const PATH := "user://phase_4a2_revival.json"
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	var profile := Profile.new("")
	profile.levels.capacity = 1
	var run := Run.new(profile, PATH)
	for slot in 6:
		run.army[slot] = Run.new_recruit(15 if slot == 0 else 12)
		run.army[slot].hp_ratio = 0.21
	run.army[0].xp = Growth.xp_at(5)
	run.army[0].promotions = [1]
	run.army[0].imprints = ["stone_rebuff"]
	run.army[0].stars = 2
	var roster := run.army.duplicate(true)
	for unit: Dictionary in roster:
		unit.hp_ratio = 1.0
	var screen := Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	await mouse(screen.wave_button)
	screen.set_process(false)
	check(full_battle_health(screen.battle), "Every ally starts at max HP even when preparation has old partial HP")
	var battle: Battle = screen.battle
	for slot in range(1, 6):
		force_enemy_hit(battle, slot)
	check(battle.survivors().size() == 1 and not battle.finished, "Live combat defeats five of six characters")
	screen.field.queue_redraw()
	await capture("08-five-allies-defeated.png")
	var survivor := battle.units[0]
	var enemy := battle.units[6]
	survivor.hp = 2.0
	survivor.cooldown = 0.0
	enemy.position = survivor.position + Vector2(55, 0)
	enemy.hp = 1.0
	battle.advance(1.0 / 60.0)
	check(battle.finished and battle.victory, "The injured last survivor wins by landing the final hit")
	screen._settle()
	check(run.wave == 2 and run.army == roster and screen.battle == null,
		"Victory restores all six to their original slots at 100% with progression intact")
	await capture("09-six-allies-revived.png")
	var reopened := Run.new(profile, PATH)
	check(reopened.army == roster and reopened.wave == 2 and reopened.earned == 1,
		"Checkpoint reload keeps the original six identities and one victory reward")
	await mouse(screen.wave_button)
	battle = screen.battle
	check(full_battle_health(battle), "The next wave begins with all six revived units at full HP")
	for slot in 6:
		force_enemy_hit(battle, slot)
	check(battle.finished and not battle.victory and battle.survivors().is_empty(), "Live combat defeats the whole team")
	screen._settle()
	check(run.active and run.wave == 2 and run.lives == 4 and run.army == roster,
		"Nonterminal defeat restores the entire formation at full HP and consumes one life")
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(5)) and run.army_count() == 5,
		"A revived character can be absorbed during preparation")
	root.remove_child(screen)
	screen.queue_free()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")

func force_enemy_hit(battle: Battle, slot: int) -> void:
	var victim := battle.units[slot]
	var enemy := battle.units[6]
	victim.hp = 1.0
	enemy.position = victim.position + Vector2(35, 0)
	enemy.cooldown = 0.0
	for index in 6:
		battle.units[index].cooldown = 10.0
	battle.advance(1.0 / 60.0)

func full_battle_health(battle: Battle) -> bool:
	return battle != null and battle.units.filter(func(unit): return unit.friendly and unit.hp == unit.max_hp).size() == 6

func effect_checks() -> void:
	var ordinary := strike_with("")
	var forge := strike_with("forge_edge")
	var echo := strike_with("echo_thread")
	var stone := strike_with("stone_rebuff")
	check(forge.damage > ordinary.damage, "Forge Edge increases real direct damage")
	check(echo.secondary < ordinary.secondary and echo.damage == ordinary.damage, "Echo Thread damages a nearby second enemy")
	check(stone.position.x > ordinary.position.x, "Stone Rebuff moves the primary enemy away")

func strike_with(imprint: String) -> Dictionary:
	var run := Run.new(Profile.new(""), "")
	run.wave = 4
	run.army[0] = Run.new_recruit(15)
	if not imprint.is_empty():
		run.army[0].imprints = [imprint]
	var battle := Battle.new(run)
	battle.units[0].cooldown = 0.0
	battle.units[1].position = Vector2(490, 123)
	battle.units[2].position = Vector2(510, 158)
	var hp: float = battle.units[1].hp
	battle.advance(1.0 / 60.0)
	return {"damage": hp - battle.units[1].hp, "secondary": battle.units[2].hp, "position": battle.units[1].position}

func promotion_checks() -> void:
	for role: String in Run.CATALOG.classes:
		var run := Run.new(Profile.new(""), "")
		run.army[0] = Run.new_recruit(run.pools[role + ":N"][0])
		run.army[0].xp = Growth.xp_at(5)
		var original := run.army[0].duplicate(true)
		var unpromoted := run.hero_at(0)
		for index in 2:
			run.army[0] = original.duplicate(true)
			var option: Dictionary = run.promotion_options(0)[index]
			var applied := run.choose_promotion(run.unit_key(0), 0, index)
			var hero := run.hero_at(0)
			var combat := Battle.new(run).units[0]
			var modifier: float = combat.modifiers.get(option.effect, 0.0)
			check(applied and hero[option.stat] > unpromoted[option.stat] and modifier > 0.0 and hero.subclass == option.name,
				"%s choice %d supplies a stat bonus and combat effect" % [role, index + 1])

func promotion_outcomes() -> void:
	var run := Run.new(Profile.new(""), "")
	run.wave = 4
	run.army[0] = Run.new_recruit(15)
	run.army[0].xp = Growth.xp_at(5)
	for option in 2:
		run.army[0].promotions = []
		run.choose_promotion(run.unit_key(0), 0, option)
		var battle := Battle.new(run)
		battle.units[0].cooldown = 0.0
		battle.units[1].position = Vector2(740, 123)
		battle.units[2].position = Vector2(790, 150)
		battle.advance(1.0 / 60.0)
		check((battle.units[1].hp < battle.units[1].max_hp) == (option == 0),
			"Only Briar Marksman can hit at the extended distance")
		battle.units[0].cooldown = 0.0
		battle.units[1].position = Vector2(540, 123)
		battle.units[2].position = Vector2(590, 150)
		battle.advance(1.0 / 60.0)
		check((battle.units[2].hp < battle.units[2].max_hp) == (option == 1),
			"Only Sable Fletcher chains the shot to the second enemy")

func save_failure_checks() -> void:
	var run := Run.new(Profile.new(""), "")
	run.army[0] = Run.new_recruit(15)
	run.army[1] = Run.new_recruit(14)
	var target := run.unit_key(0)
	var source := run.unit_key(1)
	run.save_path = "user://missing_phase4a2_directory/failure.json"
	check(not run.confirm_absorption(target, source, "forge_edge") and run.slot_for(source) == 1
		and run.army[0].xp == 0 and run.army[0].imprints.is_empty(), "Failed checkpoint rolls back absorption")

func find_button(parent: Node, title: String) -> Button:
	for node: Button in parent.find_children("*", "Button", true, false):
		if node.text == title:
			return node
	return null

func mouse(control: Control, point := Vector2.ZERO, hold := 0.0) -> void:
	if point == Vector2.ZERO:
		point = control.size * 0.5
	var position := control.get_global_transform_with_canvas() * point
	for pressed in [true, false]:
		push_mouse(position, pressed)
		await process_frame
		if pressed and hold > 0:
			await create_timer(hold).timeout

func push_mouse(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	root.push_input(event, true)

func touch(control: Control, hold: float) -> void:
	var position := root.get_final_transform() * control.get_global_transform_with_canvas() * (control.size * 0.5)
	# Input.parse_input_event exercises Godot's configured touch-to-mouse emulation.
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.window_id = root.get_window_id()
		event.pressed = pressed
		event.position = position
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		if pressed:
			await create_timer(hold).timeout

func key(code: Key, hold := 0.0) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
		if pressed and hold > 0:
			await create_timer(hold).timeout

func capture(filename: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture_dir.path_join(filename)) == OK, "Captured " + filename)

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
