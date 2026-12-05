extends "res://tests/phase_8_2c_tactical_smoke.gd"

const SandboxBattle := preload("res://game/developer/sandbox_battle.gd")

const FINAL_BATCH := [
	"phantom_cloak", "venom_mushroom", "war_drum", "frostwalker_powder", "runic_boots", "vengeance_thorn", "shattered_aegis",
	"stoneheart_helm", "scatter_lens", "last_stand", "ricochet_crystal", "arcane_circle", "branching_rune", "infernal_strike", "gale_blade",
	"guardian_totem", "shadow_tunnel", "reaper_hourglass", "guardian_blades", "purification_fruit",
	"merchants_satchel", "guardian_golem", "retaliation_sigil", "guardians_charge", "infernal_barrier", "astral_rift",
]

func _initialize() -> void:
	var counts := {"Common": 0, "Uncommon": 0, "Rare": 0, "Legendary": 0}
	for item: Dictionary in Run.Shop.DATA.relics.values():
		counts[item.rarity] += 1
	check(counts == {"Common": 24, "Uncommon": 20, "Rare": 10, "Legendary": 9}, "Final catalog rarity split")
	_defense()
	_attack_effects()
	_position_and_structures()
	_status_and_speed()
	_final_transactions()
	print("Phase 8.2D tactical shop: %d failures" % failures)
	quit(failures)

func _defense() -> void:
	var run := roster(["Knight", "Tank"])
	equip(run, {"phantom_cloak": 3, "last_stand": 2, "shattered_aegis": 3, "stoneheart_helm": 2, "phoenix_egg": 1, "first_aid": 2})
	var battle := _duel(run)
	var ally := battle.units[0]
	var recipient := battle.units[1]
	var foe := battle.units[-1]
	recipient.position = Vector2(ally.position) + Vector2(40, 0)
	ally.imprint_shield = 0.0
	recipient.imprint_shield = 0.0
	near(ally.relic_shield, ally.max_hp * 0.18, "Last Stand snapshot shield")
	var shield: float = ally.relic_shield
	near(battle._damage(ally, 20.0, 0.0, "", 0.0, foe, true), 0.0, "Phantom Cloak trims the first ranged hit")
	near(ally.relic_shield, shield - 4.0, "Phantom reduction precedes shields")
	shield = ally.relic_shield
	near(battle._damage(ally, shield + 10.0, 0.0, "", 0.0, foe, true), 10.0, "Second ranged hit is unmodified")
	var transferred := minf(shield * 0.4, recipient.max_hp * 0.08)
	near(recipient.transferred_shield, transferred, "Aegis transfers bounded pre-hit shield")
	recipient.relic_shield = 0.0
	battle._damage(recipient, transferred + 1.0)
	check(not recipient.get("aegis_transferred", false), "Transferred shields cannot propagate")
	battle._damage(ally, 100000.0)
	near(ally.hp, 1.0, "Stoneheart prevents lethal hit")
	near(ally.relic_shield, ally.max_hp * 0.05, "Stoneheart rank II adds shield")
	check(battle.relics.phoenix_charges == 1, "Stoneheart protects Phoenix charge")
	check(not ally.get("first_aid_used", false), "Stoneheart leaves 1 HP without spending First Aid on the same hit")
	battle._damage(ally, 100000.0)
	check(battle.relics.revivals.size() == 1 and battle.relics.phoenix_charges == 0, "Next death can queue Phoenix")
	var large := roster(["Knight", "Tank", "Mage", "Archer"])
	equip(large, {"last_stand": 2})
	near(Battle.new(large).units[0].relic_shield, 0.0, "Last Stand excludes an initial army of four")

	equip(run, {"retaliation_sigil": 1, "infernal_barrier": 1, "guardians_charge": 1})
	battle = _duel(run)
	ally = battle.units[0]
	ally.imprint_shield = 0.0
	foe = battle.units[-1]
	var before: float = foe.hp
	near(battle._damage(ally, 40.0, 0.0, "", 0.0, foe), 34.0, "Guardians Charge reduces direct damage")
	near(before - foe.hp, minf(8.5, ally.attack * 0.5), "Retaliation is attributed to direct HP damage")
	before = foe.hp
	battle._damage(ally, 40.0, 0.0, "", 0.0, foe)
	near(foe.hp, before, "Retaliation has per-hero cooldown")
	battle.elapsed = 8.0
	near(battle._damage(ally, 40.0, 0.0, "", 0.0, null, false, true), 30.0, "Infernal Barrier only reduces area damage")
	near(foe.hp, before, "Area and unattributed damage cannot retaliate")
	near(battle._damage(ally, 40.0), 40.0, "Guardians Charge expires and Infernal Barrier does not affect direct damage")

func _attack_effects() -> void:
	var run := roster(["Knight"], true)
	equip(run, {"vengeance_thorn": 3, "scatter_lens": 2, "infernal_strike": 2, "gale_blade": 2})
	var battle := _duel(run)
	var hero := battle.units[0]
	var foe := battle.units[-1]
	var other := foe.duplicate(true)
	other.slot = foe.slot + 1
	other.position += Vector2(30, 0)
	battle.units.append(other)
	hero.hp = hero.max_hp * 0.4
	hero.attack_count = 1
	near(battle.tactical.primary_bonus(hero, foe, 0.0), 0.11, "Vengeance active on low HP; initial target is not a switch")
	near(battle.tactical.primary_bonus(hero, other, 0.0), 0.26, "Scatter bonus on target switch")
	near(battle.tactical.primary_bonus(hero, foe, 1.0), 0.11, "Scatter cooldown blocks repeat switch")
	hero.attack_count = 4
	hero.gale_count = 4
	var before: float = other.hp
	strike(battle)
	check(other.hp < before and hero.attack_count == 5 and hero.gale_count == 5, "Fifth melee attack releases Gale Blade without repeat procs")
	near(battle.tactical.primary_bonus(hero, foe, 1.0), 0.56, "Infernal Strike bonus on fifth attack")

	run = roster(["Mage"], true)
	equip(run, {"branching_rune": 2})
	battle = _duel(run)
	foe = battle.units[-1]
	other = foe.duplicate(true)
	other.position += Vector2(50, 0)
	battle.units.append(other)
	for seed_value in 100:
		battle.tactical.rng.seed = seed_value
		if battle.tactical.rng.randf() < 0.25:
			battle.tactical.rng.seed = seed_value
			break
	before = other.hp
	strike(battle)
	check(other.hp < before and battle.units[0].attack_count == 1, "Branching Rune delivers one extra Mage hit without recursion")

	equip(run, {"venom_mushroom": 3, "venom_fang": 3, "ricochet_crystal": 2, "reaper_hourglass": 1})
	battle = _duel(run)
	hero = battle.units[0]
	foe = battle.units[-1]
	other = foe.duplicate(true)
	other.position += Vector2(50, 0)
	battle.units.append(other)
	var third := other.duplicate(true)
	third.position += Vector2(40, 0)
	battle.units.append(third)
	strike(battle)
	foe.hp = 10.0
	before = other.hp
	battle._damage(foe, 100.0, 0.0, "", 0.0, hero)
	near(before - other.hp, 40.5, "Ricochet Crystal transfers capped primary overkill")
	check(other.tactical_poison.transferred and battle.kills == 1, "Death transfers poison and settles one enemy kill")
	near(other.tactical_poison.rate, float(hero.attack) * 0.2 / 4.0 * 0.60, "Transfer applies the remaining poison fraction")
	near(hero.reaper_until, 4.0, "Primary kill awards Reaper buff")
	near(battle.tactical.attack_speed_factor(hero, 3.0), 1.15, "Reaper boosts attack speed")
	near(battle.tactical.attack_speed_factor(hero, 4.0), 1.0, "Reaper expires")
	before = third.hp
	battle._damage(other, 20000.0)
	check(not third.has("tactical_poison") and third.hp == before, "Transferred poison and unattributed kills cannot propagate")
	var kills := battle.kills
	battle._damage(other, 20000.0)
	check(battle.kills == kills, "Dead target cannot settle twice")
	other.hp = 20.0
	battle._damage(other, 100.0, 0.0, "", 0.0, hero)
	check(battle.kills == kills and third.hp == before, "Revived enemy cannot pay another kill or overkill proc")

func _position_and_structures() -> void:
	var run := roster(["Mage", "Assassin"], true)
	equip(run, {"arcane_circle": 2, "guardian_totem": 1, "guardian_golem": 1, "astral_rift": 1, "guardian_blades": 1, "shadow_tunnel": 1})
	for i in 4:
		run.shop.state.slots[i].position = [0.5, 0.5]
	var original := run.deployment_position(1)
	var battle := _duel(run)
	check(battle.units[1].position.x > 955 and run.deployment_position(1) == original,
		"Shadow Tunnel moves the battle Assassin and preserves preparation deployment")
	var mage := battle.units[0]
	var foe := battle.units[-1]
	mage.position = battle.tactical.structure("arcane_circle").position
	near(battle.tactical.structure("arcane_circle").hp, 375.0, "Circle rank II HP")
	near(battle.tactical.structure("guardian_totem").hp, 400.0, "Totem HP")
	near(battle.tactical.structure("guardian_golem").hp, 500.0, "Golem HP")
	near(battle.tactical.structure("astral_rift").hp, 450.0, "Rift HP")
	near(battle.tactical.attack_speed_factor(mage), 1.15, "Circle attack speed")
	mage.position = battle.tactical.structure("astral_rift").position
	near(battle.tactical.primary_bonus(mage, foe, 0.0), 0.12, "Rift boosts primary damage in its radius")
	mage.position = battle.tactical.structure("guardian_totem").position
	near(battle.tactical.guard_multiplier(mage, 0.0, false), 0.88, "Totem protection aura")
	var golem: Dictionary = battle.tactical.structure("guardian_golem")
	foe.position = Vector2(golem.position) + Vector2(25, 0)
	var before: float = foe.hp
	battle.elapsed = 2.0
	battle.tactical.update(battle)
	var average: float = (mage.attack + battle.units[1].attack) * 0.5
	near(before - foe.hp, average * 0.4, "Golem deals scaled damage on its two-second timer")
	check(battle.tactical.enemy_target(foe, battle.units[1]).get("structure", false), "Enemies can target new structures")
	for id: String in ["arcane_circle", "guardian_golem", "guardian_totem", "astral_rift"]:
		battle._damage(battle.tactical.structure(id), 10000.0)
	near(battle.tactical.attack_speed_factor(mage), 1.0, "Destruction removes speed auras")
	near(battle.tactical.primary_bonus(mage, foe, 0.0), 0.0, "Destruction removes Rift damage bonus")
	near(battle.tactical.guard_multiplier(mage, 0.0, false), 1.0, "Destruction removes Totem protection")
	before = foe.hp
	battle.elapsed = 4.0
	battle.tactical.update(battle)
	near(foe.hp, before, "Destroyed golem stops attacking")
	foe.position = Vector2(mage.position) + Vector2(50, 0)
	var second := foe.duplicate(true)
	second.position += Vector2(50, 0)
	battle.units.append(second)
	battle.elapsed = 5.0
	battle.tactical.update(battle)
	near(before - foe.hp, average * 0.25, "First guardian blade")
	near(before - second.hp, average * 0.25, "Second blade chooses a distinct target")

func _status_and_speed() -> void:
	var run := roster(["Knight"])
	equip(run, {"war_drum": 3, "frostwalker_powder": 3, "runic_boots": 3, "guardians_charge": 1})
	var battle := Battle.new(run)
	var ally := battle.units[0]
	var enemy := battle.units[-1]
	ally.position = Vector2(180, 300)
	enemy.position = Vector2(1100, 300)
	var start: Vector2 = ally.position
	battle._act(ally, 0.05)
	near(start.distance_to(ally.position), float(ally.motion) * 0.05 * 1.11 * 1.25, "Boots and Charge change actual movement")
	near(battle.tactical.attack_speed_factor(ally, 9.9), 1.11, "War Drum boosts opener")
	near(battle.tactical.attack_speed_factor(ally, 10.0), 1.0, "War Drum expires")
	ally.chilled_until = 3.0
	ally.cooldown = 1.0
	battle.advance(0.1)
	near(ally.cooldown, 1.0 - 0.1 * 0.9 * 1.11, "Frostwalker reduces actual incoming chill strength")
	ally.freeze_until = 1.0
	var cooldown: float = ally.cooldown
	battle.advance(0.1)
	near(ally.cooldown, cooldown, "Frostwalker does not bypass freeze")
	equip(run, {"merchants_satchel": 1, "purification_fruit": 1})
	battle = _duel(run)
	check(battle.tactical.satchel_bonus in ["damage", "speed", "guard", "healing"]
		and battle.tactical.satchel_bonus == Battle.new(run).tactical.satchel_bonus, "Satchel selects exactly one deterministic effect")
	ally = battle.units[0]
	enemy = battle.units[-1]
	battle._cast(enemy, {"ability": "freeze", "point": ally.position, "radius": 150.0, "phase": 0})
	check(ally.purification_used and not ally.has("chilled_until") and ally.freeze_until > 0.0,
		"Fruit removes incoming chill but preserves boss freeze")
	enemy.ability_uses = 1
	battle._cast(enemy, {"ability": "curse", "point": ally.position, "radius": 150.0, "phase": 0})
	check(ally.weakened_until > 0.0, "Fruit cannot cleanse a second status")

func _final_transactions() -> void:
	var path := "user://tactical-82d-%d.json" % Time.get_ticks_usec()
	var run := roster(["Mage"], false, path)
	for id: String in FINAL_BATCH:
		run.shop.state.essence = 100
		for rank in range(1, run.shop.max_rank(id) + 1):
			run.shop.state.stock = [{"id": id, "sold": false}, {"id": "shield_wall", "sold": false}, {"id": "phoenix_egg", "sold": false}]
			check(run.buy_relic(0) and not run.buy_relic(0) and run.shop.level(id) == rank, "Buy and upgrade " + id)
			check("%d" not in run.shop.describe(id, rank), "Description renders for " + id)
		if run.shop.definition(id).get("structure", false):
			var structure: Variant = Battle.new(run).tactical.structure(id)
			check(structure != null and structure.position == Run.FIXED_STRUCTURES[id], "Auto-deploy " + id)
			# Legacy checkpoints may still carry coordinates from the placement tool.
			run.shop.state.slots[run.shop.slot_of(id)].position = [0.1, 0.1]
			check(run.save(), "Write legacy position " + id)
		var restored := Run.new(run.profile, path, false)
		check(restored.resumed_checkpoint and restored.shop.level(id) == run.shop.max_rank(id), "Restore " + id)
		if run.shop.definition(id).get("structure", false):
			var structure: Variant = Battle.new(restored).tactical.structure(id)
			check(structure != null and structure.position == Run.FIXED_STRUCTURES[id], "Restore automatic position " + id)
		var slot := run.shop.slot_of(id)
		var before: int = run.shop.state.essence
		var refund := run.shop.refund(slot)
		check(run.recycle_tactical_skill(slot) and run.shop.state.essence == before + refund, "Recycle " + id)
	run.shop.state.erase("tactical_batch_2d")
	run.shop.state.slots[0] = {"id": "war_drum", "level": 3, "invested": 150}
	run.shop.state.slots[1] = {"id": "ricochet_crystal", "level": 3, "invested": 450}
	check(run.save(), "Write pre-expansion checkpoint")
	var legacy := Run.new(run.profile, path, false)
	var effects := Battle.new(legacy).relics.equipped
	check(legacy.resumed_checkpoint and effects.has("attack_speed") and effects.has("ricochet")
		and legacy.shop.level("legacy_war_drum") == 3 and legacy.shop.level("legacy_ricochet_crystal") == 3,
		"Legacy matching IDs restore their original effects and ranks")
	for suffix: String in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(path + suffix)
