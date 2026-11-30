extends Control

const UI := preload("res://game/components/ui_kit.gd")
const Profile := preload("res://game/progression/profile.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Field := preload("res://game/screens/campaign_field.gd")
const Grid := preload("res://game/screens/rune_grid.gd")
const Research := preload("res://game/screens/research_tree.gd")
const DESIGN := Vector2(1920, 1080)

var profile: Profile
var run: Run
var battle: Battle
var ui := Control.new()
var overlay: Control
var hud: Label
var status_label: Label
var briefing: Label
var detail: Label
var machine: Control
var odds_panel: Control
var hero_panel: Control
var odds_text: RichTextLabel
var overflow_label: Label
var starter_button: Button
var info_button: Button
var return_button: Button
var animation_rng := RandomNumberGenerator.new()
var grid: Grid
var field: Field
var formation_row: HFlowContainer
var spin_button: Button
var wave_button: Button
var pause_button: Button
var speed_button: Button
var lock_button: Button
var absorb_button: Button
var campaign_button: Button
var research_button: Button
var nudge_buttons: Array[Button] = []
var selected := -1
var absorb_source := -1
var rolling := false
var paused := false
var speed := 1
var accumulator := 0.0

func _ready() -> void:
	if profile == null:
		profile = Profile.new()
	if run == null:
		run = Run.new(profile)
	add_child(ui)
	resized.connect(_fit)
	_fit()
	var background := ColorRect.new()
	background.color = Color("#100c1c")
	place(ui, background, 0, 0, 1920, 1080)
	var header := panel(ui, 24, 18, 1872, 112)
	place(header, UI.label("Rune Legion", 44, UI.GOLD, true), 24, 12, 275, 84)
	hud = UI.label("", 24)
	place(header, hud, 300, 14, 1120, 84)
	research_button = button(header, "Research", _research, 1445, 27, 165)
	campaign_button = button(header, "Campaign", _campaign, 1625, 27, 218)

	var console := panel(ui, 24, 148, 544, 884)
	machine = Control.new()
	place(console, machine, 0, 0, 544, 884)
	place(machine, UI.label("Rune Foundry", 43, UI.GOLD, true), 33, 29, 393, 65)
	info_button = button(machine, "☠", _show_odds, 447, 34, 60)
	info_button.add_theme_font_size_override("font_size", 30)
	info_button.tooltip_text = "Symbol and recruitment probabilities"
	var chassis := panel(machine, 22, 112, 500, 349)
	var metal := UI.surface(Color("#271d2c"), Color("#97724c"), 16)
	metal.set_border_width_all(2)
	chassis.add_theme_stylebox_override("panel", metal)
	grid = Grid.new()
	place(chassis, grid, 16, 20, 469, 232)
	for reel in 3:
		nudge_buttons.append(button(chassis, "Nudge ↓", _nudge.bind(reel), 16 + 160 * reel, 272, 149))
	spin_button = button(machine, "Spin", _spin, 38, 483, 469, "gold")
	briefing = UI.label("", 23, UI.MUTED)
	place(machine, briefing, 38, 551, 469, 72)
	starter_button = button(machine, "Call a starter knight", _call_starter, 38, 647, 469)
	starter_button.tooltip_text = "An opening recruit when you have no heroes and cannot spin."
	place(machine, UI.label("Core sockets", 27, UI.GOLD, true), 38, 730, 260, 45)
	place(machine, UI.label("Unavailable", 19, UI.MUTED), 356, 730, 145, 45)
	for index in 3:
		var socket := panel(machine, 38 + 160 * index, 787, 149, 56)
		var mark := UI.label("◇", 28, Color("#8e7798"))
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place(socket, mark, 0, 0, 149, 56)

	odds_panel = Control.new()
	place(console, odds_panel, 0, 0, 544, 884)
	place(odds_panel, UI.label("Foundry Odds", 43, UI.GOLD, true), 34, 26, 465, 63)
	odds_text = RichTextLabel.new()
	odds_text.bbcode_enabled = true
	odds_text.add_theme_font_size_override("normal_font_size", 22)
	odds_text.add_theme_font_size_override("bold_font_size", 22)
	place(odds_panel, odds_text, 35, 110, 474, 670)
	button(odds_panel, "Return to reels", _show_machine, 35, 790, 474)

	hero_panel = Control.new()
	place(console, hero_panel, 0, 0, 544, 884)
	place(hero_panel, UI.label("Character", 43, UI.GOLD, true), 34, 26, 465, 63)
	detail = UI.label("", 27)
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_constant_override("line_spacing", 10)
	place(hero_panel, detail, 35, 125, 474, 625)
	return_button = button(hero_panel, "Return to reels", _show_machine, 35, 790, 474)
	_show_machine()

	var stage_panel := panel(ui, 587, 148, 1309, 884)
	field = Field.new()
	field.run = run
	field.clip_contents = true
	field.picked.connect(_pick_battlefield)
	place(stage_panel, field, 20, 20, 1269, 666)
	formation_row = HFlowContainer.new()
	formation_row.add_theme_constant_override("h_separation", 7)
	formation_row.add_theme_constant_override("v_separation", 5)
	var reserves := ScrollContainer.new()
	reserves.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	formation_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reserves.add_child(formation_row)
	place(stage_panel, reserves, 20, 726, 1269, 74)
	overflow_label = UI.label("", 21, Color("#ff929d"))
	place(stage_panel, overflow_label, 20, 689, 1269, 33)
	status_label = UI.label("", 20, UI.GOLD)
	place(ui, status_label, 45, 1032, 1820, 46)
	wave_button = button(stage_panel, "Next Wave", _start_battle, 1080, 812, 209, "gold")
	pause_button = button(stage_panel, "Pause", _pause, 901, 812, 160, "battle")
	speed_button = button(stage_panel, "Speed ×1", _speed, 723, 812, 160, "battle")
	lock_button = button(stage_panel, "Lock", _lock, 20, 812, 156)
	absorb_button = button(stage_panel, "Absorb into…", _choose_absorption, 192, 812, 220)
	status("Summon heroes and choose their formation." if run.highest == 0 else "Run resumed at wave %d." % run.wave)
	refresh()
	if not run.active:
		_results()

func _fit() -> void:
	var ratio := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	ui.scale = Vector2.ONE * ratio
	ui.position = (size - DESIGN * ratio) * 0.5
	ui.size = DESIGN

static func place(parent: Control, child: Control, x: float, y: float, w: float, h: float) -> void:
	UI.place(parent, child, 0, 0, 0, 0, x, y, x + w, y + h)

func panel(parent: Control, x: float, y: float, w: float, h: float) -> Panel:
	var item := Panel.new()
	item.add_theme_stylebox_override("panel", UI.surface(Color("#1c142b"), UI.LINE))
	place(parent, item, x, y, w, h)
	return item

func button(parent: Control, title: String, action: Callable, x: float, y: float, w: float, kind := "secondary") -> Button:
	var item := UI.button(title, kind)
	place(parent, item, x, y, w, 58)
	item.pressed.connect(action)
	return item

func status(message: String) -> void:
	status_label.text = message
	if run.save_failed:
		status_label.text += "  •  Active checkpoint could not be saved."

func refresh() -> void:
	var ready := run.active and battle == null and not rolling and run.pending.is_empty()
	var overflow := run.overflow()
	hud.text = "Gold %d     Lives %d     Army %d/%d     Wave %d/%d     Stage %d     Crystals +%d" % [
		run.gold, run.lives, run.army_count(), run.capacity, run.wave, run.wave_limit(),
		run.stage, run.earned + run.bonuses]
	briefing.text = "%d spins remaining  ·  %s\n%s  /  %s" % [
		run.spins_remaining(), "Nudge spent" if run.nudged else "1 free nudge",
		run.difficulty, run.wave_kind()]
	starter_button.visible = ready and run.can_call_starter()
	overflow_label.text = "ARMY %d/%d  ·  Select a reserve, choose Absorb into…, then select a recipient." % [
		run.army_count(), run.capacity] if overflow > 0 else ""
	if odds_panel.visible:
		_update_odds()
	spin_button.text = "Spin  ·  %d Gold" % run.spin_cost()
	spin_button.disabled = not ready or not run.can_spin()
	wave_button.disabled = not ready or overflow > 0
	wave_button.text = "Fight " + run.wave_kind() if run.wave_kind() != "Wave" else "Next Wave"
	campaign_button.disabled = battle != null or rolling or not run.pending.is_empty()
	research_button.disabled = campaign_button.disabled
	pause_button.disabled = battle == null and run.pending.is_empty()
	pause_button.text = "Retry Save" if not run.pending.is_empty() else ("Resume" if paused else "Pause")
	speed_button.text = "Speed ×%d" % speed
	for item in nudge_buttons:
		item.disabled = not ready or run.nudged or run.grid.is_empty() or overflow > 0
	var hero := run.hero_at(selected)
	lock_button.disabled = not ready or hero.is_empty()
	lock_button.text = "Unlock" if hero.get("locked", false) else "Lock"
	absorb_button.disabled = lock_button.disabled or hero.get("locked", false)
	hero_panel.visible = not hero.is_empty()
	if hero_panel.visible:
		machine.hide()
		odds_panel.hide()
		var capped := int(hero.rank) >= 12 + profile.level("awakening")
		var xp := "%d total XP  ·  max level" % hero.xp if capped else "%d / 4 XP to next level  ·  %d total" % [int(hero.xp) % 4, hero.xp]
		detail.text = "%s\n%s  ·  %s  ·  Level %d\n%s\n\nAttack    %d\nHealth    %d / %d\nDefense    %d\nAttack speed    %.2f attacks/s\n\nStars    Not available\nSkill slot    Not available\nImprint slot    Not available" % [
			hero.name, hero["class"], hero.rarity, hero.rank, xp, hero.attack,
			ceili(hero.hp * hero.hp_ratio), hero.hp, hero.defense, 1.0 / Battle.attack_period(hero)]
	elif not odds_panel.visible:
		machine.show()
	for child in formation_row.get_children():
		formation_row.remove_child(child)
		child.queue_free()
	for slot in run.army.size():
		var member := run.hero_at(slot)
		var name := ("Slot %d" if slot < run.capacity else "Reserve %d") % (slot + 1 if slot < run.capacity else slot - run.capacity + 1)
		if not member.is_empty():
			name = "%s · %s%s" % ["Reserve %d" % (slot - run.capacity + 1) if slot >= run.capacity else str(slot + 1), member.name, " 🔒" if member.locked else ""]
		var item := UI.button(name, "gold" if selected == slot else "secondary")
		item.custom_minimum_size = Vector2(101, 40)
		item.add_theme_font_size_override("font_size", 16)
		item.disabled = not ready
		item.pressed.connect(_pick.bind(slot))
		formation_row.add_child(item)
	field.selected = selected
	field.queue_redraw()
	if not rolling:
		grid.show_symbols(run.grid, Run.winning_lines(run.grid))

func _show_machine() -> void:
	selected = -1
	absorb_source = -1
	odds_panel.hide()
	hero_panel.hide()
	machine.show()
	if is_instance_valid(field):
		refresh()

func _show_odds() -> void:
	machine.hide()
	hero_panel.hide()
	odds_panel.show()
	_update_odds()

func _update_odds() -> void:
	var lines := PackedStringArray(["[b]Class symbols · per cell[/b]"])
	for index in Run.CATALOG.classes.size():
		var symbol: String = Run.CATALOG.classes[index]
		lines.append("[color=%s]%s[/color]  %s   %.2f%%" % [Grid.COLORS[symbol], Grid.ICONS[symbol], symbol, run.symbol_probability(index) * 100.0])
	lines.append("\n[b]Hero rarity · per winning line[/b]")
	var odds := profile.odds()
	for index in odds.size():
		lines.append("%s   %.2f%% %s" % [Run.CONFIG.rarities[index], odds[index] / 100.0, "" if profile.rarity_unlocked(index) else " · Locked"])
	var modifier := profile.rarity_modifier()
	lines.append("\n[b]Probability modifiers[/b]\n%s" % ("None" if modifier == "start" else Run.CONFIG.upgrades[modifier].name))
	lines.append("\n[b]Machine effects[/b]\n%s  ·  No active cores" % ("Nudge spent this wave" if run.nudged else "1 free reel nudge this wave"))
	odds_text.text = "\n".join(lines)

func _call_starter() -> void:
	if not rolling and battle == null and run.call_starter():
		status("A starter knight joined your formation.")
		refresh()

func _pick_battlefield(slot: int) -> void:
	if not run.active or battle != null or rolling or not run.pending.is_empty():
		return
	if absorb_source >= 0 or run.hero_at(slot).is_empty():
		_pick(slot)
		return
	selected = slot
	refresh()

func _pick(slot: int) -> void:
	if not run.active or battle != null or rolling or not run.pending.is_empty():
		return
	if absorb_source >= 0:
		var source := absorb_source
		absorb_source = -1
		var gain := run.absorb_value(source, slot)
		if gain <= 0:
			status("Absorption cancelled. Select a different hero as the target.")
			return
		var dialog := ConfirmationDialog.new()
		dialog.title = "Confirm absorption"
		dialog.dialog_text = "%s gains %d XP from %s. The source hero is consumed." % [
			run.hero_at(slot).name, gain, run.hero_at(source).name]
		dialog.confirmed.connect(func():
			run.absorb(source, slot)
			selected = -1
			status("Hero absorbed. %d XP gained." % gain)
			refresh()
		)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		add_child(dialog)
		dialog.popup_centered()
		return
	if selected == slot:
		selected = -1
	elif selected >= 0:
		run.arrange(selected, slot)
		selected = -1
		status("Formation updated.")
	elif not run.army[slot].is_empty():
		selected = slot
	refresh()

func _choose_absorption() -> void:
	absorb_source = selected
	status("Select the hero who will receive experience.")

func _lock() -> void:
	if selected >= 0 and not run.army[selected].is_empty():
		run.army[selected].locked = not run.army[selected].locked
		run.save()
		refresh()

func _spin() -> void:
	if rolling or battle != null or not run.can_spin():
		return
	await spin_reels(run.roll_grid())

func spin_reels(final_grid: Array) -> void:
	if rolling or battle != null or not run.can_spin() or not Run.valid_grid(final_grid):
		return
	rolling = true
	final_grid = final_grid.duplicate()
	var visual_grid := final_grid.duplicate()
	absorb_source = -1
	refresh()
	for frame in 10:
		var animation := run.roll_symbols(animation_rng)
		for cell in 9:
			visual_grid[cell] = final_grid[cell] if frame >= 5 + (cell % 3) * 2 else animation[cell]
		grid.show_symbols(visual_grid.duplicate(), [], frame)
		await get_tree().create_timer(0.055).timeout
	var outcome := run.spin(final_grid)
	rolling = false
	_show_recruits(outcome)

func _nudge(reel: int) -> void:
	if not rolling and battle == null:
		_show_recruits(run.nudge(reel))

func _show_recruits(outcome: Dictionary) -> void:
	if outcome.is_empty():
		return
	status("%d hero(es) summoned." % outcome.recruited if outcome.recruited else "No new winning lines.")
	refresh()

func _start_battle() -> void:
	if battle != null:
		return
	if not run.active or run.overflow() > 0 or rolling or not run.pending.is_empty():
		return
	if not run.save():
		status("Resolve the save error before fighting.")
		return
	selected = -1
	absorb_source = -1
	paused = false
	accumulator = 0
	battle = Battle.new(run)
	field.battle = battle
	status("Automatic battle in progress.")
	refresh()

func _pause() -> void:
	if battle != null and battle.finished:
		_settle()
	elif not run.pending.is_empty():
		if run.settle_pending():
			status("Recovered the completed battle.")
			refresh()
			if not run.active:
				_results()
		else:
			status(profile.notice)
	elif battle != null:
		paused = not paused
		pause_button.text = "Resume" if paused else "Pause"

func _speed() -> void:
	speed = speed * 2 if speed < 4 else 1
	speed_button.text = "Speed ×%d" % speed

func _process(delta: float) -> void:
	if battle == null or paused:
		return
	if battle.finished:
		return
	accumulator += minf(delta, 0.25) * speed
	while accumulator >= 1.0 / 60.0 and not battle.finished:
		accumulator -= 1.0 / 60.0
		battle.advance(1.0 / 60.0)
	field.queue_redraw()
	if battle.finished:
		_settle()

func _settle() -> void:
	if not run.complete_battle(battle.victory, battle.survivors(), battle.kills):
		status((profile.notice if not profile.notice.is_empty() else "Active checkpoint could not be saved.") + " Press Retry Save.")
		pause_button.text = "Retry Save"
		return
	var won := battle.victory
	battle = null
	field.battle = null
	status("Wave cleared. Gold and Rune Crystals earned." if won else ("Your run ended." if not run.active else "Wave lost. Your formation regrouped for a rematch."))
	refresh()
	if not run.active:
		_results()

func _modal(title: String, subtitle: String) -> Panel:
	_close()
	var shade := ColorRect.new()
	shade.color = Color("#090712ed")
	overlay = shade
	place(ui, shade, 0, 0, 1920, 1080)
	var card := panel(shade, 46, 40, 1828, 1000)
	place(card, UI.label(title, 50, UI.GOLD, true), 28, 17, 1470, 65)
	place(card, UI.label(subtitle, 22, UI.MUTED), 30, 90, 1700, 40)
	button(card, "Back", _close, 1650, 25, 145)
	return card

func _close() -> void:
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
		overlay = null

func _campaign() -> void:
	var card := _modal("Campaign", "A new run resets Gold, heroes, and wave progress. Permanent research carries over.")
	var stages := OptionButton.new()
	var modes := OptionButton.new()
	for index in Run.CONFIG.stages.size():
		stages.add_item("Stage %d  ·  %s" % [index + 1, Run.CONFIG.stages[index].name])
		stages.set_item_disabled(index, index + 1 > profile.stage)
	stages.select(run.stage - 1)
	var choices := Run.BALANCE.waves.keys()
	for mode: String in choices:
		modes.add_item("%s  ·  %d waves" % [mode, Run.BALANCE.waves[mode]])
	modes.select(choices.find(run.difficulty))
	for item in [stages, modes]:
		item.add_theme_font_size_override("font_size", 24)
	place(card, stages, 40, 174, 500, 64)
	place(card, modes, 40, 262, 500, 64)
	button(card, "Start New Run", func(): _new_run(stages.selected + 1, choices[modes.selected]), 40, 356, 300, "gold")
	if not run.active:
		button(card, "Run Results", _results, 350, 356, 190)

func _new_run(stage: int, difficulty: String) -> void:
	if not run.start(stage, difficulty):
		return
	run.save()
	selected = -1
	absorb_source = -1
	_close()
	status("New run started.")
	_show_machine()

func _research(focus := "rare") -> void:
	var card := _modal("Permanent Research", "◆ %d Rune Crystals" % profile.crystals)
	var tree := Research.new()
	tree.profile = profile
	tree.picked = focus
	tree.purchase.connect(func(id: String):
		if profile.buy(id):
			_research(id)
		else:
			_close()
			status(profile.notice)
	)
	place(card, tree, 28, 147, 1770, 822)

func _results() -> void:
	var card := _modal(run.result, "%s  ·  Stage %d" % [run.difficulty, run.stage])
	var lines := [
		"Highest wave reached   %d / %d" % [run.highest, run.wave_limit()],
		"Enemies defeated   %d" % run.defeated,
		"Bosses defeated   %d" % run.bosses,
		"Rune Crystals earned   %d" % run.earned,
		"First-time bonuses   %d" % run.bonuses,
		"Total permanent currency earned   %d" % (run.earned + run.bonuses)
	]
	for index in lines.size():
		place(card, UI.label(lines[index], 34, UI.GOLD if index == 5 else UI.IVORY), 48, 165 + index * 72, 1200, 64)
	button(card, "Research", _research, 48, 680, 250)
	button(card, "Retry", func(): _new_run(run.stage, run.difficulty), 317, 680, 250, "gold")
	button(card, "Campaign selection", _campaign, 586, 680, 300)
