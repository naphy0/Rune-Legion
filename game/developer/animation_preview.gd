extends Control

const Motion := preload("res://game/components/combat_animation.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const Field := preload("res://game/screens/campaign_field.gd")

var hero: Dictionary = {}
var clip := "idle"
var clock := 0.0
var speed := 1.0
var looping := true
var playing := true
var sheet_actor := ""
var sheet_clip := ""
var duration := 0.0
var edges := PackedFloat32Array()
var description := ""
var static_texture: Texture2D

func _ready() -> void:
	custom_minimum_size = Vector2(340, 270)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func show_pose(appearance: Dictionary, pose: String) -> void:
	hero = appearance
	clip = pose
	clock = 0.0
	edges = PackedFloat32Array()
	static_texture = null
	if hero.has("art_id"):
		sheet_actor = Motion.enemy_actor(hero.art_id)
	else:
		static_texture = Sprites.icon(hero)
		sheet_actor = hero["class"]
		if hero.visual_stage > 0:
			sheet_actor = Motion.evolution_actor(hero["class"], hero.subclass, hero.visual_stage)
	sheet_clip = Motion.ORIGINAL_CLIPS.get(clip, "")
	if sheet_actor.begins_with(Motion.PRODUCTION):
		sheet_clip = Motion.PRODUCTION_CLIPS.get(clip, "")
	elif hero.get("visual_stage", 0) > 0:
		sheet_clip = Motion.EVOLUTION_CLIPS.get(clip, "")
	if clip == "evolution" and not hero.has("art_id"):
		duration = Field.CELEBRATION_TIME
		description = "Promotion celebration"
	else:
		var first := Motion.sample(sheet_actor, sheet_clip, 0.0) if not sheet_clip.is_empty() else {}
		if first.has("texture"):
			var data: Dictionary = Motion.clips[sheet_actor + "/" + sheet_clip]
			duration = data.duration
			edges = data.edges
			description = "%d authored frames" % edges.size()
		else:
			duration = 0.0
			description = "Clip unavailable" if hero.has("art_id") else "Static fallback"
	queue_redraw()
	_update_processing()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready():
		_update_processing()

func _update_processing() -> void:
	set_process(is_visible_in_tree() and playing and duration > 0.0)

func set_playing(value: bool) -> void:
	playing = value
	if playing and clock >= duration:
		clock = 0.0
	_update_processing()

func step(direction: int) -> void:
	set_playing(false)
	if edges.is_empty():
		clock = clampf(clock + direction / 30.0, 0.0, duration)
	else:
		var current := mini(edges.bsearch(clock), edges.size() - 1)
		var next := clampi(current + direction, 0, edges.size() - 1)
		clock = (edges[next] + (edges[next - 1] if next > 0 else 0.0)) * 0.5
	queue_redraw()

func _process(delta: float) -> void:
	clock += delta * speed
	if clock >= duration:
		clock = fposmod(clock, duration) if looping else duration
		if not looping:
			set_process(false)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#171421"))
	if hero.is_empty():
		return
	var ground := Vector2(size.x * 0.5, size.y - 44.0)
	draw_line(ground - Vector2(122, 0), ground + Vector2(122, 0), Color("#625877"))
	var sample_time := minf(clock, maxf(0.0, duration - 0.0001))
	var frame := Motion.sample(sheet_actor, sheet_clip, sample_time) if not edges.is_empty() else {}
	if frame.has("texture"):
		var bounds: Rect2 = frame.bounds
		draw_texture_rect(frame.texture, Rect2(ground + bounds.position * 1.45, bounds.size * 1.45), false)
	elif static_texture != null:
		draw_texture_rect(static_texture, Rect2(ground - Vector2(82, 164), Vector2(164, 164)), false)
	if clip == "evolution" and clock < duration:
		Field.draw_celebration(self, ground, clock / duration, Color("#ffd488"))
	draw_string(ThemeDB.fallback_font, Vector2(14, size.y - 13), description, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
