extends RefCounted

const Display := preload("res://game/components/unit_display.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const FIELD := Vector2(1240, 670)
const LIMIT := 75.0

var units: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var elapsed := 0.0
var finished := false
var victory := false
var kills := 0
var essence_kills := 0
var attempt_id := Crypto.new().generate_random_bytes(16).hex_encode()
var rng := RandomNumberGenerator.new()
var relic_rng := RandomNumberGenerator.new()
var relics: Relics
var army_guard := 0.0
var army_speed := 0.0
var army_healing := 0.0

static func formation(slot: int) -> Vector2:
	return Vector2(310 - floori(slot / 5.0) * 105 - (slot % 2) * 23, 123 + (slot % 5) * 105)

static func attack_period(hero: Dictionary) -> float:
	return float(Run.BALANCE.roles[hero["class"]].period) * 100.0 / maxf(hero.speed, 55)

func _init(run: Run, preview := false) -> void:
	relics = Relics.new([] if preview else run.shop.state.slots, run.research_snapshot.get("bonuses", {}))
	army_guard = run.bonus("army_guard")
	army_speed = run.bonus("army_speed")
	army_healing = run.bonus("army_healing")
	for slot in run.capacity:
		var hero := run.hero_at(slot)
		if hero.is_empty():
			continue
		var role: Dictionary = Run.BALANCE.roles[hero["class"]]
		var modifiers: Dictionary = hero.combat_effects
		units.append({
			"slot": slot, "friendly": true, "position": formation(slot),
			"display_name": Display.unit_name(hero), "rarity": hero.rarity,
			"max_hp": float(hero.hp), "hp": float(hero.hp),
			"attack": float(hero.attack), "defense": float(hero.defense),
			"range": float(role.range) + modifiers.get("range", 0.0), "period": attack_period(hero),
			"motion": float(role.motion) + modifiers.get("motion", 0.0), "kind": hero["class"], "role": hero.role, "critical": hero.critical,
			"cooldown": 0.25, "boss": false, "modifiers": modifiers
		})
	var milestone := run.wave_kind() != "Wave"
	var count := mini(5, 1 + floori((run.wave - 1) / 3.0))
	var scale := (1.0 + (run.wave - 1) * 0.12 + (run.stage - 1) * 0.30) * float(Run.CONFIG.difficulties[run.difficulty].power)
	var opening: Dictionary = Run.BALANCE.opening_enemy if run.stage == 1 and run.wave == 1 and run.difficulty == "Easy" else {}
	for index in count + int(milestone):
		var leader := milestone and index == count
		var boss := leader and run.wave_kind() == "Boss"
		var elite := milestone and index == 0
		var ranged := not leader and index % 3 == 2
		var hp := (float(opening.get("hp", 190.0)) if not leader else (690.0 if boss else 460.0)) * scale
		units.append({
			"slot": index, "friendly": false,
			"position": Vector2(955 + (index % 2) * 105, 340 + (index - (count - 1) * 0.5) * 81),
			"max_hp": hp, "hp": hp, "attack": (float(opening.get("attack", 26.0)) if not leader else 48.0) * scale,
			"defense": float(opening.get("defense", 19.0)) * scale, "range": 280.0 if ranged else 66.0,
			"period": 1.22, "motion": 125.0, "kind": "Mage" if ranged else "Knight",
			"critical": 0, "cooldown": 0.32, "boss": leader, "modifiers": {},
			"elite": elite, "essence_reward": run.enemy_essence(leader, elite)
		})
	relics.start(self)

func advance(dt: float) -> void:
	if finished:
		return
	elapsed += dt
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += dt
		if effects[index].age >= 0.7:
			effects.remove_at(index)
	if not relics.equipped.is_empty():
		relics.update(self, dt)
	if elapsed - dt < LIMIT:
		for unit in units:
			if unit.hp <= 0:
				continue
			var speed := relics.speed_factor(unit, elapsed)
			var attack_speed := 1.0 + relics.value("attack_speed") + army_speed if unit.friendly else 1.0
			unit.cooldown -= dt * speed * attack_speed
			_act(unit, dt * speed)
	var allies := units.any(func(unit): return unit.friendly and unit.hp > 0)
	var foes := units.any(func(unit): return not unit.friendly and unit.hp > 0)
	finished = (not allies or not foes or elapsed >= LIMIT) and relics.revivals.is_empty()
	victory = finished and allies and not foes

func _act(unit: Dictionary, dt: float) -> void:
	var target := {}
	var healing := false
	if unit.kind == "Healer":
		target = _target(unit, true)
		healing = not target.is_empty()
	if target.is_empty():
		target = _target(unit, false)
	if target.is_empty():
		return
	var origin: Vector2 = unit.position
	var end: Vector2 = target.position
	if origin.distance_to(end) > float(unit.range):
		var movement := origin.direction_to(end)
		for ally in units:
			if ally == unit or ally.friendly != unit.friendly or ally.hp <= 0:
				continue
			var offset := origin - Vector2(ally.position)
			var distance := offset.length()
			if distance > 0.01 and distance < 66:
				movement += offset.normalized() * ((66 - distance) / 66.0) * 0.8
		unit.position = (origin + movement.limit_length() * float(unit.motion) * dt).clamp(
			Vector2(70, 92), FIELD - Vector2(70, 74))
		return
	if unit.cooldown > 0:
		return
	unit.cooldown = unit.period
	if unit.friendly and relics.equipped.has("attack_speed"):
		relics.emit(self, "attack_speed", origin, end, "trail")
	var amount := 0.0
	var ranged: bool = unit.range > 100
	if healing:
		amount = minf(target.max_hp - target.hp, float(unit.attack) * 0.70 * (1.0 + unit.modifiers.get("heal", 0.0)) * (1.0 + (army_healing if unit.friendly else 0.0)))
		target.hp += amount
	else:
		var critical := rng.randf() * 100.0 < float(unit.critical)
		var attack: float = float(unit.attack) * (1.5 if critical else 1.0) * (1.0 + unit.modifiers.get("strike", 0.0))
		if unit.kind == "Healer":
			attack *= 0.58
		var armor := float(target.defense) * (0.45 if unit.kind == "Mage" else 1.0)
		amount = maxf(1.0, attack * 100.0 / (100.0 + armor))
		amount *= 1.0 - clampf(target.modifiers.get("guard", 0.0), 0.0, 0.95)
		amount *= 1.0 + relics.attack_bonus(unit, target, ranged, self)
		var actual := _damage(target, amount)
		relics.on_attack(self, unit, target, amount, actual, ranged)
		var chain: float = unit.modifiers.get("chain", 0.0)
		if chain > 0:
			_chain(target, end, amount * chain)
		var push: float = unit.modifiers.get("push", 0.0)
		if push > 0 and target.hp > 0:
			target.position = (end + origin.direction_to(end) * push).clamp(Vector2(70, 92), FIELD - Vector2(70, 74))
	effects.append({"from": origin, "to": end, "amount": roundi(amount), "heal": healing,
		"ranged": ranged, "age": 0.0})

func _damage(target: Dictionary, amount: float) -> float:
	if target.hp <= 0 or amount <= 0:
		return 0.0
	var actual := minf(float(target.hp), relics.mitigate(self, target, amount * (1.0 - army_guard if target.friendly else 1.0)))
	target.hp -= actual
	if target.hp <= 0:
		if target.friendly:
			relics.on_death(self, target)
		elif not target.get("rewarded", false):
			target.rewarded = true
			kills += 1
			essence_kills += int(target.essence_reward)
	return actual

func _chain(primary: Dictionary, origin: Vector2, amount: float) -> void:
	var closest := {}
	var distance := float(Run.Growth.DATA.chain_radius)
	for other in units:
		if other == primary or other.friendly != primary.friendly or other.hp <= 0:
			continue
		var gap := origin.distance_to(other.position)
		if gap <= distance:
			closest = other
			distance = gap
	if closest.is_empty():
		return
	_damage(closest, amount)
	effects.append({"from": origin, "to": closest.position, "amount": roundi(amount),
		"heal": false, "ranged": true, "age": 0.0})

func _target(unit: Dictionary, healing: bool) -> Dictionary:
	var closest := {}
	var best := INF
	for other in units:
		if other.hp <= 0 or (other.friendly == unit.friendly) != healing:
			continue
		if healing and other.hp >= other.max_hp * 0.85:
			continue
		var distance: float = unit.position.distance_to(other.position)
		if not healing and other.kind == "Tank":
			distance *= 0.78
		if distance < best:
			best = distance
			closest = other
	return closest

func survivors() -> Dictionary:
	var ratios := {}
	for unit in units:
		if unit.friendly and unit.hp > 0:
			ratios[unit.slot] = float(unit.hp) / float(unit.max_hp)
	return ratios
