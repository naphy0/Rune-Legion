extends "res://game/progression/run.gd"

const AdminSession := preload("res://game/admin/session.gd")
const DEFAULT_PATH := Profile.ACTIVE_RUN_PATH
const BALANCE := preload("res://game/data/phase_4_balance.json").data
const Awakening := preload("res://game/progression/awakening.gd")
const Growth := preload("res://game/progression/character_growth.gd")
const Cores := preload("res://game/progression/rune_cores.gd")
const Shop := preload("res://game/progression/relic_shop.gd")
const SAVE_VERSION := Profile.ACTIVE_RUN_VERSION
const Jester := preload("res://game/progression/jester.gd")
const Campaign := Profile.Campaign
const Store := Profile.Store

var chapter_id := ""
var modifier_id := ""
var wave_essence := 0
var battle_id := ""
var battle_seed := ""
var recovered_checkpoint := false
var saved_run := {}

var research_snapshot := {}
var campaign_profile: Profile
var cores := Cores.new()
var shop := Shop.new()
var last_harvest: Array[Dictionary] = []

var save_path := ""
var run_id := ""
var spins := 0
var nudged := false
var credited_lines := {}
var highest := 0
var milestone_decided_wave := 0
var defeated := 0
var bosses := 0
var earned := 0
var crystal_fraction := 0.0
var line_gold_carry := 0
var conversion_carry := 0 # Hundredths of an Absorb LV.
var bonuses := 0
var result := ""
var capacity := 0
var campaign_length := 0
var rewarded_stages := 0
var stage_misses := 0
var losing_streak := 0
var preparation_locked := false
var save_failed := false
var unreadable_checkpoint := false
var resumed_checkpoint := false
var pending: Dictionary = {}
var symbol_weights := PackedFloat32Array()

func _init(player: Profile, checkpoint := DEFAULT_PATH, auto_start := true) -> void:
	super(player)
	for symbol: String in CATALOG.classes:
		symbol_weights.append(float(BALANCE.symbol_weights[symbol]))
	save_path = checkpoint
	if progress_protected():
		save_failed = true
		return
	var abandoned := _has_abandonment_marker()
	if abandoned:
		_finish_abandonment()
	if not abandoned and load_run():
		resumed_checkpoint = true
		if not pending.is_empty():
			settle_pending()
		last_harvest = finish_absorption_session()
	else:
		unreadable_checkpoint = not abandoned and Store.exists(save_path)
		if auto_start and not abandoned and not unreadable_checkpoint:
			start(1, "Easy")
			save()
		else:
			active = false
			profile.campaign_active = false
			shop.reset(false)

func progress_protected() -> bool:
	if not save_path.is_empty():
		profile.active_run_path = save_path
	return profile.progress_protected()

func milestone_protected() -> bool:
	return Store.has_newer_schema(milestone_path(save_path), SAVE_VERSION)

func start(next_stage := 1, mode := "Easy") -> bool:
	if progress_protected() or not super.start(next_stage, mode):
		return false
	chapter_id = ""
	_reset_campaign()
	return true

func start_campaign(chapter: String, mode: String, tutorial_opening := false) -> bool:
	if progress_protected() or unreadable_checkpoint or profile.unreadable or not Campaign.available(profile.campaign_records, chapter, mode):
		return false
	var before := snapshot().duplicate(true)
	var was_active := active
	chapter_id = chapter
	stage = clampi(Campaign.CHAPTERS.find(chapter) + 1, 1, CONFIG.stages.size())
	difficulty = mode
	wave = 1
	grid = []
	army = []
	active = true
	_reset_campaign()
	if tutorial_opening and chapter == Campaign.CHAPTERS[0] and mode == "Easy":
		for slot in 2:
			var kind: String = ["Knight", "Archer"][slot]
			var id: int = pools[kind + ":N"][0]
			army[slot] = new_recruit(id)
			army[slot].deployment = [0.72 if slot == 0 else 0.24, 0.58]
	if save():
		return true
	_restore_snapshot(before)
	active = was_active
	profile.campaign_active = was_active
	return false

func _initialize_campaign_rng() -> void:
	rng.randomize()

func _new_campaign_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func _new_attempt_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func _reset_campaign() -> void:
	_initialize_campaign_rng()
	battle_id = ""
	battle_seed = ""
	wave_essence = 0
	preparation_locked = false
	profile.campaign_active = true
	_configure_research(_snapshot_research(true))
	run_id = _new_campaign_id()
	campaign_length = 0 if chapter_id.is_empty() else Campaign.stage_limit(chapter_id, difficulty)
	rewarded_stages = 0
	stage_misses = 0
	losing_streak = 0
	gold = economy_value("starting_gold")
	lives = economy_value("starting_lives")
	capacity = mini(11 if redesigned() else 12, economy_value("capacity"))
	army.resize(capacity)
	army.fill({})
	highest = 0
	milestone_decided_wave = 0
	defeated = 0
	bosses = 0
	earned = 0
	crystal_fraction = 0.0
	conversion_carry = 0
	line_gold_carry = 0
	bonuses = 0
	result = ""
	pending = {}
	cores.reset()
	cores.state.free_rerolls = int(bonus("core_free_rerolls"))
	cores.state.unlocked = int(Cores.DATA.starting_sockets) + int(bonus("core_socket"))
	shop.reset(true)
	shop.state.unlocked = mini(int(Shop.DATA.max_slots), int(Shop.DATA.starting_slots) + int(bonus("relic_slot")))
	shop.state.essence += int(bonus("starting_essence") + bonus("economic_master"))
	shop.refresh(wave, run_id)
	reset_reels()
	_select_modifier()

func _snapshot_research(include_new: bool) -> Dictionary:
	if include_new:
		return {"stage": profile.stage, "levels": {}, "core_unlocks": profile.admin_core_unlocks.duplicate(), "redesign": true, "core_expansion": true,
			"bonuses": _redesigned_bonuses()}
	return {"stage": profile.stage, "levels": profile.levels.duplicate(),
		"core_unlocks": profile.core_unlocks.duplicate(), "bonuses": {}}

func _redesigned_bonuses() -> Dictionary:
	var effects := Profile.Research.bonuses(profile.research_ledger)
	var unlocked: Array = effects.get("shop_unlock", [])
	for id: String in profile.admin_shop_unlocks:
		if id not in unlocked:
			unlocked.append(id)
	effects["shop_unlock"] = unlocked
	return effects

func redesigned() -> bool:
	return research_snapshot.get("redesign", false) == true

func _configure_research(snapshot_data: Dictionary) -> void:
	research_snapshot = snapshot_data
	var effects: Dictionary = snapshot_data.bonuses
	for legacy: String in Profile.Research.LEGACY_ABSORPTION_EFFECTS:
		if effects.has(legacy):
			var current: String = Profile.Research.LEGACY_ABSORPTION_EFFECTS[legacy]
			effects[current] = float(effects.get(current, 0)) + float(effects[legacy])
			effects.erase(legacy)
	campaign_profile = Profile.new("")
	campaign_profile.stage = int(snapshot_data.stage)
	campaign_profile.levels = snapshot_data.levels.duplicate()
	campaign_profile.core_unlocks = snapshot_data.core_unlocks.duplicate()
	campaign_profile.core_unlocks.append_array(snapshot_data.bonuses.get("core_unlock", []))
	cores.rules = Cores.DATA.duplicate()
	cores.rules.expansion = snapshot_data.get("core_expansion", false)
	cores.rules.rarity_weights = _tier_weights(Cores.DATA.rarity_weights, bonus("core_rarity"))
	cores.rules.milestones = Cores.DATA.milestones.duplicate()
	for threshold in snapshot_data.bonuses.get("core_milestone", []):
		if not cores.rules.milestones.any(func(value): return int(value) == int(threshold)):
			cores.rules.milestones.append(threshold)
	cores.rules.milestones.sort()
	cores.rules.offer_size = int(Cores.DATA.offer_size) + int(bonus("core_choices"))
	cores.base_nudges = 1 + int(bonus("nudges"))
	shop.rarity_weights = _tier_weights(Shop.DATA.rarity_weights, bonus("shop_rarity"))
	shop.price_discount = int(bonus("shop_discount_essence"))
	shop.allowed = Profile.Research.DATA.starting_shop + effects.get("shop_unlock", []) if redesigned() else []
	shop.rarity_weights.Rare *= 1.0 + bonus("shop_rare_weight")
	shop.rarity_weights.Legendary *= 1.0 + bonus("shop_legendary_weight")
	shop.first_purchase_discount = int(bonus("first_shop_discount"))
	shop.reroll_discount = int(bonus("shop_reroll_discount"))
	shop.refund_fraction = 0.50 + bonus("shop_refund")

func _tier_weights(base: Dictionary, higher: float) -> Dictionary:
	var weights := base.duplicate()
	for tier: String in weights:
		if tier != "Common":
			weights[tier] *= 1.0 + higher
	return weights

func stat_profile() -> Profile:
	return campaign_profile if campaign_profile != null else profile

func bonus(id: String) -> float:
	return float(research_snapshot.get("bonuses", {}).get(id, 0.0))

func rarity_unlocked(index: int) -> bool:
	return stat_profile().rarity_unlocked(index) or research_snapshot.get("bonuses", {}).get("rarity_discovery", {}).has(CONFIG.rarities[index])

func _rarity_weights() -> Array:
	var weights := stat_profile().odds()
	var bonuses: Dictionary = research_snapshot.get("bonuses", {})
	for index in range(1, weights.size()):
		var rarity: String = CONFIG.rarities[index]
		var base := maxf(float(weights[index]), float(bonuses.get("rarity_discovery", {}).get(rarity, 0)))
		var boosted := base + float(bonuses.get("rarity_points", {}).get(rarity, 0)) if rarity_unlocked(index) else 0.0
		weights[0] -= boosted - float(weights[index])
		weights[index] = boosted * (1.0 + bonus("rarity_relative"))
	return weights

func class_weights() -> PackedFloat32Array:
	var base := symbol_weights.duplicate()
	var affinities: Dictionary = research_snapshot.get("bonuses", {}).get("class_weight", {})
	for index in base.size():
		base[index] *= 1.0 + float(affinities.get(CATALOG.classes[index], 0.0))
	return cores.effective_classes(base, CATALOG.classes)

func reset_reels() -> void:
	spins = 0
	stage_misses = 0
	nudged = false
	grid = []
	credited_lines = {}
	cores.state.wild_classes = {}
	cores.clear_memory()

func economy_value(setting: String) -> int:
	var value := int(BALANCE[setting])
	if chapter_id == Campaign.ENDLESS:
		value = int(Campaign.DATA.endless_economy.get(setting, value))
	elif not chapter_id.is_empty():
		value = int(Campaign.DATA.starting_lives if setting == "starting_lives" else Campaign.DATA.economy.get(setting, value))
	if redesigned() and setting == "starting_lives":
		value = 3
	var modifiers: Dictionary = BALANCE.economy_research[setting]
	for id: String in modifiers:
		value += int(modifiers[id]) * stat_profile().level(id)
	value += floori(bonus(setting) + 0.00001)
	if setting == "starting_gold":
		value += int(bonus("economic_master"))
	return value

func spins_remaining() -> int:
	return maxi(0, economy_value("spins") - spins) + cores.allowance("spin")

func base_spin_cost() -> int:
	return _spin_cost_at(spins)

func _spin_cost_at(paid_spins: int) -> int:
	return maxi(1, roundi((economy_value("spin_cost") + paid_spins * economy_value("spin_step")) * (1.0 - bonus("spin_discount"))))

func _stage_gold_floor() -> int:
	var budget := 0
	for paid_spins in mini(economy_value("spins"), int(Campaign.DATA.economy.funded_spins)):
		budget += cores.adjusted_cost(_spin_cost_at(paid_spins))
	return budget


func free_spin() -> bool:
	return AdminSession.unlocked and AdminSession.free_spins

func spin_cost() -> int:
	return 0 if free_spin() else cores.paid_cost(base_spin_cost())

func nudges_remaining() -> int:
	return maxi(0, cores.base_nudges - int(cores.state.base_nudges_spent)) + cores.allowance("nudge")

func can_manage_cores() -> bool:
	return active and pending.is_empty() and not preparation_locked and battle_id.is_empty() and not milestone_pending()

func has_core_offer() -> bool:
	return not cores.state.offer.is_empty()

func core_reroll_cost() -> int:
	return 0 if cores.state.free_rerolls > 0 else 5 * (1 + int(cores.state.get("offer_rerolls", 0)))

func core_offer_rerolls_left() -> bool:
	return int(cores.state.get("offer_attempts", cores.state.get("offer_rerolls", 0))) < int(cores.rules.reroll_safety_limit)

func reroll_core_offer() -> bool:
	var cost := core_reroll_cost()
	if not core_offer_rerolls_left():
		return false
	if not can_manage_cores() or not has_core_offer() or cores.state.declining or not cores.state.incoming.is_empty() or shop.state.essence < cost:
		return false
	var previous_random := rng.state
	var offer := cores.roll_offer(stat_profile(), rng)
	if offer.is_empty():
		rng.state = previous_random
		return false
	var before := cores.state.duplicate(true)
	var previous_essence: int = shop.state.essence
	cores.state.offer = offer
	cores.state.offer_attempts = int(cores.state.get("offer_attempts", cores.state.get("offer_rerolls", 0))) + 1
	if cost == 0:
		cores.state.free_rerolls -= 1
	else:
		cores.state.offer_rerolls = int(cores.state.get("offer_rerolls", 0)) + 1
	shop.state.essence = previous_essence - cost
	if _save_core_change(before):
		return true
	shop.state.essence = previous_essence
	rng.state = previous_random
	return false

func choose_core(id: String) -> bool:
	if not can_manage_cores() or id not in cores.state.offer or not cores.eligible(id, stat_profile()):
		return false
	var before := cores.state.duplicate(true)
	cores.begin_action()
	var slot: int = cores.state.sockets.find("")
	if slot >= 0 and slot < cores.state.unlocked:
		cores.equip(slot, id)
		cores.close_offer("equipped")
	else:
		cores.clear_decision()
		cores.state.incoming = id
	return _save_core_change(before)

func choose_core_replacement(socket: int) -> bool:
	if not can_manage_cores() or cores.state.incoming not in cores.state.offer or socket < 0 or socket >= cores.state.unlocked:
		return false
	if cores.state.sockets[socket].is_empty():
		return false
	var before := cores.state.duplicate(true)
	cores.state.replace = socket
	return _save_core_change(before)

func confirm_core_replacement() -> bool:
	var id: String = cores.state.incoming
	var slot := int(cores.state.replace)
	if not can_manage_cores() or id not in cores.state.offer or not cores.eligible(id, stat_profile()) or slot < 0 or slot >= cores.state.unlocked:
		return false
	var before := cores.state.duplicate(true)
	cores.begin_action()
	cores.equip(slot, id)
	cores.close_offer("replaced")
	return _save_core_change(before)

func cancel_core_decision() -> bool:
	if not can_manage_cores() or not has_core_offer():
		return false
	var before := cores.state.duplicate(true)
	cores.clear_decision()
	return _save_core_change(before)

func request_core_decline() -> bool:
	if not can_manage_cores() or not has_core_offer():
		return false
	var before := cores.state.duplicate(true)
	cores.clear_decision()
	cores.state.declining = true
	return _save_core_change(before)

func confirm_core_decline() -> bool:
	if not can_manage_cores() or not has_core_offer() or not cores.state.declining:
		return false
	var before := cores.state.duplicate(true)
	cores.close_offer("declined")
	return _save_core_change(before)

func select_magnet(symbol: String) -> bool:
	if not can_manage_cores() or has_core_offer() or cores.effects("class_weight").is_empty() or symbol not in CATALOG.classes:
		return false
	var before := cores.state.duplicate(true)
	cores.state.magnet = symbol
	return _save_core_change(before)

func select_ban(symbol: String) -> bool:
	if not can_manage_cores() or has_core_offer() or not cores.equipped("ban") or symbol not in CATALOG.classes:
		return false
	var before := cores.state.duplicate(true)
	cores.state.ban = symbol
	return _save_core_change(before)

func lock_memory(cell: int) -> bool:
	if not can_manage_cores() or has_core_offer() or not cores.equipped("memory") or not cores.available("memory"):
		return false
	if cell < 0 or cell >= grid.size() or grid[cell] not in CATALOG.classes:
		return false
	var before := cores.state.duplicate(true)
	cores.state.memory_cell = cell
	cores.state.memory_symbol = grid[cell]
	return _save_core_change(before)

func restore_core_activation(id: String) -> bool:
	if not can_manage_cores() or has_core_offer() or not cores.can_restore(id):
		return false
	var before := cores.state.duplicate(true)
	cores.begin_action()
	cores.restore_activation(id)
	return _save_core_change(before)

func _save_core_change(before: Dictionary) -> bool:
	if save():
		return true
	cores.state = before
	cores.begin_action()
	return false

func can_spin() -> bool:
	return can_manage_cores() and not has_core_offer() and overflow() == 0 and (free_spin() or (gold >= spin_cost() and spins_remaining() > 0))

func army_count() -> int:
	return army.size() - army.count({})

func occupied_slots() -> int:
	var total := 0
	for entry in army:
		if not entry.is_empty():
			total += int(CATALOG.heroes[entry.id].get("slots", 1))
	return total

func combat_slots() -> Array[int]:
	var slots: Array[int] = []
	var jester_deployed := false
	for slot in army.size():
		var entry := army[slot]
		if entry.is_empty():
			continue
		if CATALOG.heroes[entry.id]["class"] == Jester.CLASS:
			if jester_deployed:
				continue
			jester_deployed = true
		slots.append(slot)
	return slots

func has_jester_reserves() -> bool:
	return combat_slots().size() < army_count()

func overflow() -> int:
	return maxi(0, occupied_slots() - capacity)

func symbol_probability(index: int) -> float:
	var weights := class_weights()
	var total := 0.0
	for weight in weights:
		total += weight
	return float(weights[index]) / total

func roll_grid() -> Array:
	return roll_symbols(rng)

func roll_symbols(random: RandomNumberGenerator) -> Array:
	var symbols := []
	var weights := class_weights()
	for cell in 9:
		symbols.append(CATALOG.classes[random.rand_weighted(weights)])
	return symbols

func rarity_probabilities() -> Array:
	return cores.effective_rarities(_rarity_weights())

static func valid_grid(symbols: Array) -> bool:
	return symbols.size() == 9 and not symbols.any(func(symbol): return not symbol in CATALOG.classes)

func spin(symbols: Array, preferred := -1) -> Dictionary:
	return _spin_transaction(symbols, preferred) if valid_grid(symbols) else {}

func spin_random() -> Dictionary:
	return _spin_transaction([], -1)

func _spin_transaction(symbols: Array, preferred: int) -> Dictionary:
	if not can_spin():
		return {}
	var before := snapshot().duplicate(true)
	var random_state := rng.state
	cores.begin_action()
	var price := spin_cost()
	var base_price := base_spin_cost()
	gold -= price
	var paid := not free_spin()
	var context := {"cost": price, "base_cost": base_price, "memory_cell": -1, "memory_symbol": "",
		"guaranteed": "", "pick_class": func(): return _pick_symbol()}
	if paid:
		if spins >= economy_value("spins"):
			cores.state.spent.spin += 1
		spins += 1
		cores.state.paid += 1
		cores.state.wave_paid += 1
		cores.dispatch(Cores.Event.BEFORE_PAID_SPIN, context)
		cores.state.leaf = false
		cores.state.rewind = false
	cores.state.jackpot_paid = false
	grid = roll_grid() if symbols.is_empty() else symbols.duplicate()
	_apply_memory(grid, context)
	if paid:
		cores.consume_blood(context)
	cores.dispatch(Cores.Event.AFTER_INITIAL_SYMBOLS_GENERATED, context)
	var protected := [context.memory_cell]
	for cell: String in cores.state.bound:
		var index := int(cell)
		if index not in protected and cores.equipped("binding_nail"):
			grid[index] = cores.state.bound[cell]
			protected.append(index)
	cores.state.bound.clear()
	if not context.guaranteed.is_empty():
		var choices := LINES.filter(func(line):
			return line.all(func(cell): return cell not in protected or grid[cell] == context.guaranteed))
		var guaranteed: Array = choices[rng.randi_range(0, choices.size() - 1)]
		for cell: int in guaranteed:
			grid[cell] = context.guaranteed
		protected.append_array(guaranteed)
	var free := _unprotected(protected)
	if paid:
		cores.place_jokers(grid, free.duplicate(), rng)
		_prepare_core_marks(free)
	cores.dispatch(Cores.Event.INITIAL_BOARD_TRANSFORMED, {"board": grid, "free": free, "random": rng})

	grid = _settlement_grid(grid)
	var frames := []
	var wins := board_lines(grid)
	var initial := grid.duplicate()
	if wins.is_empty():
		var failure := {"lines": wins, "remaining": int(cores.rules.reroll_safety_limit),
			"repair": func(parameters: Dictionary): return _repair_board(grid, _unprotected(protected), parameters),
			"apply_board": func(id: String, board: Array, action: Dictionary):
				grid = board
				action.lines = board_lines(grid)
				frames.append({"kind": "reroll", "board": grid.duplicate(), "lines": action.lines,
					"id": id, "message": "Board adjusted"}),
			"reroll": func(id: String, attempt: int, action: Dictionary):
				grid = roll_grid()
				for cell: int in protected:
					if cell >= 0:
						grid[cell] = initial[cell]
				action.lines = board_lines(grid)
				frames.append({"kind": "reroll", "board": grid.duplicate(), "lines": action.lines,
					"id": id, "message": "Free reroll %d" % attempt})
				cores.notices.append({"id": id, "message": "Free reroll %d." % attempt})
		}
		cores.dispatch(Cores.Event.FAILED_SPIN, failure)
		wins = failure.lines
	if paid and wins.is_empty() and chapter_id in Campaign.CHAPTERS and _summon_protection():
		var eligible := LINES.filter(func(line):
			return line.all(func(cell): return cell not in protected))
		var symbol := ""
		if eligible.is_empty():
			symbol = grid[protected[1]]
			eligible = LINES.filter(func(line):
				return line.all(func(cell): return cell not in protected or grid[cell] == symbol))
		var line: Array = eligible[rng.randi_range(0, eligible.size() - 1)]
		if symbol.is_empty():
			symbol = _pick_symbol()
		for cell: int in line:
			grid[cell] = symbol
		wins = board_lines(grid)
		frames.append({"kind": "protection", "board": grid.duplicate()})

	var summons: Array[Dictionary] = []
	var bonus_essence := 0
	var winning_line_count := 0
	var refills := 0
	var paid_classes := {}
	while true:
		credited_lines = {}
		cores.state.jackpot_paid = false
		cores.state.wild_classes = {}
		var board_result := {"kind": "resolve", "board": grid.duplicate(), "lines": wins,
			"refills": refills, "summons": [], "notices": []}
		var first_notice := cores.notices.size()
		board_result.summons = _resolve_lines(wins, preferred, null, paid_classes)
		if wins.size() == 8:
			cores.state.jackpot_paid = true
		winning_line_count += wins.size()
		summons.append_array(board_result.summons)
		if paid and not wins.is_empty() and cores.equipped("mystic_torch") and cores.available("mystic_torch"):
			cores.activate("mystic_torch", "Rerolled nonwinning cells.")
			var occupied := protected.duplicate()
			for line: Array in wins:
				occupied.append_array(line)
			for cell: int in _unprotected(occupied):
				grid[cell] = _pick_symbol()
			var adjusted := board_lines(grid)
			var fresh := adjusted.filter(func(line): return line not in wins)
			if not fresh.is_empty():
				var full := adjusted.size() == 8
				var recruits := _resolve_lines(fresh, preferred, adjusted, paid_classes, full, true)
				cores.state.jackpot_paid = full
				winning_line_count += fresh.size()
				summons.append_array(recruits)
				board_result.summons.append_array(recruits)
			wins = adjusted
			board_result.board = grid.duplicate()
			board_result.lines = wins
		board_result.bonus_essence = _award_line_essence(wins.size())
		bonus_essence += int(board_result.bonus_essence)
		var evaluation := {"paid": paid, "lines": wins, "refills": refills, "cascade": false}
		cores.dispatch(Cores.Event.MATCHING_LINES_EVALUATED, evaluation)
		var cascading: bool = evaluation.cascade and refills < int(cores.rules.cascade_safety_limit)
		if cascading:
			refills += 1
			cores.dispatch(Cores.Event.CASCADE_STARTED, {"refill": refills, "lines": wins})
		board_result.notices = cores.notices.slice(first_notice)
		frames.append(board_result)
		if not cascading:
			break
		var refill := cascade_refill(grid, wins)
		cores.state.destiny = -1
		grid = refill.board
		wins = board_lines(grid)
		refill.merge({"kind": "fall", "refills": refills, "lines": wins})
		frames.append(refill)
		cores.dispatch(Cores.Event.CASCADE_COMPLETED, refill)
	if paid:
		_update_failed_spin_cores(summons.is_empty())
		if summons.is_empty():
			stage_misses += 1
			losing_streak += 1
		else:
			losing_streak = 0
		var settlement := {"summons": summons, "refills": refills, "cost": price, "refund": 0, "random": rng}
		cores.dispatch(Cores.Event.SPIN_TRANSACTION_COMPLETED, settlement)
		gold += int(settlement.refund)
		cores.create_offer(stat_profile(), rng)
	if not save():
		_restore_snapshot(before)
		rng.state = random_state
		return {}
	return {"lines": wins, "recruited": summons.size(), "summons": summons, "initial": initial,
		"frames": frames, "refills": refills, "memory_cell": context.memory_cell, "notices": cores.notices.duplicate(true),
		"winning_line_count": winning_line_count, "bonus_essence": bonus_essence}

func _prepare_core_marks(free: Array) -> void:
	cores.state.candle = rng.randi_range(0, 2) if cores.equipped("joker_candle") else -1
	cores.state.destiny = -1
	if free.is_empty():
		return
	if cores.equipped("fortune_clover") and cores.available("fortune_clover") and cores.state.clover < 0:
		cores.state.clover = free[rng.randi_range(0, free.size() - 1)]
	if cores.equipped("golden_destiny") and int(cores.state.paid) % 5 == 0:
		cores.state.destiny = free[rng.randi_range(0, free.size() - 1)]

func _update_failed_spin_cores(failed: bool) -> void:
	cores.state.foresight = failed and cores.equipped("foresight_lens")
	cores.state.rewind = failed and cores.equipped("rewind_clock")
	if cores.equipped("golden_chalice"):
		cores.state.chalice = mini(300, int(cores.state.chalice) + 100) if not failed else 0
	if not failed or not cores.equipped("binding_nail") or not cores.available("binding_nail"):
		return
	var seen := {}
	for index in grid.size():
		var symbol: String = grid[index]
		if symbol == Cores.WILD:
			continue
		if seen.has(symbol):
			cores.state.bound = {str(seen[symbol]): symbol, str(index): symbol}
			cores.activate("binding_nail", "Held two %s symbols for the next paid spin." % symbol)
			return
		seen[symbol] = index

func incoming_nudge(reel: int, reverse := false) -> String:
	if grid.size() != 9 or reel not in range(3):
		return ""
	if cores.equipped("joker_candle") and int(cores.state.candle) == reel:
		return Cores.WILD
	if not cores.rules.get("expansion", false) or cores.equipped("cycle_rune"):
		return grid[reel + (0 if reverse else 6)]
	var preview := RandomNumberGenerator.new()
	preview.state = rng.state
	return CATALOG.classes[preview.rand_weighted(class_weights())]

func mercenary_choices() -> Array:
	if not cores.equipped("mercenary_contract") or cores.state.contracts >= 2:
		return []
	var options := CATALOG.classes.duplicate()
	var preview := RandomNumberGenerator.new()
	preview.seed = hash("%s:mercenary:%d" % [run_id, int(cores.state.contracts)])
	var choices := []
	for index in 3:
		choices.append(options.pop_at(preview.randi_range(0, options.size() - 1)))
	return choices

func hire_mercenary(symbol: String) -> bool:
	if not can_manage_cores() or has_core_offer() or overflow() > 0 or gold < 200 or symbol not in mercenary_choices():
		return false
	var before := snapshot().duplicate(true)
	var pool: Array = pools["%s:N" % symbol].filter(
		func(id: int): return stat_profile().faction_unlocked(CATALOG.heroes[id].faction))
	if pool.is_empty():
		return false
	var entry := new_recruit(pool[rng.randi_range(0, pool.size() - 1)])
	var slot := army.find({})
	if slot < 0:
		slot = army.size()
		army.append(entry)
	else:
		army[slot] = entry
	_place_new_recruit(entry, slot)
	gold -= 200
	cores.state.contracts += 1
	if save():
		return true
	_restore_snapshot(before)
	return false

func rotate_core_section(section: int) -> Dictionary:
	if not can_manage_cores() or has_core_offer() or grid.size() != 9 or section not in [0, 1, 3, 4]:
		return {}
	if not cores.equipped("tricksters_cube") or not cores.available("tricksters_cube"):
		return {}
	var before := snapshot().duplicate(true)
	var previous_board := grid.duplicate()
	var previous := board_lines(previous_board)
	var cells := [section, section + 1, section + 4, section + 3]
	if int(cores.state.memory_cell) in cells:
		return {}
	var tail: String = grid[cells.back()]
	for index in range(3, 0, -1):
		grid[cells[index]] = grid[cells[index - 1]]
	grid[section] = tail
	cores.begin_action()
	cores.activate("tricksters_cube", "Rotated four symbols.")
	var wins := board_lines(grid)
	var fresh := wins.filter(func(line):
		return line not in previous or (natural_class(grid, line) == Cores.WILD and natural_class(previous_board, line) != Cores.WILD))
	var jackpot: bool = wins.size() == 8 and not cores.state.jackpot_paid
	var eligible := wins if jackpot else fresh
	var recruits := _resolve_lines(eligible, -1, wins, {}, jackpot, not jackpot)
	var essence := _award_line_essence(eligible.size())
	cores.state.jackpot_paid = cores.state.jackpot_paid or jackpot
	if save():
		return {"lines": eligible, "winning_line_count": eligible.size(), "bonus_essence": essence,
			"recruited": recruits.size(), "summons": recruits, "notices": cores.notices.duplicate(true)}
	_restore_snapshot(before)
	return {}

static func natural_class(symbols: Array, line: Array) -> String:
	var matched := ""
	for cell: int in line:
		var symbol: String = symbols[cell]
		if symbol == Cores.WILD:
			continue
		if not matched.is_empty() and matched != symbol:
			return ""
		matched = symbol
	return Cores.WILD if matched.is_empty() else matched

func _settlement_grid(board: Array) -> Array:
	return board

func _summon_protection() -> bool:
	var policy: Dictionary = Campaign.DATA.summon_protection
	if losing_streak + 1 >= int(policy.streak_limit):
		return true
	var chance := float(policy.chance.get(str(wave), 0.0))
	return stage_misses + 1 >= int(policy.stage_misses) and chance > 0.0 and rng.randf() < chance

static func board_lines(symbols: Array) -> Array:
	if Cores.WILD not in symbols:
		return winning_lines(symbols)
	var wins := []
	if symbols.size() == 9:
		for line: Array in LINES:
			if not natural_class(symbols, line).is_empty():
				wins.append(line)
	return wins

func _pick_symbol() -> String:
	return CATALOG.classes[rng.rand_weighted(class_weights())]

func _apply_memory(board: Array, context: Dictionary) -> void:
	if int(context.memory_cell) >= 0:
		board[context.memory_cell] = context.memory_symbol

func _unprotected(protected: Array) -> Array:
	return range(9).filter(func(cell): return cell not in protected)

func _repair_board(board: Array, free: Array, parameters: Dictionary) -> Array:
	var copy := board.duplicate()
	if parameters.has("cells"):
		var count := int(parameters.cells)
		if free.size() < count:
			return []
		for index in count:
			var cell: int = free.pop_at(rng.randi_range(0, free.size() - 1))
			copy[cell] = _pick_symbol()
		return copy
	for cell: int in free:
		for neighbor: int in [cell - 3, cell + 3, cell - 1, cell + 1]:
			if neighbor < 0 or neighbor >= 9 or (absi(neighbor - cell) == 1 and floori(neighbor / 3.0) != floori(cell / 3.0)):
				continue
			if board[neighbor] == Cores.WILD or board[neighbor] == board[cell]:
				continue
			copy[cell] = board[neighbor]
			if not board_lines(copy).is_empty():
				return copy
			copy[cell] = board[cell]
	return []

func cascade_refill(symbols: Array, wins: Array) -> Dictionary:
	var removed := {}
	for line: Array in wins:
		for cell: int in line:
			removed[cell] = true
	var board := symbols.duplicate()
	var origins := []
	origins.resize(9)
	var weights := class_weights()
	for column in 3:
		var target := 2
		for row in range(2, -1, -1):
			var source := row * 3 + column
			if not removed.has(source):
				var destination := target * 3 + column
				board[destination] = symbols[source]
				origins[destination] = row
				target -= 1
		var above := -1
		for row in range(target, -1, -1):
			var cell := row * 3 + column
			board[cell] = CATALOG.classes[rng.rand_weighted(weights)]
			origins[cell] = above
			above -= 1
	return {"board": board, "origins": origins, "removed": removed.keys()}

func can_call_starter() -> bool:
	return can_manage_cores() and not has_core_offer() and army_count() == 0 and not can_spin()

func call_starter() -> bool:
	if not can_call_starter():
		return false
	var pool: Array = pools["Knight:N"]
	for id: int in pool:
		if stat_profile().faction_unlocked(CATALOG.heroes[id].faction):
			army[0] = new_recruit(id)
			_place_new_recruit(army[0], 0)
			if save():
				return true
			army[0] = {}
			return false
	return false

static func new_recruit(id: int) -> Dictionary:
	return {
		"id": id, "uid": Crypto.new().generate_random_bytes(16).hex_encode(),
		"absorb_lv": 1, "locked": false, "hp_ratio": 1.0, "stars": 0,
		"imprints": [], "imprint_ranks": {}, "promotions": []
	}

func nudge(reel: int, reverse := false) -> Dictionary:
	if not can_manage_cores() or has_core_offer() or nudges_remaining() == 0 or grid.size() != 9 or reel < 0 or reel > 2:
		return {}
	if reverse and not cores.equipped("reverse"):
		return {}
	var before := snapshot().duplicate(true)
	var random_state := rng.state
	cores.begin_action()
	var spent_base: bool = int(cores.state.base_nudges_spent) < cores.base_nudges
	if spent_base:
		cores.state.base_nudges_spent += 1
	else:
		cores.state.spent.nudge += 1
	nudged = true
	var column := [grid[reel], grid[reel + 3], grid[reel + 6]]
	var incoming := incoming_nudge(reel, reverse)
	if cores.equipped("joker_candle") and int(cores.state.candle) == reel:
		cores.state.candle = -1
	elif cores.rules.get("expansion", false) and not cores.equipped("cycle_rune"):
		incoming = _pick_symbol()
	for row in 3:
		var entering := row == (2 if reverse else 0)
		grid[reel + row * 3] = incoming if entering else column[(row + (1 if reverse else 2)) % 3]
	cores.state.foresight = false
	var wins := board_lines(grid)
	var jackpot: bool = wins.size() == 8 and not cores.state.jackpot_paid
	var eligible := wins if jackpot else wins.filter(func(line: Array): return line.any(func(cell: int): return cell % 3 == reel))
	cores.state.jackpot_paid = cores.state.jackpot_paid or jackpot
	cores.dispatch(Cores.Event.MATCHING_LINES_EVALUATED, {"paid": false, "lines": eligible})
	var summons := _resolve_lines(eligible, -1, wins, {}, jackpot)
	var bonus_essence := _award_line_essence(8 if jackpot else mini(7, eligible.size()))
	var context := {"reel": reel, "reverse": reverse, "success": not summons.is_empty(), "refunded": false, "random": rng}
	cores.dispatch(Cores.Event.NUDGE_PERFORMED, context)
	if context.refunded:
		if spent_base:
			cores.state.base_nudges_spent -= 1
		else:
			cores.state.spent.nudge -= 1
	if not save():
		_restore_snapshot(before)
		rng.state = random_state
		return {}
	return {"lines": eligible, "winning_line_count": eligible.size(), "bonus_essence": bonus_essence,
		"recruited": summons.size(), "summons": summons, "notices": cores.notices.duplicate(true)}

func _award_line_essence(line_count: int) -> int:
	var amount := 4 if line_count == LINES.size() else (2 if line_count >= 5 else 0)
	shop.state.essence += amount
	return amount

# Nudges earn each intersecting line anew. Board-wide Core effects still see all matches.
func _resolve_lines(wins: Array, preferred := -1, nudge_board: Variant = null, paid_classes: Dictionary = {}, forced_jackpot := false, deduplicate := false) -> Array[Dictionary]:
	var summons: Array[Dictionary] = []
	var base := _rarity_weights()
	var distribution := cores.effective_rarities(base)
	var matched: Array = wins if nudge_board == null else nudge_board
	var board := {"lines": matched.map(func(line: Array): return LINES.find(line)),
		"fresh": [], "classes": {}, "bonus": [], "gold": 0}
	var jackpot := forced_jackpot or (nudge_board == null and wins.size() == LINES.size())
	var guarantee_line: Array = []
	if jackpot:
		for index in range(wins.size() - 1, -1, -1):
			var candidate: Array = wins[index]
			var kind := natural_class(grid, candidate)
			if kind != Cores.WILD and not ((nudge_board == null or deduplicate) and credited_lines.has("%d:%s" % [LINES.find(candidate), kind])):
				guarantee_line = candidate
				break
	for line: Array in wins:
		var line_index := LINES.find(line)
		var symbol := natural_class(grid, line)
		if symbol == Cores.WILD:
			symbol = Jester.CLASS
		var key := "%d:%s" % [line_index, symbol]
		if (nudge_board == null or deduplicate or symbol == Jester.CLASS) and credited_lines.has(key):
			continue
		credited_lines[key] = true
		board.fresh.append(line_index)
		if symbol == Jester.CLASS:
			var context := {"class": symbol, "line": line, "line_index": line_index, "gold": 0, "special": true}
			cores.dispatch(Cores.Event.SUCCESSFUL_MATCHING_LINE, context)
			gold += _payline_gold(int(context.gold))
			summons.append(_place_summon(new_recruit(pools["Jester:Special"][0]), preferred, {
				"class": symbol, "role": symbol, "rarity": Jester.RARITY, "original_rarity": Jester.RARITY,
				"basis_points": 10000, "extra": false, "guaranteed_ur": false}))
			continue
		board.classes[symbol] = int(board.classes.get(symbol, 0)) + 1
		var joker_assisted := line.any(func(cell): return grid[cell] == Cores.WILD) and line.any(func(cell): return grid[cell] != Cores.WILD)
		var context := {"class": symbol, "line": line, "line_index": line_index, "gold": 0, "count": 1, "random": rng}
		cores.dispatch(Cores.Event.SUCCESSFUL_MATCHING_LINE, context)
		gold += _payline_gold(int(context.gold))
		var golden: bool = cores.equipped("golden_destiny") and int(cores.state.destiny) in line
		if golden:
			cores.state.destiny = -1
			cores.activate("golden_destiny", "Golden mark resolved.")
		var better: bool = joker_assisted and cores.equipped("jokers_blessing") and cores.available("jokers_blessing") and line != guarantee_line
		if better:
			cores.activate("jokers_blessing", "Kept the better rarity roll.")
		for index in int(context.count):
			var guaranteed_ur: bool = line == guarantee_line and index == 0
			summons.append(_summon(symbol, base, distribution, preferred, index > 0, true, guaranteed_ur, golden and index == 0, better and index == 0))
		if joker_assisted and cores.equipped("wild"):
			board.bonus.append(symbol)
			cores.notices.append({"id": "wild", "message": "Joker-assisted line summoned another %s." % symbol})
		if cores.equipped("fortune_clover") and cores.available("fortune_clover") and int(cores.state.clover) in line:
			board.bonus.append_array([symbol, symbol])
			cores.activate("fortune_clover", "Marked line summoned two more heroes.")
		if nudge_board == null or deduplicate:
			if cores.equipped("echo_lantern") and paid_classes.has(symbol) and not paid_classes.get("echo_used", false):
				board.bonus.append(symbol)
				paid_classes.echo_used = true
			paid_classes[symbol] = true
	if jackpot and guarantee_line.is_empty() and (forced_jackpot or not board.fresh.is_empty()):
		summons.append(_summon(_pick_symbol(), base, distribution, preferred, false, true, true))
	cores.dispatch(Cores.Event.BOARD_RESOLVED, board)
	gold += _payline_gold(int(board.gold))
	for symbol: String in board.bonus:
		summons.append(_summon(symbol, base, distribution, preferred, true, true))
	return summons

func _payline_gold(amount: int) -> int:
	var scaled := amount * roundi(bonus("payline_gold_rate") * 100.0) + line_gold_carry
	line_gold_carry = scaled % 100
	@warning_ignore("integer_division")
	return amount + scaled / 100

func _summon(symbol: String, base: Array, distribution: Array, preferred: int, extra: bool, from_reels: bool, guaranteed_ur := false, golden := false, better := false) -> Dictionary:
	var rarity := rarity_for_roll(base, rng.randi_range(1, 10000)) if not redesigned() and cores.effects("rarity_weight").is_empty() and bonus("rarity_relative") == 0.0 else (
		CONFIG.rarities[rng.rand_weighted(PackedFloat32Array(distribution))] as String)
	if better:
		var second := rng.rand_weighted(PackedFloat32Array(distribution))
		if second > CONFIG.rarities.find(rarity):
			rarity = CONFIG.rarities[second]
	if guaranteed_ur:
		rarity = "UR"
	var index: int = CONFIG.rarities.find(rarity)
	var context := {"class": symbol, "rarity": index, "next_rarity": -1, "random": rng}
	if from_reels and not guaranteed_ur and (golden or cores.equipped("ascension")):
		for next in range(index + 1, CONFIG.rarities.size()):
			if rarity_unlocked(next):
				context.next_rarity = next
				break
		if golden and context.next_rarity >= 0:
			context.rarity = context.next_rarity
		else:
			cores.dispatch(Cores.Event.CHARACTER_RARITY_ROLLED, context)
	var final_rarity: String = CONFIG.rarities[context.rarity]
	var pool: Array = pools["%s:%s" % [symbol, final_rarity]].filter(
		func(id: int): return stat_profile().faction_unlocked(CATALOG.heroes[id].faction))
	var entry := new_recruit(pool[rng.randi_range(0, pool.size() - 1)])
	var unlocked_imprints: Array = Profile.Research.DATA.starting_imprints + research_snapshot.bonuses.get("imprint_unlock", []) if redesigned() else []
	var imprint := Growth.roll_imprint(final_rarity, rng, bonus("imprint_chance"), unlocked_imprints)
	if not imprint.is_empty():
		entry.imprints.append(imprint)
		entry.imprint_ranks[imprint] = 1
	return _place_summon(entry, preferred, {"class": symbol, "role": CATALOG.heroes[entry.id].role, "rarity": final_rarity,
		"original_rarity": rarity, "basis_points": 10000 if guaranteed_ur else roundi(float(distribution[index]) * 10000),
		"extra": extra, "guaranteed_ur": guaranteed_ur})

func _place_summon(entry: Dictionary, preferred: int, summon: Dictionary) -> Dictionary:
	var slot := preferred if _valid_slot(preferred) and army[preferred].is_empty() else army.find({})
	if slot < 0:
		slot = army.size()
		army.append(entry)
	else:
		army[slot] = entry
	_place_new_recruit(entry, slot)
	cores.dispatch(Cores.Event.CHARACTER_SUMMONED, {"summon": summon, "slot": slot})
	return summon

func _claim_harvest() -> Array[Dictionary]:
	var summons: Array[Dictionary] = []
	if int(cores.state.soul_pending) == 0:
		return summons
	var base := _rarity_weights()
	var distribution := cores.effective_rarities(base)
	for index in int(cores.state.soul_pending):
		var symbol := _pick_symbol()
		summons.append(_summon(symbol, base, distribution, -1, true, false))
		cores.activate("soul", "Free %s recruited." % symbol)
	cores.state.soul_pending = 0
	return summons

func finish_absorption_session() -> Array[Dictionary]:
	if int(cores.state.soul_pending) == 0 or not can_manage_cores():
		return []
	var before := snapshot().duplicate(true)
	var random_state := rng.state
	cores.begin_action()
	var summons := _claim_harvest()
	if save():
		return summons
	_restore_snapshot(before)
	rng.state = random_state
	return []

const DEPLOYMENT := Rect2(60, 105, 400, 491)
const FIXED_STRUCTURES := {
	"wooden_watchtower": Vector2(145, 86),
	"healing_fountain": Vector2(380, 360),
	"command_banner": Vector2(555, 125),
	# The Dummy's widest hit frame extends 54 px left and 50 px right
	# of its projected ground anchor. Leave room between the Totem's
	# right edge (608) and the Barricade's canvas left edge (741).
	"reinforced_barricade": Vector2(850, 535),
	"decoy_dummy": Vector2(675, 385),
	"arcane_circle": Vector2(390, 543),
	"guardian_totem": Vector2(562, 541),
	"guardian_golem": Vector2(905, 205),
	"astral_rift": Vector2(1014, 140),
}

func watchtower_slot() -> int:
	if shop.slot_of("wooden_watchtower") < 0:
		return -1
	return army.find_custom(func(entry):
		return entry.get("watchtower", false) == true and CATALOG.heroes[entry.id]["class"] == "Archer")

func mount_watchtower(key: String) -> bool:
	var slot := slot_for(key)
	var occupant := watchtower_slot()
	if not can_manage_cores() or has_core_offer() or shop.slot_of("wooden_watchtower") < 0 or slot < 0:
		return false
	if CATALOG.heroes[army[slot].id]["class"] != "Archer" or (occupant >= 0 and occupant != slot):
		return false
	return _save_hero_deployment(army[slot], true)

func _save_hero_deployment(entry: Dictionary, tower: bool, normalized := Vector2.ZERO) -> bool:
	var before := entry.duplicate(true)
	if tower:
		entry.watchtower = true
	else:
		entry.erase("watchtower")
		entry.deployment = [normalized.x, normalized.y]
	if save():
		return true
	entry.clear()
	entry.merge(before)
	return false

const LEGACY_DEPLOYMENT_HEIGHT := 475.0

static func default_deployment(slot: int) -> Vector2:
	var column := slot % 5
	@warning_ignore("integer_division")
	var row := (slot / 5) % 6
	const ROWS := [0.66, 0.25, 0.87, 0.46, 0.08, 0.98]
	return DEPLOYMENT.position + Vector2(0.14 + 0.18 * column, ROWS[row]) * DEPLOYMENT.size

func _place_new_recruit(entry: Dictionary, slot: int) -> void:
	var occupied: Array[Vector2] = []
	for other in army.size():
		if other != slot and not army[other].is_empty() and valid_deployment(army[other].get("deployment")):
			occupied.append(deployment_position(other))
	var position := default_deployment(slot)
	var best_clearance := -1.0
	for column in [0.08, 0.25, 0.42, 0.59, 0.76, 0.93]:
		for row in [0.50, 0.34, 0.66, 0.18, 0.82, 0.02, 0.98]:
			var candidate := DEPLOYMENT.position + Vector2(column, row) * DEPLOYMENT.size
			var clearance := INF
			for other: Vector2 in occupied:
				clearance = minf(clearance, candidate.distance_squared_to(other))
			if clearance > best_clearance:
				position = candidate
				best_clearance = clearance
			if clearance >= 64.0 * 64.0:
				break
		if best_clearance >= 64.0 * 64.0:
			break
	var normalized := (position - DEPLOYMENT.position) / DEPLOYMENT.size
	entry.deployment = [normalized.x, normalized.y]

static func valid_deployment(value: Variant) -> bool:
	if not value is Array or value.size() != 2:
		return false
	for coordinate in value:
		if not (coordinate is float or coordinate is int) or not is_finite(coordinate) or coordinate < 0 or coordinate > 1:
			return false
	return true

func deployment_position(slot: int) -> Vector2:
	var entry: Dictionary = army[slot] if _valid_slot(slot) else {}
	var position: Variant = entry.get("deployment")
	if valid_deployment(position):
		return DEPLOYMENT.position + Vector2(position[0], position[1]) * DEPLOYMENT.size
	return default_deployment(slot)

func deploy(key: String, point: Vector2) -> bool:
	var slot := slot_for(key)
	if not can_manage_cores() or has_core_offer() or slot < 0:
		return false
	if not point.is_finite() or point != point.clamp(DEPLOYMENT.position, DEPLOYMENT.end):
		return false
	var normalized := (point - DEPLOYMENT.position) / DEPLOYMENT.size
	return _save_hero_deployment(army[slot], false, normalized)

func arrange(source: int, target: int) -> void:
	if not can_manage_cores() or has_core_offer() or source == target or not _valid_slot(source) or not _valid_slot(target) or army[source].is_empty():
		return
	var before := army.duplicate(true)
	var entry := army[source]
	army[source] = army[target]
	army[target] = entry
	_trim_empty_slots()
	if not save():
		army.assign(before)

func _trim_empty_slots() -> void:
	while army.size() > capacity and army.back().is_empty():
		army.pop_back()

func unit_key(slot: int) -> String:
	return army[slot].get("uid", "") if _valid_slot(slot) else ""

func slot_for(key: String) -> int:
	if key.is_empty():
		return -1
	return army.find_custom(func(entry): return entry.get("uid", "") == key)

func native_imprint(entry: Dictionary) -> String:
	var hero: Dictionary = CATALOG.heroes[entry.id]
	return Growth.DATA.native_imprints[hero["class"]][hero.rarity]

func promotion_threshold(slot: int) -> int:
	var entry := army[slot]
	return Growth.milestone(CATALOG.heroes[entry.id].rarity, entry.promotions.size())

func promotion_options(slot: int) -> Array:
	if unit_key(slot).is_empty():
		return []
	var entry := army[slot]
	var threshold := promotion_threshold(slot)
	if threshold == 0 or entry.absorb_lv < threshold:
		return []
	var tier: int = entry.promotions.size()
	var options: Array = Growth.DATA.subclasses[CATALOG.heroes[entry.id]["class"]][tier]
	return options if tier == 0 else [options[entry.promotions[0]]]

func next_promotion() -> int:
	for slot in army.size():
		if not promotion_options(slot).is_empty():
			return slot
	return -1

func awakening_options(slot: int) -> Array[Dictionary]:
	if bonus("awakening_access") <= 0.0 or unit_key(slot).is_empty():
		return []
	var entry := army[slot]
	var kind: String = CATALOG.heroes[entry.id]["class"]
	var tier: int = entry.get("awakenings", []).size()
	if entry.promotions.size() != Growth.DATA.subclasses[kind].size() or tier >= Awakening.DATA.thresholds.size():
		return []
	if entry.absorb_lv < Awakening.DATA.thresholds[tier]:
		return []
	return Awakening.options(kind, tier)

func next_growth_choice() -> int:
	var promotion := next_promotion()
	if promotion >= 0:
		return promotion
	for slot in army.size():
		if not awakening_options(slot).is_empty():
			return slot
	return -1

func choose_awakening(key: String, tier: int, option: int) -> bool:
	var slot := slot_for(key)
	if not can_manage_cores() or has_core_offer() or slot < 0 or option not in range(awakening_options(slot).size()):
		return false
	var entry := army[slot]
	var choices: Array = entry.get("awakenings", [])
	if choices.size() != tier:
		return false
	entry.awakenings = choices
	choices.append(option)
	if save():
		return true
	choices.pop_back()
	return false

func faction_formation() -> Dictionary:
	var factions := {}
	if bonus("faction_formation") == 0.0:
		return factions
	for slot: int in combat_slots():
		var member: Dictionary = CATALOG.heroes[army[slot].id]
		if not factions.has(member.faction):
			factions[member.faction] = {}
		factions[member.faction][member["class"]] = true
	return factions

func choose_promotion(target_key: String, tier: int, option: int) -> bool:
	var slot := slot_for(target_key)
	if not can_manage_cores() or has_core_offer() or slot < 0 or option < 0 or option > 1 or promotion_options(slot).is_empty():
		return false
	var entry := army[slot]
	if entry.promotions.size() != tier or (tier > 0 and option != entry.promotions[0]):
		return false
	entry.promotions.append(option)
	if save():
		return true
	entry.promotions.pop_back()
	return false

func absorption_block_reason(source: int, target: int) -> String:
	if not can_manage_cores() or has_core_offer():
		return "Finish the current action before absorbing."
	if source == target or unit_key(source).is_empty() or unit_key(target).is_empty():
		return "Drag one character onto a different character."
	if army[source].locked:
		return "Unlock the source character before absorbing it."
	if not promotion_options(source).is_empty():
		return "Choose the source character’s pending evolution before absorbing it."
	if not promotion_options(target).is_empty():
		return "Choose the recipient’s pending evolution before absorbing."
	if not awakening_options(source).is_empty() or not awakening_options(target).is_empty():
		return "Choose pending Awakening abilities before absorbing."
	return ""

func absorb_value(source: int, target: int) -> int:
	if not absorption_block_reason(source, target).is_empty():
		return 0
	var donor := army[source]
	var rarity: String = CATALOG.heroes[donor.id].rarity
	@warning_ignore("integer_division")
	var gain := 1 + int(donor.absorb_lv) / 3
	if rarity == Jester.RARITY or CATALOG.heroes[army[target].id].rarity == Jester.RARITY:
		gain = Jester.absorption_base(rarity) + int(donor.absorb_lv) - 1
	for id: String in donor.imprints:
		gain += Growth.unlocked_slots(Growth.DATA.imprints[id].rarity) + int(donor.imprint_ranks.get(id, 1)) - 1
	return gain

# The offered native imprint is separate from the donor's equipped imprints.
func preview_absorption(target_key: String, source_key: String) -> Dictionary:
	var target := slot_for(target_key)
	var source := slot_for(source_key)
	var gain := absorb_value(source, target)
	if gain == 0:
		return {}
	var recipient := army[target]
	var donor := army[source]
	var offered := native_imprint(donor)
	var conversion := gain + int(Growth.DATA.conversion_levels[CATALOG.heroes[donor.id].rarity])
	var flat_bonus := int(bonus("absorb_levels")) + stat_profile().level("awakening")
	var conversion_rate := roundi(bonus("conversion_levels_rate") * 100.0)
	var accrued := conversion_carry + conversion * conversion_rate
	@warning_ignore("integer_division")
	var conversion_bonus := accrued / 100
	gain += flat_bonus
	conversion += flat_bonus + conversion_bonus
	var slots := Growth.unlocked_slots(CATALOG.heroes[recipient.id].rarity)
	var matching: int = recipient.imprints.find(offered)
	var rank: int = recipient.imprint_ranks.get(offered, 1) if matching >= 0 else 0
	var options: Array[Dictionary] = []
	if matching >= 0 and rank < Growth.MAX_SKILL_RANK:
		options.append({"id": offered, "replace": -1, "rank": rank + 1, "upgrade": true})
	elif matching < 0 and recipient.imprints.size() < slots:
		options.append({"id": offered, "replace": -1, "rank": 1, "upgrade": false})
	elif matching < 0:
		for index in recipient.imprints.size():
			options.append({"id": offered, "replace": index, "rank": 1, "upgrade": false})
	# Replacing a different slot at max rank would introduce a duplicate; conversion stays available.
	return {"gain": gain, "conversion_gain": conversion, "level": recipient.absorb_lv + gain,
		"conversion_level": recipient.absorb_lv + conversion, "offered": offered,
		"research_flat": flat_bonus, "conversion_rate": conversion_rate, "conversion_bonus": conversion_bonus,
		"conversion_carry": accrued % 100,
		"slots": slots, "skill_options": options}

func unit_skill_ranks(entry: Dictionary) -> Dictionary:
	var ranks := {}
	var stored: Dictionary = entry.get("imprint_ranks", {})
	for id: String in entry.imprints:
		ranks[id] = int(stored.get(id, 1))
	return ranks

func confirm_absorption(target_key: String, source_key: String, imprint := "", replace := -1, defer_harvest := false) -> bool:
	var preview := preview_absorption(target_key, source_key)
	if preview.is_empty():
		return false
	var target := slot_for(target_key)
	var source := slot_for(source_key)
	var recipient := army[target]
	var choice := {}
	if not imprint.is_empty():
		for option: Dictionary in preview.skill_options:
			if option.id == imprint and option.replace == replace:
				choice = option
				break
		if choice.is_empty():
			return false
	elif replace != -1:
		return false
	var previous := army.duplicate(true)
	var core_previous := cores.state.duplicate(true)
	var previous_carry := conversion_carry
	var donor_class: String = CATALOG.heroes[army[source].id]["class"]
	recipient.absorb_lv += preview.conversion_gain if imprint.is_empty() else preview.gain
	if imprint.is_empty():
		conversion_carry = preview.conversion_carry
	if not choice.is_empty():
		var ranks: Dictionary = recipient.get("imprint_ranks", {})
		if not choice.upgrade:
			if replace >= 0:
				ranks.erase(recipient.imprints[replace])
				recipient.imprints[replace] = imprint
			else:
				recipient.imprints.append(imprint)
		ranks[imprint] = choice.rank
		recipient.imprint_ranks = ranks
	army[source] = {}
	_trim_empty_slots()
	cores.begin_action()
	cores.dispatch(Cores.Event.ABSORPTION_COMPLETED, {"class": donor_class, "special": donor_class == Jester.CLASS})
	var random_state := rng.state
	last_harvest.clear()
	if not defer_harvest:
		last_harvest = _claim_harvest()
	if save():
		return true
	army.assign(previous)
	conversion_carry = previous_carry
	last_harvest = []
	rng.state = random_state
	cores.state = core_previous
	cores.begin_action()
	return false

func imprint_effect(id: String, rank: int) -> Dictionary:
	var effect := Growth.skill_definition(id, rank)
	if effect.effect != "volley":
		effect.value = float(effect.value) * (1.0 + bonus("imprint_power"))
	return effect

func imprint_text(id: String, rank: int) -> String:
	var effect := imprint_effect(id, rank)
	return "%s %s · %s" % [effect.name, Growth.rank_name(rank), Growth.effect_text(effect)]

func stat_growth(entry: Dictionary) -> Dictionary:
	var multiplier := Growth.level_growth(entry.absorb_lv)
	# Attack cadence uses the unrounded growth factor in Battle.attack_period.
	multiplier.speed = 1.0
	var options: Array = Growth.DATA.subclasses[CATALOG.heroes[entry.id]["class"]]
	if CATALOG.heroes[entry.id]["class"] == Jester.CLASS:
		return multiplier
	for tier in entry.promotions.size():
		var choice: Dictionary = options[tier][entry.promotions[tier]]
		multiplier[choice.stat] *= 1.0 + float(choice.bonus)
	return multiplier

func hero_at(slot: int) -> Dictionary:
	var hero := super.hero_at(slot)
	if hero.is_empty():
		return hero
	var entry := army[slot]
	hero.level = entry.absorb_lv
	hero.absorb_haste = Growth.level_growth(entry.absorb_lv).speed
	hero.native_imprint = native_imprint(entry)
	hero.subclass = hero["class"]
	hero.visual_stage = entry.promotions.size()
	hero.stars = hero.visual_stage + 1
	var subclasses: Array = Growth.DATA.subclasses[hero["class"]]
	if hero.visual_stage > 0:
		hero.subclass = subclasses[hero.visual_stage - 1][entry.promotions[0]].name
	hero.combat_effects = {}
	hero.imprint_skills = unit_skill_ranks(entry)
	hero.native_rank = int(entry.get("native_rank", 1))
	hero.unit_skills = hero.imprint_skills.duplicate()
	for id: String in hero.imprint_skills:
		_add_effect(hero.combat_effects, imprint_effect(id, hero.imprint_skills[id]))
	if hero["class"] != Jester.CLASS:
		_add_effect(hero.combat_effects, imprint_effect(hero.native_imprint, hero.native_rank))
		if not hero.unit_skills.has(hero.native_imprint):
			hero.unit_skills[hero.native_imprint] = hero.native_rank
		for tier in entry.promotions.size():
			var choice: Dictionary = subclasses[tier][entry.promotions[tier]]
			_add_effect(hero.combat_effects, choice)
	hero.awakenings = []
	var acquired: Array = entry.get("awakenings", [])
	for tier in acquired.size():
		var ability := Awakening.options(hero["class"], tier)[acquired[tier]]
		hero.awakenings.append(ability)
		_add_effect(hero.combat_effects, ability)
	var formation: Dictionary = faction_formation().get(hero.faction, {})
	var faction_bonus: float = Awakening.DATA.faction_formation.bonus if formation.size() >= Awakening.DATA.faction_formation.minimum_classes and slot in combat_slots() else 0.0
	hero.faction_formation = faction_bonus
	hero.hp = roundi(hero.hp * (1.0 + faction_bonus) * (1.0 + hero.combat_effects.get("fortitude", 0.0)) * (1.0 + bonus("army_hp")) * (1.0 + bonus("promoted_hp") if not entry.promotions.is_empty() else 1.0))
	hero.attack = roundi(hero.attack * (1.0 + faction_bonus) * (1.0 + bonus("army_attack")) * (1.0 + bonus("promoted_attack") if not entry.promotions.is_empty() else 1.0))
	hero.defense = roundi(hero.defense * (1.0 + bonus("army_defense")) * (1.0 + bonus("promoted_defense") if not entry.promotions.is_empty() else 1.0))
	hero.critical += bonus("army_crit")
	if not entry.promotions.is_empty():
		hero.speed = roundi(hero.speed * (1.0 + bonus("promoted_speed")))
	return hero

static func _add_effect(effects: Dictionary, definition: Dictionary) -> void:
	effects[definition.effect] = effects.get(definition.effect, 0.0) + float(definition.value)

func promotion(hero: Dictionary) -> String:
	return hero.get("subclass", hero["class"])

func chapter_name() -> String:
	if chapter_id == Campaign.ENDLESS:
		return "Endless Mode"
	if chapter_id.is_empty():
		return str(CONFIG.stages[stage - 1].name)
	return str(Campaign.DATA.chapters[chapter_id].name)

const ENDLESS_BOSSES := ["judgment", "forest_guardian", "cursed_king",
	"eternal_pharaoh", "frost_dragon", "abyssal_emperor"]

func boss_id() -> String:
	if chapter_id == Campaign.ENDLESS and wave_kind() == "Judgment":
		return ENDLESS_BOSSES[(floori(wave / 10.0) - 1) % ENDLESS_BOSSES.size()]
	if chapter_id in Campaign.CHAPTERS and wave_kind() in ["Boss", "Final Boss"]:
		return Campaign.DATA.chapters[chapter_id].boss
	return "judgment"

func boss_definition() -> Dictionary:
	return Campaign.DATA.bosses[boss_id()]


func wave_limit() -> int:
	if chapter_id == Campaign.ENDLESS:
		return 0
	if not chapter_id.is_empty():
		return campaign_length if campaign_length > 0 else Campaign.stage_limit(chapter_id, difficulty)
	return int(BALANCE.waves[difficulty])

func wave_kind() -> String:
	if not chapter_id.is_empty():
		if wave == wave_limit():
			return "Final Boss"
		if chapter_id == Campaign.ENDLESS:
			return "Judgment" if wave % 10 == 0 else ("Elite" if wave % 5 == 0 else "Wave")
		if wave % 10 == 0:
			return "Boss"
		return "Judgment" if wave % 10 == 5 else "Wave"
	if wave % 10 == 0:
		return "Boss"
	return "Judgment" if wave % 10 == 5 else "Wave"

func _reach_milestone(stage_reached: int) -> String:
	return "phase5_%s_%s_%d" % [chapter_id, difficulty, stage_reached] if stage_reached % 5 == 0 else ""

func _select_modifier() -> void:
	modifier_id = ""
	if chapter_id == Campaign.ENDLESS or chapter_id in Campaign.CHAPTERS.slice(2) or (not chapter_id.is_empty() and difficulty == "Hard"):
		var options: Array = Campaign.DATA.modifiers.keys().filter(func(id): return id != "essence_surge")
		modifier_id = options[posmod(hash("%s:%d" % [run_id, wave]), options.size())]

func modifier_definition() -> Dictionary:
	var definition: Dictionary = Campaign.DATA.modifiers.get(modifier_id, {})
	if chapter_id == "abyssal_realm" and difficulty == "Nightmare" and modifier_id == "arcane_storm":
		definition = definition.duplicate()
		definition.value = Campaign.DATA.abyssal_nightmare.arcane_storm
		definition.description = "Enemy magic damage +%d%%" % roundi(float(definition.value) * 100.0)
	return definition

func modifier(effect: String) -> float:
	var definition := modifier_definition()
	return float(definition.value) if definition.get("effect") == effect else 0.0

func begin_battle() -> bool:
	if not active or not pending.is_empty() or has_core_offer() or next_growth_choice() >= 0 or milestone_pending():
		return false
	if not battle_id.is_empty():
		return true
	var bank: int = cores.state.chalice
	if cores.equipped("golden_chalice"):
		gold += bank
	cores.state.chalice = 0
	battle_id = _new_attempt_id()
	battle_seed = str(hash(battle_id + run_id))
	if save():
		return true
	gold -= bank if cores.equipped("golden_chalice") else 0
	cores.state.chalice = bank
	battle_id = ""
	battle_seed = ""
	return false

func acknowledge_shop_stock() -> bool:
	if not shop.state.unread_stock:
		return true
	shop.state.unread_stock = false
	if save():
		return true
	shop.state.unread_stock = true
	return false

func buy_relic(offer: int, replacement := -1) -> bool:
	if not can_manage_cores() or has_core_offer():
		return false
	var before := shop.state.duplicate(true)
	return _save_shop_change(before) if shop.purchase(offer, replacement) else false

func reroll_tactical_shop() -> bool:
	if not can_manage_cores() or has_core_offer():
		return false
	var before := shop.state.duplicate(true)
	return _save_shop_change(before) if shop.reroll(run_id) else false

func recycle_tactical_skill(slot: int) -> bool:
	if not can_manage_cores() or has_core_offer():
		return false
	var before := shop.state.duplicate(true)
	var old_occupant := watchtower_slot()
	var removes_tower: bool = old_occupant >= 0 and shop.slot_of("wooden_watchtower") == slot
	if not shop.recycle(slot):
		return false
	if removes_tower:
		army[old_occupant].erase("watchtower")
	if _save_shop_change(before):
		return true
	if removes_tower:
		army[old_occupant].watchtower = true
	return false

func _save_shop_change(before: Dictionary) -> bool:
	if save():
		return true
	shop.state = before
	return false

func complete_battle(victory: bool, survivors: Dictionary, kills: int, essence_kills := -1, attempt_id := "") -> bool:
	if not attempt_id.is_empty() and shop.state.attempt_receipts.has(attempt_id):
		return true
	if not active or has_core_offer():
		return false
	if (not chapter_id.is_empty() or not battle_id.is_empty()) and (attempt_id.is_empty() or attempt_id != battle_id):
		return false
	# Persist the outcome before touching permanent currency so a restart
	# can finish the same transaction without replaying the fight.
	if pending.is_empty():
		var ratios := {}
		for slot: int in survivors:
			ratios[str(slot)] = survivors[slot]
		var reward := essence_kills
		if reward < 0:
			reward = kills * int(Shop.LEGACY.rewards.normal)
			if victory and kills > 0 and wave_kind() != "Wave":
				var elite := wave_kind() == "Elite"
				reward += enemy_essence(not elite, elite) - int(Shop.LEGACY.rewards.normal)
		pending = {"victory": victory, "survivors": ratios, "kills": kills,
			"essence_kills": reward, "attempt_id": attempt_id}
	if not save():
		return false
	return settle_pending()

func enemy_essence(leader: bool, elite: bool) -> int:
	var reward := "normal"
	if leader:
		reward = "final_boss" if wave_kind() in ["Boss", "Final Boss"] else "judgment"
	elif elite:
		reward = "elite"
	return int(Shop.LEGACY.rewards[reward])

func settle_pending() -> bool:
	if pending.is_empty() or progress_protected():
		return false
	var victory: bool = pending.victory
	var before := snapshot().duplicate(true)
	var kills: int = int(pending.kills)
	var kind := wave_kind()
	var chapter_campaign := chapter_id in Campaign.CHAPTERS
	var terminal := lives <= 1
	if victory:
		var last := wave == wave_limit()
		var unlock := mini(stage + 1, CONFIG.stages.size()) if last else stage
		var record_chapter := chapter_id
		var record_mode := difficulty
		if last and chapter_id.is_empty():
			record_chapter = Campaign.CHAPTERS[stage - 1]
			record_mode = "Normal" if difficulty == "Hard" else "Easy"
		var first_clear := Campaign.clear_reward(record_chapter, difficulty, true, redesigned()) if last else 0
		var repeat := Campaign.clear_reward(record_chapter, difficulty, false, redesigned()) if last else 0
		if chapter_id == Campaign.ENDLESS:
			unlock = profile.stage
		var progress := 0
		var milestone := ""
		var reach := 0
		if chapter_id == Campaign.ENDLESS:
			progress = Campaign.endless_reward(wave)
		elif redesigned():
			if not last:
				progress = 2 if kind == "Boss" else (1 if kind == "Judgment" else 0)
		elif chapter_campaign:
			progress = Campaign.progress_crystals(chapter_id, difficulty, wave) - Campaign.progress_crystals(chapter_id, difficulty, rewarded_stages)
			var reached := wave if last else wave + 1
			milestone = _reach_milestone(reached)
			if not milestone.is_empty():
				reach = Campaign.reach_bonus(chapter_id, difficulty, reached)
		var receipt := profile.credit_wave(run_id, wave, progress, unlock, milestone, reach,
			record_chapter, record_mode, last, repeat, first_clear, not redesigned() and chapter_id != Campaign.ENDLESS)
		if receipt.is_empty():
			return false
		if chapter_campaign:
			rewarded_stages = wave
		earned += int(receipt.amount)
		bonuses += int(receipt.bonus)
		bosses += int(kind in ["Boss", "Final Boss", "Judgment"] if not chapter_id.is_empty() else kind == "Boss")
		if last:
			result = "Victory"
	else:
		if not chapter_id.is_empty():
			if terminal:
				var partial := 0
				var milestone := ""
				var reach := 0
				if chapter_campaign and not redesigned():
					partial = Campaign.progress_crystals(chapter_id, difficulty, wave - 1) - Campaign.progress_crystals(chapter_id, difficulty, rewarded_stages)
					milestone = _reach_milestone(wave)
					if not milestone.is_empty():
						reach = Campaign.reach_bonus(chapter_id, difficulty, wave)
				var defeat := profile.credit_defeat(run_id, chapter_id, difficulty, wave, partial, milestone, reach)
				if defeat.is_empty():
					return false
				earned += int(defeat.amount)
				bonuses += int(defeat.bonus)
			elif not profile.record_attempt(chapter_id, difficulty, wave):
				return false
		lives = maxi(0, lives - 1)
		if terminal:
			result = "Defeat"
		elif not chapter_campaign and army.count({}) == army.size():
			gold = maxi(gold, maxi(1, economy_value("spin_cost")))
	if chapter_campaign or victory:
		var gold_rule := "wave_gold" if kind == "Wave" else "milestone_gold"
		var payout: float
		if chapter_campaign:
			var economy: Dictionary = Campaign.DATA.economy
			payout = float(economy.battle_gold) + (float(economy.victory_gold) if victory else 0.0)
		else:
			var rules: Dictionary = BALANCE if chapter_id.is_empty() else Campaign.DATA.endless_economy
			payout = float(rules[gold_rule])
		gold += roundi(payout * (1.0 + 0.20 * stat_profile().level("reward") + self.bonus("gold_reward") + (bonus("victory_gold_rate") if victory else 0.0)) * (1.0 + modifier("gold")))
	if victory and cores.equipped("merchant_purse"):
		gold += 20 * spins_remaining()
	highest = maxi(highest, wave)
	defeated += kills
	active = result.is_empty()
	if victory:
		shop.state.essence += 6 if kind in ["Boss", "Final Boss"] else (4 if kind == "Judgment" else 1)
		shop.state.essence += int(bonus("boss_essence")) if kind in ["Boss", "Final Boss"] else (
			int(bonus("judgment_essence")) if kind == "Judgment" else 0)
	if not active:
		var receipts: Dictionary = shop.state.attempt_receipts
		var essence: int = shop.state.essence
		shop.reset(false)
		shop.state.attempt_receipts = receipts
		shop.state.essence = essence
	var settled_attempt: String = pending.get("attempt_id", "")
	if not settled_attempt.is_empty():
		if not chapter_id.is_empty():
			shop.state.attempt_receipts.clear()
		shop.state.attempt_receipts[settled_attempt] = true
	if victory or active:
		for entry in army:
			if not entry.is_empty():
				entry.hp_ratio = 1.0
	if victory and active:
		wave += 1
		wave_essence = 0
		_select_modifier()
		cores.begin_wave()
		shop.refresh(wave, run_id)
	else:
		# A rematch resets the legacy base allowance. Core effects remain once per wave.
		cores.begin_action()
		cores.state.base_nudges_spent = 0
	reset_reels()
	if active and chapter_campaign:
		gold = maxi(gold, _stage_gold_floor())
	if not victory and not terminal:
		gold += int(bonus("recovery_gold"))
	pending = {}
	battle_id = ""
	battle_seed = ""
	if save():
		profile.campaign_active = active
		return true
	_restore_snapshot(before)
	return false

func snapshot() -> Dictionary:
	var saved_army := army.duplicate(true)
	for slot in saved_army.size():
		var entry: Dictionary = saved_army[slot]
		if not entry.is_empty() and not valid_deployment(entry.get("deployment")):
			var normalized := (default_deployment(slot) - DEPLOYMENT.position) / DEPLOYMENT.size
			entry.deployment = [normalized.x, normalized.y]
	return {
		"version": SAVE_VERSION, "rng_state": str(rng.state), "chapter_id": chapter_id,
		"modifier_id": modifier_id, "wave_essence": wave_essence, "battle_id": battle_id, "battle_seed": battle_seed, "research_snapshot": research_snapshot, "relic_shop": shop.state, "rune_cores": cores.state, "run_id": run_id, "army": saved_army, "grid": grid,
		"credited_lines": credited_lines, "stage": stage, "difficulty": difficulty,
		"wave": wave, "milestone_decided_wave": milestone_decided_wave, "campaign_length": campaign_length, "rewarded_stages": rewarded_stages,
		"stage_misses": stage_misses, "losing_streak": losing_streak, "capacity": capacity, "gold": gold, "lives": lives,
		"spins": spins, "nudged": nudged, "highest": highest, "defeated": defeated,
		"bosses": bosses, "earned": earned, "crystal_fraction": crystal_fraction, "conversion_carry": conversion_carry, "line_gold_carry": line_gold_carry, "bonuses": bonuses, "result": result, "pending": pending
	}

func speed_allowed(multiplier: int) -> bool:
	match multiplier:
		1:
			return true
		2:
			return profile.speed_two_unlocked
		3:
			return profile.speed_two_unlocked and (profile.speed_three_unlocked or (AdminSession.unlocked and AdminSession.premium_preview))
	return false

func abandon_campaign() -> bool:
	if progress_protected() or not active or not pending.is_empty() or unreadable_checkpoint or profile.unreadable:
		return false
	if not save_path.is_empty():
		# Commit the abandonment before deleting any recoverable checkpoint copy.
		if not Store.write(save_path + ".abandoned", {"abandoned": true}):
			return false
		_finish_abandonment()
	saved_run = {}
	active = false
	profile.campaign_active = false
	preparation_locked = false
	battle_id = ""
	battle_seed = ""
	result = ""
	resumed_checkpoint = false
	recovered_checkpoint = false
	return true

func _has_abandonment_marker() -> bool:
	return not save_path.is_empty() and FileAccess.file_exists(save_path + ".abandoned")

func _finish_abandonment() -> Error:
	if progress_protected():
		return ERR_UNAUTHORIZED
	return Store.finish_progress_reset(save_path + ".abandoned", PackedStringArray([save_path]))

static func milestone_path(checkpoint: String) -> String:
	return checkpoint + ".endless_milestone" if not checkpoint.is_empty() else ""

static func _milestone_boundary(data: Dictionary) -> bool:
	var current: Variant = data.get("wave", 0)
	return Profile._integer(current) and int(current) > 50 and int(current) % 50 == 1 \
		and data.get("chapter_id") == Campaign.ENDLESS and data.get("highest") == current - 1 \
		and data.get("pending") == {} and data.get("battle_id") == "" and data.get("result") == ""

func milestone_pending() -> bool:
	return active and chapter_id == Campaign.ENDLESS and wave > 50 and wave % 50 == 1 \
		and highest == wave - 1 and milestone_decided_wave != wave and pending.is_empty() and battle_id.is_empty()

func saved_milestone() -> Dictionary:
	if progress_protected() or milestone_protected():
		return {}
	var path := milestone_path(save_path)
	for candidate in Store.candidates(path):
		var data: Dictionary = candidate.data.duplicate(true)
		if _milestone_boundary(data):
			var validator = get_script().new(Profile.new(""), "", false)
			if validator._validate_run(data):
				return data
	return {}

func decide_milestone(write_checkpoint: bool, replace_higher := false) -> bool:
	if progress_protected() or not milestone_pending() or preparation_locked or profile.unreadable or unreadable_checkpoint:
		return false
	if write_checkpoint:
		var path := milestone_path(save_path)
		if path.is_empty() or milestone_protected():
			return false
		var previous := saved_milestone()
		if not replace_higher and int(previous.get("wave", 0)) > wave:
			return false
		var data := snapshot().duplicate(true)
		data.milestone_decided_wave = wave
		if progress_protected() or milestone_protected() or Store.commit(path, data, previous).is_empty():
			return false
	var before := milestone_decided_wave
	milestone_decided_wave = wave
	if save():
		return true
	milestone_decided_wave = before
	return false

func restore_milestone() -> bool:
	if not pending.is_empty() or not battle_id.is_empty() or profile.unreadable or unreadable_checkpoint:
		return false
	var data := saved_milestone()
	if data.is_empty():
		return false
	var before := snapshot().duplicate(true)
	var was_active := active
	var previous_lives := 3 + int(data.research_snapshot.bonuses.get("starting_lives", 0))
	var previous_discounts := Vector2(data.research_snapshot.bonuses.get("shop_discount_essence", 0), data.research_snapshot.bonuses.get("first_shop_discount", 0))
	_restore_snapshot(data)
	_configure_research(_snapshot_research(true))
	# A deliberate restoration starts a new reward lineage. Autosave reloads keep that lineage.
	run_id = _new_campaign_id()
	milestone_decided_wave = wave
	capacity = mini(11, economy_value("capacity"))
	if army.size() < capacity:
		army.resize(capacity)
		for index in range(int(data.army.size()), capacity):
			army[index] = {}
	lives += maxi(0, economy_value("starting_lives") - previous_lives)
	cores.state.unlocked = maxi(cores.state.unlocked, int(Cores.DATA.starting_sockets) + int(bonus("core_socket")))
	shop.state.unlocked = maxi(shop.state.unlocked, mini(int(Shop.DATA.max_slots), int(Shop.DATA.starting_slots) + int(bonus("relic_slot"))))
	if previous_discounts != Vector2(shop.price_discount, shop.first_purchase_discount):
		shop.preserve_checkpoint_investments()
	if _validate_run(snapshot().duplicate(true)) and save():
		profile.campaign_active = true
		return true
	_restore_snapshot(before)
	active = was_active
	profile.campaign_active = was_active
	return false

func save() -> bool:
	save_failed = progress_protected() or unreadable_checkpoint or profile.unreadable
	if not save_failed and _has_abandonment_marker():
		save_failed = _finish_abandonment() != OK
	if not save_failed and not save_path.is_empty():
		var committed := Store.commit(save_path, snapshot(), saved_run)
		save_failed = committed.is_empty()
		if not save_failed:
			saved_run = committed
	return not save_failed

func load_run() -> bool:
	if progress_protected():
		return false
	for candidate in Store.candidates(save_path):
		var data: Dictionary = candidate.data.duplicate(true)
		if not _validate_run(data):
			continue
		saved_run = candidate.data
		recovered_checkpoint = candidate.path != save_path
		_restore_snapshot(data)
		profile.campaign_active = active
		if data.version < 12:
			for slot in army.size():
				if not army[slot].is_empty() and not valid_deployment(army[slot].get("deployment")):
					_place_new_recruit(army[slot], slot)
		if pending.is_empty():
			_trim_empty_slots()
		if data.version < SAVE_VERSION:
			save()
		return true
	return false

func _validate_run(data: Dictionary) -> bool:
	if not Profile._integer(data.get("version")) or int(data.version) not in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, SAVE_VERSION]:
		return false
	if data.version < 7:
		data.merge({"chapter_id": "", "modifier_id": "", "wave_essence": 0, "battle_id": "", "battle_seed": "", "rng_state": str(hash(data.get("run_id", "")))})
	data.merge({"milestone_decided_wave": 0})
	if not Profile._integer(data.milestone_decided_wave) or data.milestone_decided_wave < 0:
		return false
	for field in ["chapter_id", "modifier_id", "battle_id", "battle_seed", "rng_state"]:
		if not data.get(field) is String:
			return false
	if not data.rng_state.is_valid_int():
		return false
	if data.battle_id.is_empty():
		if not data.battle_seed.is_empty():
			return false
	elif data.battle_id.length() != 32 or not data.battle_seed.is_valid_int() or data.get("result") != "":
		return false
	if data.modifier_id != "" and not Campaign.DATA.modifiers.has(data.modifier_id):
		return false
	if data.version < 11 and data.modifier_id == "essence_surge":
		data.modifier_id = ""
	var chapter: String = data.chapter_id
	var mode: Variant = data.get("difficulty")
	if not mode is String:
		return false
	if not chapter.is_empty() and data.version < 9:
		mode = Campaign.migrate_difficulty(mode)
		data.difficulty = mode
	var limit := 0
	if chapter == "":
		limit = int(BALANCE.waves.get(mode, 0))
		if limit == 0:
			return false
	elif mode not in Campaign.MODES:
		return false
	elif chapter in Campaign.CHAPTERS:
		var old_limit := int(Campaign.DATA.chapters[chapter].waves)
		var new_limit := Campaign.stage_limit(chapter, mode)
		var stored: Variant = data.get("campaign_length", old_limit)
		if not Profile._integer(stored) or int(stored) not in [old_limit, new_limit]:
			return false
		limit = int(stored)
	elif chapter != Campaign.ENDLESS or mode != "Easy":
		return false
	data.campaign_length = limit if chapter in Campaign.CHAPTERS else 0
	data.merge({"rewarded_stages": 0, "stage_misses": 0, "losing_streak": 0})
	# Older checkpoints may contain a now-retired temporary speed grant.
	data.erase("speed_reward_until")
	for field in ["rewarded_stages", "stage_misses", "losing_streak"]:
		if not Profile._integer(data[field]) or data[field] < 0:
			return false
	if not data.get("run_id") is String or data.run_id.length() != 32:
		return false
	if not data.get("result") in ["", "Victory", "Defeat"]:
		return false
	for field in ["stage", "wave", "capacity", "gold", "lives", "spins", "highest", "defeated", "bosses", "earned", "bonuses", "wave_essence"]:
		if not Profile._integer(data.get(field)) or data[field] < 0:
			return false
	if data.stage < 1 or data.stage > CONFIG.stages.size() or data.wave < 1 or (limit > 0 and data.wave > limit):
		return false
	if not chapter.is_empty() and ((data.result == "" and data.lives < 1) or (data.result == "Victory" and (limit == 0 or data.wave != limit))):
		return false
	if data.rewarded_stages > data.wave - int(data.result != "Victory") or data.stage_misses > data.spins:
		return false
	if not data.get("army") is Array or data.capacity < 5 or data.army.size() < data.capacity:
		return false
	var keys := {}
	for slot in data.army.size():
		var entry: Variant = data.army[slot]
		if not entry is Dictionary:
			return false
		if entry.is_empty():
			continue
		if not Profile._integer(entry.get("id")) or entry.id < 0 or entry.id >= CATALOG.heroes.size():
			return false
		if not entry.get("locked") is bool:
			return false
		if not (entry.get("hp_ratio") is float or entry.get("hp_ratio") is int) or entry.hp_ratio <= 0 or entry.hp_ratio > 1:
			return false
		entry.id = int(entry.id)
		if data.version < 12:
			if not Profile._integer(entry.get("xp", 0)) or entry.get("xp", 0) < 0:
				return false
			var previous_level: Variant = entry.get("rank" if data.version == 1 else "legacy_level", 1)
			if not Profile._integer(previous_level) or previous_level < 1:
				return false
			var legacy_lv := maxi(int(previous_level), Growth.legacy_level(int(entry.get("xp", 0))))
			if data.version == 1:
				var migrated := new_recruit(entry.id)
				migrated.merge(entry, true)
				entry = migrated
				data.army[slot] = entry
			entry.absorb_lv = legacy_lv
			entry.erase("xp")
			entry.erase("legacy_level")
			entry.erase("rank")
		if not Profile._integer(entry.get("absorb_lv")) or entry.absorb_lv < 1:
			return false
		entry.absorb_lv = int(entry.absorb_lv)
		if not entry.get("uid") is String or entry.uid.length() != 32 or keys.has(entry.uid):
			return false
		keys[entry.uid] = true
		if valid_deployment(entry.get("deployment")):
			if data.version < 8:
				entry.deployment[1] = float(entry.deployment[1]) * LEGACY_DEPLOYMENT_HEIGHT / DEPLOYMENT.size.y
		elif data.version >= 12:
			return false
		if not Profile._integer(entry.get("stars")) or entry.stars < 0:
			return false
		entry.stars = int(entry.stars)
		if not entry.get("promotions") is Array or entry.promotions.size() > 2:
			return false
		var hero: Dictionary = CATALOG.heroes[entry.id]
		for tier in entry.promotions.size():
			var option: Variant = entry.promotions[tier]
			if not Profile._integer(option) or option < 0 or option >= Growth.DATA.subclasses[hero["class"]][tier].size():
				return false
			var threshold := Growth.milestone(hero.rarity, tier)
			if data.version < 12:
				entry.absorb_lv = maxi(entry.absorb_lv, threshold)
			elif entry.absorb_lv < threshold:
				return false
			entry.promotions[tier] = int(option)
		var awoken: Variant = entry.get("awakenings", [])
		if not awoken is Array or awoken.size() > Awakening.DATA.thresholds.size():
			return false
		for tier in awoken.size():
			if entry.promotions.size() != Growth.DATA.subclasses[hero["class"]].size() or entry.absorb_lv < Awakening.DATA.thresholds[tier]:
				return false
			if not Profile._integer(awoken[tier]) or int(awoken[tier]) not in range(Awakening.options(hero["class"], tier).size()):
				return false
			awoken[tier] = int(awoken[tier])
		entry.awakenings = awoken
		if not entry.get("imprints") is Array or entry.imprints.size() > 5:
			return false
		var seen := {}
		for id: Variant in entry.imprints:
			if not id is String or not Growth.DATA.imprints.has(id) or seen.has(id):
				return false
			seen[id] = true
		var ranks: Variant = entry.get("imprint_ranks", {})
		if not ranks is Dictionary:
			return false
		if data.version < 12:
			var old_native: String = Growth.DATA.native_imprints[hero["class"]]["N"]
			entry.native_rank = ranks.get(old_native, 1)
			if not seen.has(old_native):
				ranks.erase(old_native)
		if not Profile._integer(entry.get("native_rank", 1)) or not int(entry.get("native_rank", 1)) in range(1, Growth.MAX_SKILL_RANK + 1):
			return false
		for id: Variant in ranks:
			if not seen.has(id) or not Profile._integer(ranks[id]) or not (1 <= ranks[id] and ranks[id] <= Growth.MAX_SKILL_RANK):
				return false
			ranks[id] = int(ranks[id])
		entry.imprint_ranks = ranks
	if not data.get("grid") is Array or not data.grid.size() in [0, 9] or data.grid.any(func(symbol): return symbol not in CATALOG.classes and symbol != Cores.WILD):
		return false
	if not data.get("credited_lines") is Dictionary or not data.get("nudged") is bool:
		return false
	var outcome: Variant = data.get("pending", {})
	if not outcome is Dictionary:
		return false
	if not outcome.is_empty():
		if not outcome.get("victory") is bool or not outcome.get("survivors") is Dictionary:
			return false
		if not Profile._integer(outcome.get("kills")) or outcome.kills < 0 or not data.result.is_empty():
			return false
		if not Profile._integer(outcome.get("essence_kills", 0)) or outcome.get("essence_kills", 0) < 0 or not outcome.get("attempt_id", "") is String:
			return false
		for slot: String in outcome.survivors:
			var ratio: Variant = outcome.survivors[slot]
			if not slot.is_valid_int() or int(slot) < 0 or int(slot) >= data.army.size() or data.army[int(slot)].is_empty():
				return false
			if not (ratio is float or ratio is int) or ratio <= 0 or ratio > 1:
				return false
		if data.battle_id != "" and outcome.get("attempt_id", "") != data.battle_id:
			return false
	data.pending = outcome
	data.merge({"crystal_fraction": 0.0, "conversion_carry": 0, "line_gold_carry": 0})
	if not Profile._integer(data.line_gold_carry) or data.line_gold_carry < 0 or data.line_gold_carry >= 100:
		return false
	if not Profile._integer(data.conversion_carry) or data.conversion_carry < 0 or data.conversion_carry >= 100:
		return false
	if not (data.crystal_fraction is float or data.crystal_fraction is int) or data.crystal_fraction < 0.0 or data.crystal_fraction >= 1.0:
		return false
	if not data.has("research_snapshot") and data.version < 7:
		data.research_snapshot = _snapshot_research(false)
	var frozen: Variant = data.get("research_snapshot")
	if not frozen is Dictionary or not Profile._integer(frozen.get("stage")) or not frozen.get("levels") is Dictionary or not frozen.get("bonuses") is Dictionary or not frozen.get("core_unlocks") is Array:
		return false
	_configure_research(frozen)
	if data.version < 3:
		cores.reset(data.nudged, int(data.spins))
		data.rune_cores = cores.state
	elif data.version == 3 and data.get("rune_cores") is Dictionary:
		var migrated_cores := Cores.new().state
		migrated_cores.merge(data.rune_cores, true)
		data.rune_cores = migrated_cores
	if data.get("rune_cores") is Dictionary:
		data.rune_cores.merge(Cores.EXPANSION_DEFAULTS.duplicate(true))
		if data.version < 13:
			data.rune_cores.jackpot_paid = board_lines(data.grid).size() == 8
		if data.version < 14 and data.rune_cores.get("wild_classes") is Dictionary:
			for cache_key in data.rune_cores.wild_classes:
				var ordinary: Variant = data.rune_cores.wild_classes[cache_key]
				if cache_key is String and ordinary is String and data.credited_lines.has(cache_key + ":" + ordinary):
					data.credited_lines[cache_key + ":" + Jester.CLASS] = true
	if not cores.valid_state(data.get("rune_cores"), CATALOG.classes):
		return false
	var ongoing: bool = data.result.is_empty()
	if data.version < 11:
		var old: Variant = data.get("relic_shop", {})
		if not old is Dictionary:
			return false
		var migrated_shop := Shop.new()
		migrated_shop.rarity_weights = shop.rarity_weights
		migrated_shop.migrate(old, ongoing, int(data.wave), data.run_id, bonus("shop_discount"))
		data.relic_shop = migrated_shop.state
	Shop.migrate_catalog(data.get("relic_shop"))
	if not shop.valid(data.get("relic_shop"), int(data.wave), ongoing):
		return false
	# A pre-indicator shop already has stock, with no known unread state.
	data.relic_shop.merge({"unread_stock": false})
	return true

func _restore_snapshot(data: Dictionary) -> void:
	army.assign(data.army)
	for field in snapshot():
		if field not in ["version", "army", "rune_cores", "relic_shop", "rng_state", "research_snapshot"]:
			set(field, int(data[field]) if typeof(get(field)) == TYPE_INT else data[field])
	active = result.is_empty()
	rng.state = int(data.rng_state)
	if not data.research_snapshot.is_empty():
		_configure_research(data.research_snapshot)
	cores.state = data.rune_cores
	shop.state = data.relic_shop
	cores.begin_action()

func admin_set_character(kind: String, rarity: String, level: int, evolution: int, branch: int, slot := -1) -> int:
	if not AdminSession.unlocked or not can_manage_cores():
		return -1
	var pool: Array = pools.get("%s:%s" % [kind, rarity], [])
	if pool.is_empty() or level < 1 or evolution not in [0, 1, 2] or branch not in [0, 1]:
		return -1
	var previous := snapshot().duplicate(true)
	var new_unit := slot == -1
	if new_unit:
		slot = army.find({})
		if slot < 0:
			slot = army.size()
			army.append({})
	elif unit_key(slot).is_empty() or CATALOG.heroes[army[slot].id]["class"] != kind:
		return -1
	var entry := new_recruit(pool[0]) if new_unit else army[slot]
	entry.id = pool[0] if new_unit or CATALOG.heroes[entry.id].rarity != rarity else entry.id
	entry.promotions = []
	for tier in evolution:
		entry.promotions.append(branch)
		level = maxi(level, Growth.milestone(rarity, tier))
	entry.absorb_lv = level
	if entry.imprints.size() > Growth.unlocked_slots(rarity):
		_restore_snapshot(previous)
		return -1
	if evolution < Growth.DATA.subclasses[kind].size():
		entry.erase("awakenings")
	elif entry.has("awakenings"):
		while not entry.awakenings.is_empty() and level < Awakening.DATA.thresholds[entry.awakenings.size() - 1]:
			entry.awakenings.pop_back()
	army[slot] = entry
	if new_unit:
		_place_new_recruit(entry, slot)
	return slot if admin_save_edit(previous) else -1

func admin_give_imprint(slot: int, id: String, rank: int, replace: int) -> bool:
	if not AdminSession.unlocked or not can_manage_cores() or unit_key(slot).is_empty():
		return false
	if not Growth.DATA.imprints.has(id) or rank < 1 or rank > Growth.MAX_SKILL_RANK:
		return false
	var before := snapshot().duplicate(true)
	var entry: Dictionary = army[slot]
	if CATALOG.heroes[entry.id].rarity != Jester.RARITY and id == native_imprint(entry) and id not in entry.imprints:
		entry.native_rank = rank
	else:
		if id not in entry.imprints:
			if entry.imprints.size() >= Growth.unlocked_slots(CATALOG.heroes[entry.id].rarity):
				if replace < 0 or replace >= entry.imprints.size():
					return false
				entry.imprint_ranks.erase(entry.imprints[replace])
				entry.imprints[replace] = id
			else:
				entry.imprints.append(id)
		entry.imprint_ranks[id] = rank
	return admin_save_edit(before)

func admin_change_formation(action: String, value: int) -> bool:
	if not AdminSession.unlocked or not can_manage_cores():
		return false
	var before := snapshot().duplicate(true)
	match action:
		"remove":
			if unit_key(value).is_empty():
				return false
			army[value] = {}
		"clear":
			army.fill({})
		"capacity":
			capacity = clampi(value, 5, 12)
			while army.size() < capacity:
				army.append({})
		"heal":
			for entry: Dictionary in army:
				if not entry.is_empty():
					entry.hp_ratio = 1.0
		_:
			return false
	_trim_empty_slots()
	return admin_save_edit(before)

func admin_save_edit(before: Dictionary) -> bool:
	if not AdminSession.unlocked:
		return false
	if _validate_run(snapshot().duplicate(true)) and save():
		return true
	_restore_snapshot(before)
	return false
