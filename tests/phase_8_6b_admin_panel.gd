extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Session := preload("res://game/admin/session.gd")
const Actions := preload("res://game/admin/actions.gd")
const Run := Actions.Run

var failures := 0
var capture_directory := OS.get_environment("RL_ADMIN_CAPTURE")
var frame := 0
var pointer_dot: Control

func _show_pointer(position: Vector2, pressed: bool) -> void:
	if pointer_dot == null:
		return
	pointer_dot.position = position
	pointer_dot.modulate.a = 1.0 if pressed else 0.6
	pointer_dot.show()


func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func _button(parent: Node, label: String) -> Button:
	for candidate in parent.find_children("*", "Button", true, false):
		if candidate.text == label:
			return candidate
	return null

func _frame(label := "", copies := 1) -> void:
	await process_frame
	if capture_directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not label.is_empty():
		image.save_png(capture_directory.path_join(label + ".png"))
	for _index in copies:
		image.save_jpg(capture_directory.path_join("frames/%04d.jpg" % frame), 0.83)
		frame += 1

func _pointer(position: Vector2, press: bool, emulated := false) -> void:
	_show_pointer(position, press)
	if emulated:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_stretch_transform() * position
		touch.pressed = press
		Input.parse_input_event(touch)
		await process_frame
		return
	var event := InputEventMouseButton.new()
	event.position = root.get_stretch_transform() * position
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = press
	Input.parse_input_event(event)
	await process_frame

func _click(position: Vector2, emulated := false) -> void:
	await _pointer(position, true, emulated)
	if pointer_dot != null:
		await _frame()
	await _pointer(position, false, emulated)

func _attempt(panel: Control, value: String) -> void:
	panel.password.text = value
	panel._try_unlock()
	while panel.auth_job != null:
		await create_timer(0.05).timeout

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	if not capture_directory.is_empty():
		var layer := CanvasLayer.new()
		layer.layer = 200
		root.add_child(layer)
		pointer_dot = Control.new()
		pointer_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pointer_dot.draw.connect(func():
			pointer_dot.draw_circle(Vector2.ZERO, 13, Color("#171123"))
			pointer_dot.draw_arc(Vector2.ZERO, 12, 0, TAU, 24, Color("#ffde88"), 3.0))
		layer.add_child(pointer_dot)
		pointer_dot.hide()
	var scratch := OS.get_environment("RL_ADMIN_TEST_CODE")
	if scratch.is_empty() or Session.CODE_VERIFIER.is_empty():
		push_error("Use a build with a disposable embedded verifier and supply its test code through RL_ADMIN_TEST_CODE.")
		quit(1)
		return
	var profile := Run.Profile.new("user://admin-test-profile.json")
	var run := Run.new(profile, "user://admin-test-run.json", false)
	check(run.start_campaign("whispering_forest", "Easy", true), "Start regular campaign")
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen.tutorial.skip_all()
	await process_frame
	var panel: Control = screen.admin_panel
	check(not panel.floating.visible and not Session.unlocked, "Admin starts locked")
	var f12 := InputEventKey.new()
	f12.keycode = KEY_F12
	f12.pressed = true
	Input.parse_input_event(f12)
	await process_frame
	check(not panel.blocks_combat() and not panel.floating.visible, "No F12 activation")
	screen._settings()
	await _frame("", 7)
	var origin: Vector2 = panel.settings_target.get_global_transform_with_canvas() * (panel.settings_target.size / 2.0)
	for _i in 4:
		await _click(origin)
	check(panel.tap_count == 4, "Settings counter")
	screen._main_menu()
	screen._settings()
	await process_frame
	check(panel.tap_count == 0, "Settings departure resets taps")
	origin = panel.settings_target.get_global_transform_with_canvas() * (panel.settings_target.size / 2.0)
	for index in 10:
		await _click(origin, index >= 5)
		check(is_instance_valid(panel.auth_card) == (index == 9), "Prompt appears exactly on tap ten")
		await _frame("", 2)
	if not is_instance_valid(panel.auth_card):
		quit(1)
		return
	check(panel.password.secret and panel.auth_card.find_children("*", "FileDialog", true, false).is_empty()
		and panel.auth_card.find_children("*", "Button", true, false).size() == 2, "Authentication only offers direct masked entry")
	if capture_directory.is_empty():
		await _attempt(panel, scratch + " wrong")
		check(not Session.unlocked and panel.auth_status.text == "Incorrect access code.", "Wrong code is rejected")
		for _i in 2:
			await _attempt(panel, scratch + " wrong")
		check(not Session.unlocked and Session.retry_at > Time.get_ticks_msec(), "Three failed attempts trigger a cooldown")
		panel.password.text = scratch
		panel._try_unlock()
		check(panel.auth_job == null, "Cooldown blocks the correct code temporarily")
		Session.retry_at = 0
	panel.password.text = scratch
	await _frame("", 12)
	await _attempt(panel, scratch)
	await _frame("", 12)
	check(Session.unlocked and panel.blocks_combat() and screen.run == run, "Unlock uses the original game")
	check(_button(panel, "Minimize") != null and _button(panel, "Minimize and Return to Game") == null, "A single minimize action")
	check(not screen._set_speed(2) and not screen._set_speed(3), "Authenticated Admin on fresh account is limited to ×1")
	for method in ["unlock_map", "grant_research"]:
		check(not panel.actions.has_method(method), "Removed Admin method: " + method)
	check(not run.has_method("admin_jump_to"), "Removed stage teleportation")
	panel.tabs.current_tab = 4
	for fixture in [["Tactical Skills", "shop", 63], ["Rune Cores", "cores", 48]]:
		var section: Control = panel.tabs.find_child(fixture[0], true, false)
		var picker: OptionButton = section.find_child("ItemPicker", true, false)
		var preview: TextureRect = section.find_child("SelectedArtwork", true, false)
		var art := preload("res://game/components/visual_assets.gd")
		check(picker.item_count == fixture[2], "All entries are present")
		for index in picker.item_count:
			var id: String = picker.get_item_metadata(index)
			var source: Dictionary = Run.Shop.DATA.relics if fixture[1] == "shop" else Run.Cores.DATA.cores
			var icon: Texture2D = picker.get_item_icon(index)
			check(icon != null and icon == art.approved_icon(fixture[1], id)
				and picker.get_item_text(index) == source[id].name
				and picker.get_popup().get_item_icon_max_width(index) == 44, "Menu entry matches source art and name")
		await process_frame
		await process_frame
		picker.show_popup()
		await _frame("v2-" + String(fixture[1]) + "-dropdown", 0)
		picker.get_popup().hide()
		await process_frame
		picker.select(1)
		picker.item_selected.emit(1)
		check(preview.texture == art.approved_icon(fixture[1], picker.get_selected_metadata()), "Selection updates preview")
		var search: LineEdit = section.find_children("*", "LineEdit", true, false).filter(func(item): return item.placeholder_text == "Search by name")[0]
		var query := picker.get_item_text(1)
		search.text = query
		search.text_changed.emit(query)
		check(picker.item_count >= 1 and picker.item_count < fixture[2] and picker.get_item_text(0).containsn(query), "Filtering preserves matching icon entries")
		search.clear()
		search.text_changed.emit("")
	if pointer_dot != null:
		pointer_dot.hide()
	for index in 6:
		panel.tabs.current_tab = index
		await _frame("0%d-%s" % [index + 1, panel.TABS[index].to_snake_case()], 12)
		check(panel.tabs.get_child(index).get_child_count() == 1, "Each category constructs content")
	check(panel.actions.backup(), "Back up actual profile and run")
	var original: int = profile.crystals
	check(panel.actions.resource("Rune Crystals", 1000, true), "Change Crystals")
	check(profile.crystals == original + 1000 and profile.admin_assisted, "Profile records assistance")
	check(FileAccess.file_exists(Actions.SAFETY_COPY), "Safety copy before first change")
	check(panel.actions.restore() and profile.crystals == original, "Restore a validated backup")
	check(panel.actions.resource("Gold", 400, true) and run.gold == 1100, "Run resources save")
	check(panel.actions.resource("Essence", 100, true) and run.shop.state.essence == 100, "Essence saves")
	check(not panel.actions.resource("Lives", -1, false), "Invalid amount is rejected")
	check(panel.actions.unlock_asset("Tactical Skill", "wooden_watchtower"), "Unlock implemented skill")
	check(panel.actions.grant_asset("Tactical Skill", "aegis_charm", 2), "Grant ranked skill")
	check(panel.actions.grant_asset("Rune Core", "twin", 1), "Grant Core in an open socket")
	check(run.admin_set_character("Mage", "R", 18, 2, 0) >= 0, "Summon an evolved character")
	check(run.admin_set_character("Mage", "SR", 20, 2, 1, 2) >= 0, "Edit character's rarity, level and branch")
	check(run.admin_give_imprint(2, "buildup", 3, -1), "Grant ranked imprint")
	check(run.admin_set_character("Jester", "Special", 28, 2, 1) >= 0, "Summon evolved two-slot Jester")
	check(run.occupied_slots() == 5, "Jester costs two capacity")
	var reload := Run.new(Run.Profile.new(profile.path), run.save_path, false)
	check(reload.active and reload.army_count() == 4 and reload.profile.admin_assisted, "Reload normal checkpoint with Admin edits")
	check(not profile.speed_three_unlocked and not profile.speed_two_unlocked, "No purchase or speed grant recorded")
	Session.free_spins = true
	Session.invincible = true
	Session.premium_preview = true
	check(run.free_spin() and not screen._set_speed(2) and not screen._set_speed(3), "Premium preview cannot bypass Stage 5")
	var marker: String = screen._reset_marker()
	var reset_profile := Run.Profile.new("user://admin-reset-test.json")
	check(reset_profile.apply_verified_speed_purchase({"status": "verified", "product": "rune_legion_speed_x3"}), "Verified purchase fixture")
	screen.profile_path = reset_profile.path
	screen.campaign_path = "user://admin-reset-test-run.json"
	check(Run.Store.write(screen._reset_marker(), {"confirmed": true, "premium_owned": true}), "Write reset marker")
	check(screen._erase_progress() == OK, "Run account reset transaction")
	var reset_again := Run.Profile.new(reset_profile.path)
	check(reset_again.speed_three_unlocked and not reset_again.speed_two_unlocked and not Session.premium_preview, "Reset preserves real Premium and clears speed progress and preview")
	screen.profile_path = marker.trim_suffix(".reset_pending")
	screen.campaign_path = run.save_path
	Session.premium_preview = true
	Session.free_spins = true
	Session.invincible = true
	panel.tabs.current_tab = 0
	await _frame("v2-quick-actions", 0)
	panel.minimize()
	await _frame("", 12)
	check(panel.floating.visible and not panel.blocks_combat(), "Minimize to floating button")
	var badge_position: Vector2 = panel.floating.get_global_rect().get_center()
	await _pointer(badge_position, true)
	for offset in [Vector2(-90, 140), Vector2(-190, 350), Vector2(-350, 600)]:
		var motion := InputEventMouseMotion.new()
		_show_pointer(badge_position + offset, true)
		motion.position = root.get_stretch_transform() * (badge_position + offset)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(motion)
		await _frame("", 4)
	await _pointer(badge_position + Vector2(-350, 600), false)
	await _frame("", 10)
	check(not panel.blocks_combat() and not panel.floating.get_global_rect().get_center().is_equal_approx(badge_position), "Drag moves the button without reopening")
	await _click(panel.floating.get_global_rect().get_center())
	await _frame("", 12)
	check(panel.blocks_combat(), "Tap reopens without the code")
	panel.minimize()
	screen._resume_campaign()
	screen._start_battle()
	check(screen.battle != null, "Regular battle starts with edited formation")
	if screen.battle != null:
		panel.open_panel()
		var current_time: float = screen.battle.elapsed
		screen._process(0.05)
		check(screen.battle.elapsed == current_time, "Expanded panel pauses combat")
		panel.tabs.current_tab = 3
		check(_button(panel, "Spawn Enemy or Boss") == null and _button(panel, "Open Stage") == null, "No spawning or teleport controls")
		screen.paused = true
		var same_battle: Variant = screen.battle
		panel.minimize()
		check(screen.paused and screen.battle == same_battle, "Minimize preserves pause and battle state")
		panel.open_panel()
		_button(panel, "Force Victory").pressed.emit()
		check(run.wave == 2, "Victory passes through normal settlement")
	panel.minimize()
	screen._finish_battle()
	screen.refresh()
	screen.speed_button.pressed.emit()
	check(screen.speed == 1 and is_instance_valid(screen.overlay), "Gameplay speed control shows Stage 5 lock")
	await _frame("v2-fresh-speed", 0)
	screen._close()
	check(not profile.credit_wave("other-map", 5, 0, 1, "", 0, "fallen_kingdom", "Easy").is_empty()
		and not profile.speed_two_unlocked, "Another map does not satisfy the introductory gate")
	check(not profile.credit_wave("intro-clear", 5, 0, 1, "", 0, "whispering_forest", "Easy").is_empty()
		and profile.speed_two_unlocked, "Intro Stage 5 unlocks ×2")
	check(screen._set_speed(3), "Stage 5 and preview together allow ×3")
	panel.open_panel()
	panel.tabs.current_tab = 5
	await _frame("v2-settings", 0)
	var premium_toggle := _button(panel.sheet, "ON")
	premium_toggle.set_pressed_no_signal(false)
	premium_toggle.toggled.emit(false)
	check(screen.speed == 2 and not Session.premium_preview and not screen._set_speed(3), "Turning preview off falls back to ×2")
	_button(panel, "Lock Admin Panel").pressed.emit()
	await _frame("", 16)
	check(not panel.floating.visible and not Session.unlocked and not Session.invincible and not Session.premium_preview and not run.free_spin(), "Lock removes access and temporary switches")
	check(screen.speed == 2 and not profile.speed_three_unlocked, "Normal speed permissions restored")
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await process_frame
	print("Phase 8.6B Admin Panel: %d failures" % failures)
	quit(failures)
