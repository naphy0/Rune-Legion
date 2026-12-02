extends SceneTree
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const KINDS := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank"]
const SEEDS := [11, 38, 83, 150, 257, 602]

func _initialize() -> void:
	call_deferred("_run")

func _campaign(kinds: Array, seed: int, upgraded := false) -> Dictionary:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy")
	run.rng.seed = seed
	for slot in kinds.size():
		var ids: Array = run.pools[kinds[slot] + (":R" if upgraded else ":N")]
		run.army[slot] = Run.new_recruit(ids[seed % ids.size()])
	var reached := 0
	var cleared := 0
	var losses := {}
	var healed := false
	while run.active:
		reached = run.wave
		if upgraded:
			# A fixed progression fixture isolates combat from recruitment luck.
			var level := 1 + 2 * [4, 8, 13, 20].filter(func(wave): return reached >= wave).size()
			for slot in kinds.size():
				run.army[slot].absorb_lv = level
				run.army[slot].promotions = [0] if level >= Run.Growth.milestone("R", 0) else []
		var started := run.begin_battle()
		assert(started)
		run.battle_seed = str(seed * 1009 + reached * 13 + run.lives)
		var battle := Battle.new(run)
		for unit in battle.units:
			if unit.friendly:
				assert(unit.hp == unit.max_hp)
		while not battle.finished:
			battle.advance(1.0 / 60.0)
			if not healed:
				healed = battle.effects.any(func(event): return event.get("healed", false))
		if battle.victory:
			cleared = reached
		else:
			losses[reached] = losses.get(reached, 0) + 1
		var settled := run.complete_battle(battle.victory, battle.survivors(), battle.kills, battle.essence_kills, battle.attempt_id)
		assert(settled)
		if run.active:
			assert(run.army.all(func(entry): return entry.is_empty() or entry.hp_ratio == 1.0))
	return {"reached": reached, "cleared": cleared, "losses": losses, "healed": healed, "victory": run.result == "Victory"}

func _run() -> void:
	var failures := 0
	for kind in KINDS:
		var results := []
		for seed in SEEDS:
			var result := _campaign([kind], seed)
			results.append(Vector2i(result.reached, result.cleared))
			if result.reached > 3 or result.losses.get(result.reached, 0) != 3:
				failures += 1
		print(kind, " reached/cleared: ", results)
	var pairs := [["Knight", "Archer"], ["Tank", "Mage"], ["Assassin", "Healer"],
		["Mage", "Assassin"], ["Tank", "Healer"], ["Knight", "Mage"]]
	for pair in pairs:
		for seed in [38, 150]:
			var result := _campaign(pair, seed)
			print(pair, " seed ", seed, ": ", result)
			if result.reached < 4 or result.reached > 5:
				failures += 1
	var mixed := ["Tank", "Knight", "Archer", "Mage", "Healer"]
	for seed in SEEDS:
		var basic := _campaign(mixed, seed)
		var upgraded := _campaign(mixed, seed, true)
		print("Five heroes, seed ", seed, ": ", basic, " upgraded: ", upgraded)
		if basic.reached < 7 or basic.reached > 10 or not upgraded.victory or not upgraded.healed:
			failures += 1
	print("Phase 7.3.4A: 60 consecutive-wave campaigns, ", failures, " failures")
	quit(1 if failures else 0)
