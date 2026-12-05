extends RefCounted

const ROOT := "res://assets/visuals/animation/assignment4/"
const COMBAT: Dictionary = preload(ROOT + "combat.json").data
const MENU: Dictionary = preload(ROOT + "menu.json").data
const MENU_LAYOUT: Dictionary = preload(ROOT + "menu_layout.json").data
const STRUCTURES: Dictionary = preload(ROOT + "structures.json").data
const BUDGET := 8 * 1024 * 1024

var textures := {}
var bytes := 0

func texture(path: String) -> Texture2D:
	if textures.has(path):
		var entry: Array = textures[path]
		textures.erase(path)
		textures[path] = entry
		return entry[0]
	var image: Texture2D = load(path if path.begins_with("res://") else ROOT + path)
	if image == null:
		return null
	var cost := image.get_width() * image.get_height() * 4
	while not textures.is_empty() and bytes + cost > BUDGET:
		var key: String = textures.keys()[0]
		bytes -= int(textures[key][1])
		textures.erase(key)
	if cost <= BUDGET:
		textures[path] = [image, cost]
		bytes += cost
	return image

func clear() -> void:
	textures.clear()
	bytes = 0

static func frame(spec: Dictionary, ms: float) -> Array:
	if ms < 0.0 or (not spec.loop and ms >= spec.ms):
		return []
	if spec.loop:
		ms = fposmod(ms, spec.ms)
	for row: Array in spec.frames:
		if ms < float(row[1]):
			return row
	return []
