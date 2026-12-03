extends RefCounted

const Run := preload("res://game/progression/campaign_run.gd")
const AURA_RADIUS := 150.0
const TOWER_ENTRY_RADIUS := 67.0
const BARRICADE_RADIUS := 43.0
const METEOR_RADIUS := 120.0
const METEOR_WARNING := 1.0
const MOVEMENT_SLOW_IMMUNITY := 1.0
const DOTS := {"poison": ["venom_fang", 4.0], "burn": ["burning_blade", 3.0]}
const BOUNCE := {"radius": 190.0, "fraction": 0.4}

var levels := {}
var structures: Array[Dictionary] = []
var unity_bonus := 0.0
var crossfire_bonus := 0.0
var fountain_due := 3.0
var meteor_due := 10.0
var meteor_target: Variant = null
var scepter_due := 12.0
var rng := RandomNumberGenerator.new()
var advanced_effects := false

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
	rng.seed = hash(run.battle_seed + ":tactical")
	advanced_effects = levels.has("venom_fang") or levels.has("burning_blade") or levels.has("overflowing_chalice")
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

func _update_fountain(battle) -> void:
	if battle.elapsed < fountain_due:
		return
	fountain_due += 3.0
	var fountain: Variant = structure("healing_fountain")
	if fountain == null:
		return
	for unit: Dictionary in battle.units:
		if unit.friendly and unit.hp > 0.0 and Vector2(unit.position).distance_to(fountain.position) <= AURA_RADIUS:
			heal_event(battle, unit, unit.max_hp * value("healing_fountain"))

func enemy_damage_bonus(target: Dictionary) -> float:
	var base_motion: float = Run.Campaign.DATA.archetypes.warrior.get("motion", 125.0)
	var fast := float(target.get("definition", {}).get("motion", base_motion)) > base_motion
	return (value("pursuit_rune") if fast else 0.0) + (value("siege_hammer") if target.boss else 0.0)

func on_primary_hit(battle, target: Dictionary, attack: float, damage: float, ranged: bool) -> void:
	if target.friendly or target.get("structure", false):
		return
	if target.hp > 0.0:
		for kind: String in DOTS:
			var spec: Array = DOTS[kind]
			if not levels.has(spec[0]):
				continue
			var duration: float = spec[1]
			var key := "tactical_" + kind
			var previous: Dictionary = target.get(key, {})
			target[key] = {"remaining": duration, "rate": attack * value(spec[0]) / duration,
				"until_number": previous.get("until_number", 0.5), "number": previous.get("number", 0.0)}
			if previous.is_empty():
				battle.relics.emit(battle, kind, target.position, target.position, "", 0.0, 0.0, 0, true)
		if (levels.has("frost_trap") or levels.has("glacial_net")) and battle.elapsed >= target.get("tactical_slow_ready", 0.0):
			target.tactical_slow_until = battle.elapsed + 2.0
			target.tactical_slow_ready = target.tactical_slow_until + MOVEMENT_SLOW_IMMUNITY
			battle.relics.emit(battle, "slow", target.position, target.position, "", 0.0, 0.0, 0, true)
	if ranged and levels.has("ricochet_lens") and rng.randf() < value("ricochet_lens"):
		battle.relics.bounce(battle, target, damage, "ricochet", 1, BOUNCE, true)

func slow_factor(unit: Dictionary, time: float, movement: bool) -> float:
	if time >= unit.get("tactical_slow_until", 0.0):
		return 1.0
	var slow := value("glacial_net")
	if movement:
		slow = maxf(slow, value("frost_trap"))
	return 1.0 - slow * (0.5 if unit.boss else 1.0)

func after_damage(battle, unit: Dictionary, previous_hp: float) -> void:
	if not unit.friendly or not levels.has("escape_mantle") or unit.get("escape_mantle_used", false):
		return
	var threshold: float = unit.max_hp * 0.25
	if previous_hp >= threshold and unit.hp < threshold:
		unit.escape_mantle_used = true
		unit.relic_shield += unit.max_hp * value("escape_mantle")
		battle.relics.emit(battle, "shield", unit.position, unit.position, "", 0.0, 0.0, 0, true)

func overheal(battle, unit: Dictionary, excess: float) -> void:
	if excess <= 0.0 or not levels.has("overflowing_chalice"):
		return
	unit.chalice_shield = minf(unit.max_hp * 0.10, excess * value("overflowing_chalice"))
	unit.chalice_until = battle.elapsed + 5.0
	battle.relics.emit(battle, "shield", unit.position, unit.position, "", 0.0, 0.0, 0, true)

func update(battle, dt := 1.0 / 60.0) -> void:
	_update_fountain(battle)
	if advanced_effects:
		for unit: Dictionary in battle.units:
			if unit.friendly:
				if battle.elapsed >= unit.get("chalice_until", INF):
					unit.erase("chalice_shield")
					unit.erase("chalice_until")
				continue
			for kind: String in DOTS:
				var key := "tactical_" + kind
				if unit.hp > 0.0 and unit.has(key):
					battle.relics.tick_damage_over_time(battle, unit, kind, key, dt, 0.5, true)
	if levels.has("meteor_stone"):
		if meteor_target == null and battle.elapsed >= meteor_due - METEOR_WARNING:
			meteor_target = battle.relics.meteor_center(battle, METEOR_RADIUS)
		if battle.elapsed >= meteor_due:
			if meteor_target != null:
				battle.relics.meteor_hit(battle, meteor_target, METEOR_RADIUS, value("meteor_stone"), true)
			meteor_due += 10.0
			meteor_target = null
	if levels.has("frozen_scepter") and battle.elapsed >= scepter_due:
		scepter_due += 12.0
		_freeze_frontline(battle)

func _freeze_frontline(battle) -> void:
	var frontline := {}
	var best := INF
	for ally: Dictionary in battle.units:
		if not ally.friendly or ally.hp <= 0.0 or ally.kind not in ["Knight", "Tank"]:
			continue
		for enemy: Dictionary in battle.units:
			if enemy.friendly or enemy.hp <= 0.0:
				continue
			var distance := Vector2(ally.position).distance_squared_to(enemy.position)
			if distance < best:
				best = distance
				frontline = ally
	if frontline.is_empty():
		return
	for enemy: Dictionary in battle.units:
		if enemy.friendly or enemy.hp <= 0.0 or Vector2(enemy.position).distance_squared_to(frontline.position) > 22500.0:
			continue
		var until: float = battle.elapsed + (0.25 if enemy.boss else 1.0)
		enemy.freeze_until = maxf(enemy.get("freeze_until", 0.0), until)
		battle.relics.emit(battle, "slow", frontline.position, enemy.position, "", 0.0, 0.0, 0, true)
