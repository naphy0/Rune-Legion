extends SceneTree

const Art := preload("res://game/components/visual_assets.gd")
const Premium := preload("res://game/components/preparation_theme.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Scene := preload("res://game/screens/campaign_screen.tscn")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var profile := Run.Profile.new("")
	for chapter: String in Run.Campaign.CHAPTERS:
		profile.campaign_records[Run.Campaign.key(chapter, "Normal")] = {"clears": 1, "highest": 30}
	var run := Run.new(profile, "", false)
	check(run.start_campaign("whispering_forest", "Normal"), "Start the fixture campaign")
	var screen := Scene.instantiate()
	screen.run = run
	root.add_child(screen)
	await process_frame
	screen.tutorial.skip_all()
	for chapter: String in Run.Campaign.CHAPTERS:
		var entry: Dictionary = Run.Campaign.DATA.chapters[chapter]
		check(run.start_campaign(chapter, "Hard"), "Switch to %s Hard" % chapter)
		run.wave = run.wave_limit()
		screen.refresh()
		var portrait := Art.premium_boss_portrait(entry.boss)
		check_alpha(portrait, entry.boss)
		check(screen.boss_panel.visible and screen.boss_portrait.texture == portrait
			and screen.boss_details.text.contains("Hard · Wave %d" % run.wave)
			and screen.boss_details.text.contains(run.chapter_name()) and screen.field.environment_slot == 3,
			"Boss panel and final-wave background match " + chapter)
	check(run.start_campaign("endless", "Normal"), "Unlock Endless")
	run.wave = 10
	screen.refresh()
	check(not screen.boss_panel.visible and screen.boss_portrait.texture == null, "Unmatched Judgment has no campaign portrait")

	check(run.start_campaign("whispering_forest", "Normal"), "Restart campaign")
	for rarity in ["N", "R", "SR", "SSR", "UR"]:
		var id := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == rarity)
		run.army[0] = Run.new_recruit(id)
		screen.selected = 0
		screen.refresh()
		var frame := Art.premium_rarity_frame(rarity)
		check_alpha(frame, rarity)
		check(screen.inspection_rarity.texture == frame and frame.get_image().get_pixelv(Vector2i(frame.get_size()) / 2).a < 0.05,
			"Inspection frame follows rarity and retains a transparent center")
	screen._show_machine()
	check(screen.inspection_rarity.texture == null, "Closing inspection releases its frame")

	for reward: String in Art.PREMIUM_REWARD_ICONS:
		check_alpha(Art.premium_reward_icon(reward), reward)
	for style in ["standard", "rare", "premium", "boss"]:
		check_alpha(Art.premium_reward_card(style), style)
	check(Premium.reward_style("Common") == "standard" and Premium.reward_style("Rare") == "rare"
		and Premium.reward_style("SR") == "premium", "Card treatment follows existing rarity")
	for effect in ["sword_slash", "lightning", "explosion", "healing", "shield", "revival", "meteor"]:
		check_alpha(Art.premium_combat_effect(effect), effect)

	run.wave = run.wave_limit()
	screen.refresh()
	screen.paused = true
	screen._start_battle()
	var boss: Dictionary = screen.battle.units.filter(func(unit): return unit.boss)[0]
	check(screen.boss_details.text.contains("Health %d / %d" % [ceili(boss.hp), ceili(boss.max_hp)]),
		"Combat boss card reads the live boss health")
	for multiplier in [1, 2, 3]:
		screen.speed = multiplier
		var elapsed: float = screen.battle.elapsed
		screen._process(0.1)
		check(screen.battle.elapsed == elapsed, "Paused presentation at ×%d" % multiplier)
		screen.paused = false
		screen._process(0.1)
		screen.paused = true
		check(is_equal_approx(screen.battle.elapsed - elapsed, 0.1 * multiplier), "Combat clock at ×%d" % multiplier)
	screen.battle.victory = true
	var before := profile.crystals
	var attempt: String = screen.battle.attempt_id
	screen._settle()
	var credited := profile.crystals
	check(credited > before and run.result == "Victory", "Final boss settlement credits existing campaign rewards")
	run.complete_battle(true, {}, 1, 1, attempt)
	check(profile.crystals == credited, "Presentation does not add a second claim")
	screen._main_menu()
	check(screen.field.combat_art.is_empty() and screen.field.environment == null and screen.boss_portrait.texture == null,
		"Main menu releases battle and boss art")
	screen.queue_free()
	await process_frame
	print("Phase 6.10D presentation: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func check_alpha(texture: Texture2D, label: String) -> void:
	check(texture != null and texture.get_image().detect_alpha() != Image.ALPHA_NONE, label + " loads with alpha")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
