extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: ", label)

func _run() -> void:
	create_timer(25).timeout.connect(func(): quit(1))
	var audio := root.get_node("GameAudio")
	check(audio.CUES.size() == 46 and audio.has_recordings, "All bundled cue paths available")
	for cue: String in audio.CUES:
		check(ResourceLoader.exists("res://assets/audio/" + cue, "AudioStreamOggVorbis"), "Bundled resource " + cue)
		var stream: AudioStreamOggVorbis = audio.stream(cue)
		check(stream != null and stream.get_length() > 0.04 and audio.stream(cue) == stream, "Decode and cache " + cue)
	var run := Run.new(Run.Profile.new(""), "", false)
	run.profile.campaign_records["whispering_forest:Easy"] = {"clears": 1, "highest": 10}
	run.start_campaign("whispering_forest", "Normal")
	var screen := Screen.instantiate()
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	check(audio.music_key == "whispering_forest", "Campaign preparation selects the chapter track")
	var index: int = audio.music_index
	screen.sync_audio_music()
	check(audio.music_index == index, "Repeated requests preserve playback")
	check(audio.preview_cue("music/defeat.ogg") and audio.music_players[audio.music_index].stream_paused, "Developer preview pauses the soundtrack")
	audio.stop_preview()
	check(not audio.preview.playing and not audio.music_players[audio.music_index].stream_paused, "Stop restores the soundtrack")
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(audio.music_players[audio.music_index].stream_paused, "Background pauses the soundtrack")
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not audio.music_players[audio.music_index].stream_paused, "Foreground resumes the soundtrack")

	screen._settings()
	var sliders: Array[Node] = screen.overlay.find_children("*", "HSlider", true, false)
	check(sliders.size() == 3 and sliders[1].value == 60.0, "Settings exposes three volume sliders")
	sliders[1].value = 37
	audio.set_muted(true)
	audio.save_preferences()
	audio.set_volume("Music", 0.8)
	audio.set_muted(false)
	audio.load_preferences()
	check(is_equal_approx(audio.volumes.Music, 0.37) and audio.muted and AudioServer.is_bus_mute(0), "Volume and mute reload from disk")
	for button: Button in screen.overlay.find_children("*", "Button", true, false):
		if button.text == "Restore Defaults":
			button.pressed.emit()
	check(audio.volumes == audio.DEFAULTS and not audio.muted, "Restore Defaults updates settings and model")
	screen._close()
	await screen.spin_reels(["Knight", "Knight", "Knight", "Archer", "Mage", "Tank", "Tank", "Healer", "Mage"])
	check(run.army_count() == 1 and run.gold == 600 and audio.active_counts().y > 0, "Paid spin settles normally and plays reel cues")
	var map_transition: Tween = audio.transition
	screen.wave_button.pressed.emit()
	screen.speed = 3
	var battle: Battle = screen.battle
	check(battle != null and battle.audio_enabled, "Normal battle hooks enable audio")
	check(audio.music_key == "whispering_forest" and audio.music_index == index and audio.transition == map_transition,
		"Ordinary Fight preserves active map playback")
	battle.units[0].position = battle.units[1].position - Vector2(40, 0)
	battle.units[0].cooldown = 0.0
	battle.advance(1.0 / 60.0)
	check(battle.audio_events.any(func(evt): return evt.cue == "combat/sword"), "Actual melee action generates a class cue")
	screen._play_battle_audio()
	for cue: String in ["shield", "body_hit", "arrow_impact", "heavy_hit", "heal", "magic_impact"]:
		audio.sfx("combat/" + cue, true)
	check(audio.combat.filter(func(player): return player.playing).size() == audio.COMBAT_LIMIT, "Combat voices stay capped at maximum battle speed")
	check(audio.music_players.all(func(player): return player.pitch_scale == 1.0), "Battle speed leaves music pitch unchanged")

	_settle_fight(screen, true)
	check(audio.music_key == "whispering_forest" and audio.transition == map_transition,
		"Ordinary victory leaves map playback running")

	var admin: Node = screen.get_children().back()
	admin.toggle()
	await process_frame
	var play_button: Button
	for button: Button in admin.sheet.find_children("*", "Button", true, false):
		if button.text == "Play effect":
			play_button = button
	check(is_instance_valid(play_button), "Admin Audio Preview exposes a sound picker and Play")
	if is_instance_valid(play_button):
		play_button.pressed.emit()
		check(audio.preview.playing, "Admin button plays a candidate")
	admin.exit_admin()
	check(not audio.preview.playing, "Exiting Admin Mode stops the preview")
	await _encounter(screen, audio, 5, "Judgment", "boss", true, "whispering_forest")
	await _encounter(screen, audio, 10, "Boss", "battle", true, "whispering_forest")
	await _encounter(screen, audio, 20, "Final Boss", "battle", true, "victory")
	screen._main_menu()
	check(audio.music_key == "main_menu", "Main Menu restores its own music")

	run.profile.campaign_records["abyssal_realm:Hard"] = {"clears": 1, "highest": 30}
	screen._new_run(Run.Campaign.ENDLESS, "Easy")
	run.army[0] = Run.new_recruit(run.pools["Knight:N"][0])
	check(audio.music_key == "endless", "Endless preparation selects its own theme")
	await _encounter(screen, audio, 1, "Wave", "endless", false, "endless")
	await _encounter(screen, audio, 5, "Elite", "boss", true, "endless")
	await _encounter(screen, audio, 10, "Judgment", "boss", true, "endless")
	run.lives = 1
	await _encounter(screen, audio, 11, "Wave", "endless", false, "defeat")

	screen.queue_free()
	audio.stop_all()
	await create_timer(0.30).timeout
	print("Phase 7.12 audio smoke: %d failures" % failures)
	quit(failures)

func _settle_fight(screen: Control, won: bool) -> void:
	screen.battle.finished = true
	screen.battle.victory = won
	screen._settle()
	if screen.battle != null:
		screen._finish_battle()

func _encounter(screen: Control, audio: Node, wave: int, kind: String, cue: String, won: bool, after: String) -> void:
	screen.run.wave = wave
	screen.paused = true
	screen.refresh()
	check(screen.run.wave_kind() == kind, "Exercise the " + kind + " path")
	screen.wave_button.pressed.emit()
	check(screen.battle != null and audio.music_key == cue, "%s uses %s" % [kind, cue])
	await create_timer(0.45).timeout
	_settle_fight(screen, won)
	check(audio.music_key == after, "%s settles to %s" % [kind, after])
	if after in ["victory", "defeat"]:
		check(not audio.music_players[audio.music_index].playing, "Terminal track waits for the outgoing track")
	await create_timer(0.45).timeout
	check(audio.active_counts().x == 1, "Only one music player remains after the transition")
	var active: AudioStreamPlayer = audio.music_players[audio.music_index]
	check(active.stream.loop == (after not in ["victory", "defeat"]), "Only background themes loop")
