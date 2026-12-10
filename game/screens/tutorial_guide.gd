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
const CARD_POSITION := Vector2(1041, 444)
var absorption_pair := Vector2i(-1, -1)
var watchtower_archer := -1
var skip_button: Button
var skip_all_button: Button
var skip_confirmation: ConfirmationDialog
var targets: Array[Control] = []
var readable: Array[Control] = []

func _init(campaign: Control, progress: Tutorial) -> void:
	screen = campaign
	model = progress
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func _ready() -> void:
	card = screen.panel(self, CARD_POSITION.x, CARD_POSITION.y, 443, 222)
	card.draw.connect(_draw_rune)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UI.surface(Color("#231834f5"), UI.GOLD))
	title = UI.label("", 27, UI.GOLD, true)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.place(card, title, 72, 13, 353, 41)
	body = UI.label("", 21, UI.IVORY)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	screen.place(card, body, 19, 62, 403, 105)
	skip_button = UI.button("Skip", "secondary")
	skip_button.pressed.connect(_skip_lesson)
	skip_button.custom_minimum_size.y = 44
	screen.place(card, skip_button, 152, 169, 132, 44)
	skip_all_button = UI.button("Skip All", "secondary")
	skip_all_button.pressed.connect(_confirm_skip_all)
	screen.place(card, skip_all_button, 292, 169, 132, 44)
	skip_button.focus_next = skip_button.get_path_to(skip_all_button)
	skip_button.focus_previous = skip_button.focus_next
	skip_all_button.focus_next = skip_all_button.get_path_to(skip_button)
	skip_all_button.focus_previous = skip_all_button.focus_next
	skip_confirmation = ConfirmationDialog.new()
	skip_confirmation.title = "Skip all tutorial lessons?"
	skip_confirmation.dialog_text = "This skips all remaining lessons. You can replay them from Help & Tutorials."
	skip_confirmation.ok_button_text = "Skip All"
	skip_confirmation.exclusive = true
	skip_confirmation.confirmed.connect(_skip_all)
	add_child(skip_confirmation)
	set_process_input(false)

func show_lesson(lesson: Dictionary, anchor: Control, allowed: Array[Control] = [], reading: Array[Control] = []) -> void:
	current = lesson
	target = anchor
	targets = allowed.duplicate()
	readable = reading.duplicate()
	if is_instance_valid(anchor) and anchor not in targets:
		targets.append(anchor)
	var active := not lesson.is_empty() and not targets.is_empty()
	visible = active
	set_process(active)
	set_process_input(active)
	if lesson.get("id") != Tutorial.WATCHTOWER_LESSON:
		watchtower_archer = -1
	if not active:
		skip_confirmation.hide()
		absorption_pair = Vector2i(-1, -1)
	if active:
		get_parent().move_child(self, -1)
		title.text = lesson.title
		body.text = lesson.text
		card.position = CARD_POSITION
		var occupied := _watchtower_holes() if watchtower_archer >= 0 else _rects(targets + readable)
		for candidate in [CARD_POSITION, Vector2(1438, 810), Vector2(24, 20), Vector2(700, 858), Vector2(24, 810), Vector2(1438, 20)]:
			var bounds := Rect2(candidate, card.size)
			if not occupied.any(func(rect: Rect2): return bounds.intersects(rect)):
				card.position = candidate
				break
		queue_redraw()

func _rects(items: Array[Control]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var inverse := get_global_transform_with_canvas().affine_inverse()
	for item: Control in items:
		if is_instance_valid(item) and item.is_visible_in_tree():
			rects.append((inverse * item.get_global_transform_with_canvas()) * Rect2(Vector2.ZERO, item.size))
	return rects

func _watchtower_holes() -> Array[Rect2]:
	var field: Control = screen.field
	var to_guide := get_global_transform_with_canvas().affine_inverse() * field.get_global_transform_with_canvas()
	return [to_guide * field.hero_guide_bounds(watchtower_archer), to_guide * field.watchtower_cabin_bounds()]

func _input(event: InputEvent) -> void:
	if watchtower_archer >= 0:
		return
	if screen.absorption_shade.visible and event.is_action_pressed("ui_cancel"):
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		var focus := get_viewport().gui_get_focus_owner()
		if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
			if focus == skip_button or focus == skip_all_button:
				return
			var first := skip_all_button if event.is_action_pressed("ui_focus_prev") else skip_button
			first.grab_focus()
		elif (focus == skip_button or focus == skip_all_button) and event.is_action("ui_accept"):
			return
		get_viewport().set_input_as_handled()
		return
	# Preserve pointer capture for an in-progress field drag.
	if screen.field.pointer != -2:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(card.position + skip_button.position, skip_button.size).has_point(point) \
				or Rect2(card.position + skip_all_button.position, skip_all_button.size).has_point(point):
			return
		if not is_instance_valid(screen.overlay) and not screen.quit_button.disabled:
			var quit_targets: Array[Control] = [screen.quit_button]
			if _rects(quit_targets).any(func(rect: Rect2): return rect.has_point(point)):
				return
		# Fight and Absorption can overlap the battlefield hit area.
		if screen.field in targets:
			var layered: Array[Control] = [screen.wave_button, screen.absorb_button]
			for rect: Rect2 in _rects(layered.filter(func(item): return item not in targets)):
				if rect.has_point(point):
					get_viewport().set_input_as_handled()
					return
		for rect: Rect2 in _rects(targets):
			if rect.has_point(point):
				return
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	clock = fposmod(clock + delta, TAU)
	card.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if current.is_empty():
		return
	if watchtower_archer >= 0:
		if not screen.field.dragging:
			var anchors := _watchtower_holes()
			draw_rect(anchors[0], UI.GOLD, false, 3)
			_draw_drag_arrow(anchors[0].get_center(), anchors[1].get_center())
		return
	var remaining: Array[Rect2] = []
	if not screen.absorption_shade.visible:
		remaining.append(Rect2(Vector2.ZERO, size))
	var holes := _rects(targets + readable)
	if absorption_pair.x >= 0:
		holes = _rects(readable)
		var field: Control = screen.field
		var field_to_guide := get_global_transform_with_canvas().affine_inverse() * field.get_global_transform_with_canvas()
		for slot in [absorption_pair.x, absorption_pair.y]:
			var feet: Vector2 = field_to_guide * field.ground_point(screen.run.deployment_position(slot))
			holes.append(Rect2(feet - Vector2(56, 116), Vector2(112, 158)))
	for hole: Rect2 in holes:
		var next: Array[Rect2] = []
		for rect: Rect2 in remaining:
			var cut := rect.intersection(hole)
			if not cut.has_area():
				next.append(rect)
				continue
			next.append(Rect2(rect.position, Vector2(rect.size.x, cut.position.y - rect.position.y)))
			next.append(Rect2(Vector2(rect.position.x, cut.end.y), Vector2(rect.size.x, rect.end.y - cut.end.y)))
			next.append(Rect2(Vector2(rect.position.x, cut.position.y), Vector2(cut.position.x - rect.position.x, cut.size.y)))
			next.append(Rect2(Vector2(cut.end.x, cut.position.y), Vector2(rect.end.x - cut.end.x, cut.size.y)))
		remaining = next
	for rect: Rect2 in remaining:
		if rect.has_area():
			draw_rect(rect, Color("#090611a6"))
	if absorption_pair.x >= 0:
		if not screen.field.dragging:
			_draw_absorption_path()
		return
	var pulse := 0.5 + 0.5 * sin(clock * 4.0)
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		return
	var local := get_global_transform_with_canvas().affine_inverse() * target.get_global_transform_with_canvas()
	var outline := Rect2(local.origin, target.size * local.get_scale()).grow(4.0)
	draw_rect(outline.grow(5), Color(UI.GOLD, 0.19 + 0.24 * pulse), false, 10)
	draw_rect(outline, Color(UI.GOLD, 0.78 + 0.20 * pulse), false, 4)
	var modal_action: bool = is_instance_valid(screen.overlay) and current.get("id", "") in ["buy_relic", "upgrade", "promotion", Tutorial.ABSORPTION_LESSON]
	var absorption_review: bool = screen.absorption_shade.visible and screen.imprint_panel.is_visible_in_tree()
	var above := outline.position.y > 105.0 and (not (modal_action or absorption_review) or outline.end.y > size.y - 92.0)
	var tip := Vector2(outline.get_center().x, outline.position.y - 7 - pulse * 8 if above else outline.end.y + 7 + pulse * 8)
	var stem := -1.0 if above else 1.0
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-34, 35 * stem),
		tip + Vector2(-13, 35 * stem), tip + Vector2(-13, 66 * stem), tip + Vector2(13, 66 * stem),
		tip + Vector2(13, 35 * stem), tip + Vector2(34, 35 * stem)]), Color("#ffe495"))

func _draw_absorption_path() -> void:
	var field: Control = screen.field
	var to_guide := get_global_transform_with_canvas().affine_inverse() * field.get_global_transform_with_canvas()
	var from: Vector2 = to_guide * field.ground_point(screen.run.deployment_position(absorption_pair.x))
	var to: Vector2 = to_guide * field.ground_point(screen.run.deployment_position(absorption_pair.y))
	draw_arc(from, 38, 0, TAU, 32, UI.PURPLE, 3, true)
	draw_arc(to, 43, 0, TAU, 34, UI.GOLD, 3, true)
	_draw_drag_arrow(from, to)
	draw_string(ThemeDB.fallback_font, from + Vector2(-29, -58), "SOURCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.PURPLE)
	draw_string(ThemeDB.fallback_font, to + Vector2(-29, 49), "TARGET", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.GOLD)

func _draw_drag_arrow(from: Vector2, to: Vector2) -> void:
	var progress := fposmod(clock / (TAU / 3), 1.0)
	var lift := clampf(108.0 - from.distance_to(to) * 0.23, 38, 108)
	var tip := from.lerp(to, progress) + Vector2(0, -sin(progress * PI) * lift)
	var direction := (to - from + Vector2(0, -cos(progress * PI) * PI * lift)).normalized()
	var tail := tip - direction * 24
	var wing := direction.orthogonal() * 10
	draw_colored_polygon(PackedVector2Array([tip, tail + wing, tail - wing]), UI.GOLD)
	draw_line(tail, tail - direction * 15, UI.GOLD, 4, true)

func _draw_rune() -> void:
	var center := Vector2(41, 35)
	var pulse := 0.5 + 0.5 * sin(clock * 4.0)
	card.draw_circle(center, 19 + pulse * 5, Color("#e5ae5b30"), true, -1, true)
	card.draw_arc(center, 19.5, clock * 2, clock * 2 + TAU * 0.86, 24, UI.GOLD, 2, true)
	var diamond := PackedVector2Array([center + Vector2(0, -13), center + Vector2(10, 0),
		center + Vector2(0, 13), center + Vector2(-10, 0), center + Vector2(0, -13)])
	card.draw_polyline(diamond, Color("#ffdf9b"), 2, true)
	card.draw_circle(center, 3.0 + pulse * 1.8, UI.GOLD, true, -1, true)

func _skip_lesson() -> void:
	if current.get("feedback", false):
		screen.tutorial_absorption_levels = 0
	elif not model.resolve(current.get("id", ""), true):
		return
	_finish_skip()

func _confirm_skip_all() -> void:
	skip_confirmation.popup_centered()
	skip_confirmation.get_cancel_button().grab_focus()

func _skip_all() -> void:
	if model.skip_all():
		screen.tutorial_absorption_levels = 0
		_finish_skip()

func _finish_skip() -> void:
	show_lesson({}, null)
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
