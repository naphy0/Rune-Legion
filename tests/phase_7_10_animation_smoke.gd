extends SceneTree

const Motion := preload("res://game/components/combat_animation.gd")
const Field := preload("res://game/screens/campaign_field.gd")

func _initialize() -> void:
	var count := 0
	var signature: Array[String] = []
	for actor: String in Motion.ALLIES:
		var manifest: JSON = load(Motion.ORIGINALS + actor + "/animations.json")
		for clip: String in manifest.data.animations:
			var data: Dictionary = manifest.data.animations[clip]
			for index in data.frame_paths.size():
				var frame := Motion.sample(actor, clip, (index + 0.5) / float(data.fps))
				assert(frame.has("texture") and frame.bounds.has_area())
				if count in [0, 17, 36, 89]:
					var outline := Field.silhouette(frame.texture, true)
					assert(Motion.take_frame_image(frame.texture) == null)
					signature.append(_checksum(outline.border))
					signature.append(_checksum(outline.glow))
				count += 1
	assert(count == 194)
	assert(signature == ["701b88db", "7ea3f45c", "ff07be76", "d0a43dd8", "61c01f95", "6762e7ed", "71b6f072", "c9742192"])

	var knight := "appearances/knight/royal_guardian_2"
	var original := Motion.sample(knight, "idle", 0.0)
	var key := String(Motion.clips[knight + "/idle"].sheet_path)
	for actor: String in [knight, "appearances/knight/sword_emperor_3"]:
		for clip: String in ["walk", "normal_attack", "special_attack", "hit"]:
			Motion.sample(actor, clip, 0.0)
			assert(Motion.sheet_cache_bytes <= Motion.SHEET_CACHE_BUDGET)
	assert(not Motion.sheet_cache.has(key))
	assert(Motion.sample(knight, "idle", 0.0).texture == original.texture)
	var later := Motion.sample(knight, "idle", 0.2)
	assert(later.has("texture") and later.bounds.has_area())
	assert(Motion.sheet_cache_bytes <= Motion.SHEET_CACHE_BUDGET)
	print("Phase 7.10 animation: 194 frames, pixel-identical sampled outlines and decoded-sheet eviction passed")
	quit()

func _checksum(texture: Texture2D) -> String:
	return texture.get_image().get_data().hex_encode().sha256_text().left(8)
