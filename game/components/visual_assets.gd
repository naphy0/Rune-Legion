extends RefCounted

const ROOT := "res://assets/visuals/"
const SANCTUM := preload("res://assets/art/hollow_sanctum.webp")

static var cache := {}

static func texture(group: String, id: String, fallback: Texture2D = null) -> Texture2D:
	var path := "%s%s/%s.webp" % [ROOT, group, id]
	if not cache.has(path):
		cache[path] = load(path) if ResourceLoader.exists(path, "Texture2D") else null
	var asset: Texture2D = cache[path]
	return asset if asset != null else fallback

static func background(chapter: String) -> Texture2D:
	return texture("environment", chapter, SANCTUM)

static func image(texture_asset: Texture2D, cover := false) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture_asset
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view
