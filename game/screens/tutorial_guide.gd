extends Control

const UI := preload("res://game/components/ui_kit.gd")
const Tutorial := preload("res://game/progression/tutorial.gd")

var screen: Control
var model: Tutorial
var current := {}
var target: Control
var card: Panel
var title: Label
var body: Label
var clock := 0.0
var card_position := Vector2(1041, 444)
var on_dismiss := Callable()
var absorption_pair := Vector2i(-1, -1)
var acknowledge_button: Button
var skip_buttons: Array[Button] = []

func _init(campaign: Control, progress: Tutorial) -> void:
	screen = campaign
	model = progress
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func _ready() -> void:
	card = screen.panel(self, card_position.x, card_position.y, 443, 243)
	card.draw.connect(_draw_rune)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UI.surface(Color("#231834f5"), UI.GOLD))
	title = UI.label("", 27, UI.GOLD, true)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(card, title, 72, 13, 353, 41)
	body = UI.label("", 21, UI.IVORY)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(card, body, 19, 62, 403, 122)
	for item in [["Got it", 19, 100, _acknowledge.bind(false)], ["Skip Lesson", 128, 145, _acknowledge.bind(true)], ["Skip All", 282, 139, _skip_all]]:
		var button := UI.button(item[0], "gold" if item[0] == "Got it" else "secondary")
		button.custom_minimum_size.y = 44
		button.add_theme_font_size_override("font_size", 17)
		button.pressed.connect(item[3])
		screen.place(card, button, item[1], 184, item[2], 44)
		if item[0] == "Got it":
			acknowledge_button = button
		else:
			skip_buttons.append(button)

func show_lesson(lesson: Dictionary, anchor: Control) -> void:
	if lesson.is_empty():
		current = {}
		target = null
		hide()
		set_process(false)
		return
	if current != lesson:
		clock = 0.0
		title.text = lesson.title
		body.text = lesson.text
	acknowledge_button.visible = not lesson.get("required", false)
	for item in skip_buttons:
		item.visible = not lesson.get("feedback", false)
	current = lesson
	target = anchor
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	clock = fposmod(clock + delta, TAU)
	card.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if current.is_empty():
		return
	if current.get("dim", false):
		draw_rect(Rect2(Vector2.ZERO, size), Color("#09061122"))
	if absorption_pair.x >= 0 and not screen.field.dragging:
		_draw_absorption_path()
	var pulse := 0.5 + 0.5 * sin(clock * 4.0)
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		return
	var local := get_global_transform_with_canvas().affine_inverse() * target.get_global_transform_with_canvas()
	var outline := Rect2(local.origin, target.size * local.get_scale()).grow(4.0)
	draw_rect(outline.grow(2), Color(UI.GOLD, 0.25), false, 5)
	draw_rect(outline, Color(UI.GOLD, 0.78 + 0.20 * pulse), false, 2)
	var above := outline.position.y > 65.0
	var tip := Vector2(outline.get_center().x, outline.position.y - 7 - pulse * 8 if above else outline.end.y + 7 + pulse * 8)
	var stem := -1.0 if above else 1.0
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, 14 * stem),
		tip + Vector2(-3, 14 * stem), tip + Vector2(-3, 24 * stem), tip + Vector2(3, 24 * stem),
		tip + Vector2(3, 14 * stem), tip + Vector2(9, 14 * stem)]), UI.GOLD)

func _draw_absorption_path() -> void:
	var field: Control = screen.field
	var to_guide := get_global_transform_with_canvas().affine_inverse() * field.get_global_transform_with_canvas()
	var from: Vector2 = to_guide * field.ground_point(screen.run.deployment_position(absorption_pair.x))
	var to: Vector2 = to_guide * field.ground_point(screen.run.deployment_position(absorption_pair.y))
	draw_arc(from, 38, 0, TAU, 32, UI.PURPLE, 3, true)
	draw_arc(to, 43, 0, TAU, 34, UI.GOLD, 3, true)
	var progress := fposmod(clock / (TAU / 3), 1.0)
	var lift := clampf(108.0 - from.distance_to(to) * 0.23, 38, 108)
	var tip := from.lerp(to, progress) + Vector2(0, -sin(progress * PI) * lift)
	var direction := (to - from + Vector2(0, -cos(progress * PI) * PI * lift)).normalized()
	var tail := tip - direction * 24
	var wing := direction.orthogonal() * 10
	draw_colored_polygon(PackedVector2Array([tip, tail + wing, tail - wing]), UI.GOLD)
	draw_line(tail, tail - direction * 15, UI.GOLD, 4, true)
	draw_string(ThemeDB.fallback_font, from + Vector2(-29, -58), "SOURCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.PURPLE)
	draw_string(ThemeDB.fallback_font, to + Vector2(-29, 49), "TARGET", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.GOLD)

func _draw_rune() -> void:
	var center := Vector2(41, 35)
	var pulse := 0.5 + 0.5 * sin(clock * 4.0)
	card.draw_circle(center, 19 + pulse * 5, Color("#e5ae5b30"), true, -1, true)
	card.draw_arc(center, 19.5, clock * 2, clock * 2 + TAU * 0.86, 24, UI.GOLD, 2, true)
	var diamond := PackedVector2Array([center + Vector2(0, -13), center + Vector2(10, 0),
		center + Vector2(0, 13), center + Vector2(-10, 0), center + Vector2(0, -13)])
	card.draw_polyline(diamond, Color("#ffdf9b"), 2, true)
	card.draw_circle(center, 3.0 + pulse * 1.8, UI.GOLD, true, -1, true)

func _acknowledge(skipped: bool) -> void:
	if not skipped and current.get("required", false):
		return
	model.resolve(current.get("id", ""), skipped)
	_dismiss()

func _skip_all() -> void:
	model.skip_all()
	_dismiss()

func _dismiss() -> void:
	if on_dismiss.is_valid():
		on_dismiss.call()
	else:
		screen._update_tutorial()

func help(back := Callable()) -> void:
	var panel: Panel = screen._modal("Help & Tutorials", "Read any lesson or replay context-sensitive guidance in your current campaign.", true, back, true)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.stack(true, 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	screen.place(panel, scroll, 34, 156, 1750, 733)
	for lesson: Dictionary in Tutorial.LESSONS:
		if lesson.get("obsolete", false):
			continue
		list.add_child(UI.label(lesson.title, 28, UI.GOLD, true))
		var description := UI.label(lesson.text, 23, UI.IVORY)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(description)
	var feedback := UI.label("", 20, UI.MUTED)
	screen.place(panel, feedback, 352, 917, 1300, 58)
	screen.button(panel, "Replay Tutorial", func():
		if model.replay():
			if back.is_valid():
				back.call()
			else:
				screen._close()
				screen._update_tutorial()
		else:
			feedback.text = "Tutorial progress could not be saved."
	, 34, 917, 285, "gold")
