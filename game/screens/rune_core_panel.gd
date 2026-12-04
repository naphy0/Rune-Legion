extends RefCounted

const Visuals := preload("res://game/components/visual_settings.gd")
const Premium := preload("res://game/components/preparation_theme.gd")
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
	screen.place(machine, UI.label("Rune Cores", 25, Premium.GOLD, true), 20, 678, 166, 32)
	progress = UI.label("", 16, UI.IVORY)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	screen.place(machine, progress, 173, 679, 173, 31)
	for index in int(Run.Cores.DATA.sockets):
		var bounds := Rect2(9 + 88 * (index % 4), 705 + 88 * floori(index / 4.0), 86, 86)
		var socket: Button = screen.prep_button(machine, "", inspect.bind(index), bounds, "socket")
		Premium.premium_button(socket, "core_socket", Vector2.ZERO)
		socket.expand_icon = true
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var patch := socket.get_theme_stylebox(state)
			for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
				patch.set_content_margin(side, 3)
		socket.add_theme_constant_override("icon_max_width", 80)
		sockets.append(socket)
	banner = screen.panel(field_panel, 500, 112, 490, 68)
	banner.add_theme_stylebox_override("panel", UI.surface(Color("#120e1af5"), UI.GOLD, 9))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_text = screen._notification_label("", 20, UI.GOLD)
	banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(banner, banner_text, 22, 12, 446, 44)
	banner.hide()

func refresh(ready: bool) -> void:
	var engine: Run.Cores = screen.run.cores
	var threshold := engine.next_milestone()
	progress.text = "%d / %d spins" % [int(engine.state.paid), threshold] if threshold else "Rewards complete"
	progress.mouse_filter = Control.MOUSE_FILTER_PASS
	progress.tooltip_text = "Paid spins toward the next Rune Core reward"
	for index in sockets.size():
		var id: String = engine.state.sockets[index]
		var socket := sockets[index]
		var locked: bool = index >= engine.state.unlocked
		var core := engine.definition(id)
		socket.icon = Premium.art("lock") if locked else Art.approved_icon("cores", id) if not id.is_empty() else null
		socket.text = "◇" if id.is_empty() and not locked else ""
		socket.tooltip_text = "%s · %s" % [core.name, _short_status(engine, id)] if not id.is_empty() else ("Locked socket" if locked else "Empty Rune Core socket")
		socket.disabled = not ready or id.is_empty()
		socket.self_modulate = Color("#bbb1a0") if locked else Color.WHITE

func hide_banner() -> void:
	if banner_tween != null:
		banner_tween.kill()
		banner_tween = null
	banner.hide()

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
	banner_text.size.y = banner_text.get_minimum_size().y
	banner.size.y = banner_text.size.y + 24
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
		"mercenary_contract":
			var row := 0
			for symbol: String in run.mercenary_choices():
				var item: Button = screen.button(card, "Hire %s · 200 Gold" % symbol, _hire.bind(symbol), 750, 170 + row * 75, 440)
				item.disabled = run.gold < 200 or run.overflow() > 0 or run.has_core_offer()
				row += 1
		"tricksters_cube":
			for section: int in [0, 1, 3, 4]:
				var item: Button = screen.button(card, "%s %s ↻" % ["Top" if section < 3 else "Bottom", "left" if section % 3 == 0 else "right"], _rotate.bind(section), 750 + section % 3 * 240, 170 + floori(section / 3.0) * 75, 220)
				item.disabled = run.grid.is_empty() or not run.cores.available(id)

func _hire(symbol: String) -> void:
	if screen.run.hire_mercenary(symbol):
		screen._close()
		screen.refresh()
		screen.status("Hired a Common " + symbol + ".")
	else:
		_save_error()

func _rotate(section: int) -> void:
	var outcome: Dictionary = screen.run.rotate_core_section(section)
	if outcome.is_empty():
		_save_error()
		return
	screen._close()
	screen.grid.show_symbols(screen.run.grid, outcome.lines)
	screen._reel_audio(outcome.lines, outcome.summons)
	screen._show_recruits(outcome)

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
	screen.place(card, Art.image(Art.premium_reward_icon("rune_core")), 486, 19, 44, 44)
	var columns := maxi(3, state.offer.size())
	var step := 1542.0 / columns
	var width := step - 15.0
	for index in range(state.offer.size()):
		var id: String = state.offer[index]
		var x := 30 + index * step
		_core_card(card, id, x, 155, width)
		screen.button(card, "Equip this core", _choose.bind(id), x + 14, 457, width - 28, "gold").name = "Offer" + id
	screen.button(card, "Decline…", _request_decline, 30, 620, 193).name = "DeclineOffer"
	var cost := run.core_reroll_cost()
	var reroll: Button = screen.button(card, ("Reroll · Free (%d left)" % int(run.cores.state.free_rerolls)) if cost == 0 else ("Reroll · %d Essence" % cost), _reroll, 1220, 620, 320, "gold")
	reroll.name = "RerollOffer"
	reroll.disabled = run.shop.state.essence < cost or not run.core_offer_rerolls_left()
	reroll.tooltip_text = "%d Essence available" % int(run.shop.state.essence)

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
		var symbol := Art.approved_icon("cores", id)
		var label: String = core.name if symbol != null else "%s %s" % [core.icon, core.name]
		var tile: Button = screen.button(card, "Socket %d  ·  %s  ·  %s" % [index + 1, label, core.rarity],
			_choose_slot.bind(index), x, y, 733)
		tile.icon = symbol
		tile.add_theme_constant_override("icon_max_width", 30)
		tile.name = "ReplaceSocket%d" % index
		tile.add_theme_color_override("font_color", COLORS[core.rarity])
		screen.place(card, UI.label(run.cores.status(id), 20, UI.MUTED), x + 20, y + 63, 690, 40)

func _dialog(title: String, subtitle: String, back := Callable()) -> Panel:
	var card: Panel = screen._centered_dialog(FOCUSED_SIZE)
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
	Premium.reward_card(tile, Premium.reward_style(core.rarity), Vector2(width, 282))
	var compact := width < 400
	var heading := UI.label(core.name, 24 if compact else 31, UI.IVORY, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var left := 70 if compact else 106
	var symbol := Art.approved_icon("cores", id)
	var icon: Control
	if symbol != null:
		icon = Art.image(symbol)
	else:
		icon = UI.label(core.icon, 42 if compact else 66, tint)
	screen.place(tile, icon, 23, 46, left - 27, 60)
	screen.place(tile, heading, left, 49, width - left - 32, 39)
	screen.place(tile, UI.label(core.rarity, 18 if compact else 21, tint), left, 87, width - left - 24, 29)
	var description := UI.label(core.description, 18 if compact else 21)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	screen.place(tile, description, 51, 122, width - 102, 108)

func _reroll() -> void:
	_update(screen.run.reroll_core_offer())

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
