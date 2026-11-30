extends RefCounted

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const UI := preload("res://game/components/ui_kit.gd")
const BOARDS := {
	"Mixed": ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"],
	"Near miss": ["Knight", "Knight", "Mage", "Assassin", "Healer", "Knight", "Tank", "Mage", "Archer"],
	"Cross": ["Mage", "Knight", "Archer", "Knight", "Knight", "Knight", "Healer", "Knight", "Mage"],
	"All Knights": ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"]
}

var original_run: Run
var screen: Control

func open(campaign: Control) -> void:
	if not OS.is_debug_build():
		return
	screen = campaign
	if original_run == null:
		original_run = screen.run
		var profile := Profile.new("")
		profile.core_unlocks = Run.Cores.DEFINITIONS.keys()
		screen.run = Run.new(profile, "")
		screen.profile = profile
		screen.field.run = screen.run
		screen.run.cores.state.unlocked = int(Run.Cores.DATA.sockets)
		screen.run.gold = 100000
		screen._show_machine()
		screen.status("Debug Rune Core sandbox · progress stays in memory.")
	var run: Run = screen.run
	var card: Panel = screen._modal("Rune Core sandbox", "F8 opens this panel. The sandbox uses a separate in-memory campaign and profile.")
	screen._cover_keyboard_focus()
	for item: Control in card.find_children("*", "Control", true, false):
		if item in screen.covered_focus:
			item.focus_mode = Control.FOCUS_ALL
			screen.covered_focus.erase(item)
	var pickers: Array[OptionButton] = []
	for slot in int(Run.Cores.DATA.sockets):
		var picker := OptionButton.new()
		var selected_id: String = run.cores.state.sockets[slot]
		picker.add_theme_font_size_override("font_size", 24)
		picker.add_item("Empty")
		picker.set_item_metadata(0, "")
		for id: String in Run.Cores.DEFINITIONS:
			picker.add_item(run.cores.definition(id).name)
			picker.set_item_metadata(picker.item_count - 1, id)
			if id == selected_id:
				picker.select(picker.item_count - 1)
		screen.place(card, UI.label("Socket %d" % (slot + 1), 21, UI.MUTED), 35 + (slot % 4) * 437, 150 + floori(slot / 4.0) * 110, 400, 32)
		screen.place(card, picker, 35 + (slot % 4) * 437, 183 + floori(slot / 4.0) * 110, 410, 60)
		pickers.append(picker)

	var fixture := OptionButton.new()
	for label: String in BOARDS:
		fixture.add_item(label)
	screen.place(card, fixture, 35, 420, 360, 64)
	var ordinal := SpinBox.new()
	ordinal.min_value = 1
	ordinal.max_value = 100
	screen.place(card, UI.label("Next paid spin in wave", 22, UI.MUTED), 435, 380, 365, 38)
	screen.place(card, ordinal, 435, 420, 260, 64)
	var force := CheckBox.new()
	force.text = "Force chance rolls to succeed"
	screen.place(card, force, 752, 420, 480, 64)
	var error := UI.label("", 22, UI.GOLD)
	screen.place(card, error, 35, 700, 1650, 60)
	screen.button(card, "Apply and spin", _apply.bind(pickers, fixture, ordinal, force, error, "spin"), 35, 522, 275, "gold")
	screen.button(card, "Apply and set board", _apply.bind(pickers, fixture, ordinal, force, error, "board"), 330, 522, 310)
	screen.button(card, "Apply and prime absorption", _apply.bind(pickers, fixture, ordinal, force, error, "absorb"), 660, 522, 390)
	screen.button(card, "Return to regular campaign", _restore, 35, 617, 420)

func _apply(pickers: Array[OptionButton], fixture: OptionButton, ordinal: SpinBox, force: CheckBox, error: Label, action: String) -> void:
	var choices := []
	for picker in pickers:
		var id: String = picker.get_item_metadata(picker.selected)
		if not id.is_empty() and id in choices:
			error.text = "Choose distinct Rune Cores."
			return
		choices.append(id)
	var run: Run = screen.run
	run.cores.rules = Run.Cores.DATA.duplicate(true)
	if force.button_pressed:
		for core: Dictionary in run.cores.rules.cores.values():
			if core.parameters.has("chance"):
				core.parameters.chance = 1.0
	run.cores.state.unlocked = int(Run.Cores.DATA.sockets)
	run.cores.state.sockets.fill("")
	run.cores.begin_wave()
	for slot in choices.size():
		run.cores.equip(slot, choices[slot])
	run.cores.state.wave_paid = int(ordinal.value) - 1
	run.cores.state.paid = 0
	run.cores.state.soul_progress = 0
	run.cores.state.soul_pending = 0
	run.cores.state.receipts.clear()
	run.cores.state.offer = []
	run.cores.state.milestone = 0
	run.cores.clear_decision()
	run.reset_reels()
	run.gold = 100000
	run.army.resize(run.capacity)
	run.army.fill({})
	var board: Array = BOARDS[fixture.get_item_text(fixture.selected)].duplicate()
	if action == "absorb":
		run.cores.state.soul_progress = int(run.cores.definition("soul").parameters.threshold) - 1
		var knight := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == "N")
		for slot in 3:
			run.army[slot] = Run.new_recruit(knight)
	screen._close()
	screen._show_machine()
	screen.status("Debug Rune Core sandbox · progress stays in memory.")
	if action == "spin":
		screen.spin_reels(board)
	else:
		run.grid = board
		screen.refresh()

func _restore() -> void:
	screen.run = original_run
	screen.profile = original_run.profile
	screen.field.run = original_run
	original_run = null
	screen.summon_panel.hide()
	screen.core_panel.banner.hide()
	screen.cascade_label.text = ""
	screen._close()
	screen._show_machine()
	screen.status("Regular campaign restored.")
	if not screen.run.active:
		screen._results()
