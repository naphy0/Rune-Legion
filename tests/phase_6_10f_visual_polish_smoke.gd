extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Art := preload("res://game/components/visual_assets.gd")
const MANIFEST := "res://docs/phase-6-10f/runtime-texture-manifest.json"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	check(manifest.assets.size() == 80, "Manifest accounts for 80 textures")
	for asset: Dictionary in manifest.assets:
		var texture := Art.premium_texture(asset.path)
		check(texture != null and texture.get_size() == Vector2(asset.width, asset.height)
			and FileAccess.get_sha256(Art.PREMIUM_ROOT + asset.path) == asset.sha256, asset.path + " loads and matches manifest")
	var frame := Art.premium_rarity_frame("SR").get_image()
	check(frame.get_pixel(0, 0).a == 0.0 and frame.get_pixel(570, 687).a == 0.0,
		"SR top corner and portrait opening are transparent")
	check(frame.get_pixel(560, 50).a > 0.95, "Opaque ornament pixels survive the correction")
	var screen := Scene.instantiate()
	screen.profile_path = ""
	screen.campaign_path = ""
	root.add_child(screen)
	await process_frame
	check(not screen.gameplay_canvas.visible and screen.field.preview == null and screen.header_art.texture == null,
		"Cold menu defers the header and skips drawing the gameplay canvas")
	screen._new_run("whispering_forest", "Normal")
	check(screen.gameplay_canvas.visible and screen.header_art.texture != null and screen.field.environment_slot == 0,
		"Preparation builds the header and retains the expected environment")
	var identity: String = screen.run.run_id
	var header: Texture2D = screen.header_art.texture
	screen._main_menu()
	await process_frame
	check(not screen.gameplay_canvas.visible and screen.field.preview == null
		and screen.field.environment == null and screen.header_art.texture == header, "Main menu releases field art and reuses the small header")
	screen._resume_campaign()
	check(screen.run.run_id == identity and screen.gameplay_canvas.visible and screen.field.preview != null,
		"Continue shows the original campaign and its preview")
	screen.queue_free()
	await process_frame
	print("Phase 6.10F polish: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
