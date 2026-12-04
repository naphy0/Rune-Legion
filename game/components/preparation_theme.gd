extends RefCounted

const ROOT := "res://assets/visuals/sungraphica/"
const UI := preload("res://game/components/ui_kit.gd")
const GOLD := Color("#f4d093")
const DARK_INK := Color("#241428")

static var textures: Dictionary = {}
static var theme: Theme

static func art(id: String) -> Texture2D:
	if not textures.has(id):
		textures[id] = load(ROOT + id + ".png")
	return textures[id]

static func patch(id: String, horizontal: float, vertical: float, tint := Color.WHITE, center := true) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = art(id)
	style.draw_center = center
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_texture_margin(side, horizontal if side in [SIDE_LEFT, SIDE_RIGHT] else vertical)
		style.set_content_margin(side, 5)
	return style

static func button(label: String, kind := "secondary", icon := "") -> Button:
	if theme == null:
		theme = Theme.new()
		for variation in ["FoundryButton", "FoundryGold", "FoundrySocket", "FoundryMagic"]:
			theme.set_type_variation(variation, "Button")
			var texture := "gold_button" if variation == "FoundryGold" else ("socket" if variation == "FoundrySocket" else "teal_button")
			var normal := Color("#bfc7c6")
			if variation == "FoundryGold":
				normal = Color("#fff1d3")
			elif variation == "FoundryMagic":
				normal = Color("#b594fc")
			var slice := 13.0 if texture == "socket" else 12.0
			for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				var tint := normal
				if state in ["hover", "hover_pressed"]:
					tint = normal.lightened(0.25)
				elif state == "pressed":
					tint = normal.darkened(0.32)
				elif state == "disabled":
					tint = Color("#777174")
				elif state == "focus":
					tint = Color("#ffe5a5")
				theme.set_stylebox(state, variation, patch(texture, slice, slice, tint, state != "focus"))
			for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				theme.set_color(state, variation, DARK_INK if variation == "FoundryGold" else UI.IVORY)
			theme.set_color("font_disabled_color", variation, Color("#d8c7b8"))
	var item := Button.new()
	item.theme = theme
	item.theme_type_variation = {"gold": "FoundryGold", "socket": "FoundrySocket", "magic": "FoundryMagic"}.get(kind, "FoundryButton")
	item.text = label
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if label.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	item.add_theme_font_size_override("font_size", 19)
	item.add_theme_constant_override("icon_max_width", 25)
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not icon.is_empty():
		item.icon = art(icon)
	return item

const Artwork := preload("res://game/components/visual_assets.gd")
static var patch_textures := {}

static func premium_patch(file: String, margins: Vector2, tint := Color.WHITE, center := true) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	if not patch_textures.has(file):
		patch_textures[file] = Artwork.premium_texture("ui/" + file + ".png")
	style.texture = patch_textures[file]
	style.draw_center = center
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_texture_margin(side, margins.x if side in [SIDE_LEFT, SIDE_RIGHT] else margins.y)
		style.set_content_margin(side, 6)
	return style

static func premium_button(item: Button, file: String, margins: Vector2, tint := Color.WHITE) -> void:
	item.add_theme_stylebox_override("normal", premium_patch(file, margins, tint))
	item.add_theme_stylebox_override("hover", premium_patch(file, margins, tint.lightened(0.18)))
	item.add_theme_stylebox_override("pressed", premium_patch(file, margins, tint.darkened(0.20)))
	item.add_theme_stylebox_override("hover_pressed", premium_patch(file, margins, tint.darkened(0.10)))
	item.add_theme_stylebox_override("disabled", premium_patch(file, margins, Color("#938293")))
	var focus := UI.surface(Color.TRANSPARENT, Color("#fff0ae"), 8)
	focus.set_border_width_all(2)
	item.add_theme_stylebox_override("focus", focus)


static func battlefield_frame() -> Control:
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture := Artwork.premium_texture("ui/battlefield_frame.png")
	frame.draw.connect(_draw_battlefield_frame.bind(frame, texture))
	return frame

static func _draw_battlefield_frame(frame: Control, texture: Texture2D) -> void:
	# Preserve corners and the center medallions at their source size.
	var source_x := [0, 100, 335, 420, 655, 755]
	var middle := frame.size.x * 0.5
	var target_x := [0.0, 100.0, middle - 42, middle + 43, frame.size.x - 100, frame.size.x]
	for row in [Vector3(0, 0, 40), Vector3(90, frame.size.y - 36, 36)]:
		for column in 5:
			var source := Rect2(source_x[column], row.x, source_x[column + 1] - source_x[column], row.z)
			var target := Rect2(target_x[column], row.y, target_x[column + 1] - target_x[column], row.z)
			frame.draw_texture_rect_region(texture, target, source)

	# Extend only the plain edge profiles above and below the side ornaments.
	var side_y := floorf((frame.size.y - 50) * 0.5)
	var side_rows := [
		Vector4(40, 1, 40, side_y - 40),
		Vector4(40, 50, side_y, 50),
		Vector4(89, 1, side_y + 50, frame.size.y - 36 - side_y - 50),
	]
	for edge in [Vector2(0, 0), Vector2(655, frame.size.x - 100)]:
		for row: Vector4 in side_rows:
			frame.draw_texture_rect_region(texture, Rect2(edge.y, row.z, 100, row.w), Rect2(edge.x, row.x, 100, row.y))


static func reward_card(parent: Control, style: String, bounds: Vector2) -> void:
	var frame := NinePatchRect.new()
	frame.texture = Artwork.premium_reward_card(style)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Scale the preserved source corners uniformly before spanning the blank center.
	frame.scale = Vector2.ONE * 0.28
	frame.size = bounds / frame.scale
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_patch_margin(side, 170)
	parent.add_child(frame)

static func reward_style(rarity: String) -> String:
	match rarity:
		"Rare", "R":
			return "rare"
		"SR", "SSR", "UR":
			return "premium"
		_:
			return "standard"
