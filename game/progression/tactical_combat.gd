extends RefCounted

const Run := preload("res://game/progression/campaign_run.gd")
const AURA_RADIUS := 150.0
const TOWER_ENTRY_RADIUS := 67.0
const BARRICADE_RADIUS := 43.0

var levels := {}
var structures: Array[Dictionary] = []
var unity_bonus := 0.0
var crossfire_bonus := 0.0
var fountain_due := 3.0

func _init(run: Run, heroes: Array[Dictionary]) -> void:
	for item: Dictionary in run.shop.state.slots:
		if item.is_empty() or not Run.Shop.DATA.relics.has(item.id):
			continue
		var id: String = item.id
		levels[id] = int(item.level)
		if not item.has("position"):
			continue
		var position := Run.DEPLOYMENT.position + Vector2(item.position[0], item.position[1]) * Run.DEPLOYMENT.size
		var hp := value(id) if id in ["decoy_dummy", "reinforced_barricade"] else 380.0
		structures.append({"id": id, "structure": true, "position": position, "hp": hp,
			"max_hp": hp, "friendly": true, "kind": "", "defense": 0.0, "boss": false, "modifiers": {}})
	var classes := {}
	var has_melee := false
	var has_ranged := false
	for hero in heroes:
		classes[hero.kind] = true
		has_melee = has_melee or hero.range <= 100.0
		has_ranged = has_ranged or hero.range > 100.0
		var hp_bonus := value("knight_manual") if hero.kind == "Knight" else (
			value("tank_manual") if hero.kind == "Tank" else 0.0)
		var hp_factor := (1.0 + hp_bonus) * (0.8 if levels.has("burning_heart") else 1.0)
		# Actors are freshly built at full health for each battle.
		hero.max_hp *= hp_factor
		hero.hp *= hp_factor
		hero.imprint_shield *= hp_factor
	if has_melee and has_ranged:
		crossfire_bonus = value("crossfire_emblem")
	unity_bonus = value("necklace_of_unity") * classes.size()
	var tower: Variant = structure("wooden_watchtower")
	var closest := TOWER_ENTRY_RADIUS
	if tower != null:
		for hero in heroes:
			var distance: float = hero.position.distance_to(tower.position)
			if hero.range > 100.0 and distance < closest:
				closest = distance
				tower.occupant = hero.slot
		for hero in heroes:
			if hero.slot == tower.get("occupant", -1):
				hero.position = tower.position
				break

func value(id: String) -> float:
	return Run.Shop.skill_value(id, levels[id]) if levels.has(id) else 0.0

func structure(id: String) -> Variant:
	for item in structures:
		if item.id == id and item.hp > 0.0:
			return item
	return null

func occupies_tower(unit: Dictionary) -> bool:
	if not unit.friendly or not unit.has("slot"):
		return false
	var tower: Variant = structure("wooden_watchtower")
	return tower != null and tower.get("occupant", -1) == unit.slot

func leave_tower() -> void:
	var tower: Variant = structure("wooden_watchtower")
	if tower != null:
		tower.erase("occupant")

func enemy_target(unit: Dictionary, hero: Dictionary) -> Dictionary:
	var decoy: Variant = structure("decoy_dummy")
	var target: Dictionary = decoy if decoy != null else hero
	if target.is_empty():
		return target
	var wall: Variant = structure("reinforced_barricade")
	if wall != null:
		var point := Geometry2D.get_closest_point_to_segment(wall.position, unit.position, target.position)
		if Vector2(wall.position).distance_to(point) <= BARRICADE_RADIUS:
			return wall
	return target

func damage_bonus(unit: Dictionary, ranged: bool) -> float:
	var bonus := unity_bonus + crossfire_bonus + value("burning_heart")
	match unit.kind:
		"Mage":
			bonus += value("mage_manual")
		"Assassin":
			bonus += value("assassin_manual")
	if ranged:
		bonus += value("longbow_string") + value("hunters_mark") + value("heavy_bowstring")
	var banner: Variant = structure("command_banner")
	if banner != null and Vector2(unit.position).distance_to(banner.position) <= AURA_RADIUS:
		bonus += value("command_banner")
	return bonus

func attack_speed_factor(unit: Dictionary) -> float:
	var factor := 1.0 + value("archer_manual") if unit.kind == "Archer" else 1.0
	if unit.range > 100.0:
		if levels.has("longbow_string"):
			factor *= 0.9
		if levels.has("heavy_bowstring"):
			factor *= 0.8
	return factor

func piercing_target(units: Array[Dictionary], origin: Vector2, primary: Dictionary) -> Dictionary:
	var direction := origin.direction_to(primary.position)
	var closest := {}
	var distance := 175.0
	for unit in units:
		if unit.friendly or unit == primary or unit.hp <= 0.0:
			continue
		var offset: Vector2 = unit.position - primary.position
		var depth := direction.dot(offset)
		if depth > 0.0 and depth < distance and absf(direction.cross(offset)) <= 44.0:
			distance = depth
			closest = unit
	return closest

func heal_event(battle, unit: Dictionary, amount: float) -> void:
	amount = minf(amount, unit.max_hp - unit.hp)
	if amount <= 0.0:
		return
	unit.hp += amount
	battle.effects.append({"from": unit.position, "to": unit.position, "heal": true, "ranged": false,
		"target": unit, "amount": roundi(amount), "age": 0.0})

func first_aid(battle, unit: Dictionary) -> void:
	if levels.has("first_aid") and unit.friendly and unit.hp > 0.0 and unit.hp < unit.max_hp * 0.25 and not unit.get("first_aid_used", false):
		unit.first_aid_used = true
		heal_event(battle, unit, unit.max_hp * value("first_aid"))

func update(battle) -> void:
	if battle.elapsed < fountain_due:
		return
	fountain_due += 3.0
	var fountain: Variant = structure("healing_fountain")
	if fountain == null:
		return
	for unit: Dictionary in battle.units:
		if unit.friendly and unit.hp > 0.0 and Vector2(unit.position).distance_to(fountain.position) <= AURA_RADIUS:
			heal_event(battle, unit, unit.max_hp * value("healing_fountain"))
