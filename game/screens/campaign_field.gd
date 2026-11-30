extends Control

const Battle := preload("res://game/progression/auto_battle.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const UI := preload("res://game/components/ui_kit.gd")
const RelicEffects := preload("res://game/screens/relic_effects.gd")
const Art := Sprites.Art
const Settings := preload("res://game/components/visual_settings.gd")
const Display := preload("res://game/components/unit_display.gd")

signal picked(slot: int)

var run: Run
var battle: Battle
var selected := -1
var source := -1
var absorbing := false
var visual_battle: Battle
var poses := {}
var visual_time := 0.0
var preview_frame := 0.0
var preview: Battle
var celebration := {}
var pulse := 1.0

func refresh_preview() -> void:
	preview = Battle.new(run, true) if run.active else null
	queue_redraw()

func celebrate(slot: int, tint: Color) -> void:
	if not Settings.decorative() or slot < 0 or slot >= run.capacity:
		return
	celebration = {"position": Battle.formation(slot), "tint": tint}
	pulse = 0.0
	create_tween().tween_property(self, "pulse", 1.0, 0.55)

func animate(delta: float) -> void:
	if Settings.decorative() and battle == null and visible and run != null and run.active:
		visual_time += delta
		if visual_time >= preview_frame:
			preview_frame = visual_time + 1.0 / 30.0
			queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if battle != null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for slot in run.capacity:
			if Battle.formation(slot).distance_to(event.position) < 42:
				picked.emit(slot)
				accept_event()
				return

func _draw() -> void:
	if run == null:
		return
	var chapter := "abyssal_realm" if run.chapter_id == Run.Campaign.ENDLESS else run.chapter_id
	var background := Art.background(chapter)
	var native := background.get_size()
	var shown := size / maxf(size.x / native.x, size.y / native.y)
	draw_texture_rect_region(background, Rect2(Vector2.ZERO, size), Rect2((native - shown) * 0.5, shown))
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#150f255f"))
	draw_line(Vector2(478, 85), Vector2(478, 605), Color("#c8ab7355"), 2)
	draw_string(UI.SERIF, Vector2(32, 52), "LEGION", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UI.GOLD)
	draw_string(UI.SERIF, Vector2(1010, 52), "HOSTILE FRONT", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UI.GOLD)
	if run.active and not run.modifier_id.is_empty():
		var modifier: Dictionary = Run.Campaign.DATA.modifiers[run.modifier_id]
		draw_string(ThemeDB.fallback_font, Vector2(300, 52), "%s · %s" % [modifier.name, modifier.description],
			HORIZONTAL_ALIGNMENT_CENTER, 650, 22, UI.GOLD)
	var display := battle if battle != null else preview
	if visual_battle != battle:
		visual_battle = battle
		poses.clear()
	if battle == null and run.active:
		for slot in run.capacity:
			var point := Battle.formation(slot)
			var tint := UI.PURPLE if source == slot else (UI.GOLD if selected == slot else Color("#b69aca88"))
			if selected == slot or source == slot:
				draw_arc(point, 49, 0, TAU, 48, tint, 4, true)
				var badge := "SOURCE" if source == slot else ("TARGET" if absorbing else "SELECTED")
				var tag := Rect2(point + Vector2(53, -13), Vector2(96, 26))
				draw_rect(tag, Color("#1d142d"), true)
				draw_rect(tag, tint, false, 1)
				draw_string(UI.SERIF, tag.position + Vector2(0, 19), badge, HORIZONTAL_ALIGNMENT_CENTER, 96, 16, tint)
			draw_circle(point + Vector2(0, 36), 34, Color("#302239bb"), true, -1, true)
			draw_arc(point + Vector2(0, 36), 34, 0, TAU, 32, tint, 2, true)
			if run.army[slot].is_empty():
				draw_string(ThemeDB.fallback_font, point + Vector2(-6, 10), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, tint)
	if battle != null:
		RelicEffects.draw_ground(self, battle)
		for warning: Dictionary in battle.ability_events:
			_draw_warning(warning)
	if display != null:
		for unit in display.units:
			_draw_unit(unit)
			if battle != null and unit.hp > 0:
				RelicEffects.draw_states(self, battle, unit)
	if battle != null:
		RelicEffects.draw_events(self, battle)
	if display != null:
		for effect in display.effects:
			_draw_effect(effect)
	if Settings.decorative() and pulse < 1.0 and not celebration.is_empty():
		var tint := Color(celebration.tint, 1.0 - pulse)
		var center: Vector2 = celebration.position
		draw_arc(center, 21.0 + pulse * 54.0, 0, TAU, 40, tint, 3.0, true)
		for ray in 8:
			var direction := Vector2.from_angle(ray * TAU / 8.0 + pulse)
			draw_circle(center + direction * (30.0 + pulse * 48.0), 3.0, tint, true, -1, true)

func _draw_unit(unit: Dictionary) -> void:
	var point: Vector2 = unit.position
	var alive: bool = unit.hp > 0
	var factor := 1.65 if unit.boss else (1.05 if unit.get("elite", false) else 0.86)
	var phase := visual_time if battle == null else battle.elapsed
	var pivot := point
	var fade := 1.0
	var tilt := 0.0
	var flash := Color.WHITE
	var facing := 1.0
	if Settings.decorative():
		var key := [unit.friendly, unit.slot]
		if not poses.has(key):
			poses[key] = {"hp": unit.hp, "position": point, "event": -INF, "move": -INF}
		var pose: Dictionary = poses[key]
		if pose.hp != unit.hp:
			pose.event = phase
			pose.hit = unit.hp < pose.hp
			pose.hp = unit.hp
		if point != pose.position:
			pose.move = phase
			pose.position = point
		var recent: bool = phase - pose.event < 0.22
		if alive:
			pivot.y += sin(phase * (15.0 if phase - pose.move < 0.12 else 3.5) + unit.slot) * 3.5
			if recent:
				flash = Color("#ffacae") if pose.hit else Color("#a0ffd0")
			if battle != null:
				for effect in battle.effects:
					if effect.age < 0.17 and point.distance_to(effect.from) < 20.0:
						pivot += point.direction_to(effect.to) * sin(effect.age * PI / 0.17) * 13.0
						break
		else:
			fade = clampf(1.0 - (phase - pose.event) / 0.45, 0.0, 1.0)
			tilt = (1.0 - fade) * 0.75
	elif not alive:
		return
	if fade <= 0.0:
		return
	var rarity: String = unit.get("rarity", "")
	var tint := Color(Display.RARITIES.get(rarity, ["", "#e4879f"])[1])
	if unit.friendly:
		draw_arc(point + Vector2(0, 32), 30, 0, TAU, 32, Color(tint, 0.85), 2.5, true)
		if Settings.decorative() and rarity in ["SSR", "UR"]:
			draw_circle(point, 42 + sin(phase * 3.0) * 4, Color(tint, 0.15))
	var asset := Sprites.icon({"class": unit.kind}) if unit.friendly else Art.texture(
		"enemies", unit.get("art_id", "judgment" if unit.boss else "warrior"), Sprites.fallback(unit.kind, true))
	if not unit.friendly:
		if asset is AtlasTexture:
			facing = -1.0
		elif not unit.boss:
			var region: Dictionary = Run.Campaign.DATA.chapters.get(run.chapter_id, {})
			flash = flash.lerp(Color(region.get("color", "#ca83b0")), 0.13)
	draw_set_transform(pivot, tilt, Vector2(facing, 1) * factor)
	draw_circle(Vector2(0, 33), 26, Color("#100d1c99"), true, -1, true)
	var dimensions := asset.get_size()
	var extent := dimensions * (108.0 / maxf(dimensions.x, dimensions.y))
	draw_texture_rect(asset, Rect2(Vector2(-extent.x / 2.0, 33 - extent.y), extent), false, Color(flash, fade))
	draw_set_transform(Vector2.ZERO)
	if not alive:
		return
	var bar := Rect2(point + Vector2(-26,-55 * factor), Vector2(52, 5))
	draw_rect(bar, Color("#171123"))
	bar.size.x *= float(unit.hp) / float(unit.max_hp)
	draw_rect(bar, Color("#91dbab") if unit.friendly else Color("#ed7793"))
	if battle != null and battle.elapsed < unit.get("enemy_shield_until", 0.0) and unit.get("enemy_shield", 0.0) > 0:
		draw_arc(point, 48, 0, TAU, 32, Color("#e8ca83"), 3.0, true)
	if battle != null and battle.elapsed < unit.get("chilled_until", 0.0):
		draw_circle(point, 42, Color("#8bddff44"))
	if unit.has("display_name") or unit.get("elite", false):
		var label: String = unit.get("display_name", "Elite")
		if unit.get("elite", false) and unit.has("display_name"):
			label = "Elite " + label
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 14
		var plate := Rect2(point + Vector2(-width / 2, 46), Vector2(width, 22))
		draw_rect(plate, Color("#13101de6"))
		draw_string(font, plate.position + Vector2(0, 17), label, HORIZONTAL_ALIGNMENT_CENTER, width, 17, UI.IVORY)

func _draw_warning(warning: Dictionary) -> void:
	var active: bool = battle.elapsed < warning.due
	var position_on_field: Vector2 = warning.point
	var radius := maxf(43.0, warning.radius)
	var tint := Color("#ed9c79") if active else Color("#d469d1")
	draw_circle(position_on_field, radius, Color(tint, 0.13 if active else 0.25))
	draw_arc(position_on_field, radius, 0.0, TAU, 48, tint, 3.0, true)
	if active:
		draw_string(UI.SERIF, position_on_field + Vector2(-120, -66), warning.text, HORIZONTAL_ALIGNMENT_CENTER, 240, 23, UI.GOLD)

func _draw_effect(effect: Dictionary) -> void:
	var tint := Color("#94f4b8") if effect.heal else Color("#ffd397")
	var age: float = effect.age
	var target: Vector2 = effect.to
	if effect.ranged and age < 0.20:
		var source: Vector2 = effect.from
		var position := source.lerp(target, age / 0.20)
		draw_line(source.lerp(target, maxf(0, age / 0.20 - .20)), position, tint, 3, true)
		draw_circle(position, 5, tint, true, -1, true)
		return
	if age < 0.36 and Settings.decorative():
		draw_arc(target, 14 + age * 38, -0.8, 1.25, 20, tint, 3, true)
	tint.a = 1 - age / 0.7
	var value := ("+" if effect.heal else "−") + str(effect.amount)
	draw_string(ThemeDB.fallback_font, target + Vector2(12, -44 - age * 37), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tint)
