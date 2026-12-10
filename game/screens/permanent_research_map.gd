extends Control

const Research := preload("res://game/progression/permanent_research.gd")
const Art := preload("res://game/components/visual_assets.gd")
const UI := preload("res://game/components/ui_kit.gd")
const NODE_RADIUS := 28.0

signal picked(id: String)

var profile
var catalog: Dictionary = Research.DATA
var branch := ""
var selected := ""
var zoom := 1.0
var offset := Vector2.ZERO
var positions := {}
var map_bounds := Rect2()
var dragging := false
var down := Vector2.ZERO
var previous := Vector2.ZERO
var was_dragged := false

func _ready() -> void:
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	resized.connect(center_view)
	center_view()

func filter_branch(value: String) -> void:
	dragging = false
	branch = value
	center_view()

func update_positions() -> void:
	positions.clear()
	var bounds := Rect2()
	for id: String in catalog.nodes:
		var node: Dictionary = catalog.nodes[id]
		if id != Research.ROOT and not branch.is_empty() and branch != node.branch:
			continue
		if profile == null or (catalog == Research.DATA and not profile.research_discovered(id)):
			continue
		var local := Vector2(float(node.position[0]), float(node.position[1]))
		positions[id] = local
		bounds = Rect2(local, Vector2.ZERO) if positions.size() == 1 else bounds.expand(local)
	map_bounds = bounds.grow(67.0)
	queue_redraw()

func reveal_connections() -> void:
	var previous_positions := positions.duplicate()
	update_positions()
	var focus := Rect2(positions[selected], Vector2.ZERO)
	var viewport := Rect2(Vector2.ZERO, size).grow(-32)
	var needs_reframe := false
	for id: String in positions:
		if not previous_positions.has(id):
			var point: Vector2 = positions[id]
			focus = focus.expand(point)
			needs_reframe = needs_reframe or not viewport.has_point(point * zoom + offset)
	if needs_reframe:
		_fit_view(focus.grow(67.0), zoom)

func center_view() -> void:
	update_positions()
	if positions.is_empty() or size.x < 2 or size.y < 2:
		return
	_fit_view(map_bounds, 1.1)

func _fit_view(bounds: Rect2, max_zoom: float) -> void:
	zoom = clampf(minf(size.x / bounds.size.x, size.y / bounds.size.y), 0.18, max_zoom)
	offset = size * 0.5 - bounds.get_center() * zoom
	queue_redraw()

func zoom_by(factor: float, point: Vector2 = Vector2.INF) -> void:
	if point == Vector2.INF:
		point = size * 0.5
	var prior := zoom
	zoom = clampf(zoom * factor, 0.18, 1.9)
	offset = point - (point - offset) * (zoom / prior)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		zoom_by(event.factor, event.position)
		accept_event()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_by(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				down = event.position
				previous = down
				was_dragged = false
			elif dragging:
				dragging = false
				if not was_dragged:
					_select_at(event.position)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		if not was_dragged and down.distance_to(event.position) > 7.0:
			was_dragged = true
		if was_dragged:
			offset += event.position - previous
			var margin := size * 0.7
			offset = offset.clamp(-map_bounds.end * zoom - margin, size - map_bounds.position * zoom + margin)
			queue_redraw()
		previous = event.position
		accept_event()

func _select_at(point: Vector2) -> void:
	var distance := maxf(16.0, NODE_RADIUS * zoom)
	var choice := ""
	for id: String in positions:
		var gap := point.distance_to(positions[id] * zoom + offset)
		if gap <= distance:
			distance = gap
			choice = id
	if not choice.is_empty():
		selected = choice
		picked.emit(choice)
		queue_redraw()

func node_state(id: String) -> String:
	if profile.research_level(id) > 0:
		return "Purchased"
	if catalog.nodes[id].effect.type == "jackpot_gold_rate":
		return "Unavailable"
	if not profile.research_discovered(id) or not profile.research_requirements(id).is_empty():
		return "Locked"
	return "Available" if profile.crystals >= Research.cost(id) else "Unaffordable"

func _node_color(node: Dictionary) -> Color:
	return UI.GOLD if node.branch.is_empty() else Color(catalog.branches[node.branch].color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#100d20"))
	if profile == null:
		return
	for index in 65:
		var point := Vector2(fposmod(index * 172.7, maxf(1.0, size.x)), fposmod(index * index * 13.91, maxf(1.0, size.y)))
		draw_circle(point, 1.0 if index % 4 else 1.8, Color("#a690ce44"))
	var visible_area := Rect2(Vector2.ZERO, size).grow(85)
	for id: String in positions:
		var node: Dictionary = catalog.nodes[id]
		var point: Vector2 = positions[id] * zoom + offset
		var tint := _node_color(node)
		for parent: String in node.requires:
			if not positions.has(parent):
				continue
			var origin: Vector2 = positions[parent] * zoom + offset
			if visible_area.has_point(origin) or visible_area.has_point(point):
				var linked: bool = profile.research_level(parent) > 0
				if linked:
					draw_line(origin, point, Color(tint, 0.16), 7, true)
				draw_line(origin, point, Color(tint, 0.82 if linked else 0.28), 2, true)
	for id: String in positions:
		var point: Vector2 = positions[id] * zoom + offset
		if not visible_area.has_point(point):
			continue
		var node: Dictionary = catalog.nodes[id]
		var tint := _node_color(node)
		var status := node_state(id)
		var radius := maxf(8, NODE_RADIUS * zoom)
		var fill := Color("#291f40") if status == "Locked" else tint.darkened(0.69)
		if status == "Purchased":
			fill = tint.darkened(0.29)
		draw_circle(point, radius, fill, true, -1, true)
		draw_arc(point, radius, 0, TAU, 20, Color(tint, 0.36 if status == "Locked" else 0.95), 2, true)
		if selected == id:
			draw_arc(point, radius + 5, 0, TAU, 24, UI.GOLD, 2, true)
		var label: String = {"Locked": "·", "Unavailable": "×", "Unaffordable": "◆", "Available": "+", "Purchased": "✓"}[status]
		var icon := Art.approved_icon("research", node.get("icon", id))
		if icon == null:
			draw_string(ThemeDB.fallback_font, point + Vector2(-radius, 6), label,
				HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 17, UI.IVORY)
		else:
			var extent := icon.get_size() * (radius * 1.65 / maxf(icon.get_width(), icon.get_height()))
			draw_texture_rect(icon, Rect2(point - extent * 0.5, extent), false,
				Color(1, 1, 1, 0.50 if status == "Locked" else 1.0))
			var badge := point + Vector2.ONE * radius * 0.67
			var badge_radius := clampf(radius * 0.33, 5.0, 11.0)
			draw_circle(badge, badge_radius, Color("#171322"), true, -1, true)
			draw_arc(badge, badge_radius, 0, TAU, 16, Color(tint, 0.85), 1, true)
			draw_string(ThemeDB.fallback_font, badge + Vector2(-badge_radius, badge_radius * 0.50), label,
				HORIZONTAL_ALIGNMENT_CENTER, badge_radius * 2, maxi(8, roundi(badge_radius * 1.55)), UI.IVORY)
	if zoom >= 0.62:
		_draw_node_names(visible_area)

func _draw_node_names(visible_area: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var radius := maxf(8, NODE_RADIUS * zoom)
	var reserved: Array[Rect2] = []
	var visible: Array[String] = []
	for id: String in positions:
		var point: Vector2 = positions[id] * zoom + offset
		if visible_area.has_point(point):
			reserved.append(Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
			if id == selected:
				visible.push_front(id)
			else:
				visible.append(id)
	for id: String in visible:
		var node: Dictionary = catalog.nodes[id]
		var point: Vector2 = positions[id] * zoom + offset
		var extent := font.get_string_size(node.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		for top: float in [point.y + radius + 3.0, point.y - radius - extent.y - 3.0]:
			var bounds := Rect2(Vector2(point.x - extent.x * 0.5, top), extent)
			if reserved.any(func(rect: Rect2): return rect.intersects(bounds)):
				continue
			draw_string(font, bounds.position + Vector2(0, font.get_ascent(14)), node.name,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, _node_color(node))
			reserved.append(bounds.grow(2.0))
			break
