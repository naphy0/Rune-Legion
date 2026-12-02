extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const LEVELS := {
	"flame_orb": [10, 15, 20, 25, 35], "guardian_shield": [5, 8, 12, 16, 20],
	"healing_spring": [1, 1.5, 2, 2.5, 3], "war_drum": [5, 10, 15, 20, 25],
	"archers_feather": [10, 15, 20, 25, 30], "frost_crystal": [10, 15, 20, 25, 35],
	"vampire_seal": [3, 6, 9, 12, 15], "poison_fang": [8, 12, 16, 20, 25],
	"berserker_heart": [15, 25, 30, 40, 50], "execution_blade": [20, 30, 40, 50, 60],
	"lightning_stone": [2, 3, 4, 5, 6], "ricochet_crystal": [1, 2, 3, 4, 5],
	"explosive_mark": [20, 30, 40, 50, 60], "divine_barrier": [10, 15, 20, 30, 40],
	"phoenix_feather": [1, 2, 3, 4, 5], "meteor_stone": [100, 150, 200, 250, 300],
}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_levels()
	_damage_and_speeds()
	_statuses_and_siphon()
	_secondary()
	_defense_and_revival()
	_meteor()
	await _hud()
	await _visual_scene()
	print("Phase 4A.3.4 combat relics: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)

func setup(ids: Array, level := 5, wave := 15, hero_count := 1) -> Run:
	var run := Run.new(Profile.new(""), "")
	run.start(1, "Hard")
	run.wave = wave
	var knight := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == "N")
	for slot in hero_count:
		run.army[slot] = Run.new_recruit(knight)
	for slot in ids.size():
		run.shop.state.slots[slot] = {"id": ids[slot], "level": level}
	return run

func fixture(ids: Array, level := 5, wave := 15, hero_count := 1) -> Battle:
	var battle := Battle.new(setup(ids, level, wave, hero_count))
	battle.relic_rng.seed = 451
	for effect: Dictionary in battle.relics.equipped.values():
		if effect.has("chance"):
			effect.chance = 1.0
	for unit in battle.units:
		unit.max_hp = 1000.0
		unit.hp = 1000.0
		unit.defense = 0.0
		unit.attack = 100.0
		unit.critical = 0
		unit.modifiers = {}
		unit.position = Vector2(550 + (unit.slot * 10 if not unit.friendly else -20), 320)
		unit.cooldown = 0.0
		unit.relic_shield = unit.max_hp * battle.relics.value("shield") if unit.friendly else 0.0
	return battle

func time(battle: Battle, seconds: float) -> void:
	for index in roundi(seconds * 60):
		battle.elapsed += 1.0 / 60.0
		battle.relics.update(battle, 1.0 / 60.0)

func events(battle: Battle, kind: String) -> Array:
	return battle.relics.events.filter(func(e): return e.kind == kind)

func _levels() -> void:
	for id: String in LEVELS:
		var definition: Dictionary = Run.Shop.DATA.relics[id]
		for level in range(1, 6):
			var relics := Battle.Relics.new([{"id": id, "level": level}])
			var divisor := 1.0 if id in ["lightning_stone", "ricochet_crystal", "phoenix_feather"] else 100.0
			var amount: float = LEVELS[id][level - 1] / divisor
			check(is_equal_approx(relics.value(definition.effect.type), amount), "%s Level %d numerical value" % [id, level])
			check(not Battle.Relics.describe(definition, level).is_empty(), "%s Level %d description" % [id, level])

func _damage_and_speeds() -> void:
	var battle := fixture(["archers_feather", "berserker_heart", "execution_blade", "war_drum"])
	var ally: Dictionary = battle.units[0]
	var enemy: Dictionary = battle.units[1]
	ally.hp = 349.0
	ally.range = 120 # Existing range classification also covers non-Archer units.
	enemy.hp = 299.0
	battle._act(ally, 0.0)
	check(is_equal_approx(enemy.hp, 59.0), "Ranged, low-HP and execute bonuses add to 140%")
	check(events(battle, "ranged_damage").size() == 1 and events(battle, "execute").size() == 1
		and events(battle, "low_health_damage").size() == 1 and events(battle, "attack_speed").size() >= 2,
		"Each activated bonus records its own visible event and War Drum starts with a pulse")
	ally.hp = 350.0
	enemy.hp = 300.0
	ally.range = 100
	ally.cooldown = 0.0
	battle._act(ally, 0.0)
	check(enemy.hp == 200.0, "Thresholds are strict and melee receives no ranged bonus")
	ally.cooldown = 2.0
	battle.advance(0.2)
	check(is_equal_approx(ally.cooldown, 1.75), "War Drum advances allied attack cooldown 25% faster")

func _statuses_and_siphon() -> void:
	var battle := fixture(["flame_orb", "poison_fang", "frost_crystal", "vampire_seal", "healing_spring"])
	var ally: Dictionary = battle.units[0]
	var enemy: Dictionary = battle.units[1]
	var boss: Dictionary = battle.units.back()
	ally.hp = 500.0
	battle._act(ally, 0.0)
	check(ally.hp == 515.0 and enemy.hp == 900.0, "Life steal heals 15% actual direct damage")
	check(is_equal_approx(battle.relics.speed_factor(enemy, 0.0), 0.65), "Frost reduces both clocks and movement by 35%")
	battle.relics.on_attack(battle, ally, boss, 100, 100, false)
	check(is_equal_approx(battle.relics.speed_factor(boss, 0.0), 0.825), "Boss takes half slow")
	ally.hp = 500.0
	time(battle, 1.0)
	check(ally.hp == 530.0, "Healing Spring restores 3% max HP per second")
	check(is_equal_approx(enemy.hp, 900.0 - 35.0 / 3.0 - 5.0), "Burn and poison damage coexist")
	battle.relics.on_attack(battle, ally, enemy, 100.0, 100.0, false)
	var value: float = enemy.hp
	ally.hp = 985.0
	time(battle, 3.0)
	check(is_equal_approx(enemy.hp, value - 50.0) and not enemy.has("relic_burn"), "Refreshed burn expires at 3s without stacking and poison continues")
	check(is_equal_approx(battle.relics.speed_factor(enemy, battle.elapsed + 0.001), 1.0), "Frost expires after refresh duration")
	check(ally.hp == 1000.0, "Healing caps at max HP")
	time(battle, 2.0)
	check(not enemy.has("relic_poison") and is_equal_approx(enemy.hp, value - 60.0), "Poison deals exactly 25% over five seconds")
	enemy.hp = 10.0
	ally.hp = 500.0
	ally.cooldown = 0.0
	battle._act(ally, 0.0)
	battle._damage(enemy, 2000.0)
	check(ally.hp == 501.5 and battle.kills == 1 and battle.essence_kills == enemy.essence_reward, "Overkill cannot inflate life steal, deaths or Essence")

func _secondary() -> void:
	var battle := fixture(["lightning_stone", "ricochet_crystal", "explosive_mark", "flame_orb", "vampire_seal"])
	var ally: Dictionary = battle.units[0]
	ally.range = 101
	ally.hp = 100.0
	battle._act(ally, 0.0)
	check(battle.units[1].hp == 900.0 and battle.units[1].has("relic_burn"), "Primary hit receives exactly one burn and no splash")
	check(battle.units.slice(2).all(func(enemy): return enemy.hp == 850.0 and not enemy.has("relic_burn")),
		"Each other enemy receives one chain, bounce and splash with no secondary procs")
	check(ally.hp == 115.0 and events(battle, "chain_lightning").size() == 5
		and events(battle, "ricochet").size() == 5 and events(battle, "explosion").size() == 1, "Traversal visits distinct targets and secondaries cannot life-steal")
	var overkill := fixture(["lightning_stone", "vampire_seal"], 1)
	overkill.units[0].hp = 500.0
	overkill.units[1].hp = 10.0
	overkill._act(overkill.units[0], 0.0)
	check(is_equal_approx(overkill.units[0].hp, 500.3) and overkill.units[2].hp == 950.0,
		"Secondary damage uses the resolved attack size while life steal excludes overkill")
	var starter := fixture(["lightning_stone", "ricochet_crystal"], 1)
	starter.units[0].range = 120
	starter._act(starter.units[0], 0.0)
	check(events(starter, "chain_lightning").size() == 1 and events(starter, "ricochet").size() == 1,
		"Level 1 chain includes the primary and ricochet adds only one bounce")
	for index in 250:
		starter.relics.emit(starter, "ricochet", Vector2.ZERO, Vector2.ONE)
	check(starter.relics.events.size() == int(Battle.Relics.DATA.visuals.event_limit), "Visual events have a fixed cap")
	time(starter, 1.0)
	check(starter.relics.events.is_empty(), "Visual events expire")

func _defense_and_revival() -> void:
	var run := setup(["guardian_shield", "divine_barrier", "phoenix_feather"], 2, 1, 2)
	var permanent_hp: float = run.hero_at(0).hp
	var battle := Battle.new(run)
	var ally: Dictionary = battle.units[0]
	var second: Dictionary = battle.units[1]
	var shield := permanent_hp * 0.15
	check(is_equal_approx(ally.relic_shield, shield) and second.relic_shield > 0.0, "Barrier starts on every ally")
	check(battle._damage(ally, 10.0) == 0.0 and is_equal_approx(ally.relic_shield, shield - 9.2), "Guardian reduction applies before shield absorption")
	battle._damage(ally, 1000000.0)
	battle._damage(second, 1000000.0)
	check(battle.relics.phoenix_charges == 0 and battle.relics.revivals.size() == 2 and events(battle, "shield").any(func(e): return e.phase == "break"), "Lethal hits queue both charges and shatter barriers")
	for index in 59:
		battle.advance(1.0 / 60.0)
	check(not battle.finished and ally.hp == 0.0, "Battle awaits revivals instead of declaring defeat")
	battle.advance(1.0 / 60.0)
	check(is_equal_approx(ally.hp, ally.max_hp * 0.5) and ally.relic_shield == 0 and events(battle, "revive").size() == 2, "Revival shows after a second at half HP without shield")
	battle.relics.phoenix_charges = 1
	battle._damage(ally, 1000000.0)
	check(battle.relics.phoenix_charges == 1 and battle.relics.revivals.is_empty(), "An ally can revive only once")
	var next := Battle.new(run)
	check(next.relics.phoenix_charges == 2 and is_equal_approx(next.units[0].relic_shield, shield)
		and run.hero_at(0).hp == permanent_hp, "A fresh battle resets shield, charges, cooldowns and leaves permanent stats unchanged")

func _meteor() -> void:
	var battle := fixture(["meteor_stone"], 2, 15, 2)
	battle.units[0].attack = 140.0
	battle.units[1].attack = 60.0
	for index in range(2, battle.units.size()):
		battle.units[index].position = Vector2(900 + index * 3, 300) if index < 6 else Vector2(1100, 560)
	time(battle, 10)
	check(not battle.relics.meteor_warning, "Meteor warning starts one second ahead of impact")
	time(battle, 1)
	check(battle.relics.meteor_warning and battle.relics.meteor_target.y == 300, "Meteor targets the larger cluster")
	battle.units[1].hp = 0.0
	time(battle, 1)
	check(battle.units[2].hp == 790.0 and battle.units[6].hp == 1000.0, "Impact uses living mean attack and only hits its radius")
	check(not battle.relics.meteor_warning and battle.relics.meteor_due == 24.0 and events(battle, "meteor").size() == 1,
		"Meteor impact resets the configurable cooldown and emits an explosion")

func _hud() -> void:
	var run := setup(["divine_barrier", "phoenix_feather", "meteor_stone", "guardian_shield"], 2, 1)
	var screen := Screen.instantiate()
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	screen._start_battle()
	var battle: Battle = screen.battle
	var panel: RefCounted = screen.relic_shop_panel
	check(panel.relic_buttons[0].tooltip_text.contains("15% max HP shield") and panel.relic_buttons[0].modulate.r > 1.3, "HUD has current-level description and start activation")
	check(panel.relic_buttons[1].text.contains("×2") and panel.relic_buttons[2].text.contains("12s"), "HUD shows charges and cooldown")
	battle._damage(battle.units[0], 10000.0)
	time(battle, 1.0)
	panel.update_relic_activity()
	screen.field.queue_redraw()
	await process_frame
	check(panel.relic_buttons[1].text.contains("×1") and panel.relic_buttons[2].text.contains("11s"), "HUD updates consumed charge and countdown")
	check(panel.relic_buttons[0].modulate == Color.WHITE, "Barrier indication clears when depleted and flash expires")
	screen.queue_free()
	await process_frame


func _visual_scene() -> void:
	var run := setup(["flame_orb", "divine_barrier", "meteor_stone"])
	var screen := Screen.instantiate()
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	screen.set_process(false)
	await process_frame
	var battle := fixture(["flame_orb", "guardian_shield", "healing_spring", "war_drum", "archers_feather",
		"frost_crystal", "vampire_seal", "poison_fang"])
	var ally: Dictionary = battle.units[0]
	ally.range = 120
	ally.hp = 600.0
	battle._act(ally, 0.0)
	screen.field.battle = battle
	await _draw_frame(screen.field)
	var area := fixture(["berserker_heart", "execution_blade", "lightning_stone", "ricochet_crystal",
		"explosive_mark", "divine_barrier", "phoenix_feather", "meteor_stone"])
	ally = area.units[0]
	ally.range = 120
	ally.hp = 300.0
	area.units[1].hp = 250.0
	area._act(ally, 0.0)
	screen.field.battle = area
	await _draw_frame(screen.field)
	area._damage(ally, 10000.0)
	time(area, 1.0)
	area.elapsed = 11.63
	area.relics._update_meteor(area)
	for event in area.relics.events:
		event.age = 0.2
	await _draw_frame(screen.field)
	check(area.relics.meteor_warning and not events(area, "revive").is_empty(), "Battlefield receives revival and falling-meteor visual states")
	area.elapsed = 12.0
	area.relics._update_meteor(area)
	screen.battle = area
	area.finished = true
	area.victory = true
	screen._settle()
	check(run.wave == 16 and screen.battle == area and screen.relic_finish_time > 0.0, "Battle outcome is saved before the final effect finishes")
	# Battle playback caps individual frame deltas at 0.25 seconds.
	for frame in 4:
		screen._process(0.25)
	check(screen.battle == null and screen.field.battle == null, "Final visual playback cleans up the completed battle")
	screen.queue_free()
	await process_frame


func _draw_frame(field: Control) -> void:
	field.queue_redraw()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
