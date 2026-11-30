extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const MISS := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]
const SINGLE := ["Mage", "Tank", "Archer", "Healer", "Assassin", "Mage", "Knight", "Knight", "Knight"]
const PATH := "user://phase_4a3_1_rendered.json"

var screen: Control
var run: Run
var profile := Profile.new("")
var capture_dir := ""
var checks := 0
var failures := 0
var saw_highlight := false
var saw_removal := false
var saw_fall := false
var saw_cascade_summon := false
var screenshot_pending := 0

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	call_deferred("_run")

func _run() -> void:
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	run = Run.new(profile, PATH)
	run.gold = 10000
	await open_campaign()
	check(screen.core_panel.sockets.size() == 8, "Eight visible sockets")
	for index in 8:
		check(screen.core_panel.sockets[index].text.contains("Empty" if index < 4 else "Locked"), "Socket state is visible")
	await capture("01-foundry-sockets.png")
	_check_layout()
	if DisplayServer.get_name() != "headless":
		var previous_size := root.size
		root.size = Vector2i(1280, 720)
		await process_frame
		_check_layout()
		root.size = Vector2i(1536, 864)
		await process_frame
		_check_layout()
		root.size = previous_size
		await process_frame
	for index in 4:
		run.spin(MISS)
	screen.refresh()
	check(run.cores.state.paid == 4 and screen.overlay == null, "Reward is absent before paid spin five")
	screen.spin_reels(MISS)
	check(screen.rolling and screen.overlay == null and screen.spin_button.disabled, "Milestone decision waits for spin animation")
	await click(screen.spin_button)
	await click(screen.core_panel.sockets[0], true)
	check(run.cores.state.paid == 5 and not run.can_manage_cores(), "Rapid input cannot interrupt the spin or open socket management")
	await wait_spin()
	check(screen.overlay != null and run.cores.state.offer.size() == 3, "Fifth paid spin opens three choices")
	await capture("02-core-selection.png")
	var first_id: String = run.cores.state.offer[0]
	await click(find_button("Offer" + first_id), true)
	check(screen.overlay == null and run.cores.equipped(first_id), "Touch equips an offered core")
	await click(screen.core_panel.sockets[0])
	check(screen.overlay != null, "Mouse opens the equipped core description")
	await capture("03-equipped-description.png")
	await click(find_button("CoreBack"))

	run.cores.reset()
	for index in 4:
		run.cores.equip(index, ["cascade", "lucky", "royal", "magnet"][index])
	screen.refresh()
	await click(screen.core_panel.sockets[3], true)
	await click(find_button("ClassMagnetKnight"), true)
	var knight_button := find_button("ClassMagnetKnight")
	check(run.cores.state.magnet == "Knight" and knight_button != null and knight_button.text.contains("27.27%"), "Touch selects Class Magnet and displays normalized odds")
	await capture("04-class-magnet.png")
	await click(find_button("CoreBack"))

	# The bottom row clears. A fixture weight vector guarantees three refill wins.
	run.spins = 0
	run.symbol_weights.fill(0)
	run.symbol_weights[Run.CATALOG.classes.find("Knight")] = 1
	run.army.fill({})
	run.army[0] = Run.new_recruit(0)
	run.army[1] = Run.new_recruit(0)
	run.army[2] = Run.new_recruit(0)
	screen.refresh()
	screen.spin_visual_stage.connect(_cascade_stage)
	var gold := run.gold
	screen.spin_reels(SINGLE)
	await wait_spin()
	while screenshot_pending > 0:
		await process_frame
	check(saw_highlight and saw_removal and saw_fall and saw_cascade_summon, "Rendered stage sequence highlights, removes, falls and recruits")
	check(run.cores.state.paid == 1 and run.spins == 1 and run.gold == gold - 60, "One paid spin, four line bonuses and no extra Gold charge")
	check(run.overflow() == 2 and screen.wave_button.disabled and screen.spin_button.disabled, "Overflow remains after cascade and blocks next actions")
	check(screen.summon_title.text == "Summoned · 4" and screen.summon_rows.get_child_count() == 4, "Each summon and total are visible")
	await capture("09-cascade-overflow.png")
	check(run.save(), "Save actual campaign state for rendered reload")
	await reload_campaign()
	check(run.cores.state.sockets.slice(0, 4) == ["cascade", "lucky", "royal", "magnet"] and run.overflow() == 2, "Restored campaign retains equipped cores and overflow")
	await capture("10-restored-campaign.png")

	run.cores.state.paid = 5
	run.cores.state.milestone = 5
	run.cores.state.offer = ["time", "blood", "twin"]
	run.save()
	screen.refresh()
	screen.core_panel.show_offer()
	await click(find_button("Offertime"))
	check(screen.overlay != null and run.cores.state.incoming == "time" and run.cores.equipped("cascade"), "Full sockets require a replacement decision")
	await capture("11-replacement-selection.png")
	await click(find_button("ReplaceSocket0"), true)
	check(run.cores.state.replace == 0 and run.cores.equipped("cascade"), "Touch selects a socket without discarding its core")
	await capture("12-replacement-confirmation.png")
	await reload_campaign()
	check(find_button("ConfirmReplacement") != null, "Pending confirmation is restored after reload")
	await click(find_button("CoreBack"))
	check(find_button("Offertime") != null and run.cores.equipped("cascade"), "Cancel returns to original offer")
	await click(find_button("Offertime"))
	await click(find_button("ReplaceSocket0"))
	await click(find_button("ConfirmReplacement"), true)
	check(run.cores.equipped("time") and not run.cores.equipped("cascade") and screen.overlay == null, "Touch confirms replacement into the selected socket")
	await automatic_blood()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".recovery")
	DirAccess.remove_absolute(PATH + ".bak")
	print("Phase 4A.3.1 interface: %d checks, %d failure(s) · %s" % [checks, failures, root.size])
	quit(int(failures > 0))

func _cascade_stage(kind: String, frame: Dictionary) -> void:
	if kind == "resolve" and frame.refills == 0:
		saw_highlight = not screen.grid.wins.is_empty() and screen.rolling
		await capture("05-cascade-winning-line.png")

	elif kind == "remove" and frame.refills == 1:
		screenshot_pending += 1
		await create_timer(0.16).timeout
		saw_removal = screen.grid.cards[6].modulate.a < 0.35 and screen.grid.cards[0].modulate.a == 1.0
		await capture("07-cascade-removal.png")
		screenshot_pending -= 1
	elif kind == "fall" and frame.refills == 1:
		screenshot_pending += 1
		check(screen.rolling and screen.core_panel.sockets[3].disabled and not run.select_magnet("Mage"), "Cascade animation locks class selection")
		await create_timer(0.06).timeout
		saw_fall = screen.grid.cards[0].position.y < 0 and screen.grid.cards[3].position.y < screen.grid.point(3).y and screen.cascade_label.text.begins_with("Cascade 1")
		await capture("08-cascade-falling.png")
		await click(screen.spin_button, true)
		await click(screen.wave_button)
		screenshot_pending -= 1
	elif kind == "resolve" and frame.refills == 1:
		saw_cascade_summon = screen.summon_rows.get_child_count() == 2
		await capture("06-cascade-summons-and-activations.png")

func automatic_blood() -> void:
	run.start()
	run.gold = 1000
	run.cores.equip(0, "blood")
	var knight := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == "N")
	for slot in 3:
		run.army[slot] = Run.new_recruit(knight)
	await open_campaign()
	await click(screen.formation_row.get_child(0))
	await click(screen.absorb_button, true, 0.57)
	var enable: Button
	for item in screen.overlay.find_children("*", "Button", true, false):
		if item.text == "Enable":
			enable = item
	check(enable != null, "Hold opens automatic absorption authorization")
	if enable == null:
		return
	await click(enable)
	await click(screen.absorb_button, true, 0.88)
	check(run.cores.state.blood == "Knight" and run.cores.state.uses.get("blood") == 1 and run.army_count() == 2, "Automatic absorption primes the first donor’s class and stops on release")
	screen._show_machine()
	await screen.spin_reels(MISS)
	check(run.cores.state.blood.is_empty() and Run.winning_lines(run.grid).any(func(line): return run.grid[line[0]] == "Knight"), "Automatic absorption feeds the next paid spin's guarantee")

func open_campaign() -> void:
	if is_instance_valid(screen):
		screen.queue_free()
		await process_frame
	screen = Scene.instantiate()
	screen.profile = profile
	screen.run = run
	root.add_child(screen)
	await process_frame

func reload_campaign() -> void:
	run = Run.new(profile, PATH)
	await open_campaign()

func wait_spin() -> void:
	var expires := Time.get_ticks_msec() + 12000
	while screen.rolling and Time.get_ticks_msec() < expires:
		await process_frame
	check(not screen.rolling, "Animation finishes and restores input")

func _check_layout() -> void:
	var view := root.get_visible_rect()
	for item in [screen.grid, screen.spin_button, screen.wave_button, screen.core_panel.sockets[7]]:
		var transform: Transform2D = item.get_global_transform_with_canvas()
		check(view.has_point(transform * Vector2.ONE) and view.has_point(transform * (item.size - Vector2.ONE)), "Primary control fits the landscape viewport")

func find_button(node_name: String) -> Button:
	return screen.overlay.find_child(node_name, true, false) as Button if screen.overlay != null else null

func click(control: Control, touch := false, hold := 0.0) -> void:
	if control == null:
		check(false, "Requested control is present")
		return
	var position: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	for pressed in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.position = root.get_final_transform() * position
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = position
			event.pressed = pressed
			root.push_input(event, true)
		await process_frame
		if pressed and hold > 0:
			await create_timer(hold).timeout

func capture(filename: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture_dir.path_join(filename)) == OK, "Capture " + filename)

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)
