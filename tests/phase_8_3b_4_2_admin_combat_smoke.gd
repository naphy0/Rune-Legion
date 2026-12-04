extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Access := preload("res://game/developer/access.gd")
const Numbers := preload("res://game/components/combat_numbers.gd")
const DEVELOPER_BATTLE := "res://game/developer/sandbox_battle.gd"
const CAMPAIGN_BATTLE := "res://game/progression/auto_battle.gd"

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.spin(["Knight", "Knight", "Knight", "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"])
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	for id: String in screen.Tutorial.ids():
		screen.tutorial.resolve(id, true)
	screen._resume_campaign()

	await _developer_fight(screen)
	_check_campaign_fight(screen)

	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.4.2 Admin Combat: %d failures" % failures)
	quit(failures)

func _developer_fight(screen: Control) -> void:
	var f12 := InputEventKey.new()
	f12.keycode = KEY_F12
	f12.pressed = true
	root.push_input(f12)
	var admin := screen.get_children().back() as CanvasLayer
	if not is_instance_valid(admin) or not is_instance_valid(admin.get("sheet")):
		check(false, "F12 opens Admin Mode in an editor or developer build")
		return
	var sandbox: Control = admin.get("sandbox")
	var run: Run = sandbox.run
	check(Access.isolated(run) and run.start_campaign("whispering_forest", "Easy"), "Start the isolated sandbox campaign")
	sandbox._resume_campaign()
	admin.kinds.select(admin.kinds.item_count - 1)
	admin._fill_forms()
	_press_named(admin.sheet, "Summon")
	check(run.army_count() == 1 and run.hero_at(0).subclass == "Jester", "Summon Base Jester through the Admin button")
	_press_named(admin.sheet, "Grant Aegis Charm (Protective Shield)")
	check(run.shop.level("aegis_charm") == 1, "F12 shield shortcut grants and equips the existing Aegis Charm")
	_set_god_mode(admin, true)
	admin.close()
	sandbox.set_process(false)
	check(not sandbox.wave_button.disabled, "Sandbox Fight action is available")
	sandbox.wave_button.pressed.emit()
	var battle: Variant = sandbox.battle
	if battle == null or battle.get_script().resource_path != DEVELOPER_BATTLE:
		check(false, "Sandbox Fight creates the developer battle implementation")
	else:
		var jester: Dictionary = battle.units[0]
		check(is_equal_approx(jester.relic_shield, jester.max_hp * 0.08), "Aegis activates normally at Fight startup")
		jester.relic_shield = 0.0
		var enemy: Dictionary = battle.units[1]
		enemy.position = jester.position
		enemy.hp = 1000.0
		enemy.max_hp = enemy.hp
		jester.critical = 0
		jester.cooldown = 0.0
		enemy.cooldown = 0.0
		var allied_hp: float = jester.hp
		var enemy_hp: float = enemy.hp
		sandbox._process(0.03)
		var normal: float = enemy_hp - enemy.hp
		check(jester.hp == allied_hp and normal > 0, "God Mode protects allies while Jester can damage enemies")
		check(battle.numbers.cursor == 1, "God Mode does not emit a false damage number for the protected ally")
		_check_number(battle, 0, Numbers.Kind.DAMAGE, normal, true)

		admin.toggle()
		_set_god_mode(admin, false)
		admin.close()
		jester.critical = 100
		jester.cooldown = 0.0
		enemy.cooldown = 0.0
		enemy_hp = enemy.hp
		sandbox._process(0.03)
		var critical: float = enemy_hp - enemy.hp
		check(critical > normal and jester.hp < allied_hp, "Critical attack lands and God Mode off restores incoming damage")
		_check_number(battle, 1, Numbers.Kind.CRITICAL, critical, true)
		_check_number(battle, 2, Numbers.Kind.RECEIVED, allied_hp - jester.hp, false)

		enemy.hp = 1.0
		jester.cooldown = 0.0
		_advance_to_preparation(sandbox)
		check(battle.finished and battle.victory and sandbox.battle == null and run.wave == 2 and run.battle_id.is_empty(),
			"Developer battle completes and settles through the campaign screen")
		var lives := run.lives
		sandbox.wave_button.pressed.emit()
		var retry: Variant = sandbox.battle
		check(retry != null, "Admin can Fight the next ordinary wave")
		if retry != null:
			for unit: Dictionary in retry.units:
				if unit.friendly:
					retry._damage(unit, 1e6)
			_advance_to_preparation(sandbox)
			check(retry.finished and not retry.victory and run.lives == lives - 1 and run.wave == 2
				and run.active and sandbox.battle == null,
				"Admin with God Mode off spends one life and retries the ordinary wave")

	admin.exit_admin()
	await process_frame

func _press_named(parent: Control, caption: String) -> void:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == caption:
			button.pressed.emit()
			return
	check(false, "Find Admin button " + caption)

func _set_god_mode(admin: CanvasLayer, enabled: bool) -> void:
	admin.god_mode.set_pressed_no_signal(enabled)
	admin.god_mode.toggled.emit(enabled)
	check(admin.sandbox.run.god_mode == enabled, "Admin God Mode toggle applies")

func _check_number(battle: Variant, slot: int, kind: int, actual: float, projectile: bool) -> void:
	var number: Dictionary = battle.numbers.entries[slot]
	check(number.kind == kind and number.text == str(roundi(actual)), "Floating number uses the actual HP change and expected kind")
	if projectile:
		check(number.at > battle.elapsed, "Jester floating number waits for projectile impact")

func _advance_to_preparation(screen: Control) -> void:
	for frame in 120:
		if screen.battle == null:
			break
		screen._process(0.05)

func _check_campaign_fight(screen: Control) -> void:
	check(screen.visible and not screen.developer_suspended and screen.run.army_count() == 1,
		"Normal campaign is restored after leaving Admin Mode")
	screen.set_process(false)
	screen.wave_button.pressed.emit()
	var battle: Variant = screen.battle
	if battle == null or battle.get_script().resource_path != CAMPAIGN_BATTLE:
		check(false, "Normal Fight uses the campaign battle implementation")
		return
	var ally: Dictionary = battle.units[0]
	var enemy: Dictionary = battle.units[1]
	enemy.position = ally.position
	enemy.hp = 1.0
	ally.cooldown = 0.0
	_advance_to_preparation(screen)
	_check_number(battle, 0, Numbers.Kind.DAMAGE, 1.0, false)
	check(battle.victory and screen.battle == null and screen.run.wave == 2, "Normal campaign battle completes and pays out")
