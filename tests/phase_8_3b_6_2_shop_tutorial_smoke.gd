extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const LESSON := "buy_relic"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var profile := Run.Profile.new("")
	var run := Run.new(profile, "", false)
	run.start_campaign("whispering_forest", "Easy", true)
	var screen := Screen.instantiate()
	if not screen.has_method("_resume_campaign"):
		printerr("FAIL: Campaign screen script loads")
		screen.free()
		quit(1)
		return
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen._resume_campaign()
	check(profile.tutorial.completed.is_empty() and profile.tutorial.skipped.is_empty(), "Fresh tutorial profile")
	await _shop_lesson(screen)
	screen._close()
	screen.guide.help()
	var replay := _button_with_text(screen.overlay, "Replay Tutorial")
	check(replay != null, "Help presents Replay Tutorial")
	if replay != null:
		await _click(replay)
		check(not screen.tutorial.is_done(LESSON), "Replay clears completed shop guidance")
		await _shop_lesson(screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.6.2 shop tutorial: %d failures" % failures)
	quit(failures)

func _shop_lesson(screen: Control) -> void:
	# Arrange the post-battle tutorial checkpoint without replaying earlier lessons.
	for id in screen.Tutorial.ids():
		if id != LESSON:
			screen.tutorial.resolve(id, false)
	var run: Run = screen.run
	run.shop.state.slots[0] = {}
	run.shop.state.essence = 10
	run.shop.state.stock = [{"id": "aegis_charm", "sold": false}, {"id": "decoy_dummy", "sold": false},
		{"id": "reinforced_barricade", "sold": false}]
	screen.refresh()
	check(screen.guide.current.get("id") == LESSON and screen.guide.target == screen.shop_button,
		"Campaign directs the player to Tactical Shop")
	await _click(screen.shop_button)
	var buy := screen.overlay.find_child("RelicOffer0", true, false) as Button if is_instance_valid(screen.overlay) else null
	check(buy != null and screen.guide.current.get("id") == LESSON and screen.guide.target == buy,
		"Opening the shop highlights the affordable purchase")
	if buy == null:
		return
	var output := OS.get_environment("RUNE_HOTFIX_SCREENSHOTS")
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("shop-tutorial.png"))
	await _click(buy)
	check(run.shop.level("aegis_charm") == 1 and run.shop.state.essence == 7 and screen.tutorial.is_done(LESSON),
		"Player completes the shop lesson by buying the skill")

func _button_with_text(parent: Control, caption: String) -> Button:
	for item: Button in parent.find_children("*", "Button", true, false):
		if item.text == caption:
			return item
	return null

func _click(control: Control) -> void:
	var point := root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size / 2.0))
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.window_id = root.get_window_id()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
