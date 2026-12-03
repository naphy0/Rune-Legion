extends Control

const Premium := preload("res://game/components/preparation_theme.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Visuals := preload("res://game/components/visual_settings.gd")
const UI := preload("res://game/components/ui_kit.gd")
const ICONS := {"Knight": "⚔", "Archer": "➶", "Mage": "✦", "Assassin": "☽", "Healer": "✚", "Tank": "⬡", "Wild": "✷"}
const COLORS := {"Knight": "#e8bc7a", "Archer": "#82d3b1", "Mage": "#b8aafa", "Assassin": "#dca4ed", "Healer": "#efabac", "Tank": "#9bc4eb", "Wild": "#fff0a0"}
var use_preparation_theme := false
var cell_size := Vector2(149, 72)
var cell_step := Vector2(160, 79)

var symbols: Array = []
var wins: Array = []
var golden_cell := -1
var clover_cell := -1
var cards: Array[PanelContainer] = []
var symbols_art: Array[TextureRect] = []
var glyphs: Array[Label] = []
var names: Array[Label] = []
var lines: Node2D
var glow: Tween
var motion: Tween

func _ready() -> void:
	if use_preparation_theme:
		cell_size = Vector2(84, 51)
		cell_step = Vector2(105, 52)
	custom_minimum_size = cell_step * 2 + cell_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sleeves: Array[Control] = []
	for reel in 3:
		var sleeve := Panel.new()
		sleeve.position.x = reel * cell_step.x
		sleeve.size = Vector2(cell_size.x, custom_minimum_size.y)
		sleeve.clip_contents = true
		sleeve.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sleeve_style: StyleBox = Premium.premium_patch("reel_background", Vector2.ZERO) if use_preparation_theme else UI.surface(Color("#0e0b16"), Color("#6a4c39"), 8)
		sleeve.add_theme_stylebox_override("panel", sleeve_style)
		add_child(sleeve)
		sleeves.append(sleeve)
	for i in 9:
		var card := PanelContainer.new()
		card.position.y = point(i).y
		card.size = cell_size
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var group: Control = Control.new() if use_preparation_theme else UI.stack(true, 0)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(group)
		var glyph := UI.label("", 27 if use_preparation_theme else 31)
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(glyph)
		var image := Art.image(null)
		image.custom_minimum_size.y = 37 if use_preparation_theme else 38
		group.add_child(image)
		symbols_art.append(image)
		var caption := UI.label("", 11 if use_preparation_theme else 16, Premium.DARK_INK if use_preparation_theme else UI.MUTED)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(caption)
		if use_preparation_theme:
			glyph.size = Vector2(cell_size.x, 37)
			image.size = Vector2(cell_size.x, 37)
			caption.position.y = 36
			caption.size.x = cell_size.x
		sleeves[i % 3].add_child(card)
		cards.append(card)
		glyphs.append(glyph)
		names.append(caption)
	lines = Node2D.new()
	lines.draw.connect(_draw_lines)
	add_child(lines)
	show_symbols([])

func point(index: int) -> Vector2:
	return Vector2(index % 3, floori(index / 3.0)) * cell_step

func show_symbols(values: Array, winning: Array = [], animation_frame := -1, locked_cell := -1) -> void:
	symbols = values
	wins = winning
	var marked := {}
	for line: Array in wins:
		for index: int in line:
			marked[index] = true
	for index in 9:
		var symbol: String = symbols[index] if index < symbols.size() else ""
		var tint := Color(COLORS.get(symbol, "#68577f"))
		var lit := marked.has(index)
		var style: StyleBox
		if use_preparation_theme:
			var base := UI.surface(Color("#ffd97666") if lit else Color.TRANSPARENT,
				Color("#008b99") if index == locked_cell else Color("#a56a3166"), 6)
			base.set_border_width_all(2 if lit or index == locked_cell else 0)
			base.content_margin_top = 0
			base.content_margin_bottom = 0
			base.content_margin_left = 0
			base.content_margin_right = 0
			style = base
		else:
			var base := UI.surface(Color("#321f38") if lit else Color("#171225"), UI.GOLD if lit else tint.darkened(0.60), 12)
			if index == locked_cell:
				base.border_color = Color("#81e0ee")
			base.set_border_width_all(2 if lit or index == locked_cell else 1)
			base.content_margin_top = 4
			base.content_margin_bottom = 4
			if lit:
				base.shadow_color = Color("#edb66966")
				base.shadow_size = 5
			style = base
		cards[index].add_theme_stylebox_override("panel", style)
		symbols_art[index].texture = Art.texture("symbols", symbol.to_lower())
		symbols_art[index].visible = symbols_art[index].texture != null
		glyphs[index].visible = not symbols_art[index].visible
		glyphs[index].text = ICONS.get(symbol, "◇")
		glyphs[index].add_theme_color_override("font_color", tint)
		if symbol == "Wild":
			symbol = "Joker"
		if index == golden_cell:
			symbol += " ★"
		if index == clover_cell:
			symbol += " ♣"
		names[index].text = symbol + (" ▣" if use_preparation_theme else " · Locked") if index == locked_cell else symbol
	if motion != null:
		motion.kill()
	for index in cards.size():
		cards[index].position.y = point(index).y
		cards[index].modulate.a = 1.0
	if animation_frame >= 0 and animation_frame < 9:
		motion = create_tween().set_parallel()
		for index in cards.size():
			if index == locked_cell or animation_frame >= 5 + (index % 3) * 2:
				continue
			cards[index].position.y -= 28
			motion.tween_property(cards[index], "position:y", point(index).y, 0.055)
	if glow != null:
		glow.kill()
	lines.modulate.a = 1.0
	if not wins.is_empty() and Visuals.decorative():
		glow = create_tween()
		glow.tween_property(lines, "modulate:a", 0.52, 0.28)
		glow.tween_property(lines, "modulate:a", 1.0, 0.33)
	lines.queue_redraw()

func _draw_lines() -> void:
	var line_height := cell_size.y * (0.43 if use_preparation_theme else 0.26)
	for line: Array in wins:
		var first := point(line[0]) + Vector2(cell_size.x * 0.5, line_height)
		var last := point(line[2]) + Vector2(cell_size.x * 0.5, line_height)
		lines.draw_line(first, last, Color("#f8ba5655"), 13, true)
		lines.draw_line(first, last, Color("#160d20ed"), 6.0, true)
		lines.draw_line(first, last, Color("#ffe2a8"), 3.0, true)

func fade_symbols(removed: Array) -> Tween:
	wins = []
	lines.queue_redraw()
	motion = create_tween().set_parallel()
	for index: int in removed:
		motion.tween_property(cards[index], "modulate:a", 0.0, 0.22)
	return motion

func fall_symbols(values: Array, origin_rows: Array) -> Tween:
	show_symbols(values)
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for index in cards.size():
		var destination := point(index).y
		cards[index].position.y = float(origin_rows[index]) * cell_step.y
		motion.tween_property(cards[index], "position:y", destination, 0.36)
	return motion
