extends RefCounted

const Visuals := preload("res://game/components/visual_settings.gd")
const Relics := preload("res://game/progression/combat_relics.gd")
const COLORS := {
	"burn": Color("#ffa042"), "damage_reduction": Color("#ffdc88"),
	"health_regeneration": Color("#80f1ab"), "attack_speed": Color("#f7cd6c"),
	"ranged_damage": Color("#fff3b1"), "slow": Color("#a1eaff"),
	"life_steal": Color("#ff638b"), "poison": Color("#8de56d"),
	"low_health_damage": Color("#e9455c"), "execute": Color("#ff4160"),
	"chain_lightning": Color("#a7c5ff"), "ricochet": Color("#e6b5ff"),
	"explosion": Color("#ffad61"), "shield": Color("#80caff"),
	"revive": Color("#ffe298"), "meteor": Color("#ff9a55"),
}

static func _meteor_warnings(battle) -> Array[Dictionary]:
	var warnings: Array[Dictionary] = []
	if battle.relics.meteor_warning:
		var effect: Dictionary = battle.relics.equipped.meteor
		warnings.append({"center": battle.relics.meteor_target, "due": battle.relics.meteor_due,
			"radius": float(effect.radius), "lead": float(effect.warning)})
	if battle.tactical.meteor_target != null:
		warnings.append({"center": battle.tactical.meteor_target, "due": battle.tactical.meteor_due,
			"radius": battle.tactical.METEOR_RADIUS, "lead": battle.tactical.METEOR_WARNING})
	return warnings

static func draw_ground(canvas: CanvasItem, battle) -> void:
	for warning in _meteor_warnings(battle):
		var center: Vector2 = warning.center
		var radius: float = warning.radius
		var progress := clampf(1.0 - (warning.due - battle.elapsed) / warning.lead, 0.0, 1.0)
		var tint: Color = COLORS.meteor
		canvas.draw_circle(center, radius, Color(tint, 0.08), true, -1, true)
		canvas.draw_arc(center, radius, 0, TAU, 40, Color(tint, 0.85), 3, true)
		canvas.draw_arc(center, radius - 7, -PI / 2.0, -PI / 2.0 + TAU * progress, 32, Color("#fff0ac"), 3, true)

static func draw_states(canvas: CanvasItem, battle, unit: Dictionary, point: Vector2) -> void:
	var time: float = battle.elapsed
	var phase := sin(time * 5.0 + float(unit.slot)) * 0.5 + 0.5
	if unit.friendly:
		if battle.relics.equipped.has("damage_reduction"):
			canvas.draw_arc(point + Vector2(0, 28), 25 + phase * 2, -0.4, PI + 0.4, 16, Color(COLORS.damage_reduction, 0.47), 2, true)
		if battle.relics.equipped.has("low_health_damage") and unit.hp < unit.max_hp * battle.relics.equipped.low_health_damage.threshold:
			canvas.draw_circle(point, 35 + phase * 3, Color(COLORS.low_health_damage, 0.13), true, -1, true)
			canvas.draw_arc(point, 37 + phase * 3, 0, TAU, 25, Color(COLORS.low_health_damage, 0.65), 2, true)
	else:
		if unit.has("relic_burn") or unit.has("tactical_burn"):
			_particles(canvas, point + Vector2(-15, 20), COLORS.burn, time, 5, "flame")
		if unit.has("relic_poison") or unit.has("tactical_poison"):
			_particles(canvas, point + Vector2(16, 17), COLORS.poison, time * 0.59, 5, "mist")
		if time < maxf(unit.get("relic_slow_until", 0.0), maxf(unit.get("tactical_slow_until", 0.0), unit.get("freeze_until", 0.0))):
			_particles(canvas, point, COLORS.slow, time, 5, "ice")

static func draw_events(canvas: CanvasItem, battle, project: Callable, illustrated: Array[int]) -> void:
	for index in battle.relics.events.size():
		_draw_event(canvas, battle.relics.events[index], project, index in illustrated)
	for warning in _meteor_warnings(battle):
		var remaining: float = warning.due - battle.elapsed
		var fall := clampf(1.0 - remaining / (warning.lead * 0.45), 0.0, 1.0)
		if fall > 0.0:
			var center: Vector2 = project.call(warning.center)
			var start := center + Vector2(100, -230)
			_projectile(canvas, start, start.lerp(center, fall), COLORS.meteor, 13)

static func _draw_event(canvas: CanvasItem, event: Dictionary, project: Callable, illustrated: bool) -> void:
	var lifetime := float(Relics.DATA.visuals.duration)
	var progress := clampf(float(event.age) / lifetime, 0.0, 1.0)
	var fade := 1.0 - progress
	var target: Vector2 = project.call(event.to)
	var origin: Vector2 = project.call(event.from)
	var tint: Color = COLORS[event.kind]
	match event.kind:
		"burn", "poison", "slow":
			var shape := "flame" if event.kind == "burn" else "mist" if event.kind == "poison" else "ice"
			_particles(canvas, target, tint, progress * 0.75, 5, shape)
		"health_regeneration":
			if not illustrated:
				_particles(canvas, target, tint, progress * 0.85, 6, "heal")
		"damage_reduction", "shield":
			var radius := 43.0 if event.kind == "shield" else 36.0
			canvas.draw_arc(target, radius + progress * 8.0, 0, TAU, 28, Color(tint, fade * 0.83), 3.5, true)
			if event.phase == "break":
				for index in 7:
					var direction := Vector2.from_angle(index * TAU / 7.0)
					var point := target + direction * (radius + 30.0 * progress)
					canvas.draw_line(point, point + direction * 9.0, Color(tint, fade), 3, true)
		"attack_speed":
			if event.phase == "trail":
				var tip := origin.lerp(target, minf(1.0, progress * 2.4))
				canvas.draw_line(origin.lerp(tip, 0.22), tip, Color(tint, fade * 0.65), 3, true)
			else:
				_ring(canvas, target + Vector2(0, 22), 48.0, progress, tint)
		"ranged_damage", "life_steal", "ricochet":
			var travel := clampf(progress * 2.4 - float(event.hop) * 0.17, 0.0, 1.0)
			if travel > 0.0:
				var tip := origin.lerp(target, travel)
				_projectile(canvas, origin.lerp(tip, 0.67), tip, Color(tint, fade), 5)
		"chain_lightning":
			var points := PackedVector2Array([origin])
			var side := (target - origin).normalized().orthogonal()
			for index in range(1, 6):
				points.append(origin.lerp(target, index / 6.0) + side * sin(index * 8.3 + floorf(progress * 11.0)) * 11)
			points.append(target)
			canvas.draw_polyline(points, Color(tint, fade * 0.45), 7, true)
			canvas.draw_polyline(points, Color(Color.WHITE, fade), 2, true)
		"execute":
			canvas.draw_line(target + Vector2(-30, 23), target + Vector2(29, -25), Color(tint, fade), 6, true)
		"low_health_damage":
			canvas.draw_arc(origin, 34 + 16 * progress, -PI, 0, 18, Color(tint, fade), 3, true)
		"explosion", "meteor":
			_ring(canvas, target, float(event.radius), progress, tint)
		"revive":
			if not illustrated:
				_particles(canvas, target + Vector2(0, 17), tint, progress * 0.7, 9, "flame")
				for side in [-1, 1]:
					var wing := PackedVector2Array([target, target + Vector2(side * 17, -20), target + Vector2(side * 48, -34 - progress * 18), target + Vector2(side * 39, -4), target])
					canvas.draw_colored_polygon(wing, Color(tint, fade * 0.44))
					canvas.draw_polyline(wing, Color(tint, fade), 2, true)
	if event.amount > 0.0:
		var heals: bool = event.kind in ["health_regeneration", "life_steal", "revive"]
		var number := roundi(float(event.amount))
		if number > 0:
			canvas.draw_string(ThemeDB.fallback_font, target + Vector2(9, -43 - progress * 26),
				("+" if heals else "−") + str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(tint, fade))

static func _particles(canvas: CanvasItem, point: Vector2, tint: Color, time: float, count: int, shape: String) -> void:
	var density := count if Visuals.decorative() else mini(2, count)
	for index in density:
		var phase := fposmod(time * 1.7 + index * 0.173, 1.0)
		var center := point + Vector2(sin(index * 4.7 + phase * 3.4) * 24.0, -phase * 41.0)
		var color := Color(tint, (1.0 - phase) * 0.82)
		match shape:
			"flame":
				canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(-4, 3), center + Vector2(0, -10), center + Vector2(5, 3)]), color)
			"ice":
				canvas.draw_line(center + Vector2(-4, -4), center + Vector2(4, 4), color, 2, true)
				canvas.draw_line(center + Vector2(4, -4), center + Vector2(-4, 4), color, 2, true)
			"heal":
				canvas.draw_line(center + Vector2(-4, 0), center + Vector2(4, 0), color, 2, true)
				canvas.draw_line(center + Vector2(0, -4), center + Vector2(0, 4), color, 2, true)
			_:
				canvas.draw_circle(center, 4 + phase * 5, Color(tint, color.a * 0.62), true, -1, true)

static func _ring(canvas: CanvasItem, point: Vector2, radius: float, progress: float, tint: Color) -> void:
	var span := maxf(4.0, radius * sqrt(progress))
	canvas.draw_circle(point, span, Color(tint, (1.0 - progress) * 0.12), true, -1, true)
	canvas.draw_arc(point, span, 0, TAU, 32, Color(tint, 1.0 - progress), 4, true)

static func _projectile(canvas: CanvasItem, origin: Vector2, target: Vector2, tint: Color, radius: float) -> void:
	canvas.draw_line(origin, target, Color(tint, tint.a * 0.55), radius + 1, true)
	canvas.draw_circle(target, radius + 5, Color(tint, tint.a * 0.30), true, -1, true)
	canvas.draw_circle(target, radius, tint, true, -1, true)
