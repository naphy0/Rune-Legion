extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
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
	var profile := Profile.new("")
	profile.grant(1000)
	profile.buy("capacity")
	var run := Run.new(profile, CHECKPOINT)
	for id in [15, 12, 28, 19, 21, 25, 14, 29]:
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
	var spearman := run.unit_key(6)
	var tank := run.unit_key(7)
	run.army[0].stars = 2
	var original := run.hero_at(0)
	screen.refresh()
	check(run.army_count() == 8 and run.capacity == 6 and not run.can_spin() and screen.wave_button.disabled, "8/6 blocks spinning and battle")
	check(run.hero_at(6).role == "Spearman", "Scripted tutorial fixture uses the Rune Legion Spearman")
	check(screen.absorb_button.disabled and run.preview_absorption(target, target).is_empty(), "A target is required and self-absorption is rejected")

	await mouse(screen.field, Battle.formation(0))
	await mouse(screen.absorb_button)
	await capture("01-absorption-selection.png")
	check(screen.absorb_target == target and not screen.continuous and run.army_count() == 8, "Mouse selects the target and starts single absorption")
	await mouse(screen.formation_row.get_child(6))
	check(screen.growth_dialog and screen.source_key == spearman and run.army_count() == 8, "Reserve source is highlighted and must be confirmed")
	var choice := screen.overlay.find_children("*", "OptionButton", true, false)[0] as OptionButton
	check(choice.item_count == 2 and choice.get_item_text(1).contains("Forge Edge"), "Spearman offers its attack imprint")
	choice.select(1)
	choice.item_selected.emit(1)
	await capture("02-imprint-inheritance.png")
	await mouse(find_button(screen.overlay, "Absorb source"))
	check(run.army_count() == 7 and run.slot_for(spearman) == -1 and run.unit_key(0) == target, "Single cross-class absorb consumes the source and preserves target")
	check(run.hero_at(0).attack > original.attack and run.hero_at(0).level == 2 and run.army[0].imprints == ["forge_edge"], "XP grows attack and stores inherited imprint")
	var recipient := run.hero_at(0)
	check(recipient.name == original.name and recipient["class"] == original["class"] and recipient.rarity == original.rarity
		and recipient.stars == original.stars and recipient.ability == original.ability, "Absorption preserves identity, rarity, class, stars, and base skill")
	check(not run.confirm_absorption(target, spearman), "Repeated confirmation does not consume a replacement unit")

	await touch(screen.absorb_button, 0.56)
	check(screen.continuous and run.army_count() == 7, "Touch hold enters continuous mode without consuming units")
	await capture("03-continuous-absorption.png")
	await mouse(screen.formation_row.get_child(run.slot_for(tank)))
	await mouse(find_button(screen.overlay, "Cancel"))
	check(screen.continuous and run.slot_for(tank) >= 0 and screen.source_key.is_empty(), "Cancel clears the source preview without consuming it")
	await mouse(screen.formation_row.get_child(run.slot_for(tank)))
	choice = screen.overlay.find_children("*", "OptionButton", true, false)[0] as OptionButton
	check(choice.get_item_text(1).contains("Stone Rebuff replaces Forge Edge"), "A full imprint slot shows the imprint that will be replaced")
	check(not run.confirm_absorption(target, tank, "stone_rebuff"), "Full imprint slots require an explicit replacement")
	choice.select(1)
	choice.item_selected.emit(1)
	await mouse(find_button(screen.overlay, "Absorb source"))
	check(screen.continuous and run.army_count() == 6 and run.can_spin() and run.army[0].imprints == ["stone_rebuff"], "Continuous mode keeps the target after explicit replacement and resolves 8/6 to 6/6")
	await mouse(screen.formation_row.get_child(3))
	await mouse(find_button(screen.overlay, "Absorb source"))
	check(screen.continuous and run.army_count() == 5 and screen.absorb_target == target, "A second explicitly selected source feeds the same target")
	await mouse(screen.stop_button)
	screen._show_machine()
	check(run.can_spin() and not screen.spin_button.disabled, "Stop returns to the foundry and allows spin after overflow")
	check(not run.spin(NO_LINES).is_empty(), "A spin can actually run after overflow")

	screen._pick(0)
	await mouse(screen.absorb_button, Vector2.ZERO, 0.56)
	check(screen.continuous, "Mouse hold enters the same continuous mode")
	await mouse(screen.stop_button)
	screen.absorb_button.grab_focus()
	await key(KEY_ENTER, 0.56)
	check(screen.continuous and screen.absorb_target == target, "Keyboard hold also enters continuous mode")
	await key(KEY_ESCAPE)
	check(screen.absorb_target.is_empty() and run.army_count() == 5, "Escape safely exits continuous mode")

	var donor := run.unit_key(1)
	run.army[1].xp = Growth.xp_at(23)
	run.army[1].promotions = [0, 0]
	check(run.preview_absorption(target, donor).gain == Growth.experience_from(run.army[1]), "Preview transfers configured source growth")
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
	DirAccess.remove_absolute(CHECKPOINT)
	print("Phase 4A.2 smoke test: %d checks, %d failure(s)" % [checks, failures])
	quit(int(failures > 0))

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
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = position
		root.push_input(event, true)
		await process_frame
		if pressed and hold > 0:
			await create_timer(hold).timeout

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
