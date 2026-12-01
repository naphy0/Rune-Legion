extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const CHECKPOINT := "user://phase_4a3_3_shop.json"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.remove_absolute(CHECKPOINT)
	DirAccess.remove_absolute(CHECKPOINT + ".recovery")
	DirAccess.remove_absolute(CHECKPOINT + ".bak")
	_rewards()
	_refresh_and_weights()
	_purchases()
	_migration()
	_stock_indicator()
	await _interface()
	DirAccess.remove_absolute(CHECKPOINT)
	DirAccess.remove_absolute(CHECKPOINT + ".recovery")
	DirAccess.remove_absolute(CHECKPOINT + ".bak")
	print("Phase 4A.3.3 Skill Shop: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func fresh() -> Run:
	return Run.new(Profile.new(""), "")

func _relic_ids(run: Run) -> Array:
	return run.shop.state.stock.map(func(offer): return offer.id)

func _rewards() -> void:
	var run := fresh()
	check(run.shop.state.essence == 100, "New campaign starts with 100 Essence")
	var opening := Battle.new(run)
	var enemy := opening.units[0]
	opening._damage(enemy, enemy.hp + 1.0)
	opening._damage(enemy, 1000.0)
	check(opening.kills == 1 and opening.essence_kills == 2, "Normal enemy pays once on death")
	var stock: Array = run.shop.state.stock.duplicate(true)
	check(run.complete_battle(false, {}, opening.kills, opening.essence_kills, opening.attempt_id), "Settle nonterminal defeat")
	check(run.shop.state.essence == 102 and run.shop.state.stock == stock and run.wave == 1, "Defeat retains kills and stock")
	check(run.complete_battle(false, {}, 1, 2, opening.attempt_id) and run.shop.state.essence == 102 and run.lives == 4, "Same attempt cannot settle twice")
	var retry := Battle.new(run)
	retry._damage(retry.units[0], retry.units[0].hp)
	check(run.complete_battle(true, {}, retry.kills, retry.essence_kills, retry.attempt_id), "Settle a distinct retry")
	check(run.shop.state.essence == 124 and run.wave == 2, "Retry pays kills and 20 victory Essence")
	check(run.complete_battle(false, {}, 1, 2, opening.attempt_id) and run.shop.state.essence == 124, "Older attempt receipts survive later attempts")

	run.wave = 5
	var judgment := Battle.new(run)
	for unit in judgment.units:
		judgment._damage(unit, unit.hp)
	check(judgment.essence_kills == 62 and judgment.kills == 3, "Judgment pays 50, elite escort pays 10, ordinary escort pays 2")
	check(run.complete_battle(true, {}, judgment.kills, judgment.essence_kills, judgment.attempt_id)
		and run.shop.state.essence == 206, "Judgment victory adds 20")
	run.wave = run.wave_limit()
	var boss := Battle.new(run)
	var leader: Dictionary = boss.units.back()
	boss._damage(leader, leader.hp)
	check(boss.essence_kills == 100, "Final boss pays 100 in place of the ordinary enemy reward")
	check(run.complete_battle(true, {}, boss.kills, boss.essence_kills, boss.attempt_id)
		and run.shop.state.essence == 0 and run.shop.state.stock.is_empty(), "Campaign victory resets Essence and stock")
	check(run.profile.crystals > 0 and run.start() and run.shop.state.essence == 100 and run.profile.crystals > 0, "Restart resets shop and preserves permanent currency")
	run.wave = 5
	check(run.complete_battle(false, {}, 1, 10, "terminal") and run.shop.state.essence == 0, "Terminal defeat resets Essence")

func _refresh_and_weights() -> void:
	var run := fresh()
	run.start(1, "Hard")
	var stock: Array = run.shop.state.stock.duplicate(true)
	var unique := {}
	for id in _relic_ids(run):
		unique[id] = true
	check(stock.size() == 6 and unique.size() == 6, "Initial stock contains six distinct offers")
	check(Run.Shop.DATA.relics.size() == 16, "All sixteen relic definitions are registered")
	check(Run.Shop.DATA.rarity_weights == {"Common": 50.0, "Rare": 30.0, "SR": 15.0, "SSR": 5.0}, "Required tier weights")
	for upcoming in range(2, 28):
		run.complete_battle(true, {}, 0)
		var refreshed := upcoming in [6, 11, 16, 21, 26]
		check((run.shop.state.stock != stock) == refreshed or (refreshed and run.shop.state.refresh_wave == upcoming), "Correct refresh timing at wave %d" % upcoming)
		check(int(run.shop.state.refresh_wave) == upcoming - ((upcoming - 1) % 5), "Refresh milestone is saved at wave %d" % upcoming)
		stock = run.shop.state.stock.duplicate(true)
	var counts := {"Common": 0, "Rare": 0, "SR": 0, "SSR": 0}
	for seed_value in 1000:
		var shop := Run.Shop.new()
		shop.reset(true)
		shop.refresh(1, str(seed_value))
		var rarity: String = shop.definition(shop.state.stock[0].id).rarity
		counts[rarity] += 1
	check(absi(counts.Common - 500) < 55 and absi(counts.Rare - 300) < 50
		and absi(counts.SR - 150) < 40 and absi(counts.SSR - 50) < 25, "Seeded draws track rarity tiers rather than relic counts")

func _purchases() -> void:
	var run := fresh()
	var shop := run.shop
	var slots: Array = shop.state.slots
	check(slots.size() == 8 and shop.state.unlocked == 4, "Four unlocked and four locked slots")
	shop.state.stock = [{"id": "flame_orb", "sold": false}, {"id": "meteor_stone", "sold": false}]
	check(not run.buy_relic(1) and shop.state.essence == 100, "Insufficient funds leaves state unchanged")
	run.preparation_locked = true
	check(not run.buy_relic(0), "Battle/animation lock prevents purchase")
	run.preparation_locked = false
	check(run.buy_relic(0) and shop.level("flame_orb") == 1 and shop.state.essence == 50, "Initial purchase equips Level 1")
	check(shop.state.stock[0].sold and not run.buy_relic(0), "Stock can be sold only once")
	shop.state.essence = 1000
	for level in range(2, 6):
		shop.state.stock[0].sold = false
		var before: int = shop.state.essence
		check(run.buy_relic(0) and shop.level("flame_orb") == level and shop.state.essence == before - 50, "Upgrade to %d charges original price" % level)
	shop.state.stock[0].sold = false
	check(not run.buy_relic(0), "Level 5 cap")
	for slot in range(1, 4):
		var id: String = ["war_drum", "phoenix_feather", "meteor_stone"][slot - 1]
		slots[slot] = {"id": id, "level": 5}
	shop.refresh(6, run.run_id)
	check(not _relic_ids(run).any(func(id): return shop.level(id) >= 5) and shop.state.stock.size() == 6, "Max-owned relics and depleted SSR tier excluded")
	shop.state.stock = [{"id": "poison_fang", "sold": false}]
	var previous := shop.state.duplicate(true)
	check(not run.buy_relic(0) and shop.state == previous, "Full slots require an explicit replacement")
	check(not run.buy_relic(0, 4) and shop.state == previous, "Locked slot cannot be replaced")
	check(run.buy_relic(0, 0) and shop.level("flame_orb") == 0 and shop.level("poison_fang") == 1
		and shop.state.essence == previous.essence - 100, "Confirmed replacement discards the old relic and levels")
	shop.state.stock[0].sold = false
	check(run.buy_relic(0) and shop.level("poison_fang") == 2, "Upgrade works with every available slot occupied")
	shop.state.unlocked = 8
	shop.state.stock = [{"id": "flame_orb", "sold": false}]
	check(run.buy_relic(0) and shop.slot_of("flame_orb") == 4 and shop.level("flame_orb") == 1, "Future unlocked slot accepts discarded relic at Level 1")
	shop.state.stock[0].sold = false
	previous = shop.state.duplicate(true)
	run.save_path = "user://missing_phase_4a3_3_directory/run.json"
	check(not run.buy_relic(0) and shop.state == previous, "Failed checkpoint rolls back purchase and stock")

func _migration() -> void:
	var run := fresh()
	run.start(1, "Hard")
	run.wave = 12
	var old := run.snapshot().duplicate(true)
	old.version = 4
	old.erase("relic_shop")
	DirAccess.remove_absolute(CHECKPOINT + ".recovery")
	DirAccess.remove_absolute(CHECKPOINT + ".bak")
	check(run.profile._write_snapshot(CHECKPOINT, old), "Write old campaign fixture")
	run = Run.new(run.profile, CHECKPOINT)
	check(run.shop.state.essence == 100 and run.shop.state.stock.size() == 6 and run.shop.next_refresh() == 16, "Old active campaign gets a single grant and current stock period")
	run.shop.state.stock[0] = {"id": "flame_orb", "sold": false}
	# Keep the fixture's offers distinct after pinning an affordable relic.
	for index in range(run.shop.state.stock.size() - 1, 0, -1):
		if run.shop.state.stock[index].id == "flame_orb":
			run.shop.state.stock.remove_at(index)
	check(run.buy_relic(0), "Buy a relic in migrated save")
	var before := run.shop.state.duplicate(true)
	run = Run.new(run.profile, CHECKPOINT)
	check(run.shop.state.stock == before.stock and run.shop.state.refresh_wave == before.refresh_wave
		and run.shop.state.unlocked == before.unlocked and run.shop.state.essence == 50
		and run.shop.level("flame_orb") == 1 and run.shop.state.stock[0].sold, "Reload preserves purchased levels, sold stock and balance")
	run.pending = {"victory": false, "survivors": {}, "kills": 1, "essence_kills": 2, "attempt_id": "pending-test"}
	check(run.save(), "Record pending Essence battle settlement")
	run = Run.new(run.profile, CHECKPOINT)
	check(run.shop.state.essence == 52 and run.pending.is_empty(), "Recover recorded combat outcome once")
	run = Run.new(run.profile, CHECKPOINT)
	check(run.shop.state.essence == 52 and run.complete_battle(false, {}, 1, 2, "pending-test")
		and run.shop.state.essence == 52, "Reloaded receipt prevents a duplicate reward")

func _stock_indicator() -> void:
	for suffix in ["", ".bak", ".recovery"]:
		DirAccess.remove_absolute(CHECKPOINT + suffix)
	var run := fresh()
	var initial: Array = run.shop.state.stock.duplicate(true)
	check(run.shop.state.unread_stock, "Initial stock is unread")
	run.save_path = CHECKPOINT
	check(run.save(), "Save unread stock")
	run = Run.new(run.profile, CHECKPOINT)
	check(run.shop.state.unread_stock and run.shop.state.stock == initial, "Unread status and same offers survive load")
	check(run.acknowledge_shop_stock(), "Save stock acknowledgement")
	run = Run.new(run.profile, CHECKPOINT)
	check(not run.shop.state.unread_stock and run.shop.state.stock == initial, "Read status survives load")
	run.complete_battle(false, {}, 0)
	check(not run.shop.state.unread_stock, "A wave retry does not flag stock")
	for wave in range(2, 7):
		run.complete_battle(true, {}, 0)
		check(run.shop.state.unread_stock == (wave == 6), "Only a stock refresh flags the shop at wave %d" % wave)
	var legacy := run.snapshot().duplicate(true)
	legacy.relic_shop.erase("unread_stock")
	DirAccess.remove_absolute(CHECKPOINT + ".recovery")
	DirAccess.remove_absolute(CHECKPOINT + ".bak")
	check(run.profile._write_snapshot(CHECKPOINT, legacy), "Write pre-indicator shop")
	run = Run.new(run.profile, CHECKPOINT)
	check(not run.unreadable_checkpoint and not run.shop.state.unread_stock
		and run.shop.state.stock == legacy.relic_shop.stock, "Pre-indicator shop loads without flagging or rerolling existing stock")

func _interface() -> void:
	var screen := Screen.instantiate()
	var run := fresh()
	run.shop.state.essence = 1000
	for slot in 4:
		run.shop.state.slots[slot] = {"id": ["war_drum", "phoenix_feather", "meteor_stone", "guardian_shield"][slot], "level": 4}
	run.shop.state.stock = [{"id": "flame_orb", "sold": false}]
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	await process_frame
	check(screen.currencies.find_child("essence", true, false).text == "Essence 1000" and not screen.shop_button.disabled, "Preparation displays balance and enables Skill Shop")
	var panel: RefCounted = screen.relic_shop_panel
	check(panel.stock_glow.visible and panel.stock_label.visible, "Fresh shop shows glow and NEW STOCK")
	check(panel.relic_buttons.size() == 8 and panel.relic_buttons[4].tooltip_text == "Locked relic slot",
		"Header shows all eight slots, including locked slots")
	check(panel.relic_buttons[0].tooltip_text.contains("War Drum · Level 4") and not panel.relic_tooltip.visible,
		"Hover text remains available without a permanent description")
	panel.relic_buttons[0].pressed.emit()
	check(panel.relic_tooltip.visible and panel.relic_tooltip_text.text.contains("20% faster attacks.") and screen.overlay == null,
		"Tap opens a floating relic tooltip")
	panel.relic_buttons[0].pressed.emit()
	check(not panel.relic_tooltip.visible, "Tapping the same slot dismisses the floating tooltip")
	check(panel.relic_buttons[1].get_theme_stylebox("normal").modulate_color == Color.WHITE.lerp(panel.COLORS.SSR, 0.30),
		"Equipped socket tint reflects rarity")
	screen.battle = Battle.new(run)
	screen.refresh()
	check(panel.relic_buttons[0].is_visible_in_tree() and not panel.relic_buttons[0].disabled,
		"Equipped slots remain inspectable during combat")
	screen.battle = null
	screen.refresh()
	screen.shop_button.pressed.emit()
	check(not run.shop.state.unread_stock and panel.stock_label.visible and panel.stock_glow.visible and panel.stock_label.text != "NEW",
		"Opening clears NEW while retaining affordable-action feedback")
	var offer := screen.overlay.find_child("RelicOffer0", true, false) as Button
	check(offer != null, "Skill Shop shows offer action")
	var previous := run.shop.state.duplicate(true)
	if offer != null:
		offer.pressed.emit()
		var choose := _button(screen.overlay, "War Drum · Level 4")
		check(choose != null, "Full shop shows replacement relic and level")
		if choose != null:
			choose.pressed.emit()
			var cancel := _button(screen.overlay, "Cancel")
			check(cancel != null, "Replacement requires confirmation with cancellation")
			if cancel != null:
				cancel.pressed.emit()
			check(run.shop.state == previous, "Cancel preserves Essence, equipment and stock")
	screen._close()
	screen.shop_button.pressed.emit()
	check(run.shop.state == previous, "Reopening shop keeps stock")
	offer = screen.overlay.find_child("RelicOffer0", true, false) as Button
	if offer != null:
		offer.pressed.emit()
		var pick := _button(screen.overlay, "War Drum · Level 4")
		if pick != null:
			pick.pressed.emit()
			var confirm := screen.overlay.find_child("ConfirmRelicPurchase", true, false) as Button
			if confirm != null:
				confirm.pressed.emit()
	check(run.shop.level("flame_orb") == 1 and run.shop.level("war_drum") == 0
		and run.shop.state.essence == 950 and run.shop.state.stock[0].sold,
		"Confirm replaces the relic, updates Essence and shows sold stock")
	check(panel.relic_buttons[0].icon != null and panel.relic_buttons[0].text == "1" and not panel.relic_tooltip.visible,
		"Replacement updates the icon and clears inspection of the discarded relic")
	run.shop.state.stock[0].sold = false
	screen.relic_shop_panel.show_shop()
	offer = screen.overlay.find_child("RelicOffer0", true, false) as Button
	if offer != null:
		offer.pressed.emit()
	check(panel.relic_buttons[0].text == "2", "Upgrade immediately updates the slot level")
	run.shop.state.slots[1] = {}
	run.shop.state.stock = [{"id": "war_drum", "sold": false}]
	screen.refresh()
	check(panel.relic_buttons[1].tooltip_text == "Empty relic slot", "Unlocked empty slot has a distinct state")
	screen.relic_shop_panel.show_shop()
	offer = screen.overlay.find_child("RelicOffer0", true, false) as Button
	if offer != null:
		offer.pressed.emit()
	check(panel.relic_buttons[1].icon != null and panel.relic_buttons[1].text == "1", "New purchase immediately fills the slot")
	screen.queue_free()
	await process_frame

func _button(parent: Control, label: String) -> Button:
	for item: Button in parent.find_children("*", "Button", true, false):
		if item.text == label:
			return item
	return null
