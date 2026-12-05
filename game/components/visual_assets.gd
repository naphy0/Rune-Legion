extends RefCounted

const APPROVED_ICONS: Dictionary = preload("res://game/data/approved_icons.json").data

const ROOT := "res://assets/visuals/"
const SANCTUM := preload("res://assets/art/hollow_sanctum.webp")

const PREMIUM_ROOT := ROOT + "premium/"
const PREMIUM_BATTLEFIELDS := {
	"whispering_forest": [
		"01_whispering_forest/01_forest_entrance", "01_whispering_forest/02_waterfall_ruins",
		"01_whispering_forest/03_sacred_grove", "01_whispering_forest/04_guardian_sanctuary",
	],
	"fallen_kingdom": [
		"02_fallen_kingdom/01_abandoned_village", "02_fallen_kingdom/02_ruined_city",
		"02_fallen_kingdom/03_castle_courtyard", "02_fallen_kingdom/04_cursed_throne_room",
	],
	"crimson_desert": ["desert_dunes", "desert_oasis", "desert_temple", "desert_boss"],
	"frozen_citadel": ["frozen_forest", "frozen_lake", "frozen_fortress", "frozen_sanctuary"],
	"abyssal_realm": ["abyss_wasteland", "abyss_bridge", "abyss_citadel", "abyss_boss"],
	"endless": ["endless_astral", "endless_rift", "endless_inferno", "endless_celestial_ruins"],
}
const CAMPAIGN_ENVIRONMENT_THRESHOLDS := {
	"whispering_forest": Vector2i(10, 20),
	"fallen_kingdom": Vector2i(12, 24),
	"crimson_desert": Vector2i(13, 26),
	"frozen_citadel": Vector2i(15, 30),
	"abyssal_realm": Vector2i(17, 34),
}
const PREMIUM_BOSS_PORTRAITS := {
	"forest_guardian": "ancient_forest_guardian",
	"cursed_king": "cursed_king",
	"frost_dragon": "frost_dragon",
	"abyssal_emperor": "abyssal_emperor",
}
const PREMIUM_REWARD_ICONS := {
	"gold": "gold",
	"essence": "essence",
	"crystals": "crystals",
	"rune_core": "rune_core",
	"combat_relic": "combat_relic",
	"character_xp": "character_xp",
	"promotion": "evolution",
	"awakening": "awakening",
	"starting_lives": "extra_life",
	"research": "research",
	"nudge": "nudge",
}

static var cache := {}

static func texture(group: String, id: String, fallback: Texture2D = null) -> Texture2D:
	var path := "%s%s/%s.webp" % [ROOT, group, id]
	if not cache.has(path):
		cache[path] = load(path) if ResourceLoader.exists(path, "Texture2D") else null
	var asset: Texture2D = cache[path]
	return asset if asset != null else fallback

static func approved_icon(group: String, id: String) -> Texture2D:
	var asset: String = APPROVED_ICONS[group].get(id, "")
	return null if asset.is_empty() else texture("approved_icons/" + group, asset)

static func background(chapter: String) -> Texture2D:
	return texture("environment", chapter, SANCTUM)

static func image(texture_asset: Texture2D, cover := false) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture_asset
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

static func battlefield_slot(chapter: String, wave: int, wave_limit: int) -> int:
	if wave < 1:
		return -1
	if chapter == "endless":
		@warning_ignore("integer_division")
		var slot := ((wave - 1) % 40) / 10
		return slot
	if not CAMPAIGN_ENVIRONMENT_THRESHOLDS.has(chapter) or wave > wave_limit:
		return -1
	if wave == wave_limit:
		return 3
	var thresholds: Vector2i = CAMPAIGN_ENVIRONMENT_THRESHOLDS[chapter]
	if wave <= thresholds.x:
		return 0
	if wave <= thresholds.y:
		return 1
	return 2

# Art slot order follows the supplied collection. Wave selection belongs to the caller.
static func premium_battlefield_path(chapter: String, slot: int) -> String:
	var variants: Array = PREMIUM_BATTLEFIELDS.get(chapter, [])
	if slot < 0 or slot >= variants.size():
		return ""
	return PREMIUM_ROOT + "battlefields/%s.webp" % variants[slot]

static func premium_battlefield(chapter: String, slot: int) -> Texture2D:
	var path := premium_battlefield_path(chapter, slot)
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path, "Texture2D") else null

static func premium_campaign_art(chapter: String, loading := false) -> Texture2D:
	if chapter == "endless":
		return premium_battlefield(chapter, 0)
	if not CAMPAIGN_ENVIRONMENT_THRESHOLDS.has(chapter):
		return null
	return premium_texture("%s/%s.webp" % ["loading" if loading else "campaign", chapter])

static func premium_boss_portrait(boss: String) -> Texture2D:
	if boss == "eternal_pharaoh":
		return texture("animation/originals/production/enemies", "eternal_pharaoh/frames/idle/00")
	if not PREMIUM_BOSS_PORTRAITS.has(boss):
		return null
	return premium_texture("boss_portraits/%s.webp" % PREMIUM_BOSS_PORTRAITS[boss])

static func premium_reward_icon(reward: String) -> Texture2D:
	if not PREMIUM_REWARD_ICONS.has(reward):
		return null
	return premium_texture("reward_icons/%s.png" % PREMIUM_REWARD_ICONS[reward])

static func premium_texture(relative_path: String) -> Texture2D:
	var path := PREMIUM_ROOT + relative_path
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return null


static func premium_rarity_frame(rarity: String) -> Texture2D:
	var file: String = {"N": "common", "R": "rare", "SR": "sr", "SSR": "ssr", "UR": "ur"}.get(rarity, "")
	return premium_texture("rarity_frames/%s.png" % file) if not file.is_empty() else null

static func premium_reward_card(style: String) -> Texture2D:
	return premium_texture("reward_cards/%s.png" % style)

static func premium_combat_effect(effect: String) -> Texture2D:
	return premium_texture("combat_effects/%s.png" % effect)
