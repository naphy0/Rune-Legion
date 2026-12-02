extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Display := preload("res://game/components/unit_display.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const CHECKPOINT := "user://phase_4a2_smoke.json"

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
	for lesson: String in screen.Tutorial.ids():
		screen.tutorial.resolve(lesson, true)
	screen._resume_campaign()
	var target := run.unit_key(0)
	var source := run.unit_key(6)
	var original := run.hero_at(0)
	check(run.overflow() == 2 and screen.spin_button.disabled and not screen.wave_button.disabled,
		"Deployed overflow blocks paid spins and allows battle")
	check(run.preview_absorption(target, target).is_empty(), "Self-absorption is rejected")
	var preview := run.preview_absorption(target, source)
	screen._drop_absorption(source, target)
	check(screen.imprint_convert.visible and run.army_count() == 8, "Donor remains on the field during preview")
	await capture("01-absorption-selection.png")
	screen.imprint_cancel.pressed.emit()
	check(run.slot_for(source) >= 0 and run.army_count() == 8, "Cancel leaves the roster intact")
	screen._drop_absorption(source, target)
	await capture("02-imprint-inheritance.png")
	screen.imprint_transfer_buttons[0].pressed.emit()
	var recipient := run.hero_at(0)
	check(run.slot_for(source) < 0 and recipient.level == original.level + preview.gain
		and recipient.imprints == [preview.offered], "Confirmed native transfer consumes the donor and grants the previewed LV")
	check(recipient.id == original.id and recipient.rarity == original.rarity and recipient.stars == original.stars
		and recipient.ability == original.ability, "Absorption preserves recipient identity, rarity, stars, and base skill")
	var restored := Run.new(profile, CHECKPOINT)
	check(restored.unit_key(0) == target and restored.hero_at(0).level == recipient.level
		and restored.hero_at(0).imprints == recipient.imprints and not restored.confirm_absorption(target, source),
		"Checkpoint persists the transfer and rejects replay")
	effect_checks()
	promotion_checks()
	promotion_outcomes()
	save_failure_checks()
	root.remove_child(screen)
	screen.queue_free()
	await appearance_checks()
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
	screen._pick(4)
	check(screen.detail.text.contains("Ultra Rare (UR)") and screen.field.preparation_units().size() == 7,
		"Inspection identifies rarity and overflow heroes appear on the battlefield")
	await capture("05-mixed-rarity-formation.png")
	var target := run.unit_key(4)
	var source := run.unit_key(6)
	check(run.confirm_absorption(target, source) and run.hero_at(4).rarity == "UR",
		"The target retains its rarity when consuming a deployed donor")
	run.army[4].absorb_lv = run.promotion_threshold(4)
	check(run.choose_promotion(target, 0, 0) and Display.unit_name(run.hero_at(4)) == "Royal Guardian"
		and run.hero_at(4).rarity == "UR", "Promotion changes the display name while retaining rarity")
	screen.refresh()
	screen._start_battle()
	check(screen.battle != null and screen.battle.units[4].rarity == "UR" and screen.battle.units[4].display_name == "Royal Guardian",
		"Combat receives the promoted display name and original rarity")
	if screen.battle != null:
		screen.paused = true
		screen.battle.advance(0.25)
		screen.field.queue_redraw()
		await capture("06-mixed-rarity-combat.png")
	root.remove_child(screen)
	screen.queue_free()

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
	run.army[0].absorb_lv = run.promotion_threshold(0)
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
		run.army[0].absorb_lv = run.promotion_threshold(0)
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
	run.army[0].absorb_lv = run.promotion_threshold(0)
	for option in 2:
		run.army[0].promotions = []
		run.choose_promotion(run.unit_key(0), 0, option)
		var battle := Battle.new(run)
		battle.units[0].cooldown = 0.0
		battle.units[1].position = Vector2(740, 123)
		battle.units[2].position = Vector2(790, 150)
		battle.advance(1.0 / 60.0)
		check((battle.units[1].hp < battle.units[1].max_hp) == (option == 0),
			"Only Sharpshooter can hit at the extended distance")
		battle.units[0].cooldown = 0.0
		battle.units[1].position = Vector2(540, 123)
		battle.units[2].position = Vector2(590, 150)
		battle.advance(1.0 / 60.0)
		check((battle.units[2].hp < battle.units[2].max_hp) == (option == 1),
			"Only Wind Ranger chains the shot to the second enemy")

func save_failure_checks() -> void:
	var run := Run.new(Profile.new(""), "")
	run.army[0] = Run.new_recruit(15)
	run.army[1] = Run.new_recruit(14)
	var target := run.unit_key(0)
	var source := run.unit_key(1)
	run.save_path = "user://missing_phase4a2_directory/failure.json"
	check(not run.confirm_absorption(target, source, "forge_edge") and run.slot_for(source) == 1
		and run.army[0].absorb_lv == 1 and run.army[0].imprints.is_empty(), "Failed checkpoint rolls back absorption")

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
