extends RefCounted

const Visuals := preload("res://game/components/visual_settings.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const COLORS := {"Common": Color("#aeb4be"), "Rare": Color("#7bbfea"), "SR": Color("#c49af5"), "SSR": Color("#f2c479")}
const FOCUSED_SIZE := Vector2(1580, 720)

var screen: Control
var sockets: Array[Button] = []
var progress: Label
var banner: Panel
var banner_text: Label
var dialog_error: Label
var banner_tween: Tween
var pulse: Tween

func _init(campaign: Control, machine: Control, field_panel: Control) -> void:
	screen = campaign
	screen.place(machine, UI.label("Rune Cores", 27, UI.GOLD, true), 38, 685, 220, 42)
	progress = UI.label("", 18, UI.MUTED)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	screen.place(machine, progress, 218, 675, 289, 60)
	for index in int(Run.Cores.DATA.sockets):
		var socket: Button = screen.button(machine, "", inspect.bind(index), 38 + 119 * (index % 4), 740 + 64 * floori(index / 4.0), 112)
		socket.custom_minimum_size = Vector2(112, 58)
		socket.add_theme_font_size_override("font_size", 14)
		sockets.append(socket)
	banner = screen.panel(field_panel, 33, 77, 691, 120)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", UI.surface(Color("#221930f4"), Color("#a2804c")))
	banner_text = UI.label("", 20, UI.GOLD)
	banner_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(banner, banner_text, 18, 3, 655, 114)
	banner.hide()

func refresh(ready: bool) -> void:
	var engine: Run.Cores = screen.run.cores
	var threshold := engine.next_milestone()
	progress.text = "%d paid spins\nNext Rune Core · %d/%d" % [int(engine.state.paid), int(engine.state.paid), threshold] if threshold else "%d paid spins\nAll rewards resolved" % int(engine.state.paid)
	for index in sockets.size():
		var id: String = engine.state.sockets[index]
		var socket := sockets[index]
		var locked: bool = index >= engine.state.unlocked
		var core := engine.definition(id)
		var tint: Color = COLORS.get(core.get("rarity"), UI.LINE if locked else Color("#8b7355"))
		socket.text = "▣\nLocked" if locked else "◇\nEmpty" if id.is_empty() else "%s  %s\n%s" % [core.icon, core.name.trim_suffix(" Rune").replace("Class Magnet", "Magnet"), _short_status(engine, id)]
		socket.tooltip_text = core.get("name", "Locked socket" if locked else "Empty socket")
		socket.disabled = not ready or id.is_empty()
		for style_name in ["normal", "hover", "pressed", "disabled"]:
			var style := UI.surface(Color("#2d2141") if style_name == "hover" else Color("#181224"), tint, 9)
			style.set_border_width_all(2 if not id.is_empty() else 1)
			style.content_margin_left = 4
			style.content_margin_right = 4
			style.content_margin_top = 0
			style.content_margin_bottom = 0
			socket.add_theme_stylebox_override(style_name, style)
		socket.add_theme_color_override("font_disabled_color", tint.lightened(0.30))

func _short_status(engine: Run.Cores, id: String) -> String:
	var state := engine.status(id)
	if state == "Used this wave":
		return "Used"
	if state == "Window passed":
		return "Spent"
	if engine.definition(id).effect == "class_weight":
		return engine.state.magnet if not engine.state.magnet.is_empty() else "Set class"
	return state

func notify(entries: Array) -> void:
	if entries.is_empty():
		return
	var engine: Run.Cores = screen.run.cores
	var lines := PackedStringArray()
	var counts := {}
	var by_id := {}
	for entry: Dictionary in entries:
		if not by_id.has(entry.id) or entry.message.begins_with("Free reroll"):
			by_id[entry.id] = entry.message
		counts[entry.id] = int(counts.get(entry.id, 0)) + 1
	for id: String in by_id:
		var message: String = by_id[id]
		lines.append("%s · %s%s" % [engine.definition(id).name, message, " ×%d" % counts[id] if counts[id] > 1 and engine.definition(id).effect in ["gold", "twin"] else ""])
	banner_text.text = "\n".join(lines)
	banner.size.y = 30 + lines.size() * 29
	banner_text.size.y = banner.size.y - 6
	banner.show()
	if banner_tween != null:
		banner_tween.kill()
	banner.modulate.a = 1.0
	banner_tween = screen.create_tween()
	banner_tween.tween_interval(3.0)
	banner_tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	banner_tween.tween_callback(banner.hide)
	if pulse != null:
		pulse.kill()
		pulse = null
	for index in sockets.size():
		var socket := sockets[index]
		socket.modulate = Color.WHITE
		if Visuals.decorative() and by_id.has(engine.state.sockets[index]):
			if pulse == null:
				pulse = screen.create_tween().set_parallel()
			socket.modulate = Color(1.75, 1.42, 0.88)
			pulse.tween_property(socket, "modulate", Color.WHITE, 0.55)

func inspect(index: int) -> void:
	if not screen._can_open_core_ui():
		return
	var run: Run = screen.run
	var id: String = run.cores.state.sockets[index]
	if id.is_empty():
		return
	var core := run.cores.definition(id)
	var card := _dialog("Socket %d" % (index + 1), run.cores.status(id), screen._close)
	_core_card(card, id, 40, 155, 660)
	screen._tutorial_event("inspect_core")
	match core.effect:
		"class_weight", "class_ban":
			_class_picker(card, index, core.effect == "class_ban")
		"memory":
			_memory_picker(card, index)
		"restore":
			_echo_picker(card, index)

func _class_picker(card: Panel, index: int, ban: bool) -> void:
	var run: Run = screen.run
	screen.place(card, UI.label("Choose a base class", 30, UI.GOLD, true), 750, 156, 735, 50)
	for class_index in Run.CATALOG.classes.size():
		var symbol: String = Run.CATALOG.classes[class_index]
		var item: Button = screen.button(card, "%s  ·  %.2f%%" % [symbol, run.symbol_probability(class_index) * 100.0],
			_select_class.bind(index, symbol, ban), 750 + (class_index % 2) * 365, 220 + floori(class_index / 2.0) * 82, 340,
			"gold" if symbol == (run.cores.state.ban if ban else run.cores.state.magnet) else "secondary")
		item.name = ("SymbolBan" if ban else "ClassMagnet") + symbol

func _select_class(index: int, symbol: String, ban: bool) -> void:
	var run: Run = screen.run
	if not (run.select_ban(symbol) if ban else run.select_magnet(symbol)):
		_save_error()
		return
	screen.refresh()
	notify([{"id": run.cores.state.sockets[index], "message": "%s selected." % symbol}])
	inspect(index)

func _memory_picker(card: Panel, socket: int) -> void:
	var run: Run = screen.run
	var title := "Choose a natural symbol" if not run.grid.is_empty() else "Spin to reveal symbols first"
	screen.place(card, UI.label(title, 30, UI.GOLD, true), 750, 156, 735, 50)
	for cell in run.grid.size():
		var symbol: String = run.grid[cell]
		var item: Button = screen.button(card, "%d · %s" % [cell + 1, symbol], _lock_cell.bind(socket, cell),
			750 + (cell % 3) * 245, 220 + floori(cell / 3.0) * 82, 225,
			"gold" if cell == int(run.cores.state.memory_cell) else "secondary")
		item.disabled = symbol == Run.Cores.WILD or not run.cores.available("memory")

func _lock_cell(socket: int, cell: int) -> void:
	if not screen.run.lock_memory(cell):
		_save_error()
		return
	screen.refresh()
	inspect(socket)

func _echo_picker(card: Panel, socket: int) -> void:
	var engine: Run.Cores = screen.run.cores
	var row := 0
	for id: String in engine.definition("echo_crystal").parameters.targets:
		if engine.can_restore(id):
			screen.button(card, "Restore " + engine.definition(id).name, _restore_core.bind(socket, id), 750, 156 + row * 65, 500)
			row += 1
	if row == 0:
		screen.place(card, UI.label("No spent activation available", 27, UI.MUTED), 750, 156, 735, 50)

func _restore_core(socket: int, id: String) -> void:
	if not screen.run.restore_core_activation(id):
		_save_error()
		return
	screen.refresh()
	notify(screen.run.cores.notices)
	inspect(socket)

func show_offer() -> void:
	var run: Run = screen.run
	if not run.has_core_offer():
		return
	var state := run.cores.state
	if state.declining:
		var card := _dialog("Decline Rune Core?", "This consumes the reward at %d paid spins." % int(state.milestone), _cancel)
		screen.button(card, "Decline reward", _confirm_decline, 40, 177, 300, "gold").name = "ConfirmDecline"
		return
	if not state.incoming.is_empty():
		_replacement()
		return

	var card := _dialog("Choose a Rune Core", "Campaign reward · %d paid spins" % int(state.milestone))
	var columns := maxi(3, state.offer.size())
	var step := 1542.0 / columns
	var width := step - 15.0
	for index in range(state.offer.size()):
		var id: String = state.offer[index]
		var x := 30 + index * step
		_core_card(card, id, x, 155, width)
		screen.button(card, "Equip this core", _choose.bind(id), x + 14, 457, width - 28, "gold").name = "Offer" + id
	screen.button(card, "Decline…", _request_decline, 30, 620, 193).name = "DeclineOffer"

func _replacement() -> void:
	var run: Run = screen.run
	var state := run.cores.state
	var incoming := run.cores.definition(state.incoming)
	if int(state.replace) >= 0:
		var card := _dialog("Confirm replacement", "The outgoing Rune Core is discarded.", _cancel)
		screen.place(card, UI.label("Outgoing · Socket %d" % (int(state.replace) + 1), 28, UI.MUTED), 45, 134, 675, 44)
		screen.place(card, UI.label("Incoming", 28, UI.GOLD), 808, 134, 675, 44)
		_core_card(card, state.sockets[int(state.replace)], 45, 182, 725)
		_core_card(card, state.incoming, 808, 182, 725)
		screen.button(card, "Confirm replacement", _confirm_replace, 808, 496, 400, "gold").name = "ConfirmReplacement"
		return
	var card := _dialog("Replace a Rune Core", "All unlocked sockets are full. Choose a socket for %s." % incoming.name, _cancel)
	for index in int(state.unlocked):
		var id: String = state.sockets[index]
		var core := run.cores.definition(id)
		var x := 36 + (index % 2) * 770
		var y := 155 + floori(index / 2.0) * 128
		var tile: Button = screen.button(card, "Socket %d  ·  %s  %s  ·  %s" % [index + 1, core.icon, core.name, core.rarity],
			_choose_slot.bind(index), x, y, 733)
		tile.name = "ReplaceSocket%d" % index
		tile.add_theme_color_override("font_color", COLORS[core.rarity])
		screen.place(card, UI.label(run.cores.status(id), 20, UI.MUTED), x + 20, y + 63, 690, 40)

func _dialog(title: String, subtitle: String, back := Callable()) -> Panel:
	screen._close()
	screen._cover_keyboard_focus()
	var shade := ColorRect.new()
	shade.color = Color("#090712d8")
	screen.overlay = shade
	screen.place(screen.ui, shade, 0, 0, 1920, 1080)
	screen._update_tutorial()
	var card: Panel = screen.panel(shade, 170, 165, FOCUSED_SIZE.x, FOCUSED_SIZE.y)
	screen.place(card, UI.label(title, 49, UI.GOLD, true), 30, 16, 1360, 70)
	screen.place(card, UI.label(subtitle, 24, UI.MUTED), 32, 91, 1460, 38)
	dialog_error = UI.label("", 21, Color("#ff929d"))
	screen.place(card, dialog_error, 250, 635, 1290, 55)
	if back.is_valid():
		screen.button(card, "Back", back, 1395, 25, 145).name = "CoreBack"
	return card

func _core_card(parent: Panel, id: String, x: float, y: float, width: float) -> void:
	var engine: Run.Cores = screen.run.cores
	var core := engine.definition(id)
	var tint: Color = COLORS[core.rarity]
	var tile: Panel = screen.panel(parent, x, y, width, 282)
	var surface := UI.surface(Color("#20172e"), tint, 13)
	surface.set_border_width_all(2)
	tile.add_theme_stylebox_override("panel", surface)
	var compact := width < 400
	var heading := UI.label(core.name, 26 if compact else 35, UI.IVORY, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var left := 70 if compact else 106
	var symbol := Art.texture("cores", id)
	var icon: Control = Art.image(symbol) if symbol != null else UI.label(core.icon, 42 if compact else 66, tint)
	screen.place(tile, icon, 14, 11, left - 19, 73)
	screen.place(tile, heading, left, 16, width - left - 15, 57)
	screen.place(tile, UI.label(core.rarity, 18 if compact else 21, tint), left, 76, width - left - 18, 32)
	var description := UI.label(core.description, 19 if compact else 24)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	screen.place(tile, description, 24, 124, width - 48, 140)

func _choose(id: String) -> void:
	_update(screen.run.choose_core(id))

func _choose_slot(index: int) -> void:
	_update(screen.run.choose_core_replacement(index))

func _cancel() -> void:
	_update(screen.run.cancel_core_decision())

func _request_decline() -> void:
	_update(screen.run.request_core_decline())

func _confirm_decline() -> void:
	_update(screen.run.confirm_core_decline())

func _confirm_replace() -> void:
	_update(screen.run.confirm_core_replacement())

func _save_error() -> void:
	dialog_error.text = "Rune Core decision could not be saved. Try again."

func _update(success: bool) -> void:
	if not success:
		_save_error()
		return
	if screen.run.has_core_offer():
		show_offer()
		return
	screen._close()
	screen.refresh()
	notify(screen.run.cores.notices)
