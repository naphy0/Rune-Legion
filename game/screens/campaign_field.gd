extends Control

const Battle := preload("res://game/progression/auto_battle.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const UI := preload("res://game/components/ui_kit.gd")
const RelicEffects := preload("res://game/screens/relic_effects.gd")
const BACKDROP := preload("res://assets/art/hollow_sanctum.webp")

signal picked(slot: int)

var run: Run
var battle: Battle
var selected := -1
var source := -1
var absorbing := false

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
	draw_texture_rect(BACKDROP, Rect2(Vector2.ZERO, size), false, Color("#9389ac"))
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#150f25a0"))
	draw_line(Vector2(478, 85), Vector2(478, 605), Color("#c8ab7355"), 2)
	draw_string(UI.SERIF, Vector2(32, 52), "LEGION", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UI.GOLD)
	draw_string(UI.SERIF, Vector2(1010, 52), "HOSTILE FRONT", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UI.GOLD)
	if run.active and not run.modifier_id.is_empty():
		var modifier: Dictionary = Run.Campaign.DATA.modifiers[run.modifier_id]
		draw_string(ThemeDB.fallback_font, Vector2(300, 52), "%s · %s" % [modifier.name, modifier.description],
			HORIZONTAL_ALIGNMENT_CENTER, 650, 22, UI.GOLD)
	var display := battle if battle != null else Battle.new(run, true)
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
	if run.active or battle != null:
		for unit in display.units:
			if unit.hp > 0:
				_draw_unit(unit)
				if battle != null:
					RelicEffects.draw_states(self, battle, unit)
	if battle != null:
		RelicEffects.draw_events(self, battle)
	for effect in display.effects:
		_draw_effect(effect)

func _draw_unit(unit: Dictionary) -> void:
	var point: Vector2 = unit.position
	var factor := 1.38 if unit.boss else 0.86
	var facing := 1.0 if unit.friendly else -1.0
	draw_set_transform(point, 0, Vector2(facing, 1) * factor)
	draw_circle(Vector2(0, 35), 26, Color("#100d1caa"), true, -1, true)
	var region := Sprites.region(unit.kind, unit.get("role", ""), unit.get("rarity", ""))
	draw_texture_rect_region(Sprites.ATLAS, Rect2(-Sprites.CENTER, Sprites.CELL * 0.5), region)
	draw_set_transform(Vector2.ZERO)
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
	if age < 0.36:
		draw_arc(target, 14 + age * 38, -0.8, 1.25, 20, tint, 3, true)
	tint.a = 1 - age / 0.7
	var value := ("+" if effect.heal else "−") + str(effect.amount)
	draw_string(ThemeDB.fallback_font, target + Vector2(12, -44 - age * 37), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tint)
