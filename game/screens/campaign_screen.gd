extends Control

const Audio := preload("res://game/audio/game_audio.gd")

const AdminSession := preload("res://game/admin/session.gd")
const AdminPanel := preload("res://game/admin/panel.gd")
const Display := preload("res://game/components/unit_display.gd")
const Premium := preload("res://game/components/preparation_theme.gd")
const ContextTooltip := preload("res://game/components/context_tooltip.gd")
var context_tooltip := ContextTooltip.new()
const UI := preload("res://game/components/ui_kit.gd")
const Profile := preload("res://game/progression/profile.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Visuals := preload("res://game/components/visual_settings.gd")
const Veil := preload("res://game/components/visual_veil.gdshader")
const Sprites := preload("res://game/components/unit_sprite.gd")
const Field := preload("res://game/screens/campaign_field.gd")
const Grid := preload("res://game/screens/rune_grid.gd")
const ResearchPanel := preload("res://game/screens/permanent_research_panel.gd")
var permanent_research: ResearchPanel
const Growth := Run.Growth
const Campaign := Run.Campaign
const CorePanel := preload("res://game/screens/rune_core_panel.gd")

signal spin_visual_stage(kind: String, frame: Dictionary)

const RelicShopPanel := preload("res://game/screens/relic_shop_panel.gd")
var relic_shop_panel: RelicShopPanel
var shop_button: Button
var wave_announcement: Panel
var stage_panel: Control
const Tutorial := preload("res://game/progression/tutorial.gd")
const TutorialGuide := preload("res://game/screens/tutorial_guide.gd")
var tutorial: Tutorial
var guide: TutorialGuide
var help_button: Button
var core_panel: CorePanel
var cascade_label: Label
var summon_scroll: ScrollContainer
var summon_title: Label
const DESIGN := Vector2(1920, 1080)

var profile: Profile
var run: Run
var battle: Battle
var encounter_music := ""
var ui := Control.new()
var gameplay_canvas := Control.new()
var header_art: TextureRect
var overlay: Control
var hud: Label
var lives_label: Label
var chapter_label: Label
var battlefield_enabled := true
var loading_transition := false
const InterfaceLoop := preload("res://game/components/interface_loop.gd")
const MenuMotion := preload("res://game/components/assignment4_menu.gd")
var currencies: BoxContainer
var status_label: Label
var briefing: Label
var boss_panel: Panel
var boss_portrait: TextureRect
var boss_details: Label
var boss_portrait_id := ""
var wave_rewards: HBoxContainer
var summon_panel: Panel
var summon_rows: VBoxContainer
var detail: Label
var detail_scroll: ScrollContainer
var character_stats: Panel
var character_name: Label
var character_rarity: Label
var character_level_text: Label
var character_native_text: Label
var inspection_cards: Array[Dictionary] = []
var imprint_panel: Panel
var imprint_layout_pair := PackedStringArray()
var imprint_layout_area := Rect2()
var imprint_layout_pending := false
var imprint_source: Label
var imprint_levels: Label
var imprint_research: Label
var imprint_icon: TextureRect
var imprint_scroll: ScrollContainer
var imprint_content: VBoxContainer
var imprint_title: Label
var imprint_footer: HBoxContainer
var imprint_transfer_buttons: Array[Button] = []
var imprint_effect: Label
var imprint_convert: Button
var imprint_cancel: Button
var preview_source := ""
var preview_target := ""
var machine: Control
var odds_panel: Control
var hero_panel: Control
var odds_text: RichTextLabel
const GameplayNotice := preload("res://game/components/gameplay_notice.gd")
var overflow_label: Label
var capacity_notice: Panel
var progression_notice: GameplayNotice
var action_notice: GameplayNotice
var starter_button: Button
var info_button: Button
var return_button: Button
var odds_return_button: Button
var animation_rng := RandomNumberGenerator.new()
var grid: Grid
var field: Field
var spin_button: Button
var wave_button: Button
var pause_button: Button
var quit_button: Button
var quit_dialog := false
var speed_button: Button
var lock_button: Button
var inspection_absorb_button: Button
var absorb_button: Button
var campaign_button: Button
var research_button: Button
var nudge_buttons: Array[Button] = []
var reverse_buttons: Array[Button] = []
var selected := -1
var absorb_target := ""
var source_key := ""
var wave_indicator: Label
var absorb_banner: Panel
var absorb_vortex: InterfaceLoop
var absorption_shade: Control
var absorb_indicator: Label
var absorb_instruction: Label
var absorb_caption: Label
var tutorial_absorption_levels := 0
var absorption_mode := false
var manual_absorption := false
var forced_absorption := false
var growth_dialog := false
var covered_focus: Array[Control] = []
const TacticalArt := preload("res://game/components/tactical_art.gd")
const UNIT_SKILL_ICONS := {
	"forge_edge": "flame_orb", "keen_volley": "archers_feather",
	"echo_thread": "lightning_stone", "shadow_pierce": "execution_blade",
	"mending_light": "healing_spring", "stone_rebuff": "guardian_shield",
	"buildup": "flame_orb", "volley": "archers_feather", "pierce": "execution_blade",
	"transfer": "lightning_stone", "execution": "execution_blade", "fortitude": "guardian_shield",
	"iron_skin": "guardian_shield", "barrier": "guardian_shield", "vampirism": "healing_spring",
	"haste": "archers_feather", "sacred_light": "healing_spring", "hunter": "flame_orb",
}
const BASE_SKILLS := {
	"Knight": "Fast melee strikes",
	"Archer": "Long-range bow attacks",
	"Mage": "Spells pierce part of the enemy’s armor",
	"Assassin": "Rapid close-range attacks",
	"Healer": "Restores health to injured allies",
	"Tank": "Draws attacks toward the frontline",
	"Jester": "Rune Card · Ranged magical damage"
}
var rolling := false
var paused := false
var speed := 1
var accumulator := 0.0
var relic_finish_time := 0.0
var progress_reset_pending := false
var admin_panel: Control
var profile_path := Profile.DEFAULT_PATH
var campaign_path := Run.DEFAULT_PATH

func _reset_marker() -> String:
	return profile_path + ".reset_pending"

func _enable_button_hover(node: Node) -> void:
	if node is BaseButton and is_ancestor_of(node):
		UI.enable_button_hover(node)

func _ready() -> void:
	get_tree().node_added.connect(_enable_button_hover)
	var launch := run == null
	if launch:
		Visuals.restore()
		var marker := _reset_marker()
		var interrupted_reset := FileAccess.file_exists(marker)
		if interrupted_reset:
			progress_reset_pending = _erase_progress() != OK
		if profile == null or interrupted_reset:
			profile = _new_profile_model("" if progress_reset_pending else profile_path)
		run = _new_campaign_model("" if progress_reset_pending else campaign_path)
	else:
		if profile == null:
			profile = run.profile
		profile_path = profile.path
		campaign_path = run.save_path
	speed = Visuals.battle_speed if _speed_allowed(Visuals.battle_speed) else 1
	add_child(ui)
	ui.add_child(context_tooltip)
	resized.connect(_fit)
	_fit()
	gameplay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(ui, gameplay_canvas, 0, 0, DESIGN.x, DESIGN.y)
	gameplay_canvas.visible = not launch and not progress_reset_pending
	var background := ColorRect.new()
	background.color = Color("#100d18")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(gameplay_canvas, background, 0, 0, 1920, 1080)
	header_art = Art.image(null, true)
	header_art.clip_contents = true
	header_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	place(gameplay_canvas, header_art, 192, 0, 1536, 184)
	var edge_fade := GradientTexture2D.new()
	edge_fade.width = 256
	edge_fade.height = 1
	edge_fade.gradient = Gradient.new()
	edge_fade.gradient.offsets = PackedFloat32Array([0.0, 0.065, 0.935, 1.0])
	edge_fade.gradient.colors = PackedColorArray([background.color, Color.TRANSPARENT, Color.TRANSPARENT, background.color])
	var banner_mask := TextureRect.new()
	banner_mask.texture = edge_fade
	banner_mask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(gameplay_canvas, banner_mask, 192, 0, 1536, 184)
	place(gameplay_canvas, Art.image(Art.premium_texture("branding/rune_legion_logo.png")), 490, -4, 940, 178)
	var header := Control.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(gameplay_canvas, header, 20, 158, 1880, 62)
	premium_panel(header, Rect2(0, 0, 1880, 62), "hud_frame", Vector2(37, 20))

	currencies = UI.stack(false, 12)
	for id in ["gold", "essence", "crystals"]:
		var group := UI.stack(false, 8)
		var icon := Art.image(Art.premium_reward_icon(id))
		icon.custom_minimum_size = Vector2(35, 35)
		group.add_child(icon)
		var counter := UI.label("", 20, UI.IVORY)
		counter.name = id
		counter.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		counter.custom_minimum_size.x = 155 if id == "gold" else 104
		group.add_child(counter)
		currencies.add_child(group)
	place(header, currencies, 42, 4, 515, 56)

	lives_label = UI.label("", 30, Color("#f18b9b"), true)
	lives_label.mouse_filter = Control.MOUSE_FILTER_PASS
	lives_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lives_label.tooltip_text = "Remaining lives"
	place(header, lives_label, 567, 3, 245, 56)
	var army_icon := Art.image(Premium.art("army"))
	place(header, army_icon, 819, 14, 37, 36)
	hud = UI.label("", 21, UI.IVORY)
	hud.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(header, hud, 861, 4, 192, 56)
	capacity_notice = panel(header, 856, 34, 197, 21)
	capacity_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capacity_notice.z_index = 9
	capacity_notice.add_theme_stylebox_override("panel", UI.surface(Color("#3e1625"), Color("#df6678"), 5))
	overflow_label = UI.label("", 14, Color("#ffd6dc"))
	overflow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overflow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overflow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(capacity_notice, overflow_label, 0, 0, 197, 21)
	capacity_notice.hide()
	chapter_label = UI.label("", 20, Premium.GOLD, true)
	chapter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chapter_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(header, chapter_label, 1053, 4, 320, 56)
	permanent_research = ResearchPanel.new(self)
	help_button = prep_button(header, "", _help, Rect2(1384, 6, 58, 51), "secondary", "help")
	help_button.tooltip_text = "Help & Tutorials"
	research_button = prep_button(header, "Research", _research, Rect2(1454, 6, 168, 51), "secondary", "research")
	research_button.icon = Art.premium_reward_icon("research")
	campaign_button = prep_button(header, "Main Menu", _main_menu, Rect2(1634, 6, 214, 51), "secondary", "home")

	var console := premium_panel(gameplay_canvas, Rect2(14, 228, 426, 799), "panel_background", Vector2(27, 20))
	machine = Control.new()
	place(console, machine, 39, 0, 349, 895)
	machine.scale = Vector2.ONE * 0.91
	place(machine, Art.image(Art.premium_texture("ui/section_header.png")), -36, -2, 455, 107)
	var foundry_label := UI.label("Rune Foundry", 37, Premium.GOLD, true)
	foundry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foundry_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(machine, foundry_label, 26, 23, 337, 57)
	grid = Grid.new()
	grid.use_preparation_theme = true
	place(machine, grid, 54, 201, 294, 155)
	place(machine, Art.image(Art.premium_texture("ui/foundry_frame.png")), -40, 78, 465, 353)
	for reel in 3:
		nudge_buttons.append(prep_button(machine, "Nudge ↓", _nudge.bind(reel), Rect2(_nudge_center(reel) - 51, 421, 102, 59)))
		reverse_buttons.append(prep_button(machine, "↑", _nudge.bind(reel, true), Rect2(_nudge_center(reel) + 1, 421, 50, 59)))
		nudge_buttons[reel].icon = Art.premium_reward_icon("nudge")
		nudge_buttons[reel].add_theme_constant_override("icon_max_width", 16)
		nudge_buttons[reel].add_theme_font_size_override("font_size", 16)
		reverse_buttons[reel].tooltip_text = "Nudge up"
	spin_button = prep_button(machine, "Spin", _spin, Rect2(27, 484, 333, 76), "magic")
	spin_button.icon = Art.premium_reward_icon("gold")
	spin_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	spin_button.add_theme_constant_override("icon_max_width", 32)
	Premium.premium_button(spin_button, "spin_button", Vector2(50, 20))
	spin_button.add_theme_font_override("font", UI.SERIF)
	spin_button.add_theme_font_size_override("font_size", 29)
	briefing = UI.label("", 19, UI.IVORY)
	briefing.mouse_filter = Control.MOUSE_FILTER_PASS
	place(machine, briefing, 34, 583, 229, 55)
	info_button = prep_button(machine, "", _show_odds, Rect2(269, 590, 48, 48), "secondary", "info")
	info_button.tooltip_text = "Symbol and recruitment probabilities"
	starter_button = prep_button(machine, "Call a starter knight", _call_starter, Rect2(31, 644, 286, 47))
	starter_button.tooltip_text = "A free recruit when your army is empty and you cannot spin."
	cascade_label = UI.label("", 18, Premium.GOLD)
	cascade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cascade_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(machine, cascade_label, 34, 649, 281, 38)

	odds_panel = Control.new()
	place(console, odds_panel, 56, 0, 349, 895)
	odds_panel.scale = Vector2.ONE * 0.91
	place(odds_panel, UI.label("Foundry Odds", 35, Premium.GOLD, true), 30, 50, 291, 55)
	var odds_scroll := ScrollContainer.new()
	odds_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	odds_text = RichTextLabel.new()
	odds_text.bbcode_enabled = true
	odds_text.fit_content = true
	odds_text.scroll_active = false
	odds_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	odds_text.add_theme_font_size_override("normal_font_size", 19)
	odds_text.add_theme_font_size_override("bold_font_size", 19)
	odds_scroll.add_child(odds_text)
	place(odds_panel, odds_scroll, 30, 123, 289, 645)
	odds_return_button = prep_button(odds_panel, "Return to reels", _show_machine, Rect2(30, 785, 289, 55))

	hero_panel = Control.new()
	place(console, hero_panel, 47, 0, 349, 695)
	hero_panel.scale = Vector2.ONE * 0.96
	character_name = UI.label("", 27, UI.GOLD, true)
	character_name.mouse_filter = Control.MOUSE_FILTER_PASS
	character_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(hero_panel, character_name, 16, 42, 219, 37)
	var stats_button := prep_button(hero_panel, "ⓘ", _toggle_character_stats, Rect2(238, 46, 39, 33))
	stats_button.tooltip_text = "Detailed character stats"
	lock_button = prep_button(hero_panel, "", _lock, Rect2(282, 46, 39, 33), "secondary", "lock")
	character_rarity = UI.label("", 17, UI.GOLD)
	place(hero_panel, character_rarity, 16, 81, 305, 27)
	character_level_text = UI.label("", 16, UI.IVORY)
	place(hero_panel, character_level_text, 16, 109, 305, 24)
	character_native_text = UI.label("", 15, UI.MUTED)
	character_native_text.mouse_filter = Control.MOUSE_FILTER_PASS
	character_native_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(hero_panel, character_native_text, 16, 134, 305, 20)
	place(hero_panel, UI.label("Inherited Imprints", 21, UI.GOLD, true), 16, 157, 305, 26)
	for index in 5:
		var card := panel(hero_panel, 16, 185 + index * 83, 305, 76)
		var icon := Art.image(null)
		place(card, icon, 9, 12, 50, 50)
		var title := UI.label("", 18, UI.GOLD, true)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		place(card, title, 67, 6, 228, 24)
		var effect := UI.label("", 15, UI.IVORY)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		place(card, effect, 67, 31, 228, 41)
		inspection_cards.append({"card": card, "icon": icon, "title": title, "effect": effect})
	inspection_absorb_button = prep_button(hero_panel, "Absorb", _choose_absorption, Rect2(16, 607, 148, 38), "magic")
	return_button = prep_button(hero_panel, "Reels", _show_machine, Rect2(174, 607, 147, 38))
	return_button.tooltip_text = "Return to reels"
	for control: Button in [inspection_absorb_button, return_button]:
		control.add_theme_font_size_override("font_size", 16)
	_show_machine()

	stage_panel = Control.new()
	stage_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(gameplay_canvas, stage_panel, 450, 228, 1456, 799)
	var battlefield := Rect2(22, 22, 1412, 642)
	field = Field.new()
	field.run = run
	field.clip_contents = true
	field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	field.picked.connect(_pick_battlefield)
	field.deployed.connect(_deploy_hero)
	field.watchtower_dropped.connect(_mount_watchtower)
	field.absorption_dropped.connect(_drop_absorption)
	field.absorption_hover.connect(_hover_absorption)
	place(stage_panel, field, battlefield.position.x, battlefield.position.y, 1269, 666)
	field.scale = battlefield.size / Vector2(1269, 666)
	place(stage_panel, Premium.battlefield_frame(), 0, 0, 1456, 686)
	_build_imprint_panel()

	absorb_button = prep_button(stage_panel, "", _choose_absorption, Rect2(1291, 32, 122, 122), "magic")
	absorb_button.toggle_mode = true
	absorb_vortex = InterfaceLoop.new("absorption")
	absorb_vortex.set_playing(false)
	place(absorb_button, absorb_vortex, 0, 0, 122, 122)
	absorb_caption = UI.label("", 18, UI.IVORY, true)
	absorb_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	absorb_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	absorb_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var absorb_plate := Panel.new()
	absorb_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	absorb_plate.add_theme_stylebox_override("panel", UI.surface(Color("#24122bee"), Color("#d6a85d"), 7))
	place(stage_panel, absorb_plate, 1280, 158, 145, 30)
	place(absorb_plate, absorb_caption, 0, 0, 145, 30)
	absorb_banner = panel(stage_panel, 434, 96, 588, 72)
	absorb_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	absorb_banner.add_theme_stylebox_override("panel", UI.surface(Color("#120e1aee"), UI.GOLD, 10))
	absorb_indicator = _notification_label("ABSORPTION ACTIVE", 27, UI.GOLD)
	var bold := FontVariation.new()
	bold.base_font = UI.SERIF
	bold.variation_embolden = 0.65
	absorb_indicator.add_theme_font_override("font", bold)
	absorb_instruction = _notification_label("Drag a source onto a recipient, then confirm the transfer.", 19, UI.IVORY)
	place(absorb_banner, absorb_indicator, 12, 5, 564, 33)
	place(absorb_banner, absorb_instruction, 12, 38, 564, 27)
	wave_indicator = _notification_label("", 27, Premium.GOLD)
	wave_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var wave_plate := panel(stage_panel, 519, 32, 418, 56)
	wave_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_plate.add_theme_stylebox_override("panel", UI.surface(Color("#120e1aee"), UI.GOLD, 8))
	place(wave_plate, wave_indicator, 7, 1, 404, 53)
	wave_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lower_bar := Control.new()
	lower_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	premium_panel(stage_panel, Rect2(0, 688, 1456, 104), "panel_background", Vector2(28, 21))
	place(stage_panel, lower_bar, 0, 696, 1456, 90)
	relic_shop_panel = RelicShopPanel.new(self, lower_bar)
	shop_button = prep_button(lower_bar, "Skill Shop", _open_skill_shop, Rect2(875, 17, 157, 53), "secondary", "shop")
	summon_panel = prep_panel(stage_panel, Rect2(1038, 200, 394, 128), "foundry", 30, 37)
	summon_panel.hide()
	summon_title = UI.label("Summoned", 30, UI.GOLD, true)
	place(summon_panel, summon_title, 19, 10, 240, 50)
	var dismiss := prep_button(summon_panel, "Close", _show_summons.bind([]), Rect2(285, 13, 88, 42))
	dismiss.custom_minimum_size.y = 42
	dismiss.size.y = 42
	dismiss.add_theme_font_size_override("font_size", 17)
	summon_rows = VBoxContainer.new()
	summon_rows.add_theme_constant_override("separation", 7)
	summon_scroll = ScrollContainer.new()
	summon_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summon_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summon_scroll.add_child(summon_rows)
	place(summon_panel, summon_scroll, 19, 66, 354, 54)
	core_panel = CorePanel.new(self, machine, stage_panel)
	var notices := VBoxContainer.new()
	notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notices.add_theme_constant_override("separation", 10)
	notices.z_index = 5
	place(gameplay_canvas, notices, DESIGN.x * 0.5 - 280, 490, 560, 0)
	progression_notice = GameplayNotice.new()
	action_notice = GameplayNotice.new()
	notices.add_child(progression_notice)
	notices.add_child(action_notice)
	status_label = UI.label("", 18, Premium.GOLD)
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(gameplay_canvas, status_label, 56, 1024, 1220, 43)
	wave_button = prep_button(stage_panel, "Fight", _start_battle, Rect2(1138, 560, 275, 81), "magic")
	Premium.premium_button(wave_button, "fight_button", Vector2(49, 22))
	wave_button.add_theme_font_override("font", UI.SERIF)
	wave_button.add_theme_font_size_override("font_size", 26)
	pause_button = prep_button(lower_bar, "Pause", _pause, Rect2(1044, 11, 138, 53), "secondary", "pause")
	quit_button = prep_button(lower_bar, "Quit", _prompt_quit, Rect2(1194, 11, 84, 53), "secondary")
	speed_button = prep_button(lower_bar, "×1", _speed, Rect2(1290, 11, 138, 53), "secondary", "speed")
	for chrome: Button in [help_button, research_button, campaign_button, shop_button, pause_button, quit_button, speed_button, absorb_button]:
		Premium.premium_button(chrome, "panel_background", Vector2(22, 16))
	for button: Button in [shop_button, pause_button, quit_button, speed_button]:
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", 17)
		button.add_theme_constant_override("h_separation", 7)
		button.add_theme_font_size_override("font_size", 18)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var patch := button.get_theme_stylebox(state)
			patch.set_content_margin(SIDE_LEFT, 16)
			patch.set_content_margin(SIDE_RIGHT, 13)
	boss_panel = premium_panel(stage_panel, Rect2(31, 33, 456, 132), "panel_background", Vector2(32, 23))
	boss_portrait = Art.image(null)
	place(boss_panel, boss_portrait, 11, 8, 110, 112)
	boss_details = UI.label("", 18, UI.IVORY, true)
	boss_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(boss_panel, boss_details, 125, 10, 314, 112)
	boss_panel.hide()
	wave_rewards = UI.stack(false, 12)
	place(gameplay_canvas, wave_rewards, 1300, 1029, 573, 34)
	get_window().focus_exited.connect(field.cancel_pointer)
	absorption_shade = Control.new()
	absorption_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	absorption_shade.z_index = 8
	absorption_shade.hide()
	absorption_shade.draw.connect(_draw_absorption_shade)
	place(ui, absorption_shade, 0, 0, DESIGN.x, DESIGN.y)
	tutorial = Tutorial.new(profile, run.resumed_checkpoint or run.unreadable_checkpoint or not profile.wave_receipts.is_empty() or not profile.campaign_records.is_empty())
	guide = TutorialGuide.new(self, tutorial)
	guide.z_index = 10
	place(ui, guide, 0, 0, 1920, 1080)
	battlefield_enabled = not launch and not progress_reset_pending
	status("Spin to summon heroes." if run.highest == 0 else "Run resumed at wave %d." % run.wave)
	refresh()
	if progress_reset_pending:
		_show_reset_retry()
	elif launch:
		_main_menu()
	elif run.progress_protected():
		_main_menu()
	elif run.active:
		_resume_campaign()
	elif not run.result.is_empty():
		_results()
	admin_panel = AdminPanel.new(self)
	place(ui, admin_panel, 0, 0, DESIGN.x, DESIGN.y)

func _new_profile_model(path: String) -> Profile:
	return Profile.new(path, campaign_path if not path.is_empty() else "")

func _new_campaign_model(checkpoint: String) -> Run:
	return Run.new(profile, checkpoint, false)

func _new_battle_model() -> Battle:
	return Battle.new(run)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		if is_instance_valid(field):
			field.cancel_pointer()
		if not progress_reset_pending and run != null and run.active and not run.unreadable_checkpoint:
			run.save()

func _fit() -> void:
	var ratio := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	ui.scale = Vector2.ONE * ratio
	ui.position = (size - DESIGN * ratio) * 0.5
	ui.size = DESIGN
	if is_instance_valid(imprint_panel):
		_fit_absorption_preview.call_deferred()

static func place(parent: Control, child: Control, x: float, y: float, w: float, h: float) -> void:
	UI.place(parent, child, 0, 0, 0, 0, x, y, x + w, y + h)

func prep_panel(parent: Control, bounds: Rect2, texture: String, x_margin: float, y_margin: float, tint := Color.WHITE, center := true) -> Panel:
	var item := Panel.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_stylebox_override("panel", Premium.patch(texture, x_margin, y_margin, tint, center))
	place(parent, item, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	return item

func premium_panel(parent: Control, bounds: Rect2, texture: String, margins: Vector2, center := true, tint := Color.WHITE) -> Panel:
	var item := Panel.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_stylebox_override("panel", Premium.premium_patch(texture, margins, tint, center))
	place(parent, item, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	return item

func prep_button(parent: Control, title: String, action: Callable, bounds: Rect2, kind := "secondary", icon := "") -> Button:
	var item := Premium.button(title, kind, icon)
	item.pressed.connect(Audio.instance.sfx.bind(_button_cue(title)))
	item.pressed.connect(action)
	place(parent, item, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	return item

func panel(parent: Control, x: float, y: float, w: float, h: float) -> Panel:
	var item := Panel.new()
	item.add_theme_stylebox_override("panel", UI.surface(Color("#1c142b"), UI.LINE))
	place(parent, item, x, y, w, h)
	return item

func button(parent: Control, title: String, action: Callable, x: float, y: float, w: float, kind := "secondary") -> Button:
	var item := UI.button(title, kind)
	place(parent, item, x, y, w, 58)
	item.pressed.connect(Audio.instance.sfx.bind(_button_cue(title)))
	item.pressed.connect(action)
	return item

func _button_cue(title: String) -> String:
	if title in ["Back", "Main Menu", "Cancel"]:
		return "ui/back"
	if title in ["Confirm Quit", "Replace and Start", "Permanently reset progress"]:
		return "ui/confirm"
	if title in ["Research", "Permanent Research", "Skill Shop", "Settings"]:
		return "ui/open"
	return "ui/click"

func status(message: String) -> void:
	status_label.text = message
	if run.save_failed:
		status_label.text += "  •  Active checkpoint could not be saved."

func warn_action(title: String, reason: String) -> void:
	status(reason)
	action_notice.flash(title, reason)

func refresh() -> void:
	var preparing := run.active and run.battle_id.is_empty() and battle == null and not rolling and run.pending.is_empty() and not run.has_core_offer()
	var overflow := run.overflow()
	forced_absorption = run.active and battle == null and overflow > 0
	absorption_mode = forced_absorption or manual_absorption
	var absorbing := absorption_mode or not absorb_target.is_empty()
	var reviewing := not absorb_target.is_empty()
	var growth_slot := run.next_growth_choice()
	var pending_growth := growth_slot >= 0
	var wave_text := str(run.wave) if run.wave_limit() == 0 else "%d/%d" % [run.wave, run.wave_limit()]
	hud.text = "Army slots  %d / %d" % [run.occupied_slots(), run.capacity]
	var life_font := lives_label.get_theme_font("font")
	var life_size := lives_label.get_theme_font_size("font_size")
	var heart_width := life_font.get_string_size("♥ ", HORIZONTAL_ALIGNMENT_LEFT, -1, life_size).x
	lives_label.text = "♥ ".repeat(run.lives).strip_edges() if run.lives > 0 and run.lives * heart_width <= lives_label.size.x else "♥  %d" % run.lives
	lives_label.tooltip_text = "%d lives remaining" % run.lives
	for entry in [["gold", "Gold", run.gold], ["essence", "Essence", int(run.shop.state.essence)], ["crystals", "Crystals", profile.crystals]]:
		var counter: Label = currencies.find_child(entry[0], true, false)
		counter.text = "%s %d" % [entry[1], entry[2]]
		var font := counter.get_theme_font("font")
		var width := font.get_string_size(counter.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		counter.add_theme_font_size_override("font_size", mini(20, floori(20.0 * counter.custom_minimum_size.x / maxf(width + 3.0, 1.0))))
		counter.tooltip_text = counter.text
		counter.mouse_filter = Control.MOUSE_FILTER_PASS
	var nudges := run.nudges_remaining()
	briefing.text = "%d spins left  ·  %d %s\n%s" % [run.spins_remaining(), nudges, "nudge" if nudges == 1 else "nudges", run.difficulty]
	if not run.modifier_id.is_empty():
		var modifier: Dictionary = run.modifier_definition()
		briefing.tooltip_text = "%s · %s" % [modifier.name, modifier.description]
	else:
		briefing.tooltip_text = ""
	starter_button.visible = preparing and not absorbing and run.can_call_starter()
	cascade_label.visible = not starter_button.visible
	wave_indicator.text = "%s · %s" % [run.wave_kind(), wave_text]
	chapter_label.text = "%s · %s" % [run.chapter_name(), run.difficulty]
	var notice_title := ""
	var notice_body := ""
	if battle == null and pending_growth:
		notice_title = "Growth decision ready"
		notice_body = "Choose the next evolution or Awakening before continuing."
	if battle == null and run.has_jester_reserves():
		if notice_title.is_empty():
			notice_title = "Jester reserves"
		notice_body += ("\n" if not notice_body.is_empty() else "") + "One Jester fights. Absorb duplicates, or keep them in reserve."
	progression_notice.update_message(notice_title, notice_body)
	if odds_panel.visible:
		_update_odds()
	spin_button.text = "Spin  ·  Free (Admin)" if run.free_spin() else "Spin  ·  %d Gold" % run.spin_cost()
	spin_button.disabled = not preparing or reviewing or (absorbing and not run.free_spin()) or not run.can_spin()
	spin_button.tooltip_text = "Spin the reels"
	if run.active and not rolling and not run.free_spin():
		if overflow > 0:
			spin_button.tooltip_text = "Resolve army overflow before spinning."
		elif run.gold < run.spin_cost():
			spin_button.tooltip_text = "Not enough Gold. This spin costs %d Gold." % run.spin_cost()
		elif run.spins_remaining() <= 0:
			spin_button.tooltip_text = "No spins remaining this wave."
		elif absorbing:
			spin_button.tooltip_text = "Finish absorption before spinning."
	info_button.disabled = not preparing or absorbing
	wave_button.disabled = not preparing or reviewing or (absorbing and not forced_absorption) or pending_growth or run.army_count() == 0
	wave_button.text = "Fight" if run.wave_kind() == "Wave" else "Fight " + run.wave_kind()
	wave_button.tooltip_text = "Recruit a hero before fighting." if run.army_count() == 0 else "Start battle · %s" % run.wave_kind()
	campaign_button.disabled = reviewing or battle != null or rolling or not run.pending.is_empty() or run.has_core_offer()
	research_button.disabled = campaign_button.disabled or absorbing
	shop_button.disabled = not preparing or absorbing
	help_button.disabled = battle != null or rolling or absorbing or not _tutorial_enabled()
	relic_shop_panel.refresh_bar()
	_refresh_battle_controls()
	var reverse := run.cores.equipped("reverse")
	for reel in 3:
		var item := nudge_buttons[reel]
		item.disabled = not preparing or absorbing or run.nudges_remaining() == 0 or run.grid.is_empty()
		item.text = "↓" if reverse else "Nudge"
		item.tooltip_text = "No Nudges remaining this wave." if nudges == 0 else ("Spin to fill the board before Nudging." if run.grid.is_empty() else "Nudge down")
		if not item.disabled and ((run.cores.equipped("joker_candle") and int(run.cores.state.candle) == reel) or (run.cores.equipped("foresight_lens") and run.cores.state.foresight and reel == 0)):
			var incoming := run.incoming_nudge(reel)
			item.text = ("↓ " if reverse else "") + ("Joker" if incoming == Run.Cores.WILD else incoming)
			item.tooltip_text = "Incoming: " + item.text
		item.size.x = 50 if reverse else 102
		reverse_buttons[reel].visible = reverse
		reverse_buttons[reel].disabled = item.disabled
	absorb_button.disabled = not preparing
	absorb_button.set_pressed_no_signal(absorption_mode)
	absorb_banner.visible = absorption_mode and battle == null
	core_panel.banner.position.y = 176 if absorption_mode else 112
	absorb_caption.text = "Overflow Absorb" if forced_absorption else ("Absorption On" if absorption_mode else "Absorption Off")
	absorb_button.tooltip_text = "Overflow activates absorption. Drag onto open ground to reposition." if forced_absorption else ("Exit absorption mode" if absorption_mode else "Absorption · Drag a source onto a recipient")
	absorb_button.visible = battle == null
	absorb_caption.get_parent().visible = battle == null
	absorb_button.modulate = Color.WHITE if absorption_mode else Color(0.80, 0.76, 0.88)
	_refresh_character_panel(preparing)
	core_panel.refresh(preparing and not absorbing)
	field.selected = growth_slot if selected < 0 else selected
	field.absorption_source_slot = run.slot_for(source_key)
	field.absorbing = absorption_mode
	if absorb_target.is_empty():
		field.absorption_drop_slot = -1
	field.interactive = preparing and not growth_dialog and absorb_target.is_empty()
	if not field.interactive:
		field.cancel_pointer()
	if battlefield_enabled:
		if gameplay_canvas.visible and header_art.texture == null:
			header_art.texture = Art.premium_texture("ui/header_background.webp")
		if run.active:
			field.update_environment()
		field.refresh_preview()
	_refresh_boss_panel()
	if not rolling:
		grid.golden_cell = int(run.cores.state.destiny) if run.cores.equipped("golden_destiny") else -1
		grid.clover_cell = int(run.cores.state.clover) if run.cores.equipped("fortune_clover") and run.cores.available("fortune_clover") else -1
		grid.show_symbols(run.grid, grid.wins if grid.symbols == run.grid else [], -1, int(run.cores.state.memory_cell))
	_update_tutorial()
	if preparing and not reviewing and battlefield_enabled and gameplay_canvas.visible and can_process():
		_open_pending_growth(growth_slot)

func _open_pending_growth(slot: int) -> void:
	if slot < 0 or growth_dialog or is_instance_valid(overlay):
		return
	selected = slot
	if not run.promotion_options(slot).is_empty():
		_show_promotion()
	else:
		_show_awakening()

func _refresh_boss_panel() -> void:
	# Keep the optional detail pane beside the upper-rear tower.
	character_stats.position.x = 288 if run.shop.slot_of("wooden_watchtower") >= 0 else 12
	var chapter: Dictionary = Campaign.DATA.chapters.get(run.chapter_id, {})
	var id: String = chapter.get("boss", "")
	if not battlefield_enabled or not run.active or id.is_empty() or run.wave_kind() not in ["Boss", "Final Boss"]:
		boss_panel.hide()
		character_stats.position.y = 54
		boss_portrait.texture = null
		boss_portrait_id = ""
		return
	if boss_portrait_id != id:
		boss_portrait.texture = Art.premium_boss_portrait(id)
		boss_portrait_id = id
	boss_panel.visible = boss_portrait.texture != null
	character_stats.position.y = boss_panel.position.y + boss_panel.size.y + 12 if boss_panel.visible else 54
	var info := run.boss_definition()
	var hint: String = info.hint
	if battle != null:
		for unit in battle.units:
			if unit.boss:
				hint = "Health %d / %d" % [ceili(maxf(0.0, unit.hp)), ceili(unit.max_hp)]
				break
	var details := "%s\n%s · %s · Wave %d\n%s" % [info.name, run.chapter_name(), run.difficulty, run.wave, hint]
	if boss_details.text != details:
		boss_details.text = details

func _tutorial_enabled() -> bool:
	return tutorial != null and tutorial.profile == profile

func _sync_absorption_presentation() -> void:
	var active := absorption_mode and battlefield_enabled and gameplay_canvas.visible and battle == null \
		and not is_instance_valid(overlay) and not growth_dialog
	absorption_shade.visible = active
	absorb_vortex.set_playing(active)
	absorption_shade.queue_redraw()

func _draw_absorption_shade() -> void:
	var to_shade := absorption_shade.get_global_transform_with_canvas().affine_inverse() * field.get_global_transform_with_canvas()
	var field_bounds := to_shade * Rect2(Vector2.ZERO, field.size)
	var dim := Color("#09061194")
	absorption_shade.draw_rect(Rect2(0, 0, DESIGN.x, field_bounds.position.y), dim)
	absorption_shade.draw_rect(Rect2(0, field_bounds.end.y, DESIGN.x, DESIGN.y - field_bounds.end.y), dim)
	absorption_shade.draw_rect(Rect2(0, field_bounds.position.y, field_bounds.position.x, field_bounds.size.y), dim)
	absorption_shade.draw_rect(Rect2(field_bounds.end.x, field_bounds.position.y,
		DESIGN.x - field_bounds.end.x, field_bounds.size.y), dim)

func _update_tutorial() -> void:
	_sync_absorption_presentation()
	if guide == null:
		return
	if not _tutorial_enabled():
		guide.show_lesson({}, null)
		return
	if is_instance_valid(overlay) or not absorb_target.is_empty():
		return
	var preparation := run.active and battlefield_enabled
	var clear := run.can_manage_cores() and not run.has_core_offer()
	var safe := preparation and clear and battle == null and not rolling and not is_instance_valid(overlay) and not growth_dialog and not run.unreadable_checkpoint
	var owned: bool = run.shop.state.slots.any(func(item): return not item.is_empty())
	var has_upgrade := false
	if preparation and not tutorial.is_done("upgrade"):
		for index in run.shop.state.stock.size():
			if run.shop.can_buy(index) and run.shop.level(run.shop.state.stock[index].id) > 0:
				has_upgrade = true
				break
	var promotion_ready := run.next_promotion() >= 0
	var teaching_absorption := safe and not tutorial.is_done(Tutorial.ABSORPTION_LESSON)
	var pair := _absorption_pair() if teaching_absorption else Vector2i(-1, -1)
	var tower_archer := -1
	if safe and field.interactive and not absorption_mode and not promotion_ready and not tutorial.is_done(Tutorial.WATCHTOWER_LESSON) \
			and run.shop.slot_of("wooden_watchtower") >= 0 and run.watchtower_slot() < 0:
		for slot in run.combat_slots():
			if run.hero_at(slot).get("class") == "Archer":
				tower_archer = slot
				break
	var facts := {
		"mount_watchtower": tower_archer >= 0,
		"speed_unlock": profile.speed_two_unlocked and not absorption_mode,
		"safe": safe, "preparation": preparation and run.can_spin(), "hero": run.army_count() > 0,
		"victory": run.wave > 1, "reinforce": run.wave > 1 and run.can_spin(),
		"essence": _has_tutorial_offer(false), "judgment": run.wave_kind() != "Wave",
		"resume": run.highest > 0,
		"nudge": not run.grid.is_empty() and run.nudges_remaining() > 0,
		"battle": run.army_count() > 0 and not promotion_ready,
		"absorb_drag_v2": pair.x >= 0,
		"overflow": run.overflow() > 0 and _can_teach_capacity(), "core": core_panel.sockets.any(func(socket): return not socket.disabled),
		"duplicate": has_upgrade, "relic": owned, "promotion": promotion_ready,
		"crystals": run.earned + run.bonuses > 0 or profile.crystals > 0
	}
	tutorial.observe(facts)
	var lesson := tutorial.next_lesson(facts)
	guide.absorption_pair = Vector2i(-1, -1)
	guide.watchtower_archer = tower_archer if lesson.get("id") == Tutorial.WATCHTOWER_LESSON else -1
	var lesson_id: String = lesson.get("id", "")
	if safe and manual_absorption and not forced_absorption and tutorial_absorption_levels > 0 and not tutorial.profile.tutorial.get("skip_all", false):
		lesson = {"title": "+%d Absorb LV" % tutorial_absorption_levels, "text": "Tap the absorption icon again to return to normal placement.",
			"target": "absorb", "required": true, "feedback": true}
	elif lesson_id == Tutorial.ABSORPTION_LESSON:
		lesson = lesson.duplicate()
		if absorption_mode:
			lesson.title = "Drag, then release"
			lesson.text = "Drag the highlighted source onto the target. Release to transfer the native imprint or convert it to Absorb LV."
			lesson.target = "absorb_drag"
			guide.absorption_pair = pair
		else:
			lesson.text = "Tap the purple absorption icon to enter absorption mode."
	elif absorption_mode and lesson_id != "capacity":
		lesson = {}
	var reels_return := odds_return_button if odds_panel.visible else return_button
	var anchors := {"hud": hud, "spin": spin_button if machine.visible else reels_return,
		"formation": field, "watchtower": field, "wave": wave_button, "overflow_field": field, "nudge": nudge_buttons[1], "battle": wave_button,
		"absorb": absorb_button, "absorb_drag": field, "shop": shop_button,
		"research": research_button, "speed": speed_button, "cores": core_panel.sockets[0], "promotion": field}
	for socket in core_panel.sockets:
		if not socket.disabled:
			anchors.cores = socket if machine.visible else reels_return
			break
	for socket in relic_shop_panel.relic_buttons:
		if not socket.disabled:
			anchors.relics = socket
			break
	var allowed: Array[Control] = []
	if forced_absorption and not wave_button.disabled:
		allowed.append(wave_button)
	match lesson_id:
		Tutorial.ABSORPTION_LESSON:
			if absorption_mode:
				allowed.append(absorb_button)
		"promotion":
			allowed.append(field)
		"nudge":
			for nudge in nudge_buttons + reverse_buttons:
				if not nudge.disabled and nudge.is_visible_in_tree():
					allowed.append(nudge)
			if allowed.is_empty():
				anchors.nudge = reels_return
		"capacity":
			anchors.overflow_field = field
			if absorption_mode:
				allowed.append_array([absorb_button, field, wave_button])
		"relic":
			for socket in relic_shop_panel.relic_buttons:
				if not socket.disabled:
					allowed.append(socket)
		"core":
			for socket in core_panel.sockets:
				if not socket.disabled and socket.is_visible_in_tree():
					allowed.append(socket)
	if starter_button.is_visible_in_tree():
		allowed.append(starter_button)
	guide.show_lesson(lesson, anchors.get(lesson.get("target", "")), allowed)

func _can_teach_capacity() -> bool:
	for slot in run.army.size():
		for recipient in run.army.size():
			if run.absorb_value(slot, recipient) > 0:
				return true
	return false

func _has_tutorial_offer(upgrade: bool) -> bool:
	for index in run.shop.state.stock.size():
		if run.shop.can_buy(index) and (run.shop.level(run.shop.state.stock[index].id) > 0) == upgrade:
			return true
	return false

func _guide_action(id: String, anchor: Control, allowed: Array[Control] = [], readable: Array[Control] = []) -> void:
	if not _tutorial_enabled() or tutorial.is_done(id):
		return
	for lesson: Dictionary in Tutorial.LESSONS:
		if lesson.id == id:
			guide.show_lesson(lesson, anchor, allowed, readable)
			return

func _absorption_pair() -> Vector2i:
	var closest := INF
	var pair := Vector2i(-1, -1)
	for donor in run.army.size():
		if run.unit_key(donor).is_empty() or run.army[donor].locked:
			continue
		var from := Field.ground_point(run.deployment_position(donor))
		for recipient in run.army.size():
			if run.absorb_value(donor, recipient) <= 0:
				continue
			var distance := from.distance_to(Field.ground_point(run.deployment_position(recipient)))
			if distance >= 50 and distance < closest:
				closest = distance
				pair = Vector2i(donor, recipient)
	return pair

func _tutorial_event(action: String) -> void:
	if _tutorial_enabled():
		tutorial.event(action)
		_update_tutorial()

func _help() -> void:
	if _tutorial_enabled() and not help_button.disabled and not is_instance_valid(overlay):
		guide.help()

func _show_machine() -> void:
	if is_instance_valid(character_stats):
		character_stats.hide()
	selected = -1
	absorb_target = ""
	source_key = ""
	odds_panel.hide()
	hero_panel.hide()
	machine.show()
	if is_instance_valid(field):
		_show_harvest(run.finish_absorption_session())
		refresh()

func _show_odds() -> void:
	character_stats.hide()
	machine.hide()
	hero_panel.hide()
	odds_panel.show()
	_update_odds()
	_update_tutorial()

func _update_odds() -> void:
	var lines := PackedStringArray(["[b]Class symbols · per cell[/b]"])
	for index in Run.CATALOG.classes.size():
		var symbol: String = Run.CATALOG.classes[index]
		lines.append("[color=%s]%s[/color]  %s   %.2f%%" % [Grid.COLORS[symbol], Grid.ICONS[symbol], symbol, run.symbol_probability(index) * 100.0])
	lines.append("\n[b]Hero rarity · per winning line[/b]")
	var odds := run.rarity_probabilities()
	for index in odds.size():
		lines.append("%s   %.2f%% %s" % [Run.CONFIG.rarities[index], odds[index] * 100.0, "" if run.rarity_unlocked(index) else " · Locked"])
	var modifier := run.stat_profile().rarity_modifier()
	lines.append("\n[b]Probability modifiers[/b]\n%s" % ("None" if modifier == "start" else Run.CONFIG.upgrades[modifier].name))
	lines.append("\n[b]Machine effects[/b]\n%d Nudges available" % run.nudges_remaining())
	for id: String in run.cores.state.sockets:
		if not id.is_empty():
			lines.append("%s · %s" % [run.cores.definition(id).name, run.cores.status(id)])
	odds_text.text = "\n".join(lines)

func _call_starter() -> void:
	if not rolling and battle == null and not is_instance_valid(overlay) and run.call_starter():
		status("A starter Knight joined your formation.")
		_show_summons([{"class": "Knight", "rarity": "N", "basis_points": 10000}])
		refresh()

func _character_text(hero: Dictionary) -> String:
	return "\n".join([
		Display.unit_name(hero),
		"%s · Absorb LV %d" % [Display.RARITIES[hero.rarity][0], hero.level],
		"Stars %d  ·  %d inherited slots" % [hero.stars, Growth.unlocked_slots(hero.rarity)],
		"Health  %d / %d" % [ceili(hero.hp * hero.hp_ratio), hero.hp],
		"Attack  %d     Defense  %d" % [hero.attack, hero.defense],
		"Attack speed  %.2f attacks/s" % ((1.0 + run.bonus("army_speed")) / Battle.attack_period(hero)),
	])

func _toggle_character_stats() -> void:
	character_stats.visible = not character_stats.visible and not run.hero_at(selected).is_empty()

func _build_imprint_panel() -> void:
	character_stats = panel(stage_panel, 12, 54, 304, 345)
	character_stats.hide()
	detail = UI.label("", 18, UI.IVORY)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(character_stats, detail_scroll, 14, 10, 276, 325)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail)
	imprint_panel = panel(stage_panel, 0, 0, 600, 300)
	imprint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imprint_panel.hide()
	var layout := UI.stack(true, 7)
	UI.place(imprint_panel, layout, 0, 0, 1, 1, 18, 10, -18, -12)
	imprint_title = UI.label("Absorption Preview", 27, UI.GOLD, true)
	layout.add_child(imprint_title)
	imprint_scroll = ScrollContainer.new()
	imprint_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	imprint_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(imprint_scroll)
	imprint_content = UI.stack(true, 6)
	var content := imprint_content
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imprint_scroll.add_child(content)
	content.minimum_size_changed.connect(_fit_absorption_preview.call_deferred)
	imprint_source = _imprint_preview_label(content, UI.IVORY)
	imprint_levels = _imprint_preview_label(content, UI.GOLD)
	imprint_research = _imprint_preview_label(content, UI.MUTED)
	var native := UI.stack(false, 14)
	content.add_child(native)
	imprint_icon = Art.image(null)
	imprint_icon.custom_minimum_size = Vector2(50, 50)
	native.add_child(imprint_icon)
	imprint_effect = _imprint_preview_label(native, UI.IVORY)
	var transfers := GridContainer.new()
	transfers.columns = 2
	transfers.add_theme_constant_override("h_separation", 10)
	transfers.add_theme_constant_override("v_separation", 8)
	content.add_child(transfers)
	for slot in 5:
		var transfer := _imprint_preview_button(transfers, "", _apply_imprint.bind(slot), "magic")
		transfer.hide()
		imprint_transfer_buttons.append(transfer)
	imprint_footer = UI.stack(false, 12)
	var buttons := imprint_footer
	layout.add_child(buttons)
	imprint_convert = _imprint_preview_button(buttons, "", _convert_to_absorb, "gold")
	imprint_cancel = _imprint_preview_button(buttons, "Cancel", _cancel_preview, "secondary")

func _imprint_preview_label(parent: Control, color: Color) -> Label:
	var label := UI.label("", 18, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _imprint_preview_button(parent: Control, text: String, action: Callable, style: String) -> Button:
	var control := UI.button(text, style)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.y = 42
	control.add_theme_font_size_override("font_size", 18)
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.pressed.connect(action)
	parent.add_child(control)
	return control

func _refresh_character_panel(preparing: bool) -> void:
	var donor := source_key if not absorb_target.is_empty() else preview_source
	var recipient := absorb_target if not absorb_target.is_empty() else preview_target
	var review := run.preview_absorption(recipient, donor) if not recipient.is_empty() else {}
	var slot := run.slot_for(recipient) if not review.is_empty() else selected
	var hero := run.hero_at(slot)
	imprint_panel.visible = not review.is_empty()
	if review.is_empty():
		imprint_layout_pair.clear()
	progression_notice.visible = not growth_dialog and not imprint_panel.visible and not progression_notice.body.text.is_empty()
	var overflow := run.overflow()
	capacity_notice.visible = battle == null and overflow > 0 and not imprint_panel.visible
	hud.size.y = 31 if capacity_notice.visible else 56
	if capacity_notice.visible:
		overflow_label.text = "!  %d %s over capacity" % [overflow, "slot" if overflow == 1 else "slots"]
	hero_panel.visible = not hero.is_empty()
	if hero.is_empty():
		character_stats.hide()
		machine.visible = not odds_panel.visible
		return
	machine.hide()
	odds_panel.hide()
	var pending := not absorb_target.is_empty()
	lock_button.disabled = not preparing or pending
	lock_button.tooltip_text = "Unlock character" if hero.locked else "Protect character"
	lock_button.modulate = UI.GOLD if hero.locked else Color.WHITE
	var can_promote := not run.promotion_options(slot).is_empty()
	var can_awaken := not run.awakening_options(slot).is_empty()
	inspection_absorb_button.disabled = not preparing or can_promote or can_awaken or pending
	inspection_absorb_button.text = "Stop" if absorption_mode else "Absorb"
	return_button.disabled = pending
	character_name.text = Display.unit_name(hero)
	character_name.tooltip_text = Display.unit_name(hero)
	character_rarity.text = "%s  %s" % [Display.rarity_label(hero.rarity), "★".repeat(hero.stars)]
	if hero["class"] == Run.Jester.CLASS:
		character_rarity.text += " · 2 slots"
	character_rarity.modulate = Color(Display.RARITIES[hero.rarity][1])
	character_level_text.text = "Absorb LV %d%s" % [hero.level, " · Evolution ready" if can_promote else (" · Awakening ready" if can_awaken else "")]
	var native_text := run.imprint_text(hero.native_imprint, hero.native_rank)
	character_stats.size.y = 460 if hero["class"] == Run.Jester.CLASS else 345
	detail_scroll.size.y = character_stats.size.y - 20
	detail.text = _character_text(hero) + "\n\nNative · " + native_text
	character_native_text.text = "Native · " + Growth.DATA.imprints[hero.native_imprint].name
	character_native_text.tooltip_text = native_text
	if hero["class"] == Run.Jester.CLASS:
		var passive := "Rune Card · 100% ATK magic\nTrickster’s Luck · Every 4th attack weakens enemy damage by 15% for 3s"
		var special := Run.Jester.description(hero.subclass)
		detail.text = _character_text(hero) + "\n\n" + passive + "\n\n" + special
		character_native_text.text = "Rune Card · Trickster’s Luck"
		character_native_text.tooltip_text = passive + "\n\n" + special + "\n\nInheritable · " + native_text
		if slot not in run.combat_slots():
			character_name.tooltip_text += " · Reserve duplicate"
	if hero.faction_formation > 0.0:
		detail.text += "\n\n%s formation · +5%% HP and Attack" % hero.faction
	for ability: Dictionary in hero.awakenings:
		detail.text += "\n%s · %s" % [ability.name, Run.Awakening.description(ability)]
	var tier: int = hero.awakenings.size()
	if tier < Run.Awakening.DATA.thresholds.size():
		var requirement := ""
		if run.bonus("awakening_access") == 0.0:
			requirement = " · Ascendant Mastery research"
		elif hero.visual_stage < 2:
			requirement = " · Final evolution"
		detail.text += "\n\nNext Awakening · Absorb LV %d%s" % [Run.Awakening.DATA.thresholds[tier], requirement]
	if imprint_panel.visible:
		character_stats.hide()
		_refresh_source_imprints(run.hero_at(run.slot_for(donor)), review, pending)
	for index in inspection_cards.size():
		_refresh_imprint_card(index, hero)

func _refresh_source_imprints(donor: Dictionary, review: Dictionary, pending: bool) -> void:
	var offered: String = review.offered
	var options: Array = review.skill_options
	imprint_source.text = "%s will be consumed." % Display.unit_name(donor)
	var transfer := "Transfer unavailable" if options.is_empty() else "Transfer  +%d LV → LV %d" % [review.gain, review.level]
	imprint_levels.text = "%s     ·     Conversion  +%d LV → LV %d" % [transfer, review.conversion_gain, review.conversion_level]
	imprint_research.visible = review.research_flat > 0 or review.conversion_rate > 0
	imprint_research.text = "Research  +%d LV per absorption · +%d LV on conversion · %.2f LV carried forward" % [
		review.research_flat, review.conversion_bonus, float(review.conversion_carry) / 100.0]
	var rank: int = options[0].rank if not options.is_empty() else 1
	imprint_icon.texture = TacticalArt.imprint_icon(offered, UNIT_SKILL_ICONS.get(offered, "guardian_shield"))
	imprint_effect.text = "Native imprint · " + run.imprint_text(offered, rank)
	var recipient := run.hero_at(run.slot_for(absorb_target if pending else preview_target))
	for slot in imprint_transfer_buttons.size():
		var button := imprint_transfer_buttons[slot]
		var option := _imprint_action(slot, recipient, review)
		button.visible = not option.is_empty()
		button.disabled = not pending
		if button.visible:
			var label := "Inherit imprint"
			if option.upgrade:
				label = "Upgrade to %s" % Growth.rank_name(option.rank)
			elif option.replace >= 0:
				label = "Replace " + Growth.DATA.imprints[recipient.imprints[slot]].name
			button.text = label
			button.tooltip_text = label + " · " + run.imprint_text(offered, option.rank)
	imprint_scroll.mouse_filter = Control.MOUSE_FILTER_STOP if pending else Control.MOUSE_FILTER_IGNORE
	imprint_convert.text = "Convert · +%d LV" % review.conversion_gain
	var action_font := imprint_convert.get_theme_font("font")
	var action_label_width := action_font.get_string_size(imprint_convert.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, imprint_convert.get_theme_font_size("font_size")).x
	var action_insets := imprint_convert.get_theme_stylebox("normal").get_minimum_size().x
	imprint_convert.custom_minimum_size.x = ceilf(action_label_width + action_insets + 4.0)
	imprint_convert.disabled = not pending
	imprint_cancel.disabled = not pending
	_fit_absorption_preview.call_deferred()

func _absorption_bounds(control: Control, local_rect: Rect2) -> Rect2:
	return stage_panel.get_global_transform_with_canvas().affine_inverse() * (
		control.get_global_transform_with_canvas() * local_rect)

func _fit_absorption_preview() -> bool:
	if not imprint_panel.visible or not stage_panel.is_visible_in_tree():
		return false
	var pending := not absorb_target.is_empty()
	var pair := PackedStringArray([source_key, absorb_target] if pending else [preview_source, preview_target])
	var donor := run.slot_for(pair[0])
	var recipient := run.slot_for(pair[1])
	if donor < 0 or recipient < 0:
		return false
	var viewport := stage_panel.get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var area := _absorption_bounds(field, Rect2(Vector2.ZERO, field.size)).intersection(viewport).grow(-14.0)
	var protected: Array[Rect2] = []
	var other_heroes: Array[Rect2] = []
	for slot in run.army.size():
		if run.unit_key(slot).is_empty():
			continue
		var bounds := field.hero_guide_bounds(slot).grow(14.0)
		if slot == donor and field.absorption_drop_slot == donor:
			bounds.position += Field.ground_point(field.absorption_drop_position) - field._hero_anchor(slot)
		var projected := _absorption_bounds(field, bounds)
		if slot == donor or slot == recipient:
			protected.append(projected)
		else:
			other_heroes.append(projected)
	var preferred := (protected[0].get_center() + protected[1].get_center()) * 0.5
	for control: Control in [absorb_banner, absorb_button, absorb_caption.get_parent(), wave_indicator.get_parent(),
			boss_panel, summon_panel, core_panel.banner, wave_announcement]:
		if is_instance_valid(control) and control.is_visible_in_tree():
			protected.append(_absorption_bounds(control, Rect2(Vector2.ZERO, control.size)).grow(8.0))
	if pending == imprint_layout_pending and pair == imprint_layout_pair and area == imprint_layout_area and area.encloses(
			Rect2(imprint_panel.position, imprint_panel.size)) and not protected.any(
			func(rect: Rect2): return rect.intersects(Rect2(imprint_panel.position, imprint_panel.size))):
		return true
	var chrome := 40.0 + imprint_title.get_combined_minimum_size().y + imprint_footer.get_combined_minimum_size().y
	var needed := maxf(300.0, ceilf(imprint_content.get_combined_minimum_size().y + chrome))
	var full := Vector2(600.0, minf(needed, 420.0))
	var compact := Vector2(maxf(360.0, imprint_footer.get_combined_minimum_size().x + 36.0), maxf(180.0, chrome + 72.0))
	var bounds := _find_absorption_position(area, full, protected, other_heroes, preferred)
	if not bounds.has_area():
		bounds = _find_absorption_position(area, compact, protected, other_heroes, preferred)
	if not bounds.has_area():
		imprint_panel.hide()
		if pending:
			_refuse_absorption_layout.call_deferred(pair)
		return false
	imprint_panel.position = bounds.position
	imprint_panel.size = bounds.size
	imprint_layout_pair = pair
	imprint_layout_area = area
	imprint_layout_pending = pending
	return true

static func _find_absorption_position(area: Rect2, extent: Vector2, protected: Array[Rect2],
		other_heroes: Array[Rect2], preferred: Vector2) -> Rect2:
	if not area.has_area() or extent.x > area.size.x or extent.y > area.size.y:
		return Rect2()
	var limit := area.end - extent
	var center := (preferred - extent * 0.5).clamp(area.position, limit)
	var xs: Array[float] = [area.position.x, limit.x, center.x]
	var ys: Array[float] = [area.position.y, limit.y, center.y]
	for obstacle in protected + other_heroes:
		xs.append(clampf(obstacle.position.x - extent.x, area.position.x, limit.x))
		xs.append(clampf(obstacle.end.x, area.position.x, limit.x))
		ys.append(clampf(obstacle.position.y - extent.y, area.position.y, limit.y))
		ys.append(clampf(obstacle.end.y, area.position.y, limit.y))
	var best := Rect2()
	var best_score := INF
	for x in xs:
		for y in ys:
			var candidate := Rect2(Vector2(x, y), extent)
			if protected.any(func(rect: Rect2): return rect.intersects(candidate)):
				continue
			var score := candidate.get_center().distance_to(preferred)
			for rect in other_heroes:
				score += candidate.intersection(rect).get_area()
			if score < best_score:
				best_score = score
				best = candidate
	return best

func _refuse_absorption_layout(pair: PackedStringArray) -> void:
	if pair != PackedStringArray([source_key, absorb_target]):
		return
	_cancel_preview()
	status("No clear space for the absorption preview. Move the characters apart and try again.")

func _refresh_imprint_card(index: int, hero: Dictionary) -> void:
	var row := inspection_cards[index]
	var slot := index
	var id: String = hero.imprints[slot] if slot < hero.imprints.size() else ""
	var slots := Growth.unlocked_slots(hero.rarity)
	var locked := id.is_empty() and slot >= slots
	if id.is_empty():
		row.icon.texture = Premium.art("lock") if locked else Art.premium_reward_icon("promotion")
		row.title.text = "Locked Imprint" if locked else "Empty Imprint"
		row.effect.text = "Requires higher rarity" if locked else "Ready to inherit a skill"
	else:
		var rank: int = hero.unit_skills[id]
		row.icon.texture = TacticalArt.imprint_icon(id, UNIT_SKILL_ICONS.get(id, "guardian_shield"))
		row.title.text = "%s %s" % [Growth.DATA.imprints[id].name, Growth.rank_name(rank)]
		var skill := run.imprint_effect(id, rank)
		row.effect.text = Growth.effect_text(skill)
	row.card.tooltip_text = row.effect.text if id.is_empty() else run.imprint_text(id, hero.unit_skills[id])
	row.card.modulate = Color("#bdaec7") if locked else Color.WHITE

func _imprint_action(index: int, hero: Dictionary, review: Dictionary) -> Dictionary:
	var slot := index
	for option: Dictionary in review.get("skill_options", []):
		if option.upgrade:
			if slot < hero.imprints.size() and hero.imprints[slot] == option.id:
				return option
		elif slot == option.replace or (option.replace == -1 and slot == hero.imprints.size()):
			return option
	return {}

func _apply_imprint(index: int) -> void:
	var review := run.preview_absorption(absorb_target, source_key)
	var option := _imprint_action(index, run.hero_at(run.slot_for(absorb_target)), review)
	if not option.is_empty():
		_commit_absorption(absorb_target, source_key, option.id, option.replace, review.gain)

func _convert_to_absorb() -> void:
	var review := run.preview_absorption(absorb_target, source_key)
	if not review.is_empty():
		_commit_absorption(absorb_target, source_key, "", -1, review.conversion_gain)

func _hover_absorption(donor: String, recipient: String) -> void:
	if not absorption_mode or not absorb_target.is_empty():
		return
	preview_source = donor
	preview_target = recipient
	_refresh_character_panel(true)

func _pick_battlefield(slot: int) -> void:
	if guide.visible and guide.current.get("id", "") in ["formation", Tutorial.ABSORPTION_LESSON]:
		return
	_pick(slot)

func _pick(slot: int) -> void:
	character_stats.hide()
	if not run.active or battle != null or rolling or not run.pending.is_empty() or is_instance_valid(overlay):
		return
	_show_summons([])
	selected = slot if not run.hero_at(slot).is_empty() else -1
	if selected >= 0:
		_tutorial_event("select_hero")
	refresh()

func _mount_watchtower(key: String) -> void:
	if not absorb_target.is_empty() or is_instance_valid(overlay):
		return
	if run.mount_watchtower(key):
		status("Archer deployed in the Wooden Watchtower.")
		_tutorial_event(Tutorial.WATCHTOWER_LESSON)
		_tutorial_event("arrange")
		refresh()
	else:
		warn_action("Watchtower unavailable", "The platform holds one Archer. Drag its occupant to the ground to free it.")

func _deploy_hero(key: String, point: Vector2) -> void:
	if not absorb_target.is_empty() or is_instance_valid(overlay):
		return
	if guide.visible and guide.current.get("id", "") in ["select_hero", "promotion"]:
		return
	if run.deploy(key, point):
		_show_summons([])
		status("Deployment saved.")
		_tutorial_event("arrange")
		refresh()
	else:
		status("Deployment must stay on friendly ground." if not run.save_failed else "Deployment could not be saved.")

func _drop_absorption(donor: String, target: String, destination := Vector2.INF) -> void:
	if not absorption_mode or is_instance_valid(overlay):
		return
	if guide.visible and guide.absorption_pair.x >= 0:
		if run.slot_for(donor) != guide.absorption_pair.x or run.slot_for(target) != guide.absorption_pair.y:
			return
	var reason := run.absorption_block_reason(run.slot_for(donor), run.slot_for(target))
	if not reason.is_empty():
		warn_action("Absorption unavailable", reason)
		return
	action_notice.hide()
	absorb_target = target
	source_key = donor
	if destination.is_finite():
		field.absorption_drop_slot = run.slot_for(donor)
		field.absorption_drop_position = destination
	_show_absorb_preview(donor)

func _choose_absorption() -> void:
	if absorb_button.disabled or is_instance_valid(overlay):
		return
	if forced_absorption:
		manual_absorption = false
		refresh()
		return
	if absorption_mode:
		_stop_absorption()
		return
	manual_absorption = true
	absorption_mode = true
	field.cancel_pointer()
	_show_summons([])
	status("Drag an unlocked source onto its recipient.")
	refresh()

func _show_harvest(summons: Array) -> void:
	if not summons.is_empty():
		_show_summons(summons)
		core_panel.notify(run.cores.notices)

func _stop_absorption() -> void:
	preview_source = ""
	preview_target = ""
	manual_absorption = false
	absorption_mode = false
	tutorial_absorption_levels = 0
	field.cancel_pointer()
	if growth_dialog:
		_close()
	growth_dialog = false
	absorb_target = ""
	source_key = ""
	_show_harvest(run.finish_absorption_session())
	status("Drag characters to deploy them.")
	refresh()
	if not absorb_button.disabled:
		absorb_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if progress_reset_pending or loading_transition or (is_instance_valid(admin_panel) and admin_panel.blocks_combat()):
		return
	if event.is_action_pressed("ui_cancel"):
		if growth_dialog:
			get_viewport().set_input_as_handled()
		elif quit_dialog:
			_close()
			get_viewport().set_input_as_handled()
		elif relic_shop_panel.shop_open:
			if relic_shop_panel.recycling:
				relic_shop_panel.show_shop()
			else:
				_close()
			get_viewport().set_input_as_handled()
		elif not absorb_target.is_empty():
			_cancel_preview()
			get_viewport().set_input_as_handled()
		elif absorption_mode:
			_stop_absorption()
			get_viewport().set_input_as_handled()
		elif field.pointer != -2:
			field.cancel_pointer()
			get_viewport().set_input_as_handled()

func _cover_keyboard_focus() -> void:
	field.cancel_pointer()
	relic_shop_panel.hide_tooltip()
	for item: Control in ui.find_children("*", "Control", true, false):
		if item.focus_mode == Control.FOCUS_ALL and (guide == null or not guide.is_ancestor_of(item)):
			covered_focus.append(item)
			item.focus_mode = Control.FOCUS_NONE

func _growth_card(title: String, subtitle: String, height: float) -> Panel:
	var card := _centered_dialog(Vector2(795, height))
	card.name = "EvolutionChoice"
	growth_dialog = true
	progression_notice.hide()
	field.interactive = false
	field.cancel_pointer()
	_update_tutorial()
	place(card, UI.label(title, 40, UI.GOLD, true), 25, 14, 740, 62)
	place(card, UI.label(subtitle, 22, UI.MUTED), 25, 76, 740, 48)
	return card

func _show_absorb_preview(key: String) -> void:
	var review := run.preview_absorption(absorb_target, key)
	if review.is_empty():
		_cancel_preview()
		return
	selected = run.slot_for(absorb_target)
	source_key = key
	imprint_scroll.scroll_vertical = 0
	preview_source = ""
	preview_target = ""
	if _tutorial_enabled() and not review.skill_options.is_empty() and not tutorial.is_done("imprint"):
		tutorial.observe({"imprint": true})
	refresh()
	if not _fit_absorption_preview():
		return
	imprint_cancel.grab_focus()
	var actions: Array[Control] = [imprint_cancel, absorb_button, imprint_scroll]
	actions.append_array(imprint_transfer_buttons)
	var lesson := "capacity" if forced_absorption and not tutorial.is_done("capacity") else Tutorial.ABSORPTION_LESSON
	var readable: Array[Control] = [hero_panel, imprint_panel, absorb_banner]
	guide.absorption_pair = Vector2i(-1, -1)
	_guide_action(lesson, imprint_convert, actions, readable)
	if guide.visible and guide.current.get("id", "") == lesson:
		guide.title.text = "Choose an absorption action"
		guide.body.text = "Transfer the native imprint, or convert it for more Absorb LV."

func _cancel_preview() -> void:
	source_key = ""
	absorb_target = ""
	preview_source = ""
	preview_target = ""
	status("Drag an unlocked source onto its recipient.")
	refresh()

func _commit_absorption(target: String, donor: String, imprint: String, replace: int, gain: int) -> void:
	if target != absorb_target or donor != source_key:
		return
	var had_overflow := run.overflow() > 0
	var preview := run.preview_absorption(target, donor)
	var gain_key := "conversion_gain" if imprint.is_empty() else "gain"
	if preview.get(gain_key, -1) != gain or not run.confirm_absorption(target, donor, imprint, replace):
		warn_action("Absorption unavailable", "Check the characters and try again.")
		if not growth_dialog:
			absorb_target = ""
			source_key = ""
			refresh()
		return
	_close()
	source_key = ""
	selected = run.slot_for(target)
	absorb_target = ""
	Audio.instance.sfx("progression/absorb")
	field.celebrate(selected, UI.PURPLE)
	if _tutorial_enabled() and not tutorial.is_done(Tutorial.ABSORPTION_LESSON):
		tutorial_absorption_levels = gain
		_tutorial_event("absorb_drag_v2")
	if not imprint.is_empty():
		_tutorial_event("imprint")
	if had_overflow and run.overflow() == 0:
		_tutorial_event("clear_overflow")
	core_panel.notify(run.cores.notices)
	_show_harvest(run.last_harvest)
	status("Source absorbed. +%d Absorb LV." % gain)
	refresh()

func _show_promotion() -> void:
	if growth_dialog:
		return
	var options := run.promotion_options(selected)
	if options.is_empty():
		return
	var key := run.unit_key(selected)
	var tier: int = run.army[selected].promotions.size()
	var choices: Array[Control] = []
	var hero := run.hero_at(selected)
	var card := _growth_card("Choose a promotion" if tier == 0 else "Final evolution", "%s · %s · Absorb LV %d decision" % [
		Display.unit_name(hero), Display.rarity_label(hero.rarity), run.promotion_threshold(selected)], 592)
	if tier == 0 and _tutorial_enabled() and not tutorial.is_done("promotion"):
		place(card, UI.label("Compare each path’s role and combat effect before choosing.", 17, UI.GOLD), 25, 121, 740, 24)
	for index in options.size():
		var option: Dictionary = options[index]
		var column := panel(card, (216 if options.size() == 1 else 25 + 382 * index), 146, 363, 403)
		var artwork := Sprites.evolution_texture({"class": hero["class"], "subclass": option.name, "visual_stage": tier + 1})
		var portrait := Art.image(artwork if artwork != null else Art.premium_reward_icon("promotion"))
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		place(column, portrait, 115, 12, 132, 123)
		var title := UI.label(option.name, 25, UI.GOLD, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place(column, title, 12, 134, 339, 36)
		place(column, UI.label(option.role, 20, UI.MUTED), 16, 172, 331, 34)
		var is_jester: bool = hero["class"] == Run.Jester.CLASS
		if not is_jester:
			place(column, UI.label("Passive   +%d%% %s" % [
				roundi(float(option.bonus) * 100), Growth.STAT_NAMES[option.stat]], 21), 16, 208, 331, 35)
		var effect := UI.label(Run.Jester.description(option.name) if is_jester else Growth.effect_text(option), 21)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		place(column, effect, 16, 206 if is_jester else 242, 331, 126 if is_jester else 86)
		var branch: int = index if tier == 0 else run.army[selected].promotions[0]
		choices.append(button(column, "Choose " + option.name, _commit_promotion.bind(key, tier, branch), 16, 333, 331, "gold"))
	for choice in choices:
		choice.focus_neighbor_left = choice.get_path_to(choices.back() if choice == choices.front() else choices.front())
		choice.focus_neighbor_right = choice.focus_neighbor_left
		choice.focus_next = choice.focus_neighbor_left
		choice.focus_previous = choice.focus_neighbor_left
	choices[0].grab_focus()
	var readable: Array[Control] = [card]
	_guide_action("promotion", choices[0], choices, readable)

func _show_awakening() -> void:
	var key := run.unit_key(selected)
	var hero := run.hero_at(selected)
	var tier: int = hero.awakenings.size()
	var card := _growth_card("Awakening " + ["I", "II", "III"][tier],
		"%s · Choose one ability" % Display.unit_name(hero), 410)
	card.name = "AwakeningChoice"
	var options := run.awakening_options(selected)
	for index in options.size():
		var ability := options[index]
		var column := panel(card, 25 + index * 250, 135, 235, 243)
		place(column, UI.label(ability.name, 23, UI.GOLD, true), 12, 10, 211, 35)
		var effect := UI.label(Run.Awakening.description(ability), 19)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		place(column, effect, 12, 50, 211, 121)
		var choose := button(column, "Choose", _commit_awakening.bind(key, tier, index), 12, 182, 206, "gold")
		if index == 0:
			choose.grab_focus()

func _commit_awakening(key: String, tier: int, index: int) -> void:
	if not growth_dialog or not run.choose_awakening(key, tier, index):
		status("Awakening could not be saved.")
		return
	_close()
	selected = run.slot_for(key)
	Audio.instance.sfx("progression/evolve")
	field.celebrate(selected, UI.GOLD)
	refresh()

func _commit_promotion(key: String, tier: int, option: int) -> void:
	if not growth_dialog or not run.choose_promotion(key, tier, option):
		status("Promotion could not be saved.")
		return
	_close()
	selected = run.slot_for(key)
	status("Promoted to %s." % run.hero_at(selected).subclass)
	Audio.instance.sfx("progression/evolve")
	field.celebrate(selected, UI.GOLD)
	_tutorial_event("promotion")
	refresh()

func _lock() -> void:
	if selected >= 0 and not run.army[selected].is_empty():
		run.army[selected].locked = not run.army[selected].locked
		if not run.save():
			run.army[selected].locked = not run.army[selected].locked
			status("Formation lock could not be saved.")
		refresh()

func _can_open_core_ui() -> bool:
	return not rolling and battle == null and run.can_manage_cores() and not run.has_core_offer() and absorb_target.is_empty()

func _spin() -> void:
	await _play_spin([])

func spin_reels(final_grid: Array) -> void:
	if Run.valid_grid(final_grid):
		await _play_spin(final_grid)

func _play_spin(final_grid: Array) -> void:
	if (absorption_mode and not run.free_spin()) or rolling or battle != null or is_instance_valid(overlay) or not absorb_target.is_empty() or not run.can_spin():
		return
	_show_summons([])
	cascade_label.text = ""
	rolling = true
	selected = -1
	source_key = ""
	refresh()
	var outcome := run.spin_random() if final_grid.is_empty() else run.spin(final_grid)
	if outcome.is_empty():
		rolling = false
		warn_action("Spin unavailable", "The spin could not be saved. Gold and spin allowance were restored.")
		refresh()
		return
	run.preparation_locked = true
	_tutorial_event("spin")
	if run.wave > 1:
		_tutorial_event("reinforce")
	refresh()
	var initial_notices: Array = outcome.notices.filter(func(entry):
		return run.cores.definition(entry.id).get("trigger", "") in ["before_paid_spin", "after_initial_symbols_generated", "initial_board_transformed", "absorption_completed"])
	core_panel.notify(initial_notices)
	await _animate_reels(outcome.initial, 10, int(outcome.memory_cell))
	var displayed: Array = []
	for frame: Dictionary in outcome.frames:
		match frame.kind:
			"reroll":
				core_panel.notify([{"id": frame.id, "message": frame.message + " · No Gold charged."}])
				await _animate_reels(frame.board, 6, int(outcome.memory_cell))
			"protection":
				status("Summon protection created a match.")
				await _animate_reels(frame.board, 6, int(outcome.memory_cell))
			"resolve":
				_reel_audio(frame.lines, frame.summons)
				grid.show_symbols(frame.board, frame.lines, -1, int(outcome.memory_cell) if frame.refills == 0 else -1)
				displayed.append_array(frame.summons)
				core_panel.notify(frame.notices)
				_show_summons(displayed)
				if not frame.lines.is_empty():
					status("%d winning lines · %d heroes so far" % [frame.lines.size(), displayed.size()])
				spin_visual_stage.emit("resolve", frame)
				if outcome.refills > 0:
					await get_tree().create_timer(0.36).timeout
			"fall":
				cascade_label.text = "Cascade %d/%d" % [frame.refills, outcome.refills]
				if frame.refills == 1 and int(outcome.memory_cell) >= 0:
					grid.show_symbols(grid.symbols, grid.wins)
				var fading := grid.fade_symbols(frame.removed)
				spin_visual_stage.emit("remove", frame)
				await fading.finished
				var falling := grid.fall_symbols(frame.board, frame.origins)
				spin_visual_stage.emit("fall", frame)
				await falling.finished
	run.preparation_locked = false
	rolling = false
	_show_recruits(outcome, false)
	core_panel.notify(outcome.notices.filter(func(entry): return run.cores.definition(entry.id).get("trigger", "") == "spin_transaction_completed"))
	if run.has_core_offer():
		core_panel.show_offer()

func _animate_reels(final_grid: Array, frames: int, locked_cell := -1) -> void:
	for frame in frames:
		var motion_frame := frame + 10 - frames
		if motion_frame in [5, 7, 9]:
			Audio.instance.sfx("slot/reel_stop")
		elif motion_frame < 9:
			Audio.instance.sfx("slot/spin_tick")
		var animation := run.roll_symbols(animation_rng)
		var visual_grid := final_grid.duplicate()
		for cell in 9:
			if cell != locked_cell and frame < frames - 5 + (cell % 3) * 2:
				visual_grid[cell] = animation[cell]
		grid.show_symbols(visual_grid, [], frame + 10 - frames, locked_cell)
		await get_tree().create_timer(0.055).timeout

func _nudge_center(reel: int) -> float:
	return grid.position.x + grid.point(reel).x + grid.cell_size.x * 0.5

func _nudge(reel: int, reverse := false) -> void:
	if not rolling and battle == null and not is_instance_valid(overlay) and absorb_target.is_empty():
		cascade_label.text = ""
		var outcome := run.nudge(reel, reverse)
		if not outcome.is_empty():
			Audio.instance.sfx("slot/nudge")
			_reel_audio(outcome.lines, outcome.summons)
			grid.show_symbols(run.grid, outcome.lines, -1, int(run.cores.state.memory_cell))
			_tutorial_event("nudge")
			_show_recruits(outcome)
		else:
			warn_action("Nudge unavailable", "Check the current board and remaining Nudges.")

func _reel_audio(lines: Array, summons: Array) -> void:
	if lines.is_empty():
		return
	Audio.instance.sfx("slot/jackpot" if lines.size() == Run.LINES.size() else "slot/win")
	Audio.instance.sfx("slot/rare_reveal" if summons.any(func(entry): return entry.rarity != "N") else "slot/summon")

func _show_recruits(outcome: Dictionary, announce := true) -> void:
	if outcome.is_empty():
		return
	var count: int = outcome.winning_line_count
	var payout := "%d winning %s · %d summoned" % [count, "line" if count == 1 else "lines", outcome.recruited]
	if count == Run.LINES.size() and outcome.bonus_essence >= 4 or outcome.get("frames", []).any(func(frame): return frame.kind == "resolve" and frame.lines.size() == Run.LINES.size()):
		payout = "Jackpot · " + payout
	if outcome.bonus_essence > 0:
		payout += " · +%d Essence" % outcome.bonus_essence
	status(payout if count > 0 else "No eligible winning lines.")
	_show_summons(outcome.summons)
	refresh()
	if announce:
		core_panel.notify(outcome.get("notices", []))

func _show_summons(results: Array) -> void:
	for child in summon_rows.get_children():
		summon_rows.remove_child(child)
		child.queue_free()
	summon_panel.visible = not results.is_empty()
	if summon_panel.visible and Visuals.decorative():
		var featured := results.any(func(result): return result.rarity in ["SSR", "UR"])
		var glow := Color("#ffe1aa") if featured else Color("#dab9ff")
		summon_panel.modulate = glow
		create_tween().tween_property(summon_panel, "modulate", Color.WHITE, 0.38)
	for result: Dictionary in results:
		var row := HBoxContainer.new()
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(47, 54)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(badge)
		place(badge, Art.image(Sprites.portrait(result["class"])), 7, 6, 33, 42)
		place(badge, Art.image(Art.premium_rarity_frame(result.rarity)), 0, 0, 47, 54)
		var copy := VBoxContainer.new()
		copy.add_theme_constant_override("separation", 0)
		copy.add_child(UI.label(result["class"], 22, UI.IVORY, true))
		var rarity_text := Display.rarity_label(result.rarity)
		var original: String = result.get("original_rarity", result.rarity)
		if result.rarity == Run.Jester.RARITY:
			rarity_text += " · 2 slots · Three Jokers"
		elif result.get("guaranteed_ur", false):
			rarity_text += " · Jackpot guarantee"
		elif original != result.rarity:
			rarity_text = "%s → %s" % [Display.rarity_label(original), rarity_text]
		else:
			rarity_text += "   ·   Chance " + Display.chance(result.basis_points)
		copy.add_child(UI.label(rarity_text, 17, Color(Display.RARITIES[result.rarity][1])))
		row.add_child(copy)
		summon_rows.add_child(row)
	summon_title.text = "Summoned · %d" % results.size()
	summon_scroll.size.y = minf(278, results.size() * 61)
	summon_scroll.scroll_vertical = 0
	summon_panel.size.y = 74 + summon_scroll.size.y

func _start_battle() -> void:
	if battle != null:
		return
	if not run.active or run.army_count() == 0 or rolling or run.has_core_offer() or is_instance_valid(overlay) or not run.pending.is_empty() or not absorb_target.is_empty() or run.next_growth_choice() >= 0:
		return
	if not run.begin_battle():
		status("Resolve the save error before fighting.")
		return
	_show_summons([])
	selected = -1
	absorb_target = ""
	source_key = ""
	accumulator = 0
	run.preparation_locked = true
	field.update_environment()
	field.finish_environment_transition()
	Audio.instance.stop_combat()
	battle = _new_battle_model()
	battle.audio_enabled = Audio.instance.has_recordings
	match run.wave_kind():
		"Boss", "Final Boss":
			encounter_music = "battle"
		"Elite", "Judgment":
			encounter_music = "boss"
		_:
			encounter_music = ""
	sync_audio_music()
	Audio.instance.pause_combat(paused)
	field.battle = battle
	field.finish_animation_time = 0.0
	_announce_wave()
	_clear_wave_rewards()
	status("Battle paused. Tap Resume to begin." if paused else "Automatic battle in progress.")
	_tutorial_event("battle")
	refresh()

func _notification_label(text: String, font_size: int, tint: Color) -> Label:
	var label := UI.label(text, font_size, tint, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color("#08060d"))
	label.add_theme_constant_override("outline_size", 5)
	return label

func _clear_wave_announcement() -> void:
	if is_instance_valid(wave_announcement):
		wave_announcement.hide()
		wave_announcement.queue_free()
		wave_announcement = null

func _announce_wave() -> void:
	_clear_wave_announcement()
	core_panel.hide_banner()
	var kind := run.wave_kind()
	if kind not in ["Elite", "Boss", "Final Boss"] and not (kind == "Judgment" and not run.chapter_id.is_empty()):
		return
	var elite := kind == "Elite"
	var tint := Color("#ffd072") if elite else Color("#ff798b")
	var banner := panel(stage_panel, 500, 112, 640, 104)
	wave_announcement = banner
	banner.z_index = 4
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UI.surface(Color("#1e1423f5"), tint, 9)
	if Visuals.decorative():
		style.shadow_color = Color(tint, 0.6)
		style.shadow_size = 8
	banner.add_theme_stylebox_override("panel", style)
	var artwork := Art.premium_reward_icon("promotion")
	if not elite:
		if kind in ["Boss", "Final Boss"] and run.chapter_id in Campaign.CHAPTERS:
			artwork = Art.premium_boss_portrait(Campaign.DATA.chapters[run.chapter_id].boss)
		else:
			var motion := Battle.CombatAnimation
			artwork = motion.sample(motion.enemy_actor("judgment"), "idle", 0.0).get("texture")
	place(banner, Art.image(artwork), 18, 25, 55, 55)
	var title := _notification_label("ELITE WAVE  ·  %d" % run.wave if elite else "BOSS WAVE  ·  %d" % run.wave, 32, tint)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(banner, title, 80, 8 if not elite else 25, 480, 53)
	if not elite and (kind != "Judgment" or not run.chapter_id.is_empty()):
		var boss := _notification_label(run.boss_definition().name, 24, UI.IVORY)
		boss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place(banner, boss, 80, 59, 480, 34)
	var tween := banner.create_tween()
	tween.tween_interval(1.65)
	tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	tween.tween_callback(banner.queue_free)

func _can_quit() -> bool:
	return run.active and not rolling and run.pending.is_empty() and (battle == null or not battle.finished)

func _prompt_quit() -> void:
	if not _can_quit() or is_instance_valid(overlay):
		return
	var card := _centered_dialog(Vector2(600, 300))
	quit_dialog = true
	place(card, UI.label("Quit Campaign?", 38, UI.GOLD, true), 32, 21, 536, 52)
	var warning := UI.label("This permanently abandons the current campaign. You keep your earned Rune Crystals and permanent progression.", 22, UI.IVORY)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(card, warning, 32, 84, 536, 82)
	var feedback := UI.label("", 18, Color("#ffadb6"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(card, feedback, 32, 168, 536, 44)
	button(card, "Cancel", _close, 32, 218, 248).grab_focus()
	button(card, "Confirm Quit", _confirm_quit.bind(feedback), 320, 218, 248, "gold")

func _confirm_quit(feedback: Label) -> void:
	if not quit_dialog or not _can_quit():
		return
	if not run.abandon_campaign():
		feedback.text = "The checkpoint could not be cleared. You can retry or cancel."
		return
	battle = null
	field.battle = null
	manual_absorption = false
	absorption_mode = false
	absorb_target = ""
	source_key = ""
	paused = false
	relic_finish_time = 0.0
	_main_menu("Campaign abandoned. Earned Rune Crystals were kept.")

func _pause() -> void:
	if battle != null and battle.finished:
		if relic_finish_time <= 0.0:
			_settle()
	elif not run.pending.is_empty():
		if run.settle_pending():
			status("Recovered the completed battle.")
			refresh()
			if not run.active:
				_results()
		else:
			status(profile.notice)
	elif run.active:
		paused = not paused
		Audio.instance.pause_combat(paused)
		if battle != null:
			status("Battle paused." if paused else "Automatic battle in progress.")
		_refresh_battle_controls()

func _refresh_battle_controls() -> void:
	pause_button.disabled = (absorption_mode and battle == null) or (not run.active and run.pending.is_empty())
	speed_button.disabled = absorption_mode and battle == null
	quit_button.disabled = not _can_quit()
	pause_button.text = "Retry Save" if not run.pending.is_empty() else ("Resume" if paused else "Pause")
	pause_button.modulate = UI.GOLD if paused else Color.WHITE
	pause_button.icon = Premium.art("play" if paused else "pause")
	pause_button.tooltip_text = "The next battle starts paused" if paused and battle == null else pause_button.text
	if not _speed_allowed(speed):
		speed = 2 if _speed_allowed(2) else 1
	speed_button.text = "Speed ×%d" % speed
	speed_button.tooltip_text = "Battle speed · tap to change"

func _speed_allowed(multiplier: int) -> bool:
	return run.speed_allowed(multiplier)

func _speed() -> void:
	if speed_button.disabled or is_instance_valid(overlay):
		return
	if not _speed_allowed(2):
		var card := _confirmation("Unlock Speed ×2", "Speed ×2 unlocks for free after clearing Stage 5.", Vector2(560, 223))
		button(card, "Cancel", _close, 32, 152, 128).grab_focus()
	elif speed == 1:
		_set_speed(2)
	elif speed == 3:
		_set_speed(1)
	elif _speed_allowed(3):
		_set_speed(3)
	else:
		_open_speed_unlock()

func _set_speed(multiplier: int) -> bool:
	if not _speed_allowed(multiplier):
		return false
	speed = multiplier
	if multiplier != 3 or profile.speed_three_unlocked:
		Visuals.battle_speed = speed
		if Visuals.save() != OK:
			status("Battle speed preference could not be saved.")
	_refresh_battle_controls()
	if speed == 2:
		_tutorial_event(Tutorial.SPEED_LESSON)
	return true

func _open_speed_unlock() -> void:
	var card := _confirmation("Premium Speed ×3", "Speed ×3 requires a permanent Premium unlock.", Vector2(560, 223))
	button(card, "Cancel", _close, 32, 152, 128).grab_focus()
	button(card, "Use ×1", func(): _set_speed(1); _close(), 172, 152, 128)

func _combat_delta(delta: float) -> float:
	return minf(delta, 0.25) * (speed if _speed_allowed(speed) else 1) * (2.0 / 3.0)

var combat_hud_elapsed := 0.0

func _process(delta: float) -> void:
	if progress_reset_pending or quit_dialog or (is_instance_valid(admin_panel) and admin_panel.blocks_combat()):
		return
	if not is_instance_valid(overlay):
		field.animate(delta)
	if battle == null or paused:
		return
	if battle.finished:
		if relic_finish_time > 0.0:
			var visual_delta := _combat_delta(delta)
			relic_finish_time -= visual_delta
			field.finish_animation_time += visual_delta
			_play_battle_audio(field.finish_animation_time)
			for event: Dictionary in battle.relics.events:
				event.age += visual_delta
			for event: Dictionary in battle.effects:
				event.age += visual_delta
			field.queue_redraw()
			if relic_finish_time <= 0.0:
				_finish_battle()
		return
	accumulator += _combat_delta(delta)
	while accumulator >= 1.0 / 60.0 and not battle.finished:
		accumulator -= 1.0 / 60.0
		battle.advance(1.0 / 60.0)
	_play_battle_audio()
	field.queue_redraw()
	combat_hud_elapsed += delta
	if combat_hud_elapsed >= 0.1 or battle.finished:
		combat_hud_elapsed = 0.0
		if boss_panel.visible:
			_refresh_boss_panel()
		relic_shop_panel.update_relic_activity()
	if battle.finished:
		_settle()

func _play_battle_audio(tail := 0.0) -> void:
	for index in range(battle.audio_events.size() - 1, -1, -1):
		var event: Dictionary = battle.audio_events[index]
		if event.due <= battle.elapsed + tail:
			Audio.instance.sfx(event.cue, true)
			battle.audio_events.remove_at(index)

func sync_audio_music() -> void:
	if battle != null and not encounter_music.is_empty():
		Audio.instance.music(encounter_music)
	elif not battlefield_enabled:
		Audio.instance.music("main_menu")
	elif run.result in ["Victory", "Defeat"]:
		Audio.instance.music(run.result.to_lower())
	else:
		Audio.instance.music(run.chapter_id if not run.chapter_id.is_empty() else "whispering_forest")

func _settle() -> void:
	if battle == null or not battle.finished or battle.settlement_committed:
		return
	var gold_before := run.gold
	var essence_before := int(run.shop.state.essence)
	var crystals_before := profile.crystals
	if not run.complete_battle(battle.victory, battle.survivors(), battle.kills, battle.essence_kills, battle.attempt_id):
		Audio.instance.sfx("ui/error")
		status((profile.notice if not profile.notice.is_empty() else "Active checkpoint could not be saved.") + " Press Retry Save.")
		pause_button.text = "Retry Save"
		quit_button.disabled = true
		return
	battle.settlement_committed = true
	_show_wave_rewards(run.gold - gold_before if battle.victory else 0,
		int(run.shop.state.essence) - essence_before, profile.crystals - crystals_before)
	if battle.victory:
		Audio.instance.sfx("progression/reward")
		if run.gold > gold_before:
			Audio.instance.sfx("slot/coins")
	battle.tactical.meteor_target = null
	if not battle.relics.events.is_empty():
		battle.relics.meteor_warning = false
		relic_finish_time = float(Battle.Relics.DATA.visuals.duration)
	for unit: Dictionary in battle.units:
		if unit.friendly and unit.hp > 0.0:
			relic_finish_time = maxf(relic_finish_time, unit.get("visual_heal_at", -INF) + TacticalArt.duration("healing_circle") - battle.elapsed)
			relic_finish_time = maxf(relic_finish_time, unit.get("visual_revive_at", -INF) + TacticalArt.duration("phoenix_revival") - battle.elapsed)
		var death_age: float = battle.elapsed - unit.get("visual_death_at", -INF)
		var death_tail := 0.0 if unit.friendly else Battle.CombatAnimation.DEATH_TIME
		if unit.hp <= 0 and death_age < death_tail and unit.has("definition") and unit.get("art_id", "") in Battle.CombatAnimation.ENEMY_DEATH_TAIL:
			relic_finish_time = maxf(relic_finish_time, death_tail - death_age)
	if not battle.skill_events.is_empty():
		var skill_age: float = battle.elapsed - battle.skill_events.back().time
		relic_finish_time = maxf(relic_finish_time, 0.45 - skill_age)
	relic_finish_time = maxf(relic_finish_time, battle.numbers.time_remaining(battle.elapsed))
	for effect: Dictionary in battle.effects:
		relic_finish_time = maxf(relic_finish_time, Battle.special_effect_end(effect) - effect.age)
	for event: Dictionary in battle.skill_events:
		if field.SKILL_VFX.has(event.effect) and not event.get("nature_arrow", false):
			relic_finish_time = maxf(relic_finish_time, event.time + Battle.SPECIAL_VFX_TIME - battle.elapsed)
	relic_finish_time = maxf(relic_finish_time, battle.advanced_fx.tail(battle.elapsed))
	if relic_finish_time > 0.0:
		pause_button.disabled = true
		quit_button.disabled = true
		return
	_finish_battle()

func _finish_battle() -> void:
	if battle == null or not battle.settlement_committed:
		return
	for event: Dictionary in battle.audio_events:
		Audio.instance.finish_combat(event.cue, (event.due - battle.elapsed - field.finish_animation_time) / _combat_delta(1.0 / 60.0) / 60.0)
	var won := battle.victory
	battle = null
	run.preparation_locked = false
	field.battle = null
	field.release_combat_art()
	status("Wave cleared. Rewards saved." if won else ("No lives remaining." if not run.active else "Stage lost. One life spent. Your formation is ready to retry."))
	refresh()
	cascade_label.text = ""
	_clear_wave_announcement()
	if run.active:
		sync_audio_music()
		if run.milestone_pending():
			_endless_milestone_prompt()
		else:
			core_panel.notify(run.cores.notices)
	else:
		_results()

func _clear_wave_rewards() -> void:
	for child in wave_rewards.get_children():
		wave_rewards.remove_child(child)
		child.queue_free()

func _show_wave_rewards(gold: int, essence: int, crystals: int) -> void:
	_clear_wave_rewards()
	for entry in [["gold", "Gold", gold], ["essence", "Essence", essence], ["crystals", "Crystals", crystals]]:
		if entry[2] <= 0:
			continue
		var icon := Art.image(Art.premium_reward_icon(entry[0]))
		icon.custom_minimum_size = Vector2(25, 25)
		wave_rewards.add_child(icon)
		wave_rewards.add_child(UI.label("+%d %s" % [entry[2], entry[1]], 18, UI.GOLD))

func _open_skill_shop() -> void:
	if not shop_button.disabled and not is_instance_valid(overlay):
		relic_shop_panel.mark_stock_seen()
		if not run.acknowledge_shop_stock():
			status("New stock could not be marked as seen.")
		_tutorial_event("shop")
		relic_shop_panel.show_shop()
		relic_shop_panel.refresh_bar()

func _dialog_shade(color: Color, modal_focus: bool) -> ColorRect:
	_close()
	if modal_focus:
		_cover_keyboard_focus()
	var shade := ColorRect.new()
	shade.color = color
	overlay = shade
	place(ui, shade, 0, 0, DESIGN.x, DESIGN.y)
	if is_instance_valid(admin_panel):
		ui.move_child(admin_panel, -1)
	_update_tutorial()
	return shade

func _centered_dialog(bounds: Vector2) -> Panel:
	var shade := _dialog_shade(Color("#090712b8"), true)
	var origin := (DESIGN - bounds) * 0.5
	var card := panel(shade, origin.x, origin.y, bounds.x, bounds.y)
	card.add_theme_stylebox_override("panel", Premium.premium_patch("panel_background", Vector2(24, 19), Color("#776580")))
	return card

func _confirmation(title: String, message: String, bounds: Vector2) -> Panel:
	var card := _centered_dialog(bounds)
	place(card, UI.label(title, 38, UI.GOLD, true), 32, 20, bounds.x - 64, 56)
	var copy := UI.label(message, 22, UI.IVORY)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(card, copy, 32, 83, bounds.x - 64, 78)
	return card

func _modal(title: String, subtitle: String, modal_focus := false, back := Callable(), premium_style := false) -> Panel:
	var shade := _dialog_shade(Color("#090712ed"), modal_focus)
	var card := panel(shade, 46, 40, 1828, 1000)
	place(card, UI.label(title, 50, UI.GOLD, true), 28, 12, 1470, 73)
	place(card, UI.label(subtitle, 22, UI.MUTED), 30, 90, 1700, 40)
	if premium_style:
		card.add_theme_stylebox_override("panel", Premium.premium_patch("panel_background", Vector2(24, 19), Color("#776580")))
		_menu_button(card, "Back", back if back.is_valid() else _close, Rect2(1650, 25, 145, 58)).name = "ModalBack"
	else:
		button(card, "Back", back if back.is_valid() else _close, 1650, 25, 145).name = "ModalBack"
	return card

func _close() -> void:
	if relic_shop_panel != null:
		relic_shop_panel.close_shop()
	growth_dialog = false
	context_tooltip.dismiss_inspection()
	quit_dialog = false
	if guide != null:
		guide.show_lesson({}, null)
	if is_instance_valid(overlay):
		ui.remove_child(overlay)
		overlay.queue_free()
		overlay = null
	for item in covered_focus:
		if is_instance_valid(item):
			item.focus_mode = Control.FOCUS_ALL
	covered_focus.clear()
	_update_tutorial.call_deferred()

func _menu_button(parent: Control, label: String, action: Callable, bounds: Rect2, primary := false) -> Button:
	var item := prep_button(parent, label, action, bounds, "magic")
	Premium.premium_button(item, "spin_button" if primary else "panel_background", Vector2(44, 20) if primary else Vector2(22, 16))
	item.add_theme_font_override("font", UI.SERIF)
	item.add_theme_font_size_override("font_size", 25)
	return item

func _menu_overlay() -> ColorRect:
	_close()
	_cover_keyboard_focus()
	var shade := ColorRect.new()
	shade.color = Color("#100d18")
	overlay = shade
	place(ui, shade, 0, 0, DESIGN.x, DESIGN.y)
	if is_instance_valid(admin_panel):
		ui.move_child(admin_panel, -1)
	_update_tutorial()
	return shade

func _main_menu(message := "") -> void:
	Audio.instance.stop_combat()
	Audio.instance.music("main_menu")
	_clear_wave_announcement()
	core_panel.hide_banner()
	battlefield_enabled = false
	gameplay_canvas.hide()
	if manual_absorption:
		_stop_absorption()
	_sync_absorption_presentation()
	character_stats.hide()
	field.preview = null
	field.release_environment()
	field.release_combat_art()
	_refresh_boss_panel()
	_clear_wave_rewards()
	_show_summons([])
	var notice := profile.notice
	if run.unreadable_checkpoint:
		notice = "The campaign checkpoint could not be read. Existing saves have been preserved."
	elif run.recovered_checkpoint:
		notice = "Recovered the campaign from a backup."
	if not message.is_empty():
		notice = message
	var protected := run.progress_protected()
	if protected:
		notice = Profile.NEWER_SAVE_NOTICE
	var can_resume := not protected and run.active and not run.unreadable_checkpoint and not profile.unreadable
	var menu := _menu_overlay()
	var art := Art.premium_texture("menu/main_menu.webp")
	var backdrop := Art.image(art if art != null else Art.SANCTUM, true)
	place(menu, backdrop, 0, 0, DESIGN.x, DESIGN.y)
	if art != null:
		place(menu, MenuMotion.new(), 0, 0, DESIGN.x, DESIGN.y)
	var rail := premium_panel(menu, Rect2(50, 50, 510, 980), "panel_background", Vector2(27, 21), true, Color("#65546e"))
	place(rail, Art.image(Art.premium_texture("branding/rune_legion_logo.png")), 18, 28, 474, 167)
	var resume := _menu_button(rail, "Continue", _continue_from_menu, Rect2(38, 261, 434, 72), can_resume)
	resume.disabled = not can_resume
	var checkpoint := "%s · %s · Wave %d" % [run.chapter_name(), run.difficulty, run.wave] if can_resume else ("Progress unavailable" if protected else "No resumable campaign")
	var summary := UI.label(checkpoint, 22, UI.IVORY, true)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(rail, summary, 24, 210, 462, 44)
	var campaign_entry := _menu_button(rail, "Play", _play_selection, Rect2(38, 355, 434, 70), not can_resume)
	campaign_entry.disabled = protected
	var research_entry := _menu_button(rail, "Permanent Research", _research, Rect2(53, 449, 404, 60))
	research_entry.disabled = protected
	_menu_button(rail, "Help & Tutorials", guide.help.bind(_main_menu), Rect2(53, 524, 404, 60))
	_menu_button(rail, "Settings", _settings, Rect2(53, 599, 404, 60))
	if not protected and not run.result.is_empty():
		_menu_button(rail, "Run Results", _results, Rect2(53, 674, 404, 60))
	if can_resume:
		_menu_button(menu, "Back", _continue_from_menu, Rect2(1728, 56, 146, 58))
	if not notice.is_empty():
		var message_label := UI.label(notice, 21, UI.IVORY)
		message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		place(rail, message_label, 38, 767, 434, 155)
	if not protected and not can_resume and not run.unreadable_checkpoint and not profile.unreadable:
		_guide_action("campaign_select", campaign_entry)

func _continue_from_menu() -> void:
	if run.progress_protected():
		_main_menu()
		return
	if not run.active or run.unreadable_checkpoint or profile.unreadable:
		return
	_enter_with_art(run.chapter_id, run.wave, run.wave_limit(), run.difficulty, _resume_campaign)

func _enter_with_art(chapter: String, wave: int, limit: int, difficulty: String, action: Callable) -> void:
	if loading_transition:
		return
	var path := Art.premium_battlefield_path(chapter, Art.battlefield_slot(chapter, wave, limit))
	if path.is_empty() or ResourceLoader.has_cached(path):
		action.call()
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
		action.call()
		return
	loading_transition = true
	var fraction: Array = []
	var progress := ResourceLoader.load_threaded_get_status(path, fraction)
	if progress == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var indicator := _show_loading(chapter, difficulty, path)
		while progress == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not fraction.is_empty():
				indicator.value = float(fraction[0])
			await get_tree().process_frame
			progress = ResourceLoader.load_threaded_get_status(path, fraction)
	var _ready_art: Texture2D
	if progress == ResourceLoader.THREAD_LOAD_LOADED:
		# Hold the resource until the synchronous preparation refresh takes ownership.
		_ready_art = ResourceLoader.load_threaded_get(path) as Texture2D
	loading_transition = false
	action.call()

func _show_loading(chapter: String, difficulty: String, requested_path := "") -> ProgressBar:
	var loading := _menu_overlay()
	loading.name = "CampaignLoading"
	var art: Texture2D
	if chapter == Campaign.ENDLESS and requested_path == Art.premium_battlefield_path(chapter, 0):
		art = Art.premium_battlefield(chapter, 1)
	else:
		art = Art.premium_campaign_art(chapter, true)
	place(loading, Art.image(art if art != null else Art.SANCTUM, true), 0, 0, DESIGN.x, DESIGN.y)
	place(loading, Art.image(Art.premium_texture("branding/rune_legion_logo.png")), 579, 39, 762, 189)
	var plate := premium_panel(loading, Rect2(581, 824, 758, 152), "panel_background", Vector2(30, 20))
	var definition: Dictionary = Campaign.DATA.chapters.get(chapter, {})
	var title := UI.label("%s · %s" % [definition.get("name", "Endless Mode"), difficulty], 32, UI.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(plate, title, 24, 17, 710, 48)
	var status_text := UI.label("Loading battlefield artwork…", 25, UI.IVORY)
	status_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(plate, status_text, 24, 66, 710, 37)
	var progress := ProgressBar.new()
	progress.max_value = 1.0
	progress.step = 0.0
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background", UI.surface(Color("#18101e"), Color("#9d744f"), 5))
	progress.add_theme_stylebox_override("fill", UI.surface(Color("#d88ce8"), UI.GOLD, 5))
	place(plate, progress, 180, 112, 398, 10)
	return progress

func _paint(parent: Control, asset: Texture2D, bounds: Rect2, strength := 1.0) -> void:
	var image := Art.image(asset, true)
	image.modulate = Color(strength, strength, strength)
	place(parent, image, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Visuals.quality > 0:
		var veil := ShaderMaterial.new()
		veil.shader = Veil
		shade.material = veil
	else:
		shade.color = Color("#150a23a9")
	place(parent, shade, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)

func _settings() -> void:
	var card := _modal("Settings", "Adjust audio and display preferences or manage local progression.", true, _main_menu, true)
	admin_panel.bind_settings(card)
	var display := premium_panel(card, Rect2(44, 169, 826, 365), "panel_background", Vector2(28, 22))
	place(display, UI.label("Display", 32, UI.GOLD, true), 36, 23, 700, 50)
	var quality := OptionButton.new()
	UI.style_choice(quality)
	quality.add_item("Low")
	quality.add_item("High")
	quality.select(Visuals.quality)
	quality.add_theme_font_size_override("font_size", 24)
	place(display, UI.label("Visual quality", 25), 38, 93, 340, 64)
	place(display, quality, 493, 93, 286, 64)
	var reduced := CheckButton.new()
	reduced.text = "Reduced effects"
	reduced.button_pressed = Visuals.reduced
	reduced.add_theme_font_size_override("font_size", 25)
	place(display, reduced, 38, 177, 741, 64)
	var feedback := UI.label("", 21, UI.IVORY)
	place(display, feedback, 38, 263, 728, 52)
	quality.item_selected.connect(func(value):
		Audio.instance.sfx("ui/select")
		Visuals.quality = value
		feedback.text = "Saved" if Visuals.save() == OK else "Settings could not be saved.")
	reduced.toggled.connect(func(value):
		Audio.instance.sfx("ui/toggle")
		Visuals.reduced = value
		feedback.text = "Saved" if Visuals.save() == OK else "Settings could not be saved.")

	var progress := premium_panel(card, Rect2(910, 169, 872, 365), "panel_background", Vector2(28, 22))
	place(progress, UI.label("Local progress", 32, UI.GOLD, true), 36, 23, 770, 50)
	var warning := UI.label("Reset your local campaign, unlocks, records, and tutorial history. Display preferences are kept.", 23)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(progress, warning, 38, 93, 785, 108)
	_menu_button(progress, "Reset All Progress", _reset_progress_prompt, Rect2(38, 243, 345, 58))

	var audio := premium_panel(card, Rect2(44, 554, 1738, 357), "panel_background", Vector2(28, 22))
	place(audio, UI.label("Audio", 32, UI.GOLD, true), 36, 18, 400, 50)
	var sliders := {}
	var volume_labels := {}
	var audio_feedback := UI.label("", 21, UI.IVORY)
	place(audio, audio_feedback, 908, 220, 715, 50)
	var bus_names := {"Master": "Master Volume", "Music": "Music Volume", "SFX": "Sound Effects Volume"}
	for bus: String in bus_names:
		var y := 73 + sliders.size() * 80
		var slider := HSlider.new()
		slider.max_value = 100.0
		slider.step = 1.0
		slider.value = Audio.instance.volumes[bus] * 100.0
		var percent := UI.label("%d%%" % int(slider.value), 23)
		sliders[bus] = slider
		volume_labels[bus] = percent
		place(audio, UI.label(bus_names[bus], 25), 38, y, 300, 60)
		place(audio, slider, 380, y, 460, 60)
		place(audio, percent, 856, y, 125, 60)
		var drag := [false]
		slider.drag_started.connect(func(): drag[0] = true)
		slider.drag_ended.connect(func(_changed: bool):
			drag[0] = false
			audio_feedback.text = "Saved" if Audio.instance.save_preferences() == OK else "Audio settings could not be saved.")
		slider.value_changed.connect(func(value: float):
			Audio.instance.set_volume(bus, value / 100.0)
			percent.text = "%d%%" % int(value)
			if not drag[0]:
				audio_feedback.text = "Saved" if Audio.instance.save_preferences() == OK else "Audio settings could not be saved.")
	var mute := CheckButton.new()
	mute.text = "Mute All"
	mute.button_pressed = Audio.instance.muted
	mute.add_theme_font_size_override("font_size", 25)
	place(audio, mute, 1050, 73, 370, 60)
	mute.toggled.connect(func(value):
		Audio.instance.set_muted(value)
		audio_feedback.text = "Saved" if Audio.instance.save_preferences() == OK else "Audio settings could not be saved.")
	_menu_button(audio, "Restore Defaults", func():
		var result: Error = Audio.instance.restore_defaults()
		for bus: String in sliders:
			sliders[bus].set_value_no_signal(Audio.instance.volumes[bus] * 100.0)
			volume_labels[bus].text = "%d%%" % int(sliders[bus].value)
		mute.set_pressed_no_signal(Audio.instance.muted)
		audio_feedback.text = "Audio defaults restored." if result == OK else "Audio settings could not be saved.",
		Rect2(1050, 151, 365, 60))

func _reset_protected() -> bool:
	return (Run.Store.has_newer_schema(profile_path, Profile.VERSION)
		or Run.Store.has_newer_schema(campaign_path, Run.SAVE_VERSION)
		or Run.Store.has_newer_schema(Run.milestone_path(campaign_path), Run.SAVE_VERSION))

func _reset_progress_prompt() -> void:
	if _reset_protected():
		_main_menu(Profile.NEWER_SAVE_NOTICE)
		return
	var card := _confirmation("Reset All Progress", "This permanently deletes your local campaign, unlocks, records and tutorial history.", Vector2(790, 465))
	var instruction := UI.label("Type RESET, then confirm the permanent reset. Display preferences are preserved.", 24)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(card, instruction, 45, 153, 700, 68)
	var phrase := LineEdit.new()
	phrase.name = "ResetPhrase"
	phrase.placeholder_text = "RESET"
	phrase.add_theme_font_size_override("font_size", 24)
	place(card, phrase, 45, 244, 390, 58)
	var feedback := UI.label("", 22, Color("#ffb5aa"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(card, feedback, 45, 401, 700, 50)
	var confirm := button(card, "Permanently reset progress", func():
		if phrase.text != "RESET":
			return
		if rolling or battle != null:
			feedback.text = "Finish the current action before resetting."
			return
		if _reset_protected():
			feedback.text = Profile.NEWER_SAVE_NOTICE
			return
		if profile_path.is_empty() or not Run.Store.write(_reset_marker(), {"confirmed": true, "premium_owned": profile.speed_three_unlocked}):
			feedback.text = "The reset could not start. Your saves are still available."
			return
		progress_reset_pending = true
		run.save_path = ""
		profile.path = ""
		field.cancel_pointer()
		_finish_progress_reset()
	, 45, 337, 390, "gold")
	confirm.name = "ConfirmProgressReset"
	confirm.disabled = true
	phrase.text_changed.connect(func(value: String): confirm.disabled = value != "RESET")
	_menu_button(card, "Cancel", _settings, Rect2(457, 337, 185, 58))
	phrase.grab_focus()

func _erase_progress() -> Error:
	if _reset_protected():
		return ERR_UNAUTHORIZED
	AdminSession.disable_cheats()
	var marker := _reset_marker()
	var record := Run.Store.read(marker)
	# Older reset markers did not record entitlement. Recover it before deleting the profile.
	if not record.has("premium_owned"):
		record.premium_owned = _new_profile_model(profile_path).speed_three_unlocked
		if not Run.Store.write(marker, record):
			return ERR_CANT_CREATE
	var retained := {}
	if record.premium_owned == true:
		var fresh := Profile.new("")
		fresh.speed_three_unlocked = true
		retained[profile_path] = fresh._snapshot()
	return Run.Store.finish_progress_reset(marker, PackedStringArray([profile_path, campaign_path, Run.milestone_path(campaign_path)]), retained)

func _show_reset_retry() -> void:
	var message := Profile.NEWER_SAVE_NOTICE if _reset_protected() else "The game could not remove every save file. Retry to finish the reset before starting a campaign."
	var card := _modal("Finish Progress Reset", message, true, _finish_progress_reset)
	for item in card.get_children():
		if item is Button and item.text == "Back":
			item.hide()
	button(card, "Retry reset", _finish_progress_reset, 45, 175, 300, "gold")
	button(card, "Quit", Audio.instance.request_quit, 368, 175, 170)

func _finish_progress_reset() -> void:
	if not progress_reset_pending:
		return
	if _erase_progress() != OK:
		_show_reset_retry()
		return
	# Replace both models so no in-memory checkpoint can repopulate the erased files.
	profile = _new_profile_model(profile_path)
	run = _new_campaign_model(campaign_path)
	field.run = run
	field.battle = null
	field.celebration = {}
	tutorial = Tutorial.new(profile, false)
	guide.model = tutorial
	manual_absorption = false
	absorption_mode = false
	tutorial_absorption_levels = 0
	paused = false
	accumulator = 0.0
	relic_finish_time = 0.0
	_show_summons([])
	core_panel.banner.hide()
	cascade_label.text = ""
	progress_reset_pending = false
	speed = 1
	_show_machine()
	status("")
	_main_menu("All local progression has been reset.")

func _resume_campaign() -> void:
	if run.progress_protected():
		_main_menu()
		return
	if not run.active or run.unreadable_checkpoint or profile.unreadable:
		return
	battlefield_enabled = true
	gameplay_canvas.show()
	sync_audio_music()
	_close()
	if not run.pending.is_empty() and not run.settle_pending():
		status("The previous battle is waiting to be saved.")
	if not run.active:
		refresh()
		_results()
	elif not run.battle_id.is_empty() and run.pending.is_empty():
		_start_battle()
	elif run.milestone_pending():
		refresh()
		_endless_milestone_prompt()
	elif run.has_core_offer():
		refresh()
		core_panel.show_offer()
	else:
		refresh()

func _play_selection() -> void:
	if run.progress_protected():
		_main_menu()
		return
	var card := _modal("Play", "Choose a mode.", true, _main_menu, true)
	var campaign := _menu_button(card, "Campaign", _campaign, Rect2(255, 465, 600, 85), true)
	place(card, Art.image(Art.premium_campaign_art(Campaign.CHAPTERS[0]), true), 255, 159, 600, 290)
	place(card, UI.label("Clear each map on Normal to discover the next.", 23, UI.IVORY), 255, 565, 600, 43)
	var endless := _menu_button(card, "Endless", _endless_entry, Rect2(972, 465, 600, 85), true)
	endless.disabled = profile.unreadable or run.unreadable_checkpoint
	place(card, Art.image(Art.premium_campaign_art(Campaign.ENDLESS), true), 972, 159, 600, 290)
	place(card, UI.label(tr("Personal best · Wave %d") % profile.endless_highest_clear(), 23, UI.IVORY), 972, 565, 600, 43)
	if not run.active:
		_guide_action("campaign_select", campaign)

func _endless_entry(from_defeat := false) -> void:
	if run.progress_protected():
		_main_menu()
		return
	var data := run.saved_milestone()
	var message := tr("Start a new Endless run to earn Rune Crystals at milestone waves.")
	if run.milestone_protected():
		message = Profile.NEWER_SAVE_NOTICE
	elif not data.is_empty():
		message = tr("Saved milestone · Wave %d\nArmy capacity %d   ·   Lives %d   ·   Gold %d") % [
			int(data.wave), int(data.capacity), int(data.lives), int(data.gold)]
	var card := _confirmation(tr("Endless Mode"), message, Vector2(790, 348))
	if not data.is_empty():
		_menu_button(card, tr("Continue from Wave %d") % int(data.wave), _request_milestone_restore, Rect2(32, 178, 710, 58), true)
	_menu_button(card, tr("Start Over — Wave 1"), _request_new_run.bind(Campaign.ENDLESS, "Easy", true), Rect2(32, 251, 450, 60))
	_menu_button(card, tr("Cancel"), _results if from_defeat else _play_selection, Rect2(505, 251, 237, 60))

func _request_milestone_restore() -> void:
	if run.active:
		var card := _confirmation(tr("Replace active run?"), tr("Restoring the Endless milestone replaces the active run. Earned crystals and account progress are kept."), Vector2(820, 290))
		_menu_button(card, tr("Restore Milestone"), _restore_endless_milestone, Rect2(32, 195, 390, 60), true)
		_menu_button(card, tr("Cancel"), _endless_entry, Rect2(453, 195, 270, 60))
	else:
		_restore_endless_milestone()

func _restore_endless_milestone() -> void:
	if not run.restore_milestone():
		var message := Profile.NEWER_SAVE_NOTICE if run.progress_protected() or run.milestone_protected() else tr("Your active run was kept. The milestone could not be restored.")
		var card := _confirmation(tr("Milestone unavailable"), message, Vector2(790, 240))
		_menu_button(card, tr("Back"), _endless_entry, Rect2(32, 151, 245, 60))
		return
	manual_absorption = false
	absorption_mode = false
	paused = false
	selected = -1
	absorb_target = ""
	source_key = ""
	_show_summons([])
	_clear_wave_rewards()
	_resume_campaign()
	status(tr("Endless milestone restored with current research."))

func _endless_milestone_prompt(confirm_lower := false) -> void:
	var previous := run.saved_milestone()
	var message := tr("Wave %d Completed\nSave now to resume from Wave %d. Saving replaces the previous Endless milestone.") % [run.wave - 1, run.wave]
	var protected := run.milestone_protected()
	confirm_lower = confirm_lower and not previous.is_empty()
	if protected:
		confirm_lower = false
		message = Profile.NEWER_SAVE_NOTICE
	elif confirm_lower:
		message = tr("Replace your Wave %d checkpoint with this Wave %d checkpoint?") % [int(previous.wave), run.wave]
	var card := _confirmation(tr("Replace higher checkpoint?") if confirm_lower else tr("CHECKPOINT REACHED!"), message, Vector2(920, 330))
	var notice := UI.label("", 22, UI.IVORY)
	place(card, notice, 32, 171, 856, 35)
	var choose := func(write_checkpoint: bool):
		if write_checkpoint and not confirm_lower and int(previous.get("wave", 0)) > run.wave:
			_endless_milestone_prompt(true)
			return
		if not run.decide_milestone(write_checkpoint, confirm_lower):
			notice.text = Profile.NEWER_SAVE_NOTICE if run.progress_protected() or run.milestone_protected() else tr("Could not save your choice. Try again.")
			return
		_resume_campaign()
	var save_choice := _menu_button(card, tr("Replace & Continue") if confirm_lower else tr("Save Checkpoint & Continue"), choose.bind(true), Rect2(32, 222, 424, 62), true)
	save_choice.disabled = protected
	_menu_button(card, tr("Back") if confirm_lower else tr("Continue Without Saving"),
		_endless_milestone_prompt.bind(false) if confirm_lower else choose.bind(false), Rect2(475, 222, 407, 62))

func _map_silhouette(parent: Control, bounds: Rect2) -> void:
	var backdrop := panel(parent, bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_theme_stylebox_override("panel", UI.surface(Color("#21162d"), Color("#4e385a")))
	backdrop.draw.connect(func():
		var ridge := PackedVector2Array([Vector2(0.02, 0.84), Vector2(0.02, 0.69),
			Vector2(0.20, 0.37), Vector2(0.31, 0.54), Vector2(0.46, 0.25), Vector2(0.67, 0.61),
			Vector2(0.79, 0.44), Vector2(0.98, 0.72), Vector2(0.98, 0.84)])
		for index in ridge.size():
			ridge[index] *= backdrop.size
		backdrop.draw_colored_polygon(ridge, Color("#100b18"))
	)
	var lock_art := Art.image(Premium.art("lock"))
	lock_art.modulate = Color("#49365b")
	var center := bounds.size * 0.5
	place(backdrop, lock_art, center.x - 49.0, center.y - 49.0, 98, 98)

func _campaign(page := 0) -> void:
	const MAPS_PER_PAGE := 3
	var pages := ceili(float(Campaign.CHAPTERS.size()) / MAPS_PER_PAGE)
	page = clampi(page, 0, pages - 1)
	var card := _modal("Campaign Maps", "Choose a discovered map.", true, _play_selection, true)
	var available_buttons: Array[Control] = []
	for index in range(page * MAPS_PER_PAGE, mini((page + 1) * MAPS_PER_PAGE, Campaign.CHAPTERS.size())):
		var chapter: String = Campaign.CHAPTERS[index]
		var available := Campaign.discovered(profile.campaign_records, chapter)
		var map_card := premium_panel(card, Rect2(40 + (index % MAPS_PER_PAGE) * 589, 161, 569, 628),
			"panel_background", Vector2(24, 18), true, Color("#87708c"))
		var label := "???"
		if available:
			var definition: Dictionary = Campaign.DATA.chapters[chapter]
			label = definition.name
			place(map_card, Art.image(Art.premium_campaign_art(chapter), true), 13, 14, 543, 420)
			var note := "10 / 20 / 30 stages · %s" % ("Normal cleared" if Campaign.cleared(profile.campaign_records, chapter, "Normal") else "Discovered")
			place(map_card, UI.label(note, 21, UI.IVORY), 25, 497, 519, 33)
		else:
			_map_silhouette(map_card, Rect2(13, 14, 543, 420))
		place(map_card, UI.label(label, 34, UI.GOLD, true), 25, 446, 519, 47)
		var select_map := _menu_button(map_card, "Select map" if available else "Undiscovered",
			_campaign_difficulty.bind(chapter), Rect2(24, 549, 521, 58), available)
		select_map.disabled = not available or run.unreadable_checkpoint or profile.unreadable
		if not select_map.disabled:
			available_buttons.append(select_map)
	var previous := _menu_button(card, "Previous", _campaign.bind(page - 1), Rect2(616, 838, 205, 61))
	var next := _menu_button(card, "Next", _campaign.bind(page + 1), Rect2(1007, 838, 205, 61))
	previous.disabled = page == 0
	next.disabled = page == pages - 1
	var page_label := UI.label("%d / %d" % [page + 1, pages], 25, UI.GOLD, true)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(card, page_label, 826, 838, 176, 61)
	if not run.active and not available_buttons.is_empty():
		available_buttons.append_array([previous, next])
		_guide_action("campaign_select", available_buttons[0], available_buttons)

func _campaign_difficulty(chapter: String) -> void:
	if not Campaign.discovered(profile.campaign_records, chapter):
		return
	var data: Dictionary = Campaign.DATA.chapters[chapter]
	var page := floori(Campaign.CHAPTERS.find(chapter) / 3.0)
	var card := _modal(data.name, "Choose a difficulty", true, _campaign.bind(page), true)
	place(card, Art.image(Art.premium_campaign_art(chapter), true), 40, 153, 645, 750)
	var available_buttons: Array[Control] = []
	for index in Campaign.MODES.size():
		var mode: String = Campaign.MODES[index]
		var available := Campaign.available(profile.campaign_records, chapter, mode)
		var record: Dictionary = profile.campaign_records.get(Campaign.key(chapter, mode), {})
		var difficulty_card := panel(card, 714, 155 + 187 * index, 1065, 172)
		place(difficulty_card, UI.label("%s · %d stages" % [mode, Campaign.stage_limit(chapter, mode)], 32, UI.GOLD, true), 25, 12, 460, 46)
		if available:
			var reward := "Crystals · %d first clear / %d repeat" % [Campaign.clear_reward(chapter, mode, true, true), Campaign.clear_reward(chapter, mode, false, true)]
			place(difficulty_card, UI.label(reward, 21, UI.GOLD), 25, 65, 650, 30)
			place(difficulty_card, UI.label("Highest wave %d · Clears %d" % [record.get("highest", 0), record.get("clears", 0)], 21, UI.IVORY), 25, 105, 650, 30)
		else:
			place(difficulty_card, UI.label("Clear %s on this map to unlock." % Campaign.MODES[index - 1], 21, UI.MUTED), 25, 65, 650, 31)
		var start := _menu_button(difficulty_card, "Start " + mode if available else "Locked",
			_request_new_run.bind(chapter, mode, true), Rect2(755, 98, 282, 60), available)
		start.disabled = not available or run.unreadable_checkpoint or profile.unreadable
		if not start.disabled:
			available_buttons.append(start)
	if not run.active and not available_buttons.is_empty():
		_guide_action("campaign_select", available_buttons[0], available_buttons)

func _request_new_run(chapter: String, difficulty: String, with_loading := false) -> void:
	if loading_transition or (with_loading and not is_instance_valid(overlay)):
		return
	if run.active:
		var card := _confirmation("Replace campaign?", "Your current %s campaign ends if you start a new one. Earned Rune Crystals and records carry over." % run.chapter_name(), Vector2(880, 465))
		var definition: Dictionary = Campaign.DATA.chapters.get(chapter, {})
		place(card, Art.image(Art.premium_campaign_art(chapter), true), 552, 170, 295, 250)
		place(card, UI.label("%s · %s" % [definition.get("name", "Endless Mode"), difficulty], 30, UI.GOLD, true), 40, 161, 499, 55)
		_menu_button(card, "Replace and Start", _start_from_map.bind(chapter, difficulty, with_loading), Rect2(40, 247, 430, 65), true)
		_menu_button(card, "Keep Current Campaign", _resume_campaign, Rect2(40, 329, 430, 65))
		return
	_start_from_map(chapter, difficulty, with_loading)

func _start_from_map(chapter: String, difficulty: String, with_loading: bool) -> void:
	if with_loading:
		_enter_with_art(chapter, 1, Campaign.stage_limit(chapter, difficulty), difficulty, _new_run.bind(chapter, difficulty))
	else:
		_new_run(chapter, difficulty)

func _new_run(chapter: Variant, difficulty: String) -> void:
	if run.progress_protected():
		_main_menu()
		return
	manual_absorption = false
	absorption_mode = false
	tutorial_absorption_levels = 0
	var started := false
	if chapter is int:
		started = run.start(chapter, difficulty) and run.save()
	else:
		started = run.start_campaign(chapter, difficulty, _tutorial_enabled() and tutorial.starter_opening_available())
	if not started:
		var card := _modal("Campaign unavailable", "The new campaign could not be started. Your previous checkpoint has been preserved.", true, _main_menu)
		button(card, "Campaign Map", _campaign, 40, 175, 345)
		return
	_show_summons([])
	_clear_wave_rewards()
	selected = -1
	absorb_target = ""
	source_key = ""
	battlefield_enabled = true
	gameplay_canvas.show()
	sync_audio_music()
	_close()
	cascade_label.text = ""
	core_panel.banner.hide()
	_tutorial_event("choose_campaign")
	status("%s · %s campaign started." % [run.chapter_name(), difficulty])
	_show_machine()

func _research(_focus := "rare", from_defeat := false) -> void:
	if run.progress_protected():
		_main_menu()
		return
	if run.earned + run.bonuses > 0 or profile.crystals > 0:
		_tutorial_event("research")
	permanent_research.return_to_defeat = from_defeat
	permanent_research.open()

func _results() -> void:
	if run.result not in ["Victory", "Defeat"] or not run.pending.is_empty():
		return
	paused = false
	var won := run.result == "Victory"
	Audio.instance.music("victory" if won else "defeat")
	var campaign_defeat := not won and run.chapter_id in Campaign.CHAPTERS
	var heading_tint := UI.GOLD if won else Color("#ff798b")
	var card := _centered_dialog(Vector2(810, 665 if campaign_defeat else 520))
	var title := UI.label(tr("YOUR LEGION WILL RISE AGAIN") if campaign_defeat else run.result, 42 if campaign_defeat else 54, heading_tint, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(card, title, 30, 24, 750, 68)
	var campaign_detail := "%s  ·  %s" % [run.chapter_name(), run.difficulty]
	if not won:
		campaign_detail += "  ·  No lives remaining"
	var campaign := UI.label(campaign_detail, 23, UI.IVORY)
	campaign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(card, campaign, 30, 92, 750, 36)

	var statistics := panel(card, 40, 153, 425, 263)
	statistics.add_theme_stylebox_override("panel", UI.surface(Color("#171023f2"), UI.LINE))
	var peak := str(run.highest) if run.wave_limit() == 0 else "%d / %d" % [run.highest, run.wave_limit()]
	var lines := [
		["Highest wave reached", peak],
		["Enemies defeated", str(run.defeated)],
		["Bosses defeated", str(run.bosses)],
		["Rune Crystals earned", str(run.earned)],
		["First-time bonuses", str(run.bonuses)],
	]
	for index in lines.size():
		var y := 19 + index * 46
		place(statistics, UI.label(lines[index][0], 22, UI.IVORY), 20, y, 283, 36)
		var value := UI.label(lines[index][1], 22, UI.GOLD)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		place(statistics, value, 307, y, 96, 36)

	var reward := panel(card, 487, 153, 283, 263)
	var complete := won and Campaign.DATA.chapters.has(run.chapter_id)
	Premium.reward_card(reward, "boss" if complete else "standard", Vector2(283, 263))
	place(reward, Art.image(Art.premium_reward_icon("crystals")), 99, 47, 85, 85)
	var total := UI.label(str(run.earned + run.bonuses), 34, UI.GOLD, true)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(reward, total, 27, 136, 229, 45)
	var caption := UI.label("Total Rune Crystals", 21, UI.IVORY)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(reward, caption, 27, 181, 229, 34)

	if campaign_defeat:
		place(card, UI.label(tr("Every defeat is an opportunity to grow stronger."), 23, UI.IVORY), 40, 426, 730, 42)
		_menu_button(card, tr("Play Endless"), _endless_entry.bind(true), Rect2(40, 480, 340, 62), true).tooltip_text = tr("Earn Rune Crystals and strengthen your legion.")
		_menu_button(card, tr("Permanent Upgrades"), _research.bind("rare", true), Rect2(422, 480, 350, 62)).tooltip_text = tr("Improve your army before challenging this map again.")
		_menu_button(card, tr("Try Again"), _request_new_run.bind(run.chapter_id, run.difficulty, true), Rect2(40, 558, 340, 62))
		_menu_button(card, tr("Main Menu"), _main_menu, Rect2(422, 558, 350, 62))
	else:
		button(card, "Okay", _main_menu, 297, 438, 216, "gold").grab_focus()
