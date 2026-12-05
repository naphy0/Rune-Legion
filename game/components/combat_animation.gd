extends RefCounted

const MOVE_GRACE := 0.12
const ACTION_TIME := 0.29
const HIT_TIME := 0.22
const REVIVAL_TIME := 0.36
const DEATH_TIME := 0.45
const PROJECTILE_TIME := 0.16
const ABILITY_WARNING_TIME := 0.9
const BOW_RELEASE := 0.5 # Release begins at frame four of the six-frame Archer clips.

static func direction(unit: Dictionary) -> Vector2:
	return unit.get("visual_direction", Vector2.RIGHT if unit.friendly else Vector2.LEFT)

static func pose_direction(unit: Dictionary, pose: String) -> Vector2:
	if not unit.friendly:
		match pose:
			"walk":
				return unit.get("visual_walk_direction", direction(unit))
			"special":
				return unit.get("visual_cast_direction", direction(unit))
			"melee", "ranged", "cast", "heal":
				return unit.get("visual_attack_direction", direction(unit))
	return direction(unit)

static func aim(unit: Dictionary, toward: Vector2) -> void:
	if absf(toward.x) > (0.06 if unit.friendly else 0.001):
		unit.visual_direction = toward
	elif not toward.is_zero_approx():
		unit.visual_direction = Vector2(direction(unit).x, toward.y)

static func has_hit_reaction(unit: Dictionary) -> bool:
	return unit.friendly or unit.get("art_id", "") != "judgment"

static func hit_reaction_time(unit: Dictionary) -> float:
	return unit.get("visual_hit_at", -INF) if has_hit_reaction(unit) else -INF

static func damage_display_time(unit: Dictionary) -> float:
	return unit.get("visual_damage_at", unit.get("visual_hit_at", -INF))

static func visible_health(unit: Dictionary, time: float) -> float:
	if time < damage_display_time(unit):
		return unit.get("visual_hp_before", unit.hp)
	return unit.hp

static func projectile_windup(unit: Dictionary, time: float) -> bool:
	return unit.kind in ["Archer", "Jester"] and is_equal_approx(unit.get("visual_windup_at", -INF), time)

static func state(unit: Dictionary, time: float) -> String:
	if visible_health(unit, time) <= 0.0:
		return "death"
	if time - unit.get("visual_revive_at", -INF) < REVIVAL_TIME:
		return "revive"
	var hit_at := hit_reaction_time(unit)
	var action_at: float = unit.get("visual_action_at", -INF)
	var cast_at: float = unit.get("visual_cast_at", -INF)
	var special_at := special_start(unit, time)
	if (unit.friendly and unit.get("visual_stage", 0) > 0 and unit.kind in PRODUCTION_CLASSES) or (not unit.friendly and unit.has("art_id")):
		if not unit.friendly:
			if unit.has("ability_warning") or time - cast_at < action_duration(unit):
				return "special"
		elif special_at >= action_at and time - special_at < action_duration(unit):
			return "special"
		if hit_at > action_at and hit_at <= time and time - hit_at < HIT_TIME:
			return "hit"
		if is_equal_approx(unit.get("visual_move_at", -INF), time):
			return "walk"
		if time - action_at < action_duration(unit):
			return unit.visual_action
		return "idle"
	if hit_at > maxf(maxf(action_at, cast_at), special_at) and hit_at <= time and time - hit_at < HIT_TIME:
		return "hit"
	if unit.friendly and is_equal_approx(unit.get("visual_move_at", -INF), time):
		return "walk"
	var special_window := action_duration(unit) * (1.0 - BOW_RELEASE if unit.kind == "Archer" else 1.0)
	if unit.friendly and special_at >= action_at and time - special_at < special_window:
		return "special"
	if unit.has("ability_warning") or (cast_at >= action_at and time - cast_at < action_duration(unit)):
		return "cast"
	if projectile_windup(unit, time):
		return "special" if unit.get("visual_bow_special", false) else "ranged"
	var duration := action_duration(unit)
	if unit.kind in ["Archer", "Jester"] and unit.get("visual_action", "") == "ranged":
		duration *= 1.0 - BOW_RELEASE
	if time - action_at < duration:
		return unit.visual_action
	if time - unit.get("visual_move_at", -INF) < MOVE_GRACE:
		return "walk"
	return "idle"

const Sprites := preload("res://game/components/unit_sprite.gd")
const SHEETS := "res://assets/visuals/animation/"
const ORIGINALS := SHEETS + "originals/"
const ALLIES := {
	"Knight": "Knight", "Archer": "Archer", "Mage": "Mage",
	"Assassin": "Assassin", "Healer": "Healer", "Tank": "Tank",
}
const ORIGINAL_CLIPS := {
	"idle": "idle", "walk": "walk", "hit": "hurt",
	"melee": "attack", "cast": "attack", "ranged": "attack", "heal": "skill", "special": "skill",
}
const PRODUCTION := "production/"
const PRODUCTION_CLASSES := ["Mage", "Assassin", "Healer", "Tank"]
# These authored enemies already had a battle-end death tail.
const ENEMY_DEATH_TAIL := ["warrior", "guardian", "forest_guardian"]
# Standing artwork height, excluding transparent padding.
const STANDING_HEIGHT := {
	"Knight": 400.0, "Archer": 480.0, "Mage": 491.0,
	"Assassin": 498.0, "Healer": 509.0, "Tank": 501.0,
}
const EVOLUTION_CLIPS := {
	"idle": "idle", "walk": "walk", "melee": "normal_attack", "ranged": "normal_attack",
	"cast": "special_attack", "heal": "special_attack", "special": "special_attack", "hit": "hit",
}
const PRODUCTION_CLIPS := {
	"idle": "idle", "walk": "walk", "melee": "normal_attack", "ranged": "normal_attack",
	"cast": "normal_attack", "heal": "special_attack", "special": "special_attack", "hit": "hit",
}
const CLIP_CACHE_LIMIT := 48
const SHEET_CACHE_BUDGET := 32 * 1024 * 1024
static var sheet_cache_bytes := 0
static var sheet_cache := {}
static var clips := {}
static var missing_clips := {}
static var original_manifests := {}
static var recent_frame_id := 0
static var recent_frame_image: Image

static func evolution_actor(kind: String, subclass: String, stage: int) -> String:
	var prefix := PRODUCTION if kind in PRODUCTION_CLASSES else "appearances/"
	return prefix + Sprites.evolution_id(kind, subclass, stage)

static func enemy_actor(id: String) -> String:
	return PRODUCTION + "enemies/" + id if not id.is_empty() else ""

static func actor_for(unit: Dictionary) -> String:
	if unit.friendly:
		var stage: int = unit.get("visual_stage", 0)
		if stage > 0 and unit.kind in PRODUCTION_CLASSES:
			return evolution_actor(unit.kind, unit.display_name, stage)
		return "Jester" if unit.kind == "Jester" else ALLIES.get(unit.kind, "")
	return enemy_actor(unit.get("art_id", ""))

static func action_duration(unit: Dictionary) -> float:
	# Let long sheets play over the attack recovery without moving the damage event.
	return clampf(unit.get("period", 0.6) * 0.72, ACTION_TIME, 0.8)

static func frame_for(actor: String, unit: Dictionary, pose: String, time: float) -> Dictionary:
	if actor.is_empty() or (pose == "death" and unit.friendly):
		return {}
	if actor.begins_with(PRODUCTION):
		return _production_frame(actor, unit, pose, time)
	return _original_frame(actor, unit, pose, time)

static func _production_frame(actor: String, unit: Dictionary, pose: String, time: float) -> Dictionary:
	var age := time + float(unit.slot) * 0.09
	var window := 0.0
	match pose:
		"walk":
			age = time - unit.get("visual_walk_started", time)
		"hit":
			age = time - unit.visual_hit_at
			window = HIT_TIME
		"melee", "cast", "ranged", "heal":
			age = time - unit.visual_action_at
			window = action_duration(unit)
		"special":
			window = action_duration(unit)
			if unit.friendly:
				age = time - special_start(unit, time)
			else:
				var warning: Dictionary = unit.get("ability_warning", {})
				var due: float = warning.get("due", unit.get("visual_cast_at", time))
				age = time - due + ABILITY_WARNING_TIME
				window += ABILITY_WARNING_TIME
		"death", "revive":
			# Use a standing pose during the existing fade; there is no death clip.
			age = 0.0
	return sample(actor, PRODUCTION_CLIPS.get(pose, "idle"), age, window)

static func special_start(unit: Dictionary, time: float) -> float:
	var guard_at: float = unit.get("visual_guard_at", -INF)
	return maxf(unit.get("visual_special_at", -INF), guard_at if guard_at <= time else -INF)

static func _original_frame(actor: String, unit: Dictionary, pose: String, time: float) -> Dictionary:
	var age := time + float(unit.slot) * 0.09
	var window := 0.0
	match pose:
		"walk":
			age = time - unit.get("visual_walk_started", time)
		"hit":
			age = time - unit.visual_hit_at
			window = HIT_TIME
		"melee", "cast", "heal", "ranged", "special":
			var start: float = special_start(unit, time) if pose == "special" else unit.get("visual_action_at", time)
			age = time - start
			window = action_duration(unit)
			if (actor == "Archer" and pose in ["ranged", "special"]) or (actor == "Jester" and pose == "ranged"):
				age = window * BOW_RELEASE + (-float(unit.visual_release_in) if projectile_windup(unit, time) else age + 0.001)
	var stage: int = unit.get("visual_stage", 0)
	if actor == "Jester":
		var clip: String = EVOLUTION_CLIPS.get(pose, "idle")
		var appearance := "jester/base" if stage == 0 else Sprites.evolution_id(actor, unit.display_name, stage)
		return sample(appearance, clip, age, window)
	if stage > 0:
		var evolved_clip: String = EVOLUTION_CLIPS.get(pose, "")
		if evolved_clip.is_empty():
			return {}
		var appearance := Sprites.evolution_id(actor, unit.display_name, stage)
		return sample("appearances/" + appearance, evolved_clip, age, window)
	return sample(actor, ORIGINAL_CLIPS.get(pose, "idle"), age, window)

static func sample(actor: String, clip: String, age: float, window := 0.0, reverse := false) -> Dictionary:
	var key := actor + "/" + clip
	if missing_clips.has(key):
		return {}
	if not clips.has(key):
		var loaded := _load_clip(actor, clip)
		if loaded.is_empty():
			missing_clips[key] = true
			return {}
		if clips.size() >= CLIP_CACHE_LIMIT:
			var oldest: String = clips.keys()[0]
			_release_sheet(clips[oldest].get("sheet_path", ""))
			clips.erase(oldest)
		clips[key] = loaded
	var data: Dictionary = clips[key]
	var time := maxf(0.0, age)
	if window > 0.0:
		time = clampf(time / window, 0.0, 1.0) * data.duration
		if reverse:
			time = data.duration - time
	if data.loop and window <= 0.0:
		time = fposmod(time, data.duration)
	var edges: PackedFloat32Array = data.edges
	var index := mini(edges.bsearch(time, false), edges.size() - 1)
	if index < 0:
		return {}
	if not data.cache.has(index):
		var row: Dictionary = data.frames[index]
		var baked_scale: float = data.get("baked_scale", 0.0)
		if baked_scale > 0.0:
			var texture: Texture2D = load(row.path)
			if texture == null:
				return {}
			var bounds := Rect2(-row.anchor / baked_scale, texture.get_size() / baked_scale)
			data.cache[index] = {"texture": texture, "bounds": bounds, "faces_left": data.faces_left}
		else:
			var image: Image
			if row.has("path"):
				var texture: Texture2D = load(row.path)
				image = texture.get_image()
				if image.is_compressed():
					image.decompress()
			else:
				image = _sheet_image(data.sheet_path).get_region(row.region)
			var height: float = data.get("standing_height", STANDING_HEIGHT.get(actor, 0.0))
			# The approved Tank attack and hurt art was rendered at a smaller scale.
			if actor == "Tank" and clip in ["attack", "hurt"]:
				height = 279.0
			data.cache[index] = _cache_frame(image, row.anchor, height, ALLIES.has(actor) or actor.begins_with("appearances/") or actor.begins_with("jester/"))
		# Release the decoded sheet as soon as all its frames are cached.
		if data.cache.size() == data.frames.size():
			_release_sheet(data.get("sheet_path", ""))
	return data.cache[index]

# Keep decoded sources separate from small, already-rendered frame textures.
static func _sheet_image(path: String) -> Image:
	if sheet_cache.has(path):
		var cached: Dictionary = sheet_cache[path]
		sheet_cache.erase(path)
		sheet_cache[path] = cached
		return cached.image
	var texture: Texture2D = load(path)
	var decoded := texture.get_image()
	if decoded.is_compressed():
		decoded.decompress()
	# Budget by RGBA size, including mip levels when present.
	var bytes := decoded.get_data_size()
	if bytes <= SHEET_CACHE_BUDGET:
		while sheet_cache_bytes + bytes > SHEET_CACHE_BUDGET:
			_release_sheet(sheet_cache.keys()[0])
		sheet_cache[path] = {"image": decoded, "bytes": bytes}
		sheet_cache_bytes += bytes
	return decoded

static func _release_sheet(path: String) -> void:
	if sheet_cache.has(path):
		sheet_cache_bytes -= int(sheet_cache[path].bytes)
		sheet_cache.erase(path)

static func _cache_frame(image: Image, pivot: Vector2, height: float, keep_source: bool) -> Dictionary:
	var crop := image.get_used_rect()
	if not crop.has_area():
		return {"empty": true}
	image = image.get_region(crop)
	var anchor := pivot - Vector2(crop.position)
	var image_scale := 108.0 / (height if height > 0.0 else maxf(crop.size.x, crop.size.y))
	var extent := Vector2(crop.size) * image_scale
	var density := 1.35 if height > 0.0 else 1.0
	image.resize(maxi(1, roundi(extent.x * density)), maxi(1, roundi(extent.y * density)), Image.INTERPOLATE_LANCZOS)
	var texture := ImageTexture.create_from_image(image)
	if keep_source:
		recent_frame_id = texture.get_instance_id()
		recent_frame_image = image
	return {"texture": texture, "bounds": Rect2(-anchor * image_scale, extent)}

# The battlefield normally builds the outline immediately after sampling.
# Keep only the most recent source, so its first draw avoids a GPU readback.
static func take_frame_image(texture: Texture2D) -> Image:
	if texture.get_instance_id() != recent_frame_id:
		return null
	var image := recent_frame_image
	recent_frame_id = 0
	recent_frame_image = null
	return image

static func _load_original_clip(actor: String, clip: String) -> Dictionary:
	var directory := ORIGINALS + actor + "/"
	if not original_manifests.has(actor):
		var path := directory + "animations.json"
		var metadata: JSON = load(path) if ResourceLoader.exists(path) else null
		original_manifests[actor] = metadata.data if metadata != null else {"animations": {}}
	var manifest: Dictionary = original_manifests[actor]
	var spec: Dictionary = manifest.animations.get(clip, {})
	if spec.is_empty():
		return {}
	var pivot := Vector2(manifest.anchor[0], manifest.anchor[1])
	var frames: Array[Dictionary] = []
	var edges := PackedFloat32Array()
	var duration := 0.0
	for index in spec.frame_paths.size():
		var origin: Array = spec.frame_origins[index] if spec.has("frame_origins") else [0, 0]
		frames.append({"path": directory + spec.frame_paths[index], "anchor": pivot - Vector2(origin[0], origin[1])})
		duration += float(spec.duration_ms[index]) / 1000.0 if spec.has("duration_ms") else 1.0 / float(spec.fps)
		edges.append(duration)
	return {"frames": frames, "edges": edges, "duration": duration, "loop": spec.loop, "cache": {},
		"standing_height": manifest.get("standing_height", STANDING_HEIGHT.get(actor, 0.0)),
		"baked_scale": manifest.get("baked_scale", 0.0), "faces_left": spec.get("faces_left", false)}

static func _load_clip(actor: String, clip: String) -> Dictionary:
	if ALLIES.has(actor) or actor.begins_with("jester/") or actor.begins_with(PRODUCTION):
		return _load_original_clip(actor, clip)
	var path := SHEETS.path_join(actor).path_join(clip)
	var sheet_path := path + ".webp"
	if not ResourceLoader.exists(path + ".json") or not ResourceLoader.exists(sheet_path):
		return {}
	var metadata: JSON = load(path + ".json")
	var frames: Array[Dictionary] = []
	var edges := PackedFloat32Array()
	var duration := 0.0
	var names: Array = metadata.data.frames.keys()
	names.sort()
	var pivot_pixels: Array = metadata.data.meta.get("pivot_px", [])
	for name: String in names:
		var row: Dictionary = metadata.data.frames[name]
		var region := Rect2i(row.frame.x, row.frame.y, row.frame.w, row.frame.h)
		var pivot := Vector2(row.pivot.x * row.sourceSize.w, row.pivot.y * row.sourceSize.h)
		if pivot_pixels.size() == 2 and not row.trimmed:
			pivot = Vector2(pivot_pixels[0], pivot_pixels[1])
		var anchor := pivot - Vector2(row.spriteSourceSize.x, row.spriteSourceSize.y)
		frames.append({"region": region, "anchor": anchor})
		var step := float(row.duration) / 1000.0
		duration += step
		edges.append(duration)
	var data := {"frames": frames, "edges": edges, "duration": duration,
		"loop": metadata.data.meta.loop, "sheet_path": sheet_path, "cache": {}}
	if metadata.data.meta.has("standing_height"):
		data.standing_height = float(metadata.data.meta.standing_height)
	return data
