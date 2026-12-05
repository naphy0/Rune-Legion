extends CanvasLayer

const Audio := preload("res://game/audio/game_audio.gd")

const Access := preload("res://game/developer/access.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const RunBattle := preload("res://game/progression/auto_battle.gd")
const Sandbox := preload("res://game/developer/sandbox_run.gd")
const SandboxProfile := preload("res://game/developer/sandbox_profile.gd")
const Preview := preload("res://game/developer/animation_preview.gd")
const Campaign := Run.Campaign
const Growth := Run.Growth
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Display := preload("res://game/components/unit_display.gd")

var normal: Control
var sandbox: Control
var sheet: Control
var badge: Button
var metrics: Label
var audio_counts: Label
var feedback: Label
var units: OptionButton
var kinds: OptionButton
var rarities: OptionButton
var forms: OptionButton
var level: SpinBox
var imprint_slot: SpinBox
var chapters: OptionButton
var modes: OptionButton
var stage_number: SpinBox
var free_spins: CheckButton
var god_mode: CheckButton
var prerequisites: CheckButton
var preview: Preview
var preview_appearance: OptionButton
var pose := "idle"
var last_refresh := 0.0
var normal_process_mode := Node.PROCESS_MODE_INHERIT

func _init(screen: Control) -> void:
	normal = screen

func _ready() -> void:
	if not Access.available():
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	badge = Button.new()
	badge.name = "DeveloperAccess"
	add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -208
	badge.offset_right = -16
	badge.offset_top = 10
	badge.offset_bottom = 62
	badge.pressed.connect(toggle)
	_update_badge()
	set_process(false)

func _input(event: InputEvent) -> void:
	if not Access.available():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		get_viewport().set_input_as_handled()
		toggle()
	elif is_instance_valid(sheet) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func toggle() -> void:
	if not Access.available():
		return
	if is_instance_valid(sheet):
		close()
		return
	if not is_instance_valid(sandbox):
		if normal.rolling or normal.loading_transition or normal.progress_reset_pending or normal.growth_dialog:
			return
		if DirAccess.make_dir_recursive_absolute(Access.DIRECTORY) != OK:
			normal.status("Could not create the developer save directory.")
			return
		normal.field.cancel_pointer()
		normal.developer_suspended = true
		normal_process_mode = normal.process_mode
		normal.process_mode = Node.PROCESS_MODE_DISABLED
		normal.hide()
		sandbox = Screen.instantiate()
		sandbox.name = "DeveloperCampaign"
		sandbox.developer_session = true
		# A sibling keeps the developer screen independent of the suspended campaign.
		get_tree().root.add_child(sandbox)
	if sandbox.rolling or sandbox.loading_transition or sandbox.progress_reset_pending or sandbox.growth_dialog:
		return
	sandbox.field.cancel_pointer()
	sandbox.process_mode = Node.PROCESS_MODE_DISABLED
	Audio.instance.pause_combat(true)
	_build()
	_update_badge()
	set_process(true)

func close() -> void:
	if not is_instance_valid(sheet):
		return
	Audio.instance.stop_preview()
	Audio.instance.sfx("ui/close")
	remove_child(sheet)
	sheet.queue_free()
	sheet = null
	set_process(false)
	if is_instance_valid(sandbox):
		sandbox.process_mode = Node.PROCESS_MODE_INHERIT
		Audio.instance.pause_combat(sandbox.paused)
		sandbox.refresh()
	_update_badge()

func exit_admin() -> void:
	if not Access.available() or not is_instance_valid(sandbox):
		return
	close()
	sandbox.hide()
	sandbox.process_mode = Node.PROCESS_MODE_DISABLED
	sandbox.queue_free()
	sandbox = null
	normal.show()
	normal.process_mode = normal_process_mode
	normal.developer_suspended = false
	Audio.instance.stop_combat()
	normal.sync_audio_music()
	Audio.instance.pause_combat(normal.paused)
	_update_badge()

func _exit_tree() -> void:
	if is_instance_valid(sandbox):
		sandbox.queue_free()

func _update_badge() -> void:
	badge.visible = is_instance_valid(sandbox) or OS.has_feature("android")
	badge.text = "ADMIN MODE" if is_instance_valid(sandbox) else "Developer"

func _process(delta: float) -> void:
	last_refresh += delta
	if last_refresh >= 0.25:
		last_refresh = 0.0
		_update_metrics()

func _update_metrics() -> void:
	if not is_instance_valid(metrics):
		return
	metrics.text = "%d FPS   •   %.1f MiB static   •   %.1f MiB video" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]
	if is_instance_valid(audio_counts):
		var counts: Vector3i = Audio.instance.active_counts()
		audio_counts.text = "Active players · Music %d · Effects %d · Preview %d" % [counts.x, counts.y, counts.z]

func _build() -> void:
	var shade := ColorRect.new()
	sheet = shade
	shade.color = Color("#0d0a13f7")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font_size = 20
	shade.theme = theme
	shade.add_child(preload("res://game/components/context_tooltip.gd").new())
	var margin := MarginContainer.new()
	shade.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	layout.add_theme_constant_override("separation", 12)
	var header := _row(layout)
	_label(header, "ADMIN MODE · Isolated developer saves", 28).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, "Close", close)
	_button(header, "Exit Admin Mode", exit_admin)
	metrics = _label(layout, "")
	feedback = _label(layout, "Combat is paused while this menu is open.")
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(tabs)
	_characters(_tab(tabs, "Characters"))
	_progression(_tab(tabs, "Progression"))
	_combat(_tab(tabs, "Battles"))
	_animations(_tab(tabs, "Animations"))
	_audio_preview(_tab(tabs, "Audio Preview"))
	_update_metrics()

func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	return content

func _row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	parent.add_child(row)
	return row

func _label(parent: Control, caption: String, font_size := 20) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _picker(parent: Control, entries: Array, width := 180) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(width, 42)
	picker.fit_to_longest_item = false
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(picker)
	for entry: Variant in entries:
		if entry is Array:
			_add_choice(picker, str(entry[0]), entry[1])
		else:
			_add_choice(picker, str(entry), entry)
	return picker

func _add_choice(picker: OptionButton, caption: String, value: Variant) -> void:
	picker.add_item(caption)
	picker.set_item_metadata(picker.item_count - 1, value)

func _choice(picker: OptionButton) -> Variant:
	return picker.get_selected_metadata()

func _number(parent: Control, low: int, high: int, value: int) -> SpinBox:
	var input := SpinBox.new()
	input.min_value = low
	input.max_value = high
	input.value = value
	input.custom_minimum_size = Vector2(138, 42)
	parent.add_child(input)
	return input

func _toggle(parent: Control, caption: String, value: bool, action: Callable) -> CheckButton:
	var button := CheckButton.new()
	button.text = caption
	button.button_pressed = value
	button.custom_minimum_size.y = 42
	button.toggled.connect(action)
	parent.add_child(button)
	return button

func _run() -> Sandbox:
	if Access.available() and is_instance_valid(sandbox) and Access.isolated(sandbox.run):
		return sandbox.run as Sandbox
	return null

func _profile() -> SandboxProfile:
	var run := _run()
	return run.profile as SandboxProfile if run != null else null

func _prep() -> bool:
	var run := _run()
	if run != null and sandbox.battle == null and run.can_manage_cores() and not run.unreadable_checkpoint:
		return true
	feedback.text = "Open a sandbox campaign from Battles. Formation and loadout changes require preparation."
	return false

func _live_battle() -> bool:
	if _run() != null and sandbox.battle != null and not sandbox.battle.finished:
		return true
	feedback.text = "This control requires active combat."
	return false

func _result(ok: bool, success: String, failure := "The change could not be applied.") -> void:
	feedback.text = success if ok else failure
	if ok:
		sandbox.refresh()
		_sync_units()

func _characters(parent: Control) -> void:
	_label(parent, "Summon or modify a character", 25)
	var row := _row(parent)
	kinds = _picker(row, Run.CATALOG.classes + [Run.Jester.CLASS])
	rarities = _picker(row, [["Common", "N"], ["Rare", "R"], "SR", "SSR", "UR"], 125)
	forms = _picker(row, [], 272)
	_fill_forms()
	kinds.item_selected.connect(func(_index: int): _fill_forms())
	_label(row, "Absorb LV")
	level = _number(row, 1, 1000000000, 1)
	var actions := _row(parent)
	_button(actions, "Summon", _set_character.bind(true))
	_label(actions, "Selected unit")
	units = _picker(actions, [], 280)
	units.item_selected.connect(func(_index: int): _load_unit())
	_button(actions, "Apply to selected", _set_character.bind(false))
	_button(actions, "Remove selected", _formation.bind("remove", null))
	_button(actions, "Clear army", _formation.bind("clear", null))
	var formation := _row(parent)
	_label(formation, "Capacity")
	var capacity := _number(formation, 5, 12, maxi(5, _run().capacity) if _run() != null else 5)
	_button(formation, "Set capacity", _formation.bind("capacity", capacity))
	_button(formation, "Heal all allies", _heal)
	var fixtures := _row(parent)
	_button(fixtures, "Force Three Jokers", _force_joker_spin.bind(false))
	_button(fixtures, "Force All-Joker Jackpot", _force_joker_spin.bind(true))
	var imprint := _row(parent)
	_label(imprint, "Imprint")
	var skill := _picker(imprint, _named(Growth.DATA.imprints), 228)
	var rank := _number(imprint, 1, Growth.MAX_SKILL_RANK, 1)
	_label(imprint, "Replace slot if full (0 = none)")
	imprint_slot = _number(imprint, 0, 5, 0)
	_button(imprint, "Grant imprint", _grant_imprint.bind(skill, rank))
	_sync_units()

func _force_joker_spin(jackpot: bool) -> void:
	if not _prep():
		return
	var result := _run().force_joker_spin(jackpot)
	if result.is_empty():
		feedback.text = "Finish any pending Core choice before forcing a spin."
		return
	sandbox.grid.show_symbols(_run().grid, result.lines)
	sandbox._show_recruits(result)
	close()

func _fill_forms() -> void:
	var previous: Variant = _choice(rarities)
	rarities.clear()
	var special: bool = _choice(kinds) == Run.Jester.CLASS
	if special:
		_add_choice(rarities, Run.Jester.RARITY, Run.Jester.RARITY)
	else:
		for choice in [["Common", "N"], ["Rare", "R"], ["SR", "SR"], ["SSR", "SSR"], ["UR", "UR"]]:
			_add_choice(rarities, choice[0], choice[1])
		rarities.select(maxi(0, Growth.RARITIES.find(previous)))
	rarities.disabled = special
	forms.clear()
	_add_choice(forms, "Base · 1 star", Vector2i.ZERO)
	var paths: Array = Growth.DATA.subclasses[_choice(kinds)]
	for tier in paths.size():
		for branch in paths[tier].size():
			_add_choice(forms, "%s · %d stars" % [paths[tier][branch].name, tier + 2], Vector2i(tier + 1, branch))
	forms.select(0)

func _sync_units(preferred := -1) -> void:
	if not is_instance_valid(units):
		return
	var chosen := preferred if preferred >= 0 else _selected_slot()
	units.clear()
	_add_choice(units, "Choose a character", -1)
	var run := _run()
	if run == null:
		return
	for slot in run.army.size():
		if run.unit_key(slot).is_empty():
			continue
		_add_choice(units, "%d · %s" % [slot + 1, Display.unit_name(run.hero_at(slot))], slot)
		if slot == chosen:
			units.select(units.item_count - 1)

func _selected_slot() -> int:
	return int(_choice(units)) if units.selected >= 0 else -1

func _load_unit() -> void:
	var slot := _selected_slot()
	var run := _run()
	if run == null or slot < 0 or run.unit_key(slot).is_empty():
		return
	var hero := run.hero_at(slot)
	kinds.select((Run.CATALOG.classes + [Run.Jester.CLASS]).find(hero["class"]))
	_fill_forms()
	rarities.select(maxi(0, Growth.RARITIES.find(hero.rarity)))
	var promotions: Array = run.army[slot].promotions
	if not promotions.is_empty():
		forms.select(1 + (promotions.size() - 1) * 2 + promotions.back())
	level.value = run.army[slot].absorb_lv

func _set_character(summon: bool) -> void:
	if not _prep():
		return
	var slot := -1 if summon else _selected_slot()
	if not summon and slot < 0:
		feedback.text = "Select a character to modify."
		return
	var form: Vector2i = _choice(forms)
	var placed := _run().set_character(_choice(kinds), _choice(rarities), int(level.value), form.x, form.y, slot)
	_result(placed >= 0, "Character saved.", "Select the unit's class and a valid evolution.")
	if placed >= 0:
		if _run().next_growth_choice() >= 0:
			close()
		else:
			_sync_units(placed)
			_load_unit()

func _formation(action: String, input: SpinBox) -> void:
	if _prep():
		_result(_run().change_formation(action, int(input.value) if input != null else _selected_slot()), "Formation saved.")

func _grant_imprint(skill: OptionButton, rank: SpinBox) -> void:
	if _prep():
		_result(_run().give_imprint(_selected_slot(), _choice(skill), int(rank.value), int(imprint_slot.value) - 1),
			"Imprint saved.", "Select a unit and a valid replacement slot if its imprint slots are full.")

func _heal() -> void:
	if _run() != null and sandbox.battle != null:
		if _live_battle():
			for unit: Dictionary in sandbox.battle.units:
				if unit.friendly:
					unit.hp = unit.max_hp
					unit.erase("visual_death_at")
					unit.erase("visual_hit_at")
					unit.erase("visual_hp_before")
			sandbox.battle.relics.revivals.clear()
			sandbox.field.queue_redraw()
			feedback.text = "All allies restored to full health."
	elif _prep():
		_result(_run().change_formation("heal", 0), "All allies healed.")

func _named(data: Dictionary) -> Array:
	var entries := []
	for id: String in data:
		entries.append([data[id].name, id])
	entries.sort_custom(func(a, b): return a[0].naturalnocasecmp_to(b[0]) < 0)
	return entries

func _progression(parent: Control) -> void:
	_label(parent, "Currency and lives", 25)
	var funds := _row(parent)
	var currency := _picker(funds, ["Gold", "Rune Crystals", "Essence"])
	var amount := _number(funds, 0, 1000000000, 100)
	for preset: int in [100, 1000, 10000]:
		_button(funds, "%d" % preset, func(): amount.value = preset)
	_button(funds, "Add", _currency.bind(currency, amount, true))
	_button(funds, "Set", _currency.bind(currency, amount, false))
	var lives := _row(parent)
	_label(lives, "Lives")
	var new_lives := _number(lives, 1, 99, maxi(1, _run().lives) if _run() != null else 5)
	_button(lives, "Set lives", _set_lives.bind(new_lives))
	free_spins = _toggle(lives, "Unlimited free spins", _run() != null and _run().unlimited_spins, _set_free_spins)
	_label(parent, "Speed test entitlements", 25)
	var speeds := _row(parent)
	_button(speeds, "Unlock ×2", _test_speed.bind("two"))
	_button(speeds, "Grant temporary ×3", _test_speed.bind("temporary"))
	_button(speeds, "Grant permanent ×3", _test_speed.bind("permanent"))
	_button(speeds, "Reset speed progression", _test_speed.bind("reset"))
	_label(parent, "Campaign and research", 25)
	var research := _row(parent)
	_button(research, "Unlock all maps and difficulties", _unlock_maps)
	prerequisites = _toggle(research, "Unlock research prerequisites", _profile() != null and _profile().all_prerequisites, _unlock_prerequisites)
	_button(research, "Purchase all research", _edit_research.bind(true))
	_button(research, "Reset research", _edit_research.bind(false))
	_label(parent, "Research bonuses apply when starting a campaign.", 17)
	_label(parent, "Rune Cores and Tactical Skills", 25)
	var cores := _row(parent)
	var core := _picker(cores, _named(Run.Cores.DEFINITIONS), 240)
	_label(cores, "Socket")
	var socket := _number(cores, 1, int(Run.Cores.DATA.sockets), 1)
	_button(cores, "Grant and equip core", _grant_core.bind(core, socket))
	var skills := _row(parent)
	var skill := _picker(skills, _named(Run.Shop.DATA.relics), 240)
	_label(skills, "Slot (0 = auto)")
	var slot := _number(skills, 0, int(Run.Shop.DATA.max_slots), 0)
	_label(skills, "Rank")
	var rank := _number(skills, 1, 3, 1)
	_button(skills, "Grant Tactical Skill", _grant_selected_skill.bind(skill, slot, rank))
	_button(_row(parent), "Grant Aegis Charm (Protective Shield)", _grant_skill.bind("aegis_charm", slot, rank))
	_button(skills, "Reset skill cooldowns", _reset_cooldowns)
	_label(parent, "Developer files", 25)
	_button(_row(parent), "Reset developer profile and campaign", _confirm_reset_profile)

func _currency(currency: OptionButton, input: SpinBox, add: bool) -> void:
	var amount := int(input.value)
	var kind: String = _choice(currency)
	var run := _run()
	if run == null:
		return
	if kind == "Rune Crystals":
		_result(_profile().change_crystals(amount, add), "Rune Crystals saved.")
	elif _prep():
		var before := run.snapshot().duplicate(true)
		if kind == "Gold":
			run.gold = mini(1000000000, amount + (run.gold if add else 0))
		else:
			run.shop.state.essence = mini(1000000000, amount + (int(run.shop.state.essence) if add else 0))
		_result(run.save_edit(before), kind + " saved.")

func _test_speed(action: String) -> void:
	if not _prep():
		return
	var run := _run()
	var player := _profile()
	var ok := false
	match action:
		"two":
			ok = player.set_test_speeds(true, player.speed_three_unlocked)
		"permanent":
			ok = player.set_test_speeds(player.speed_two_unlocked, true)
		"temporary":
			ok = run.apply_verified_speed_reward({"status": "verified", "run_id": run.run_id})
		"reset":
			var before := run.snapshot().duplicate(true)
			run.speed_reward_until = 0
			ok = run.save_edit(before) and player.set_test_speeds(false, false)
			if ok:
				sandbox._set_speed(1)
	sandbox._refresh_battle_controls()
	_result(ok, "Sandbox speed entitlements saved.")

func _set_lives(input: SpinBox) -> void:
	if not _prep():
		return
	var run := _run()
	var before := run.snapshot().duplicate(true)
	run.lives = int(input.value)
	_result(run.save_edit(before), "Lives saved.")

func _set_free_spins(enabled: bool) -> void:
	var run := _run()
	if run != null:
		run.unlimited_spins = enabled
		_result(true, "Free spins enabled for this session." if enabled else "Normal spin costs restored.")

func _unlock_maps() -> void:
	var player := _profile()
	if player != null:
		_result(player.unlock_campaigns(), "All maps and difficulties are available, including Endless.")

func _unlock_prerequisites(enabled: bool) -> void:
	var player := _profile()
	if player != null and player.can_edit():
		player.all_prerequisites = enabled
		_result(true, "All research nodes revealed for this session." if enabled else "Normal research prerequisites restored.")

func _edit_research(grant: bool) -> void:
	var player := _profile()
	if player == null:
		return
	if grant:
		_result(player.grant_research(), "All %d research nodes purchased." % player.Research.DATA.nodes.size())
	else:
		_result(player.reset_sandbox_research(), "Research reset and costs refunded.")

func _grant_core(core: OptionButton, input: SpinBox) -> void:
	if not _prep():
		return
	var run := _run()
	var id: String = _choice(core)
	if not run.profile.unlock_core(id):
		feedback.text = "The core could not be unlocked."
		return
	var before := run.snapshot().duplicate(true)
	if id in run.profile.core_unlocks and id not in run.research_snapshot.core_unlocks:
		run.research_snapshot.core_unlocks.append(id)
		run.stat_profile().core_unlocks.append(id)
	var slot := int(input.value) - 1
	var old_slot: int = run.cores.state.sockets.find(id)
	run.cores.state.unlocked = maxi(int(run.cores.state.unlocked), slot + 1)
	if old_slot >= 0 and old_slot != slot:
		run.cores.equip(old_slot, "")
	if old_slot != slot:
		run.cores.equip(slot, id)
	_result(run.save_edit(before), "Rune Core equipped.")

func _grant_selected_skill(skill: OptionButton, input: SpinBox, rank: SpinBox) -> void:
	_grant_skill(_choice(skill), input, rank)

func _grant_skill(id: String, input: SpinBox, rank: SpinBox) -> void:
	if not _prep():
		return
	var run := _run()
	var before := run.snapshot().duplicate(true)
	var existing := run.shop.slot_of(id)
	var slot := int(input.value) - 1
	if slot < 0:
		slot = existing if existing >= 0 else run.shop.state.slots.find({})
	if slot < 0:
		feedback.text = "No empty slots. Choose a slot to replace."
		return
	var old: Dictionary = run.shop.state.slots[existing] if existing >= 0 else {}
	var skill_rank := mini(run.shop.max_rank(id), int(rank.value))
	if existing >= 0 and existing != slot:
		run.shop.state.slots[existing] = {}
	var entry := {"id": id, "level": skill_rank, "invested": run.shop.price(id) * skill_rank}
	if old.has("position"):
		entry.position = old.position
	run.shop.state.unlocked = maxi(int(run.shop.state.unlocked), slot + 1)
	run.shop.state.slots[slot] = entry
	_result(run.save_edit(before), "%s granted at rank %d." % [run.shop.definition(id).name, skill_rank])

func _reset_cooldowns() -> void:
	if not _live_battle():
		return
	var battle: RunBattle = sandbox.battle
	for unit: Dictionary in battle.units:
		if unit.friendly:
			unit.cooldown = 0.0
	battle.tactical.fountain_due = battle.elapsed
	battle.relics.meteor_due = battle.elapsed
	battle.relics.healing_due = battle.elapsed
	feedback.text = "Allied attack and recurring skill timers reset."

func _combat(parent: Control) -> void:
	_label(parent, "Campaign stage", 25)
	var row := _row(parent)
	var maps := []
	for chapter: String in Campaign.CHAPTERS:
		maps.append([Campaign.DATA.chapters[chapter].name, chapter])
	maps.append(["Endless", Campaign.ENDLESS])
	chapters = _picker(row, maps, 238)
	modes = _picker(row, Campaign.MODES, 150)
	var run := _run()
	if run != null and run.chapter_id in Campaign.CHAPTERS + [Campaign.ENDLESS]:
		chapters.select((Campaign.CHAPTERS + [Campaign.ENDLESS]).find(run.chapter_id))
		modes.select(Campaign.MODES.find(run.difficulty))
	_label(row, "Stage")
	stage_number = _number(row, 1, 50, 1)
	chapters.item_selected.connect(func(_index: int): _stage_bounds())
	modes.item_selected.connect(func(_index: int): _stage_bounds())
	_stage_bounds()
	stage_number.value = run.wave if run != null else 1
	_button(row, "Open stage", _open_stage)
	_label(parent, "Changing map or difficulty starts a new sandbox campaign.", 17)
	var actions := _row(parent)
	_button(actions, "Start battle", _start_battle)
	_button(actions, "Instant victory", _finish_combat.bind(true))
	_button(actions, "Instant defeat", _finish_combat.bind(false))
	_button(actions, "Reset current battle", _reset_battle)
	god_mode = _toggle(actions, "God mode · allies", run != null and run.god_mode, _set_god_mode)
	var spawn := _row(parent)
	var enemy := _picker(spawn, _named(Campaign.DATA.archetypes) + _named(Campaign.DATA.bosses), 255)
	_button(spawn, "Spawn enemy or boss", _spawn_enemy.bind(enemy))

func _stage_bounds() -> void:
	var chapter: String = _choice(chapters)
	modes.disabled = chapter == Campaign.ENDLESS
	if modes.disabled:
		modes.select(0)
	var limit := Campaign.stage_limit(chapter, _choice(modes))
	stage_number.max_value = limit if limit > 0 else 1000000000

func _open_stage() -> void:
	var run := _run()
	if run == null:
		return
	if sandbox.battle != null or not run.pending.is_empty():
		feedback.text = "Finish the current battle before opening another stage."
		return
	var chapter: String = _choice(chapters)
	var mode: String = _choice(modes)
	var wave := int(stage_number.value)
	if not Campaign.available(run.profile.campaign_records, chapter, mode) and not _profile().unlock_campaigns():
		feedback.text = "Could not unlock that sandbox campaign."
		return
	if not run.active or run.chapter_id != chapter or run.difficulty != mode:
		if not run.start_campaign(chapter, mode):
			feedback.text = "Could not start the sandbox campaign."
			return
	if not run.jump_to(wave):
		feedback.text = "Could not open the selected stage."
		return
	sandbox._show_machine()
	sandbox.manual_absorption = false
	sandbox.growth_dialog = false
	sandbox.paused = false
	sandbox._resume_campaign()
	_result(true, "%s · %s · Stage %d" % [run.chapter_name(), mode, wave])

func _start_battle() -> void:
	if not _prep():
		return
	sandbox._start_battle()
	feedback.text = "Battle started. Close the admin menu to play." if sandbox.battle != null else "Summon an ally and resolve any open game dialogs or Core offers first."

func _set_god_mode(enabled: bool) -> void:
	var run := _run()
	if run != null:
		run.god_mode = enabled
		feedback.text = "Allies are invulnerable." if enabled else "Allied damage restored."

func _spawn_enemy(picker: OptionButton) -> void:
	if not _live_battle():
		return
	var id: String = _choice(picker)
	var boss: bool = Campaign.DATA.bosses.has(id)
	var definition: Dictionary = Campaign.DATA.bosses[id] if boss else Campaign.DATA.archetypes[id]
	var battle: RunBattle = sandbox.battle
	var slot := battle.units.size() + battle.reinforcements.size()
	var hp: float = Campaign.DATA.enemy_health * (4.0 if boss else 1.0)
	var attack: float = Campaign.DATA.enemy_damage * (1.7 if boss else 1.0)
	var position := Vector2(1030.0 + 65.0 * (slot % 2), 164.0 + 76.0 * (slot % 6))
	var enemy := battle._enemy(definition, slot, position, hp, attack, 17.0, 0, boss, false, id)
	enemy.ability_due = battle.elapsed + 4.0
	battle.units.append(enemy)
	sandbox.field.queue_redraw()
	feedback.text = "Spawned %s." % definition.name

func _finish_combat(victory: bool) -> void:
	if not _live_battle():
		return
	var battle: RunBattle = sandbox.battle
	battle.victory = victory
	battle.finished = true
	sandbox._settle()
	_result(not _run().save_failed, "Battle outcome settled.")

func _reset_battle() -> void:
	if not _live_battle():
		return
	var battle := sandbox._new_battle_model() as RunBattle
	battle.audio_enabled = Audio.instance.has_recordings
	sandbox.battle = battle
	sandbox.field.battle = battle
	sandbox.field.finish_animation_time = 0.0
	sandbox.accumulator = 0.0
	sandbox.relic_finish_time = 0.0
	sandbox.field.queue_redraw()
	feedback.text = "Battle restarted from its original formation and seed."

func _confirm_reset_profile() -> void:
	if _run() == null:
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Reset developer profile?"
	dialog.dialog_text = "Delete the isolated developer profile and campaign checkpoint?"
	dialog.confirmed.connect(_reset_profile.call_deferred)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	sheet.add_child(dialog)
	dialog.popup_centered()

func _reset_profile() -> void:
	var run := _run()
	if run == null or not Run.Store.write(Access.PROFILE + ".reset_pending", {"confirmed": true}):
		feedback.text = "Could not begin the developer reset."
		return
	sandbox.battle = null
	sandbox.progress_reset_pending = true
	run.save_path = ""
	run.profile.path = ""
	sandbox._finish_progress_reset()
	if not sandbox.progress_reset_pending:
		close()
		toggle()
		feedback.text = "Developer profile and checkpoint reset."
	else:
		feedback.text = "Could not finish reset. Close this menu to retry from the sandbox screen."

func _animations(parent: Control) -> void:
	var row := _row(parent)
	_label(row, "Appearance")
	preview_appearance = _picker(row, [], 264)
	_label(row, "Quick access")
	var quick := _picker(row, [], 264)
	_add_choice(quick, "Phase 7.11 evolutions", -1)
	for kind: String in Run.CATALOG.classes + [Run.Jester.CLASS]:
		_add_appearance(kind, kind, 0, null)
		var paths: Array = Growth.DATA.subclasses[kind]
		for tier in paths.size():
			for branch: Dictionary in paths[tier]:
				_add_appearance(kind, branch.name, tier + 1, quick if kind in ["Knight", "Archer"] else null)
	for group: Dictionary in [Campaign.DATA.archetypes, Campaign.DATA.bosses]:
		for id: String in group:
			_add_choice(preview_appearance, group[id].name, {"art_id": id})
	preview_appearance.select(0)
	quick.select(0)
	quick.item_selected.connect(func(index: int):
		if index > 0:
			preview_appearance.select(int(_choice(quick)))
			_show_pose(pose))
	preview_appearance.item_selected.connect(func(_index: int): _show_pose(pose))
	var clips := _row(parent)
	for spec: Array in [["Idle", "idle"], ["Walk", "walk"], ["Normal Attack", "melee"],
			["Special Attack", "special"], ["Hit Reaction", "hit"], ["Evolution transition", "evolution"]]:
		_button(clips, spec[0], _show_pose.bind(spec[1]))
	var controls := _row(parent)
	preview = Preview.new()
	_toggle(controls, "Loop", true, func(enabled: bool): preview.looping = enabled)
	_button(controls, "Play", func(): preview.set_playing(true))
	_button(controls, "Pause", func(): preview.set_playing(false))
	_button(controls, "Previous frame", preview.step.bind(-1))
	_button(controls, "Next frame", preview.step.bind(1))
	var speeds := _picker(controls, [["0.25×", 0.25], ["0.5×", 0.5], ["1×", 1.0], ["2×", 2.0]], 108)
	speeds.select(2)
	speeds.item_selected.connect(func(_index: int): preview.speed = float(_choice(speeds)))
	parent.add_child(preview)
	_show_pose("idle")

func _add_appearance(kind: String, name: String, stage: int, quick: OptionButton) -> void:
	_add_choice(preview_appearance, name, {"class": kind, "subclass": name, "visual_stage": stage})
	if quick != null:
		_add_choice(quick, name, preview_appearance.item_count - 1)

func _show_pose(next: String) -> void:
	var look: Dictionary = _choice(preview_appearance)
	pose = next
	preview.show_pose(look, "ranged" if look.get("class") == "Archer" and next == "melee" else next)

func _audio_preview(parent: Control) -> void:
	_label(parent, "Preview supplied audio", 25)
	audio_counts = _label(parent, "")
	for category: String in ["music", "sfx"]:
		var row := _row(parent)
		var cues: Array = Audio.CUES.filter(func(cue): return cue.begins_with(category + "/"))
		var labels := {"music/battle.ogg": "Boss / Final Boss", "music/boss.ogg": "Elite / Judgment"}
		var choices := cues.map(func(cue): return [labels.get(cue, cue.trim_prefix(category + "/").trim_suffix(".ogg")), cue])
		var picker := _picker(row, choices, 300)
		_button(row, "Play " + ("music" if category == "music" else "effect"), func():
			feedback.text = "Audio preview playing." if Audio.instance.preview_cue(_choice(picker)) else "Cue unavailable. Install the local candidate pack to preview it.")
	_button(_row(parent), "Stop preview", Audio.instance.stop_preview)
