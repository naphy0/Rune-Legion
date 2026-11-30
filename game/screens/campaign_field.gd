extends Control

const Battle := preload("res://game/progression/auto_battle.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Grid := preload("res://game/screens/rune_grid.gd")
const UI := preload("res://game/components/ui_kit.gd")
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
	var display := battle if battle != null else Battle.new(run)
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
	if run.active or battle != null:
		for unit in display.units:
			if unit.hp > 0:
				_draw_unit(unit)
	for effect in display.effects:
		_draw_effect(effect)

func _draw_unit(unit: Dictionary) -> void:
	var point: Vector2 = unit.position
	var tint := Color(Grid.COLORS[unit.kind]) if unit.friendly else Color("#e27f9f")
	var factor := 1.38 if unit.boss else 0.86
	var facing := 1.0 if unit.friendly else -1.0
	draw_set_transform(point, 0, Vector2(facing, 1) * factor)
	draw_circle(Vector2(0, 35), 26, Color("#100d1caa"), true, -1, true)
	_shape([Vector2(-13,-16), Vector2(-25,9), Vector2(-22,32), Vector2(4,21), Vector2(14,-14)], tint.darkened(0.44))
	draw_line(Vector2(-8,15), Vector2(-12,37), Color("#292337"), 9, true)
	draw_line(Vector2(8,15), Vector2(14,37), Color("#292337"), 9, true)
	_shape([Vector2(-14,-14), Vector2(13,-14), Vector2(18,14), Vector2(-12,18)], tint)
	draw_line(Vector2(-13,9), Vector2(15,7), Color("#574059"), 4, true)
	draw_circle(Vector2(0,-29), 18, tint.darkened(0.55), true, -1, true)
	draw_circle(Vector2(2,-25), 14, Color("#f8d4ba") if unit.friendly else Color("#d4abd3"), true, -1, true)
	_shape([Vector2(-17,-29), Vector2(-12,-44), Vector2(10,-45), Vector2(19,-30), Vector2(3,-34), Vector2(-5,-21)], tint.lightened(0.13))
	draw_line(Vector2(5,-26), Vector2(10,-26), Color("#2b203e"), 3, true)
	draw_line(Vector2(11,-11), Vector2(25,4), tint.darkened(0.19), 6, true)
	match unit.kind:
		"Tank":
			draw_circle(Vector2(22,6), 13, Color("#563d60"), true, -1, true)
			draw_arc(Vector2(22,6), 13, 0, TAU, 24, tint, 3, true)
		"Knight":
			if unit.get("role") == "Spearman":
				draw_line(Vector2(24,27), Vector2(45,-38), Color("#c69e68"), 4, true)
				_shape([Vector2(39,-28), Vector2(47,-50), Vector2(52,-30)], UI.IVORY)
			else:
				draw_line(Vector2(20,10), Vector2(40,-21), UI.IVORY, 4, true)
				draw_line(Vector2(17,1), Vector2(29,8), UI.GOLD, 4, true)
		"Archer":
			draw_arc(Vector2(22,0), 24, -PI / 2, PI / 2, 24, tint.lightened(.25), 3, true)
			draw_line(Vector2(22,-24), Vector2(22,24), UI.IVORY, 1, true)
		"Mage", "Healer":
			draw_line(Vector2(27,-27), Vector2(27,30), UI.GOLD, 3, true)
			draw_circle(Vector2(27,-30), 6, tint.lightened(.25), true, -1, true)
		_:
			draw_line(Vector2(20,10), Vector2(40,-21), UI.IVORY, 4, true)
			draw_line(Vector2(17,1), Vector2(29,8), UI.GOLD, 4, true)
	draw_set_transform(Vector2.ZERO)
	var bar := Rect2(point + Vector2(-26,-55 * factor), Vector2(52, 5))
	draw_rect(bar, Color("#171123"))
	bar.size.x *= float(unit.hp) / float(unit.max_hp)
	draw_rect(bar, Color("#91dbab") if unit.friendly else Color("#ed7793"))
	if unit.friendly and battle == null:
		draw_string(ThemeDB.fallback_font, point + Vector2(-10, 64), str(int(unit.slot) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.IVORY)

func _shape(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tint)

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
