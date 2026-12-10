extends RefCounted

const CombatAnimation := preload("res://game/components/combat_animation.gd")

const Tactical := preload("res://game/progression/tactical_combat.gd")
const Display := preload("res://game/components/unit_display.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const FIELD := Vector2(1240, 670)
const LIMIT := 75.0

var units: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var skill_events: Array[Dictionary] = []
const SKILL_FEEDBACK_TIME := 0.9
const SPECIAL_VFX_TIME := 1.0
const SPECIAL_EFFECTS := {"Knight": "strike", "Mage": "chain", "Assassin": "pierce", "Tank": "push"}
const Jester := Run.Jester
const TacticalArt := preload("res://game/components/tactical_art.gd")
const CombatNumbers := preload("res://game/components/combat_numbers.gd")
var numbers := CombatNumbers.new()
const ATTACK_AUDIO := {"Knight": "sword", "Archer": "body_hit_alt", "Mage": "magic_cast",
	"Assassin": "dagger", "Healer": "magic_cast", "Tank": "shield", "Jester": "magic_cast"}

var audio_enabled := false
var audio_events: Array[Dictionary] = []
var elapsed := 0.0

func _audio(cue: String, delay := 0.0) -> void:
	if audio_enabled and audio_events.size() < 32:
		audio_events.append({"cue": "combat/" + cue, "due": elapsed + delay})
var finished := false
var settlement_committed := false
var victory := false
var kills := 0
var essence_kills := 0
var attempt_id := Crypto.new().generate_random_bytes(16).hex_encode()
var rng := RandomNumberGenerator.new()
var relic_rng := RandomNumberGenerator.new()
var relics: Relics
var tactical: Tactical
var army_guard := 0.0
var army_speed := 0.0
var army_healing := 0.0
var army_boss_damage := 0.0
var army_ranged_damage := 0.0
var enemy_speed := 0.0
var enemy_magic := 0.0
var healing_factor := 1.0
const AdvancedEffects := preload("res://game/components/assignment4_effects.gd")
var advanced_fx := AdvancedEffects.new()
var ability_events: Array[Dictionary] = []
var reinforcements: Array[Dictionary] = []

static func formation(slot: int) -> Vector2:
	return Run.default_deployment(slot)

static func attack_period(hero: Dictionary) -> float:
	var haste: float = hero.get("combat_effects", {}).get("haste", 0.0)
	return float(Run.BALANCE.roles[hero["class"]].period) * 100.0 / (maxf(hero.speed, 55) * hero.get("absorb_haste", 1.0) * (1.0 + haste))

func _init(run: Run, preview := false) -> void:
	relics = Relics.new([] if preview else run.shop.state.slots, run.research_snapshot.get("bonuses", {}))
	army_guard = run.bonus("army_guard")
	army_speed = run.bonus("army_speed")
	army_healing = run.bonus("army_healing")
	army_boss_damage = run.bonus("army_boss_damage")
	army_ranged_damage = run.bonus("army_ranged_damage")
	var starting_barrier := run.bonus("army_barrier")
	healing_factor = 1.0 + run.modifier("healing")
	enemy_speed = run.modifier("speed")
	enemy_magic = run.modifier("magic")
	if not run.battle_id.is_empty():
		attempt_id = run.battle_id
		rng.seed = int(run.battle_seed)
		relic_rng.seed = hash(run.battle_seed + ":relic")
	var combat_slots := run.combat_slots()
	for slot in range(run.army.size()) if preview else combat_slots:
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
			"range": float(role.range) + modifiers.get("attack_range", 0.0),
			"healing_range": float(role.range) + modifiers.get("healing_range", 0.0), "period": attack_period(hero),
			"motion": (float(role.motion) + modifiers.get("motion", 0.0)) * (1.0 + run.bonus("army_movement")), "kind": hero["class"], "role": hero.role, "critical": hero.critical,
			"cooldown": 0.25, "boss": false, "modifiers": modifiers, "unit_skills": hero.unit_skills,
			"attack_count": 0, "imprint_shield": hero.hp * (modifiers.get("barrier", 0.0) + starting_barrier)
		})
		if hero["class"] == Jester.CLASS:
			units.back().jester_due = float(Jester.SPECIALS[hero.subclass].cooldown) / (1.0 + modifiers.get("card_haste", 0.0))
			units.back().jester_reserve = slot not in combat_slots
	tactical = Tactical.new(run, units)
	if not run.chapter_id.is_empty():
		_build_encounter(run)
	else:
		_build_legacy_encounter(run)
	if not preview:
		tactical.deploy_assassin(units, Rect2(Vector2(70, 92), FIELD - Vector2(140, 166)))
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
			"elite": elite, "essence_reward": run.enemy_essence(leader, elite),
			"art_id": ("forest_guardian" if boss else "judgment") if leader else ("sorcerer" if ranged else "warrior")
		})

func _build_encounter(run: Run) -> void:
	var data := Run.Campaign.DATA
	var endless := run.chapter_id == Run.Campaign.ENDLESS
	var chapter: Dictionary = data.chapters[Run.Campaign.CHAPTERS[-1] if endless else run.chapter_id]
	var mode: Dictionary = data.difficulties[run.difficulty]
	var growth: float = data.endless_growth if endless else data.wave_growth
	var damage_growth: float = data.endless_attack_growth if endless else data.wave_damage_growth
	var health_pressure: float = data.early_pressure.health_per_wave
	var damage_pressure: float = data.early_pressure.damage_per_wave
	var progression: Dictionary = {}
	if run.difficulty == "Hard":
		progression = data.hard_progression
	elif run.difficulty == "Nightmare":
		progression = data.abyssal_nightmare if run.chapter_id == "abyssal_realm" else data.nightmare_progression
	if not progression.is_empty():
		growth = progression.wave_health
		damage_growth = progression.wave_damage
		health_pressure = progression.pressure_health
		damage_pressure = progression.pressure_damage
	var pressure_waves := 0 if endless else mini(run.wave, int(data.early_pressure.cap_wave)) - 1
	var scale := float(chapter.power) * (1.0 + (run.wave - 1) * growth
		+ pressure_waves * health_pressure)
	var damage_scale := float(chapter.power) * (1.0 + (run.wave - 1) * damage_growth
		+ pressure_waves * damage_pressure)
	var roster: Array = chapter.enemies
	if endless:
		roster = data.archetypes.keys()
	var kind := run.wave_kind()
	var boss := kind in ["Judgment", "Boss", "Final Boss"]
	var count := mini(6, 1 + floori((run.wave - 1) / 4.0))
	if not endless:
		var counts: Array = data.enemy_counts
		count = int(counts[mini(run.wave, counts.size()) - 1])
	var curve: Dictionary = mode.get("encounter_curve", {}) if not endless else {}
	if not progression.is_empty():
		curve = curve.duplicate()
		curve.merge(progression.encounter_curve, true)
	var late_stages := maxi(0, run.wave - int(curve.get("after_stage", run.wave)))
	if boss:
		count -= int(curve.get("escort_reduction", 0))
	var opening: Dictionary = Run.BALANCE.opening_enemy if run.chapter_id == Run.Campaign.CHAPTERS[0] and run.wave == 1 else {}
	var armor := 1.0 + run.modifier("defense")
	var tuning: Dictionary = data.forest_easy_final if run.chapter_id == Run.Campaign.CHAPTERS[0] and run.difficulty == "Easy" and run.wave == 10 and kind == "Final Boss" else {}
	for index in count + int(boss):
		var leader := boss and index == count
		var elite := kind == "Elite" and index == 0
		var id: String = roster[(run.wave - 1 + index * 2) % roster.size()]
		var art_id: String = id
		if leader:
			art_id = run.boss_id()
		var definition: Dictionary = run.boss_definition() if leader else data.archetypes[id]
		if leader and art_id == "forest_guardian" and run.difficulty == "Normal" and kind == "Final Boss":
			definition = definition.duplicate()
			definition.merge(data.forest_normal_guardian, true)
		var rank_hp := (4.0 if kind in ["Boss", "Final Boss"] else 2.7) if leader else (1.7 if elite else 1.0)
		var rank_damage := 1.7 if leader else (1.3 if elite else 1.0)
		if leader:
			rank_hp = float(curve.get("judgment_hp" if kind == "Judgment" else "boss_hp", rank_hp))
			rank_damage = float(curve.get("judgment_damage" if kind == "Judgment" else "boss_damage", rank_damage))
		else:
			rank_hp *= 1.0 + late_stages * float(curve.get("late_hp", 0.0))
			rank_damage *= 1.0 + late_stages * float(curve.get("late_damage", 0.0))
		var position := Vector2(955 + (index % 2) * 105, 340 + (index - (count - 1) * 0.5) * 74)
		units.append(_enemy(definition, index, position,
			float(opening.get("hp", 160 if endless else data.enemy_health)) * scale * rank_hp * mode.hp * float(tuning.get("boss_hp" if leader else "escort_hp", 1.0)),
			float(opening.get("attack", 24 if endless else data.enemy_damage)) * damage_scale * rank_damage * mode.damage * float(tuning.get("damage", 1.0)),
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
	if not tactical.structures.is_empty():
		target = tactical.enemy_target(unit, target)
	if target.is_empty():
		return
	unit.phase = phase
	var names := {"summon": "Call reinforcements", "area": "Arcane burst", "shield": "Raise barrier",
		"revive": "Raise fallen", "regrow": "Forest regrowth", "curse": "Royal curse", "sandstorm": "Sandstorm",
		"freeze": "Glacial breath", "phase": ["Abyssal guard", "Abyssal shockwave", "Abyssal fury"][phase]}
	var radius := 0.0
	if ability in ["area", "curse", "sandstorm", "freeze"] or (ability == "phase" and phase > 0):
		radius = 145.0 if ability == "area" else 210.0
	unit.ability_warning = {"ability": ability, "text": names[ability], "phase": phase,
		"point": target.position if radius > 0 else unit.position, "radius": radius, "due": elapsed + CombatAnimation.ABILITY_WARNING_TIME}
	CombatAnimation.aim(unit, Vector2(unit.position).direction_to(target.position))
	unit.visual_cast_direction = CombatAnimation.direction(unit)
	_show_ability_warning(unit)

func _show_ability_warning(unit: Dictionary) -> void:
	var pending: Dictionary = unit.get("ability_warning", {})
	if pending.is_empty() or ability_events.any(func(event): return is_same(event.pending, pending)):
		return
	# Keep the exact queued payload identity without putting a caster reference inside it.
	ability_events.append(pending.merged({"unit": unit, "pending": pending}))

func _cast(unit: Dictionary, cast: Dictionary) -> void:
	_audio("boss_impact")
	unit.visual_cast_at = elapsed
	var cue := AdvancedEffects.hostile(unit, AdvancedEffects.Cue.RELEASE, int(cast.get("phase", 0)))
	if not cue.is_empty():
		advanced_fx.add(cue, elapsed, cast.point, unit if cast.ability == "regrow" else {})
	match cast.ability:
		"summon", "regrow", "curse":
			if cast.ability == "regrow":
				unit.hp = minf(unit.max_hp, unit.hp + unit.max_hp * float(unit.get("definition", {}).get("regrowth", 0.13)) * (1.0 - tactical.value("thorn_buckler")))
			_summon_enemy(unit)
		"shield", "sandstorm":
			_shield_enemy(unit)
		"revive":
			for other in units:
				if not other.friendly and other.hp <= 0 and not other.boss and other.essence_reward > 0 and not other.get("enemy_revived", false):
					other.hp = other.max_hp * 0.35
					other.visual_revive_at = elapsed
					other.enemy_revived = true
					_show_ability_warning(other)
					if unit.get("art_id") == "necromancer":
						advanced_fx.add("necromancer_revive", elapsed, other.position, other)
					break
		"phase":
			if cast.phase == 0:
				_shield_enemy(unit)
			elif cast.phase == 2:
				unit.period = minf(unit.period, 0.68)
				_summon_enemy(unit)
	if cast.radius <= 0:
		return
	var damage := Jester.damage_factor(unit, elapsed) * float(unit.attack) * (1.10 if cast.ability == "sandstorm" or cast.phase == 2 else 0.72)
	for structure in tactical.structures:
		if (structure.id in ["decoy_dummy", "reinforced_barricade", "wooden_watchtower"] or structure.id in Tactical.NEW_STRUCTURES) and Vector2(structure.position).distance_to(cast.point) <= float(cast.radius):
			_damage(structure, damage * (1.0 + enemy_magic))
	for other in units:
		if not other.friendly or other.hp <= 0 or Vector2(other.position).distance_to(cast.point) > float(cast.radius):
			continue
		_damage(other, damage * (1.0 + enemy_magic), 0.0, "", 0.0, null, false, true)
		if cast.ability == "freeze":
			other.freeze_until = elapsed + 0.65
			other.chilled_until = elapsed + 3.1
		elif cast.ability == "curse":
			other.weakened_until = elapsed + 4.5
		if other.hp > 0.0:
			tactical.cleanse(self, other)
			if unit.get("art_id") == "frost_dragon" and elapsed < other.get("chilled_until", 0.0):
				advanced_fx.add("frost_dragon_chilled", elapsed, other.position, other, Vector2.INF, other.chilled_until - elapsed, "chill")

func _shield_enemy(unit: Dictionary) -> void:
	unit.enemy_shield_until = elapsed + 3.0
	unit.enemy_shield = unit.max_hp * 0.16
	advanced_fx.add(AdvancedEffects.hostile(unit, AdvancedEffects.Cue.BARRIER, unit.get("phase", 0)),
		elapsed, unit.position, unit, Vector2.INF, unit.enemy_shield_until - elapsed, "barrier")

func _summon_enemy(unit: Dictionary) -> void:
	if units.filter(func(other): return not other.friendly and other.hp > 0).size() + reinforcements.size() >= 12:
		return
	var offset := Vector2(45, 48 if int(unit.ability_uses) % 2 == 0 else -48)
	var definition: Dictionary = Run.Campaign.DATA.archetypes.warrior.duplicate()
	definition.name = unit.definition.get("summon_name", "Reinforcement")
	var position := (Vector2(unit.position) + offset).clamp(Vector2(70, 92), FIELD - Vector2(70, 74))
	reinforcements.append(_enemy(definition, units.size() + reinforcements.size(), position,
		unit.max_hp * 0.22, unit.attack * 0.45, unit.defense * 0.55, 0))
	advanced_fx.add(AdvancedEffects.hostile(unit, AdvancedEffects.Cue.ARRIVAL, unit.get("phase", 0)), elapsed, position)

static func special_effect_end(event: Dictionary) -> float:
	if event.get("nature_arrow", false) or event.get("visual_action") == "chain" or event.get("healed", false):
		return event.get("impact_delay", 0.0) + SPECIAL_VFX_TIME
	return 0.0

func advance(dt: float) -> void:
	if finished:
		return
	elapsed += dt
	advanced_fx.prune(elapsed)
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += dt
		if effects[index].age >= maxf(0.7, special_effect_end(effects[index])):
			effects.remove_at(index)
	for index in range(skill_events.size() - 1, -1, -1):
		if elapsed - float(skill_events[index].time) >= SPECIAL_VFX_TIME:
			skill_events.remove_at(index)
	if not relics.equipped.is_empty() or not relics.events.is_empty():
		relics.update(self, dt)
	if not tactical.levels.is_empty():
		tactical.update(self, dt)
	if elapsed - dt < LIMIT:
		for unit in units:
			if unit.hp <= 0 or elapsed < unit.get("freeze_until", 0.0):
				continue
			var speed := relics.speed_factor(unit, elapsed)
			if unit.friendly and speed < 1.0:
				speed = lerpf(speed, 1.0, tactical.value("frostwalker_powder"))
			if elapsed < unit.get("chilled_until", 0.0):
				speed *= 0.60 + (0.40 * tactical.value("frostwalker_powder") if unit.friendly else 0.0)
			var attack_speed := 1.0 + relics.value("attack_speed") + army_speed if unit.friendly else 1.0 + enemy_speed
			if unit.friendly and not tactical.levels.is_empty():
				attack_speed *= tactical.attack_speed_factor(unit, elapsed)
			if not unit.friendly:
				if unit.get("definition", {}).get("behavior") == "frenzy" and unit.hp < unit.max_hp * 0.40:
					attack_speed *= 1.55
				_enemy_ability(unit)
			if not unit.friendly:
				attack_speed *= tactical.slow_factor(unit, elapsed, false)
			attack_speed *= 1.0 + Jester.effect(unit, "jester_haste", elapsed)
			unit.cooldown -= dt * speed * attack_speed
			_act(unit, dt * speed, speed * attack_speed)
	units.append_array(reinforcements)
	reinforcements.clear()
	var allies := units.any(func(unit): return unit.friendly and unit.hp > 0)
	var foes := units.any(func(unit): return not unit.friendly and unit.hp > 0)
	finished = (not allies or not foes or elapsed >= LIMIT) and relics.revivals.is_empty()
	victory = finished and allies and not foes
	if finished:
		ability_events.clear()
	else:
		# A frozen caster can retain a valid payload past its original due tick.
		for index in range(ability_events.size() - 1, -1, -1):
			var warning := ability_events[index]
			if warning.unit.hp <= 0.0 or not is_same(warning.pending, warning.unit.get("ability_warning")):
				ability_events.remove_at(index)


func _act(unit: Dictionary, dt: float, cooldown_rate := 1.0) -> void:
	if unit.has("jester_cast"):
		if elapsed >= float(unit.jester_cast.due):
			_jester_special(unit)
		return
	if unit.kind == Jester.CLASS and elapsed - unit.get("visual_special_at", -INF) < CombatAnimation.action_duration(unit):
		return
	var target := {}
	var healing := false
	if unit.kind == "Healer":
		target = _target(unit, true)
		healing = not target.is_empty()
	if target.is_empty():
		target = _target(unit, false)
	if not unit.friendly and not healing and not tactical.structures.is_empty():
		target = tactical.enemy_target(unit, target)
	if unit.friendly and unit.range > 100.0 and tactical.levels.has("hunters_mark"):
		unit.visual_marked_slot = int(target.slot) if not healing and not target.is_empty() else -1
	if target.is_empty():
		return
	var origin: Vector2 = unit.position
	var end: Vector2 = target.position
	var sentinel: bool = not unit.friendly and unit.get("art_id", "") == "judgment"
	if not sentinel:
		CombatAnimation.aim(unit, origin.direction_to(end))
	var occupied := tactical.occupies_tower(unit)
	var reach := float(unit.get("healing_range", unit.range) if healing else unit.range) * (1.0 + tactical.value("wooden_watchtower") if occupied else 1.0)
	if origin.distance_to(end) > reach:
		if occupied:
			return
		if not unit.friendly:
			dt *= tactical.slow_factor(unit, elapsed, true) * (1.0 - Jester.effect(unit, "jester_slow", elapsed))
		else:
			dt *= 1.0 + tactical.value("runic_boots")
			if elapsed < 8.0 and unit.kind in ["Knight", "Tank"]:
				dt *= 1.0 + tactical.value("guardians_charge")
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
			if not unit.friendly:
				var displacement := origin.direction_to(unit.position)
				if sentinel:
					CombatAnimation.aim(unit, displacement)
				unit.visual_walk_direction = displacement if absf(displacement.x) > 0.001 else CombatAnimation.direction(unit)
			if elapsed - unit.get("visual_move_at", -INF) > CombatAnimation.MOVE_GRACE:
				unit.visual_walk_started = elapsed
				if unit.friendly and unit.display_name in ["Shadowblade", "Shadow Reaper"]:
					advanced_fx.add("assassin_shadow_step", elapsed, origin, unit)
			unit.visual_move_at = elapsed
		return
	if elapsed >= unit.get("jester_due", INF):
		var special: Dictionary = Jester.SPECIALS[unit.display_name]
		var card: Dictionary = Jester.CARDS[rng.randi_range(0, Jester.CARDS.size() - 1)] if unit.visual_stage == 0 else special
		unit.visual_special_at = elapsed
		unit.jester_due = elapsed + float(special.cooldown) / (1.0 + unit.modifiers.get("card_haste", 0.0))
		unit.jester_cast = {"due": elapsed + CombatAnimation.action_duration(unit) * Jester.RELEASE_FRACTION,
			"card": card, "point": end}
		return
	if unit.friendly and unit.kind == "Archer":
		unit.visual_bow_special = unit.modifiers.get("opening_strike", 0.0) > 0.0 and target.hp > target.max_hp * 0.75
	if unit.cooldown > 0:
		if unit.kind in ["Archer", Jester.CLASS] and not healing and cooldown_rate > 0:
			var remaining: float = unit.cooldown / cooldown_rate
			if remaining <= CombatAnimation.action_duration(unit) * CombatAnimation.BOW_RELEASE:
				unit.visual_windup_at = elapsed
				unit.visual_release_in = remaining
		return
	if sentinel:
		CombatAnimation.aim(unit, origin.direction_to(end))
	unit.cooldown = unit.period
	if unit.friendly and relics.equipped.has("attack_speed"):
		relics.emit(self, "attack_speed", origin, end, "trail")
	var amount := 0.0
	var ranged: bool = unit.range > 100
	unit.visual_action = "heal" if healing else ("cast" if unit.kind in ["Mage", "Healer"] else ("ranged" if ranged else "melee"))
	unit.visual_action_at = elapsed
	if not unit.friendly:
		unit.visual_attack_direction = CombatAnimation.direction(unit)
	unit.erase("visual_special_at")
	if unit.get("visual_bow_special", false):
		unit.visual_special_at = elapsed
	if not healing:
		_audio(ATTACK_AUDIO.get(unit.kind, "body_hit_alt"))
	var shot: bool = unit.visual_action in ["ranged", "cast"] and ranged
	var impact_delay := CombatAnimation.PROJECTILE_TIME if shot else 0.0
	var impact := "magic_impact" if unit.visual_action == "cast" or unit.kind == Jester.CLASS else ("arrow_impact" if shot else "")
	var visual_duration := CombatAnimation.action_duration(unit)
	var advanced_arrow := ""
	if healing:
		var offered: float = float(unit.attack) * 0.70 * (1.0 + unit.modifiers.get("heal", 0.0) + unit.modifiers.get("mending", 0.0) + unit.modifiers.get("sacred_light", 0.0))
		if unit.friendly:
			offered *= (1.0 + army_healing) * healing_factor * (1.0 + tactical.value("healer_manual")) * tactical.healing_multiplier()
		else:
			offered *= 1.0 - tactical.value("thorn_buckler")
		amount = minf(target.max_hp - target.hp, offered)
		if unit.friendly:
			tactical.overheal(self, target, offered - amount)
		target.hp += amount
		if amount > 0.0:
			var heal_art := AdvancedEffects.heal(unit)
			advanced_fx.add(heal_art, elapsed, end, target, origin if heal_art == "healer_oracle_thread" else Vector2.INF)
			record_healing(target, amount)
			_audio("heal")
			_skill_feedback(unit, "mending")
			_skill_feedback(unit, "sacred_light", 0.0, target)
	else:
		var buildup := 0.0
		var extra_strikes := 0
		if unit.friendly:
			unit.attack_count += 1
			if unit.attack_count % int(Run.Growth.DATA.imprints.buildup.interval) == 0:
				buildup = unit.modifiers.get("buildup", 0.0)
			if unit.attack_count % int(Run.Growth.DATA.imprints.volley.interval) == 0:
				extra_strikes = int(unit.modifiers.get("volley", 0))
		var critical := rng.randf() * 100.0 < float(unit.critical)
		var opening: float = unit.modifiers.get("opening_strike", 0.0) if target.hp > target.max_hp * 0.75 else 0.0
		var attack: float = float(unit.attack) * (1.5 if critical else 1.0) * (1.0 + unit.modifiers.get("strike", 0.0) + opening)
		if unit.friendly:
			attack *= 1.0 + tactical.value("iron_gauntlet")
		if unit.kind == "Healer":
			attack *= 0.58
		if not unit.friendly and unit.kind == "Mage":
			attack *= 1.0 + enemy_magic
		attack *= Jester.damage_factor(unit, elapsed)
		if elapsed < unit.get("weakened_until", 0.0):
			attack *= 0.72
		if target.hp < target.max_hp * float(Run.Growth.DATA.imprints.execution.threshold):
			attack *= 1.0 + unit.modifiers.get("execution", 0.0)
		if target.boss:
			attack *= 1.0 + unit.modifiers.get("hunter", 0.0)
		var armor := float(target.defense) * (0.45 if unit.kind in ["Mage", Jester.CLASS] else 1.0)
		var pierce: float = clampf(unit.modifiers.get("pierce", 0.0), 0.0, 1.0)
		armor *= 1.0 - pierce
		amount = maxf(1.0, attack * 100.0 / (100.0 + armor))
		amount *= 1.0 - clampf(target.modifiers.get("guard", 0.0), 0.0, 0.95)
		amount *= 1.0 + relics.attack_bonus(unit, target, ranged, self)
		if unit.friendly:
			var formation_bonus := army_boss_damage if target.boss else 0.0
			formation_bonus += army_ranged_damage + float(unit.modifiers.get("ranged_damage", 0.0)) if ranged else 0.0
			amount *= 1.0 + tactical.damage_bonus(unit, ranged) + tactical.enemy_damage_bonus(target) + tactical.primary_bonus(unit, target, elapsed) + formation_bonus
		var primary_amount := amount * (1.0 + buildup)
		var shield_bonus := tactical.value("shieldbreaker") if unit.friendly else 0.0
		var actual := _damage(target, primary_amount, impact_delay, impact, shield_bonus, unit, ranged, false, critical)
		if unit.kind == Jester.CLASS and unit.attack_count % 4 == 0 and target.hp > 0.0:
			Jester.weaken(target, "jester_trick", 0.15, 3.0, elapsed)
		if unit.friendly and actual > 0.0:
			tactical.on_primary_hit(self, target, float(unit.attack), primary_amount, ranged)
		if unit.friendly:
			tactical.primary_followup(self, unit, target, primary_amount, ranged)
		relics.on_attack(self, unit, target, primary_amount, actual, ranged)
		if actual > 0.0:
			if shot:
				advanced_arrow = AdvancedEffects.arrow(unit)
			if unit.friendly:
				var skills: Dictionary = unit.get("unit_skills", {})
				if unit.kind == "Knight" and skills.has("forge_edge"):
					advanced_fx.add("knight_forge_crest", elapsed + impact_delay, end, target)
				elif unit.kind == "Assassin":
					if pierce > 0.0 and target.defense > 0.0:
						advanced_fx.add("assassin_pierce_notch", elapsed + impact_delay, end, target)
					if unit.display_name in ["Phantom", "Night Phantom"]:
						advanced_fx.add("assassin_phantom_edge", elapsed + impact_delay, end, target)
				elif unit.kind == "Mage" and unit.display_name in ["Flamecaller", "Inferno Archmage"]:
					advanced_fx.add("mage_flamecaller_strike", elapsed + impact_delay, end, target)
			if buildup > 0.0:
				_skill_feedback(unit, "buildup", impact_delay, target)
			if unit.friendly and unit.kind == "Mage" and unit.visual_stage > 0 and unit.modifiers.get("strike", 0.0) > 0.0:
				unit.visual_special_at = elapsed
			_skill_feedback(unit, "strike", impact_delay, target)
			if opening > 0.0:
				_skill_feedback(unit, "opening_strike", impact_delay, target)
			if pierce > 0.0 and target.defense > 0.0:
				if unit.friendly and unit.kind == "Assassin" and unit.visual_stage > 0:
					unit.visual_special_at = elapsed
				_skill_feedback(unit, "pierce", impact_delay, target)
			var healed := minf(unit.max_hp - unit.hp, actual * (unit.modifiers.get("mending", 0.0) + unit.modifiers.get("vampirism", 0.0)) * tactical.healing_multiplier())
			if healed > 0.0:
				unit.hp += healed
				record_healing(unit, healed)
				effects.append({"from": origin, "to": origin, "heal": true, "ranged": false, "amount": roundi(healed),
					"source": unit, "target": unit, "healed": true, "visual_duration": visual_duration, "age": 0.0})
				_skill_feedback(unit, "mending")
				_skill_feedback(unit, "vampirism")
		var transfer: float = actual * unit.modifiers.get("transfer", 0.0)
		var chain: float = primary_amount * unit.modifiers.get("chain", 0.0)
		if chain + transfer > 0.0 and _chain(unit, target, end, chain + transfer):
			if chain > 0.0:
				if unit.friendly and unit.kind == "Mage" and unit.visual_stage > 0:
					unit.visual_special_at = elapsed
				_skill_feedback(unit, "chain")
			if transfer > 0.0:
				_skill_feedback(unit, "transfer")
		# Apply extra strikes through damage only. They cannot advance counters or trigger outgoing effects.
		var extra_damage := 0.0
		if extra_strikes > 0 and target.hp > 0.0:
			_skill_feedback(unit, "volley", impact_delay, target)
			for strike in extra_strikes:
				if target.hp <= 0.0:
					break
				extra_damage += _damage(target, amount, impact_delay)
		amount = primary_amount + extra_damage
		if unit.friendly and unit.kind == "Archer" and tactical.levels.has("piercing_arrow"):
			var pierced := tactical.piercing_target(units, origin, target)
			if not pierced.is_empty():
				_damage(pierced, primary_amount * tactical.value("piercing_arrow"), impact_delay)
		var push: float = unit.modifiers.get("push", 0.0)
		if push > 0 and target.hp > 0:
			target.position = (end + origin.direction_to(end) * push).clamp(Vector2(70, 92), FIELD - Vector2(70, 74))
			if target.position != end:
				var push_art := ""
				if unit.friendly and unit.kind == "Knight":
					push_art = "knight_guardian_rebuff"
				elif unit.friendly and unit.kind == "Tank":
					if unit.display_name in ["Rune Sentinel", "Titan Sentinel"]:
						push_art = "tank_sentinel_quake"
					elif unit.get("unit_skills", {}).has("stone_rebuff"):
						push_art = "tank_stone_rebuff"
				advanced_fx.add(push_art, elapsed + impact_delay, end, {}, origin)
				if unit.friendly and unit.kind == "Tank" and unit.visual_stage > 0:
					unit.visual_special_at = elapsed
				_skill_feedback(unit, "push")
	effects.append({"from": origin, "to": end, "amount": roundi(amount), "heal": healing,
		"ranged": ranged, "visual_action": unit.visual_action, "impact_delay": impact_delay,
		"source": unit, "target": target, "nature_arrow": unit.get("visual_bow_special", false),
		"healed": healing and amount > 0.0, "visual_duration": visual_duration, "age": 0.0,
		"advanced_arrow": advanced_arrow, "tower_shot": occupied and shot})

func _jester_special(unit: Dictionary) -> void:
	var cast: Dictionary = unit.jester_cast
	unit.erase("jester_cast")
	var card: Dictionary = cast.card
	var support := card.has("haste")
	var center: Vector2 = unit.position if support else cast.point
	var radius: float = Jester.AREA_RADIUS + unit.modifiers.get("card_radius", 0.0)
	var power: float = 1.0 + unit.modifiers.get("card_power", 0.0)
	var recipients := units.filter(func(other: Dictionary) -> bool:
		return other.hp > 0.0 and other.friendly == support and center.distance_to(other.position) <= radius)
	recipients.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return center.distance_squared_to(a.position) < center.distance_squared_to(b.position))
	var duration: float = card.get("duration", 0.0)
	_audio("magic_cast")
	var card_art: String = AdvancedEffects.JESTER.get(unit.display_name, "")
	if unit.visual_stage == 0:
		card_art = "jester_golden_deck" if support else ("jester_crimson_deck" if card.has("damage") else "jester_violet_deck")
	advanced_fx.add(card_art, elapsed, center, unit if support else {})
	effects.append({"from": unit.position, "to": center, "age": 0.0, "heal": false, "ranged": false,
		"amount": 0, "advanced_burst": card_art, "jester_burst": card.get("color", Color("#ffdb76") if support else Color("#c28dff"))})
	for other: Dictionary in recipients.slice(0, int(card.get("limit", recipients.size()))):
		if support:
			other.jester_haste = Vector2(float(card.haste) * power, elapsed + duration)
			if card.has("shield"):
				other.jester_shield = Vector2(other.max_hp * float(card.shield) * power, elapsed + duration)
			continue
		if card.has("damage"):
			_damage(other, float(unit.attack) * float(card.damage) * power, 0.0, "magic_impact", 0.0, null, false, true)
		if other.hp > 0.0 and card.has("weakness"):
			Jester.weaken(other, "jester_weakness", float(card.weakness) * power, duration, elapsed)
		if other.hp > 0.0 and card.has("slow"):
			Jester.weaken(other, "jester_slow", float(card.slow) * power, duration, elapsed)

func record_healing(target: Dictionary, amount: float) -> void:
	if elapsed - target.get("visual_heal_at", -INF) >= TacticalArt.duration("healing_circle"):
		target.visual_heal_at = elapsed
	numbers.record(target, amount, CombatNumbers.Kind.HEAL, elapsed)

func _damage(target: Dictionary, amount: float, impact_delay := 0.0, impact_cue := "", shield_bonus := 0.0, attacker: Variant = null, ranged := false, area := false, critical := false) -> float:
	if target.hp <= 0 or amount <= 0 or (target.friendly and Run.AdminSession.unlocked and Run.AdminSession.invincible):
		return 0.0
	if target.get("structure", false):
		var dealt := minf(amount, target.hp)
		target.hp -= dealt
		target.visual_hit_at = elapsed + impact_delay
		numbers.record(target, dealt, CombatNumbers.Kind.RECEIVED, elapsed + impact_delay)
		return dealt
	var primary_amount := amount
	var stoneheart_was_used := tactical.stoneheart_used
	if target.friendly:
		amount *= tactical.guard_multiplier(target, elapsed, area)
		if ranged and amount > 0.0 and attacker != null and not attacker.friendly and tactical.levels.has("phantom_cloak") and not target.get("phantom_used", false):
			target.phantom_used = true
			amount *= 1.0 - tactical.value("phantom_cloak")
	if target.friendly and target.kind in ["Knight", "Tank"]:
		amount *= (1.0 - tactical.value("shield_wall")) * (1.0 - tactical.value("vanguard_armor"))
	if elapsed < target.get("enemy_shield_until", 0.0):
		var absorbed := minf(amount * (1.0 + shield_bonus), target.get("enemy_shield", 0.0))
		amount -= absorbed / (1.0 + shield_bonus)
		target.enemy_shield -= absorbed
	var guarding: bool = target.friendly and target.kind == "Tank" and (
		target.get("relic_shield", 0.0) > 0.0 or target.get("imprint_shield", 0.0) > 0.0 or relics.equipped.has("damage_reduction")
		or army_guard > 0.0 or target.modifiers.get("guard", 0.0) > 0.0)
	amount *= 1.0 - clampf(target.modifiers.get("iron_skin", 0.0), 0.0, 0.95)
	var shield: float = target.get("imprint_shield", 0.0)
	if shield > 0.0:
		var absorbed := minf(shield, amount)
		target.imprint_shield = shield - absorbed
		amount -= absorbed
	var relic_shield: float = target.get("relic_shield", 0.0)
	amount = relics.mitigate(self, target, amount * (1.0 - army_guard if target.friendly else 1.0))
	var chalice: float = target.get("chalice_shield", 0.0) if elapsed < target.get("chalice_until", 0.0) else 0.0
	if chalice > 0.0:
		var absorbed := minf(amount, chalice)
		target.chalice_shield -= absorbed
		amount -= absorbed
		relics.emit(self, "shield", target.position, target.position, "break" if target.chalice_shield <= 0.0 else "hit", 0.0, 0.0, 0, true)
	if target.friendly:
		if tactical.levels.has("shattered_aegis"):
			var broken := 0.0
			if shield > 0.0 and target.imprint_shield <= 0.0:
				broken = shield
			elif relic_shield > 0.0 and target.relic_shield <= 0.0:
				broken = relic_shield
			elif chalice > 0.0 and target.chalice_shield <= 0.0:
				broken = chalice
			tactical.shield_break(self, target, broken)
		var transferred := minf(amount, target.get("transferred_shield", 0.0))
		if transferred > 0.0:
			target.transferred_shield -= transferred
			amount -= transferred
		var jester_shield := Jester.effect(target, "jester_shield", elapsed)
		if jester_shield > 0.0:
			var absorbed := minf(amount, jester_shield)
			target.jester_shield.x -= absorbed
			amount -= absorbed
		amount = tactical.stop_lethal(self, target, amount)
	var actual := minf(float(target.hp), amount)
	if actual > 0.0:
		var kind := CombatNumbers.Kind.RECEIVED if target.friendly else CombatNumbers.Kind.CRITICAL if critical else CombatNumbers.Kind.DAMAGE
		numbers.record(target, actual, kind, elapsed + impact_delay)
	elif primary_amount > amount:
		numbers.record(target, primary_amount, CombatNumbers.Kind.BLOCKED, elapsed + impact_delay)
	if guarding or shield > 0.0:
		_audio("protection", impact_delay)
	if guarding:
		target.visual_guard_at = elapsed + impact_delay
		if target.get("display_name") in ["Iron Guardian", "Iron Fortress"]:
			advanced_fx.add("tank_iron_guard_cap", target.visual_guard_at, target.position, target)
	if actual > 0.0:
		var cue := impact_cue
		if cue.is_empty():
			cue = "boss_impact" if target.boss else ("armor_hit" if target.kind in ["Tank", "Knight"] else "body_hit")
		_audio(cue, impact_delay)
		if elapsed >= target.get("visual_hit_at", -INF):
			target.visual_hp_before = target.hp
		target.visual_hit_at = elapsed + impact_delay
	var previous_hp: float = target.hp
	target.hp -= actual
	if target.hp > 0.0 and not tactical.levels.is_empty():
		tactical.after_damage(self, target, previous_hp)
		if stoneheart_was_used == tactical.stoneheart_used:
			tactical.first_aid(self, target)
	if target.hp <= 0:
		target.erase("chalice_shield")
		target.visual_death_at = elapsed + impact_delay
		if target.friendly:
			relics.on_death(self, target)
		elif not target.get("rewarded", false):
			target.rewarded = true
			kills += 1
			essence_kills += int(target.essence_reward)
			tactical.on_enemy_death(self, target, attacker, maxf(0.0, amount - previous_hp), primary_amount)
	if target.friendly:
		tactical.retaliate(self, target, attacker, actual)
	return actual

func _skill_feedback(unit: Dictionary, effect: String, delay := 0.0, target: Dictionary = {}) -> void:
	if not unit.modifiers.has(effect):
		return
	var skills: Dictionary = unit.get("unit_skills", {})
	for id: String in skills:
		var definition: Dictionary = Run.Growth.DATA.imprints[id]
		if definition.effect == effect:
			if SPECIAL_EFFECTS.get(unit.kind, "") == effect:
				unit.visual_special_at = elapsed
			_audio("heal" if effect in ["mending", "sacred_light", "vampirism"] else "heavy_hit", delay)
			skill_events.append({"name": definition.name, "position": target.get("position", unit.position),
				"target": target, "slot": unit.slot, "time": elapsed + delay, "effect": effect,
				"nature_arrow": effect == "opening_strike" and unit.get("visual_bow_special", false),
				"advanced_impact": (unit.kind == "Knight" and id == "forge_edge") or (unit.kind == "Assassin" and effect == "pierce"),
				"visual_duration": CombatAnimation.action_duration(unit)})

func _chain(source: Dictionary, primary: Dictionary, origin: Vector2, amount: float) -> bool:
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
	var actual := _damage(closest, amount)
	var chain_art := ""
	if actual > 0.0 and source.friendly:
		if source.kind == "Knight" and source.display_name in ["Rune Blademaster", "Sword Emperor"]:
			chain_art = "knight_blademaster_chain"
		elif source.kind == "Mage" and source.modifiers.get("chain", 0.0) > 0.0:
			if source.get("unit_skills", {}).has("echo_thread"):
				chain_art = "mage_echo_sigil"
			elif source.display_name in ["Arcanist", "Archmage"]:
				chain_art = "mage_arcanist_chain"
		advanced_fx.add(chain_art, elapsed, closest.position, closest, origin)
	effects.append({"from": origin, "to": closest.position, "amount": roundi(amount),
		"heal": false, "ranged": true, "visual_action": "chain", "source": source, "target": closest, "advanced_chain": chain_art,
		"visual_duration": CombatAnimation.action_duration(source), "age": 0.0})
	return true

func _target(unit: Dictionary, healing: bool) -> Dictionary:
	var closest := {}
	var best := INF
	var friendly: bool = unit.friendly
	var origin: Vector2 = unit.position
	var target_friendly := friendly == healing
	var mark: bool = not healing and friendly and unit.range > 100.0 and tactical.levels.has("hunters_mark")
	if friendly and not healing and not mark:
		var called := tactical.command_target(unit, units)
		if not called.is_empty():
			return called
	var tower_occupant := {}
	var hunts_wounded: bool = unit.get("definition", {}).get("behavior") == "vulnerable"
	for other: Dictionary in units:
		if other.hp <= 0 or other.friendly != target_friendly:
			continue
		if healing and other.hp >= other.max_hp * 0.85:
			continue
		var distance := origin.distance_to(other.position)
		if mark:
			if closest.is_empty() or other.hp > closest.hp or (other.hp == closest.hp and distance < best):
				best = distance
				closest = other
			continue
		if not healing:
			if not friendly and tactical.occupies_tower(other):
				tower_occupant = other
				continue
			if hunts_wounded:
				distance += float(other.hp) * 3.0
			elif other.kind == "Tank":
				distance *= 0.78
		if distance < best:
			best = distance
			closest = other
	if not healing and not friendly and not tactical.structures.is_empty():
		var tower: Variant = tactical.structure("wooden_watchtower")
		if tower != null and not tower.has("occupant") and not closest.is_empty() and origin.distance_to(tower.position) * 3.0 < best:
			return tower
	return tower_occupant if closest.is_empty() else closest

func survivors() -> Dictionary:
	var ratios := {}
	for unit in units:
		if unit.friendly and unit.hp > 0:
			ratios[unit.slot] = float(unit.hp) / float(unit.max_hp)
	return ratios
