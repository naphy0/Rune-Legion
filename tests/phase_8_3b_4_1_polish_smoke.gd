extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Tooltip := preload("res://game/components/context_tooltip.gd")
const Access := preload("res://game/developer/access.gd")
const Board := ["Knight", "Knight", "Knight", "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.spin(Board)
	run.spin(Board)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	await process_frame
	for id: String in screen.Tutorial.ids():
		screen.tutorial.resolve(id, true)
	await _admin(screen)
	await _layouts(screen)
	_numbers(run)
	await _combat_capture(screen)
	_benchmark(screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.4.1: %d failures" % failures)
	quit(failures)

func _admin(screen: Control) -> void:
	if not Access.available():
		check(false, "Developer build required for F12 verification")
		return
	var admin: Node
	for child in screen.get_children():
		if child.has_method("exit_admin"):
			admin = child
			break
	check(admin != null, "F12 Admin Mode is attached in editor build")
	if admin == null:
		return
	var key := InputEventKey.new()
	key.keycode = KEY_F12
	key.pressed = true
	admin._input(key)
	check(is_instance_valid(admin.sheet) and Access.isolated(admin.sandbox.run), "F12 enters isolated developer sandbox")
	var run: Run = admin.sandbox.run
	run.start_campaign("whispering_forest", "Easy")
	admin.sandbox._resume_campaign()
	admin.kinds.select(admin.kinds.item_count - 1)
	admin._fill_forms()
	check(admin.forms.item_count == 5 and admin.rarities.disabled, "Jester exposes all forms and fixed Special rarity")
	for form in admin.forms.item_count:
		admin.forms.select(form)
		var expected: String = ["Jester", "Chaos Harlequin", "Arcane Showman", "Phantom Maestro", "Grand Illusionist"][form]
		var level: int = [1, 16, 16, 28, 28][form]
		admin.level.value = level
		admin._set_character(true)
		check(run.hero_at(form).subclass == expected and run.hero_at(form).level == level, "Admin summon and level: " + expected)
	check(run.occupied_slots() == 10 and run.combat_slots().size() == 1, "Five Jesters occupy ten slots and one fights")
	check(run.give_imprint(0, "echo_thread", 2, -1) and run.army[0].imprint_ranks.echo_thread == 2,
		"Admin grants inherited Imprint to Jester")
	var result: Dictionary = run.force_joker_spin(false)
	check(result.get("recruited", 0) == 1 and result.summons[0].rarity == "Special", "Forced three-Joker reel settlement")
	result = run.force_joker_spin(true)
	check(result.get("recruited", 0) == 9 and result.bonus_essence == 4 and result.summons.back().guaranteed_ur,
		"Forced all-Joker Jackpot settlement")
	admin.exit_admin()
	await process_frame
	check(screen.visible and not screen.developer_suspended and screen.run.army_count() == 2,
		"Exiting F12 restores unchanged normal run")

func _layouts(screen: Control) -> void:
	var run: Run = screen.run
	for resolution in [Vector2i(1600, 900), Vector2i(1366, 768), Vector2i(1280, 720)]:
		root.size = resolution
		await process_frame
		for name in ["_main_menu", "_play_selection", "_campaign", "_campaign_difficulty", "_settings", "_reset_progress_prompt", "_research"]:
			if name == "_campaign_difficulty":
				screen.call(name, "whispering_forest")
			else:
				screen.call(name)
			await process_frame
			_bounds(screen, name)
		screen.permanent_research.open(true)
		await process_frame
		_bounds(screen, "Research reset confirmation")
		screen._resume_campaign()
		screen.relic_shop_panel.show_shop()
		await process_frame
		_bounds(screen, "Tactical Shop")
		screen._close()
		screen._prompt_quit()
		await process_frame
		_bounds(screen, "Quit confirmation")
		screen._close()
		run.cores.state.offer = ["lucky", "twin", "wild"]
		screen.core_panel.show_offer()
		await process_frame
		_bounds(screen, "Rune Core decision")
		run.cores.state.offer.clear()
		screen._close()
		for outcome in ["Victory", "Defeat"]:
			run.result = outcome
			screen._results()
			await process_frame
			_bounds(screen, outcome)
		run.result = ""
		screen._close()
		run.army[0].id = run.pools["Jester:Special"][0]
		run.army[0].absorb_lv = 16
		run.army[1].id = run.pools["Knight:N"][0]
		run.army[1].absorb_lv = 5
		run.army[0].promotions.clear()
		run.army[1].promotions.clear()
		screen._resume_campaign()
		await process_frame
		var modal: Control = screen.overlay.get_node("EvolutionChoice")
		check((modal.position + modal.size / 2.0).is_equal_approx(screen.DESIGN / 2.0),
			"Evolution centered at %s" % str(resolution))
		check(not screen.field.interactive and modal.find_child("Decide later", true, false) == null, "Evolution blocks the battlefield")
		var escape := InputEventAction.new()
		escape.action = &"ui_cancel"
		escape.pressed = true
		screen._unhandled_input(escape)
		check(is_instance_valid(screen.overlay) and screen.growth_dialog, "Escape cannot dismiss evolution")
		_bounds(screen, "Evolution options")
		await _capture("evolution", resolution)
		screen._commit_promotion(run.unit_key(0), 0, 0)
		check(screen.growth_dialog and screen.selected == 1, "Queue advances to next unit")
		screen._commit_promotion(run.unit_key(1), 0, 1)
		check(not screen.growth_dialog, "Queue ends after final decision")
		var bounds := Rect2(Vector2(16, 16), screen.ui.size - Vector2(32, 32))
		for point in [Vector2(20, 20), Vector2(1830, 24), Vector2(20, 1000), Vector2(1840, 1000)]:
			var anchor := Rect2(point, Vector2(48, 44))
			var origin := Tooltip.place_beside(anchor, Vector2(440, 185), bounds)
			check(bounds.encloses(Rect2(origin, Vector2(440, 185))), "Tooltip stays within viewport corner")
		screen.context_tooltip.inspect(screen.wave_button, "Fight\n" + screen.wave_button.tooltip_text)
		await process_frame
		check(screen.context_tooltip.size.y <= 100, "Short tooltips fit their content")
		await _capture("tooltip", resolution)
		screen.context_tooltip.dismiss_inspection()

func _bounds(screen: Control, name: String) -> void:
	check(is_instance_valid(screen.overlay), name + " opens")
	if not is_instance_valid(screen.overlay):
		return
	var bounds := Rect2(Vector2.ZERO, screen.size).grow(2)
	for child in screen.overlay.get_children():
		if child is Control and child.visible:
			var rect: Rect2 = child.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, child.size)
			check(bounds.encloses(rect), name + " stays inside the viewport")

func _numbers(run: Run) -> void:
	var battle := Battle.new(run)
	var ally := battle.units[0]
	var enemy: Dictionary = battle.units.back()
	var before: float = enemy.hp
	var actual: float = battle._damage(enemy, 22.0, 0.16, "", 0.0, ally, false, false, true)
	check(actual == before - enemy.hp and battle.numbers.entries[0].text == str(roundi(actual))
		and battle.numbers.entries[0].kind == Battle.CombatNumbers.Kind.CRITICAL
		and is_equal_approx(battle.numbers.entries[0].at, 0.16), "Critical value and projectile impact timing")
	battle.record_healing(ally, 16.0)
	check(battle.numbers.entries[1].text == "+16", "Healing text has plus sign")
	ally.imprint_shield = 40.0
	battle._damage(ally, 20.0)
	check(battle.numbers.entries[2].kind == Battle.CombatNumbers.Kind.BLOCKED, "Fully absorbed hit is shown as blocked")
	for index in 100:
		battle.record_healing(ally, 1)
	check(battle.numbers.entries.size() == Battle.CombatNumbers.LIMIT, "Floating number storage remains bounded")

func _combat_capture(screen: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var battle := Battle.new(screen.run)
	var ally := battle.units[0]
	var enemy: Dictionary = battle.units.back()
	ally.position = Vector2(330, 390)
	enemy.position = Vector2(760, 380)
	battle._damage(enemy, 82.0, 0.0, "", 0.0, ally, false, false, true)
	battle._damage(ally, 27.0)
	battle.record_healing(ally, 16.0)
	battle.elapsed = 0.28
	screen.paused = true
	screen.battle = battle
	screen.field.battle = battle
	screen.field.queue_redraw()
	await _capture("combat-numbers", Vector2i(1280, 720))
	screen.field.battle = null
	screen.battle = null
	screen.paused = false

func _benchmark(screen: Control) -> void:
	var field = screen.field
	field.refresh_preview()
	var start := Time.get_ticks_usec()
	for index in 300:
		field.refresh_preview()
	var cached := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	for index in 300:
		field.preview = null
		field.refresh_preview()
	var rebuilt := Time.get_ticks_usec() - start
	print("300 unchanged preparation refreshes (%s): cached %d µs, forced rebuild %d µs" % [DisplayServer.get_name(), cached, rebuilt])

func _capture(name: String, resolution: Vector2i) -> void:
	var directory := OS.get_environment("RUNE_POLISH_SCREENSHOTS")
	if DisplayServer.get_name() == "headless" or directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("%s-%dx%d.png" % [name, resolution.x, resolution.y]))
