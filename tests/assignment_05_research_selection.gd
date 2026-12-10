extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Research := preload("res://game/progression/permanent_research.gd")
const Profile := preload("res://game/progression/profile.gd")
const FIRST := "endless_hp_01"
const SECOND := "endless_hp_02"
const GATED := "endless_hp_03"
const PROFILE_PATH := "user://assignment-05-profile.json"
var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func press(point: Vector2, down: bool, touch := false) -> void:
	var event: InputEvent
	if touch:
		event = InputEventScreenTouch.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
	event.window_id = root.get_window_id()
	event.position = root.get_final_transform() * point
	event.pressed = down
	if not touch:
		event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func click(control: Control, touch := false) -> void:
	var point := control.get_global_transform_with_canvas() * (control.size / 2.0)
	await press(point, true, touch)
	await press(point, false, touch)

func node_point(panel, id: String) -> Vector2:
	return panel.map.get_global_transform_with_canvas() * (panel.map.positions[id] * panel.map.zoom + panel.map.offset)

func selected(panel, id: String) -> bool:
	return panel.selected == id and panel.map.selected == id and panel.map.positions.has(id) \
		and panel.title.text == Research.node(id).name

func cleared(panel) -> bool:
	return panel.selected.is_empty() and panel.map.selected.is_empty() and panel.buy.disabled \
		and panel.title.text == "Select a research node" and panel.description.text.is_empty() \
		and panel.node_reward_icon.texture == null and panel.feedback.text.is_empty() and panel.buy.tooltip_text.is_empty()

func _verify() -> void:
	var data_root := OS.get_environment("XDG_DATA_HOME").simplify_path()
	var user_root := ProjectSettings.globalize_path("user://").simplify_path()
	if data_root.is_empty() or not user_root.begins_with(data_root + "/") or DisplayServer.get_name() == "headless" \
			or FileAccess.file_exists(PROFILE_PATH):
		printerr("BLOCKED: rendered display and fresh disposable XDG_DATA_HOME required")
		quit(2)
		return
	print("Disposable fixture path ", user_root)
	root.size = Vector2i(1600, 900)
	var screen := Screen.instantiate()
	screen.profile_path = PROFILE_PATH
	screen.campaign_path = "user://assignment-05-run.json"
	root.add_child(screen)
	await process_frame
	var profile: Profile = screen.profile
	profile.crystals = 10000
	check(profile.save_tutorial({"completed": ["research_tree"], "skipped": [], "encountered": []}), "Fixture saved")
	screen._research()
	await process_frame
	var panel = screen.permanent_research
	check(panel.map.positions.size() == 1 and selected(panel, Research.ROOT) and not panel.buy.disabled,
		"Normal Research starts with its visible, purchasable root")
	for branch in panel.tabs:
		await click(panel.tabs[branch])
		check(selected(panel, Research.ROOT), "Normal category retains the visible root: %s" % branch)

	for button: Button in screen.overlay.find_children("*", "Button", true, false):
		if button.text == "Endless Research":
			await click(button)
			break
	check(panel.catalog == Research.ENDLESS and panel.map.positions.size() > 1 and cleared(panel),
		"Endless opens with multiple nodes and no implicit purchase target")
	await click(panel.tabs.army, true)
	var point := node_point(panel, FIRST)
	await press(point, true, true)
	await press(point, false, true)
	check(selected(panel, FIRST) and not panel.buy.disabled, "Touch selects the exact visible affordable node")
	await click(panel.tabs[""])
	check(selected(panel, FIRST), "All branches retains a still-visible choice")
	await click(panel.tabs.army)
	check(selected(panel, FIRST), "Filtering back to the same branch retains the choice")
	var balance := profile.crystals
	for branch in ["slots", "economy", "evolution"]:
		await click(panel.tabs[branch])
		check(not panel.map.positions.has(FIRST) and cleared(panel), "Category clears the hidden node: %s" % branch)
		await click(panel.buy)
		panel.buy.pressed.emit()
	check(profile.crystals == balance and profile.research_ledger.is_empty(), "Disabled and stale purchase actions spend nothing")
	panel._filter("empty_fixture")
	check(panel.map.positions.is_empty() and cleared(panel), "An empty map clears all selection details")

	await click(panel.tabs.army)
	point = node_point(panel, FIRST)
	await press(point, true)
	panel.tabs.slots.pressed.emit()
	await press(point, false)
	check(cleared(panel), "A map click released after a filter change does not select a node")
	await click(panel.tabs.army)
	var second_point := node_point(panel, SECOND)
	await press(second_point, true)
	await press(second_point, false)
	check(selected(panel, SECOND) and panel.buy.disabled and not panel.feedback.text.is_empty(), "Missing prerequisite blocks visible node")
	panel.buy.pressed.emit()
	check(profile.crystals == balance and profile.research_ledger.is_empty(), "Activation rechecks prerequisites")

	point = node_point(panel, FIRST)
	await press(point, true)
	await press(point, false)
	profile.campaign_active = true
	panel.buy.pressed.emit()
	check(profile.crystals == balance and panel.buy.disabled, "Campaign state changed after selection blocks spending")
	profile.campaign_active = false
	profile.crystals = Research.cost(FIRST) - 1
	panel.buy.pressed.emit()
	check(profile.crystals == Research.cost(FIRST) - 1 and profile.research_ledger.is_empty() and panel.buy.disabled,
		"Funds changed after selection block spending")
	profile.crystals = balance
	panel._refresh()
	await click(panel.buy)
	check(selected(panel, FIRST) and panel.buy.disabled and profile.research_level(FIRST) == 1
		and profile.crystals == balance - Research.cost(FIRST), "Visible purchase spends the exact cost once on the selected ID")
	panel.buy.pressed.emit()
	check(profile.research_level(FIRST) == 1 and profile.crystals == balance - Research.cost(FIRST), "Repeated activation cannot double-charge")

	panel.map._select_at(panel.map.positions[GATED] * panel.map.zoom + panel.map.offset)
	check(selected(panel, GATED) and panel.buy.disabled and "Endless Wave 10" in panel.feedback.text,
		"Wave clearance gate remains in force")
	var reloaded := Profile.new(PROFILE_PATH)
	var payments: Array = reloaded.research_ledger.get(FIRST, [])
	check(not reloaded.unreadable and reloaded.crystals == profile.crystals and reloaded.research_ledger.size() == 1
		and payments.size() == 1 and int(payments[0]) == Research.cost(FIRST),
		"Reload preserves the exact balance and isolated purchase ledger")
	screen.queue_free()
	await process_frame
	print("Assignment 05 rendered research selection: ", "PASS" if failures == 0 else "FAIL")
	quit(int(failures > 0))
