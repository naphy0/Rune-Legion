extends TextureRect

const Art := preload("res://game/components/visual_assets.gd")
const Settings := preload("res://game/components/visual_settings.gd")
const VORTEX := preload("res://game/components/vortex.gdshader")
const CLIPS := {
	"merchant": {"frames": [0, 1, 2, 3, 4, 5], "step": 0.25},
	"cat": {"frames": [0, 1, 2, 3, 4, 5], "step": 0.35},
	"absorption": {"frames": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], "step": 0.10}
}

var clip: String
var elapsed := 0.0
var index := -1
var playing := true

func _init(id: String) -> void:
	clip = id
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	if id == "absorption":
		var vortex := ShaderMaterial.new()
		vortex.shader = VORTEX
		vortex.set_shader_parameter("rim", Art.texture("ui_refinement/absorption", "00"))
		material = vortex
	_update_frame()
	visibility_changed.connect(_sync_processing)

func _ready() -> void:
	_sync_processing()

func _exit_tree() -> void:
	set_process(false)

func set_playing(active: bool) -> void:
	playing = active
	_sync_processing()

func _sync_processing() -> void:
	set_process(playing and is_visible_in_tree())

func _process(delta: float) -> void:
	if not Settings.decorative():
		return
	elapsed = fposmod(elapsed + delta, 42.0)
	_update_frame()
	if material != null:
		material.set_shader_parameter("angle", elapsed * TAU / 2.1)

func _update_frame() -> void:
	var spec: Dictionary = CLIPS[clip]
	var next: int = spec.frames[floori(elapsed / float(spec.step)) % spec.frames.size()]
	if next != index:
		index = next
		texture = Art.texture("ui_refinement/" + clip, "%02d" % next)
