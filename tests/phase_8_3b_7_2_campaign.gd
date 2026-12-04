extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const PRIORITY := ["healing_fountain", "aegis_charm", "shield_wall", "phoenix_egg", "iron_gauntlet",
	"first_aid", "reinforced_barricade", "hunters_mark", "crossfire_emblem", "wooden_watchtower",
	"vanguard_armor", "war_drum", "command_banner", "healer_manual", "decoy_dummy"]
const CORE_PRIORITY := ["tricksters_note", "blood", "jokers_blessing", "golden_chalice", "cycle_rune",
	"wild", "cascade", "joker_candle", "joker_seed", "essence_leaf"]
const RARITIES := ["N", "R", "SR", "SSR", "UR", "Special"]
var ledger: Dictionary
var focus_one := false

class SeededCampaign extends Run:
	var fixture_seed: int

	func _initialize_campaign_rng() -> void:
		rng.seed = fixture_seed

	func _new_campaign_id() -> String:
		return ("campaign:%d" % fixture_seed).sha256_text().left(32)

	func _new_attempt_id() -> String:
		return ("%s:%d:%d" % [run_id, wave, lives]).sha256_text().left(32)

class ObservedBattle extends Battle:
	var dealt := 0.0
	var received := 0.0
	var healed := 0.0
	var shield_loss := 0.0

	func _damage(target: Dictionary, amount: float, impact_delay := 0.0, impact_cue := "", shield_bonus := 0.0,
			attacker: Variant = null, ranged := false, area := false, critical := false) -> float:
		var before := _shield(target)
		var actual := super._damage(target, amount, impact_delay, impact_cue, shield_bonus, attacker, ranged, area, critical)
		if not target.friendly:
			dealt += actual
		elif not target.get("structure", false):
			received += actual
			shield_loss += maxf(0, before - _shield(target))
		return actual

	func _shield(target: Dictionary) -> float:
		var jester: Vector2 = target.get("jester_shield", Vector2.ZERO)
		return jester.x + target.get("imprint_shield", 0.0) + target.get("relic_shield", 0.0) + target.get("chalice_shield", 0.0) + target.get("transferred_shield", 0.0)

	func record_healing(target: Dictionary, amount: float) -> void:
		super.record_healing(target, amount)
		if target.friendly:
			healed += amount

func _initialize() -> void:
	call_deferred("_play")

func _play() -> void:
	var args := OS.get_cmdline_user_args()
	var chapter := args[0] if args.size() > 0 else "abyssal_realm"
	var difficulty := args[1] if args.size() > 1 else "Nightmare"
	focus_one = "focus" in args
	var seed := int(args[2]) if args.size() > 2 and args[2].is_valid_int() else 731
	var research_percent := int(args[3]) if args.size() > 3 and args[3].is_valid_int() else (0 if "fresh" in args else 100)
	var profile := _research_fixture(research_percent)
	var run := SeededCampaign.new(profile, "", false)
	run.fixture_seed = seed
	if not run.start_campaign(chapter, difficulty):
		quit(1)
		return
	var render := DisplayServer.get_name() != "headless"
	var screen: Control
	if render:
		root.size = Vector2i(1600, 900)
		screen = Screen.instantiate()
		screen.run = run
		screen.profile = profile
		root.add_child(screen)
		screen.tutorial.skip_all()
		screen._resume_campaign()
	ledger = {"spins": 0, "nudges": 0, "summons": 0, "rarities": {}, "absorptions": 0, "gold_spent": 0,
		"gold_received": 0, "jackpots": 0, "evolutions": 0, "awakenings": 0}
	print("START ", JSON.stringify({"chapter": chapter, "mode": difficulty, "run": run.run_id,
		"seed": seed, "research_percent": research_percent, "research_spent": profile.research_refund(), "policy": "focus" if focus_one else "balanced",
		"research_nodes": profile.research_ledger.size(), "starting_gold": run.gold}))
	var attempts := 0
	while run.active and attempts < (510 if chapter == "endless" else 70):
		_prepare(run)
		if run.army_count() == 0 and not run.call_starter():
			print("STOP no available recruits")
			break
		if not run.begin_battle():
			printerr("Fight rejected at wave ", run.wave)
			quit(1)
			return
		var wave := run.wave
		var modifier := run.modifier_id
		var encounter := run.wave_kind()
		var outcome := ObservedBattle.new(run)
		var roster := []
		var level_sum := 0
		var max_level := 0
		for slot: int in run.combat_slots():
			var hero := run.hero_at(slot)
			roster.append([hero["class"], hero.subclass, hero.rarity, hero.level, hero.get("awakenings", []).map(func(a): return a.name), hero.get("faction_formation", 0.0)])
			max_level = maxi(max_level, hero.level)
			level_sum += hero.level
		if render:
			screen.battle = outcome
			screen.field.battle = outcome
			screen.paused = true
			screen.refresh()
		while not outcome.finished:
			for tick in (18 if render else 60):
				outcome.advance(1.0 / 60.0)
			if render:
				screen.field.queue_redraw()
				await RenderingServer.frame_post_draw
		if render:
			var capture := OS.get_environment("RUNE_CAMPAIGN_CAPTURES")
			if not capture.is_empty() and (wave in [1, 5, 10, 20, 30, 40, 50] or not outcome.victory):
				root.get_texture().get_image().save_jpg(capture.path_join("wave-%02d-attempt-%02d.jpg" % [wave, attempts]), 0.88)
			screen.battle = null
			screen.field.battle = null
		var gold := run.gold
		var items: Array = run.shop.state.slots.filter(func(slot): return not slot.is_empty()).duplicate(true)
		if not run.complete_battle(outcome.victory, outcome.survivors(), outcome.kills, outcome.essence_kills, outcome.attempt_id):
			printerr("Settlement rejected at wave ", wave)
			quit(1)
			return
		ledger.gold_received += run.gold - gold
		print("WAVE ", JSON.stringify({"wave": wave, "attempt": attempts + 1, "victory": outcome.victory,
			"lives": run.lives, "modifier": modifier, "encounter": encounter, "gold": run.gold, "essence": run.shop.state.essence, "roster": roster,
			"maximum_lv": max_level, "mean_lv": snappedf(float(level_sum) / roster.size(), 0.01),
			"items": items, "cores": run.cores.state.sockets.filter(func(id): return not id.is_empty()),
			"survivors": outcome.survivors().size(), "enemy_hp_remaining": roundi(_enemy_hp(outcome)),
			"seconds": snappedf(outcome.elapsed, 0.01), "damage_dealt": roundi(outcome.dealt),
			"damage_received": roundi(outcome.received), "healing": roundi(outcome.healed),
			"observed_shield_loss": roundi(outcome.shield_loss), "totals": ledger,
			"ending": "clear" if outcome.victory else ("wipe" if outcome.survivors().is_empty() else "timeout")}))
		attempts += 1
	print("RESULT ", JSON.stringify({"result": run.result, "wave": run.wave, "lives": run.lives, "attempts": attempts}))
	if render:
		get_root().get_node("GameAudio").stop_all()
		screen.queue_free()
		await process_frame
	quit()

func _research_fixture(percent: int) -> Run.Profile:
	var profile := Run.Profile.new("")
	for chapter: String in Run.Campaign.CHAPTERS:
		for difficulty: String in Run.Campaign.MODES:
			profile.campaign_records[Run.Campaign.key(chapter, difficulty)] = {"highest": 1, "clears": 1, "paid_wave": 0}
	var ids: Array = profile.Research.DATA.nodes.keys()
	ids.sort_custom(func(a, b): return profile.Research.DATA.nodes[a].tier < profile.Research.DATA.nodes[b].tier)
	var budget := 0
	for id: String in ids:
		budget += profile.Research.cost(id)
	profile.crystals = roundi(budget * clampi(percent, 0, 100) / 100.0)
	var changed := true
	while changed:
		changed = false
		for id: String in ids:
			if profile.buy_research(id):
				changed = true
	return profile

func _enemy_hp(battle: Battle) -> float:
	var hp := 0.0
	for unit: Dictionary in battle.units:
		if not unit.friendly:
			hp += maxf(0.0, unit.hp)
	return hp

func _prepare(run: Run) -> void:
	_resolve(run)
	while run.can_spin():
		var price := run.spin_cost()
		var old := run.gold
		var result := run.spin_random()
		if result.is_empty():
			break
		ledger.spins += 1
		ledger.gold_spent += price
		ledger.gold_received += run.gold - old + price
		_count(result)
		_resolve(run)
		var reel := _nudge_reel(run)
		if reel >= 0 and run.overflow() == 0 and run.nudges_remaining() > 0:
			var before := run.gold
			var nudge := run.nudge(reel)
			if not nudge.is_empty():
				ledger.nudges += 1
				ledger.gold_received += run.gold - before
				_count(nudge)
				_resolve(run)
	var indices := range(run.shop.state.stock.size())
	indices.sort_custom(func(a, b): return _priority(run.shop.state.stock[a].id, PRIORITY) < _priority(run.shop.state.stock[b].id, PRIORITY))
	for index: int in indices:
		if not run.shop.can_buy(index):
			continue
		var id: String = run.shop.state.stock[index].id
		if id in PRIORITY or (run.shop.state.essence >= 8 and run.shop.empty_slot() >= 0):
			run.buy_relic(index, -1)
	var front := 0
	var back := 0
	for slot: int in run.combat_slots():
		var kind: String = run.hero_at(slot)["class"]
		var melee := kind in ["Tank", "Knight", "Assassin"]
		var row := front if melee else back
		var bounds := Run.DEPLOYMENT
		var point := bounds.position + bounds.size * Vector2(0.88 if kind == "Tank" else (0.72 if melee else 0.43),
			0.36 + 0.12 * (row % 5))
		if kind == "Archer" and run.watchtower_slot() < 0 and run.mount_watchtower(run.unit_key(slot)):
			continue
		if run.watchtower_slot() != slot:
			run.deploy(run.unit_key(slot), point)
		front += int(melee)
		back += int(not melee)

func _priority(id: String, preferred: Array) -> int:
	var index := preferred.find(id)
	return index if index >= 0 else preferred.size()

func _resolve(run: Run) -> void:
	while run.has_core_offer():
		var ids: Array = run.cores.state.offer.duplicate()
		ids.sort_custom(func(a, b): return _priority(a, CORE_PRIORITY) < _priority(b, CORE_PRIORITY))
		if not ids.is_empty() and run.cores.state.sockets.find("") in range(run.cores.state.unlocked) and run.choose_core(ids[0]):
			continue
		if not run.request_core_decline() or not run.confirm_core_decline():
			break
	_promote(run)
	while run.overflow() > 0:
		if not _absorb(run):
			break
		_promote(run)

func _promote(run: Run) -> void:
	while run.next_promotion() >= 0:
		var slot := run.next_promotion()
		var kind: String = run.hero_at(slot)["class"]
		if not run.choose_promotion(run.unit_key(slot), run.army[slot].promotions.size(), int(kind == "Healer")):
			break
		ledger.evolutions += 1
	if not run.has_method("next_growth_choice"):
		return
	var slot: int = run.next_growth_choice()
	while slot >= 0:
		var options: Array = run.awakening_options(slot)
		if options.is_empty():
			return
		var hero := run.hero_at(slot)
		var choice := 0
		if hero["class"] == "Tank":
			choice = 1 if hero.awakenings.size() == 1 else 0
		elif hero["class"] == "Mage" and hero.awakenings.size() == 1:
			choice = 1
		if not run.choose_awakening(run.unit_key(slot), hero.awakenings.size(), choice):
			return
		ledger.awakenings += 1
		slot = run.next_growth_choice()

func _absorb(run: Run) -> bool:
	var counts := {}
	for slot in run.army.size():
		var hero := run.hero_at(slot)
		if not hero.is_empty():
			counts[hero["class"]] = counts.get(hero["class"], 0) + 1
	var donor := -1
	var weakest := INF
	for slot in run.army.size():
		var hero := run.hero_at(slot)
		if hero.is_empty():
			continue
		var kind: String = hero["class"]
		var role_value := (70.0 if kind in ["Healer", "Tank"] else 28.0) if counts[kind] == 1 else 0.0
		var keep: float = RARITIES.find(hero.rarity) * 14.0 + hero.level * 2.5 + role_value + (7.0 if hero.get("faction_formation", 0.0) > 0.0 else 0.0)
		if keep < weakest:
			weakest = keep
			donor = slot
	if donor < 0:
		return false
	var choice := -1
	var best := -INF
	for slot in run.army.size():
		if slot == donor or run.unit_key(slot).is_empty():
			continue
		var preview := run.preview_absorption(run.unit_key(slot), run.unit_key(donor))
		if preview.is_empty():
			continue
		var hero := run.hero_at(slot)
		var value: float = float(hero.level) if focus_one else RARITIES.find(hero.rarity) * 5.0 - hero.level * 0.70
		if hero["class"] == "Tank":
			value += 8.0
		if value > best:
			best = value
			choice = slot
	if choice < 0:
		return false
	var target := run.unit_key(choice)
	var source := run.unit_key(donor)
	var preview := run.preview_absorption(target, source)
	var imprint := ""
	if not focus_one and not preview.skill_options.is_empty() and preview.skill_options[0].replace == -1 and preview.conversion_gain - preview.gain <= 3:
		imprint = preview.offered
	if not run.confirm_absorption(target, source, imprint):
		return false
	ledger.absorptions += 1
	_count({"summons": run.last_harvest})
	return true

func _count(outcome: Dictionary) -> void:
	for recruit: Dictionary in outcome.get("summons", []):
		ledger.summons += 1
		var rarity: String = recruit.rarity
		ledger.rarities[rarity] = ledger.rarities.get(rarity, 0) + 1
	for frame: Dictionary in outcome.get("frames", [outcome]):
		if frame.get("winning_line_count", 0) == 8 or frame.get("lines", []).size() == 8:
			ledger.jackpots += 1

func _nudge_reel(run: Run) -> int:
	if run.grid.size() != 9:
		return -1
	var best := 0
	var reel := -1
	for column in 3:
		var shifted := run.grid.duplicate()
		for row in [2, 1]:
			shifted[column + row * 3] = shifted[column + (row - 1) * 3]
		shifted[column] = "unknown"
		var matches := Run.board_lines(shifted).filter(func(line): return line.any(func(cell): return cell % 3 == column)).size()
		if matches > best:
			best = matches
			reel = column
	return reel
