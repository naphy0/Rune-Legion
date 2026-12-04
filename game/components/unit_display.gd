extends RefCounted

const RARITIES := {
	"N": ["Common", "#dedee8"],
	"R": ["Rare", "#3eabff"],
	"SR": ["Super Rare", "#bd6fff"],
	"SSR": ["SSR", "#ffd052"],
	"UR": ["Ultra Rare", "#ff4b52"],
	"Special": ["Special", "#efb2ff"]
}

static func unit_name(hero: Dictionary) -> String:
	return hero.get("subclass", hero["class"])

static func rarity_label(rarity: String) -> String:
	var title: String = RARITIES[rarity][0]
	return title if title == rarity else "%s (%s)" % [title, rarity]

static func chance(basis_points: int) -> String:
	return ("%.2f" % (basis_points / 100.0)).rstrip("0").rstrip(".") + "%"
