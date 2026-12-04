extends RefCounted

const Run := preload("res://game/progression/campaign_run.gd")
const AURA_RADIUS := 150.0
const COMMAND_INTERVAL := 3.0
# Endpoints follow the V2 timber feet on the projected combat plane.
const BARRICADE_NEAR_FOOT := Vector2(-85, 12)
const BARRICADE_FAR_FOOT := Vector2(83, -68)
const BARRICADE_RADIUS := 22.0
const NEW_STRUCTURES := ["arcane_circle", "guardian_totem", "guardian_golem", "astral_rift"]
const TRANSFER_RADIUS := 150.0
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
var command_due := 0.0
var command_slot := -1
var meteor_due := 10.0
var meteor_target: Variant = null
var scepter_due := 12.0
var rng := RandomNumberGenerator.new()
var advanced_effects := false
var starting_shield := 0.0
var satchel_bonus := ""
var stoneheart_used := false
var blades_due := 5.0
var golem_due := 2.0

func _init(run: Run, heroes: Array[Dictionary]) -> void:
	var army_health := 0.0
	for hero: Dictionary in heroes:
		army_health += float(hero.max_hp)
	var reinforcement := maxf(0.0, army_health / maxi(1, heroes.size()) - 900.0) * 0.22
	for item: Dictionary in run.shop.state.slots:
		if item.is_empty() or not Run.Shop.DATA.relics.has(item.id):
			continue
		var id: String = item.id
		levels[id] = int(item.level)
		if structure(id) != null or (not Run.FIXED_STRUCTURES.has(id) and not item.has("position")):
			continue
		var position: Vector2 = Run.FIXED_STRUCTURES.get(id, Vector2.ZERO)
		if not Run.FIXED_STRUCTURES.has(id):
			position = Run.DEPLOYMENT.position + Vector2(item.position[0], item.position[1]) * Run.DEPLOYMENT.size
		var hp := value(id) + reinforcement if id in ["decoy_dummy", "reinforced_barricade"] else 380.0
		if id in NEW_STRUCTURES:
			hp = float(Run.Shop.DATA.relics[id].structure_hp[int(item.level) - 1])
		structures.append({"id": id, "structure": true, "position": position, "hp": hp,
			"max_hp": hp, "friendly": true, "kind": "", "defense": 0.0, "boss": false, "modifiers": {}})
	rng.seed = hash(run.battle_seed + ":tactical")
	if levels.has("merchants_satchel"):
		var choices := ["damage", "speed", "guard", "healing"]
		satchel_bonus = choices[absi(hash(run.battle_seed + ":satchel")) % choices.size()]
	if heroes.size() <= 3:
		starting_shield = value("last_stand")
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
	if tower != null:
		var slot := run.watchtower_slot()
		for hero in heroes:
			if hero.slot == slot:
				tower.occupant = slot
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
	if not unit.has("slot") or unit.get("friendly", false) != true or unit.get("kind") != "Archer":
		return false
	var tower: Variant = structure("wooden_watchtower")
	return tower != null and tower.get("occupant", -1) == unit.slot

func enemy_target(unit: Dictionary, hero: Dictionary) -> Dictionary:
	var decoy: Variant = structure("decoy_dummy")
	var target: Dictionary = decoy if decoy != null else hero
	if target.is_empty():
		return target
	var wall: Variant = structure("reinforced_barricade")
	if wall != null:
		var center: Vector2 = wall.position
		var closest := Geometry2D.get_closest_points_between_segments(
			unit.position, target.position, center + BARRICADE_NEAR_FOOT, center + BARRICADE_FAR_FOOT)
		if closest[0].distance_squared_to(closest[1]) <= BARRICADE_RADIUS * BARRICADE_RADIUS:
			return wall
	if decoy != null:
		return target
	var best := Vector2(unit.position).distance_squared_to(target.position)
	var prefer_structure := occupies_tower(hero)
	for candidate: Dictionary in structures:
		if candidate.hp <= 0 or candidate.id not in NEW_STRUCTURES:
			continue
		var distance := Vector2(unit.position).distance_squared_to(candidate.position)
		if prefer_structure or distance < best:
			prefer_structure = false
			best = distance
			target = candidate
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

func attack_speed_factor(unit: Dictionary, time := 0.0) -> float:
	var factor := 1.0 + value("archer_manual") if unit.kind == "Archer" else 1.0
	if unit.range > 100.0:
		if levels.has("longbow_string"):
			factor *= 0.9
		if levels.has("heavy_bowstring"):
			factor *= 0.8
	var bonus := (value("war_drum") if time < 10.0 else 0.0) + (0.12 if satchel_bonus == "speed" else 0.0)
	if unit.kind == "Mage" and _in_aura("arcane_circle", unit):
		bonus += value("arcane_circle")
	if _in_aura("astral_rift", unit):
		bonus += 0.10
	if time < unit.get("reaper_until", 0.0):
		bonus += value("reaper_hourglass")
	return factor * (1.0 + bonus)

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
	amount = minf(amount * healing_multiplier(), unit.max_hp - unit.hp)
	if amount <= 0.0:
		return
	unit.hp += amount
	battle.record_healing(unit, amount)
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

func command_target(unit: Dictionary, units: Array[Dictionary]) -> Dictionary:
	if command_slot < 0 or not _in_aura("command_banner", unit):
		return {}
	for enemy in units:
		if not enemy.friendly and enemy.hp > 0.0 and enemy.slot == command_slot:
			return enemy
	return {}

func _update_command(battle) -> void:
	if not levels.has("command_banner") or battle.elapsed < command_due:
		return
	command_due = battle.elapsed + COMMAND_INTERVAL
	command_slot = -1
	if structure("command_banner") == null:
		return
	var foremost := INF
	for enemy: Dictionary in battle.units:
		if not enemy.friendly and enemy.hp > 0.0 and enemy.position.x < foremost:
			foremost = enemy.position.x
			command_slot = enemy.slot

func update(battle, dt := 1.0 / 60.0) -> void:
	_update_fountain(battle)
	_update_command(battle)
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
	if levels.has("guardian_blades") and battle.elapsed >= blades_due:
		blades_due += 5.0
		_guardian_blades(battle)
	if levels.has("guardian_golem") and battle.elapsed >= golem_due:
		golem_due += 2.0
		var golem: Variant = structure("guardian_golem")
		if golem != null:
			_secondary(battle, golem.position, _nearest(battle.units, golem.position, true, 150.0), _average_attack(battle) * value("guardian_golem"))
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

func _in_aura(id: String, unit: Dictionary) -> bool:
	if not levels.has(id):
		return false
	var placed: Variant = structure(id)
	return placed != null and Vector2(placed.position).distance_squared_to(unit.position) <= AURA_RADIUS * AURA_RADIUS

func _nearest(units: Array[Dictionary], origin: Vector2, enemies: bool, radius: float,
		exclude: Dictionary = {}, second_exclude: Dictionary = {}) -> Dictionary:
	var closest := {}
	var limit := radius * radius
	for candidate: Dictionary in units:
		if candidate.friendly == enemies or candidate.hp <= 0.0 or is_same(candidate, exclude) or is_same(candidate, second_exclude):
			continue
		var distance := origin.distance_squared_to(candidate.position)
		if distance <= limit and (closest.is_empty() or distance < limit):
			closest = candidate
			limit = distance
	return closest

func _average_attack(battle) -> float:
	var total := 0.0
	var count := 0
	for unit: Dictionary in battle.units:
		if unit.friendly and unit.hp > 0.0:
			total += float(unit.attack)
			count += 1
	return total / maxi(1, count)

func _secondary(battle, origin: Vector2, target: Dictionary, damage: float) -> void:
	if target.is_empty() or damage <= 0.0:
		return
	battle._damage(target, damage)
	battle.relics.emit(battle, "ricochet", origin, target.position, "", 0.0, 0.0, 0, true)

func primary_bonus(unit: Dictionary, target: Dictionary, elapsed: float) -> float:
	if target.friendly or target.get("structure", false):
		return 0.0
	var bonus := (0.12 if satchel_bonus == "damage" else 0.0) + (
		value("astral_rift") if _in_aura("astral_rift", unit) else 0.0)
	if unit.hp < unit.max_hp * 0.5:
		bonus += value("vengeance_thorn")
	if levels.has("scatter_lens"):
		var prior: int = unit.get("scatter_target", -1)
		unit.scatter_target = target.slot
		if prior >= 0 and prior != target.slot and elapsed >= unit.get("scatter_ready", 0.0):
			unit.scatter_ready = elapsed + 3.0
			bonus += value("scatter_lens")
	if levels.has("infernal_strike") and int(unit.attack_count) % 5 == 0:
		bonus += value("infernal_strike")
	return bonus

func primary_followup(battle, unit: Dictionary, target: Dictionary, amount: float, ranged: bool) -> void:
	if target.friendly or target.get("structure", false):
		return
	if unit.kind == "Mage" and levels.has("branching_rune") and rng.randf() < value("branching_rune"):
		_secondary(battle, target.position, _nearest(battle.units, target.position, true, 150.0, target), amount * 0.40)
	if not ranged and levels.has("gale_blade"):
		unit.gale_count = int(unit.get("gale_count", 0)) + 1
		if int(unit.gale_count) % 5 == 0:
			_secondary(battle, unit.position, _nearest(battle.units, unit.position, true, 180.0, target), amount * value("gale_blade"))

func on_enemy_death(battle, target: Dictionary, attacker: Variant, excess: float, primary_amount: float) -> void:
	if levels.has("venom_mushroom"):
		var poison: Dictionary = target.get("tactical_poison", {})
		if not poison.is_empty() and not poison.get("transferred", false) and float(poison.remaining) > 0.0:
			var recipient := _nearest(battle.units, target.position, true, TRANSFER_RADIUS)
			if not recipient.is_empty():
				var existing: Dictionary = recipient.get("tactical_poison", {})
				var rate: float = poison.rate * value("venom_mushroom")
				if existing.is_empty() or rate * float(poison.remaining) > float(existing.rate) * float(existing.remaining):
					recipient.tactical_poison = {"remaining": poison.remaining, "rate": rate,
						"until_number": 0.5, "number": 0.0, "transferred": true}
					battle.relics.emit(battle, "poison", target.position, recipient.position, "", 0.0, 0.0, 0, true)
		target.erase("tactical_poison")
	if attacker == null or not attacker.friendly or attacker.hp <= 0.0:
		return
	if levels.has("reaper_hourglass"):
		attacker.reaper_until = battle.elapsed + 4.0
	if excess > 0.0 and levels.has("ricochet_crystal"):
		var recipient := _nearest(battle.units, target.position, true, TRANSFER_RADIUS)
		_secondary(battle, target.position, recipient, minf(excess * value("ricochet_crystal"), primary_amount * 0.5))

func shield_break(battle, unit: Dictionary, broken: float) -> void:
	if broken <= 0.0 or unit.get("aegis_transferred", false):
		return
	var recipient := _nearest(battle.units, unit.position, false, TRANSFER_RADIUS, unit)
	if recipient.is_empty():
		return
	unit.aegis_transferred = true
	var amount := minf(float(recipient.max_hp) * 0.08, broken * value("shattered_aegis"))
	recipient.transferred_shield = maxf(recipient.get("transferred_shield", 0.0), amount)
	battle.relics.emit(battle, "shield", unit.position, recipient.position, "", 0.0, 0.0, 0, true)

func guard_multiplier(unit: Dictionary, elapsed: float, area: bool) -> float:
	var factor := 0.9 if satchel_bonus == "guard" else 1.0
	if elapsed < 8.0 and levels.has("guardians_charge") and unit.kind in ["Knight", "Tank"]:
		factor *= 0.85
	if area:
		factor *= 1.0 - value("infernal_barrier")
	if _in_aura("guardian_totem", unit):
		factor *= 1.0 - value("guardian_totem")
	return factor

func stop_lethal(battle, target: Dictionary, amount: float) -> float:
	if stoneheart_used or not levels.has("stoneheart_helm") or amount < target.hp or target.hp <= 0.0:
		return amount
	stoneheart_used = true
	target.hp = maxf(target.hp, 1.0)
	target.relic_shield += target.max_hp * value("stoneheart_helm")
	battle.relics.emit(battle, "shield", target.position, target.position, "", 0.0, 0.0, 0, true)
	return target.hp - 1.0

func retaliate(battle, unit: Dictionary, attacker: Variant, actual: float) -> void:
	if not levels.has("retaliation_sigil") or attacker == null or attacker.friendly or attacker.hp <= 0.0 or actual <= 0.0:
		return
	if battle.elapsed < unit.get("retaliation_ready", 0.0):
		return
	unit.retaliation_ready = battle.elapsed + 4.0
	_secondary(battle, unit.position, attacker, minf(actual * value("retaliation_sigil"), float(unit.attack) * 0.5))

func cleanse(battle, unit: Dictionary) -> void:
	if not levels.has("purification_fruit") or unit.get("purification_used", false):
		return
	# Only these harmful timed statuses currently reach allies.
	for key: String in ["chilled_until", "weakened_until"]:
		if unit.get(key, 0.0) > battle.elapsed:
			unit.erase(key)
			unit.purification_used = true
			battle.relics.emit(battle, "health_regeneration", unit.position, unit.position, "", 0.0, 0.0, 0, true)
			return

func _guardian_blades(battle) -> void:
	var anchor := {}
	var distance := INF
	for ally: Dictionary in battle.units:
		if not ally.friendly or ally.hp <= 0.0:
			continue
		var enemy := _nearest(battle.units, ally.position, true, 180.0)
		if not enemy.is_empty():
			var gap := Vector2(ally.position).distance_squared_to(enemy.position)
			if gap < distance:
				anchor = ally
				distance = gap
	if anchor.is_empty():
		return
	var first := _nearest(battle.units, anchor.position, true, 180.0)
	var second := _nearest(battle.units, anchor.position, true, 180.0, first)
	var damage := _average_attack(battle) * value("guardian_blades")
	_secondary(battle, anchor.position, first, damage)
	_secondary(battle, anchor.position, second, damage)

func deploy_assassin(units: Array[Dictionary], bounds: Rect2) -> void:
	if not levels.has("shadow_tunnel"):
		return
	var assassin := {}
	var enemy_x := -INF
	for unit: Dictionary in units:
		if not unit.friendly:
			enemy_x = maxf(enemy_x, unit.position.x)
		elif unit.kind == "Assassin" and unit.hp > 0.0 and (assassin.is_empty() or unit.attack > assassin.attack):
			assassin = unit
	if assassin.is_empty() or enemy_x == -INF:
		return
	var x := clampf(enemy_x + 65.0, bounds.position.x, bounds.end.x)
	if x - enemy_x < 40.0:
		return
	for offset in [0.0, -70.0, 70.0, -140.0, 140.0, -210.0, 210.0]:
		var point := Vector2(x, clampf(assassin.position.y + offset, bounds.position.y, bounds.end.y))
		if units.any(func(unit): return unit.hp > 0.0 and point.distance_squared_to(unit.position) < 2304.0):
			continue
		if structures.any(func(item): return item.hp > 0.0 and point.distance_squared_to(item.position) < 2304.0):
			continue
		assassin.position = point
		return

func healing_multiplier() -> float:
	return 1.15 if satchel_bonus == "healing" else 1.0
