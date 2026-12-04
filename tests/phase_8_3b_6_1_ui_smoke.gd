extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Loop := preload("res://game/components/interface_loop.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Settings := preload("res://game/components/visual_settings.gd")
var failures := 0
var output := OS.get_environment("RUNE_UI_CAPTURES")

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var profile := Run.Profile.new("")
	var run := Run.new(profile, "", false)
	run.start_campaign("whispering_forest", "Easy", true)
	var screen := Screen.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	screen.tutorial.skip_all()
	screen._resume_campaign()
	var vortex := _loops(screen.absorb_button, "absorption")[0]
	check(screen.absorb_button.size == Vector2(122, 122) and screen.absorb_button.position.x == 35, "Absorption occupies its upper-left 122 px control")
	check(Loop.CLIPS.absorption.frames.size() == 12, "Vortex timeline retains 12 time slots")
	run.shop.state.essence = 50
	run.shop.state.stock = [{"id": "aegis_charm", "sold": false}, {"id": "decoy_dummy", "sold": false},
		{"id": "reinforced_barricade", "sold": false}]
	run.cores.equip(0, "tricksters_note")
	screen.refresh()
	screen.relic_shop_panel.show_shop()
	check(screen.overlay.find_children("RelicOffer*", "Button", true, false).size() == 3, "Three offers appear")
	check(screen.overlay.find_children("TacticalSlot*", "Button", true, false).size() == 8, "All eight slots appear below the shop")
	check(screen.core_panel.sockets.size() == 8 and screen.core_panel.sockets[0].size.x >= 84, "All eight enlarged core sockets appear")
	var merchant := _loops(screen.overlay, "merchant")[0]
	var cat := _loops(screen.overlay, "cat")[0]
	var merchant_transform := merchant.get_global_rect()
	var cat_transform := cat.get_global_rect()
	await _capture("shop")
	await _measure_shop()
	await _preview("merchant-cat", Rect2(685, 269, 475, 285), 18, 0.12)
	var first_frame := merchant.index
	await create_timer(0.28).timeout
	check(merchant.index != first_frame and merchant.get_global_rect() == merchant_transform
		and cat.get_global_rect() == cat_transform, "Shop idle frames advance at fixed anchors")
	var before: int = run.shop.state.essence
	_press(screen, "RelicOffer0")
	check(run.shop.level("aegis_charm") == 1 and run.shop.state.essence == before - 3, "Purchase refreshes shop loadout")
	check(screen.overlay.find_child("TacticalSlot0", true, false).icon == Art.approved_icon("shop", "aegis_charm"),
		"Purchased icon appears in its shop slot")
	var refund := run.shop.refund(0)
	before = run.shop.state.essence
	_press(screen, "TacticalRecycle")
	check(screen.relic_shop_panel.recycling and not screen.overlay.find_child("TacticalSlot0", true, false).disabled,
		"Permanent red X enters recycling mode")
	_press(screen, "TacticalSlot0")
	check(screen.overlay.find_child("ConfirmRecycle", true, false) != null, "Recycling asks for confirmation")
	await _capture("recycle")
	_press(screen, "CancelRecycle")
	check(run.shop.level("aegis_charm") == 1 and run.shop.state.essence == before, "Cancel preserves item and Essence")
	_press(screen, "TacticalRecycle")
	_press(screen, "TacticalSlot0")
	_press(screen, "ConfirmRecycle")
	check(run.shop.level("aegis_charm") == 0 and run.shop.state.essence == before + refund, "Confirmation applies the existing refund")
	before = run.shop.state.essence
	var reroll_cost := run.shop.reroll_cost()
	_press(screen, "TacticalReroll")
	check(run.shop.state.essence == before - reroll_cost and run.shop.reroll_cost() == reroll_cost + 1
		and run.shop.state.stock.size() == 3, "Dice rerolls three offers and escalates cost")
	run.shop.state.essence = 0
	screen.relic_shop_panel.show_shop()
	var rerolls: int = run.shop.state.rerolls
	_press(screen, "TacticalReroll")
	check(run.shop.state.rerolls == rerolls and run.shop.state.essence == 0,
		"Unaffordable reroll shows details without changing stock or cost")
	merchant = _loops(screen.overlay, "merchant")[0]
	screen._close()
	check(not merchant.is_processing(), "Merchant stops immediately when the shop closes")
	screen.absorb_button.pressed.emit()
	check(screen.absorption_mode and vortex.visible, "Absorption switches on through its control")
	await _capture("absorption")
	await _preview("vortex", Rect2(482, 254, 132, 133), 15, 0.12)
	screen.absorb_button.pressed.emit()
	check(not screen.absorption_mode, "Absorption switches off through its control")
	screen._main_menu()
	await _capture("menu")
	await _preview("menu", Rect2(0, 0, 1920, 1080), 20, 0.12)
	check(screen.menu_glow != null, "Original menu uses localized glow material")
	var phase: float = screen.menu_glow.get_shader_parameter("phase")
	await create_timer(0.20).timeout
	check(not is_equal_approx(phase, float(screen.menu_glow.get_shader_parameter("phase"))), "Menu glow advances")
	screen._close()
	check(screen.menu_glow == null, "Menu glow stops on exit")
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.6.1 interfaces: %d failures" % failures)
	quit(failures)

func _loops(parent: Node, clip: String) -> Array[Loop]:
	var matches: Array[Loop] = []
	for node in parent.find_children("*", "TextureRect", true, false):
		if node is Loop and node.clip == clip:
			matches.append(node)
	return matches

func _press(screen: Control, name: String) -> void:
	var button := screen.overlay.find_child(name, true, false) as Button
	check(button != null and not button.disabled, "Interactive " + name)
	if button != null and not button.disabled:
		button.pressed.emit()

func _capture(name: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))

func _measure_shop() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var prior := Settings.reduced
	var samples: Array[float] = []
	for reduced in [true, false]:
		Settings.reduced = reduced
		await create_timer(0.3).timeout
		var start := Time.get_ticks_usec()
		for frame in 30:
			await RenderingServer.frame_post_draw
		samples.append(float(Time.get_ticks_usec() - start) / 30000.0)
	Settings.reduced = prior
	print("Shop render interval, reduced %.2f ms/frame, animated %.2f ms/frame" % [samples[0], samples[1]])

func _preview(name: String, design_rect: Rect2, frames: int, seconds: float) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	for index in frames:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var scale := Vector2(image.get_size()) / Vector2(1920, 1080)
		var clip := Rect2i(design_rect.position * scale, design_rect.size * scale)
		image.get_region(clip).save_png(output.path_join("%s-%02d.png" % [name, index]))
		await create_timer(seconds).timeout
