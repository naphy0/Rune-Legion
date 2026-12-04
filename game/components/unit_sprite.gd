extends RefCounted

## Original battlefield art rasterized at 2×, with silhouette outlines baked per rarity.
## The final row contains hostile artwork without rarity effects.
const Art := preload("res://game/components/visual_assets.gd")
const ATLAS := preload("res://assets/art/unit_rarity_atlas.png")
const CELL := Vector2(224, 224)
const CENTER := Vector2(44, 61)
const CLASSES := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank"]
const RARITIES := ["N", "R", "SR", "SSR", "UR"]

static var icons := {}
static var evolution_textures := {}
const EVOLUTION_CACHE_LIMIT := 12

static func region(kind: String, role: String, rarity: String) -> Rect2:
	var column := maxi(0, CLASSES.find(kind))
	var row := RARITIES.find(rarity)
	if row < 0:
		return Rect2(Vector2(1 if kind == "Mage" else 0, 5) * CELL, CELL)
	if kind == "Knight" and role == "Spearman":
		column = 6
	return Rect2(Vector2(column, row) * CELL, CELL)

static func icon(hero: Dictionary) -> Texture2D:
	var variant := evolution_texture(hero)
	if variant != null:
		return variant
	var kind: String = hero["class"]
	return Art.texture("chibi", kind.to_lower(), fallback(kind))

static func character_portrait(hero: Dictionary) -> Texture2D:
	var variant := evolution_texture(hero)
	return variant if variant != null else icon(hero)

static func evolution_id(kind: String, subclass: String, stage: int) -> String:
	return "%s/%s_%d" % [kind.to_lower(), subclass.to_snake_case(), stage + 1]

static func evolution_texture(hero: Dictionary) -> Texture2D:
	var stage: int = hero.get("visual_stage", 0)
	if stage <= 0 and hero["class"] != "Jester":
		return null
	var id := "jester/base" if stage <= 0 else evolution_id(hero["class"], hero.subclass, stage)
	if not evolution_textures.has(id):
		var path := "res://assets/visuals/evolution/" + id + ".webp"
		if not ResourceLoader.exists(path):
			return null
		if evolution_textures.size() >= EVOLUTION_CACHE_LIMIT:
			evolution_textures.erase(evolution_textures.keys()[0])
		evolution_textures[id] = load(path)
	return evolution_textures[id]

static func portrait(kind: String) -> Texture2D:
	if kind == "Jester":
		return icon({"class": kind})
	return Art.texture("portraits", kind.to_lower(), fallback(kind))

static func fallback(kind: String, hostile := false) -> AtlasTexture:
	var bounds := region(kind, "", "" if hostile else "N")
	if not icons.has(bounds.position):
		var texture := AtlasTexture.new()
		texture.atlas = ATLAS
		texture.region = bounds
		texture.filter_clip = true
		icons[bounds.position] = texture
	return icons[bounds.position]
