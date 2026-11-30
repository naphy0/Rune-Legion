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

static func region(kind: String, role: String, rarity: String) -> Rect2:
	var column := maxi(0, CLASSES.find(kind))
	var row := RARITIES.find(rarity)
	if row < 0:
		return Rect2(Vector2(1 if kind == "Mage" else 0, 5) * CELL, CELL)
	if kind == "Knight" and role == "Spearman":
		column = 6
	return Rect2(Vector2(column, row) * CELL, CELL)

static func icon(hero: Dictionary) -> Texture2D:
	var kind: String = hero["class"]
	return Art.texture("chibi", kind.to_lower(), fallback(kind))

static func portrait(kind: String) -> Texture2D:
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
