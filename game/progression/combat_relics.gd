extends RefCounted

const DATA := preload("res://game/data/combat_relics.json").data
const DAMAGE_OVER_TIME := ["burn", "poison"]

var equipped := {}
var events: Array[Dictionary] = []
var activations := {}
var phoenix_charges := 0
var revivals: Array[Dictionary] = []
var meteor_due := 0.0
var meteor_target := Vector2.ZERO
var meteor_warning := false
var healing_due := 0.0

const Shop := preload("res://game/progression/relic_shop.gd")

func _init(slots: Array, research: Dictionary = {}) -> void:
	for relic: Dictionary in slots:
		if relic.is_empty():
			continue
		if relic.id == "phoenix_egg":
			equipped.revive = {"id": relic.id, "value": 1.0, "delay": 1.0, "health": Shop.skill_value(relic.id, 1)}
			continue
		var id := Shop.legacy_id(relic.id)
		if Shop.DATA.relics.has(relic.id) or not DATA.relics.has(id) or (id == "phoenix_feather" and equipped.get("revive", {}).get("id") == "phoenix_egg"):
			continue
		var effect := _scaled_effect(DATA.relics[id], int(relic.level), research)
		effect.id = relic.id
		equipped[effect.type] = effect
	if equipped.has("revive"):
		phoenix_charges = int(value("revive"))
	if equipped.has("health_regeneration"):
		healing_due = float(equipped.health_regeneration.interval)
	if equipped.has("meteor"):
		meteor_due = float(equipped.meteor.interval)

func value(kind: String) -> float:
	return float(equipped[kind].value) if equipped.has(kind) else 0.0

func start(battle) -> void:
	for unit: Dictionary in battle.units:
		if not unit.friendly:
			continue
		unit.relic_shield = unit.max_hp * (value("shield") + battle.tactical.value("aegis_charm") + battle.tactical.starting_shield)
		for kind in ["damage_reduction", "attack_speed", "shield"]:
			if equipped.has(kind) or (kind == "shield" and unit.relic_shield > 0.0):
				emit(battle, kind, unit.position, unit.position)

func speed_factor(unit: Dictionary, time: float) -> float:
	var slow: float = unit.get("relic_slow", 0.0) if time < unit.get("relic_slow_until", 0.0) else 0.0
	return 1.0 - slow

func attack_bonus(unit: Dictionary, target: Dictionary, ranged: bool, battle) -> float:
	if not unit.friendly:
		return 0.0
	var bonus := 0.0
	for kind in ["ranged_damage", "low_health_damage", "execute"]:
		if not equipped.has(kind):
			continue
		var condition := ranged
		if kind == "low_health_damage":
			condition = unit.hp < unit.max_hp * equipped[kind].threshold
		elif kind == "execute":
			condition = target.hp < target.max_hp * equipped[kind].threshold
		if condition:
			bonus += value(kind)
			emit(battle, kind, unit.position, target.position)
	return bonus

func mitigate(battle, target: Dictionary, damage: float) -> float:
	if not target.friendly:
		return damage
	if equipped.has("damage_reduction"):
		damage *= 1.0 - value("damage_reduction")
		emit(battle, "damage_reduction", target.position, target.position)
	var shield: float = target.get("relic_shield", 0.0)
	if shield > 0.0:
		var absorbed := minf(shield, damage)
		target.relic_shield = shield - absorbed
		damage -= absorbed
		emit(battle, "shield", target.position, target.position, "break" if target.relic_shield <= 0.0 else "hit")
	return damage

func on_death(battle, unit: Dictionary) -> void:
	if not unit.friendly or phoenix_charges == 0 or unit.get("relic_revived", false):
		return
	phoenix_charges -= 1
	unit.relic_revived = true
	revivals.append({"unit": unit, "due": battle.elapsed + float(equipped.revive.delay)})
	activations[equipped.revive.id] = battle.elapsed

func on_attack(battle, unit: Dictionary, target: Dictionary, damage: float, actual: float, ranged: bool) -> void:
	if not unit.friendly or actual <= 0.0:
		return
	if equipped.has("life_steal"):
		var healed := _heal(unit, actual * value("life_steal") * battle.healing_factor * battle.tactical.healing_multiplier())
		if healed > 0.0:
			battle.record_healing(unit, healed)
			emit(battle, "life_steal", target.position, unit.position, "", healed)
	if target.hp > 0.0:
		for kind in DAMAGE_OVER_TIME:
			if not _proc(battle, kind):
				continue
			var effect: Dictionary = equipped[kind]
			var status_key: String = "relic_" + kind
			var prior: Dictionary = target.get(status_key, {})
			target[status_key] = {"remaining": float(effect.duration), "rate": damage * value(kind) / float(effect.duration),
				"until_number": prior.get("until_number", float(effect.tick)), "number": prior.get("number", 0.0)}
			emit(battle, kind, target.position, target.position)
		if _proc(battle, "slow"):
			target.relic_slow = value("slow") * (float(equipped.slow.boss_multiplier) if target.boss else 1.0)
			target.relic_slow_until = battle.elapsed + float(equipped.slow.duration)
			emit(battle, "slow", target.position, target.position)
	if _proc(battle, "chain_lightning"):
		_bounce(battle, target, damage, "chain_lightning", int(value("chain_lightning")) - 1)
	if ranged and _proc(battle, "ricochet"):
		_bounce(battle, target, damage, "ricochet", int(value("ricochet")))
	if _proc(battle, "explosion"):
		var radius := float(equipped.explosion.radius)
		emit(battle, "explosion", target.position, target.position, "", 0.0, radius)
		for enemy: Dictionary in _enemies(battle):
			if enemy != target and Vector2(target.position).distance_to(enemy.position) <= radius:
				battle._damage(enemy, damage * value("explosion"))

func update(battle, dt: float) -> void:
	for index in range(events.size() - 1, -1, -1):
		events[index].age += dt
		if events[index].age >= float(DATA.visuals.duration):
			events.remove_at(index)
	for index in range(revivals.size() - 1, -1, -1):
		var revival := revivals[index]
		if battle.elapsed + 0.00001 >= float(revival.due):
			var unit: Dictionary = revival.unit
			unit.hp = unit.max_hp * float(equipped.revive.health)
			unit.visual_revive_at = battle.elapsed
			unit.relic_shield = 0.0
			unit.cooldown = unit.period
			emit(battle, "revive", unit.position, unit.position, "", unit.hp)
			revivals.remove_at(index)
	if equipped.has("health_regeneration") and battle.elapsed + 0.00001 >= healing_due:
		var interval := float(equipped.health_regeneration.interval)
		var ticks := 1 + floori(maxf(0.0, battle.elapsed - healing_due) / interval)
		healing_due += interval * ticks
		for unit: Dictionary in battle.units:
			if unit.friendly and unit.hp > 0.0:
				var healed := _heal(unit, unit.max_hp * value("health_regeneration") * interval * ticks * battle.healing_factor * battle.tactical.healing_multiplier())
				if healed > 0.0:
					battle.record_healing(unit, healed)
					emit(battle, "health_regeneration", unit.position, unit.position, "", healed)
	for enemy: Dictionary in battle.units:
		if enemy.friendly or enemy.hp <= 0.0:
			continue
		for kind in DAMAGE_OVER_TIME:
			var key: String = "relic_" + kind
			if enemy.hp <= 0.0 or not enemy.has(key):
				continue
			tick_damage_over_time(battle, enemy, kind, key, dt, float(equipped[kind].tick))
	if equipped.has("meteor"):
		_update_meteor(battle)

func tick_damage_over_time(battle, enemy: Dictionary, kind: String, key: String, dt: float, tick: float, tactical_effect := false) -> void:
	var status: Dictionary = enemy[key]
	var duration := minf(dt, status.remaining)
	status.until_number -= duration
	status.remaining -= duration
	status.number += battle._damage(enemy, float(status.rate) * duration)
	if status.until_number <= 0.00001 or status.remaining <= 0.00001 or enemy.hp <= 0.0:
		emit(battle, kind, enemy.position, enemy.position, "tick", status.number, 0.0, 0, tactical_effect)
		status.number = 0.0
		status.until_number += tick
	if status.remaining <= 0.00001:
		enemy.erase(key)

func _update_meteor(battle) -> void:
	var effect: Dictionary = equipped.meteor
	if not meteor_warning and battle.elapsed + 0.00001 >= meteor_due - float(effect.warning):
		var center: Variant = meteor_center(battle, float(effect.radius))
		meteor_warning = center != null
		if meteor_warning:
			meteor_target = center
	if battle.elapsed + 0.00001 < meteor_due:
		return
	if meteor_warning:
		meteor_hit(battle, meteor_target, float(effect.radius), value("meteor"))
	meteor_due += float(effect.interval)
	meteor_warning = false

func meteor_center(battle, radius: float) -> Variant:
	var enemies := _enemies(battle)
	var center: Variant = null
	var largest := 0
	for enemy: Dictionary in enemies:
		var nearby := 0
		for other: Dictionary in enemies:
			nearby += int(Vector2(enemy.position).distance_to(other.position) <= radius)
		if nearby > largest:
			largest = nearby
			center = enemy.position
	return center

func meteor_hit(battle, center: Vector2, radius: float, fraction: float, tactical_effect := false) -> void:
	var count := 0
	var power := 0.0
	for ally: Dictionary in battle.units:
		if ally.friendly and ally.hp > 0.0:
			count += 1
			power += float(ally.attack)
	if count == 0:
		return
	emit(battle, "meteor", center, center, "impact", 0.0, radius, 0, tactical_effect)
	for enemy: Dictionary in _enemies(battle):
		if center.distance_to(enemy.position) <= radius:
			battle._damage(enemy, power / count * fraction)

func _bounce(battle, primary: Dictionary, damage: float, kind: String, count: int) -> void:
	bounce(battle, primary, damage, kind, count, equipped[kind])

func bounce(battle, primary: Dictionary, damage: float, kind: String, count: int, effect: Dictionary, tactical_effect := false) -> void:
	var visited := [primary]
	var origin: Vector2 = primary.position
	for bounce in count:
		var closest := {}
		var distance := float(effect.radius)
		for target: Dictionary in _enemies(battle):
			var gap := origin.distance_to(target.position)
			if target not in visited and gap <= distance:
				closest = target
				distance = gap
		if closest.is_empty():
			break
		battle._damage(closest, damage * float(effect.fraction))
		emit(battle, kind, origin, closest.position, "", 0.0, 0.0, bounce, tactical_effect)
		visited.append(closest)
		origin = closest.position

func _enemies(battle) -> Array:
	return battle.units.filter(func(unit): return not unit.friendly and unit.hp > 0.0)

func _proc(battle, kind: String) -> bool:
	return equipped.has(kind) and battle.relic_rng.randf() < float(equipped[kind].chance)

func _heal(unit: Dictionary, amount: float) -> float:
	var restored := minf(float(unit.max_hp - unit.hp), amount)
	unit.hp += restored
	return restored

func emit(battle, kind: String, origin: Vector2, target: Vector2, phase := "", amount := 0.0, radius := 0.0, hop := 0, tactical_effect := false, visual_target := {}) -> void:
	if not tactical_effect and equipped.has(kind):
		activations[equipped[kind].id] = battle.elapsed
	if events.size() >= int(DATA.visuals.event_limit):
		events.pop_front()
	var art := ""
	if tactical_effect:
		var key := phase if kind == "slow" else kind
		art = battle.AdvancedEffects.TACTICAL.get(key, "")
		if art == "tactical_ricochet_tracer" and origin.distance_squared_to(target) < 400.0:
			art = ""
		battle.advanced_fx.add(art, battle.elapsed, target, visual_target, origin if kind == "ricochet" else Vector2.INF)
	events.append({"kind": kind, "from": origin, "to": target, "phase": phase,
		"age": 0.0, "amount": amount, "radius": radius, "hop": hop, "assignment4": art})

func active(kind: String, battle) -> bool:
	match kind:
		"damage_reduction", "attack_speed", "health_regeneration":
			return true
		"shield":
			return battle.units.any(func(unit): return unit.hp > 0.0 and unit.get("relic_shield", 0.0) > 0.0)
		"low_health_damage":
			return battle.units.any(func(unit): return unit.friendly and unit.hp > 0.0 and unit.hp < unit.max_hp * equipped[kind].threshold)
		"burn", "poison":
			return battle.units.any(func(unit): return unit.hp > 0.0 and unit.has("relic_" + kind))
		"slow":
			return battle.units.any(func(unit): return unit.hp > 0.0 and speed_factor(unit, battle.elapsed) < 1.0)
		"revive":
			return phoenix_charges > 0 or not revivals.is_empty()
		"meteor":
			return meteor_warning
	return false

static func _scaled_effect(definition: Dictionary, level: int, research: Dictionary) -> Dictionary:
	var effect: Dictionary = definition.effect.duplicate()
	effect.value = float(effect.levels[level - 1])
	var damage_scale := 1.0 + float(research.get("relic_damage", 0.0))
	match effect.type:
		"shield":
			effect.value *= 1.0 + float(research.get("relic_shield", 0.0))
		"burn", "poison", "explosion", "meteor":
			effect.value *= damage_scale
		"chain_lightning", "ricochet":
			effect.fraction *= damage_scale
		"health_regeneration", "life_steal":
			effect.value *= (1.0 + float(research.get("relic_heal", 0.0))) * (1.0 + float(research.get("army_healing", 0.0)))
	if effect.type == "meteor":
		effect.interval *= 1.0 - float(research.get("relic_cooldown", 0.0))
	return effect

static func describe(definition: Dictionary, level: int, research: Dictionary = {}) -> String:
	var effect := _scaled_effect(definition, level, research)
	var amount := float(effect.value)
	var percent := _percent(amount)
	match effect.type:
		"burn", "poison":
			return "%s chance · %s attack damage over %ss." % [_percent(effect.chance), percent, _number(effect.duration)]
		"damage_reduction":
			return "%s less incoming damage." % percent
		"health_regeneration":
			return "Restore %s max HP per second." % percent
		"attack_speed":
			return "%s faster attacks." % percent
		"ranged_damage":
			return "%s bonus ranged damage." % percent
		"slow":
			return "%s chance · %s slow for %ss. Bosses take %s of the slow." % [_percent(effect.chance), percent, _number(effect.duration), _percent(effect.boss_multiplier)]
		"life_steal":
			return "Heal for %s of direct HP damage." % percent
		"low_health_damage":
			return "%s bonus damage below %s ally HP." % [percent, _percent(effect.threshold)]
		"execute":
			return "%s bonus damage below %s enemy HP." % [percent, _percent(effect.threshold)]
		"chain_lightning":
			return "%s chance · %d total targets. Extra targets take %s attack damage." % [_percent(effect.chance), int(amount), _percent(effect.fraction)]
		"ricochet":
			return "%s chance on ranged hit · %d extra bounces at %s attack damage." % [_percent(effect.chance), int(amount), _percent(effect.fraction)]
		"explosion":
			return "%s chance · %s attack damage to other nearby enemies." % [_percent(effect.chance), percent]
		"shield":
			return "%s max HP shield at battle start." % percent
		"revive":
			return "%d charges · Revive once per ally after %ss at %s HP." % [int(amount), _number(effect.delay), _percent(effect.health)]
		"meteor":
			return "%s average living ally attack as area damage every %ss. %ss warning." % [percent, _number(effect.interval), _number(effect.warning)]
	return definition.description

static func _percent(fraction: float) -> String:
	return _number(fraction * 100.0) + "%"

static func _number(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")
