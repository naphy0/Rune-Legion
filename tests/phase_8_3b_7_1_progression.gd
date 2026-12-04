extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const SandboxRun := preload("res://game/developer/sandbox_run.gd")
const SandboxProfile := preload("res://game/developer/sandbox_profile.gd")
const Access := preload("res://game/developer/access.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")

const LEVELS := [1, 10, 25, 50, 100, 250, 461, 500]
const ITEMS := ["aegis_charm", "healing_fountain", "shield_wall", "iron_gauntlet",
	"wooden_watchtower", "hunters_mark", "phoenix_egg", "reinforced_barricade"]
const CORES := ["golden_chalice", "blood", "tricksters_note"]
var failures := 0

class MeasuredBattle extends Battle:
	var damage_to_enemies := 0.0
	var damage_to_heroes := 0.0
	var damage_to_structures := 0.0
	var healing := 0.0

	func _damage(target: Dictionary, amount: float, impact_delay := 0.0, impact_cue := "", shield_bonus := 0.0,
			attacker: Variant = null, ranged := false, area := false, critical := false) -> float:
		var actual := super._damage(target, amount, impact_delay, impact_cue, shield_bonus, attacker, ranged, area, critical)
		if target.get("structure", false):
			damage_to_structures += actual
		elif target.friendly:
			damage_to_heroes += actual
		else:
			damage_to_enemies += actual
		return actual

	func record_healing(target: Dictionary, amount: float) -> void:
		super.record_healing(target, amount)
		if target.friendly:
			healing += amount

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	var ordinary := Run.Profile.new("")
	var maximum := Run.Profile.new("")
	for id: String in maximum.Research.DATA.nodes:
		maximum.research_ledger[id] = [maximum.Research.cost(id)]
	var chapter := "abyssal_realm"
	for profile in [ordinary, maximum]:
		profile.campaign_records[chapter + ":Nightmare"] = {"highest": 1}
	var plain := Run.new(ordinary, "", false)
	var max_run := Run.new(maximum, "", false)
	check(plain.start_campaign(chapter, "Nightmare") and max_run.start_campaign(chapter, "Nightmare"),
		"Both profiles start Abyssal Realm Nightmare through campaign entry")
	print("RESEARCH ", JSON.stringify(max_run.research_snapshot.bonuses))
	for run in [plain, max_run]:
		_stat_table(run, "none" if run == plain else "maximum")
	for wave in [34, 35, 49, 50]:
		for seed in [34107, 34109, 34123]:
			_simulate(plain, wave, seed, "ordinary_proxy", 55, false)
			_simulate(max_run, wave, seed, "balanced_max", 55, true)
			for level: int in [100, 250, 500]:
				_simulate(max_run, wave, seed, "balanced_max", level, true)
	for modifier in ["blood_moon", "iron_legion", "healing_curse", "arcane_storm"]:
		_simulate(max_run, 50, 34107, "modifier_sensitivity", 500, true, modifier)
	for seed in [34107, 34109, 34123]:
		_simulate(max_run, 50, seed, "proposal_only", 500, true, "", 0.88)
	if Access.available():
		await _admin()
	else:
		check(false, "Developer access is required for the isolated Admin check")
	print("Phase 8.3B.7.1 progression: %d failures" % failures)
	quit(failures)

func _stat_table(run: Run, research: String) -> void:
	var variants: Array[Array] = []
	for kind: String in Run.CATALOG.classes:
		variants.append([kind, "N", []])
		variants.append([kind, "N", [0, 0]])
		variants.append([kind, "UR", [0, 0]])
	variants.append_array([["Tank", "SSR", []], ["Tank", "N", [1, 1]],
		["Jester", "Special", []], ["Jester", "Special", [0, 0]], ["Jester", "Special", [1, 1]]])
	for variant in variants:
		var pool: Array = run.pools.get("%s:%s" % [variant[0], variant[1]], [])
		for level: int in LEVELS:
			var branch: Array = variant[2]
			if pool.is_empty() or (not branch.is_empty() and level < Run.Growth.milestone(variant[1], branch.size() - 1)):
				continue
			var entry := Run.new_recruit(pool[0])
			entry.absorb_lv = level
			entry.promotions = branch.duplicate()
			run.army[0] = entry
			var hero := run.hero_at(0)
			var probe := Battle.new(run, true)
			var combat: Dictionary = probe.units[0]
			check(combat.attack == hero.attack and combat.defense == hero.defense and combat.max_hp == hero.hp
				and is_equal_approx(combat.period, Battle.attack_period(hero)), "Hero stats agree with battle")
			var rate := (1.0 + run.bonus("army_speed")) / Battle.attack_period(hero)
			var raw_dps: float = hero.attack * rate * (0.58 if variant[0] == "Healer" else 1.0)
			var ehp: float = hero.hp * (1.0 + hero.defense / 100.0)
			print("STAT ", JSON.stringify({"research": research, "class": variant[0], "rarity": variant[1],
				"evolution": hero.subclass, "level": level, "hp": hero.hp, "attack": hero.attack,
				"defense": hero.defense, "attacks_per_second": snappedf(rate, 0.001),
				"raw_basic_dps": snappedf(raw_dps, 0.1), "physical_ehp_armor_only": snappedf(ehp, 0.1)}))

func _simulate(run: Run, wave: int, seed: int, name: String, level: int, advanced: bool, modifier := "", enemy_attack_factor := 1.0) -> void:
	run.wave = wave
	run.battle_id = ""
	run.modifier_id = modifier
	run.capacity = 8 if advanced else 6
	run.army.resize(run.capacity)
	run.army.fill({})
	run.shop.reset(true)
	run.shop.state.unlocked = run.capacity
	run.cores.reset()
	var roster := ["Tank", "Knight", "Healer", "Mage", "Archer", "Assassin", "Jester"]
	for slot in (7 if advanced else 6):
		var kind: String = roster[slot]
		var rarity := "Special" if kind == "Jester" else ("UR" if advanced else "N")
		var entry := Run.new_recruit(run.pools["%s:%s" % [kind, rarity]][0])
		entry.absorb_lv = (level if advanced else [72, 55, 49, 60, 54, 41][slot])
		entry.promotions = [1, 1] if kind in ["Tank", "Jester"] else [0, 0]
		if entry.absorb_lv < Run.Growth.milestone(rarity, 1):
			entry.promotions = [entry.promotions[0]] if entry.absorb_lv >= Run.Growth.milestone(rarity, 0) else []
		entry.deployment = [[0.90, 0.4], [0.83, 0.67], [0.28, 0.54], [0.27, 0.35],
			[0.24, 0.72], [0.8, 0.25], [0.42, 0.70]][slot]
		run.army[slot] = entry
	for i in (ITEMS.size() if advanced else 4):
		var id: String = ITEMS[i]
		run.shop.state.slots[i] = {"id": id, "level": run.shop.max_rank(id) if advanced else 1, "invested": 0}
	run.cores.state.unlocked = 3
	for index in CORES.size():
		run.cores.equip(index, CORES[index])
	if advanced:
		check(run.mount_watchtower(run.unit_key(4)), "Archer mounts the test army watchtower")
	run.battle_seed = str(seed)
	run.battle_id = "ab".repeat(16)
	var battle := MeasuredBattle.new(run)
	var initial := []
	for unit: Dictionary in battle.units:
		if not unit.friendly:
			unit.attack *= enemy_attack_factor
			initial.append([unit.display_name, roundi(unit.hp), snappedf(unit.attack, 0.01),
				snappedf(unit.defense, 0.01), snappedf(1.0 / unit.period, 0.01)])
	if seed == 34107 and name == "balanced_max" and level == 55:
		print("ENCOUNTER ", JSON.stringify({"wave": wave, "kind": run.wave_kind(), "enemies": initial}))
	while not battle.finished and battle.elapsed < 85.0:
		battle.advance(1.0 / 60.0)
	var living := 0
	var friendly_hp := 0.0
	var enemy_hp := 0.0
	for unit: Dictionary in battle.units:
		if unit.friendly and not unit.get("structure", false):
			living += int(unit.hp > 0.0)
			friendly_hp += maxf(0.0, unit.hp)
		elif not unit.friendly:
			enemy_hp += maxf(0.0, unit.hp)
	print("SIM ", JSON.stringify({"wave": wave, "seed": seed, "scenario": name, "level": level,
		"modifier": modifier, "enemy_attack_factor": enemy_attack_factor, "victory": battle.victory, "seconds": snappedf(battle.elapsed, 0.01), "damage_to_enemies": roundi(battle.damage_to_enemies),
		"damage_to_heroes": roundi(battle.damage_to_heroes), "damage_to_structures": roundi(battle.damage_to_structures),
		"recorded_healing": roundi(battle.healing), "friendly_survivors": living,
		"remaining_friendly_hp": roundi(friendly_hp), "remaining_enemy_hp": roundi(enemy_hp),
		"ending": "clear" if battle.victory else ("army wiped" if living == 0 else "timeout")}))

func _admin() -> void:
	check(DirAccess.make_dir_recursive_absolute(Access.DIRECTORY) == OK, "Developer directory exists")
	var profile := SandboxProfile.new(Access.PROFILE)
	var run := SandboxRun.new(profile, Access.CHECKPOINT, false)
	check(profile.unlock_campaigns() and run.start_campaign("abyssal_realm", "Nightmare")
		and is_zero_approx(run.bonus("army_speed")), "Fresh isolated run starts without purchased research")
	check(profile.grant_research() and is_zero_approx(run.bonus("army_speed")),
		"Grant Research respects the active campaign's frozen research")
	check(run.start_campaign("abyssal_realm", "Nightmare") and run.bonus("army_speed") > 0.0
		and run.bonus("army_attack") > 0.0, "New Admin campaign applies granted research")
	run.wave = 34
	if run.set_character("Tank", "N", 100, 2, 0) != 0:
		check(false, "Admin summon")
		return
	var before := run.hero_at(0)
	if run.set_character("Tank", "N", 461, 2, 0, 0) != 0:
		check(false, "Admin changes existing hero to LV 461")
		return
	var hero := run.hero_at(0)
	var combat := Battle.new(run).units[0]
	check(hero.hp > before.hp and hero.attack > before.attack and hero.defense == before.defense
		and Battle.attack_period(hero) < Battle.attack_period(before), "Admin changes HP, attack and cadence with fixed level defense")
	check(combat.attack == hero.attack and combat.defense == hero.defense and combat.max_hp == hero.hp,
		"Admin LV 461 display inputs equal battle inputs")
	var screen := Screen.instantiate()
	screen.run = run
	screen.developer_session = true
	root.add_child(screen)
	var cadence := (1.0 + run.bonus("army_speed")) / float(combat.period)
	check(screen._character_text(hero).contains("%.2f attacks/s" % cadence), "Details show the permanent research cadence")
	print("ADMIN ", JSON.stringify({"level": hero.level, "hero": hero.subclass, "hp": hero.hp, "attack": hero.attack,
		"defense": hero.defense, "old_panel_rate": 1.0 / combat.period, "permanent_rate": cadence}))
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await process_frame
