extends RefCounted

const Art := preload("res://game/components/visual_assets.gd")
const VFX := preload("res://assets/visuals/animation/tactical_vfx/animations.json").data
const STRUCTURES := preload("res://assets/visuals/animation/tactical_structures/animations.json").data
const ANIMATION_ROOT := "res://assets/visuals/animation/"
const Jester := preload("res://game/progression/jester.gd")

static var textures := {}

static func duration(id: String) -> float:
	var clip: Dictionary = VFX[id]
	return float(clip.frame_paths.size()) * float(clip.frame_ms) / 1000.0

static func frame(id: String, age: float) -> Texture2D:
	var clip: Dictionary = VFX[id]
	if age < 0.0 or (not clip.loop and age >= duration(id)):
		return null
	var index: int = floori(age * 1000.0 / float(clip.frame_ms)) % clip.frame_paths.size()
	return _texture("tactical_vfx/" + clip.frame_paths[index])

static func shield_active(unit: Dictionary, time: float) -> bool:
	return unit.hp > 0.0 and (unit.get("imprint_shield", 0.0) > 0.0
		or unit.get("relic_shield", 0.0) > 0.0 or unit.get("transferred_shield", 0.0) > 0.0
		or (time < unit.get("chalice_until", 0.0) and unit.get("chalice_shield", 0.0) > 0.0)
		or Jester.effect(unit, "jester_shield", time) > 0.0)

static func structure_frame(id: String, time: float, hit_at: float) -> Dictionary:
	var clip: Dictionary = STRUCTURES.get(id, {})
	if clip.is_empty():
		return {}
	var row: Dictionary = clip.static
	var age := (time if clip.loop else time - hit_at) * 1000.0
	if age >= 0.0 and age < INF:
		var total := 0.0
		for delay in clip.duration_ms:
			total += float(delay)
		if clip.loop:
			age = fposmod(age, total)
		for index in clip.frames.size():
			age -= float(clip.duration_ms[index])
			if age < 0.0:
				row = clip.frames[index]
				break
	var bounds: Array = row.rect
	var static_rect: Array = clip.static.rect
	return {"texture": _texture("tactical_structures/" + row.path),
		"rect": Rect2(bounds[0], bounds[1], bounds[2], bounds[3]), "baseline": float(static_rect[1]) + float(static_rect[3])}

static func tower_foreground() -> Texture2D:
	return _texture("tactical_structures/" + STRUCTURES.wooden_watchtower.foreground)

static func shop_icon(id: String, fallback: String) -> Texture2D:
	var approved := Art.texture("tactical_icons", id)
	return approved if approved != null else Art.texture("relics", fallback)

static func imprint_icon(id: String, fallback: String) -> Texture2D:
	var approved := Art.texture("imprints", id)
	return approved if approved != null else Art.texture("relics", fallback)

static func _texture(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = load(ANIMATION_ROOT + path)
	return textures[path]
