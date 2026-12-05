extends Control

const Art := preload("res://game/components/assignment4_art.gd")
const Settings := preload("res://game/components/visual_settings.gd")

const MOTION_SHADER := preload("res://game/components/assignment4_menu_motion.gdshader")
const PARTICLES := ["high_sky_motes", "low_ember_motes"]
const LIGHTS := ["runic_orb_glow", "staff_filigree_glow", "blade_edge_glow", "citadel_sky_glimmer"]

var cache := Art.new()
var clock := 0.0
var next_frame_ms := -1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := ShaderMaterial.new()
	glow.shader = MOTION_SHADER
	material = glow

func _process(delta: float) -> void:
	if not Settings.decorative():
		if next_frame_ms >= 0.0 or not cache.textures.is_empty():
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
	var phase := TAU * clock * 1000.0 / Art.MENU_LAYOUT.ms
	for id: String in Art.MENU_LAYOUT.order:
		var spec: Dictionary = Art.MENU[id]
		var row := Art.frame(spec, clock * 1000.0)
		if row.is_empty():
			continue
		var image := cache.texture(row[0])
		if image != null:
			var point := Vector2(spec.origin[0] + row[2], spec.origin[1] + row[3])
			var extent := image.get_size()
			var tint := Color(1.0, 1.0, 1.0, 0.025)
			if spec.get("authored_motion", false):
				# DOT's replacement tracks already include drift and pulsing light.
				tint = Color(1.0, 1.0, 1.0, 0.10)
			elif id in PARTICLES:
				# Move only the transparent particle pockets, never the backdrop or body patches.
				var shift := 1.0 if id == "high_sky_motes" else -1.0
				point += Vector2(sin(phase) * 79.0 * shift, cos(phase) * 42.0)
				point -= extent * 0.13
				extent *= 1.26
				tint = Color(1.38, 1.29, 1.42, 1.0)
			elif id in LIGHTS:
				var pulse := 0.5 + 0.5 * sin(phase * 2.0 + float(Art.MENU_LAYOUT.order.find(id)))
				var growth := lerpf(1.05, 1.32, pulse)
				var center := Vector2(spec.origin[0], spec.origin[1]) + Vector2(spec.canvas[0], spec.canvas[1]) * 0.5
				point = center + (point - center) * growth
				extent *= growth
				tint = Color(1.25, 1.18, 1.27, lerpf(0.36, 0.90, pulse))
			draw_texture_rect(image, Rect2(origin + point * cover, extent * cover), false, tint)
