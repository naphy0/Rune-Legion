extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Art := preload("res://game/components/visual_assets.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)

func _run() -> void:
	var capture := OS.get_environment("RUNE_PREPARATION_CAPTURE")
	root.size = Vector2i(1920, 1080) if not capture.is_empty() else Vector2i(1024, 576)
	var player := Run.Profile.new("")
	var run := Run.new(player, "", false)
	check(run.start_campaign("whispering_forest", "Normal"), "Starting chapter is available")
	player.grant(24)
	run.wave = 4
	run.highest = 3
	run.gold = 430
	run.shop.state.essence = 72
	run.grid = ["Knight", "Mage", "Tank", "Archer", "Mage", "Healer", "Assassin", "Mage", "Knight"]
	run.shop.state.slots[0] = {"id": "war_drum", "level": 2}
	run.shop.state.slots[1] = {"id": "flame_orb", "level": 1}
	run.shop.state.slots[2] = {"id": "guardian_shield", "level": 1}
	run.shop.state.unread_stock = false
	run.cores.state.sockets[0] = "golden"
	run.cores.state.paid = 4
	var roster := [
		["Knight", "N", Vector2(0.74, 0.75)],
		["Mage", "R", Vector2(0.43, 0.27)],
		["Archer", "SSR", Vector2(0.17, 0.60)],
		["Tank", "SR", Vector2(0.91, 0.46)],
		["Healer", "UR", Vector2(0.39, 0.92)],
	]
	for slot in roster.size():
		var fixture: Array = roster[slot]
		var id: int = Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == fixture[0] and hero.rarity == fixture[1])
		run.army[slot] = Run.new_recruit(id)
		run.army[slot].deployment = [fixture[2].x, fixture[2].y]
	var screen := Scene.instantiate()
	screen.run = run
	screen.profile = player
	root.add_child(screen)
	await process_frame
	screen.tutorial.skip_all()
	screen.refresh()
	screen.status("Drag allies to deploy them. Choose Fight when ready.")

	for path: String in [
		"branding/rune_legion_logo.png", "ui/header_background.webp", "ui/hud_frame.png",
		"ui/foundry_frame.png", "ui/reel_background.png", "ui/panel_background.png",
		"ui/section_header.png", "ui/absorption_icon.png", "ui/battlefield_frame.png",
		"ui/spin_button.png", "ui/fight_button.png", "ui/core_socket.png", "ui/relic_socket.png",
		"reward_icons/gold.png", "reward_icons/essence.png", "reward_icons/crystals.png",
	]:
		check(Art.premium_texture(path) is Texture2D, "Premium texture loads: " + path)
	check(DisplayServer.get_name() == "headless" or (screen.field.forest_background == Art.premium_battlefield("whispering_forest", 0)
		and screen.field.forest_background is Texture2D), "Battlefield retains the premium forest entrance")
	check(screen.spin_button.get_theme_stylebox("normal").texture == Art.premium_texture("ui/spin_button.png"), "Spin uses the premium artwork")
	check(screen.wave_button.get_theme_stylebox("pressed").texture == Art.premium_texture("ui/fight_button.png"), "Fight pressed uses the premium artwork")
	check(screen.core_panel.sockets[0].get_theme_stylebox("normal").texture == Art.premium_texture("ui/core_socket.png")
		and screen.relic_shop_panel.relic_buttons[0].get_theme_stylebox("normal").texture == Art.premium_texture("ui/relic_socket.png"), "Both bars use their premium socket artwork")
	check(screen.lives_label.text.count("♥") == 3 and screen.hud.text.contains("5 / 5"), "HUD shows remaining hearts and army capacity")
	check(screen.field.get_global_rect().size.x > screen.size.x * 0.70, "Battlefield occupies more than 70 percent of screen width")
	check(screen.grid.get_global_rect().end.x < screen.field.get_global_rect().position.x, "Foundry and battlefield occupy distinct lanes")
	check(not screen.wave_button.disabled and not screen.pause_button.disabled and not screen.speed_button.disabled, "Preparation actions are available")
	for item: Button in [screen.help_button, screen.spin_button, screen.wave_button, screen.absorb_button,
			screen.pause_button, screen.speed_button, screen.shop_button]:
		check(Rect2(Vector2.ZERO, screen.size).encloses(item.get_global_rect()) and item.get_global_rect().size.y >= screen.size.y * 0.042,
			"Primary controls fit the landscape frame at touch-friendly heights")

	var anchor: Vector2 = screen.field.ground_point(run.deployment_position(2))
	var body := anchor - Vector2(0, 63)
	var point: Vector2 = root.get_final_transform() * (screen.field.get_global_transform_with_canvas() * body)
	for touch in [false, true]:
		for down in [true, false]:
			var event: InputEvent
			if touch:
				event = InputEventScreenTouch.new()
			else:
				event = InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.global_position = point
			event.position = point
			event.pressed = down
			event.window_id = root.get_window_id()
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
		check(screen.selected == 2 and screen.hero_panel.visible, "Enlarged sprite body opens inspection with %s" % ("touch" if touch else "mouse"))
		screen.return_button.pressed.emit()
	check(screen.grid.wins.size() == 1 and screen.grid.symbols_art[0].size.y == 37
		and screen.grid.cards[0].size.y <= screen.grid.cell_step.y, "Expanded symbol and win line fit inside the reel row")

	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_width() >= 1920 and image.get_height() >= 1080 and image.save_png(capture) == OK,
			"Captured the 1920×1080 approval screenshot")
	run.cores.state.paid = 2
	var starting_gold := run.gold
	var price := run.spin_cost()
	var board := ["Knight", "Mage", "Tank", "Archer", "Healer", "Knight", "Assassin", "Tank", "Mage"]
	await screen.spin_reels(board)
	var gold_counter: Label = screen.currencies.find_child("gold", true, false)
	check(run.gold == starting_gold - price and gold_counter.text == "Gold %d" % run.gold
		and screen.grid.symbols == board, "Spin resolves the reels and updates Gold in the HUD")
	run.cores.state.sockets[0] = "reverse"
	screen.refresh()
	var nudges := run.nudges_remaining()
	check(screen.reverse_buttons[0].visible and not screen.reverse_buttons[0].disabled, "Reverse Rune exposes the upward Nudge")
	screen.reverse_buttons[0].pressed.emit()
	check(run.nudges_remaining() == nudges - 1 and run.grid[0] == board[3] and screen.grid.symbols == run.grid,
		"Reverse Nudge rotates the reel and updates the displayed board")
	print("Phase 6.9 preparation: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
