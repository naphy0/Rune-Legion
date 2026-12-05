extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const NEW := [
	"iron_gauntlet", "aegis_charm", "vanguard_armor", "knight_manual", "archer_manual",
	"mage_manual", "assassin_manual", "tank_manual", "healer_manual", "heavy_bowstring",
	"crossfire_emblem", "burning_heart",
]
var failures := 0

func _initialize() -> void:
	check(Run.Shop.DATA.relics.size() >= 24, "At least 24 shop entries")
	for kind: String in ["Knight", "Tank"]:
		var run := roster([kind], true)
		var base := Battle.new(run).units[0]
		var id := "knight_manual" if kind == "Knight" else "tank_manual"
		for rank in range(1, 4):
			equip(run, {id: rank, "burning_heart": 1, "aegis_charm": rank})
			var battle := Battle.new(run)
			var hero := battle.units[0]
			var hp: float = base.max_hp * (1.0 + Run.Shop.skill_value(id, rank)) * 0.8
			near(hero.max_hp, hp, kind + " evolved max HP")
			near(hero.hp, hp, kind + " starts at adjusted full health")
			near(Battle.new(run).units[0].hp, hp, "No repeated HP scaling")
			near(hero.relic_shield, hp * Run.Shop.skill_value("aegis_charm", rank), "Aegis uses final HP")
			check(battle.relics.events.any(func(evt): return evt.kind == "shield"), "Aegis reuses shield VFX")
			near(battle._damage(hero, 1.0), 0.0, "Aegis absorbs damage")
		equip(run, {"shield_wall": 3, "vanguard_armor": 3})
		var battle := Battle.new(run)
		var hero := battle.units[0]
		hero.imprint_shield = 0.0
		near(battle._damage(hero, 100.0), 100.0 * 0.84 * 0.89, "Vanguard stacks with original Shield Wall")
	for kind: String in ["Mage", "Assassin"]:
		var run := roster([kind], true)
		var manual := "mage_manual" if kind == "Mage" else "assassin_manual"
		var base := attack(run)
		equip(run, {manual: 3})
		near(attack(run), base * 1.12, kind + " evolved damage")
	var shield_run := roster(["Archer"])
	equip(shield_run, {"aegis_charm": 3, "divine_barrier": 1})
	var shield_hero := Battle.new(shield_run).units[0]
	near(shield_hero.relic_shield, shield_hero.max_hp * 0.26, "Aegis and legacy shield combine")
	var run := roster(["Archer"], true)
	var ordinary := attack(run)
	equip(run, {"iron_gauntlet": 3})
	near(attack(run), ordinary * 1.11, "Iron Gauntlet boosts attack")
	equip(run, {"burning_heart": 1})
	near(attack(run), ordinary * 1.35, "Burning Heart damage boost")
	equip(run, {"heavy_bowstring": 2, "longbow_string": 3, "archer_manual": 3, "hunters_mark": 2})
	near(attack(run), ordinary * (1.0 + 0.35 + 0.28 + 0.04), "Both bowstrings and Hunter's Mark apply")
	var ranged := Battle.new(run)
	near(ranged.tactical.attack_speed_factor(ranged.units[0]), 1.11 * 0.90 * 0.80, "Archer cadence with both bowstrings")
	var rival := ranged.units[1]
	var high := rival.duplicate(true)
	high.hp = rival.hp + 100.0
	ranged.units.append(high)
	check(ranged._target(ranged.units[0], false) == high, "Hunter's Mark targets high HP")
	equip(run, {"piercing_arrow": 3})
	ranged = Battle.new(run)
	var archer := ranged.units[0]
	rival = ranged.units[1]
	archer.position = Vector2(200, 300)
	rival.position = Vector2(230, 300)
	high = rival.duplicate(true)
	high.position = Vector2(270, 300)
	var before: float = high.hp
	ranged.units.append(high)
	strike(ranged)
	check(high.hp < before, "Piercing Arrow damages the enemy behind the target")
	run = roster(["Knight", "Archer"])
	equip(run, {"crossfire_emblem": 2, "necklace_of_unity": 1, "command_banner": 2})
	run.shop.state.slots[2].position = [0.5, 0.5]
	var battle := Battle.new(run)
	battle.units[0].position = battle.tactical.structure("command_banner").position
	near(battle.tactical.damage_bonus(battle.units[0], false), 0.09 + 0.06 + 0.11, "Crossfire, Unity and Banner coexist")
	run.army[1] = {}
	battle = Battle.new(run)
	near(battle.tactical.crossfire_bonus, 0.0, "Melee-only formation cannot trigger Crossfire")
	run = roster(["Healer", "Knight"], true)
	var baseline := heal(run, false)
	equip(run, {"healer_manual": 2, "iron_gauntlet": 3})
	near(heal(run, false), baseline * 1.15, "Evolved Healer manual boosts healing without Iron Gauntlet scaling it")
	near(heal(run, true), 1.0, "Healer boost cannot overheal")
	_structures()
	_shop()
	print("Phase 8.2B tactical shop: %d failures" % failures)
	quit(failures)

func roster(kinds: Array, evolved := false, path := "") -> Run:
	var player := Run.Profile.new("")
	# Combat and purchase tests exercise the complete tactical catalog.
	for id: String in player.Research.DATA.nodes:
		if player.Research.DATA.nodes[id].effect.type == "shop_unlock":
			player.research_ledger[id] = [player.Research.cost(id)]
	var run := Run.new(player, path, false)
	run.start_campaign("whispering_forest", "Easy")
	for i in kinds.size():
		var entry := Run.new_recruit(run.pools[kinds[i] + ":N"][0])
		if evolved:
			entry.absorb_lv = 12
			entry.promotions = [0, 0]
		run.army[i] = entry
	return run

func equip(run: Run, ranks: Dictionary) -> void:
	run.shop.state.slots.fill({})
	var index := 0
	for id: String in ranks:
		run.shop.state.slots[index] = {"id": id, "level": ranks[id], "invested": run.shop.price(id) * ranks[id]}
		index += 1

func strike(battle: Battle) -> void:
	var unit := battle.units[0]
	unit.critical = 0.0
	unit.cooldown = 0.0
	battle._act(unit, 0.0)

func attack(run: Run) -> float:
	var battle := Battle.new(run)
	var target := battle.units[1]
	target.position = Vector2(battle.units[0].position) + Vector2(20, 0)
	target.max_hp = 10000.0
	target.hp = target.max_hp
	strike(battle)
	return target.max_hp - target.hp

func heal(run: Run, cap: bool) -> float:
	var battle := Battle.new(run)
	var target := battle.units[1]
	target.position = Vector2(battle.units[0].position) + Vector2(20, 0)
	target.hp = target.max_hp * (0.8 if cap else 0.1)
	var before: float = target.hp
	if cap:
		battle.units[0].attack = 100000.0
	strike(battle)
	return (target.hp - before) / (target.max_hp - before) if cap else target.hp - before

func _structures() -> void:
	var run := roster(["Archer", "Knight"])
	equip(run, {"decoy_dummy": 2, "reinforced_barricade": 2, "wooden_watchtower": 1,
		"healing_fountain": 1, "first_aid": 2, "phoenix_egg": 1})
	check(run.mount_watchtower(run.unit_key(0)), "Archer enters an available Watchtower")
	check(not run.mount_watchtower(run.unit_key(1)), "Knight cannot enter the platform")
	var battle := Battle.new(run)
	var hero := battle.units[0]
	var enemy := battle.units[2]
	var tactical := battle.tactical
	near(tactical.structure("decoy_dummy").hp, 400.0, "Decoy has ranked HP")
	near(tactical.structure("reinforced_barricade").hp, 565.0, "Barricade has ranked HP")
	check(tactical.occupies_tower(hero) and hero.position == Run.FIXED_STRUCTURES.wooden_watchtower, "Archer occupies stationary Watchtower")
	enemy.position = Vector2(hero.position) + Vector2(float(hero.range) * 1.25, 0.0)
	hero.cooldown = 0.0
	var before_shot: float = enemy.hp
	battle._act(hero, 0.0)
	check(enemy.hp < before_shot, "Tower preserves Archer range bonus")
	enemy.position = Vector2(1080, Run.FIXED_STRUCTURES.decoy_dummy.y)
	check(battle._target(enemy, false) == battle.units[1], "Tower occupant is deprioritized against a living ground ally")
	check(tactical.enemy_target(enemy, battle.units[1]).id == "decoy_dummy", "Decoy attracts enemies ahead of the army")
	tactical.structure("decoy_dummy").hp = 0.0
	enemy.position = Run.FIXED_STRUCTURES.reinforced_barricade + Vector2(150, 0)
	battle.units[1].position = Run.FIXED_STRUCTURES.reinforced_barricade - Vector2(400, 0)
	check(tactical.enemy_target(enemy, battle.units[1]).id == "reinforced_barricade", "Barricade intercepts the enemy's approach")
	enemy.position.y -= 55.0
	battle.units[1].position.y -= 55.0
	check(tactical.enemy_target(enemy, battle.units[1]).id == "reinforced_barricade", "Barricade also intercepts along its visible depth")
	enemy.position.y += 130.0
	battle.units[1].position.y += 130.0
	check(tactical.enemy_target(enemy, battle.units[1]) == battle.units[1], "Enemies can pass beyond the end of the barricade")
	enemy.position.y = Run.FIXED_STRUCTURES.reinforced_barricade.y
	battle.units[1].position.y = Run.FIXED_STRUCTURES.reinforced_barricade.y
	var barricade: Dictionary = tactical.structure("reinforced_barricade")
	battle._damage(barricade, barricade.hp + 1.0)
	check(tactical.structure("reinforced_barricade") == null, "A lethal hit removes the barricade")
	check(tactical.enemy_target(enemy, battle.units[1]) == battle.units[1], "Destroyed wall clears the approach")
	battle.units[1].hp = 0.0
	check(battle._target(enemy, false) == hero, "Tower occupant becomes a valid target when ground allies fall")
	var in_range := battle.units[1]
	in_range.hp = in_range.max_hp * 0.5
	in_range.position = Run.FIXED_STRUCTURES.healing_fountain
	hero.hp = hero.max_hp * 0.5
	battle.elapsed = 3
	tactical.update(battle)
	near(in_range.hp, in_range.max_hp * 0.52, "Fountain heals nearby ally")
	near(hero.hp, hero.max_hp * 0.5, "Fountain excludes distant tower occupant")
	in_range.position = Run.FIXED_STRUCTURES.healing_fountain + Vector2(151, 0)
	battle.elapsed = 6
	tactical.update(battle)
	near(in_range.hp, in_range.max_hp * 0.52, "Fountain stops healing allies who leave its radius")
	hero.hp = hero.max_hp * 0.20
	tactical.first_aid(battle, hero)
	near(hero.hp, hero.max_hp * 0.38, "First Aid triggers once")
	battle._damage(hero, 100000.0)
	battle.elapsed += 1.1
	battle.relics.update(battle, 1.1)
	near(hero.hp, hero.max_hp * 0.30, "Phoenix Egg revives first casualty")
	battle._damage(hero, 100000.0)
	check(battle.relics.revivals.is_empty(), "Phoenix Egg cannot revive twice")
	_check_banner()

func _check_banner() -> void:
	var run := roster(["Knight"])
	equip(run, {"command_banner": 1})
	var battle := Battle.new(run)
	var ally := battle.units[0]
	ally.position = Run.FIXED_STRUCTURES.command_banner
	var first := battle.units[1]
	first.position = Vector2(640, 105)
	var second := first.duplicate(true)
	second.slot = 99
	second.position = Vector2(710, 560)
	battle.units.append(second)
	battle.tactical.update(battle)
	check(battle._target(ally, false) == first, "Banner calls the foremost enemy over the nearer enemy")
	second.position.x = 620.0
	battle.elapsed = 2.9
	battle.tactical.update(battle)
	check(battle._target(ally, false) == first, "Banner holds its command until the next pulse")
	battle.elapsed = battle.tactical.COMMAND_INTERVAL
	battle.tactical.update(battle)
	check(battle._target(ally, false) == second, "Banner retargets at the next pulse")
	near(battle.tactical.damage_bonus(ally, false), run.Shop.skill_value("command_banner", 1), "Existing banner damage bonus")

func _shop() -> void:
	var path := "user://tactical-batch-smoke-%d.json" % Time.get_ticks_usec()
	var run := roster(["Knight"], false, path)
	check(run.shop.state.stock.size() == 3 and run.shop.next_refresh() == 3, "Existing offer count and refresh period")
	equip(run, {"longbow_string": 3, "reinforced_barricade": 2, "phoenix_egg": 1})
	run.shop.state.slots[run.shop.slot_of("reinforced_barricade")].position = [0.1, 0.1]
	check(run.save(), "Save legacy barricade position")
	var legacy := Run.new(run.profile, path, false)
	check(Battle.new(legacy).tactical.structure("reinforced_barricade").position == Run.FIXED_STRUCTURES.reinforced_barricade,
		"Legacy coordinates do not move the automatic barricade")
	check(legacy.resumed_checkpoint and legacy.shop.level("longbow_string") == 3
		and legacy.shop.level("phoenix_egg") == 1 and legacy.shop.level("reinforced_barricade") == 2,
		"Restore original-item checkpoint ranks")
	var restored_wall: Variant = Battle.new(legacy).tactical.structure("reinforced_barricade")
	check(restored_wall != null and Vector2(restored_wall.position).is_equal_approx(Run.FIXED_STRUCTURES.reinforced_barricade),
		"Restored structure takes its automatic position")
	run.shop.state.slots.fill({})
	for id: String in NEW:
		run.shop.state.essence = 100
		for rank in range(1, run.shop.max_rank(id) + 1):
			run.shop.state.stock = [{"id": id, "sold": false}, {"id": "shield_wall", "sold": false}, {"id": "phoenix_egg", "sold": false}]
			check(run.buy_relic(0) and run.shop.level(id) == rank and not run.buy_relic(0), "Purchase and upgrade once: " + id)
		var resumed := Run.new(run.profile, path, false)
		check(resumed.resumed_checkpoint and resumed.shop.state == JSON.parse_string(JSON.stringify(run.shop.state)),
			"Restore checkpoint for " + id)
		var slot := run.shop.slot_of(id)
		var expected := int(run.shop.state.essence) + run.shop.refund(slot)
		check(run.recycle_tactical_skill(slot) and run.shop.state.essence == expected and run.shop.level(id) == 0, "Recycle " + id)
	for suffix: String in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)

func near(actual: float, expected: float, label: String) -> void:
	check(is_equal_approx(actual, expected), "%s (%f vs %f)" % [label, actual, expected])

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", label)
