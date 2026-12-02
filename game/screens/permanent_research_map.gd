extends Control

const Research := preload("res://game/progression/permanent_research.gd")
const UI := preload("res://game/components/ui_kit.gd")
const NODE_RADIUS := 28.0
const BRANCH_STEP := Vector2(1090, 770)

signal picked(id: String)

var profile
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
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	resized.connect(center_view)
	center_view()

func filter_branch(value: String) -> void:
	branch = value
	center_view()

func center_view() -> void:
	positions.clear()
	var bounds := Rect2()
	for id: String in Research.DATA.nodes:
		var node: Dictionary = Research.DATA.nodes[id]
		if not branch.is_empty() and branch != node.branch:
			continue
		var index := Research.DATA.branches.keys().find(node.branch)
		var local := Vector2(float(node.position[0]), float(node.position[1]))
		if branch.is_empty():
			local += Vector2(index % 3, floori(index / 3.0)) * BRANCH_STEP
		positions[id] = local
		bounds = Rect2(local, Vector2.ZERO) if positions.size() == 1 else bounds.expand(local)
	bounds = bounds.grow(67.0)
	map_bounds = bounds
	if positions.is_empty() or size.x < 2 or size.y < 2:
		return
	zoom = clampf(minf(size.x / bounds.size.x, size.y / bounds.size.y), 0.18, 1.1)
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
	if event is InputEventMouseButton:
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
	var node: Dictionary = Research.DATA.nodes[id]
	var level: int = profile.research_level(id)
	if level >= int(node.levels):
		return "Max level"
	if level > 0:
		return "Purchased"
	return "Available" if node.requires.all(func(parent): return profile.research_level(parent) > 0) else "Locked"

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#100d20"))
	if profile == null:
		return
	for index in 65:
		var point := Vector2(fposmod(index * 172.7, maxf(1.0, size.x)), fposmod(index * index * 13.91, maxf(1.0, size.y)))
		draw_circle(point, 1.0 if index % 4 else 1.8, Color("#a690ce44"))
	var visible_area := Rect2(Vector2.ZERO, size).grow(85)
	for id: String in positions:
		var node: Dictionary = Research.DATA.nodes[id]
		var point: Vector2 = positions[id] * zoom + offset
		var tint := Color(Research.DATA.branches[node.branch].color)
		for parent: String in node.requires:
			if not positions.has(parent):
				continue
			var origin: Vector2 = positions[parent] * zoom + offset
			if visible_area.has_point(origin) or visible_area.has_point(point):
				draw_line(origin, point, Color(tint, 0.57 if profile.research_level(parent) else 0.22), 2, true)
	for id: String in positions:
		var point: Vector2 = positions[id] * zoom + offset
		if not visible_area.has_point(point):
			continue
		var node: Dictionary = Research.DATA.nodes[id]
		var tint := Color(Research.DATA.branches[node.branch].color)
		var status := node_state(id)
		var radius := maxf(8, NODE_RADIUS * zoom)
		var fill := Color("#291f40") if status == "Locked" else tint.darkened(0.69)
		if status == "Max level":
			fill = tint.darkened(0.29)
		elif status == "Purchased":
			fill = tint.darkened(0.47)
		draw_circle(point, radius, fill, true, -1, true)
		draw_arc(point, radius, 0, TAU, 20, Color(tint, 0.36 if status == "Locked" else 0.95), 2, true)
		if selected == id:
			draw_arc(point, radius + 5, 0, TAU, 24, UI.GOLD, 2, true)
		var label := "·" if status == "Locked" else "+" if status == "Available" else "✓" if status == "Max level" else str(profile.research_level(id))
		draw_string(ThemeDB.fallback_font, point + Vector2(-radius, 6), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 17, UI.IVORY)
		if zoom >= 0.62:
			draw_string(ThemeDB.fallback_font, point + Vector2(-96, radius + 17), node.name,
				HORIZONTAL_ALIGNMENT_CENTER, 192, 14, tint)
