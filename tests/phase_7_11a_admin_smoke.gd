extends SceneTree

const Battle := preload("res://game/progression/auto_battle.gd")
const Access := preload("res://game/developer/access.gd")
const Profile := preload("res://game/progression/profile.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Sandbox := preload("res://game/developer/sandbox_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	var normal := Screen.instantiate()
	# Run this smoke script under a fresh XDG_DATA_HOME. It seeds normal-save fixtures.
	if Run.Store.exists(Profile.DEFAULT_PATH) or Run.Store.exists(Run.DEFAULT_PATH):
		printerr("Use a fresh Godot user-data directory for this test.")
		quit(1)
		return
	var player := Profile.new()
	_check(player.save_tutorial({"completed": [], "skipped": [], "encountered": []}), "Seed normal profile")
	var campaign := Run.new(player, Run.DEFAULT_PATH, false)
	_check(campaign.start_campaign("whispering_forest", "Easy"), "Seed normal checkpoint")
	root.add_child(normal)
	await process_frame
	var before := _normal_saves()
	var menu := _menu(normal)
	_check(menu != null, "Developer input is registered")
	_key(KEY_F12)
	await process_frame
	_check(menu.sheet != null and menu.badge.visible and menu.badge.text == "ADMIN MODE", "F12 opens the visible admin menu from the main menu")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://admin-smoke.png")
	normal.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var sandbox: Control = menu.sandbox
	var run: Sandbox = sandbox.run
	_check(Access.isolated(run) and sandbox.profile != normal.profile and run != normal.run, "Separate developer models and paths")
	_press(menu.sheet, "Unlock all maps and difficulties")
	_check(Run.Campaign.available(run.profile.campaign_records, "abyssal_realm", "Nightmare"), "Unlock all campaign difficulties")
	_check(Run.Campaign.available(run.profile.campaign_records, Run.Campaign.ENDLESS, "Easy"), "Unlock Endless")
	menu.prerequisites.button_pressed = true
	_check(run.profile.research_discovered("summoning_master") and run.profile.research_requirements("summoning_master").is_empty(), "Reveal prerequisite-locked research")
	_press(menu.sheet, "Purchase all research")
	_check(run.profile.research_ledger.size() == 91, "Purchase all 91 nodes")
	_press(menu.sheet, "Reset research")
	_check(run.profile.research_ledger.is_empty(), "Reset research")
	var funds := _button(menu.sheet, "Add").get_parent()
	var amount := _child_of_type(funds, "SpinBox") as SpinBox
	var currency := _child_of_type(funds, "OptionButton") as OptionButton
	_press(funds, "1000")
	currency.select(1)
	var starting_crystals := run.profile.crystals
	_press(funds, "Add")
	_check(run.profile.crystals == starting_crystals + 1000, "Currency preset adds Rune Crystals")
	menu.chapters.select(1)
	menu.modes.select(2)
	menu._stage_bounds()
	menu.stage_number.value = 13
	_press(menu.sheet, "Open stage")
	_check(run.wave == 13 and run.chapter_id == "fallen_kingdom" and run.difficulty == "Hard", "Jump to selected map and stage")
	currency.select(0)
	amount.value = 0
	_press(funds, "Set")
	_check(run.gold == 0, "Set Gold")
	currency.select(2)
	amount.value = 525
	_press(funds, "Set")
	_check(run.shop.state.essence == 525, "Set Essence")
	_test_roster(menu, run)
	_test_animation(menu)
	await _test_battle(menu, run)
	_key(KEY_F12)
	await process_frame
	_check(menu.sheet == null and menu.sandbox == sandbox, "F12 closes the menu and retains the sandbox")
	_key(KEY_F12)
	await process_frame
	_check(menu.sheet != null, "Reopen from preparation")
	_press(menu.sheet, "Exit Admin Mode")
	await process_frame
	_check(menu.sandbox == null and normal.visible and normal.run != run, "Exit restores the original campaign")
	_check(_normal_saves() == before, "Normal profile, checkpoint and recovery files remain byte-for-byte unchanged")
	_key(KEY_F12)
	await process_frame
	_check(menu.sandbox.run.wave == 14, "Developer checkpoint reopens independently")
	menu._reset_profile()
	await process_frame
	_check(menu.sandbox.run.profile.crystals == 1 and not menu.sandbox.run.active, "Developer reset clears only the developer files")
	_press(menu.sheet, "Exit Admin Mode")
	await process_frame
	_check(_normal_saves() == before, "Developer reset leaves normal files unchanged")
	normal._continue_from_menu()
	while normal.loading_transition:
		await process_frame
	_check(normal.battlefield_enabled and normal.run.gold == 700 and normal.run.can_spin() and not normal.run.free_spin(), "Normal gameplay resumes with normal costs")
	await normal.spin_reels(["Knight", "Knight", "Knight", "Archer", "Mage", "Tank", "Tank", "Healer", "Mage"])
	_check(normal.run.gold == 600 and normal.run.army_count() > 0, "Normal gameplay still charges and recruits")
	normal._start_battle()
	_check(normal.battle != null and normal.battle.get_script() == Battle, "Normal gameplay starts an ordinary battle")
	print("Phase 7.11A admin smoke: %d failures" % failures)
	quit(failures)

func _test_roster(menu: CanvasLayer, run: Sandbox) -> void:
	for kind_index in Run.CATALOG.classes.size():
		menu.kinds.select(kind_index)
		menu._fill_forms()
		for form in menu.forms.item_count:
			var option: String = menu.forms.get_item_text(form).split(" · ")[0]
			menu.forms.select(form)
			menu.rarities.select(form)
			menu.level.value = 30
			_press(menu.sheet, "Summon")
			var slot: int = menu._selected_slot()
			var hero := run.hero_at(slot)
			_check(hero.get("class") == Run.CATALOG.classes[kind_index] and hero.get("visual_stage") == ceili(form / 2.0), "Summon every class, rarity and stage")
			if form > 0:
				_check(hero.get("subclass") == option, "Correct subclass for " + option)
	_check(run.army_count() == 30, "Six base units and all 24 evolutions summoned")
	menu.level.value = 40
	_press(menu.sheet, "Apply to selected")
	_check(run.army[menu._selected_slot()].absorb_lv == 40, "Edit an existing unit")
	var imprint_picker := _child_of_type(_button(menu.sheet, "Grant imprint").get_parent(), "OptionButton") as OptionButton
	var imprint: String = imprint_picker.get_selected_metadata()
	_press(menu.sheet, "Grant imprint")
	_check(imprint in run.army[menu._selected_slot()].imprints or run.native_imprint(run.army[menu._selected_slot()]) == imprint, "Grant an imprint")
	_press(menu.sheet, "Remove selected")
	_check(run.army_count() == 29, "Remove selected unit")
	_press(menu.sheet, "Clear army")
	_check(run.army_count() == 0, "Clear developer formation")
	_press(menu.sheet, "Grant and equip core")
	_check(run.cores.state.sockets[0] != "", "Grant a Rune Core")
	_press(menu.sheet, "Grant Tactical Skill")
	_check(not run.shop.state.slots[0].is_empty(), "Grant a Tactical Skill")
	menu.free_spins.button_pressed = true
	var paid: int = run.cores.state.paid
	var board: Array = ["Knight", "Knight", "Knight", "Archer", "Mage", "Tank", "Tank", "Healer", "Mage"]
	var outcome := run.spin(board)
	_check(not outcome.is_empty() and run.army_count() > 0 and run.gold == 0 and run.cores.state.paid == paid, "Free spins recruit without Gold or paid progress")
	menu.free_spins.button_pressed = false

func _test_animation(menu: CanvasLayer) -> void:
	_check(menu.preview_appearance.item_count == 30, "All 30 appearances listed")
	var quick := _button(menu.sheet, "Normal Attack").get_parent().get_parent().get_child(0).get_child(3) as OptionButton
	_check(quick.item_count == 9, "Eight Phase 7.11 appearances in quick access")
	for caption: String in ["Idle", "Walk", "Normal Attack", "Special Attack", "Hit Reaction"]:
		menu.preview_appearance.select(1)
		_press(menu.sheet, caption)
		_check(not menu.preview.edges.is_empty(), caption + " loads authored runtime frames")
	_press(menu.sheet, "Next frame")
	_check(menu.preview.clock > 0.0 and not menu.preview.playing, "Frame step and pause")
	_press(menu.sheet, "Evolution transition")
	_check(menu.preview.duration > 0.0, "Promotion celebration preview")
	menu.preview_appearance.select(11)
	_press(menu.sheet, "Idle")
	_check(menu.preview.description == "Static fallback" and menu.preview.static_texture != null, "Unfinished evolution previews its static sprite")

func _test_battle(menu: CanvasLayer, run: Sandbox) -> void:
	_press(menu.sheet, "Start battle")
	var sandbox: Control = menu.sandbox
	_check(sandbox.battle != null, "Start sandbox combat")
	menu.close()
	_key(KEY_F12)
	await process_frame
	_check(menu.sheet != null, "Open admin during combat")
	var battle: Battle = sandbox.battle
	var unit: Dictionary = battle.units[0]
	menu.god_mode.button_pressed = true
	_check(battle._damage(unit, 100000.0) == 0.0, "God mode prevents ally damage")
	menu.god_mode.button_pressed = false
	_check(battle._damage(unit, 1.0) > 0.0, "Disabling God mode restores damage")
	_press(menu.sheet, "Heal all allies")
	_check(unit.hp == unit.max_hp, "Heal allies in combat")
	var enemy_count := battle.units.size()
	var picker := _child_of_type(_button(menu.sheet, "Spawn enemy or boss").get_parent(), "OptionButton") as OptionButton
	picker.select(picker.item_count - 1)
	_press(menu.sheet, "Spawn enemy or boss")
	_check(battle.units.size() == enemy_count + 1 and battle.units.back().boss, "Spawn a campaign boss")
	_press(menu.sheet, "Reset skill cooldowns")
	_check(is_zero_approx(unit.cooldown), "Reset allied cooldowns")
	_press(menu.sheet, "Reset current battle")
	_check(sandbox.battle != battle and sandbox.battle.units.size() == enemy_count and sandbox.battle.attempt_id == battle.attempt_id, "Reset battle from its checkpoint")
	var lives := run.lives
	_press(menu.sheet, "Instant defeat")
	_check(run.lives == lives - 1 and run.wave == 13, "Defeat uses normal settlement")
	_press(menu.sheet, "Start battle")
	_press(menu.sheet, "Instant victory")
	_check(run.wave == 14 and run.gold >= 700, "Victory uses normal rewards and progression")

func _menu(screen: Node) -> CanvasLayer:
	for node: Node in screen.get_children():
		if node is CanvasLayer and node.has_method("toggle"):
			return node
	return null

func _normal_saves() -> Dictionary:
	var saved := {}
	for path: String in [Profile.DEFAULT_PATH, Run.DEFAULT_PATH]:
		for suffix: String in ["", ".recovery", ".bak", ".tmp", ".reset_pending", ".abandoned"]:
			var target := path + suffix
			saved[target] = FileAccess.get_sha256(target) if FileAccess.file_exists(target) else ""
	return saved

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)

func _button(parent: Node, label: String) -> Button:
	for node: Button in parent.find_children("*", "Button", true, false):
		if node.text == label:
			return node
	return null

func _press(parent: Node, label: String) -> void:
	var button := _button(parent, label)
	_check(button != null and not button.disabled, "Button available: " + label)
	if button != null and not button.disabled:
		button.pressed.emit()

func _child_of_type(parent: Node, kind: String) -> Node:
	for item: Node in parent.get_children():
		if item.is_class(kind):
			return item
	return null
