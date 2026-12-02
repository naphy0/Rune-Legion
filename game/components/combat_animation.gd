extends RefCounted

const MOVE_GRACE := 0.12
const ACTION_TIME := 0.29
const HIT_TIME := 0.22
const REVIVAL_TIME := 0.36
const DEATH_TIME := 0.45
const PROJECTILE_TIME := 0.16
const BOW_RELEASE := 0.5 # Frame five of the eight-frame Archer sheet.

static func direction(unit: Dictionary) -> Vector2:
	return unit.get("visual_direction", Vector2.RIGHT if unit.friendly else Vector2.LEFT)

static func aim(unit: Dictionary, toward: Vector2) -> void:
	if absf(toward.x) > 0.06:
		unit.visual_direction = toward
	elif not toward.is_zero_approx():
		unit.visual_direction = Vector2(direction(unit).x, toward.y)

static func visible_health(unit: Dictionary, time: float) -> float:
	if time < unit.get("visual_hit_at", -INF):
		return unit.get("visual_hp_before", unit.hp)
	return unit.hp

static func archer_windup(unit: Dictionary, time: float) -> bool:
	return unit.kind == "Archer" and is_equal_approx(unit.get("visual_windup_at", -INF), time)

static func state(unit: Dictionary, time: float) -> String:
	if visible_health(unit, time) <= 0.0:
		return "death"
	if time - unit.get("visual_revive_at", -INF) < REVIVAL_TIME:
		return "revive"
	var hit_at: float = unit.get("visual_hit_at", -INF)
	var action_at: float = unit.get("visual_action_at", -INF)
	var cast_at: float = unit.get("visual_cast_at", -INF)
	if hit_at > maxf(action_at, cast_at) and hit_at <= time and time - hit_at < HIT_TIME:
		return "hit"
	if unit.has("ability_warning") or (cast_at >= action_at and time - cast_at < action_duration(unit)):
		return "cast"
	if archer_windup(unit, time):
		return "ranged"
	var duration := action_duration(unit)
	if unit.kind == "Archer" and unit.get("visual_action", "") == "ranged":
		duration *= 1.0 - BOW_RELEASE
	if time - action_at < duration:
		return unit.visual_action
	if time - unit.get("visual_move_at", -INF) < MOVE_GRACE:
		return "walk"
	return "idle"

const Sprites := preload("res://game/components/unit_sprite.gd")
const SHEETS := "res://assets/visuals/animation/"
const ALLIES := {
	"Knight": "swordsman", "Archer": "forest-archer", "Mage": "cozy-witch",
	"Assassin": "lantern-samurai", "Healer": "cozy-witch", "Tank": "moss-knight",
}
const ENEMIES := {"warrior": "goblin", "guardian": "golem", "forest_guardian": "slime-boss"}
# The height of the standing artwork in each idle sheet, excluding transparent padding.
const STANDING_HEIGHT := {
	"swordsman": 196.0, "forest-archer": 196.0, "cozy-witch": 195.0,
	"lantern-samurai": 196.0, "moss-knight": 204.0,
	"goblin": 165.0, "golem": 221.0, "slime-boss": 196.0,
}
const CLIPS := {
	"swordsman": {"walk": "run", "melee": "attack", "hit": "hurt", "death": "death"},
	"forest-archer": {"walk": "run", "ranged": "shoot", "hit": "hurt"},
	"cozy-witch": {"walk": "walk", "cast": "cast", "heal": "brew", "hit": "hurt"},
	"lantern-samurai": {"walk": "walk", "melee": "iaijutsu", "hit": "parry", "death": "death"},
	"moss-knight": {"walk": "walk", "melee": "attack", "hit": "hurt", "death": "death"},
	"goblin": {"walk": "walk", "melee": "attack", "hit": "hurt", "death": "death"},
	"golem": {"walk": "walk", "melee": "attack", "hit": "hurt", "death": "death"},
	"slime-boss": {"walk": "hop", "melee": "slam", "cast": "split"},
}
const APPEARANCE_CLIPS := {
	"idle": "idle", "walk": "walk", "melee": "normal_attack", "ranged": "normal_attack",
	"cast": "special_attack", "heal": "special_attack", "hit": "hit",
}
const CLIP_CACHE_LIMIT := 32
static var clips := {}
static var missing_clips := {}

static func actor_for(unit: Dictionary) -> String:
	if unit.friendly:
		return ALLIES.get(unit.kind, "")
	return ENEMIES.get(unit.get("art_id", ""), "")

static func action_duration(unit: Dictionary) -> float:
	# Let long sheets play over the attack recovery without moving the damage event.
	return clampf(unit.get("period", 0.6) * 0.72, ACTION_TIME, 0.8)

static func frame_for(actor: String, unit: Dictionary, pose: String, time: float) -> Dictionary:
	var evolved: bool = unit.friendly and int(unit.get("visual_stage", 0)) > 0
	if unit.friendly and pose == "death":
		return {}
	if actor.is_empty() and not evolved:
		return {}
	if not unit.friendly and pose == "revive" and (CLIPS[actor].has("death") or actor == "slime-boss"):
		var age: float = time - unit.visual_revive_at
		return sample(actor, "death", age, REVIVAL_TIME, true)
	var clip: String = "idle"
	var age := time
	var window := 0.0
	match pose:
		"walk":
			clip = CLIPS.get(actor, {}).get(pose, "idle")
			age -= unit.get("visual_walk_started", time)
		"melee", "ranged", "cast", "heal":
			clip = CLIPS.get(actor, {}).get(pose, "idle")
			var start: float = unit.get("visual_action_at", time)
			if pose == "cast":
				var warning: Dictionary = unit.get("ability_warning", {})
				start = float(warning.due) - 0.9 if not warning.is_empty() else maxf(start, unit.get("visual_cast_at", -INF))
			age -= start
			window = action_duration(unit)
			if actor == "forest-archer" and pose == "ranged":
				age = window * BOW_RELEASE
				if archer_windup(unit, time):
					age -= unit.visual_release_in
				else:
					age += time - start + 0.001
		"hit":
			clip = CLIPS.get(actor, {}).get(pose, "idle")
			age -= unit.visual_hit_at
			window = HIT_TIME
		"death":
			clip = CLIPS[actor].get(pose, "death" if actor == "slime-boss" else "idle")
			age -= unit.get("visual_death_at", -INF)
			window = DEATH_TIME
	var offset := float(unit.slot) * 0.09 if pose == "idle" else 0.0
	if evolved:
		return evolution_frame(unit.kind, unit.display_name, unit.visual_stage, pose, age + offset, window)
	return sample(actor, clip, age + offset, window)

static func evolution_frame(kind: String, subclass: String, stage: int, pose: String, age: float, window := 0.0) -> Dictionary:
	var clip: String = APPEARANCE_CLIPS.get(pose, "")
	if clip.is_empty():
		return {}
	return sample("appearances/" + Sprites.evolution_id(kind, subclass, stage), clip, age, window)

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
			clips.erase(clips.keys()[0])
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
		var region: Rect2i = row.region
		var image: Image = data.image.get_region(region)
		var crop := image.get_used_rect()
		if not crop.has_area():
			# Authored death clips may intentionally end on an empty frame.
			data.cache[index] = {"empty": true}
		else:
			image = image.get_region(crop)
			var anchor: Vector2 = row.anchor - Vector2(crop.position)
			var image_scale := 108.0 / float(STANDING_HEIGHT.get(actor, maxf(crop.size.x, crop.size.y)))
			var extent := Vector2(crop.size) * image_scale
			var density := 1.35 if STANDING_HEIGHT.has(actor) else 1.0
			image.resize(maxi(1, roundi(extent.x * density)), maxi(1, roundi(extent.y * density)), Image.INTERPOLATE_LANCZOS)
			data.cache[index] = {
				"texture": ImageTexture.create_from_image(image),
				"bounds": Rect2(-anchor * image_scale, extent),
			}
		# Release the decoded sheet as soon as all its frames are cached.
		if data.cache.size() == data.frames.size():
			data.erase("image")
	return data.cache[index]

static func _load_clip(actor: String, clip: String) -> Dictionary:
	# Evolution sheets use the same JSON format as the existing combat sheets.
	var filename := clip if actor.begins_with("appearances/") else actor + "-" + clip
	var path := SHEETS.path_join(actor).path_join(filename)
	if not ResourceLoader.exists(path + ".json") or not ResourceLoader.exists(path + ".png"):
		return {}
	var metadata: JSON = load(path + ".json")
	var sheet: Texture2D = load(path + ".png")
	var image := sheet.get_image()
	if image.is_compressed():
		image.decompress()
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
	return {"frames": frames, "edges": edges, "duration": duration,
		"loop": metadata.data.meta.loop, "image": image, "cache": {}}

static func healer_texture(frame: Dictionary) -> Texture2D:
	if not frame.has("healer_texture"):
		var image: Image = frame.texture.get_image()
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				if color.a > 0.0 and color.s > 0.20 and color.h >= 0.13 and color.h <= 0.46:
					color.h = lerpf(0.51, 0.59, (color.h - 0.13) / 0.33)
					color.v = minf(color.v * 1.16, 1.0)
					image.set_pixel(x, y, color)
		frame.healer_texture = ImageTexture.create_from_image(image)
	return frame.healer_texture

static func portrait(kind: String, fallback: Texture2D) -> Texture2D:
	var frame := sample(ALLIES.get(kind, ""), "idle", 0.0)
	if not frame.has("texture"):
		return fallback
	return healer_texture(frame) if kind == "Healer" else frame.texture
