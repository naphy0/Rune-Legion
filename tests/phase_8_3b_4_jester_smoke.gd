extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Visuals := preload("res://game/components/visual_settings.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const Motion := Battle.CombatAnimation
const Jester := Run.Jester
const WILD := Run.Cores.WILD
const FULL := ["Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight", "Knight"]
const SINGLE := ["Knight", "Knight", "Knight", "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"]

var failures := 0

func check(result: bool, label: String) -> void:
	if not result:
		failures += 1
		printerr("FAIL: " + label)

func fixture(path := "") -> Run:
	var run := Run.new(Run.Profile.new(""), path, false)
	run.start_campaign("whispering_forest", "Easy")
	run.rng.seed = 181
	return run

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_settlement()
	_growth()
	_combat()
	_base_deck()
	_art()
	_checkpoints()
	await _inspection()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.4 Jester: %d failures" % failures)
	quit(failures)

func _settlement() -> void:
	var run := fixture()
	check(run.capacity == 5 and Run.CATALOG.classes.size() == 6, "Starting slots and six reel classes")
	check(Run.Cores.DEFINITIONS.size() == 48 and Run.Profile.Research.DATA.nodes.size() == 124, "Core and research catalog sizes")
	for kind: String in Run.CATALOG.classes:
		var ordinary := SINGLE.duplicate()
		ordinary[0] = kind
		ordinary[1] = kind
		ordinary[2] = kind
		run = fixture()
		var result := run.spin(ordinary)
		check(result.summons.any(func(reward): return reward["class"] == kind and reward.rarity != Jester.RARITY), "Ordinary recruitment: " + kind)
	var mixed := SINGLE.duplicate()
	mixed[0] = WILD
	run = fixture()
	var result := run._spin_transaction(mixed, -1)
	check(result.recruited == 1 and result.summons[0]["class"] == "Knight", "Mixed Joker line recruits ordinary hero")
	var special := SINGLE.duplicate()
	for cell in 3:
		special[cell] = WILD
	run = fixture()
	var peer := fixture()
	result = run._spin_transaction(special, -1)
	check(result.summons == peer._spin_transaction(special, -1).summons and run.rng.state == peer.rng.state,
		"Paid three-Joker receipt and RNG are deterministic")
	check(result.recruited == 1 and result.summons[0].rarity == Jester.RARITY and run.occupied_slots() == 2,
		"Paid three Jokers grant one two-slot Special")
	check(Jester.CLASS not in run.mercenary_choices() and not run.call_starter(), "Special stays out of Mercenary and starter recruitment")

	run = fixture()
	run.cores.equip(0, "joker_candle")
	run.grid = [WILD, "Knight", WILD, "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"]
	run.cores.state.candle = 1
	result = run.nudge(1)
	check(result.summons.any(func(reward): return reward["class"] == Jester.CLASS), "Joker Candle Nudge resolves Jester")
	run = fixture()
	run.cores.equip(0, "tricksters_cube")
	run.grid = [WILD, "Knight", WILD, WILD, "Healer", "Archer", "Archer", "Mage", "Tank"]
	result = run.rotate_core_section(0)
	check(result.summons.any(func(reward): return reward["class"] == Jester.CLASS), "Trickster’s Cube resolves newly formed Jester line")

	var last := FULL.duplicate()
	for cell in Run.LINES.back():
		last[cell] = WILD
	run = fixture()
	var expected_gold := run.gold - run.spin_cost()
	result = run._spin_transaction(last, -1)
	check(result.recruited == 8 and result.bonus_essence == 4 and result.summons.back().rarity == Jester.RARITY,
		"Mixed jackpot has eight base rewards, including final-line Jester")
	check(result.summons[-2].guaranteed_ur and result.summons[-2].rarity == "UR" and run.gold == expected_gold,
		"Guaranteed ordinary UR moves to the preceding line without extra jackpot gold")
	run = fixture()
	for core in ["twin", "triple", "fortune_clover", "resonance", "golden_destiny", "echo_lantern", "wild", "jokers_blessing"]:
		run.cores.state.sockets.append(core)
	run.cores.state.clover = 4
	run.cores.state.destiny = 4
	var all_jokers := FULL.map(func(_kind): return WILD)
	result = run._spin_transaction(all_jokers, -1)
	check(result.recruited == 9 and result.bonus_essence == 4 and result.summons.back().guaranteed_ur,
		"All-Joker jackpot grants eight Jesters and a separate ordinary UR")
	check(result.summons.slice(0, 8).all(func(reward): return reward.rarity == Jester.RARITY and not reward.extra),
		"Core bonuses cannot duplicate or alter Jester")
	check(run.overflow() == 12 and run.combat_slots().size() == 2 and not run.can_spin(), "Weighted overflow and one active Jester")
	check(Battle.new(run, true).units.filter(func(unit): return unit.get("jester_reserve", false)).size() == 7,
		"Reserve Jesters remain present in preparation for absorption")
	check(Battle.new(run).units.filter(func(unit): return unit.kind == Jester.CLASS).size() == 1, "Battle excludes Jester duplicates")
	check(run._resolve_lines(Run.LINES, -1, Run.LINES).is_empty(), "Three-Joker lines cannot pay twice")
	check(run.confirm_absorption(run.unit_key(0), run.unit_key(1)) and run.overflow() == 10, "Absorbing a duplicate frees both slots")

func _growth() -> void:
	for branch in 2:
		var run := fixture()
		run.spin(SINGLE)
		run._place_summon(Run.new_recruit(run.pools["Jester:Special"][0]), -1, {})
		var hero := run.hero_at(1)
		var mage: Dictionary = Run.CATALOG.heroes[run.pools["Mage:N"][0]]
		check(hero.hp == mage.hp and hero.attack == mage.attack and hero.speed == mage.speed and
			Run.BALANCE.roles.Jester == Run.BALANCE.roles.Mage, "Base Jester matches Common Mage stats and range")
		var ordinary := run.preview_absorption(run.unit_key(1), run.unit_key(0))
		check(ordinary.gain >= 4 and ordinary.slots == 5 and not ordinary.skill_options.is_empty(), "Jester can inherit ordinary Imprints")
		check(run.confirm_absorption(run.unit_key(1), run.unit_key(0), ordinary.offered), "Ordinary-to-Jester Imprint transfer")
		run.army[1].absorb_lv = 28
		check(run.choose_promotion(run.unit_key(1), 0, branch), "Two-star Jester promotion")
		check(run.hero_at(1).subclass == ["Chaos Harlequin", "Arcane Showman"][branch], "Correct two-star branch")
		check(run.choose_promotion(run.unit_key(1), 1, branch), "Three-star Jester promotion")
		check(run.hero_at(1).subclass == ["Phantom Maestro", "Grand Illusionist"][branch] and run.occupied_slots() == 2,
			"Correct three-star branch, preserving slots")
		var knight_id: int = run.pools["Knight:N"][0]
		run._place_summon(Run.new_recruit(knight_id), -1, {})
		var reverse := run.preview_absorption(run.unit_key(0), run.unit_key(1))
		check(reverse.gain >= 64 + 27 and reverse.offered == "echo_thread", "Jester contributes base XP, stored levels and inheritable Imprint")
		check(run.confirm_absorption(run.unit_key(0), run.unit_key(1), reverse.offered) and "echo_thread" in run.army[0].imprints,
			"Jester-to-ordinary Imprint transfer")

func _combat() -> void:
	var run := fixture()
	run._place_summon(Run.new_recruit(run.pools["Jester:Special"][0]), -1, {})
	check(run.begin_battle(), "Battle seed checkpoint")
	var battle := Battle.new(run)
	var peer := Battle.new(run)
	var ally := battle.units[0]
	var enemy := battle.units[1]
	enemy.position = ally.position + Vector2(90, 0)
	enemy.hp = 10000.0
	enemy.defense = 0.0
	ally.cooldown = 0.0
	battle._act(ally, 0.0)
	check(is_equal_approx(enemy.hp, 10000.0 - ally.attack) and battle.effects.back().ranged, "Rune Card deals 100% ATK with a projectile")
	for hit in 3:
		ally.cooldown = 0.0
		battle._act(ally, 0.0)
	check(is_equal_approx(Jester.damage_factor(enemy, 1.0), 0.85) and Jester.damage_factor(enemy, 3.0) == 1.0,
		"Fourth normal attack applies and expires Trickster’s Luck")
	check(peer.units[0].attack_count == 0 and ally.jester_due == 8.0, "Encounter resets passive and starts special cooldown")
	for name in Jester.SPECIALS:
		if name == Jester.CLASS:
			continue
		var spec: Dictionary = Jester.SPECIALS[name]
		battle.elapsed = 10.0
		ally.display_name = name
		ally.visual_stage = 1
		ally.jester_due = battle.elapsed
		ally.visual_special_at = -INF
		enemy.boss = true
		var before: float = enemy.hp
		battle._act(ally, 0.0)
		check(ally.jester_due == 10.0 + spec.cooldown and ally.has("jester_cast"), "Cooldown and queued animation release: " + name)
		battle.elapsed = ally.jester_cast.due
		battle._act(ally, 0.0)
		if spec.has("damage"):
			check(is_equal_approx(before - enemy.hp, ally.attack * spec.damage), "Area damage: " + name)
			check(is_equal_approx(Jester.effect(enemy, "jester_weakness", battle.elapsed), spec.weakness / 2.0) and
				is_equal_approx(Jester.effect(enemy, "jester_slow", battle.elapsed), spec.slow / 2.0), "Boss weakening and slow are halved")
		else:
			check(is_equal_approx(Jester.effect(ally, "jester_haste", battle.elapsed), spec.haste), "Support haste: " + name)
			if spec.has("shield"):
				var shield: float = ally.max_hp * spec.shield
				check(is_equal_approx(Jester.effect(ally, "jester_shield", battle.elapsed), shield), "Grand Illusionist shield is based on each recipient’s HP")
				check(battle._damage(ally, shield / 2.0) == 0.0 and is_equal_approx(Jester.effect(ally, "jester_shield", battle.elapsed), shield / 2.0),
					"Shield absorbs damage and tracks the remaining amount")

func _base_deck() -> void:
	var run := fixture()
	run._place_summon(Run.new_recruit(run.pools["Jester:Special"][0]), -1, {})
	var cards := {}
	for seed in 20:
		var battle := Battle.new(run)
		var ally := battle.units[0]
		var foe := battle.units[1]
		foe.position = ally.position + Vector2(100, 0)
		foe.hp = 10000.0
		for index in 3:
			var copy := foe.duplicate(true)
			copy.position += Vector2(8.0 * (index + 1), 0)
			battle.units.append(copy)
		battle.rng.seed = seed
		battle.elapsed = 8.0
		battle._act(ally, 0.0)
		var card: Dictionary = ally.jester_cast.card
		cards[card.color] = true
		battle.elapsed = ally.jester_cast.due
		battle._act(ally, 0.0)
		if card.has("damage"):
			check(battle.units.filter(func(unit): return not unit.friendly and unit.hp < 10000.0).size() == 3 and
				is_equal_approx(10000.0 - foe.hp, ally.attack * 1.50), "Crimson hits up to three at 150% ATK")
		elif card.has("weakness"):
			check(is_equal_approx(Jester.damage_factor(foe, battle.elapsed), 0.75) and
				Jester.damage_factor(foe, battle.elapsed + 4.0) == 1.0, "Violet weakening and expiry")
		else:
			check(is_equal_approx(Jester.effect(ally, "jester_haste", battle.elapsed), 0.25) and
				Jester.effect(ally, "jester_haste", battle.elapsed + 4.0) == 0.0, "Golden haste and expiry")
		check(ally.attack_count == 0 and ally.jester_due == 16.0, "Special does not recurse into normal attacks or their Imprints")
	check(cards.size() == 3, "Deterministic RNG selects all three cards")

func _art() -> void:
	for name in Jester.SPECIALS:
		var stage := 0 if name == Jester.CLASS else (1 if name in ["Chaos Harlequin", "Arcane Showman"] else 2)
		var actor := "jester/base" if stage == 0 else Sprites.evolution_id(Jester.CLASS, name, stage)
		check(Sprites.icon({"class": Jester.CLASS, "subclass": name, "visual_stage": stage}) != null, "Static art: " + name)
		var counts := {"idle": 6, "walk": 8, "normal_attack": 8, "special_attack": 12, "hit": 4}
		for clip in counts:
			var data := Motion._load_clip(actor, clip)
			check(data.get("frames", []).size() == counts[clip], "Frame count: " + actor + "/" + clip)
			if data.is_empty():
				continue
			var start := 0.0
			for stop: float in data.edges:
				var frame := Motion.sample(actor, clip, (start + stop) / 2.0)
				check(frame.has("texture") and frame.bounds.has_area(), "Renderable frame: " + actor + "/" + clip)
				start = stop
	check(Motion.clips.size() <= Motion.CLIP_CACHE_LIMIT and Motion.sheet_cache_bytes <= Motion.SHEET_CACHE_BUDGET,
		"Jester frames obey the existing animation cache limits")

func _inspection() -> void:
	Visuals.reduced = true
	var run := fixture()
	var board := FULL.map(func(_kind): return WILD)
	var result := run._spin_transaction(board, -1)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	await process_frame
	screen._show_summons(result.summons)
	screen.selected = 1
	screen.refresh()
	check(screen.summon_rows.get_child_count() == 9 and screen.character_rarity.text.contains("Special") and
		screen.character_rarity.text.contains("2 slots") and screen.character_name.tooltip_text.contains("Reserve duplicate"),
		"Summon results and inspection identify Special slots and reserve status")
	check(screen.hud.text.contains("17 / 5") and screen.progression_notice.body.text.contains("One Jester fights") and
		screen.detail.text.contains("Chaos Deck"), "HUD and stats describe occupancy, duplicates and abilities")
	screen.queue_free()
	await process_frame

func _checkpoints() -> void:
	var path := "user://phase_8_3b_4_jester_smoke.json"
	for candidate in [path, path + ".bak", path + ".recovery", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
	var run := fixture(path)
	var last := FULL.map(func(_kind): return WILD)
	run._spin_transaction(last, -1)
	check(run.begin_battle(), "Save overflow and active Jester battle")
	var restored := Run.new(Run.Profile.new(""), path, false)
	check(restored.resumed_checkpoint and restored.occupied_slots() == 17 and restored.combat_slots() == run.combat_slots() and
		restored.rng.state == run.rng.state and restored.battle_seed == run.battle_seed, "Restore weighted army, RNG and battle seed")
	for candidate in [path, path + ".bak", path + ".recovery", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)

	run = fixture()
	run.spin(SINGLE)
	var legacy := run.snapshot().duplicate(true)
	legacy.version = 13
	legacy.grid = last
	legacy.rune_cores.wild_classes = {"0": "Knight"}
	legacy.credited_lines = {"0:Knight": true}
	check(Run.Store.write(path, legacy), "Write version 13 fixture")
	var saved: Dictionary = Run.Store.read(path).research_snapshot
	restored = Run.new(Run.Profile.new(""), path, false)
	check(restored.resumed_checkpoint and restored.army_count() == 1, "Legacy restore preserves the ordinary reward")
	check(restored.credited_lines.has("0:Jester") and restored.credited_lines.has("0:Knight"),
		"Legacy restore migrates an already credited Joker line")
	check(restored.research_snapshot == saved, "Legacy restore preserves frozen research")
	for candidate in [path, path + ".bak", path + ".recovery", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
