extends RefCounted

const Run := preload("res://game/progression/campaign_run.gd")
const Access := preload("res://game/developer/access.gd")
const UI := preload("res://game/components/ui_kit.gd")
const HEALER_LINES := ["Healer", "Assassin", "Tank", "Healer", "Healer", "Healer", "Healer", "Archer", "Healer"]
const OVERFLOW_FIXTURE := "Overflow · three Healer lines"
const NUDGE_FIXTURE := "Nudge left · retained and new lines"
const BOARDS := {
	"No winning lines": ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"],
	"Single horizontal": ["Healer", "Healer", "Healer", "Healer", "Healer", "Archer", "Archer", "Archer", "Mage"],
	"Single vertical": ["Healer", "Healer", "Archer", "Healer", "Healer", "Archer", "Healer", "Archer", "Mage"],
	"Single diagonal": ["Healer", "Healer", "Archer", "Healer", "Healer", "Archer", "Archer", "Archer", "Healer"],
	"Reported three Healer lines": HEALER_LINES,
	"Five winning lines": ["Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Archer"],
	"Eight-line jackpot": ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"],
	OVERFLOW_FIXTURE: HEALER_LINES,
	NUDGE_FIXTURE: ["Healer", "Healer", "Healer", "Healer", "Healer", "Healer", "Archer", "Healer", "Healer"],
	"Near miss": ["Knight", "Knight", "Mage", "Assassin", "Healer", "Knight", "Tank", "Mage", "Archer"],
	"Cross": ["Mage", "Knight", "Archer", "Knight", "Knight", "Knight", "Healer", "Knight", "Mage"]
}

var screen: Control

func open(campaign: Control) -> void:
	if not Access.isolated(campaign.run):
		return
	screen = campaign
	var run: Run = screen.run
	var card: Panel = screen._modal("Rune Core fixtures", "F8 opens this panel in Admin Mode. Fixtures replace the current developer formation and reel state.")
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
	screen.button(card, "Close", screen._close, 35, 617, 220)

func _apply(pickers: Array[OptionButton], fixture: OptionButton, ordinal: SpinBox, force: CheckBox, error: Label, action: String) -> void:
	if not Access.isolated(screen.run) or not screen.run.can_manage_cores():
		return
	var choices := []
	for picker in pickers:
		var id: String = picker.get_item_metadata(picker.selected)
		if not id.is_empty() and id in choices:
			error.text = "Choose distinct Rune Cores."
			return
		choices.append(id)
	var run: Run = screen.run
	var before := run.snapshot().duplicate(true)
	var rules_before := run.cores.rules
	for id: String in choices:
		if not id.is_empty() and not run.profile.unlock_core(id):
			error.text = "Could not unlock a selected core."
			return
	run.research_snapshot.core_unlocks = run.profile.core_unlocks.duplicate()
	run.stat_profile().core_unlocks = run.profile.core_unlocks.duplicate()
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
	var fixture_name := fixture.get_item_text(fixture.selected)
	var board: Array = BOARDS[fixture_name].duplicate()
	run.rng.seed = 7112
	if fixture_name == OVERFLOW_FIXTURE and action == "spin":
		var knight: int = run.pools["Knight:N"][0]
		for slot in run.capacity - 1:
			run.army[slot] = Run.new_recruit(knight)
			run._place_new_recruit(run.army[slot], slot)
	if action == "absorb":
		run.cores.state.soul_progress = int(run.cores.definition("soul").parameters.threshold) - 1
		var knight := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == "N")
		for slot in 3:
			run.army[slot] = Run.new_recruit(knight)
			run._place_new_recruit(run.army[slot], slot)
	screen._close()
	screen._show_machine()
	screen.status("Rune Core fixture applied in Admin Mode.")
	if action != "spin":
		run.grid = board
	if not run.save():
		run._restore_snapshot(before)
		run.cores.rules = rules_before
		screen.status("The Rune Core fixture could not be saved.")
	elif action == "spin":
		screen.manual_absorption = false
		screen.refresh()
		await screen.spin_reels(board)
		if fixture_name == NUDGE_FIXTURE:
			screen._nudge(0)
	screen.refresh()
