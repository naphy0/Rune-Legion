extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Access := preload("res://game/developer/access.gd")
const PROFILE := "user://phase87-test-profile.json"
const CHECKPOINT := "user://phase87-test-run.json"
var failures := 0
var captures := OS.get_environment("RUNE_PHASE87_CAPTURES")

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var profile := Run.Profile.new(PROFILE)
	var run := Run.new(profile, CHECKPOINT, false)
	run.start_campaign("whispering_forest", "Easy", true)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	for lesson in screen.Tutorial.ids():
		if lesson != screen.Tutorial.SPEED_LESSON:
			screen.tutorial.resolve(lesson, true)
	screen._resume_campaign()
	check(screen.speed == 1 and run.speed_allowed(1) and not run.speed_allowed(2) and not run.speed_allowed(3),
		"New profiles start at ×1 with higher speeds locked")
	for wave in range(1, 6):
		run.wave = wave
		check(screen.speed == 1 and not screen._set_speed(2) and not screen._set_speed(3),
			"First-clear progression runs at ×1 through Stage %d" % wave)
	screen.speed_button.pressed.emit()
	check(is_instance_valid(screen.overlay) and _label_contains(screen.overlay, "clearing Stage 5"),
		"Early speed click explains the Stage 5 requirement")
	check(screen.overlay.find_children("*", "Button", true, false).size() == 1
		and _button(screen.overlay, "Cancel") != null, "Early speed dialog offers only Cancel")
	await _capture("speed-before-stage-5")
	screen._close()

	run.wave = 5
	check(run.begin_battle() and run.complete_battle(false, {}, 0, 0, run.battle_id)
		and not profile.speed_two_unlocked, "Failed Stage 5 does not unlock ×2")
	run.start_campaign("whispering_forest", "Easy", true)
	run.wave = 5
	screen.refresh()
	screen.paused = true
	screen.wave_button.pressed.emit()
	var battle = screen.battle
	check(battle != null, "Stage 5 starts through Fight")
	if battle != null:
		for unit: Dictionary in battle.units:
			if not unit.friendly:
				battle._damage(unit, 1e6)
		battle.advance(0.016)
		screen._settle()
		screen._finish_battle()
	check(profile.speed_two_unlocked and run.wave == 6 and screen.guide.current.get("id") == screen.Tutorial.SPEED_LESSON,
		"Stage 5 victory persists ×2 and shows the immediate Speed lesson")
	await _capture("speed-tutorial")
	screen.speed_button.pressed.emit()
	check(screen.speed == 2 and screen.tutorial.is_done(screen.Tutorial.SPEED_LESSON) and not is_instance_valid(screen.overlay),
		"Speed action switches to free ×2 immediately and completes the lesson")
	await _capture("speed-after-stage-5")
	screen.speed_button.pressed.emit()
	check(is_instance_valid(screen.overlay) and _label_contains(screen.overlay, "permanent Premium unlock") and screen.speed == 2,
		"Locked ×3 shows a Premium explanation without changing speed")
	check(screen.overlay.find_children("*", "Button", true, false).size() == 2
		and _button(screen.overlay, "Cancel") != null and _button(screen.overlay, "Use ×1") != null,
		"Premium dialog has no purchase or advertisement controls")
	await _capture("speed-premium")
	_button(screen.overlay, "Cancel").pressed.emit()
	check(screen.speed == 2 and not is_instance_valid(screen.overlay), "Cancel keeps ×2")
	screen.speed_button.pressed.emit()
	_button(screen.overlay, "Use ×1").pressed.emit()
	check(screen.speed == 1 and not is_instance_valid(screen.overlay), "Players can return to ×1 without Premium")
	var reloaded := Run.Profile.new(PROFILE)
	check(reloaded.speed_two_unlocked and screen.Tutorial.SPEED_LESSON in reloaded.tutorial.completed,
		"Speed ×2 and tutorial completion survive reload")

	var legacy := profile._snapshot()
	legacy.erase("speed_two_unlocked")
	legacy.erase("speed_three_unlocked")
	var legacy_path := "user://phase87-legacy-profile.json"
	check(profile._write_snapshot(legacy_path, legacy)
		and Run.Profile.new(legacy_path).speed_two_unlocked, "A pre-speed profile that reached Stage 6 receives ×2")
	check(run.begin_battle(), "Write a recoverable attempt for the migration check")
	var old_checkpoint := run.snapshot()
	old_checkpoint.speed_reward_until = -1
	var legacy_run_path := "user://phase85f-legacy-campaign.json"
	check(Run.Store.write(legacy_run_path, old_checkpoint), "Write a legacy advertisement-era checkpoint")
	var restored := Run.new(Run.Profile.new(PROFILE), legacy_run_path, false)
	check(restored.resumed_checkpoint and restored.speed_allowed(2) and not restored.speed_allowed(3),
		"Legacy campaign resumes and ignores the old temporary entitlement")
	check(not profile.apply_verified_speed_purchase({"status": "verified", "product": "wrong_sku"})
		and profile.apply_verified_speed_purchase({"status": "verified", "product": "rune_legion_speed_x3"})
		and Run.Profile.new(PROFILE).speed_three_unlocked, "Existing verified Premium entitlement remains permanent")
	screen._set_speed(2)
	screen.speed_button.pressed.emit()
	check(screen.speed == 3 and not is_instance_valid(screen.overlay), "Premium ×3 switches offline")
	check(run.start_campaign("whispering_forest", "Easy", true), "Restart before the shop checks")
	screen._resume_campaign()
	check(screen.tutorial.replay() and profile.speed_two_unlocked and profile.speed_three_unlocked,
		"Replaying tutorials does not change earned entitlements")
	_shop_controls(screen)
	await _capture("shop-dice")
	screen._close()
	if Access.available():
		await _sandbox(screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.7 speed and shop: %d failures" % failures)
	quit(failures)

func _shop_controls(screen: Control) -> void:
	screen.tutorial.skip_all()
	screen.paused = false
	screen._resume_campaign()
	screen.run.shop.state.stock = [{"id": "aegis_charm", "sold": false},
		{"id": "decoy_dummy", "sold": false}, {"id": "reinforced_barricade", "sold": false}]
	screen.run.shop.state.essence = 0
	screen.relic_shop_panel.show_shop()
	for index in 3:
		var offer: Button = screen.overlay.find_child("RelicPreview%d" % index, true, false)
		offer.pressed.emit()
		check(screen.relic_shop_panel.detail_title.text == screen.run.shop.definition(screen.run.shop.state.stock[index].id).name,
			"Each offer selects its own details")
	var recycle: Button = screen.overlay.find_child("TacticalRecycle", true, false)
	recycle.mouse_entered.emit()
	check("Refund: 50%" in screen.relic_shop_panel.detail_body.text and recycle.tooltip_text.is_empty(),
		"Red X refund explanation uses the description panel")
	var dice: Button = screen.overlay.find_child("TacticalReroll", true, false)
	dice.pressed.emit()
	check(screen.run.shop.state.essence == 0 and screen.run.shop.state.rerolls == 0 and dice.tooltip_text.is_empty()
		and "Not enough Essence" in screen.relic_shop_panel.detail_body.text, "Unaffordable touch-style dice selection displays details without spending")

func _sandbox(screen: Control) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F12
	event.pressed = true
	root.push_input(event)
	var admin := screen.get_children().back() as CanvasLayer
	check(admin != null and is_instance_valid(admin.get("sheet")), "F12 opens isolated developer UI")
	if admin == null or not is_instance_valid(admin.get("sheet")):
		return
	var sandbox: Control = admin.sandbox
	var sandbox_run: Run = sandbox.run
	sandbox_run.start_campaign("whispering_forest", "Easy", true)
	var original: Dictionary = screen.profile._snapshot()
	for multiplier in [3, 2, 1]:
		_button(admin.sheet, "Set ×%d" % multiplier).pressed.emit()
		check(sandbox.speed == multiplier and is_equal_approx(sandbox._combat_delta(0.12), 0.08 * multiplier),
			"Admin can select ×%d during Stage 1 without an entitlement" % multiplier)
	check(not sandbox_run.profile.speed_three_unlocked and screen.profile._snapshot() == original,
		"Admin speed selection leaves profile entitlements unchanged")
	admin.exit_admin()

func _label_contains(parent: Control, message: String) -> bool:
	return parent.find_children("*", "Label", true, false).any(func(label): return message in label.text)

func _button(parent: Control, caption: String) -> Button:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == caption:
			return button
	return null

func _capture(name: String) -> void:
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(name + ".png"))
