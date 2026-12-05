extends Control

const Session := preload("res://game/admin/session.gd")
const Actions := preload("res://game/admin/actions.gd")
const Run := Actions.Run
const Battle := preload("res://game/progression/auto_battle.gd")
const Audio := preload("res://game/audio/game_audio.gd")
const Sprite := preload("res://game/components/unit_sprite.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Campaign := Run.Campaign
const TABS := ["Quick Actions", "Characters", "Resources", "Battle", "Progression", "Settings"]
const BOUNDS := Rect2(172, 112, 1576, 856)

var screen: Control
var actions: Actions
var sheet: ColorRect
var floating: Button
var feedback: Label
var tabs: TabContainer
var active_tab := 0
var tap_count := 0
var settings_target: Control
var drag_start := Vector2.ZERO
var dragging := false
var moving := false
var drag_contact := -2
var auth_job: Thread
var auth_card: Panel
var auth_status: Label
var password: LineEdit
var unlock_button: Button
var import_button: Button
var wrong_code := false

func _init(owner_screen: Control) -> void:
	screen = owner_screen
	actions = Actions.new(owner_screen)
	z_index = 20
	mouse_filter = MOUSE_FILTER_IGNORE

func _ready() -> void:
	floating = screen._menu_button(self, "Admin", open_panel, Rect2(1720, 10, 155, 56))
	floating.name = "FloatingAdmin"
	floating.focus_mode = FOCUS_NONE
	floating.button_mask = 0
	floating.mouse_filter = MOUSE_FILTER_IGNORE
	floating.visible = Session.unlocked
	get_window().focus_exited.connect(func():
		dragging = false
		moving = false
		drag_contact = -2)
	set_process(false)

func bind_settings(card: Control) -> void:
	tap_count = 0
	settings_target = Control.new()
	settings_target.name = "SettingsInitial"
	settings_target.mouse_filter = MOUSE_FILTER_IGNORE
	screen.place(card, settings_target, 26, 15, 36, 66)
	card.tree_exiting.connect(func():
		if is_instance_valid(settings_target) and settings_target.get_parent() == card:
			tap_count = 0
			settings_target = null)

func _input(event: InputEvent) -> void:
	if is_instance_valid(floating) and floating.visible and _handle_floating(event):
		get_viewport().set_input_as_handled()
		return
	if (blocks_combat() or is_instance_valid(auth_card)) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if blocks_combat():
			minimize()
		else:
			auth_card.get_parent().queue_free()
		return
	if Session.unlocked or is_instance_valid(auth_card) or not is_instance_valid(settings_target) or not settings_target.is_visible_in_tree():
		return
	if event is InputEventScreenTouch and event.pressed:
		_count_settings_tap(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		_count_settings_tap(event.position)

func _count_settings_tap(point: Vector2) -> void:
	if not Rect2(Vector2.ZERO, settings_target.size).has_point(settings_target.get_global_transform_with_canvas().affine_inverse() * point):
		tap_count = 0
		return
	get_viewport().set_input_as_handled()
	tap_count += 1
	if tap_count == 10:
		tap_count = 0
		_show_auth()

func blocks_combat() -> bool:
	return is_instance_valid(sheet)

func _handle_floating(event: InputEvent) -> bool:
	var contact := -2
	var pressed := false
	var motion := false
	var cancelled := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		contact = -1
		pressed = event.pressed
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		contact = -1
		motion = true
	elif event is InputEventScreenTouch:
		contact = event.index
		pressed = event.pressed
		cancelled = event.canceled
	elif event is InputEventScreenDrag:
		contact = event.index
		motion = true
	if contact == -2:
		return false
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if pressed and not moving and not dragging:
		if not Rect2(floating.position, floating.size).has_point(point):
			return false
		drag_contact = contact
		drag_start = point - floating.position
		dragging = true
		return true
	if not dragging or drag_contact != contact:
		return false
	if motion:
		var destination := point - drag_start
		if moving or destination.distance_to(floating.position) >= 12:
			moving = true
			destination = destination.clamp(Vector2(10, 10), size - floating.size - Vector2(10, 10))
			# Keep the control on the outer rails, away from battle controls.
			destination.y = 10 if destination.y < size.y / 2 else size.y - floating.size.y - 10
			destination.x = minf(destination.x, 1550) if destination.y == 10 else destination.x
			floating.position = destination
		return true
	if not pressed:
		var was_dragged := moving
		moving = false
		dragging = false
		drag_contact = -2
		if not was_dragged and not cancelled and Rect2(floating.position, floating.size).has_point(point):
			open_panel()
	return true

func _shade() -> ColorRect:
	get_parent().move_child(self, -1)
	var cover := ColorRect.new()
	cover.color = Color("#090712d9")
	cover.mouse_filter = MOUSE_FILTER_STOP
	screen.place(self, cover, 0, 0, size.x, size.y)
	return cover

func _capture_focus(cover: Control) -> void:
	var previous := get_viewport().gui_get_focus_owner()
	if previous != null:
		previous.release_focus()
		var reference: WeakRef = weakref(previous)
		cover.tree_exiting.connect(func():
			var control: Control = reference.get_ref()
			if is_instance_valid(control) and control.is_visible_in_tree():
				control.grab_focus.call_deferred())

func _show_auth() -> void:
	if is_instance_valid(auth_card) or auth_job != null:
		return
	wrong_code = false
	var cover := _shade()
	auth_card = screen.premium_panel(cover, Rect2(580, 337, 760, 406), "panel_background", Vector2(24, 19))
	_capture_focus(cover)
	cover.tree_exiting.connect(func():
		if auth_job == null:
			set_process(false))
	screen.place(auth_card, screen.UI.label("Admin access", 40, screen.UI.GOLD, true), 36, 20, 680, 62)
	password = LineEdit.new()
	password.secret = true
	password.max_length = 256
	password.placeholder_text = "Access code"
	password.add_theme_font_size_override("font_size", 28)
	screen.place(auth_card, password, 38, 100, 684, 64)
	auth_status = screen.UI.label("", 24, screen.UI.IVORY)
	screen.place(auth_card, auth_status, 38, 175, 680, 60)
	unlock_button = screen._menu_button(auth_card, "Unlock", _try_unlock, Rect2(38, 242, 188, 60), true)
	screen._menu_button(auth_card, "Cancel", cover.queue_free, Rect2(244, 242, 188, 60))
	if Session.verifier().is_empty():
		import_button = screen._menu_button(auth_card, "Import access file", _import_verifier, Rect2(38, 320, 306, 58))
	password.text_submitted.connect(func(_text: String): _try_unlock())
	password.grab_focus()
	set_process(true)

func _import_verifier() -> void:
	if not Session.verifier().is_empty():
		return
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.use_native_dialog = true
	picker.add_filter("*.json", "Admin access file")
	picker.file_selected.connect(func(path: String):
		var data := Session.verifier(path)
		if is_instance_valid(auth_status):
			if data.is_empty() or not Session.verifier().is_empty() or not Run.Profile.Store.write(Session.VERIFIER_PATH, data):
				auth_status.text = "That access file could not be imported."
			else:
				auth_status.text = "Access file installed. Enter the access code."
				import_button.hide()
		picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	auth_card.add_child(picker)
	picker.popup_centered_ratio(0.7)

func _try_unlock() -> void:
	if auth_job != null or Time.get_ticks_msec() < Session.retry_at or password.text.is_empty():
		return
	var data := Session.verifier()
	if data.is_empty():
		auth_status.text = "Import your access file first."
		return
	var code := password.text
	password.clear()
	auth_job = Thread.new()
	if auth_job.start(Session.verify.bind(code, data)) != OK:
		auth_job = null
		auth_status.text = "Could not start the access check."
	else:
		auth_status.text = "Checking access code…"

func _process(_delta: float) -> void:
	if auth_job != null and not auth_job.is_alive():
		var valid: bool = auth_job.wait_to_finish()
		auth_job = null
		if valid:
			Session.failures = 0
			if is_instance_valid(auth_card) and not auth_card.get_parent().is_queued_for_deletion():
				auth_card.get_parent().queue_free()
				Session.unlocked = true
				floating.show()
				open_panel()
			else:
				set_process(false)
			return
		Session.failures += 1
		wrong_code = true
		if Session.failures >= 3:
			Session.retry_at = Time.get_ticks_msec() + Session.COOLDOWN_MS
			Session.failures = 0
		if is_instance_valid(auth_status):
			auth_status.text = "Incorrect access code."
	if not is_instance_valid(auth_card):
		if auth_job == null:
			set_process(false)
		return
	var seconds := ceili(maxi(0, Session.retry_at - Time.get_ticks_msec()) / 1000.0)
	unlock_button.disabled = seconds > 0 or auth_job != null
	password.editable = not unlock_button.disabled
	if seconds > 0:
		auth_status.text = "Too many attempts. Try again in %d seconds." % seconds
	elif wrong_code and auth_job == null and auth_status.text.begins_with("Too many"):
		auth_status.text = "Incorrect access code. You can try again."

func _exit_tree() -> void:
	if auth_job != null:
		auth_job.wait_to_finish()

func open_panel() -> void:
	if not Session.unlocked or blocks_combat() or dragging or screen.loading_transition or screen.rolling or screen.progress_reset_pending:
		return
	screen.field.cancel_pointer()
	sheet = _shade()
	_capture_focus(sheet)
	floating.hide()
	if is_instance_valid(Audio.instance):
		Audio.instance.pause_combat(true)
	var card: Control = screen.premium_panel(sheet, BOUNDS, "panel_background", Vector2(24, 19))
	screen.place(card, screen.UI.label("Admin Panel", 44, screen.UI.GOLD, true), 32, 15, 520, 62)
	screen._menu_button(card, "Minimize", minimize, Rect2(1058, 22, 180, 56))
	screen._menu_button(card, "Minimize and Return to Game", _return_to_game, Rect2(1250, 22, 290, 56)).add_theme_font_size_override("font_size", 20)
	tabs = TabContainer.new()
	tabs.add_theme_font_size_override("font_size", 27)
	screen.place(card, tabs, 32, 99, 1512, 660)
	for title: String in TABS:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
	tabs.current_tab = active_tab
	tabs.tab_changed.connect(_show_tab)
	feedback = screen.UI.label("", 25, screen.UI.IVORY)
	screen.place(card, feedback, 40, 771, 1465, 50)
	_show_tab(active_tab)

func minimize() -> void:
	if not blocks_combat():
		return
	remove_child(sheet)
	sheet.queue_free()
	sheet = null
	floating.visible = Session.unlocked
	if is_instance_valid(Audio.instance):
		Audio.instance.pause_combat(screen.paused)

func _return_to_game() -> void:
	minimize()
	if screen.run.active:
		if screen.battle == null:
			screen._resume_campaign()
		else:
			screen._close()

func _show_tab(index: int) -> void:
	active_tab = index
	for tab: ScrollContainer in tabs.get_children():
		for child: Node in tab.get_children():
			tab.remove_child(child)
			child.queue_free()
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	tabs.get_child(index).add_child(body)
	match index:
		0: _quick(body)
		1: _characters(body)
		2: _resources(body)
		3: _battle(body)
		4: _progression(body)
		5: _settings(body)

func _text(parent: Control, caption: String) -> Label:
	var label: Label = screen.UI.label(caption, 25, screen.UI.IVORY)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if parent is HFlowContainer else TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	label.custom_minimum_size.y = 38
	parent.add_child(label)
	return label

func _row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 15)
	row.add_theme_constant_override("v_separation", 10)
	parent.add_child(row)
	return row

func _button(parent: Control, caption: String, action: Callable, allowed := true) -> Button:
	var button: Button = screen.UI.button(caption, "magic")
	screen.Premium.premium_button(button, "panel_background", Vector2(22, 16))
	button.add_theme_font_size_override("font_size", 24)
	button.custom_minimum_size = Vector2(maxi(130, caption.length() * 12 + 30), 57)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.disabled = not allowed
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _picker(parent: Control, options: Array, width := 315) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(width, 55)
	picker.size_flags_vertical = SIZE_SHRINK_CENTER
	picker.add_theme_font_size_override("font_size", 24)
	picker.get_popup().add_theme_font_size_override("font_size", 24)
	screen.UI.style_choice(picker)
	parent.add_child(picker)
	_fill(picker, options)
	return picker

func _fill(picker: OptionButton, options: Array) -> void:
	picker.clear()
	for option in options:
		picker.add_item(option[0])
		picker.set_item_metadata(picker.item_count - 1, option[1])

func _choice(picker: OptionButton) -> Variant:
	return picker.get_selected_metadata() if picker.selected >= 0 else null

func _named(items: Dictionary) -> Array:
	var choices := []
	for id: String in items:
		choices.append([items[id].name, id])
	return choices

func _search(parent: Control, picker: OptionButton, options: Array) -> void:
	var search := LineEdit.new()
	search.placeholder_text = "Search by name"
	search.custom_minimum_size = Vector2(280, 55)
	search.size_flags_vertical = SIZE_SHRINK_CENTER
	search.add_theme_font_size_override("font_size", 24)
	parent.add_child(search)
	search.text_changed.connect(func(query: String):
		_fill(picker, options.filter(func(entry): return query.strip_edges().to_lower() in String(entry[0]).to_lower()))
		if picker.item_count > 0:
			picker.item_selected.emit(picker.selected))

func _number(parent: Control, maximum: int, initial: int, minimum := 0) -> SpinBox:
	var number := SpinBox.new()
	number.min_value = minimum
	number.max_value = maximum
	number.value = initial
	number.custom_minimum_size = Vector2(165, 55)
	number.size_flags_vertical = SIZE_SHRINK_CENTER
	number.get_line_edit().add_theme_font_size_override("font_size", 25)
	parent.add_child(number)
	return number

func _amount(field: SpinBox) -> int:
	var value := field.get_line_edit().text.strip_edges()
	if not value.is_valid_int() or value.length() > 10 or int(value) < field.min_value or int(value) > field.max_value:
		return -1
	return int(value)

func _report(ok: bool, success: String, failure := "This action is unavailable here or could not be saved.") -> void:
	if is_instance_valid(feedback):
		feedback.text = success if ok else failure
	screen.refresh()

func _confirm(title: String, message: String, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.dialog_text = message
	dialog.min_size = Vector2i(560, 180)
	dialog.confirmed.connect(func(): action.call(); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	sheet.add_child(dialog)
	dialog.popup_centered()

func _cheat(parent: Control, title: String, enabled: bool, change: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = title + (" · On" if enabled else " · Off")
	toggle.button_pressed = enabled
	toggle.custom_minimum_size.y = 56
	toggle.add_theme_font_size_override("font_size", 25)
	parent.add_child(toggle)
	toggle.toggled.connect(func(checked: bool):
		if checked and not actions.protect():
			toggle.set_pressed_no_signal(false)
			_report(false, "")
			return
		change.call(checked)
		toggle.text = title + (" · On" if checked else " · Off")
		_report(true, toggle.text))

func _speeds(parent: Control) -> void:
	for speed_option in [1, 2, 3]:
		_button(parent, "Speed ×%d" % speed_option,
			func(): _report(screen._set_speed(speed_option), "Speed ×%d selected for this session." % speed_option))

func _quick(body: Control) -> void:
	_text(body, "Preparation actions require an active run. Enemy actions require an active battle.")
	var row := _row(body)
	_button(row, "Add 10,000 Gold", func(): _report(actions.resource("Gold", 10000, true), "Gold added."), actions.preparing())
	_button(row, "Add 1,000 Rune Crystals", func(): _report(actions.resource("Rune Crystals", 1000, true), "Rune Crystals added."), actions.ready_to_edit())
	_button(row, "Add 100 Essence", func(): _report(actions.resource("Essence", 100, true), "Essence added."), actions.preparing())
	row = _row(body)
	_button(row, "Heal All Allies", _heal_all, actions.preparing() or actions.fighting())
	_button(row, "Defeat All Enemies", _finish_battle, actions.fighting())
	_button(row, "Restore Lives", func(): _report(actions.resource("Lives", maxi(screen.run.lives, screen.run.economy_value("starting_lives")), false), "Lives restored."), actions.preparing())
	_cheat(body, "Unlimited free spins", Session.free_spins, func(value): Session.free_spins = value)
	_speeds(_row(body))

func _resources(body: Control) -> void:
	_text(body, "Gold, Essence and Lives can be changed during preparation. Crystals belong to your profile.")
	for data in [["Gold", screen.run.gold], ["Rune Crystals", screen.profile.crystals],
			["Essence", screen.run.shop.state.essence], ["Lives", screen.run.lives]]:
		var resource_name: String = data[0]
		var enabled := actions.ready_to_edit() if resource_name == "Rune Crystals" else actions.preparing()
		var current := _text(body, "%s · %s" % [resource_name, str(data[1]) if enabled else "Unavailable"])
		var row := _row(body)
		var amount := _number(row, 999 if resource_name == "Lives" else Actions.LIMIT, 1 if resource_name == "Lives" else 100)
		for preset in ([1, 3, 5] if resource_name == "Lives" else [100, 1000, 10000]):
			_button(row, str(preset), func(): amount.value = preset, enabled)
		for add: bool in [true, false]:
			_button(row, "Add" if add else "Set", func():
				var change := func():
					var ok := actions.resource(resource_name, _amount(amount), add)
					_report(ok, resource_name + " saved.", "Enter a valid amount. Lives must remain above zero.")
					if ok:
						var values := {"Gold": screen.run.gold, "Rune Crystals": screen.profile.crystals, "Essence": screen.run.shop.state.essence, "Lives": screen.run.lives}
						current.text = "%s · %s" % [resource_name, values[resource_name]]
				if add:
					change.call()
				else:
					_confirm("Set " + resource_name + "?", "Replace the current amount in your save?", change), enabled)

func _portrait(parent: Control) -> TextureRect:
	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(125, 125)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(image)
	return image

func _characters(body: Control) -> void:
	var run: Run = screen.run
	var enabled := actions.preparing()
	_text(body, "Summon or edit your formation during preparation. Extra recruits stay in overflow.")
	var selection := _row(body)
	var formation: Array = [["New recruit", -1]]
	for slot in run.army.size():
		if not run.army[slot].is_empty():
			var hero := run.hero_at(slot)
			formation.append(["%s · %s · LV %d · Slot %d" % [hero.subclass, hero.rarity, hero.level, slot + 1], slot])
	var deployed := _picker(selection, formation, 475)
	var classes: Array = [["All classes", ""]]
	var all_forms := []
	for kind: String in Run.Growth.DATA.subclasses:
		classes.append([kind, kind])
		all_forms.append([kind, [kind, 0, 0]])
		var tiers: Array = Run.Growth.DATA.subclasses[kind]
		for tier in tiers.size():
			for branch in tiers[tier].size():
				all_forms.append([tiers[tier][branch].name, [kind, tier + 1, branch]])
	var filter := _picker(selection, classes, 250)
	var character_row := _row(body)
	var portrait := _portrait(character_row)
	var form := _picker(character_row, all_forms, 325)
	var search := LineEdit.new()
	search.placeholder_text = "Search characters"
	search.custom_minimum_size = Vector2(325, 55)
	search.size_flags_vertical = SIZE_SHRINK_CENTER
	search.add_theme_font_size_override("font_size", 24)
	character_row.add_child(search)
	var rarity := _picker(character_row, [["Common", "N"], ["Rare", "R"], ["SR", "SR"], ["SSR", "SSR"], ["UR", "UR"], ["Special", "Special"]], 170)
	var valid_form := func():
		var chosen: Variant = _choice(form)
		if chosen == null:
			portrait.texture = null
			return
		var kind: String = chosen[0]
		portrait.texture = Sprite.character_portrait({"class": kind, "visual_stage": chosen[1], "subclass": form.get_item_text(form.selected)})
		rarity.disabled = kind == "Jester"
		if rarity.disabled:
			rarity.select(5)
		elif rarity.selected == 5:
			rarity.select(0)
	var refresh_forms := func():
		var selected: int = _choice(deployed)
		var kind: String = _choice(filter)
		if selected >= 0:
			kind = run.hero_at(selected)["class"]
		var query := search.text.strip_edges().to_lower()
		_fill(form, all_forms.filter(func(entry): return (kind.is_empty() or entry[1][0] == kind) and query in String(entry[0]).to_lower()))
		valid_form.call()
	filter.item_selected.connect(func(_index: int): refresh_forms.call())
	search.text_changed.connect(func(_query: String): refresh_forms.call())
	form.item_selected.connect(func(_index: int): valid_form.call())
	var levels := _row(body)
	_text(levels, "Absorb level")
	var level := _number(levels, 1000000, 1, 1)
	for preset in [1, 5, 12, 30, 50, 80]:
		_button(levels, str(preset), func(): level.value = preset)
	var reload_hero := func(index: int):
		search.clear()
		filter.disabled = index > 0
		refresh_forms.call()
		var slot: int = deployed.get_item_metadata(index)
		if slot < 0:
			return
		var hero := run.hero_at(slot)
		level.value = hero.level
		for i in form.item_count:
			if form.get_item_text(i) == hero.subclass:
				form.select(i)
				break
		for i in rarity.item_count:
			if rarity.get_item_metadata(i) == hero.rarity:
				rarity.select(i)
				break
		valid_form.call()
	deployed.item_selected.connect(reload_hero)
	valid_form.call()
	var row := _row(body)
	var apply := func(summon: bool):
		var chosen: Variant = _choice(form)
		var selected: int = _choice(deployed)
		if chosen == null or _amount(level) < 1 or (not summon and selected < 0) or not actions.preparing() or not actions.protect():
			_report(false, "", "Select a valid character, rarity and Absorb level.")
			return
		var result := run.admin_set_character(chosen[0], _choice(rarity), _amount(level), chosen[1], chosen[2], -1 if summon else selected)
		if result >= 0:
			_show_tab(active_tab)
		_report(result >= 0, "Character saved. Resolve overflow before battle.",
			"That edit is unavailable. Check rarity, class and available imprint slots.")
	_button(row, "Summon Selected", func(): apply.call(true), enabled)
	_button(row, "Apply to Selected Ally", func():
		_confirm("Edit this ally?", "Replace the selected ally’s rarity, level and evolution?", func(): apply.call(false)), enabled)
	_button(row, "Restore Selected HP", func():
		var slot: int = _choice(deployed)
		if slot < 0 or not actions.preparing() or not actions.protect():
			_report(false, "", "Choose an ally from your formation.")
			return
		var before := run.snapshot().duplicate(true)
		run.army[slot].hp_ratio = 1.0
		_report(run.admin_save_edit(before), "Ally HP restored."), enabled)
	_button(row, "Remove Selected Ally", func():
		var slot: int = _choice(deployed)
		if slot < 0:
			_report(false, "", "Choose an ally from your formation.")
			return
		_confirm("Remove this ally?", "The chosen character and their imprints will be removed.", func():
			var ok := actions.preparing() and actions.protect() and run.admin_change_formation("remove", slot)
			if ok:
				_show_tab(active_tab)
			_report(ok, "Ally removed.")), enabled)
	_text(body, "Ranked imprints")
	var imprints := _row(body)
	var options := _named(Run.Growth.DATA.imprints)
	var imprint := _picker(imprints, options)
	_search(imprints, imprint, options)
	var rank := _number(imprints, Run.Growth.MAX_SKILL_RANK, 1, 1)
	_button(imprints, "Grant Imprint", func():
		var slot: int = _choice(deployed)
		_report(slot >= 0 and _choice(imprint) != null and actions.preparing() and actions.protect()
			and run.admin_give_imprint(slot, _choice(imprint), _amount(rank), -1), "Imprint granted.",
			"Choose an ally and rank. This action needs an empty imprint slot or an existing imprint to rank."), enabled)

func _heal_all() -> void:
	if actions.preparing() and actions.protect():
		_report(screen.run.admin_change_formation("heal", 0), "Allies healed.")
	elif actions.fighting() and actions.protect():
		for unit: Dictionary in screen.battle.units:
			if unit.friendly and unit.hp > 0:
				unit.hp = unit.max_hp
		screen.field.queue_redraw()
		_report(true, "Living allies healed.")
	else:
		_report(false, "")

func _finish_battle() -> void:
	if not actions.fighting() or not actions.protect():
		_report(false, "")
		return
	var battle: Battle = screen.battle
	for unit: Dictionary in battle.units:
		if not unit.friendly:
			unit.hp = 0.0
	battle.reinforcements.clear()
	battle.victory = true
	battle.finished = true
	screen._settle()
	_report(battle.settlement_committed, "Victory settled. Minimize to continue.")

func _map_picker(row: Control) -> Array:
	var choices := []
	for chapter: String in Campaign.CHAPTERS:
		choices.append([Campaign.DATA.chapters[chapter].name, chapter])
	choices.append(["Endless", Campaign.ENDLESS])
	var maps := _picker(row, choices, 330)
	var modes := _picker(row, Campaign.MODES.map(func(mode): return [mode, mode]), 225)
	maps.item_selected.connect(func(_index: int):
		modes.disabled = _choice(maps) == Campaign.ENDLESS
		if modes.disabled:
			modes.select(0))
	return [maps, modes]

func _battle(body: Control) -> void:
	var run: Run = screen.run
	_text(body, "Preparation · Choose an unlocked map, difficulty or a later stage. Starting another map replaces the active run.")
	var row := _row(body)
	var selection := _map_picker(row)
	var maps: OptionButton = selection[0]
	var modes: OptionButton = selection[1]
	var stage := _number(row, 100000, maxi(1, run.wave), 1)
	var change_bounds := func(_index: int):
		var limit := Campaign.stage_limit(_choice(maps), _choice(modes))
		stage.max_value = limit if limit > 0 else 100000
	maps.item_selected.connect(change_bounds)
	modes.item_selected.connect(change_bounds)
	change_bounds.call(0)
	_button(row, "Open Stage", func():
		var chapter: String = _choice(maps)
		var mode: String = _choice(modes)
		var destination := _amount(stage)
		if destination < 1 or not Campaign.available(screen.profile.campaign_records, chapter, mode):
			_report(false, "", "Unlock this map and difficulty on the Progression tab first.")
			return
		var replace := not run.active or run.chapter_id != chapter or run.difficulty != mode
		if not replace and destination < run.wave:
			_report(false, "", "Choose the current stage or a later stage. Earlier stages would repeat rewards.")
			return
		_confirm("Open selected stage?", "Starting a different map or difficulty replaces active preparation and the current army.", func():
			if not actions.ready_to_edit() or screen.battle != null or not actions.protect():
				_report(false, "")
				return
			if replace and not run.start_campaign(chapter, mode):
				_report(false, "", "Could not start the selected campaign.")
				return
			var ok := destination == run.wave or run.admin_jump_to(destination)
			if ok:
				screen.manual_absorption = false
				screen._resume_campaign()
			_report(ok, "Stage opened.")), actions.ready_to_edit() and screen.battle == null and run.battle_id.is_empty())
	_button(row, "Start Battle", func():
		if actions.preparing():
			screen._start_battle()
			if screen.battle != null:
				Audio.instance.pause_combat(true)
				_show_tab(active_tab)
			_report(screen.battle != null, "Battle started. Minimize to let it play."),
		actions.preparing() and run.overflow() == 0)
	var fighting := actions.fighting()
	_text(body, "Active combat · Spawn an enemy, heal your army, or end the current fight.")
	row = _row(body)
	var enemy_items := _named(Campaign.DATA.archetypes) + _named(Campaign.DATA.bosses)
	var enemy := _picker(row, enemy_items, 350)
	var enemy_portrait := _portrait(row)
	var show_enemy := func(_index: int):
		var id: Variant = _choice(enemy)
		if id == null:
			enemy_portrait.texture = null
			return
		var def: Dictionary = Campaign.DATA.bosses.get(id, Campaign.DATA.archetypes.get(id, {}))
		var actor_art: Texture2D = Battle.CombatAnimation.sample(Battle.CombatAnimation.enemy_actor(id), "idle", 0.0).get("texture")
		enemy_portrait.texture = actor_art if actor_art != null else Sprite.portrait(def.kind)
	enemy.item_selected.connect(show_enemy)
	show_enemy.call(0)
	_button(row, "Spawn Enemy or Boss", func():
		if not actions.fighting() or not actions.protect():
			_report(false, "")
			return
		var battle: Battle = screen.battle
		if battle.units.size() >= 64:
			_report(false, "", "This fight already has the maximum number of test units.")
			return
		var id: String = _choice(enemy)
		var leader: bool = Campaign.DATA.bosses.has(id)
		var def: Dictionary = Campaign.DATA.bosses[id] if leader else Campaign.DATA.archetypes[id]
		var slot := battle.units.size() + battle.reinforcements.size()
		var unit := battle._enemy(def, slot, Vector2(1030 + 65 * (slot % 2), 164 + 76 * (slot % 6)),
			Campaign.DATA.enemy_health * (4.0 if leader else 1.0), Campaign.DATA.enemy_damage * (1.7 if leader else 1.0), 17.0, 0, leader, false, id)
		unit.ability_due = battle.elapsed + 4.0
		battle.units.append(unit)
		screen.field.queue_redraw()
		_show_tab(active_tab)
		_report(true, "%s spawned." % def.name), fighting)
	row = _row(body)
	var targets := []
	if fighting:
		for idx in screen.battle.units.size():
			var unit: Dictionary = screen.battle.units[idx]
			if not unit.friendly and unit.hp > 0:
				targets.append(["%s · %d" % [unit.display_name, idx + 1], idx])
	var target := _picker(row, targets, 350)
	_button(row, "Defeat Selected", func():
		if actions.fighting() and _choice(target) != null and actions.protect():
			screen.battle.units[_choice(target)].hp = 0.0
			screen.field.queue_redraw()
			_show_tab(active_tab)
			_report(true, "Enemy defeated."), fighting and not targets.is_empty())
	_button(row, "Heal All Allies", _heal_all, actions.preparing() or fighting)
	_button(row, "Force Victory", _finish_battle, fighting)
	_cheat(body, "Unlimited free spins", Session.free_spins, func(value): Session.free_spins = value)
	_cheat(body, "Army invincibility", Session.invincible, func(value): Session.invincible = value)
	_speeds(_row(body))

func _progression(body: Control) -> void:
	_text(body, "Map access does not mark a map cleared. Permanent research benefits apply to your next run.")
	var row := _row(body)
	var maps := _map_picker(row)
	_button(row, "Unlock Map and Difficulty", func():
		_report(actions.unlock_map(_choice(maps[0]), _choice(maps[1])), "Map and difficulty unlocked."), actions.ready_to_edit())
	row = _row(body)
	var research_options := _named(Run.Profile.Research.DATA.nodes)
	var research := _picker(row, research_options)
	_search(row, research, research_options)
	_button(row, "Unlock Research Node", func():
		_report(_choice(research) != null and actions.grant_research([_choice(research)]), "Research node unlocked."),
		actions.ready_to_edit())
	_button(row, "Complete Research", func():
		_confirm("Complete permanent research?", "Grant every existing node to this save?", func():
			_report(actions.grant_research(Run.Profile.Research.DATA.nodes.keys()), "Constellation completed.")),
		actions.ready_to_edit())
	for group in [["Tactical Skill", Run.Shop.DATA.relics, "shop"], ["Rune Core", Run.Cores.DATA.cores, "cores"]]:
		var kind: String = group[0]
		_text(body, kind + " · Unlock for future runs or grant into an available slot during preparation.")
		row = _row(body)
		var image := _portrait(row)
		var options := _named(group[1])
		var picker := _picker(row, options)
		var icon_group: String = group[2]
		var show_icon := func(_index: int):
			var id: Variant = _choice(picker)
			image.texture = Art.approved_icon(icon_group, id) if id != null else null
		picker.item_selected.connect(show_icon)
		show_icon.call(0)
		_search(row, picker, options)
		_button(row, "Unlock", func():
			_report(_choice(picker) != null and actions.unlock_asset(kind, _choice(picker)), kind + " unlocked."),
			actions.ready_to_edit())
		var rank: SpinBox = _number(row, 3, 1, 1) if kind == "Tactical Skill" else null
		_button(row, "Grant", func():
			_report(_choice(picker) != null and actions.grant_asset(kind, _choice(picker), _amount(rank) if rank != null else 1),
				kind + " granted.", "Check for an empty slot and any required Core."),
			actions.preparing())
	_cheat(body, "Preview Premium access", Session.premium_preview, func(value): Session.premium_preview = value)

func _settings(body: Control) -> void:
	_text(body, "Save controls affect your current profile. A separate recovery copy is saved before the first Admin edit.")
	var row := _row(body)
	_button(row, "Backup Save", func():
		var ok := actions.backup()
		if ok:
			_show_tab(active_tab)
		_report(ok, "Backup saved."), actions.ready_to_edit())
	var copies := []
	for copy in [["Manual backup", Actions.BACKUP], ["Before first Admin edit", Actions.SAFETY_COPY], ["Before last restore", Actions.BEFORE_RESTORE]]:
		if FileAccess.file_exists(copy[1]):
			copies.append(copy)
	var backups := _picker(row, copies if not copies.is_empty() else [["No backups yet", ""]], 350)
	_button(row, "Restore Backup", func():
		_confirm("Restore the selected backup?", "Replace current progression and the active checkpoint with this backup? Current progress will be copied before restoring.", func():
			var ok := actions.restore(_choice(backups))
			_report(ok, "Backup restored. A copy of the previous save was kept.")),
		actions.ready_to_edit() and screen.battle == null and not copies.is_empty())
	_text(body, "Locking turns off temporary cheats and hides the panel until you unlock it again.")
	row = _row(body)
	_button(row, "Disable All Temporary Cheats", func():
		_disable_cheats()
		_report(true, "Temporary cheats disabled."))
	_button(row, "Lock Admin Panel", func():
		_disable_cheats()
		Session.lock()
		minimize())

func _disable_cheats() -> void:
	Session.disable_cheats()
	var preferred: int = screen.Visuals.battle_speed
	screen.speed = preferred if screen.run.speed_allowed(preferred) else 1
	screen._refresh_battle_controls()
