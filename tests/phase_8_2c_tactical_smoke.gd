extends "res://tests/phase_8_2b_tactical_smoke.gd"

const BATCH := ["venom_fang", "burning_blade", "frost_trap", "shieldbreaker", "pursuit_rune",
	"siege_hammer", "ricochet_lens", "glacial_net", "thorn_buckler", "escape_mantle",
	"meteor_stone", "overflowing_chalice", "frozen_scepter"]

func _initialize() -> void:
	var counts := {"Common": 0, "Uncommon": 0, "Rare": 0, "Legendary": 0}
	for item: Dictionary in Run.Shop.DATA.relics.values():
		counts[item.rarity] += 1
	check(counts.Common >= 17 and counts.Uncommon >= 12 and counts.Rare >= 5 and counts.Legendary >= 3,
		"Preserve the Phase 8.2C rarity coverage")
	_statuses()
	_damage_items()
	_healing_and_shields()
	_periodic_effects()
	_transactions()
	print("Phase 8.2C tactical shop: %d failures" % failures)
	quit(failures)

func _duel(run: Run) -> Battle:
	var battle := Battle.new(run)
	var enemy := battle.units[-1]
	enemy.position = Vector2(battle.units[0].position) + Vector2(20, 0)
	enemy.hp = 10000.0
	enemy.max_hp = 10000.0
	return battle

func _statuses() -> void:
	var run := roster(["Archer"])
	equip(run, {"venom_fang": 3, "burning_blade": 3, "frost_trap": 3})
	var battle := _duel(run)
	var enemy := battle.units[-1]
	strike(battle)
	near(enemy.tactical_poison.remaining, 4.0, "Poison applies through a primary attack")
	near(enemy.tactical_burn.remaining, 3.0, "Burn applies through a primary attack")
	near(battle.tactical.slow_factor(enemy, 0, true), 0.80, "Frost Trap slows movement")
	near(battle.tactical.slow_factor(enemy, 0, false), 1.0, "Frost Trap preserves attack cadence")
	var rate: float = enemy.tactical_poison.rate
	battle.elapsed = 1.9
	battle.tactical.update(battle, 1.9)
	strike(battle)
	near(enemy.tactical_poison.rate, rate, "Repeated poison refreshes without stacking")
	near(enemy.tactical_poison.remaining, 4.0, "Repeated poison refreshes the duration")
	near(battle.tactical.slow_factor(enemy, 2.0, true), 1.0, "Repeated hits cannot extend slow window")
	battle.elapsed = 2.0
	strike(battle)
	near(battle.tactical.slow_factor(enemy, 2.0, true), 1.0, "Slow has a reapplication gap")
	var hp: float = enemy.hp
	battle.tactical.update(battle, 4.0)
	near(hp - enemy.hp, float(battle.units[0].attack) * 0.44, "Poison and burn deal their full bounded amounts")
	check(not enemy.has("tactical_poison") and not enemy.has("tactical_burn"), "Both DoTs expire without re-triggering")
	equip(run, {"glacial_net": 2, "frost_trap": 3})
	battle = _duel(run)
	enemy = battle.units[-1]
	strike(battle)
	near(battle.tactical.slow_factor(enemy, 0.0, true), 0.70, "Slows use the strongest movement effect")
	near(battle.tactical.slow_factor(enemy, 0.0, false), 0.70, "Glacial Net reduces attack cadence")
	enemy.boss = true
	near(battle.tactical.slow_factor(enemy, 0.0, false), 0.85, "Bosses resist half of tactical slow")

func _damage_items() -> void:
	var run := roster(["Archer"])
	equip(run, {"shieldbreaker": 3, "pursuit_rune": 3, "siege_hammer": 3})
	var battle := _duel(run)
	var enemy := battle.units[-1]
	enemy.enemy_shield = 80.0
	enemy.enemy_shield_until = 3.0
	near(battle._damage(enemy, 100.0, 0.0, "", 0.4), 100.0 - 80.0 / 1.4, "Shieldbreaker consumes only base damage for overflow")
	near(enemy.enemy_shield, 0.0, "Shield bonus is spent on the shield")
	near(battle._damage(enemy, 100.0, 0.0, "", 0.4), 100.0, "No shield bonus enters exposed HP")
	enemy.definition = Run.Campaign.DATA.archetypes.assassin
	near(battle.tactical.enemy_damage_bonus(enemy), 0.20, "Pursuit reads existing fast-archetype movement")
	enemy.boss = true
	near(battle.tactical.enemy_damage_bonus(enemy), 0.31, "Siege bonus adds on bosses")
	var boosted: float = enemy.hp
	strike(battle)
	var dealt: float = boosted - enemy.hp
	equip(run, {})
	var baseline := _duel(run)
	baseline.units[-1].hp = boosted
	var ordinary_hp: float = baseline.units[-1].hp
	strike(baseline)
	near(dealt, (ordinary_hp - baseline.units[-1].hp) * 1.31, "Pursuit and Siege reach actual attack damage")
	equip(run, {"ricochet_lens": 2, "venom_fang": 1})
	battle = _duel(run)
	enemy = battle.units[-1]
	var bounce := enemy.duplicate(true)
	bounce.position += Vector2(40, 0)
	battle.units.append(bounce)
	for seed_value in 100:
		battle.tactical.rng.seed = seed_value
		if battle.tactical.rng.randf() < 0.30:
			battle.tactical.rng.seed = seed_value
			break
	strike(battle)
	check(bounce.hp < 10000.0 and enemy.has("tactical_poison") and not bounce.has("tactical_poison"), "Ricochet damages one secondary target without applying poison")
	near(10000.0 - bounce.hp, (10000.0 - enemy.hp) * 0.40, "Ricochet carries 40% of primary damage")

func _healing_and_shields() -> void:
	var run := roster(["Healer", "Knight"])
	equip(run, {"thorn_buckler": 2, "escape_mantle": 2, "overflowing_chalice": 1})
	var battle := _duel(run)
	var ally := battle.units[1]
	ally.position = Vector2(battle.units[0].position) + Vector2(20, 0)
	ally.hp = ally.max_hp * 0.80
	battle.units[0].attack = 10000.0
	strike(battle)
	near(ally.hp, ally.max_hp, "Chalice does not overheal HP")
	near(ally.chalice_shield, ally.max_hp * 0.10, "Chalice shield clamps to 10%")
	near(battle._damage(ally, ally.chalice_shield * 0.5), 0.0, "Chalice absorbs incoming damage")
	battle.elapsed = 5.0
	battle.tactical.update(battle)
	check(not ally.has("chalice_shield"), "Chalice expires after five seconds")
	ally.hp = ally.max_hp * 0.30
	ally.imprint_shield = 0.0
	battle._damage(ally, ally.max_hp * 0.10)
	near(ally.relic_shield, ally.max_hp * 0.15, "Mantle protects a surviving ally below threshold")
	ally.relic_shield = 0.0
	ally.hp = ally.max_hp * 0.30
	battle._damage(ally, ally.max_hp * 0.10)
	near(ally.relic_shield, 0.0, "Mantle does not rearm after healing")
	var boss := battle.units[-1]
	boss.hp = 5000.0
	boss.definition = {"regrowth": 0.10}
	boss.ability_uses = 1
	battle._cast(boss, {"ability": "regrow", "radius": 0.0, "phase": 0})
	near(boss.hp, 5750.0, "Thorn cuts boss regrowth")
	var shaman := boss.duplicate(true)
	shaman.kind = "Healer"
	shaman.hp = shaman.max_hp
	shaman.attack = 100.0
	shaman.cooldown = 0.0
	shaman.position = boss.position
	battle.units.append(shaman)
	var prior: float = boss.hp
	battle._act(shaman, 0.0)
	near(boss.hp - prior, 52.5, "Thorn cuts Shaman healing")

func _periodic_effects() -> void:
	var run := roster(["Knight", "Archer"])
	equip(run, {"meteor_stone": 1, "frozen_scepter": 1})
	var battle := _duel(run)
	var enemy := battle.units[-1]
	var boss := enemy.duplicate(true)
	boss.boss = true
	boss.position += Vector2(30, 0)
	var distant := enemy.duplicate(true)
	distant.position += Vector2(350, 0)
	battle.units.append_array([boss, distant])
	battle.elapsed = 9.0
	battle.tactical.update(battle)
	check(battle.tactical.meteor_target == enemy.position, "Meteor warns over the densest cluster")
	battle.elapsed = 10.0
	battle.tactical.update(battle)
	var expected: float = (battle.units[0].attack + battle.units[1].attack) * 0.30
	near(10000.0 - enemy.hp, expected, "Meteor uses average allied attack")
	near(10000.0 - boss.hp, expected, "Meteor hits the cluster")
	near(distant.hp, 10000.0, "Meteor respects radius")
	battle.elapsed = 12.0
	battle.tactical.update(battle)
	near(enemy.freeze_until, 13.0, "Normal enemy freezes one second")
	near(boss.freeze_until, 12.25, "Boss freezes one quarter second")
	check(not distant.has("freeze_until"), "Scepter respects radius")
	battle.units[0].hp = 0.0
	battle.elapsed = 24.0
	battle.tactical.update(battle)
	near(enemy.freeze_until, 13.0, "Scepter requires a living Knight or Tank")

func _transactions() -> void:
	var path := "user://tactical-82c-%d.json" % Time.get_ticks_usec()
	var run := roster(["Knight"], false, path)
	for id: String in BATCH:
		run.shop.state.essence = 100
		for rank in range(1, run.shop.max_rank(id) + 1):
			run.shop.state.stock = [{"id": id, "sold": false}, {"id": "shield_wall", "sold": false}, {"id": "phoenix_egg", "sold": false}]
			check(run.buy_relic(0) and run.shop.level(id) == rank and not run.buy_relic(0), "Purchase and upgrade " + id)
		var resumed := Run.new(run.profile, path, false)
		check(resumed.resumed_checkpoint and resumed.shop.level(id) == run.shop.max_rank(id) and resumed.shop.state.stock[0].sold,
			"Restore ranked item and sold offer " + id)
		var slot := run.shop.slot_of(id)
		var expected := int(run.shop.state.essence) + run.shop.refund(slot)
		check(run.recycle_tactical_skill(slot) and run.shop.state.essence == expected, "Recycle " + id)
	run.shop.state.erase("tactical_meteor_catalog")
	run.shop.state.slots[0] = {"id": "meteor_stone", "level": 3, "invested": 750}
	check(run.save(), "Write pre-expansion legacy meteor checkpoint")
	var legacy := Run.new(run.profile, path, false)
	check(legacy.resumed_checkpoint and legacy.shop.level(Run.Shop.LEGACY_METEOR) == 3, "Legacy meteor migrates without losing rank")
	legacy.shop.state.slots[1] = {"id": "meteor_stone", "level": 1, "invested": 7}
	var dual := Battle.new(legacy)
	check(dual.relics.equipped.has("meteor") and dual.tactical.levels.has("meteor_stone"), "Legacy and tactical meteor are distinct")
	for suffix: String in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
