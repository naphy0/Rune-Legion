extends Control

const Art := preload("res://game/components/assignment4_art.gd")
const Settings := preload("res://game/components/visual_settings.gd")

var cache := Art.new()
var clock := 0.0
var next_frame_ms := -1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if not Settings.decorative():
		if next_frame_ms >= 0.0:
			cache.clear()
			next_frame_ms = -1.0
			queue_redraw()
		return
	var previous := clock
	clock = fposmod(clock + delta, Art.MENU_LAYOUT.ms / 1000.0)
	var ms := clock * 1000.0
	if clock < previous or ms >= next_frame_ms:
		# All supplied tracks share the same authored frame edges.
		var master: Dictionary = Art.MENU[Art.MENU_LAYOUT.order[0]]
		next_frame_ms = Art.frame(master, ms)[1]
		queue_redraw()

func _exit_tree() -> void:
	cache.clear()

func _draw() -> void:
	if not Settings.decorative():
		return
	var source := Vector2(Art.MENU_LAYOUT.size[0], Art.MENU_LAYOUT.size[1])
	var cover := maxf(size.x / source.x, size.y / source.y)
	var origin := (size - source * cover) * 0.5
	for id: String in Art.MENU_LAYOUT.order:
		var spec: Dictionary = Art.MENU[id]
		var row := Art.frame(spec, clock * 1000.0)
		if row.is_empty():
			continue
		var image := cache.texture(row[0])
		if image != null:
			var point := Vector2(spec.origin[0] + row[2], spec.origin[1] + row[3])
			draw_texture_rect(image, Rect2(origin + point * cover, image.get_size() * cover), false)
