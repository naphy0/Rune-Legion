extends SceneTree

const Scene := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Visuals := preload("res://game/components/visual_settings.gd")
const CHECKPOINT := "user://phase_6_10c_environment.json"
const LAST_WAVES := [[10, 20, 29, 30], [12, 24, 34, 35], [13, 26, 39, 40], [15, 30, 44, 45], [17, 34, 49, 50]]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for index in Run.Campaign.CHAPTERS.size():
		var chapter: String = Run.Campaign.CHAPTERS[index]
		var last: Array = LAST_WAVES[index]
		var limit: int = Run.Campaign.DATA.chapters[chapter].waves
		check(limit == last[3], chapter + " matches the campaign wave count")
		for slot in 4:
			var first: int = 1 if slot == 0 else last[slot - 1] + 1
			check(Art.battlefield_slot(chapter, first, limit) == slot and Art.battlefield_slot(chapter, last[slot], limit) == slot,
				"%s slot %d covers waves %d–%d" % [chapter, slot, first, last[slot]])
			check(Art.premium_battlefield(chapter, slot) is Texture2D, "%s slot %d loads" % [chapter, slot])
	for wave in range(1, 121):
		@warning_ignore("integer_division")
		var expected := ((wave - 1) / 10) % 4
		check(Art.battlefield_slot("endless", wave, 0) == expected, "Endless wave %d" % wave)
	for slot in 4:
		check(Art.premium_battlefield("endless", slot) is Texture2D, "Endless slot %d loads" % slot)
	check(Art.battlefield_slot("", 1, 30) == -1 and Art.battlefield_slot("endless", 0, 0) == -1, "Unsupported state uses fallback")

	await _screen_lifecycle()
	_clean()
	print("Phase 6.10C environments: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func _screen_lifecycle() -> void:
	_clean()
	var profile := Run.Profile.new("")
	for chapter: String in Run.Campaign.CHAPTERS:
		for mode: String in Run.Campaign.MODES:
			profile.campaign_records[Run.Campaign.key(chapter, mode)] = {"clears": 1}
	var run := Run.new(profile, CHECKPOINT, false)
	for mode: String in Run.Campaign.MODES:
		check(run.start_campaign("whispering_forest", mode) and run.wave_limit() == 30, "%s uses the same campaign length" % mode)
	run.wave = 11
	run.highest = 10
	check(run.save(), "Boundary checkpoint written with existing schema")
	var resumed := Run.new(profile, CHECKPOINT, false)
	check(resumed.resumed_checkpoint and resumed.wave == 11, "Boundary checkpoint restores wave")
	var screen := Scene.instantiate()
	screen.run = resumed
	root.add_child(screen)
	await process_frame
	screen.tutorial.skip_all()
	check(screen.field.environment_slot == 1, "Boundary checkpoint selects Waterfall Ruins")
	var same: WeakRef = weakref(screen.field.environment)
	resumed.wave = 12
	screen.refresh()
	check(screen.field.environment == same.get_ref() and screen.field.previous_environment == null, "Same slot keeps its original resource")
	Visuals.quality = 1
	Visuals.reduced = false
	resumed.wave = 21
	screen.refresh()
	check(screen.field.environment_slot == 2 and screen.field.previous_environment == same.get_ref(), "Next band fades from the prior background")
	await create_timer(0.35).timeout
	check(screen.field.previous_environment == null and same.get_ref() == null, "Crossfade releases the old texture")
	Visuals.reduced = true
	resumed.wave = 30
	resumed.highest = 29
	screen.refresh()
	check(screen.field.environment_slot == 3 and screen.field.previous_environment == null, "Boss environment switches immediately with reduced effects")
	check(resumed.save(), "Boss checkpoint written")
	screen._main_menu()
	check(screen.field.environment == null and screen.field.previous_environment == null, "Main menu releases environment references")
	screen.refresh()
	check(screen.field.environment == null, "Background refresh while in main menu leaves environment released")
	screen._close()
	screen.queue_free()
	await process_frame

	var boss_run := Run.new(profile, CHECKPOINT, false)
	check(boss_run.resumed_checkpoint and boss_run.wave == 30, "Boss checkpoint restores wave")
	screen = Scene.instantiate()
	screen.run = boss_run
	root.add_child(screen)
	await process_frame
	screen.tutorial.skip_all()
	screen._main_menu()
	screen._resume_campaign()
	check(screen.field.environment_slot == 3, "Continue restores the boss environment")
	screen.paused = true
	screen._start_battle()
	check(screen.battle != null and screen.field.environment_slot == 3, "Fight starts on its preparation environment")
	boss_run.wave = 1
	screen.refresh()
	check(screen.field.environment_slot == 3, "Active battle keeps its environment when wave state changes")
	screen.battle = null
	screen.field.battle = null
	screen._new_run("whispering_forest", "Normal")
	check(screen.field.environment_slot == 0, "Restart returns to Forest Entrance")
	screen._new_run("fallen_kingdom", "Normal")
	check(screen.field.environment_chapter == "fallen_kingdom" and screen.field.environment_slot == 0, "Switching chapter selects its first artwork")
	screen.queue_free()
	await process_frame

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _clean() -> void:
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(CHECKPOINT + suffix)
