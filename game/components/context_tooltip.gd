extends Panel

const UI := preload("res://game/components/ui_kit.gd")
const WIDTH := 400.0
const GAP := 12.0
const MARGIN := 16.0

const Art := preload("res://game/components/visual_assets.gd")

var icon: TextureRect
var heading: Label
var description: Label
var hovered: Control
var pinned: Control
var shown_anchor: Control
var shown_text := ""
var pinned_text := ""
var pinned_for := 0.0
var dwell := 0.0

func _ready() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 100
	add_theme_stylebox_override("panel", UI.surface(Color("#1b1029"), Color("#9e77bd"), 10))
	icon = Art.image(null)
	icon.position = Vector2(17, 11)
	icon.size = Vector2(38, 38)
	icon.hide()
	add_child(icon)
	heading = UI.label("", 22, UI.GOLD, true)
	description = UI.label("", 20)
	for label in [heading, description]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", 4)
		label.position.x = 20
		label.size.x = WIDTH
		add_child(label)

func inspect(anchor: Control, text: String, texture: Texture2D = null) -> void:
	pinned = anchor
	pinned_text = text
	pinned_for = 4.0
	_present(anchor, text, texture)

func dismiss_inspection() -> void:
	pinned = null
	pinned_for = 0.0
	hide()

func _process(delta: float) -> void:
	if is_instance_valid(pinned) and pinned.is_visible_in_tree() and pinned_for > 0.0:
		pinned_for -= delta
		_position_at(pinned)
		return
	pinned = null
	var anchor := get_viewport().gui_get_hovered_control()
	var text := ""
	while anchor != null:
		text = anchor.get_tooltip(anchor.get_local_mouse_position())
		if not text.is_empty() or anchor.mouse_filter == MOUSE_FILTER_STOP:
			break
		anchor = anchor.get_parent_control()
	if anchor != hovered:
		hovered = anchor
		dwell = 0.0
		hide()
	dwell += delta
	if anchor == null or text.is_empty() or dwell < 0.38:
		hide()
		return
	_present(anchor, text)

func _present(anchor: Control, text: String, texture: Texture2D = null) -> void:
	if shown_anchor != anchor or shown_text != text or icon.texture != texture:
		icon.texture = texture
		icon.visible = texture != null
		heading.position.x = 66 if icon.visible else 20
		heading.size.x = WIDTH - 46 if icon.visible else WIDTH
		shown_anchor = anchor
		shown_text = text
		var lines := text.split("\n", true, 1)
		heading.visible = lines.size() > 1
		heading.text = lines[0] if heading.visible else ""
		heading.position.y = 10
		heading.size.y = heading.get_minimum_size().y
		description.text = lines[-1]
		description.position.y = maxf(55.0 if icon.visible else 0.0,
			heading.position.y + (heading.size.y + 6 if heading.visible else 0.0))
		description.size.y = description.get_minimum_size().y
		size = Vector2(WIDTH + 40.0, description.position.y + description.size.y + 10.0)
	show()
	_position_at(anchor)

func _position_at(anchor: Control) -> void:
	var parent := get_parent_control()
	var inverse := parent.get_global_transform_with_canvas().affine_inverse()
	var transform := inverse * anchor.get_global_transform_with_canvas()
	var bounds := transform * Rect2(Vector2.ZERO, anchor.size)
	var visible_bounds := Rect2(Vector2.ONE * MARGIN, parent.size - Vector2.ONE * MARGIN * 2.0)
	position = place_beside(bounds, size, visible_bounds)

static func place_beside(anchor: Rect2, extent: Vector2, bounds: Rect2) -> Vector2:
	var x := clampf(anchor.position.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - extent.x))
	var y := clampf(anchor.position.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - extent.y))
	var positions := [
		Vector2(anchor.end.x + GAP, y),
		Vector2(anchor.position.x - extent.x - GAP, y),
		Vector2(x, anchor.end.y + GAP),
		Vector2(x, anchor.position.y - extent.y - GAP)
	]
	for point: Vector2 in positions:
		if bounds.encloses(Rect2(point, extent)):
			return point
	return Vector2(x, y)
