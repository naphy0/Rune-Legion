extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Premium := preload("res://game/components/preparation_theme.gd")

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

	for id in ["foundry", "battlefield_frame", "reel_plate", "teal_button", "gold_button", "socket",
		"army", "help", "home", "info", "lock", "pause", "play", "research", "shop", "speed", "spin"]:
		check(Premium.art(id) is Texture2D, "Imported SunGraphica texture loads: " + id)
	check(screen.spin_button.get_theme_stylebox("normal").texture == Premium.art("gold_button"), "Spin uses the illustrated gold button")
	check(screen.wave_button.get_theme_stylebox("pressed").texture == Premium.art("gold_button"), "Fight pressed uses the illustrated gold button")
	check(screen.core_panel.sockets[0].get_theme_stylebox("normal").texture == Premium.art("socket")
		and screen.relic_shop_panel.relic_buttons[0].get_theme_stylebox("normal").texture == Premium.art("socket"), "Socket artwork is used in both bars")
	check(screen.lives_label.text.count("♥") == 3 and screen.hud.text.contains("5 / 5"), "HUD shows remaining hearts and army capacity")
	check(screen.field.get_global_rect().size.x > screen.size.x * 0.70, "Battlefield occupies more than 70 percent of screen width")
	check(screen.grid.get_global_rect().end.x < screen.field.get_global_rect().position.x, "Foundry and battlefield occupy distinct lanes")
	check(not screen.wave_button.disabled and not screen.pause_button.disabled and not screen.speed_button.disabled, "Preparation actions are available")
	for item: Button in [screen.help_button, screen.spin_button, screen.wave_button, screen.absorb_button,
			screen.pause_button, screen.speed_button, screen.shop_button]:
		check(Rect2(Vector2.ZERO, screen.size).encloses(item.get_global_rect()) and item.get_global_rect().size.y >= screen.size.y * 0.042,
			"Primary controls fit the landscape frame at touch-friendly heights")

	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_width() >= 1920 and image.get_height() >= 1080 and image.save_png(capture) == OK,
			"Captured the 1920×1080 approval screenshot")
	print("Phase 6.9 preparation: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
