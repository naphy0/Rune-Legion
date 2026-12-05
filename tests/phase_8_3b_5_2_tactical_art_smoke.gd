extends SceneTree

const Battle := preload("res://game/progression/auto_battle.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Art := preload("res://game/components/tactical_art.gd")
const STRUCTURES := ["decoy_dummy", "wooden_watchtower", "reinforced_barricade", "healing_fountain", "command_banner"]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func _run() -> void:
	for id: String in Art.VFX:
		var clip: Dictionary = Art.VFX[id]
		check(clip.frame_paths.size() == 6, id + " has six authored frames")
		var frames := {}
		for index in 6:
			var texture := Art.frame(id, (index + 0.5) * float(clip.frame_ms) / 1000.0)
			frames[texture] = true
			var image := texture.get_image()
			check(image.detect_alpha() != Image.ALPHA_NONE, id + " has alpha")
			if id == "protective_shield":
				check(image.get_pixel(221, 218).a < 0.08, "Shield interior remains clear on every frame")
				var rim_alpha := 0.0
				for x in range(12, 55):
					rim_alpha = maxf(rim_alpha, image.get_pixel(x, 218).a)
				check(rim_alpha > 0.7, "Shield keeps a visible rim on every frame")
		check(frames.size() == 6, id + " advances through six textures")
		check((Art.frame(id, Art.duration(id) + 0.01) == Art.frame(id, 0.0)) if clip.loop else
			Art.frame(id, Art.duration(id)) == null, id + " honors loop or end")
	var frame_count := 0
	for id in STRUCTURES:
		var data: Dictionary = Art.STRUCTURES[id]
		frame_count += data.frames.size()
		if id == "wooden_watchtower":
			check(data.frames.is_empty() and Art.tower_foreground().get_image().detect_alpha() != Image.ALPHA_NONE,
				"Watchtower uses a transparent foreground over its empty base")
			continue
		if id == "command_banner":
			var banner := Art.structure_frame(id, 0.0, -INF)
			check(data.frames.is_empty() and banner.texture.get_image().detect_alpha() != Image.ALPHA_NONE
				and banner.texture == Art.structure_frame(id, 1.0, -INF).texture, "Banner renders the approved transparent static art")
			continue
		var delay: float = float(data.duration_ms[0]) / 1000.0
		var first := Art.structure_frame(id, 0.0, 0.0)
		var second := Art.structure_frame(id, delay + 0.001, 0.0)
		check(first.texture != second.texture and first.rect.has_area(), id + " has authored playback")
		check(Art.structure_frame(id, 2.0, -INF).texture != null, id + " has a valid idle or static state")
	check(frame_count == 14, "All verified structure animation frames")
	var icon_count := 0
	for kind in Run.Growth.DATA.native_imprints:
		for icon in Run.Growth.DATA.native_imprints[kind].values():
			var result := Art.imprint_icon(icon, "guardian_shield")
			check(result.resource_path.ends_with("/imprints/" + icon + ".webp"), "Native icon: " + icon)
			icon_count += 1
	check(icon_count >= 30, "All native Imprints map to approved artwork including Jester's shared Imprint")
	for id in STRUCTURES + ["first_aid", "hunters_mark", "longbow_string", "necklace_of_unity", "phoenix_egg", "piercing_arrow", "shield_wall"]:
		check(Art.shop_icon(id, "guardian_shield").resource_path.ends_with("/approved_icons/shop/" + id + ".webp"), "Tactical icon: " + id)

	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.army[0] = Run.new_recruit(run.pools["Archer:N"][0])
	run.army[0].deployment = [0.86, 0.66]
	run.army[1] = Run.new_recruit(run.pools["Knight:N"][0])
	run.army[1].deployment = [0.7, 0.35]
	var structure_positions := [[0.53, 0.26], [0.08, 0.55], [0.48, 0.89], [0.25, 0.43], [0.35, 0.68]]
	run.shop.state.slots.clear()
	for id in STRUCTURES:
		run.shop.state.slots.append({"id": id, "level": 1, "position": structure_positions.pop_front()})
	for id in ["hunters_mark", "phoenix_egg", "aegis_charm"]:
		run.shop.state.slots.append({"id": id, "level": 1})
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	for id: String in screen.Tutorial.ids():
		screen.tutorial.resolve(id, true)
	screen._resume_campaign()
	var field = screen.field
	for id in ["decoy_dummy", "reinforced_barricade", "healing_fountain"]:
		var duration: float = float(Art.STRUCTURES[id].duration_ms[0]) / 1000.0
		check(field._structure_artwork(id, 0.0, 0.0).texture !=
			field._structure_artwork(id, duration + 0.001, 0.0).texture,
			id + " advances through the battlefield renderer")
	for id in field.AddedArt.STRUCTURES:
		var dedicated: Dictionary = field._structure_artwork(id, 1.0, -INF)
		check(dedicated.has("dedicated_bounds") and dedicated.texture.resource_path.ends_with("/static.webp"),
			id + " retains dedicated artwork and bounds")
	var shots := OS.get_environment("RUNE_VFX_SCREENSHOTS")
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join("watchtower-empty.png"))
	var start: Vector2 = field.ground_point(run.deployment_position(0))
	var platform: Vector2 = field._tower_platform()
	field._begin_pointer(-1, start)
	field._release_pointer(platform)
	check(run.watchtower_slot() == 0 and run.occupied_slots() == 2, "Actual Archer drag mounts the tower without spending a slot")
	check(field._hit(platform - Vector2(0, 28), -1, false, true) == 0, "Elevated Archer can be picked")
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join("watchtower-formation.png"))
	field._begin_pointer(-1, platform - Vector2(0, 28))
	field._release_pointer(start)
	check(run.watchtower_slot() == -1, "Dragging the Archer out frees the platform")
	for branch in [[0], [1], [0, 0], [1, 1]]:
		run.army[0].promotions = branch
		screen.refresh()
		field._begin_pointer(-1, start)
		field._release_pointer(platform)
		var form: String = run.hero_at(0).subclass
		check(run.watchtower_slot() == 0 and run.hero_at(0).visual_stage == branch.size(),
			form + " can mount")
		if branch == [1, 1] and not shots.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("watchtower-evolved.png"))
		field._begin_pointer(-1, platform - Vector2(0, 28))
		field._release_pointer(start)
		check(run.watchtower_slot() == -1, form + " can dismount")
	run.army[0].promotions.clear()
	screen.refresh()
	screen.paused = true
	screen.wave_button.pressed.emit()
	var battle: Battle = screen.battle
	check(battle != null, "Normal campaign Fight creates the battle")
	if battle != null:
		await _battle(battle, screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.5.2: %d failures" % failures)
	quit(failures)

func _battle(battle: Battle, screen: Control) -> void:
	var archer := battle.units[0]
	var ally := battle.units[1]
	var enemy: Dictionary = battle.units.back()
	enemy.position = Vector2(690, 390)
	enemy.hp = 400.0
	enemy.max_hp = enemy.hp
	var closer := enemy.duplicate(true)
	closer.slot = 99
	closer.position = archer.position + Vector2(125, 35)
	closer.hp = 100.0
	battle.units.append(closer)
	check(Art.shield_active(archer, battle.elapsed), "Existing Aegis activation enables the bubble")
	var shield: float = archer.relic_shield
	var hp: float = archer.hp
	battle._damage(archer, shield / 2.0)
	check(archer.hp == hp and Art.shield_active(archer, battle.elapsed), "A blocked hit leaves shield visible")
	battle._damage(archer, shield)
	check(not Art.shield_active(archer, battle.elapsed), "Depletion removes bubble")
	archer.chalice_shield = 20.0
	archer.chalice_until = 1.0
	check(Art.shield_active(archer, 0.9) and not Art.shield_active(archer, 1.0), "Expiry hides shield at deadline")
	archer.chalice_shield = 0.0
	battle._act(archer, 0.0)
	check(archer.visual_marked_slot == enemy.slot, "Marker follows real Hunter's Mark selection over closer enemy")
	enemy.hp = 0.0
	battle._act(archer, 0.0)
	check(archer.visual_marked_slot == closer.slot, "Marker transfers when marked enemy dies")
	enemy.hp = enemy.max_hp
	battle._act(archer, 0.0)
	archer.hp = archer.max_hp * 0.6
	battle.tactical.heal_event(battle, archer, 18.0)
	check(archer.visual_heal_at == battle.elapsed and Art.frame("healing_circle", 0.0) != null, "Actual healing launches the circle")
	battle._damage(ally, ally.hp + float(ally.relic_shield) + 10.0)
	check(ally.hp == 0.0 and battle.relics.phoenix_charges == 0 and not ally.has("visual_revive_at"), "Phoenix cue waits for successful revival")
	battle.elapsed = 1.0
	battle.relics.update(battle, 1.0)
	check(ally.hp > 0.0 and ally.visual_revive_at == battle.elapsed, "Successful Phoenix revival anchors the visual")
	battle.elapsed = 1.16
	battle.tactical.heal_event(battle, archer, 16.0)
	var structure: Dictionary = battle.tactical.structure("reinforced_barricade")
	var before: float = structure.hp
	battle._damage(structure, 10.0, 0.12)
	check(structure.hp == before - 10.0 and is_equal_approx(structure.visual_hit_at, 1.28), "Barricade hit animation timestamp preserves damage and impact timing")
	var dummy: Dictionary = battle.tactical.structure("decoy_dummy")
	battle._damage(dummy, 10.0)
	check(dummy.visual_hit_at == battle.elapsed, "Decoy uses the same real damage trigger")
	battle.elapsed = 1.45
	archer.imprint_shield = 5.0
	screen.field.queue_redraw()
	for kind: String in Battle.AdvancedEffects.TACTICAL:
		var effect_kind := "slow" if kind == "chill" else kind
		var effect_id: String = Battle.AdvancedEffects.TACTICAL[kind]
		battle.relics.emit(battle, effect_kind, Vector2.ZERO, enemy.position, kind, 0.0, 0.0, 0, true, enemy)
		var event: Dictionary = battle.advanced_fx.events.back()
		check(event.id == effect_id and event.at == battle.elapsed, kind + " dispatches its Assignment 4 clip")
		var art = screen.field.AddedArt
		var clip: Dictionary = art.COMBAT[effect_id]
		var first: Array = art.frame(clip, 0.0)
		var next: Array = art.frame(clip, float(first[1]) + 0.01)
		check(first[0] != next[0] and event.until > event.at, kind + " advances through its authored clip")
	var output := OS.get_environment("RUNE_VFX_SCREENSHOTS")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("tactical-combat.png"))
		archer.imprint_shield = 0.0
		ally.position = Vector2(700, 300)
		enemy.position = Vector2(960, 380)
		screen.field.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("tactical-heal-revival.png"))
		archer.position = Vector2(865, 270)
		archer.imprint_shield = 5.0
		battle.elapsed += 2.0
		screen.field.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("protected-hero.png"))
