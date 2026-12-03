extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const Motion := preload("res://game/components/combat_animation.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const PATHS := {
	"Knight": ["Royal Guardian", "Rune Blademaster", "Divine Guardian", "Sword Emperor"],
	"Archer": ["Sharpshooter", "Wind Ranger", "Deadeye", "Storm Ranger"],
	"Mage": ["Arcanist", "Flamecaller", "Archmage", "Inferno Archmage"],
	"Assassin": ["Shadowblade", "Phantom", "Shadow Reaper", "Night Phantom"],
	"Healer": ["Priestess", "Oracle", "High Priestess", "Divine Oracle"],
	"Tank": ["Iron Guardian", "Rune Sentinel", "Iron Fortress", "Titan Sentinel"],
}
var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _initialize() -> void:
	var player := Run.Profile.new("")
	var path := "user://evolution-%d.json" % Time.get_ticks_usec()
	for kind: String in PATHS:
		for branch in 2:
			verify_branch(player, path, kind, branch)
	check(Sprites.evolution_textures.size() <= Sprites.EVOLUTION_CACHE_LIMIT, "Evolution texture cache is bounded")
	check(Motion.clips.size() <= Motion.CLIP_CACHE_LIMIT, "Animation clip cache is bounded")
	for candidate: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
	print("Phase 7.5A evolution smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func verify_branch(player: Run.Profile, path: String, kind: String, branch: int) -> void:
	var run := Run.new(player, path, false)
	check(run.start_campaign("whispering_forest", "Easy"), "Start the first campaign")
	var id: int = run.pools[kind + ":N"][0]
	run.army[0] = Run.new_recruit(id)
	var base := run.hero_at(0)
	check(base.stars == 1 and Sprites.icon(base).resource_path.ends_with("/chibi/" + kind.to_lower() + ".webp"), kind + " base texture and star")
	check(run.promotion_options(0).is_empty(), "Recruit has no early evolution")
	var key := run.unit_key(0)
	run.army[0].absorb_lv = run.promotion_threshold(0)
	check(run.promotion_options(0).size() == 2 and run.choose_promotion(key, 0, branch), kind + " first choice")
	verify_sprite(run.hero_at(0), PATHS[kind][branch], 2)
	run = Run.new(player, path, false)
	check(run.resumed_checkpoint and run.army[0].promotions == [branch], "Checkpoint restores first path")
	check(run.promotion_options(0).is_empty(), "Final evolution still requires level 12")
	run.army[0].absorb_lv = run.promotion_threshold(0)
	var options := run.promotion_options(0)
	check(options.size() == 1 and options[0].name == PATHS[kind][branch + 2], kind + " final option matches path")
	check(not run.choose_promotion(key, 1, 1 - branch), "Final evolution cannot switch paths")
	check(run.choose_promotion(key, 1, branch), kind + " final choice saves")
	run = Run.new(player, path, false)
	check(run.resumed_checkpoint and run.army[0].promotions == [branch, branch], "Checkpoint restores final path")
	var hero := run.hero_at(0)
	verify_sprite(hero, PATHS[kind][branch + 2], 3)
	var battle := Battle.new(run, true)
	var unit: Dictionary = battle.units[0]
	check(unit.display_name == hero.subclass and unit.rarity == base.rarity, "Battle appearance and rarity are independent")
	for pose: String in ["idle", "walk", "melee", "cast", "hit", "death"]:
		unit.visual_hit_at = 0.0
		var has_clip := kind in ["Knight", "Archer"] and pose != "death"
		check(Motion.frame_for(Motion.actor_for(unit), unit, pose, 0.0).has("texture") == has_clip,
			"Expected animation or static fallback for %s %s" % [unit.display_name, pose])
	if kind == "Knight":
		run.army[0].promotions[1] = 1 - branch
		var before := run.hero_at(0)
		check(run.save(), "Save a legacy mixed-path checkpoint")
		run = Run.new(player, path, false)
		hero = run.hero_at(0)
		check(run.resumed_checkpoint and run.army[0].promotions == [branch, 1 - branch], "Legacy mixed path remains readable")
		check(hero.combat_effects == before.combat_effects and hero.subclass == PATHS[kind][branch + 2], "Legacy effects survive and appearance follows the first path")

func verify_sprite(hero: Dictionary, title: String, stars: int) -> void:
	var sprite := Sprites.icon(hero)
	check(hero.stars == stars and hero.subclass == title, title + " title and stars")
	check(sprite.resource_path.ends_with("/%s_%d.png" % [title.to_snake_case(), stars]), title + " runtime path")
	check(sprite.get_size() == Vector2(384, 384) and sprite == Sprites.character_portrait(hero), title + " imported texture and portrait")
