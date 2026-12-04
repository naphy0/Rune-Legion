extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Battle := preload("res://game/progression/auto_battle.gd")

func _initialize() -> void:
	call_deferred("_run")

func _present(label: String, action: Callable) -> void:
	var start := Time.get_ticks_usec()
	action.call()
	await RenderingServer.frame_post_draw
	print(label, ": ", (Time.get_ticks_usec() - start) / 1000.0, " ms")

func _run() -> void:
	root.size = Vector2i(1600, 900)
	Engine.max_fps = 0
	var profile := Run.Profile.new("")
	var run := Run.new(profile, "", false)
	var screen := Screen.instantiate()
	if not screen.has_method("_resume_campaign"):
		screen.free()
		quit(1)
		return
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen.tutorial.skip_all()
	await _present("main_menu", screen._main_menu)
	print("process_start_to_menu: ", Time.get_ticks_msec(), " ms")
	await _present("research", screen._research)
	screen._close()
	run.start_campaign("whispering_forest", "Easy", true)
	var items := ["wooden_watchtower", "decoy_dummy", "reinforced_barricade", "healing_fountain", "command_banner", "aegis_charm"]
	for i in items.size():
		run.shop.state.slots[i] = {"id": items[i], "level": 1}
	await _present("campaign", screen._resume_campaign)
	await _present("shop_and_first_animation_frames", screen.relic_shop_panel.show_shop)
	await create_timer(2.4).timeout
	screen._close()
	for n in [2, 8]:
		run.capacity = 8
		run.army.resize(8)
		for i in 8:
			run.army[i] = {} if i >= n else Run.new_recruit(run.pools[Run.CATALOG.classes[i % Run.CATALOG.classes.size()] + ":N"][0])
		run.wave = 9 if n == 8 else 1
		run.battle_seed = str(73113 + n)
		run.battle_id = "ab".repeat(16)
		screen.refresh()
		var battle := Battle.new(run)
		screen.battle = battle
		screen.field.battle = battle
		screen.paused = true
		var sample_ticks := 0
		var sample_draw := 0
		var max_effects := 0
		var rendered_calls := 0.0
		for i in 110:
			var before := Time.get_ticks_usec()
			battle.advance(1.0 / 60.0)
			max_effects = maxi(max_effects, battle.effects.size() + battle.skill_events.size() + battle.relics.events.size())
			if i >= 30:
				sample_ticks += Time.get_ticks_usec() - before
			before = Time.get_ticks_usec()
			screen.field.queue_redraw()
			await RenderingServer.frame_post_draw
			if i >= 30:
				sample_draw += Time.get_ticks_usec() - before
				rendered_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		print("  peak effect events: ", max_effects, ", draws/frame: ", rendered_calls / 80.0)
		print("combat_", n, "_heroes: simulation ", sample_ticks / 80000.0, " ms, rendered ", sample_draw / 80000.0, " ms")
		screen.battle = null
		screen.field.battle = null
	print("texture_memory_monitor_bytes: ", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	print("outline_cache: ", screen.field.outlines.size())
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await process_frame
	quit()
