extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Motion := Battle.CombatAnimation
const Screen := preload("res://game/screens/campaign_screen.tscn")
const CLIPS := ["idle", "walk", "normal_attack", "special_attack", "hit"]

var actors := {}
var frames := 0

func _initialize() -> void:
	create_timer(45.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")

func _run() -> void:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	var start := Time.get_ticks_usec()
	assert(_verify_evolutions(run))
	assert(_verify_enemies(run))
	assert(actors.size() == 32 and frames == 1280)
	assert(Motion.sheet_cache_bytes == 0 and Motion.clips.size() <= Motion.CLIP_CACHE_LIMIT)
	print("Phase 8.5 loaded %d characters, %d clips and %d frames in %.1f ms" %
		[actors.size(), actors.size() * CLIPS.size(), frames, (Time.get_ticks_usec() - start) / 1000.0])
	assert(await _verify_battle_clock(run))
	root.get_node("GameAudio").stop_all()
	await process_frame
	print("Phase 8.5 production artwork checks passed")
	quit()

func _verify_evolutions(run: Run) -> bool:
	for kind: String in Motion.PRODUCTION_CLASSES:
		for tier in 2:
			for branch in 2:
				run.army[0] = Run.new_recruit(run.pools[kind + ":N"][0])
				run.army[0].absorb_lv = 12
				run.army[0].promotions = [branch] if tier == 0 else [branch, branch]
				var battle := Battle.new(run, true)
				var unit: Dictionary = battle.units[0]
				var actor := Motion.actor_for(unit)
				var branch_name: String = Run.Growth.DATA.subclasses[kind][tier][branch].name
				assert(actor == "%s%s/%s_%d" % [Motion.PRODUCTION, kind.to_lower(), branch_name.to_snake_case(), tier + 2])
				assert(_verify_frames(actor))
				var foe: Dictionary = battle.units[1]
				foe.hp = 100000.0
				foe.max_hp = foe.hp
				foe.position = unit.position + Vector2(45, 0)
				unit.cooldown = 0.0
				var original_modifiers: Dictionary = unit.modifiers
				unit.modifiers = {}
				battle.elapsed = 1.0
				battle._act(unit, 1.0 / 60.0)
				var pose := Motion.state(unit, battle.elapsed)
				assert(pose in ["melee", "ranged", "cast"] and Motion.frame_for(actor, unit, pose, 1.0).texture ==
					Motion.sample(actor, "normal_attack", 0.0).texture)
				unit.modifiers = original_modifiers
				assert(_verify_evolution_special(battle, unit, foe, actor))
				battle.advance(1.0 / 60.0)
				assert(Motion.frame_for(actor, unit, Motion.state(unit, battle.elapsed), battle.elapsed).has("texture"))
				assert(Motion.frame_for(actor, unit, "death", battle.elapsed).is_empty())

	return true

func _verify_evolution_special(battle: Battle, unit: Dictionary, foe: Dictionary, actor: String) -> bool:
	battle.elapsed += 1.0
	unit.cooldown = 0.0
	match unit.kind:
		"Mage":
			var extra := foe.duplicate()
			extra.position += Vector2(10, 10)
			battle.units.append(extra)
			battle._act(unit, 1.0 / 60.0)
		"Assassin":
			assert(unit.modifiers.get("pierce", 0.0) > 0.0)
			battle._act(unit, 1.0 / 60.0)
		"Healer":
			unit.hp *= 0.5
			battle._act(unit, 1.0 / 60.0)
		"Tank":
			if unit.modifiers.has("guard"):
				battle._damage(unit, 15.0)
			else:
				battle._act(unit, 1.0 / 60.0)
	var pose := Motion.state(unit, battle.elapsed)
	assert(pose == ("heal" if unit.kind == "Healer" else "special"), actor + "/" + pose)
	assert(Motion.frame_for(actor, unit, pose, battle.elapsed).texture ==
		Motion.sample(actor, "special_attack", 0.0).texture, actor)
	return true

func _verify_enemies(run: Run) -> bool:
	var battle := Battle.new(run, true)
	var ally: Dictionary = battle.units[0]
	var data := Run.Campaign.DATA
	for group: Dictionary in [data.archetypes, data.bosses]:
		for id: String in group:
			var enemy := battle._enemy(group[id], 0, ally.position + Vector2(45, 0),
				8000.0, 25.0, 1.0, 0, group == data.bosses, false, id)
			battle.units.assign([ally, enemy])
			ally.hp = ally.max_hp
			battle.elapsed = 0.0
			var actor := Motion.actor_for(enemy)
			assert(actor == Motion.PRODUCTION + "enemies/" + id)
			assert(_verify_frames(actor))
			assert(_verify_facing(battle, enemy, ally))
			battle.elapsed = 1.0
			enemy.position = ally.position + Vector2(45, 0)
			battle._act(enemy, 1.0 / 60.0)
			enemy.cooldown = 0.0
			battle._act(enemy, 1.0 / 60.0)
			var pose := Motion.state(enemy, battle.elapsed)
			assert(pose in ["melee", "ranged", "cast"] or (id == "shaman" and pose == "heal"))
			assert(Motion.frame_for(actor, enemy, pose, battle.elapsed).has("texture"))
			battle.elapsed = 4.0
			battle._enemy_ability(enemy)
			if group[id].has("ability"):
				assert(enemy.has("ability_warning") and Motion.state(enemy, battle.elapsed) == "special", id)
				assert(Motion.frame_for(actor, enemy, "special", battle.elapsed).texture ==
					Motion.sample(actor, "special_attack", 0.0).texture, id)
				battle.elapsed = enemy.ability_warning.due
				battle._enemy_ability(enemy)
				assert(enemy.ability_uses == 1 and not enemy.has("ability_warning"), id)
				assert(Motion.state(enemy, battle.elapsed) == "special", id)
				assert(Motion.frame_for(actor, enemy, "special", battle.elapsed).has("texture"), id)
				if id == "abyssal_emperor":
					for phase in [1, 2]:
						enemy.hp = enemy.max_hp * (0.6 if phase == 1 else 0.3)
						battle._enemy_ability(enemy)
						assert(enemy.ability_warning.phase == phase)
						assert(Motion.state(enemy, battle.elapsed) == "special")
						battle.elapsed = enemy.ability_warning.due
						battle._enemy_ability(enemy)
						assert(enemy.ability_uses == phase + 1)
						enemy.hp = enemy.max_hp
			else:
				assert(not enemy.has("ability_warning") and Motion.state(enemy, battle.elapsed) == "idle", id)
			battle.elapsed += 3.1
			battle._damage(enemy, 10.0)
			assert(Motion.state(enemy, battle.elapsed) == "hit", id)
			assert(Motion.frame_for(actor, enemy, "hit", battle.elapsed).texture ==
				Motion.sample(actor, "hit", 0.0).texture, id)
			enemy.hp = 0.0
			assert(Motion.state(enemy, battle.elapsed) == "death", id)
			enemy.hp = 100.0
			enemy.visual_revive_at = battle.elapsed
			assert(Motion.state(enemy, battle.elapsed) == "revive", id)
			assert(Motion.frame_for(actor, enemy, "revive", battle.elapsed).texture ==
				Motion.sample(actor, "idle", 0.0).texture, id)

	return true

func _verify_facing(battle: Battle, enemy: Dictionary, ally: Dictionary) -> bool:
	for side: float in [-1.0, 1.0]:
		enemy.position = Vector2(600, 350)
		ally.position = enemy.position + Vector2(350 * side, 0)
		var origin: Vector2 = enemy.position
		battle._act(enemy, 1.0 / 60.0)
		assert(signf(enemy.position.x - origin.x) == side, enemy.art_id)
		assert(signf(Motion.pose_direction(enemy, "walk").x) == side, enemy.art_id)
		ally.position = enemy.position + Vector2(40 * side, 0)
		enemy.cooldown = 0.0
		battle._act(enemy, 1.0 / 60.0)
		# A later target tracking update must not flip the active swing or release.
		Motion.aim(enemy, Vector2(-side, 0))
		assert(signf(Motion.pose_direction(enemy, enemy.visual_action).x) == side, enemy.art_id)
	ally.position = Vector2(350, 350)
	return true

func _verify_frames(actor: String) -> bool:
	assert(not actors.has(actor), actor)
	actors[actor] = true
	var manifest: JSON = load(Motion.ORIGINALS + actor + "/animations.json")
	assert(manifest.data.animations.size() == CLIPS.size())
	for clip: String in CLIPS:
		var spec: Dictionary = manifest.data.animations[clip]
		var elapsed := 0.0
		var textures := {}
		assert(spec.duration_ms.size() == 8 and spec.frame_paths.size() == 8)
		for index in 8:
			var duration: float = spec.duration_ms[index] / 1000.0
			var frame := Motion.sample(actor, clip, elapsed + duration * 0.5)
			assert(frame.has("texture") and frame.bounds.has_area(), "%s/%s/%d" % [actor, clip, index])
			assert(frame.bounds.position.y < 0.0 and absf(frame.bounds.end.y) < 38.0, "%s/%s/%d" % [actor, clip, index])
			assert(not textures.has(frame.texture), "%s/%s/%d" % [actor, clip, index])
			textures[frame.texture] = true
			elapsed += duration
			frames += 1
		if spec.loop:
			assert(Motion.sample(actor, clip, elapsed + 0.01).texture == Motion.sample(actor, clip, 0.01).texture)

	return true

func _verify_battle_clock(run: Run) -> bool:
	assert(run.start_campaign("whispering_forest", "Easy", true))
	run.chapter_id = "crimson_desert"
	run.profile.speed_two_unlocked = true
	run.profile.speed_three_unlocked = true
	run.wave = 10
	for index in Motion.PRODUCTION_CLASSES.size():
		var kind: String = Motion.PRODUCTION_CLASSES[index]
		run.army[index] = Run.new_recruit(run.pools[kind + ":N"][0])
		run.army[index].absorb_lv = 12
		run.army[index].promotions = [0, 0]
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	screen.set_process(false)
	screen.tutorial.skip_all()
	screen._resume_campaign()
	Motion.clips.clear()
	var start := Time.get_ticks_usec()
	var battle := Battle.new(run)
	screen.battle = battle
	screen.field.battle = battle
	screen.paused = true
	screen.refresh()
	var used := 0
	for unit: Dictionary in battle.units:
		var frame := Motion.frame_for(Motion.actor_for(unit), unit, "idle", 0.01)
		used += frame.texture.get_width() * frame.texture.get_height() * 4
	print("Representative encounter setup and first frame per unit: %.1f ms, %.2f MiB RGBA" %
		[(Time.get_ticks_usec() - start) / 1000.0, used / 1048576.0])
	for speed in [1, 2, 3]:
		assert(screen._set_speed(speed))
		var time := battle.elapsed
		screen._process(0.1)
		assert(battle.elapsed == time)
		screen.paused = false
		screen._process(0.1)
		assert(absf(battle.elapsed - time - 0.1 * speed * (2.0 / 3.0)) <= 1.0 / 60.0 + 0.0001)
		screen.paused = true
	if DisplayServer.get_name() != "headless":
		screen.field.queue_redraw()
		await RenderingServer.frame_post_draw
		print("GL Compatibility encounter renderer texture memory: %.2f MiB" %
			(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))
		var capture := OS.get_environment("RUNE_PHASE85_CAPTURE")
		if not capture.is_empty():
			assert(root.get_texture().get_image().save_png(capture) == OK)
	screen.queue_free()
	await process_frame
	return true
