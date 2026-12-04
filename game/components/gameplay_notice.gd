extends PanelContainer

const UI := preload("res://game/components/ui_kit.gd")
const DURATION := 4.5

var heading := UI.label("", 24, UI.GOLD, true)
var body := UI.label("", 22, UI.IVORY)
var remaining := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UI.surface(Color("#1a1027"), UI.GOLD, 10))
	var content := VBoxContainer.new()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	add_child(content)
	for label in [heading, body]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(label)
	hide()
	set_process(false)

func update_message(title: String, message: String) -> void:
	if heading.text != title:
		heading.text = title
	if body.text != message:
		body.text = message
	visible = not message.is_empty()

func flash(title: String, message: String) -> void:
	if visible and heading.text == title and body.text == message:
		return
	update_message(title, message)
	remaining = DURATION
	set_process(true)

func _process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0.0:
		hide()
		set_process(false)
