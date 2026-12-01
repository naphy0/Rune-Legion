extends RefCounted

const CombatAnimation := preload("res://game/components/combat_animation.gd")

const Display := preload("res://game/components/unit_display.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const FIELD := Vector2(1240, 670)
const LIMIT := 75.0

var units: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var skill_events: Array[Dictionary] = []
const SKILL_FEEDBACK_TIME := 0.9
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
var enemy_speed := 0.0
var enemy_magic := 0.0
var healing_factor := 1.0
var ability_events: Array[Dictionary] = []
var reinforcements: Array[Dictionary] = []

static func formation(slot: int) -> Vector2:
	return Run.default_deployment(slot)

static func attack_period(hero: Dictionary) -> float:
	return float(Run.BALANCE.roles[hero["class"]].period) * 100.0 / maxf(hero.speed, 55)

func _init(run: Run, preview := false) -> void:
	relics = Relics.new([] if preview else run.shop.state.slots, run.research_snapshot.get("bonuses", {}))
	army_guard = run.bonus("army_guard")
	army_speed = run.bonus("army_speed")
	army_healing = run.bonus("army_healing")
	healing_factor = 1.0 + run.modifier("healing")
	enemy_speed = run.modifier("speed")
	enemy_magic = run.modifier("magic")
	if not run.battle_id.is_empty():
		attempt_id = run.battle_id
		rng.seed = int(run.battle_seed)
		relic_rng.seed = hash(run.battle_seed + ":relic")
	for slot in run.capacity:
		var hero := run.hero_at(slot)
		if hero.is_empty():
			continue
		var role: Dictionary = Run.BALANCE.roles[hero["class"]]
		var modifiers: Dictionary = hero.combat_effects
		units.append({
			"slot": slot, "friendly": true, "position": run.deployment_position(slot),
			"display_name": Display.unit_name(hero), "rarity": hero.rarity, "visual_stage": hero.visual_stage,
			"max_hp": float(hero.hp), "hp": float(hero.hp),
			"attack": float(hero.attack), "defense": float(hero.defense),
			"range": float(role.range) + modifiers.get("range", 0.0), "period": attack_period(hero),
			"motion": float(role.motion) + modifiers.get("motion", 0.0), "kind": hero["class"], "role": hero.role, "critical": hero.critical,
			"cooldown": 0.25, "boss": false, "modifiers": modifiers, "unit_skills": hero.unit_skills
		})
	if not run.chapter_id.is_empty():
		_build_encounter(run)
	else:
		_build_legacy_encounter(run)
	relics.start(self)

func _build_legacy_encounter(run: Run) -> void:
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

func _build_encounter(run: Run) -> void:
	var data := Run.Campaign.DATA
	var endless := run.chapter_id == Run.Campaign.ENDLESS
	var chapter: Dictionary = data.chapters[Run.Campaign.CHAPTERS[-1] if endless else run.chapter_id]
	var mode: Dictionary = data.difficulties[run.difficulty]
	var growth: float = data.endless_growth if endless else data.wave_growth
	var scale := float(chapter.power) * (1.0 + (run.wave - 1) * growth)
	var roster: Array = chapter.enemies
	if endless:
		roster = data.archetypes.keys()
	var kind := run.wave_kind()
	var boss := kind in ["Judgment", "Final Boss"]
	var count := mini(6, 1 + floori((run.wave - 1) / 4.0))
	var opening: Dictionary = Run.BALANCE.opening_enemy if run.chapter_id == Run.Campaign.CHAPTERS[0] and run.wave == 1 else {}
	var armor := 1.0 + run.modifier("defense")
	for index in count + int(boss):
		var leader := boss and index == count
		var elite := kind == "Elite" and index == 0
		var id: String = roster[(run.wave - 1 + index * 2) % roster.size()]
		var art_id: String = id
		if leader:
			art_id = chapter.boss if kind == "Final Boss" else "judgment"
		var definition: Dictionary = run.boss_definition() if leader else data.archetypes[id]
		var rank_hp := (4.0 if kind == "Final Boss" else 2.7) if leader else (1.7 if elite else 1.0)
		var rank_damage := 1.7 if leader else (1.3 if elite else 1.0)
		var position := Vector2(955 + (index % 2) * 105, 340 + (index - (count - 1) * 0.5) * 74)
		units.append(_enemy(definition, index, position,
			float(opening.get("hp", 160)) * scale * rank_hp * mode.hp,
			float(opening.get("attack", 24)) * scale * rank_damage * mode.damage,
			float(opening.get("defense", 17)) * scale * armor,
			run.enemy_essence(leader, elite), leader, elite, art_id))

func _enemy(definition: Dictionary, slot: int, position: Vector2, hp: float,
		attack: float, defense: float, reward: int, boss := false, elite := false, art_id := "warrior") -> Dictionary:
	hp *= float(definition.get("hp", 1.0))
	return {
		"slot": slot, "friendly": false, "position": position, "display_name": definition.name,
		"kind": definition.kind, "max_hp": hp, "hp": hp, "attack": attack,
		"defense": defense * float(definition.get("armor", 1.0)), "range": definition.get("range", 66.0),
		"period": definition.get("period", 1.22), "motion": definition.get("motion", 125.0),
		"critical": 0, "cooldown": 0.32, "modifiers": {}, "boss": boss, "elite": elite,
		"essence_reward": reward, "rewarded": reward == 0, "definition": definition, "art_id": art_id,
		"ability_due": 4.0 + slot * 0.55
	}

func _enemy_ability(unit: Dictionary) -> void:
	var definition: Dictionary = unit.get("definition", {})
	var ability: String = definition.get("ability", "")
	if ability.is_empty():
		return
	var limit: int = int(definition.get("uses", 100))
	if int(unit.get("ability_uses", 0)) >= limit:
		return
	var pending_ability: Dictionary = unit.get("ability_warning", {})
	if not pending_ability.is_empty():
		if elapsed >= pending_ability.due:
			unit.erase("ability_warning")
			unit.ability_uses = int(unit.get("ability_uses", 0)) + 1
			unit.ability_due = elapsed + float(definition.interval)
			_cast(unit, pending_ability)
		return
	var phase := 0
	if ability == "phase":
		var ratio: float = unit.hp / unit.max_hp
		phase = 2 if ratio <= 0.35 else (1 if ratio <= 0.70 else 0)
	if elapsed < float(unit.ability_due) and phase == int(unit.get("phase", 0)):
		return
	var target := _target(unit, false)
	if target.is_empty():
		return
	unit.phase = phase
	var names := {"summon": "Call reinforcements", "area": "Arcane burst", "shield": "Raise barrier",
		"revive": "Raise fallen", "regrow": "Forest regrowth", "curse": "Royal curse", "sandstorm": "Sandstorm",
		"freeze": "Glacial breath", "phase": ["Abyssal guard", "Abyssal shockwave", "Abyssal fury"][phase]}
	var radius := 0.0
	if ability in ["area", "curse", "sandstorm", "freeze"] or (ability == "phase" and phase > 0):
		radius = 145.0 if ability == "area" else 210.0
	var notice := {"ability": ability, "text": names[ability], "unit": unit, "phase": phase,
		"point": target.position if radius > 0 else unit.position, "radius": radius, "due": elapsed + 0.9}
	# The event holds the caster for rendering; the caster's warning holds only cast data.
	unit.ability_warning = notice.duplicate()
	unit.ability_warning.erase("unit")
	CombatAnimation.aim(unit, Vector2(unit.position).direction_to(target.position))
	ability_events.append(notice)

func _cast(unit: Dictionary, cast: Dictionary) -> void:
	unit.visual_cast_at = elapsed
	match cast.ability:
		"summon", "regrow", "curse":
			if cast.ability == "regrow":
				unit.hp = minf(unit.max_hp, unit.hp + unit.max_hp * 0.13)
			_summon_enemy(unit)
		"shield", "sandstorm":
			_shield_enemy(unit)
		"revive":
			for other in units:
				if not other.friendly and other.hp <= 0 and not other.boss and other.essence_reward > 0 and not other.get("enemy_revived", false):
					other.hp = other.max_hp * 0.35
					other.visual_revive_at = elapsed
					other.enemy_revived = true
					break
		"phase":
			if cast.phase == 0:
				_shield_enemy(unit)
			elif cast.phase == 2:
				unit.period = minf(unit.period, 0.68)
				_summon_enemy(unit)
	if cast.radius <= 0:
		return
	for other in units:
		if not other.friendly or other.hp <= 0 or Vector2(other.position).distance_to(cast.point) > float(cast.radius):
			continue
		var damage := float(unit.attack) * (1.10 if cast.ability == "sandstorm" or cast.phase == 2 else 0.72)
		_damage(other, damage * (1.0 + enemy_magic))
		if cast.ability == "freeze":
			other.freeze_until = elapsed + 0.65
			other.chilled_until = elapsed + 3.1
		elif cast.ability == "curse":
			other.weakened_until = elapsed + 4.5

func _shield_enemy(unit: Dictionary) -> void:
	unit.enemy_shield_until = elapsed + 3.0
	unit.enemy_shield = unit.max_hp * 0.16

func _summon_enemy(unit: Dictionary) -> void:
	if units.filter(func(other): return not other.friendly and other.hp > 0).size() + reinforcements.size() >= 12:
		return
	var offset := Vector2(45, 48 if int(unit.ability_uses) % 2 == 0 else -48)
	var definition: Dictionary = Run.Campaign.DATA.archetypes.warrior.duplicate()
	definition.name = unit.definition.get("summon_name", "Reinforcement")
	reinforcements.append(_enemy(definition, units.size() + reinforcements.size(),
		(Vector2(unit.position) + offset).clamp(Vector2(70, 92), FIELD - Vector2(70, 74)),
		unit.max_hp * 0.22, unit.attack * 0.45, unit.defense * 0.55, 0))

func advance(dt: float) -> void:
	if finished:
		return
	elapsed += dt
	for index in range(ability_events.size() - 1, -1, -1):
		var warning := ability_events[index]
		if elapsed > warning.due + 0.45 or warning.unit.hp <= 0:
			ability_events.remove_at(index)
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += dt
		if effects[index].age >= 0.7:
			effects.remove_at(index)
	for index in range(skill_events.size() - 1, -1, -1):
		if elapsed - float(skill_events[index].time) >= SKILL_FEEDBACK_TIME:
			skill_events.remove_at(index)
	if not relics.equipped.is_empty():
		relics.update(self, dt)
	if elapsed - dt < LIMIT:
		for unit in units:
			if unit.hp <= 0 or elapsed < unit.get("freeze_until", 0.0):
				continue
			var speed := relics.speed_factor(unit, elapsed)
			if elapsed < unit.get("chilled_until", 0.0):
				speed *= 0.60
			var attack_speed := 1.0 + relics.value("attack_speed") + army_speed if unit.friendly else 1.0 + enemy_speed
			if not unit.friendly:
				if unit.get("definition", {}).get("behavior") == "frenzy" and unit.hp < unit.max_hp * 0.40:
					attack_speed *= 1.55
				_enemy_ability(unit)
			unit.cooldown -= dt * speed * attack_speed
			_act(unit, dt * speed, speed * attack_speed)
	units.append_array(reinforcements)
	reinforcements.clear()
	var allies := units.any(func(unit): return unit.friendly and unit.hp > 0)
	var foes := units.any(func(unit): return not unit.friendly and unit.hp > 0)
	finished = (not allies or not foes or elapsed >= LIMIT) and relics.revivals.is_empty()
	victory = finished and allies and not foes

func _act(unit: Dictionary, dt: float, cooldown_rate := 1.0) -> void:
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
	CombatAnimation.aim(unit, origin.direction_to(end))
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
		if unit.position != origin:
			if elapsed - unit.get("visual_move_at", -INF) > CombatAnimation.MOVE_GRACE:
				unit.visual_walk_started = elapsed
			unit.visual_move_at = elapsed
		return
	if unit.cooldown > 0:
		if unit.kind == "Archer" and not healing and cooldown_rate > 0:
			var remaining: float = unit.cooldown / cooldown_rate
			if remaining <= CombatAnimation.action_duration(unit) * CombatAnimation.BOW_RELEASE:
				unit.visual_windup_at = elapsed
				unit.visual_release_in = remaining
		return
	unit.cooldown = unit.period
	if unit.friendly and relics.equipped.has("attack_speed"):
		relics.emit(self, "attack_speed", origin, end, "trail")
	var amount := 0.0
	var ranged: bool = unit.range > 100
	unit.visual_action = "heal" if healing else ("cast" if unit.kind in ["Mage", "Healer"] else ("ranged" if ranged else "melee"))
	unit.visual_action_at = elapsed
	var shot: bool = unit.visual_action in ["ranged", "cast"] and ranged
	var impact_delay := CombatAnimation.PROJECTILE_TIME if shot else 0.0
	if healing:
		amount = minf(target.max_hp - target.hp, float(unit.attack) * 0.70 * (1.0 + unit.modifiers.get("heal", 0.0) + unit.modifiers.get("mending", 0.0)) * (1.0 + (army_healing if unit.friendly else 0.0)) * (healing_factor if unit.friendly else 1.0))
		target.hp += amount
		if amount > 0.0:
			_skill_feedback(unit, "mending")
	else:
		var critical := rng.randf() * 100.0 < float(unit.critical)
		var opening: float = unit.modifiers.get("opening_strike", 0.0) if target.hp > target.max_hp * 0.75 else 0.0
		var attack: float = float(unit.attack) * (1.5 if critical else 1.0) * (1.0 + unit.modifiers.get("strike", 0.0) + opening)
		if unit.kind == "Healer":
			attack *= 0.58
		if not unit.friendly and unit.kind == "Mage":
			attack *= 1.0 + enemy_magic
		if elapsed < unit.get("weakened_until", 0.0):
			attack *= 0.72
		var armor := float(target.defense) * (0.45 if unit.kind == "Mage" else 1.0)
		var pierce: float = clampf(unit.modifiers.get("pierce", 0.0), 0.0, 1.0)
		armor *= 1.0 - pierce
		amount = maxf(1.0, attack * 100.0 / (100.0 + armor))
		amount *= 1.0 - clampf(target.modifiers.get("guard", 0.0), 0.0, 0.95)
		amount *= 1.0 + relics.attack_bonus(unit, target, ranged, self)
		var actual := _damage(target, amount, impact_delay)
		relics.on_attack(self, unit, target, amount, actual, ranged)
		if actual > 0.0:
			_skill_feedback(unit, "strike", impact_delay, target.position)
			if opening > 0.0:
				_skill_feedback(unit, "opening_strike", impact_delay, target.position)
			if pierce > 0.0 and target.defense > 0.0:
				_skill_feedback(unit, "pierce", impact_delay, target.position)
			var healed := minf(unit.max_hp - unit.hp, actual * unit.modifiers.get("mending", 0.0))
			if healed > 0.0:
				unit.hp += healed
				effects.append({"from": origin, "to": origin, "heal": true, "ranged": false, "amount": roundi(healed), "age": 0.0})
				_skill_feedback(unit, "mending")
		var chain: float = unit.modifiers.get("chain", 0.0)
		if chain > 0 and _chain(target, end, amount * chain):
			_skill_feedback(unit, "chain")
		var push: float = unit.modifiers.get("push", 0.0)
		if push > 0 and target.hp > 0:
			target.position = (end + origin.direction_to(end) * push).clamp(Vector2(70, 92), FIELD - Vector2(70, 74))
			if target.position != end:
				_skill_feedback(unit, "push")
	effects.append({"from": origin, "to": end, "amount": roundi(amount), "heal": healing,
		"ranged": ranged, "visual_action": unit.visual_action, "impact_delay": impact_delay,
		"source": unit, "target": target, "age": 0.0})

func _damage(target: Dictionary, amount: float, impact_delay := 0.0) -> float:
	if target.hp <= 0 or amount <= 0:
		return 0.0
	if elapsed < target.get("enemy_shield_until", 0.0):
		var absorbed := minf(amount, target.get("enemy_shield", 0.0))
		amount -= absorbed
		target.enemy_shield -= absorbed
	var actual := minf(float(target.hp), relics.mitigate(self, target, amount * (1.0 - army_guard if target.friendly else 1.0)))
	if actual > 0.0:
		if elapsed >= target.get("visual_hit_at", -INF):
			target.visual_hp_before = target.hp
		target.visual_hit_at = elapsed + impact_delay
	target.hp -= actual
	if target.hp <= 0:
		target.visual_death_at = elapsed + impact_delay
		if target.friendly:
			relics.on_death(self, target)
		elif not target.get("rewarded", false):
			target.rewarded = true
			kills += 1
			essence_kills += int(target.essence_reward)
	return actual

func _skill_feedback(unit: Dictionary, effect: String, delay := 0.0, impact := Vector2.INF) -> void:
	if not unit.modifiers.has(effect):
		return
	var skills: Dictionary = unit.get("unit_skills", {})
	for id: String in skills:
		var definition: Dictionary = Run.Growth.DATA.imprints[id]
		if definition.effect == effect:
			skill_events.append({"name": definition.name, "position": unit.position if impact == Vector2.INF else impact,
				"slot": unit.slot, "time": elapsed + delay, "effect": effect})

func _chain(primary: Dictionary, origin: Vector2, amount: float) -> bool:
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
		return false
	_damage(closest, amount)
	effects.append({"from": origin, "to": closest.position, "amount": roundi(amount),
		"heal": false, "ranged": true, "visual_action": "chain", "age": 0.0})
	return true

func _target(unit: Dictionary, healing: bool) -> Dictionary:
	var closest := {}
	var best := INF
	for other in units:
		if other.hp <= 0 or (other.friendly == unit.friendly) != healing:
			continue
		if healing and other.hp >= other.max_hp * 0.85:
			continue
		var distance: float = unit.position.distance_to(other.position)
		if not healing:
			if unit.get("definition", {}).get("behavior") == "vulnerable":
				distance += float(other.hp) * 3.0
			elif other.kind == "Tank":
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
