extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const SpeedServices := preload("res://game/progression/speed_services.gd")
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
	screen.speed_button.pressed.emit()
	check(is_instance_valid(screen.overlay) and not screen._set_speed(3), "Locked ×3 exposes an unlock dialog without activation")
	check(_button(screen.overlay, "Watch Advertisement").disabled
		and _button(screen.overlay, "Permanent Unlock · $9.99 target price").disabled, "Unconfigured providers are visibly unavailable")
	check((await screen.speed_services.request_reward(run.run_id)).status == "unavailable"
		and (await screen.speed_services.purchase(SpeedServices.PRODUCT)).status == "unavailable",
		"Production defaults never report a verified transaction")
	await _capture("speed-unlock")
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
	check(screen.speed == 2 and screen.tutorial.is_done(screen.Tutorial.SPEED_LESSON), "Speed action completes the lesson")
	var reloaded := Run.Profile.new(PROFILE)
	check(reloaded.speed_two_unlocked and screen.Tutorial.SPEED_LESSON in reloaded.tutorial.completed,
		"Speed ×2 and tutorial completion survive reload")

	var legacy := profile._snapshot()
	legacy.erase("speed_two_unlocked")
	legacy.erase("speed_three_unlocked")
	var legacy_path := "user://phase87-legacy-profile.json"
	check(profile._write_snapshot(legacy_path, legacy)
		and Run.Profile.new(legacy_path).speed_two_unlocked, "A pre-speed profile that reached Stage 6 receives ×2")
	check(not run.apply_verified_speed_reward({"status": "cancelled", "run_id": run.run_id})
		and not run.apply_verified_speed_reward({"status": "verified", "run_id": "stale"})
		and not run.speed_allowed(3), "Cancelled or stale rewarded callbacks grant nothing")
	check(run.apply_verified_speed_reward({"status": "verified", "run_id": run.run_id})
		and Run.new(Run.Profile.new(PROFILE), CHECKPOINT, false).speed_allowed(3), "Verified reward lasts across resume of the same campaign")
	run.start_campaign("whispering_forest", "Easy", true)
	check(run.speed_allowed(2) and not run.speed_allowed(3), "Starting another campaign removes temporary ×3")
	check(not profile.apply_verified_speed_purchase({"status": "verified", "product": "wrong_sku"})
		and profile.apply_verified_speed_purchase({"status": "verified", "product": SpeedServices.PRODUCT})
		and Run.Profile.new(PROFILE).speed_three_unlocked, "Only the verified speed SKU grants permanent ×3")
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
	_button(admin.sheet, "Reset speed progression").pressed.emit()
	_button(admin.sheet, "Unlock ×2").pressed.emit()
	check(sandbox_run.speed_allowed(2), "F12 grants ×2 to the sandbox")
	_button(admin.sheet, "Grant temporary ×3").pressed.emit()
	check(sandbox_run.speed_allowed(3) and not sandbox_run.profile.speed_three_unlocked, "F12 grants temporary ×3")
	_button(admin.sheet, "Grant permanent ×3").pressed.emit()
	check(sandbox_run.profile.speed_three_unlocked, "F12 grants permanent ×3 to the sandbox")
	_button(admin.sheet, "Reset speed progression").pressed.emit()
	check(not sandbox_run.speed_allowed(2) and not sandbox_run.speed_allowed(3)
		and screen.profile._snapshot() == original, "Reset affects only sandbox speed progression")
	admin.exit_admin()

func _button(parent: Control, caption: String) -> Button:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == caption:
			return button
	return null

func _capture(name: String) -> void:
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(name + ".png"))
