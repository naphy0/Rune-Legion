extends Control

const CELEBRATION_TIME := 0.55

const Battle := preload("res://game/progression/auto_battle.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Numbers := preload("res://game/components/combat_numbers.gd")
const NUMBER_FONT := preload("res://assets/fonts/LiberationSerif-Regular.ttf")
var number_font := FontVariation.new()

const TacticalArt := preload("res://game/components/tactical_art.gd")
const STRUCTURE_LOOPS: Dictionary = preload("res://assets/visuals/animation/tactical_structures/a4c.json").data

const Sprites := preload("res://game/components/unit_sprite.gd")
const UI := preload("res://game/components/ui_kit.gd")
const RelicEffects := preload("res://game/screens/relic_effects.gd")
const Art := Sprites.Art
const Motion := Battle.CombatAnimation
const Settings := preload("res://game/components/visual_settings.gd")
const Display := preload("res://game/components/unit_display.gd")

signal picked(slot: int)
signal deployed(key: String, point: Vector2)
signal watchtower_dropped(key: String)
signal absorption_dropped(donor: String, target: String, destination: Vector2)
signal absorption_hover(donor: String, target: String)

const DRAG_DISTANCE := 12.0
const OUTLINE_PADDING := 6
const FRIENDLY_SCALE := 1.24
const COMBATANT_VISUAL_SCALE := 1.2
const SPRITE_EXTENT := 108.0
const STRUCTURE_FOOT_OFFSET := Vector2(0, 21)
const TOWER_ART_SCALE := 0.285
const TOWER_ARCHER_SCALE := 0.43
const TOWER_DROP_SCALE := 1.5
const TOWER_CABIN_ART_BOUNDS := Rect2(192, 251, 542, 313)
const BARRICADE_ART_SCALE := 0.335
const STRUCTURE_HEIGHT := {
	"decoy_dummy": 138.0,
	"healing_fountain": 207.0, "command_banner": 220.0,
}
const FOOT_OFFSET := 33.0
const REGULAR_FACTOR := 0.86
const OUTLINE_CACHE_LIMIT := 256
static var outlines := {}
var environment: Texture2D
var environment_chapter := ""
var environment_slot := -1
var previous_environment: Texture2D
var environment_fade: Tween
var environment_opacity := 1.0
# Project the combat plane onto the foreground of the chapter artwork.
const GROUND_ORIGIN := Vector2(0, 406)
const GROUND_SCALE := Vector2(1, 0.375)

static func ground_point(point: Vector2) -> Vector2:
	return GROUND_ORIGIN + point * GROUND_SCALE

static func world_point(point: Vector2) -> Vector2:
	return (point - GROUND_ORIGIN) / GROUND_SCALE

func _hero_anchor(slot: int) -> Vector2:
	if slot >= 0 and slot == run.watchtower_slot():
		return _tower_platform() - Vector2(0, FOOT_OFFSET * REGULAR_FACTOR)
	return ground_point(run.deployment_position(slot))

func _tower_platform() -> Vector2:
	var tower: Dictionary = TacticalArt.STRUCTURES.wooden_watchtower
	# Seat the Archer's head in the opening between the opaque roof and railing.
	var cabin_pivot := Vector2(tower.mount_anchor[0], tower.mount_anchor[1] + 17.0)
	return _structure_bounds("wooden_watchtower", Run.FIXED_STRUCTURES.wooden_watchtower).position + cabin_pivot * TOWER_ART_SCALE

func watchtower_cabin_bounds() -> Rect2:
	var bounds := _structure_bounds("wooden_watchtower", Run.FIXED_STRUCTURES.wooden_watchtower)
	return Rect2(bounds.position + TOWER_CABIN_ART_BOUNDS.position * TOWER_ART_SCALE,
		TOWER_CABIN_ART_BOUNDS.size * TOWER_ART_SCALE)

func watchtower_drop_bounds() -> Rect2:
	var cabin := watchtower_cabin_bounds()
	var extent := cabin.size * TOWER_DROP_SCALE
	return Rect2(cabin.get_center() - extent * 0.5, extent)

func hero_guide_bounds(slot: int) -> Rect2:
	return Rect2(_hero_anchor(slot) - Vector2(56, 116), Vector2(112, 158))

func _structure_bounds(id: String, position: Vector2) -> Rect2:
	var art: Dictionary = TacticalArt.STRUCTURES[id]
	var scale_px := TOWER_ART_SCALE if id == "wooden_watchtower" else BARRICADE_ART_SCALE
	var anchor := Vector2(art.ground_anchor[0], art.ground_anchor[1]) * scale_px
	return Rect2(ground_point(position) + STRUCTURE_FOOT_OFFSET - anchor,
		Vector2(art.canvas[0], art.canvas[1]) * scale_px)

func _tower_offset(unit: Dictionary) -> Vector2:
	var display := battle if battle != null else preview
	if unit.get("visual_tower_preview", false) or (display != null and display.tactical.occupies_tower(unit)
			and not unit.get("visual_detached", false)):
		return _tower_platform() - ground_point(Run.FIXED_STRUCTURES.wooden_watchtower) - Vector2(0, FOOT_OFFSET * REGULAR_FACTOR)
	return Vector2.ZERO

var interactive := false
var pointer := -2
var press_point := Vector2.ZERO
var drag_point := Vector2.ZERO
var drag_move_at := -INF
var drag_walk_started := 0.0
var drag_direction := Vector2.RIGHT
var dragged_slot := -1
var tower_hover := false
var drag_visual_point := Vector2.ZERO
var absorption_drop_slot := -1
var absorption_drop_position := Vector2.ZERO
var drop_slot := -1
var dragging := false
var drag_key := ""
var drop_preview := {}

var run: Run
const RELIC_ART := {
	"chain_lightning": "lightning", "explosion": "explosion",
	"damage_reduction": "shield", "meteor": "explosion", "slow": "ice_burst",
}
const MAX_PREMIUM_EFFECTS := 8
const CLASS_VFX_PATH := "res://assets/visuals/animation/class_vfx/"
const CLASS_VFX := preload(CLASS_VFX_PATH + "manifest.json").data
const SKILL_VFX := {"strike": "Knight", "opening_strike": "Archer", "pierce": "Assassin"}
static var class_effect_textures := {}
var combat_art: Dictionary = {}
var finish_animation_time := 0.0
var marked_enemies := {}
var render_units: Array[Dictionary] = []
var battle: Battle
var selected := -1
var absorption_source_slot := -1
var absorbing := false
var visual_time := 0.0
var preview_frame := 0.0
var preview: Battle
var preview_formation: Array[Dictionary] = []
var preview_stats := ""
var preview_stats_width := 0.0
var celebration := {}
var pulse := 1.0

func update_environment() -> void:
	if battle != null:
		return
	var chapter := run.chapter_id
	var slot := Art.battlefield_slot(chapter, run.wave, run.wave_limit())
	if environment != null and chapter == environment_chapter and slot == environment_slot:
		return
	finish_environment_transition()
	var next := Art.premium_battlefield(chapter, slot)
	if next == null:
		if slot >= 0:
			push_warning("Premium environment unavailable for %s, slot %d" % [chapter, slot])
		next = Art.SANCTUM
	if environment != null and environment != next and Settings.decorative():
		previous_environment = environment
		environment_opacity = 0.0
		environment_fade = create_tween()
		environment_fade.tween_method(_fade_environment, 0.0, 1.0, 0.30)
		environment_fade.finished.connect(finish_environment_transition)
	environment = next
	environment_chapter = chapter
	environment_slot = slot
	queue_redraw()

func _fade_environment(opacity: float) -> void:
	if not Settings.decorative():
		finish_environment_transition()
		return
	environment_opacity = opacity
	queue_redraw()

func finish_environment_transition() -> void:
	if environment_fade != null:
		environment_fade.kill()
		environment_fade = null
	previous_environment = null
	environment_opacity = 1.0
	queue_redraw()

func release_environment() -> void:
	finish_environment_transition()
	environment = null
	environment_chapter = ""
	environment_slot = -1

var preview_state: Array = []

func refresh_preview() -> void:
	var state: Array = [run.get_instance_id(), run.active, run.chapter_id, run.difficulty, run.wave,
		run.modifier_id, run.battle_seed, run.army, run.shop.state.slots, run.research_snapshot]
	if state != preview_state or (preview == null and run.active):
		preview_state = state.duplicate(true)
		preview = Battle.new(run, true) if run.active else null
		preview_formation.clear()
		if preview != null:
			for unit in preview.units:
				if unit.friendly:
					preview_formation.append(unit)
			preview_formation.sort_custom(_depth_order)
	var hero := run.hero_at(selected) if run.active else {}
	preview_stats = "" if hero.is_empty() else "Lv %d  ·  ATK %d  ·  DEF %d" % [hero.level, hero.attack, hero.defense]
	preview_stats_width = ceilf(ThemeDB.fallback_font.get_string_size(preview_stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 18
	queue_redraw()

func celebrate(slot: int, tint: Color) -> void:
	if not Settings.decorative() or slot < 0 or slot >= run.army.size():
		return
	celebration = {"position": run.deployment_position(slot), "tint": tint}
	pulse = 0.0
	create_tween().tween_property(self, "pulse", 1.0, CELEBRATION_TIME)

func animate(delta: float) -> void:
	if battle == null and visible and run != null and run.active and (
			Settings.decorative() or (preview != null and not preview.tactical.structures.is_empty())):
		visual_time += delta
		if visual_time >= preview_frame:
			preview_frame = visual_time + 1.0 / 30.0
			queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not interactive or pointer != -2:
		return
	if event is InputEventScreenTouch and event.pressed:
		_begin_pointer(event.index, event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_begin_pointer(-1, event.position)

func _begin_pointer(index: int, point: Vector2) -> void:
	pointer = index
	press_point = point
	dragged_slot = _hit(point, -1, false, true)
	if dragged_slot >= 0 and selected >= 0 and selected < run.army.size() and not run.unit_key(selected).is_empty():
		var nearest := _hero_anchor(dragged_slot).distance_to(point)
		if _hero_anchor(selected).distance_to(point) <= nearest + 7.0:
			dragged_slot = selected
	drag_key = run.unit_key(dragged_slot)
	accept_event()

func _input(event: InputEvent) -> void:
	if pointer == -2:
		return
	if not interactive or battle != null:
		cancel_pointer()
		return
	var inverse := get_global_transform_with_canvas().affine_inverse()
	if event is InputEventScreenDrag and event.index == pointer:
		_move_pointer(inverse * event.position)
	elif event is InputEventScreenTouch and event.index == pointer and not event.pressed:
		if event.canceled:
			cancel_pointer()
		else:
			_release_pointer(inverse * event.position)
	elif pointer == -1 and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion:
			_move_pointer(inverse * event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_release_pointer(inverse * event.position)

func _hit(point: Vector2, exclude := -1, cycle := false, include_sprite := false) -> int:
	var best := -1
	var distance := 40.0
	for slot in run.army.size():
		if slot == exclude or run.unit_key(slot).is_empty():
			continue
		var gap := _hero_anchor(slot).distance_to(point)
		if gap <= distance:
			best = slot
			distance = gap
	if cycle and best >= 0 and selected >= 0 and not run.unit_key(selected).is_empty():
		if _hero_anchor(selected).distance_to(point) <= distance + 7.0:
			for offset in range(1, run.army.size() + 1):
				var slot := (selected + offset) % run.army.size()
				if not run.unit_key(slot).is_empty() and _hero_anchor(slot).distance_to(point) <= distance + 7.0:
					return slot
	if best < 0 and include_sprite:
		# Keep the existing ground hit priority. A tap higher on the art
		# selects the frontmost character whose enlarged sprite it touches.
		var front := -INF
		for slot in run.army.size():
			if slot == exclude or run.unit_key(slot).is_empty():
				continue
			var anchor := _hero_anchor(slot)
			if anchor.y < front:
				continue
			var hero := run.hero_at(slot)
			var multiplier := REGULAR_FACTOR * FRIENDLY_SCALE * COMBATANT_VISUAL_SCALE
			var feet := anchor + Vector2(0, FOOT_OFFSET * REGULAR_FACTOR)
			var unit := {
				"kind": hero["class"], "display_name": hero.subclass, "visual_stage": hero.visual_stage,
				"friendly": true, "slot": slot,
			}
			var frame := Motion.frame_for(Motion.actor_for(unit), unit, "idle", visual_time)
			var bounds: Rect2
			if frame.has("bounds"):
				var local: Rect2 = frame.bounds
				bounds = Rect2(feet + local.position * multiplier, local.size * multiplier)
			else:
				var extent := sprite_extent(Sprites.icon(hero)) * multiplier
				bounds = Rect2(feet - Vector2(extent.x * 0.5, extent.y), extent)
			if bounds.has_point(point):
				best = slot
				front = anchor.y
	return best

static func sprite_extent(asset: Texture2D) -> Vector2:
	var dimensions := asset.get_size()
	return dimensions * (SPRITE_EXTENT / maxf(dimensions.x, dimensions.y))

func _move_pointer(point: Vector2) -> void:
	if drag_key.is_empty():
		return
	dragging = dragging or point.distance_to(press_point) >= DRAG_DISTANCE
	if not dragging:
		return
	var next := world_point(point) if absorbing or dragged_slot == run.watchtower_slot() else run.deployment_position(dragged_slot) + (point - press_point) / GROUND_SCALE
	next = next.clamp(Run.DEPLOYMENT.position, Run.DEPLOYMENT.end)
	tower_hover = _can_hover_tower(point)
	drag_visual_point = next
	var prior := run.deployment_position(dragged_slot) if drag_move_at == -INF else drag_point
	if not next.is_equal_approx(prior):
		if visual_time - drag_move_at > Motion.MOVE_GRACE:
			drag_walk_started = visual_time
		drag_move_at = visual_time
		if absf(next.x - prior.x) > 0.06:
			drag_direction = Vector2.RIGHT if next.x > prior.x else Vector2.LEFT
	drag_point = next
	if absorbing:
		var target_slot := _hit(point, dragged_slot, false, true)
		if target_slot != drop_slot:
			drop_slot = target_slot
			var target := run.unit_key(drop_slot)
			drop_preview = run.preview_absorption(target, drag_key)
			absorption_hover.emit(drag_key, target if not drop_preview.is_empty() else "")
	queue_redraw()

func _can_hover_tower(point: Vector2) -> bool:
	if absorbing or dragged_slot < 0 or run.shop.slot_of("wooden_watchtower") < 0 or not watchtower_drop_bounds().has_point(point):
		return false
	var occupant := run.watchtower_slot()
	return (occupant < 0 or occupant == dragged_slot) and run.hero_at(dragged_slot).get("class") == "Archer"

func _release_pointer(point: Vector2) -> void:
	_move_pointer(point)
	var key := drag_key
	var target := run.unit_key(drop_slot)
	var empty_ground := drop_slot < 0
	var was_dragging := dragging
	var destination := drag_point
	var tower_drop := tower_hover
	var invalid_tower_drop := not absorbing and not tower_drop and run.shop.slot_of("wooden_watchtower") >= 0 and watchtower_cabin_bounds().has_point(point)
	cancel_pointer()
	get_viewport().set_input_as_handled()
	if was_dragging:
		if tower_drop:
			watchtower_dropped.emit(key)
		elif invalid_tower_drop:
			return
		elif absorbing and not empty_ground:
			absorption_dropped.emit(key, target, world_point(point))
		elif not absorbing or empty_ground:
			deployed.emit(key, destination)
	elif point.distance_to(press_point) < DRAG_DISTANCE:
		picked.emit(_hit(point, -1, not absorbing, true))

func cancel_pointer() -> void:
	var had_preview := not drop_preview.is_empty()
	pointer = -2
	dragged_slot = -1
	tower_hover = false
	drag_move_at = -INF
	drag_direction = Vector2.RIGHT
	drop_slot = -1
	dragging = false
	drag_key = ""
	drop_preview = {}
	if had_preview:
		absorption_hover.emit("", "")
	queue_redraw()

func preparation_units() -> Array:
	if preview == null:
		return []
	var moving_slot := dragged_slot if dragging else absorption_drop_slot
	if moving_slot < 0:
		return preview_formation
	var units := preview_formation.filter(func(unit): return unit.slot != moving_slot)
	for unit in preview_formation:
		if unit.slot == moving_slot:
			var moving: Dictionary = unit.duplicate()
			moving.visual_detached = true
			moving.position = drag_visual_point if dragging else absorption_drop_position
			if dragging and tower_hover:
				moving.position = Run.FIXED_STRUCTURES.wooden_watchtower
				moving.visual_tower_preview = true
				moving.visual_direction = Vector2.RIGHT
			elif dragging:
				moving.visual_move_at = drag_move_at
				moving.visual_walk_started = drag_walk_started
				moving.visual_direction = drag_direction
			units.append(moving)
			break
	return units

static func _depth_order(a: Dictionary, b: Dictionary) -> bool:
	if a.position.y != b.position.y:
		return a.position.y < b.position.y
	if a.friendly != b.friendly:
		return a.friendly
	return a.slot < b.slot

func _draw_environment(texture: Texture2D, opacity: float) -> void:
	var native := texture.get_size()
	# Use the displayed aspect ratio without changing the field's input space.
	var display_size := size * scale
	var shown := display_size / maxf(display_size.x / native.x, display_size.y / native.y)
	draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Rect2((native - shown) * 0.5, shown), Color(1.0, 1.0, 1.0, opacity))

const AddedArt := preload("res://game/components/assignment4_art.gd")
var added_art := AddedArt.new()
var structure_art := AddedArt.new()
const MAX_ADDED_EFFECTS := 12
const STATUS_ACCENTS := ["tactical_burn_application", "tactical_poison_application", "tactical_chill_application", "frost_dragon_chilled"]
const BARRIER_ART := ["judgment_barrier_raise", "pharaoh_barrier", "emperor_guard", "shield_bearer_barrier"]

func _draw_added_clip(id: String, position: Vector2, ms: float, angle := 0.0,
		width := 0.0, emphasis := 1.0, opacity := 1.0) -> bool:
	var spec: Dictionary = AddedArt.COMBAT.get(id, {})
	if spec.is_empty():
		return false
	var row := AddedArt.frame(spec, ms)
	if row.is_empty():
		return false
	var image := added_art.texture(row[0])
	if image == null:
		return false
	var display := Vector2(spec.size[0], spec.size[1]) * emphasis
	if width > 0.0:
		display.x = width
	var ratio := display / Vector2(spec.canvas[0], spec.canvas[1])
	var offset := Vector2(row[2] - spec.anchor[0], row[3] - spec.anchor[1]) * ratio
	draw_set_transform(position, angle)
	draw_texture_rect(image, Rect2(offset, image.get_size() * ratio), false, Color(1, 1, 1, opacity))
	draw_set_transform(Vector2.ZERO)
	return true

func _effect_emphasis(id: String, spec: Dictionary, victim: Dictionary) -> float:
	if id == "tactical_ricochet_tracer" or id in STATUS_ACCENTS:
		return 1.18
	if id.begins_with("jester_"):
		return 1.60
	if spec.attachment == "area":
		return 1.12
	if id in BARRIER_ART:
		return 1.12
	if spec.attachment == "projectile":
		return 1.35
	var reference_height := 108.0 * _body_scale(victim) if not victim.is_empty() else 126.0
	return clampf(reference_height * 1.20 / float(spec.size[1]), 1.08, 1.65)

func _draw_added_events(ground_layer: bool) -> void:
	if not Settings.decorative():
		if ground_layer:
			added_art.clear()
		return
	var drawn := 0
	var time := battle.elapsed + finish_animation_time
	var events := battle.advanced_fx.events
	for index in range(events.size() - 1, -1, -1):
		var event: Dictionary = events[index]
		var spec: Dictionary = AddedArt.COMBAT[event.id]
		if time < event.at or time >= event.until:
			continue
		var raised_impact: bool = spec.ground and event.id.ends_with("_impact")
		if spec.ground != ground_layer and not (raised_impact and not ground_layer):
			continue
		var actor: Dictionary = event.actor
		if event.state == "barrier" and (actor.hp <= 0.0 or actor.get("enemy_shield", 0.0) <= 0.0):
			continue
		if event.state == "chill" and (actor.hp <= 0.0 or time >= actor.get("chilled_until", 0.0)):
			continue
		var point: Vector2 = actor.get("position", event.point)
		var feet := ground_point(point) + Vector2(0, 27)
		var low: bool = spec.ground or event.id in STATUS_ACCENTS
		var center := feet if low else _body_point(point, actor, Vector2(0, -54))
		var fraction: float = (time - event.at) / (event.until - event.at)
		var ms: float = (time - event.at) * 1000.0 if spec.loop else fraction * spec.ms
		var angle := 0.0
		var width := 0.0
		if event.origin != Vector2.INF:
			var source := ground_point(event.origin) + Vector2(0, -29)
			var delta := center - source
			angle = delta.angle()
			if event.id == "tactical_ricochet_tracer":
				center = source.lerp(center, clampf(ms / spec.ms, 0.0, 1.0))
			elif spec.attachment == "projectile":
				center = source.lerp(center, 0.5)
				width = clampf(delta.length(), 32.0, float(spec.size[0]) * 1.6)
		var emphasis := _effect_emphasis(event.id, spec, actor)
		var opacity := 1.0
		if raised_impact and not ground_layer:
			# Keep the ground footprint readable through sprites for the first part of the impact.
			opacity = 0.42 * (1.0 - smoothstep(0.16, 0.60, fraction))
			if opacity <= 0.0:
				continue
		if _draw_added_clip(event.id, center, ms, angle, width, emphasis, opacity):
			drawn += 1
			if drawn >= MAX_ADDED_EFFECTS:
				break

func _draw_added_warning(warning: Dictionary) -> void:
	if not Settings.decorative() or battle.elapsed >= warning.due or warning.unit.hp <= 0.0:
		return
	var mapping := Battle.AdvancedEffects
	var id := mapping.hostile(warning.unit, mapping.Cue.WARNING, warning.phase)
	if id.is_empty():
		return
	var spec: Dictionary = AddedArt.COMBAT[id]
	var point: Vector2 = warning.point if spec.attachment == "area" else warning.unit.position
	var age: float = battle.elapsed + Battle.CombatAnimation.ABILITY_WARNING_TIME - warning.due
	var center := ground_point(point) + Vector2(0, 27)
	var emphasis := 1.08
	if spec.attachment != "area":
		center = _body_point(point, warning.unit, Vector2(0, -116))
		emphasis = 1.48
	_draw_added_clip(id, center, age * 1000.0, 0.0, 0.0, emphasis)

func release_combat_art() -> void:
	combat_art.clear()
	added_art.clear()
	structure_art.clear()

func _draw_premium_effects() -> void:
	var drawn := 0
	if not Settings.decorative():
		combat_art.clear()
		return
	for index in range(battle.relics.events.size() - 1, -1, -1):
		var event: Dictionary = battle.relics.events[index]
		if not event.get("assignment4", "").is_empty():
			continue
		var effect: String = RELIC_ART.get(event.kind, "")
		if not effect.is_empty() and _paint_combat_effect(effect, event, 0.44):
			drawn += 1
			if drawn == MAX_PREMIUM_EFFECTS:
				return
	for index in range(battle.effects.size() - 1, -1, -1):
		var event: Dictionary = battle.effects[index]
		if event.heal or event.has("jester_burst") or not _class_effect(event).is_empty():
			continue
		var effect := "sword_slash" if not event.ranged else "hit_spark"
		var delay: float = event.get("impact_delay", 0.0)
		if event.age >= delay and event.age < delay + 0.31 and _paint_combat_effect(effect, event, 0.31, delay, _impact_point(event)):
			drawn += 1
			if drawn == MAX_PREMIUM_EFFECTS:
				break

func _body_scale(unit: Dictionary) -> float:
	var base := 1.65 if unit.get("boss", false) else (1.05 if unit.get("elite", false) else REGULAR_FACTOR)
	var factor := FRIENDLY_SCALE if unit.get("friendly", false) else (1.08 if unit.get("boss", false) else 1.16)
	return base * factor * COMBATANT_VISUAL_SCALE

func _body_point(world: Vector2, unit: Dictionary, socket: Vector2) -> Vector2:
	var base := 1.65 if unit.get("boss", false) else (1.05 if unit.get("elite", false) else REGULAR_FACTOR)
	return ground_point(world) + _tower_offset(unit) + Vector2(0, FOOT_OFFSET * base) + socket * _body_scale(unit)

func _impact_point(event: Dictionary) -> Vector2:
	var target: Dictionary = event.get("target", {})
	return _body_point(target.get("position", event.to), target, Vector2(0, -54))

func _projectile_origin(event: Dictionary) -> Vector2:
	var bow_release: bool = event.get("visual_action", "") == "ranged"
	var socket := Vector2(44, -58) if bow_release else Vector2(31, -64)
	if event.to.x < event.from.x:
		socket.x = -socket.x
	var source: Dictionary = event.get("source", {})
	if bow_release and event.get("tower_shot", false):
		# The sprite is drawn at cabin scale with its feet on the platform.
		return _tower_platform() + socket * _body_scale(source) * TOWER_ARCHER_SCALE
	return _body_point(event.from, source, socket)

func _paint_combat_effect(effect: String, event: Dictionary, lifetime: float, delay := 0.0, point_override := Vector2.INF) -> bool:
	var age: float = event.age - delay
	if age < 0.0 or age >= lifetime:
		return false
	var progress := age / lifetime
	var origin := ground_point(event.from)
	var target := ground_point(event.to)
	var point := target + Vector2(0, -18) if point_override == Vector2.INF else point_override
	var angle := 0.0
	if effect in ["sword_slash", "fireball"]:
		angle = (target - origin).angle()
	if effect == "fireball":
		angle = (_impact_point(event) - _projectile_origin(event)).angle()
	var frame := Motion.sample("effects", effect.replace("_", "-"), age, lifetime)
	var texture: Texture2D
	var bounds: Rect2
	if not frame.is_empty():
		if frame.get("empty", false):
			return true
		texture = frame.texture
		bounds = frame.bounds
		if effect in ["fireball", "hit_spark"]:
			bounds = Rect2(bounds.position * 0.59, bounds.size * 0.59)
	else:
		if not combat_art.has(effect):
			combat_art[effect] = Art.premium_combat_effect(effect)
		texture = combat_art[effect]
		if texture == null:
			return false
		var extent := texture.get_size()
		extent *= lerpf(116.0, 146.0, progress) / maxf(extent.x, extent.y)
		bounds = Rect2(-extent * 0.5, extent)
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE / scale, 0.0, point) * Transform2D(angle, Vector2.ZERO))
	draw_texture_rect(texture, bounds, false, Color(1, 1, 1, (1.0 - progress) * 0.86))
	draw_set_transform(Vector2.ZERO)
	return true

func _draw() -> void:
	if run == null:
		return
	if previous_environment != null:
		_draw_environment(previous_environment, 1.0)
	_draw_environment(environment if environment != null else Art.SANCTUM, environment_opacity)
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#150f2533"))
	var display := battle if battle != null else preview
	if battle == null and dragging and not absorbing and not tower_hover:
		var ground := Rect2(ground_point(Run.DEPLOYMENT.position), Run.DEPLOYMENT.size * GROUND_SCALE)
		draw_rect(ground, Color("#b3e7c321"))
		draw_rect(ground, Color("#b3e7c387"), false, 2)
	var health_bars: Array[Dictionary] = []
	if battle != null:
		draw_set_transform(GROUND_ORIGIN + Vector2(0, 27), 0.0, GROUND_SCALE)
		RelicEffects.draw_ground(self, battle)
		draw_set_transform(Vector2.ZERO)
		_draw_added_events(true)
		for warning: Dictionary in battle.ability_events:
			_draw_added_warning(warning)
			_draw_warning(warning)
	if display != null:
		var structure_time := visual_time if battle == null else battle.elapsed + finish_animation_time
		_draw_structures(display, structure_time)
		var tower: Variant = display.tactical.structure("wooden_watchtower")
		var mounted := false
		render_units.clear()
		if battle != null:
			var time := battle.elapsed + finish_animation_time
			marked_enemies.clear()
			for unit: Dictionary in battle.units:
				if unit.friendly and unit.hp > 0.0 and unit.get("visual_marked_slot", -1) >= 0:
					marked_enemies[unit.visual_marked_slot] = true
				if Motion.visible_health(unit, time) > 0.0 or (not unit.friendly and time - unit.get("visual_death_at", -INF) < Motion.DEATH_TIME):
					render_units.append(unit)
			render_units.sort_custom(_depth_order)
			_draw_special_effects(time)
		else:
			render_units.assign(preparation_units())
		for unit in render_units:
			_draw_unit(unit, health_bars)
			if not _tower_offset(unit).is_zero_approx():
				_draw_tower_foreground()
				if tower != null:
					_draw_tower_torches(tower.position, structure_time)
					mounted = true
			if battle != null and unit.hp > 0:
				RelicEffects.draw_states(self, battle, unit, ground_point(unit.position))
		if tower != null and not mounted:
			_draw_tower_torches(tower.position, structure_time)
	if battle == null and not dragging and not preview_stats.is_empty() and preview != null:
		var point := _hero_anchor(selected)
		var feet := point + Vector2(0, 29)
		draw_arc(feet, 31, 0, TAU, 32, Color("#26182a"), 6.0, true)
		draw_arc(feet, 31, 0, TAU, 32, UI.GOLD, 2.8, true)
		var card := Rect2(point + Vector2(64, -129), Vector2(preview_stats_width, 31))
		draw_rect(card, Color("#191223ee"))
		draw_rect(card, UI.LINE, false, 1.0)
		draw_string(ThemeDB.fallback_font, card.position + Vector2(9, 22), preview_stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.IVORY)
	if battle == null and not drop_preview.is_empty():
		var point := _hero_anchor(drop_slot)
		draw_arc(point, minf(46.0, size.y - point.y - 3.0), 0, TAU, 40, UI.GOLD, 4, true)
		var badge := Rect2(point + Vector2(-56, -108), Vector2(112, 30))
		draw_rect(badge, Color("#211631"))
		draw_rect(badge, UI.GOLD, false, 1.5)
		draw_string(UI.SERIF, badge.position + Vector2(0, 22), "+%d / +%d LV" % [drop_preview.gain, drop_preview.conversion_gain], HORIZONTAL_ALIGNMENT_CENTER, 112, 20, UI.GOLD)
	if battle != null:
		_draw_premium_effects()
		_draw_added_events(false)
	_draw_health_bars(health_bars)
	if battle != null:
		RelicEffects.draw_events(self, battle, ground_point)
		_draw_skill_feedback()
	if display != null:
		for effect in display.effects:
			_draw_effect(effect)
	if battle != null:
		_draw_combat_numbers(battle.elapsed + finish_animation_time)
	if Settings.decorative() and pulse < 1.0 and not celebration.is_empty():
		draw_celebration(self, ground_point(celebration.position), pulse, celebration.tint)

static func draw_celebration(canvas: CanvasItem, center: Vector2, phase: float, color: Color) -> void:
	var tint := Color(color, 1.0 - phase)
	canvas.draw_arc(center, 21.0 + phase * 54.0, 0, TAU, 40, tint, 3.0, true)
	for ray in 8:
		var direction := Vector2.from_angle(ray * TAU / 8.0 + phase)
		canvas.draw_circle(center + direction * (30.0 + phase * 48.0), 3.0, tint, true, -1, true)

func _draw_ground_effect(id: String, feet: Vector2, width: float, age: float, anchor: float) -> void:
	var texture := TacticalArt.frame(id, age)
	if texture != null:
		var extent := texture.get_size() * width / texture.get_width()
		draw_texture_rect(texture, Rect2(feet - extent * Vector2(0.5, anchor), extent), false)

func _draw_tower_foreground() -> void:
	draw_texture_rect(TacticalArt.tower_foreground(),
		_structure_bounds("wooden_watchtower", Run.FIXED_STRUCTURES.wooden_watchtower), false)

static func _structure_loop_row(clip: Dictionary, time: float) -> Array:
	var age := fposmod(time * 1000.0, float(clip.duration))
	for row: Array in clip.frames:
		age -= float(row[1])
		if age < 0.0:
			return row
	return clip.frames.back()

func _draw_structure_layer(row: Array, origin: Vector2, scale_px: Vector2) -> void:
	var texture := structure_art.texture("res://assets/visuals/animation/tactical_structures/" + row[0])
	if texture != null:
		draw_texture_rect(texture, Rect2(origin + Vector2(row[2], row[3]) * scale_px,
			Vector2(row[4], row[5]) * scale_px), false)

func _draw_tower_torches(position: Vector2, time: float) -> void:
	var origin := _structure_bounds("wooden_watchtower", position).position
	var ratio := Vector2.ONE * (TOWER_ART_SCALE / 0.325)
	for id: String in ["torch_left", "torch_right"]:
		var clip: Dictionary = STRUCTURE_LOOPS[id]
		var socket := origin + Vector2(clip.attach[0], clip.attach[1]) * TOWER_ART_SCALE
		_draw_structure_layer(_structure_loop_row(clip, time),
			socket - Vector2(clip.anchor[0], clip.anchor[1]) * ratio, ratio)

func _draw_banner(point: Vector2, time: float) -> void:
	var aura: Dictionary = STRUCTURE_LOOPS.range_aura
	_draw_structure_layer(_structure_loop_row(aura, time),
		point - Vector2(aura.anchor[0], aura.anchor[1]), Vector2.ONE)
	var ratio := Vector2(220.0 / 215.0, 220.0 / 237.0)
	var origin := point + STRUCTURE_FOOT_OFFSET - Vector2(110, 220)
	_draw_structure_layer(STRUCTURE_LOOPS.banner_standard.frame, origin, ratio)
	for id: String in ["cloth_wave", "buff_arrows"]:
		_draw_structure_layer(_structure_loop_row(STRUCTURE_LOOPS[id], time), origin, ratio)

func _structure_artwork(id: String, time: float, hit_at: float) -> Dictionary:
	# Authored clips take the animation path. Dedicated static art is the
	# fallback for structures with no compatible clip.
	var clip: Dictionary = TacticalArt.STRUCTURES.get(id, {})
	if not clip.is_empty() and not clip.frames.is_empty():
		return TacticalArt.structure_frame(id, time, hit_at)
	if AddedArt.STRUCTURES.has(id):
		var spec: Dictionary = AddedArt.STRUCTURES[id]
		var sprite := structure_art.texture("structures/" + id + "/static.webp")
		if sprite != null:
			var extent := Vector2(spec.size[0], spec.size[1])
			var ratio := extent / Vector2(spec.dimensions[0], spec.dimensions[1])
			var anchor := Vector2(spec.pivot[0], spec.pivot[1]) * ratio
			return {"texture": sprite, "dedicated_bounds": Rect2(-anchor, extent)}
	return TacticalArt.structure_frame(id, time, hit_at)


static func _structure_hit_active(id: String, time: float, hit_at: float) -> bool:
	if id not in ["decoy_dummy", "reinforced_barricade"] or time < hit_at:
		return false
	var duration := 0.0
	for ms in TacticalArt.STRUCTURES[id].duration_ms:
		duration += float(ms)
	return (time - hit_at) * 1000.0 < duration

func _draw_structures(display: Battle, time: float) -> void:
	for item: Dictionary in display.tactical.structures:
		if item.hp <= 0.0:
			continue
		var point := ground_point(item.position) + STRUCTURE_FOOT_OFFSET
		if item.id == "healing_fountain":
			var radius: float = display.tactical.AURA_RADIUS
			draw_set_transform(point, 0.0, GROUND_SCALE)
			draw_circle(Vector2.ZERO, radius, Color("#96f3ba24"), true, -1, true)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color("#a9f8c4ae"), 2.5, true)
			draw_set_transform(Vector2.ZERO)
		var spec: Dictionary = Run.Shop.DATA.relics[item.id]
		var artwork := _structure_artwork(item.id, time, item.get("visual_hit_at", -INF))
		var texture := TacticalArt.shop_icon(item.id, spec.icon) if artwork.is_empty() else null
		if artwork.is_empty():
			draw_set_transform(point, 0.0, Vector2(1.0, 0.37))
			draw_circle(Vector2.ZERO, 29, Color("#2f1744cc"), true, -1, true)
			draw_arc(Vector2.ZERO, 29, 0.0, TAU, 24, UI.GOLD, 2.0, true)
			draw_set_transform(Vector2.ZERO)
		var bar_offset := -51.0
		if not artwork.is_empty():
			var bounds: Rect2
			if artwork.has("dedicated_bounds"):
				bounds = artwork.dedicated_bounds
				bounds.position += point
			elif item.id in ["wooden_watchtower", "reinforced_barricade"]:
				bounds = _structure_bounds(item.id, item.position)
			else:
				var scale_px: float = float(STRUCTURE_HEIGHT.get(item.id, 104.0)) / float(TacticalArt.STRUCTURES[item.id].static.rect[3])
				var source_rect: Rect2 = artwork.rect
				bounds = Rect2(point + Vector2(-scale_px / 2.0, -scale_px * artwork.baseline) + source_rect.position * scale_px,
					source_rect.size * scale_px)
			bar_offset = bounds.position.y - point.y - 7.0
			if item.id == "reinforced_barricade":
				bar_offset += 306.0 * BARRICADE_ART_SCALE
			if item.id == "command_banner":
				_draw_banner(point - STRUCTURE_FOOT_OFFSET, time)
			else:
				var mirrored: bool = item.id == "decoy_dummy"
				if mirrored:
					draw_set_transform(point, 0.0, Vector2(-1, 1))
					bounds.position -= point
				if STRUCTURE_LOOPS.has(item.id) and not _structure_hit_active(item.id, time, item.get("visual_hit_at", -INF)):
					var clip: Dictionary = STRUCTURE_LOOPS[item.id]
					# Use the established box and ground pivot for both idle and impact artwork.
					var scale_px := bounds.size / Vector2(clip.canvas[0], clip.canvas[1])
					_draw_structure_layer(_structure_loop_row(clip, time), bounds.position, scale_px)
				else:
					draw_texture_rect(artwork.texture, bounds, false)
				if mirrored:
					draw_set_transform(Vector2.ZERO)
		elif texture != null:
			var icon_size := 124.0 if item.id == "guardian_totem" else 46.0
			draw_texture_rect(texture, Rect2(point + Vector2(-icon_size * 0.5, -icon_size), Vector2.ONE * icon_size), false)
		if battle != null and item.hp < item.max_hp:
			draw_rect(Rect2(point + Vector2(-21, bar_offset), Vector2(42, 4)), Color("#241534"))
			draw_rect(Rect2(point + Vector2(-21, bar_offset), Vector2(42.0 * item.hp / item.max_hp, 4)), UI.GOLD)

func _draw_health_bars(health_bars: Array[Dictionary]) -> void:
	var occupied: Array[Rect2] = []
	for health in health_bars:
		var anchor: Rect2 = health.rect
		var bar := anchor
		# Move only colliding readouts. Sprite and interaction anchors stay fixed.
		while _health_bar_overlaps(bar.grow(2), occupied):
			bar.position.y -= 9.0
		occupied.append(bar)
		if bar.position.y != anchor.position.y:
			var x := bar.get_center().x
			draw_line(Vector2(x, bar.end.y), Vector2(x, anchor.end.y), Color("#d3c6a9a0"), 1.5, true)
		draw_rect(bar.grow(1.0), Color("#170c20"))
		draw_rect(bar, Color("#30263c"))
		bar.size.x *= health.ratio
		draw_rect(bar, Color("#91dbab") if health.friendly else Color("#ed7793"))

static func _health_bar_overlaps(bounds: Rect2, occupied: Array[Rect2]) -> bool:
	for other in occupied:
		if other.intersects(bounds):
			return true
	return false

static func silhouette(asset: Texture2D, with_glow := false) -> Dictionary:
	if outlines.has(asset) and (not with_glow or outlines[asset].has("glow")):
		return outlines[asset]
	var source := Motion.take_frame_image(asset)
	if source == null:
		source = asset.get_image()
	if source.is_compressed():
		source.decompress()
	var dimensions := source.get_size()
	source.resize(maxi(1, roundi(dimensions.x * 96.0 / maxi(dimensions.x, dimensions.y))),
		maxi(1, roundi(dimensions.y * 96.0 / maxi(dimensions.x, dimensions.y))), Image.INTERPOLATE_BILINEAR)
	var padding := Vector2i.ONE * OUTLINE_PADDING
	var padded := source.get_size() + padding * 2
	var result: Dictionary = outlines.get(asset, {"source_size": Vector2(source.get_size())})
	var mask := _outline_mask(source)
	if not result.has("border"):
		result.border = outline_texture(mask, padded, padding, 3)
	if with_glow:
		result.glow = outline_texture(mask, padded, padding, OUTLINE_PADDING)
	if not outlines.has(asset) and outlines.size() >= OUTLINE_CACHE_LIMIT:
		outlines.erase(outlines.keys()[0])
	outlines[asset] = result
	return result

static func _outline_mask(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	var white := PackedByteArray()
	white.resize(pixels.size())
	white.fill(255)
	for alpha in range(3, pixels.size(), 4):
		if pixels[alpha] < 90:
			white[alpha] = 0
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, white)

static func outline_texture(mask: Image, padded: Vector2i, padding: Vector2i, radius: int) -> ImageTexture:
	var outline := Image.create_empty(padded.x, padded.y, false, Image.FORMAT_RGBA8)
	var span := Image.create_empty(padded.x, mask.get_height(), false, Image.FORMAT_RGBA8)
	var region := Rect2i(Vector2i.ZERO, mask.get_size())
	var span_region := Rect2i(Vector2i.ZERO, span.get_size())
	var width := 0
	span.blit_rect_mask(mask, mask, region, Vector2i(padding.x, 0))
	# The circular kernel's outer rows use the narrowest horizontal span.
	# Widen it as we progress inward, reusing the work for both halves.
	for y in range(radius, -1, -1):
		var reach := floori(sqrt(float(radius * radius - y * y)))
		while width < reach:
			width += 1
			span.blit_rect_mask(mask, mask, region, Vector2i(padding.x - width, 0))
			span.blit_rect_mask(mask, mask, region, Vector2i(padding.x + width, 0))
		outline.blit_rect_mask(span, span, span_region, Vector2i(0, padding.y + y))
		if y > 0:
			outline.blit_rect_mask(span, span, span_region, Vector2i(0, padding.y - y))
	return ImageTexture.create_from_image(outline)

func _draw_unit(unit: Dictionary, health_bars: Array[Dictionary]) -> void:
	var point: Vector2 = unit.position
	var base_factor := 1.65 if unit.boss else (1.05 if unit.get("elite", false) else REGULAR_FACTOR)
	var factor := base_factor * (FRIENDLY_SCALE if unit.friendly else (1.08 if unit.boss else 1.16))
	var phase := visual_time if battle == null else battle.elapsed + finish_animation_time
	var visible_hp := Motion.visible_health(unit, phase)
	var alive := visible_hp > 0.0
	var pivot := point
	var fade := 1.0
	var tilt := 0.0
	var flash := Color.WHITE
	var ghost: bool = unit.get("visual_tower_preview", false)
	var animation := "idle" if ghost else Motion.state(unit, phase)
	var direction := Motion.pose_direction(unit, animation)
	var facing := -1.0 if direction.x < (-0.06 if unit.friendly else 0.0) else 1.0
	var stretch := Vector2.ONE
	var actor := Motion.actor_for(unit)
	var frame := Motion.frame_for(actor, unit, animation, phase)
	if frame.get("empty", false):
		if not dragging or unit.slot != dragged_slot:
			return
		frame = {}
	if not frame.is_empty():
		var age: float = phase - unit.get("visual_death_at", -INF)
		if not alive:
			fade = clampf(1.0 - (age - Motion.DEATH_TIME * 0.67) / (Motion.DEATH_TIME * 0.33), 0.0, 1.0)
			tilt = facing * (1.0 - fade) * 0.88
			stretch.y = lerpf(0.62, 1.0, fade)
		elif animation == "revive":
			var revived := clampf((phase - unit.visual_revive_at) / Motion.REVIVAL_TIME, 0.0, 1.0)
			fade = lerpf(0.45, 1.0, revived)
			stretch.y *= lerpf(0.72, 1.0, revived)
		elif animation == "hit":
			flash = Color("#ffacae").lerp(Color.WHITE, clampf((phase - unit.visual_hit_at) / Motion.HIT_TIME, 0.0, 1.0))
	elif unit.friendly:
		if not alive:
			fade = clampf(1.0 - (phase - unit.get("visual_death_at", -INF)) / Motion.DEATH_TIME, 0.0, 1.0)
	elif Settings.decorative():
		if alive:
			var step := phase * 16.0 + float(unit.slot)
			var walking := animation == "walk"
			var breath := sin(phase * 3.2 + unit.slot)
			stretch = Vector2(1.0 - breath * 0.012, 1.0 + breath * 0.025)
			if walking:
				pivot.y -= absf(sin(step)) * 5.0
				tilt = sin(step) * 0.07
			var age: float = phase - maxf(unit.get("visual_action_at", -INF), unit.get("visual_cast_at", -INF))
			var action: String = animation
			var aim := (direction * GROUND_SCALE).normalized()
			var motion := sin(PI * clampf(age / Battle.CombatAnimation.ACTION_TIME, 0.0, 1.0))
			match action:
				"melee":
					pivot += aim * motion * 18.0
					tilt += facing * motion * 0.19
				"ranged":
					pivot -= aim * motion * 8.0
					tilt -= facing * motion * 0.14
				"cast":
					pivot.y -= motion * 9.0
					stretch *= Vector2(1.0 + motion * 0.08, 1.0 + motion * 0.09)
				"heal":
					stretch *= Vector2(1.0 + motion * 0.11, 1.0 - motion * 0.045)
					flash = flash.lerp(Color("#b9ffe4"), motion * 0.50)
			if unit.has("ability_warning"):
				var channel := 0.5 + 0.5 * sin(phase * 14.0)
				pivot.y -= channel * 6.0
				flash = flash.lerp(Color("#dfb6ff"), channel * 0.5)
			var hit_age: float = phase - unit.get("visual_hit_at", -INF)
			var reaction := clampf(1.0 - hit_age / Motion.HIT_TIME, 0.0, 1.0) if hit_age >= 0.0 else 0.0
			if reaction > 0.0:
				flash = flash.lerp(Color("#ffacae"), reaction)
				pivot -= aim * reaction * 5.0
				tilt -= facing * reaction * 0.11
			var revival := clampf((phase - unit.get("visual_revive_at", -INF)) / Battle.CombatAnimation.REVIVAL_TIME, 0.0, 1.0)
			stretch.y *= lerpf(0.62, 1.0, revival)
			fade = lerpf(0.45, 1.0, revival)
		else:
			fade = clampf(1.0 - (phase - unit.get("visual_death_at", -INF)) / Battle.CombatAnimation.DEATH_TIME, 0.0, 1.0)
			tilt = facing * (1.0 - fade) * 0.88
			stretch.y = lerpf(0.62, 1.0, fade)
	elif not alive:
		return
	if fade <= 0.0:
		return
	if unit.get("jester_reserve", false):
		flash = flash.lerp(Color("#b1a0ca"), 0.5)
	if ghost:
		fade *= 0.85
	var visual_factor := factor * COMBATANT_VISUAL_SCALE
	var elevation := _tower_offset(unit)
	var mounted := not elevation.is_zero_approx()
	if mounted:
		visual_factor *= TOWER_ARCHER_SCALE
	pivot = ground_point(point) + elevation + (pivot - point) + Vector2(0, FOOT_OFFSET * (base_factor - visual_factor))
	point = ground_point(point) + elevation
	var rarity: String = unit.get("rarity", "")
	var tint := Color(Display.RARITIES.get(rarity, ["", "#e4879f"])[1])
	if unit.friendly and not mounted:
		if battle != null or unit.slot in [selected, absorption_source_slot]:
			draw_arc(point + Vector2(0, 32), 34, 0, TAU, 32, UI.GOLD if unit.slot == selected and battle == null else Color(tint, 0.85), 2.5, true)
		var intense := rarity in ["SSR", "UR"]
		draw_set_transform(point + Vector2(0, 28), 0.0, Vector2(1, 0.3))
		draw_circle(Vector2.ZERO, 39 if intense else 32, Color(tint, fade * (0.23 if intense else 0.16)), true, -1, true)
		draw_arc(Vector2.ZERO, 39 if intense else 32, 0, TAU, 32, Color(tint, fade * 0.52), 2.0, true)
		draw_set_transform(Vector2.ZERO)
	var asset: Texture2D = frame.get("texture")
	if asset == null:
		asset = Sprites.icon({"class": unit.kind, "subclass": unit.display_name, "visual_stage": unit.visual_stage}) if unit.friendly else Sprites.fallback(unit.kind, true)
	if not unit.friendly:
		if frame.get("faces_left", false):
			facing *= -1.0
		if not asset is AtlasTexture and not unit.boss:
			var region: Dictionary = Run.Campaign.DATA.chapters.get(run.chapter_id, {})
			flash = flash.lerp(Color(region.get("color", "#ca83b0")), 0.13)
	var feet := point + Vector2(0, FOOT_OFFSET * base_factor)
	if not mounted:
		draw_circle(feet, 26, Color("#100d1c99"), true, -1, true)
	if battle != null and unit.hp > 0.0 and unit.friendly:
		_draw_ground_effect("healing_circle", feet, 106.0 * visual_factor, phase - unit.get("visual_heal_at", -INF), 0.72)
		_draw_ground_effect("phoenix_revival", feet, 138.0 * visual_factor, phase - unit.get("visual_revive_at", -INF), 0.84)
	draw_set_transform(pivot, tilt, Vector2(facing, 1) * visual_factor * stretch)
	var extent := sprite_extent(asset)
	var sprite_bounds := Rect2(Vector2(-extent.x / 2.0, FOOT_OFFSET - extent.y), extent)
	if not frame.is_empty():
		sprite_bounds = frame.bounds
		sprite_bounds.position.y += FOOT_OFFSET
		extent = sprite_bounds.size
	if alive and battle != null:
		var shield_tint := Color.TRANSPARENT
		if not unit.friendly and battle.elapsed < unit.get("enemy_shield_until", 0.0) and unit.get("enemy_shield", 0.0) > 0.0:
			var mapping := Battle.AdvancedEffects
			var barrier := mapping.hostile(unit, mapping.Cue.BARRIER, unit.get("phase", 0))
			var has_barrier := Settings.decorative() and not barrier.is_empty() and battle.advanced_fx.has_state(unit, "barrier", phase)
			if not has_barrier:
				shield_tint = Color("#e8ca83")
		if shield_tint.a > 0.0:
			var radius := sprite_bounds.size.length() * 0.5 + 6.0
			draw_circle(sprite_bounds.get_center(), radius, Color(shield_tint, 0.12), true, -1, true)
			draw_arc(sprite_bounds.get_center(), radius, 0, TAU, 48, Color(shield_tint, 0.82), 2.5, true)
	if unit.friendly:
		var mask := silhouette(asset, rarity in ["SSR", "UR"])
		var padding := extent / Vector2(mask.source_size) * OUTLINE_PADDING
		var outline_bounds := Rect2(sprite_bounds.position - padding, extent + padding * 2)
		if rarity in ["SSR", "UR"]:
			var glow := 0.29 + sin(phase * 3.0) * 0.09 if Settings.decorative() else 0.29
			draw_texture_rect(mask.glow, outline_bounds, false, Color(tint, fade * glow))
		draw_texture_rect(mask.border, outline_bounds, false, Color(tint, fade))
	draw_texture_rect(asset, sprite_bounds, false, Color(flash, fade))
	if battle != null and unit.friendly and TacticalArt.shield_active(unit, phase):
		var shield := TacticalArt.frame("protective_shield", phase)
		var side := sprite_bounds.size.length() + 12.0
		var bubble := Rect2(sprite_bounds.get_center() - Vector2.ONE * side / 2.0, Vector2.ONE * side)
		draw_texture_rect(shield, bubble, false)
	draw_set_transform(Vector2.ZERO)
	if not alive or ghost:
		return
	var bar_width := 52.0 * factor / base_factor
	var bar := Rect2(Vector2(point.x - bar_width * 0.5, maxf(2.0, pivot.y + sprite_bounds.position.y * visual_factor - 7)), Vector2(bar_width, 5))
	if battle != null and not unit.friendly and unit.hp > 0.0 and marked_enemies.has(unit.slot):
		var mark := TacticalArt.frame("hunters_mark", phase)
		draw_texture_rect(mark, Rect2(Vector2(point.x - 21, maxf(0.0, bar.position.y - 47.0)), Vector2(42, 42)), false)
	health_bars.append({"rect": bar, "ratio": visible_hp / float(unit.max_hp), "friendly": unit.friendly})
	if battle != null and battle.elapsed < unit.get("chilled_until", 0.0):
		draw_circle(point, 42, Color("#8bddff44"))
	if (battle != null and (unit.boss or unit.get("elite", false))) or (battle == null and unit.slot == selected and not dragging):
		var label: String = unit.get("display_name", "Elite")
		if unit.get("elite", false) and unit.has("display_name"):
			label = "Elite " + label
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 14
		var plate := Rect2(point + Vector2(-width / 2, minf(34.0, size.y - 25.0 - point.y)), Vector2(width, 22))
		draw_rect(plate, Color("#13101de6"))
		draw_string(font, plate.position + Vector2(0, 17), label, HORIZONTAL_ALIGNMENT_CENTER, width, 17, UI.IVORY)

func _draw_warning(warning: Dictionary) -> void:
	var active: bool = battle.elapsed < warning.due
	var position_on_field := ground_point(warning.point)
	var radius := maxf(43.0, warning.radius)
	var tint := Color("#ed9c79") if active else Color("#d469d1")
	draw_set_transform(position_on_field + Vector2(0, 27), 0.0, GROUND_SCALE)
	draw_circle(Vector2.ZERO, radius, Color(tint, 0.13 if active else 0.25))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, tint, 3.0, true)
	draw_set_transform(Vector2.ZERO)
	if active:
		draw_string(UI.SERIF, position_on_field + Vector2(-120, -66), warning.text, HORIZONTAL_ALIGNMENT_CENTER, 240, 23, UI.GOLD)

func _draw_skill_feedback() -> void:
	var font := ThemeDB.fallback_font
	var rows := {}
	for event: Dictionary in battle.skill_events:
		var age: float = battle.elapsed + finish_animation_time - event.time
		if age < 0.0 or age >= Battle.SKILL_FEEDBACK_TIME:
			continue
		var row: int = rows.get(event.slot, 0)
		rows[event.slot] = row + 1
		var caption: String = event.name
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var feet := ground_point(event.position)
		var position := Vector2(feet.x - width * 0.5, maxf(22.0, feet.y - 142.0 - age * 22.0 - row * 21.0))
		var alpha := clampf((Battle.SKILL_FEEDBACK_TIME - age) * 4.0, 0.0, 1.0)
		var color := Color(SKILL_TINTS.get(event.get("effect", ""), UI.GOLD), alpha)

		draw_string_outline(font, position, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0.06, 0.03, 0.08, alpha))
		draw_string(font, position, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, color)

const SKILL_TINTS := {
	"strike": Color("#ffb365"), "opening_strike": Color("#ffe38c"),
	"chain": Color("#a9cbff"), "pierce": Color("#ed9afa"),
	"mending": Color("#9af5ba"), "push": Color("#a8eaff"),
}

static func _class_effect(event: Dictionary) -> String:
	if event.get("visual_action") == "chain":
		return "Mage"
	var source: Dictionary = event.get("source", {})
	if event.heal and source.get("friendly", false):
		return "Healer"
	var kind: String = source.get("kind", "")
	return kind if source.get("friendly", false) and CLASS_VFX.has(kind) else ""

func _draw_special_effects(time: float) -> void:
	for event: Dictionary in battle.skill_events:
		if Settings.decorative() and event.get("advanced_impact", false):
			continue
		var kind: String = SKILL_VFX.get(event.effect, "")
		if kind.is_empty() or event.get("nature_arrow", false):
			continue
		var recipient: Dictionary = event.target
		var center := _body_point(recipient.get("position", event.position), recipient, Vector2(0, -33))
		_draw_class_texture(kind, "special", center, time - event.time, Battle.SPECIAL_VFX_TIME, 92.0)
	for event: Dictionary in battle.effects:
		if Battle.special_effect_end(event) == 0.0 or (Settings.decorative() and not event.get("advanced_chain", "").is_empty()):
			continue
		var age: float = event.age - event.get("impact_delay", 0.0)
		if not event.heal:
			var kind := "Archer" if event.get("nature_arrow", false) else "Mage"
			var extent := 92.0 if kind == "Archer" else 91.0
			_draw_class_texture(kind, "special", _impact_point(event), age, Battle.SPECIAL_VFX_TIME, extent)
	for unit in render_units:
		if not unit.friendly or unit.kind != "Tank":
			continue
		var guard_age: float = time - unit.get("visual_guard_at", -INF)
		var center := _body_point(unit.position, unit, Vector2.ZERO) + Vector2(0, -54)
		_draw_class_texture("Tank", "special", center, guard_age, Motion.action_duration(unit), 122.0, 0.0, 0.73)

func _draw_class_texture(kind: String, clip: String, point: Vector2, age: float,
		duration: float, extent: float, angle := 0.0, strength := 0.82) -> void:
	var spec: Dictionary = CLASS_VFX[kind][clip]
	if spec.duration_seconds != null:
		duration = float(spec.duration_seconds)
	if age < 0.0 or age >= duration:
		return
	var path: String = spec.texture
	if not class_effect_textures.has(path):
		var source: Texture2D = load(CLASS_VFX_PATH + path)
		var image := source.get_image()
		image = image.get_region(image.get_used_rect())
		var cache_limit := 448.0 if clip == "special" else 256.0
		var cached_size := Vector2(image.get_size()) * (cache_limit / maxi(image.get_width(), image.get_height()))
		image.resize(roundi(cached_size.x), roundi(cached_size.y), Image.INTERPOLATE_LANCZOS)
		class_effect_textures[path] = ImageTexture.create_from_image(image)
	var texture: Texture2D = class_effect_textures[path]
	var dimensions := texture.get_size()
	var progress := age / duration
	var reduced := not Settings.decorative()
	var opacity := strength
	match clip:
		"special":
			if kind == "Tank":
				extent *= 2.5
				# Active shields hold their brightness; timed guards fade only near the end.
				opacity *= 1.0 - smoothstep(0.75, 1.0, progress)
			else:
				extent *= 3.0
				if not reduced:
					extent *= lerpf(0.68, 1.10, smoothstep(0.0, 0.72, progress))
				opacity *= lerpf(0.33, 1.18, smoothstep(0.0, 0.24, progress)) * (1.0 - smoothstep(0.36, 1.0, progress))
		_:
			extent *= 2.0 if clip == "impact" else 1.5
			if spec.kind != "projectile":
				extent *= lerpf(0.8, 1.10, progress)
				opacity *= 1.0 - progress
	if reduced:
		extent *= 0.68 if clip == "special" else 0.85
		opacity *= 0.68
	dimensions *= extent / maxf(dimensions.x, dimensions.y)
	# Fit the rotated visible pixels inside the field, including near its edges.
	var basis := Vector2.from_angle(angle).abs()
	var rotated := Vector2(basis.dot(dimensions), basis.dot(Vector2(dimensions.y, dimensions.x)))
	var fit := minf(1.0, minf(size.x / rotated.x, size.y / rotated.y))
	dimensions *= fit
	var inset := rotated * fit * 0.5
	draw_set_transform(point.clamp(inset, size - inset), angle)
	draw_texture_rect(texture, Rect2(-dimensions * 0.5, dimensions), false, Color(1, 1, 1, opacity))
	draw_set_transform(Vector2.ZERO)

func _draw_class_effect(kind: String, event: Dictionary, target: Vector2, age: float, delay: float) -> void:
	if event.heal or event.get("visual_action") == "chain":
		return
	var source := _projectile_origin(event)
	var heading := (target - source).angle()
	var normal_kind: String = CLASS_VFX[kind].normal.kind
	if delay > 0.0 and age < delay:
		_draw_class_texture(kind, "normal", source.lerp(target, age / delay), age, delay, 63.0, heading)
		return
	var impact_age := age - delay
	if normal_kind == "melee":
		var approach := ground_point(event.from).direction_to(ground_point(event.to))
		_draw_class_texture(kind, "normal", target - approach * 21.0, impact_age, 0.25, 91.0, approach.angle(), 0.78)
	if not event.get("nature_arrow", false):
		_draw_class_texture(kind, "impact", target, impact_age, 0.25, 72.0)

func _draw_effect(effect: Dictionary) -> void:
	var tint := Color("#94f4b8") if effect.heal else Color("#ffd397")
	if effect.get("nature_arrow", false):
		tint = Color("#9ef087")
	var age: float = effect.age
	var delay: float = effect.get("impact_delay", 0.0)
	if age >= delay + maxf(0.54, effect.get("visual_duration", 0.0)):
		return
	var target := _impact_point(effect)
	if effect.has("jester_burst"):
		if Settings.decorative() and not effect.get("advanced_burst", "").is_empty():
			return
		var color: Color = effect.jester_burst
		var progress := clampf(age / 0.54, 0.0, 1.0)
		color.a *= 1.0 - progress
		draw_arc(target, lerpf(24.0, 100.0, progress), 0.0, TAU, 36, color, 4.0, true)
		for index in 6:
			var offset := Vector2.from_angle(index * TAU / 6.0 + progress) * lerpf(20.0, 92.0, progress)
			_draw_rune_card(target + offset, offset.angle(), color)
		return
	var arrow: String = effect.get("advanced_arrow", "")
	if Settings.decorative() and not arrow.is_empty() and age < delay:
		var origin := _projectile_origin(effect)
		var progress := age / delay
		var clip: Dictionary = AddedArt.COMBAT[arrow]
		if _draw_added_clip(arrow, origin.lerp(target, progress), progress * float(clip.ms),
				(target - origin).angle(), 0.0, 1.32):
			return
	var kind := _class_effect(effect)
	if not kind.is_empty():
		_draw_class_effect(kind, effect, target, age, delay)
	if delay > 0.0 and age < delay:
		if not kind.is_empty():
			return
		var source := _projectile_origin(effect)
		var travel := age / delay
		var tip := source.lerp(target, travel)
		var attacker: Dictionary = effect.get("source", {})
		if attacker.get("kind") == "Jester":
			_draw_rune_card(tip, (target - source).angle(), Color("#dbadff"))
			return
		if attacker.get("kind") == "Mage":
			_draw_class_texture("Mage", "normal", tip, age, delay, 48.0, (target - source).angle())
			return
		if effect.get("visual_action") == "cast" and Settings.decorative() and _paint_combat_effect("fireball", effect, delay, 0.0, tip):
			return
		var forward := source.direction_to(target)
		draw_line(tip - forward * 24.0, tip, tint, 2.5, true)
		var shoulder := tip - forward * 8.0
		var wing := forward.orthogonal() * 3.5
		draw_line(shoulder + wing, tip, tint, 2.0, true)
		draw_line(shoulder - wing, tip, tint, 2.0, true)
		return
	age -= delay
	if kind.is_empty() and age < 0.20 and delay > 0.0:
		draw_arc(target, 5 + age * 66, 0.0, TAU, 20, Color(tint, 1.0 - age * 5.0), 2, true)
func _draw_combat_numbers(time: float) -> void:
	if number_font.base_font == null:
		number_font.base_font = NUMBER_FONT
		number_font.variation_embolden = 1.25
	for entry in battle.numbers.entries:
		var age: float = time - entry.at
		if age < 0.0 or age >= Numbers.LIFETIME:
			continue
		var alpha := 1.0 - smoothstep(0.32, Numbers.LIFETIME, age)
		var font_size := 44 if entry.kind == Numbers.Kind.CRITICAL else 34
		font_size = roundi(font_size * lerpf(0.78, 1.0, smoothstep(0.0, 0.11, age)))
		var width := number_font.get_string_size(entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var origin := ground_point(entry.position) + Vector2(entry.offset - width * 0.5, -48.0 - age * 58.0 - entry.lane * 33.0)
		draw_string(number_font, origin + Vector2(2, 3), entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, alpha * 0.75))
		draw_string_outline(number_font, origin, entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.06, 0.03, 0.09, alpha))
		draw_string(number_font, origin, entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(Numbers.COLORS[entry.kind], alpha))

func _draw_rune_card(point: Vector2, angle: float, tint: Color) -> void:
	var corners := PackedVector2Array()
	for corner in [Vector2(-10, -6), Vector2(10, -6), Vector2(10, 6), Vector2(-10, 6)]:
		corners.append(point + corner.rotated(angle))
	draw_colored_polygon(corners, tint)
	draw_circle(point, 2.5, Color(0.24, 0.08, 0.40, tint.a), true, -1, true)
