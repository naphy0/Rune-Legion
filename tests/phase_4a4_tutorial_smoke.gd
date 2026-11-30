extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Profile := preload("res://game/progression/profile.gd")
const Tutorial := preload("res://game/progression/tutorial.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const PROFILE := "user://phase_4a4_profile.json"
const SAVE := "user://phase_4a4_run.json"
const MISS := ["Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Tank", "Mage", "Knight"]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	clean()
	_rules()
	_persistence()
	await _legacy()
	await _campaign()
	await _growth_lessons()
	clean()
	print("Phase 4A.4 tutorial: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))

func clean() -> void:
	for path in [PROFILE, PROFILE + ".bak", SAVE]:
		DirAccess.remove_absolute(path)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func lesson(model: Tutorial, facts: Dictionary) -> String:
	return model.next_lesson(facts).get("id", "")

func _rules() -> void:
	var player := Profile.new("")
	var model := Tutorial.new(player, false)
	var facts := {"safe": true, "preparation": true, "hero": true, "overflow": true}
	check(Tutorial.ids().size() == 15, "Fifteen distinct lesson definitions")
	check(lesson(model, facts) == "capacity", "Overflow takes priority over simultaneous introductions")
	check(lesson(model, {"safe": false, "preparation": true, "overflow": true}).is_empty(), "Unsafe context suppresses guidance")
	model.event("clear_overflow")
	facts.overflow = false
	check(lesson(model, facts) == "welcome", "Next lesson comes from the priority queue")
	model.resolve("welcome", true)
	check(player.tutorial.skipped == ["welcome"] and lesson(model, facts) == "summon", "Skip advances a single lesson")
	model.event("spin")
	check("summon" in player.tutorial.completed and lesson(model, facts) == "formation", "Successful spin completes guidance")
	model.event("spin")
	check(player.tutorial.completed.count("summon") == 1, "Repeated gameplay events never duplicate flags")
	model.skip_all()
	check(lesson(model, facts).is_empty() and player.tutorial.skipped.size() + player.tutorial.completed.size() == 15, "Skip All clears the queue and keeps completions")
	check(model.replay() and lesson(model, facts) == "welcome", "Replay clears course history and starts again")
	for row: Dictionary in Tutorial.LESSONS:
		model.replay()
		for id: String in Tutorial.ids():
			if id != row.id:
				model.resolve(id, true)
		var trigger := {"safe": true}
		trigger[row.trigger] = true
		check(lesson(model, trigger) == row.id, "Trigger for " + row.id)
		if row.has("action"):
			model.event(row.action)
			check(row.id in player.tutorial.completed, "Relevant action completes " + row.id)
	model.replay()
	for id in ["summon", "formation", "nudge", "battle", "absorb"]:
		model.resolve(id, true)
	check(lesson(model, {"safe": true, "preparation": true}) == "welcome", "Shop waits for basic guidance")
	model.resolve("welcome", false)
	check(lesson(model, {"safe": true, "preparation": true}) == "shop", "Shop activates after basic guidance")

func _persistence() -> void:
	var player := Profile.new(PROFILE)
	var model := Tutorial.new(player, false)
	model.resolve("welcome", false)
	model.resolve("summon", true)
	model.observe({"core": true, "promotion": true, "duplicate": true, "imprint": true, "crystals": true})
	player.grant(20)
	player.buy("rare")
	var crystals := player.crystals
	player = Profile.new(PROFILE)
	model = Tutorial.new(player, true)
	check(player.tutorial.completed == ["welcome"] and player.tutorial.skipped == ["summon"], "Completed and skipped IDs survive reload")
	check(lesson(model, {"safe": true}) == "promotion", "An unfinished lesson resumes after reload")
	model.event("promotion")
	check(lesson(model, {"safe": true}) == "core", "Deferred core reward remains queued after it disappears")
	model.skip_all()
	player = Profile.new(PROFILE)
	model = Tutorial.new(player, true)
	check(lesson(model, {"safe": true, "preparation": true}).is_empty(), "Skip All survives reload")
	model.replay()
	player = Profile.new(PROFILE)
	check(player.crystals == crystals and player.level("rare") == 1 and player.tutorial.completed.is_empty() and player.tutorial.skipped.is_empty(),
		"Replay persists and preserves permanent progression")

func _legacy() -> void:
	clean()
	var player := Profile.new(PROFILE)
	var old := player._snapshot()
	old.erase("tutorial")
	old.crystals = 4
	DirAccess.remove_absolute(PROFILE + ".recovery")
	DirAccess.remove_absolute(PROFILE + ".bak")
	check(player._write_snapshot(PROFILE, old), "Write pre-tutorial profile")
	var run := Run.new(player, SAVE)
	run.gold = 731
	run.save()
	player = Profile.new(PROFILE)
	run = Run.new(player, SAVE)
	var screen := make_screen(run)
	await process_frame
	check(run.resumed_checkpoint and not screen.guide.visible and player.crystals == 4 and run.gold == 731, "Existing run and permanent data load without tutorial interruption")
	screen.help_button.pressed.emit()
	var replay := button(screen.overlay, "Replay Tutorial")
	check(replay != null, "Legacy players can opt in via Help")
	if replay != null:
		replay.pressed.emit()
	check(screen.guide.visible and screen.guide.current.id == "welcome" and run.gold == 731,
		"Replay enables lessons in place without resetting the run")
	screen.queue_free()
	await process_frame

func _campaign() -> void:
	var player := Profile.new("")
	var run := Run.new(player, "")
	var screen := make_screen(run)
	await process_frame
	check(screen.guide.visible and screen.guide.current.id == "welcome", "Fresh campaign starts with Welcome")
	check(screen.guide.mouse_filter == Control.MOUSE_FILTER_IGNORE and
		screen.guide.card.mouse_filter == Control.MOUSE_FILTER_IGNORE and not screen.spin_button.disabled, "Guide artwork never captures gameplay input")
	var got_it := button(screen.guide.card, "Got it")
	await tap(got_it)
	check(screen.guide.current.get("id") == "summon" and screen.guide.target == screen.spin_button, "Touch acknowledges lesson and highlights Spin")
	var gold := run.gold
	var cost := run.spin_cost()
	screen.spin_reels(MISS)
	check(screen.rolling and not screen.guide.visible, "Guidance hides during spin playback")
	while screen.rolling:
		await process_frame
	check(run.gold == gold - cost and run.army_count() == 0, "Tutorial does not change configured cost or turn a miss into a recruit")
	check("summon" in player.tutorial.completed and screen.guide.current.id == "nudge", "First spin advances to the first eligible Nudge")
	screen._nudge(0)
	check("nudge" in player.tutorial.completed and screen.guide.current.id == "shop", "Nudging advances to the shop when no army is ready")
	screen.shop_button.pressed.emit()
	check(not screen.guide.visible and "shop" in player.tutorial.completed, "Browsing shop completes lesson without a purchase")
	screen._close()
	await process_frame
	var knight := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == "N")
	run.army[0] = Run.new_recruit(knight)
	screen.refresh()
	check(screen.guide.current.id == "formation", "First recruit activates army placement")
	screen._pick(0)
	screen._choose_move()
	screen._pick(1)
	check("formation" in player.tutorial.completed and screen.guide.current.id == "battle", "Moving a real recruit advances guidance")
	run.cores.state.offer = ["golden"]
	run.cores.state.milestone = 5
	run.cores.state.paid = 5
	screen.refresh()
	screen.core_panel.show_offer()
	check(not screen.guide.visible and "core" in player.tutorial.encountered and screen.overlay != null, "Mandatory core selection takes precedence and remembers the lesson")
	var offer := screen.overlay.find_child("Offergolden", true, false) as Button
	if offer != null:
		offer.pressed.emit()
	else:
		check(false, "Core reward is actionable")
	await process_frame
	check(run.cores.equipped("golden") and screen.guide.current.id == "battle", "Mandatory reward resolves while higher guidance stays queued")
	screen._start_battle()
	check(screen.battle != null and not screen.guide.visible and "battle" in player.tutorial.completed, "Battle starts independently and suspends guidance")
	screen.battle.finished = true
	screen.battle.victory = true
	screen._settle()
	check(screen.battle == null and "crystals" in player.tutorial.encountered and player.crystals > 0, "First permanent reward queues Rune Crystals lesson")
	screen._show_machine()
	screen.core_panel.sockets[0].pressed.emit()
	check("core" in player.tutorial.completed and not screen.guide.visible, "Inspecting a core advances without a second overlay")
	screen._close()
	await process_frame

	run.shop.state.essence = 500
	run.shop.state.slots[0] = {"id": "flame_orb", "level": 1}
	run.shop.state.stock = [{"id": "flame_orb", "sold": false}]
	screen.refresh()
	check(screen.guide.current.id == "upgrade" and "relic" in player.tutorial.encountered, "Purchasable duplicate and first equipped relic queue by priority")
	screen.shop_button.pressed.emit()
	var upgrade := screen.overlay.find_child("RelicOffer0", true, false) as Button
	if upgrade != null:
		upgrade.pressed.emit()
	screen._close()
	await process_frame
	check("upgrade" in player.tutorial.completed and run.shop.level("flame_orb") == 2 and screen.guide.current.id == "relic", "Real upgrade advances to relic inspection")
	screen.relic_shop_panel.relic_buttons[0].pressed.emit()
	check("relic" in player.tutorial.completed and screen.guide.current.id == "crystals", "Relic inspection advances tutorial without opening shop")
	screen.research_button.pressed.emit()
	check("crystals" in player.tutorial.completed and not screen.guide.visible, "Opening Research completes Rune Crystals guidance")
	screen._close()
	screen.queue_free()
	await process_frame

func _growth_lessons() -> void:
	var player := Profile.new("")
	var run := Run.new(player, "")
	var knight := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Knight" and hero.rarity == "N")
	var mage := Run.CATALOG.heroes.find_custom(func(hero): return hero["class"] == "Mage" and hero.rarity == "N")
	for slot in run.capacity:
		run.army[slot] = Run.new_recruit(knight)
	run.army.append(Run.new_recruit(mage))
	var screen := make_screen(run)
	await process_frame
	for id in ["welcome", "summon", "formation", "battle", "shop"]:
		screen.tutorial.resolve(id, true)
	screen.refresh()
	check(screen.guide.current.id == "capacity", "Live reserve overflow takes priority")
	screen._pick(0)
	screen._choose_absorption()
	screen._pick(run.capacity)
	check(not screen.guide.visible and "imprint" in player.tutorial.encountered and run.overflow() == 1,
		"An eligible imprint is remembered without covering its confirmation")
	var confirm := button(screen.overlay, "Absorb source")
	check(confirm != null, "Absorption controls remain actionable")
	if confirm != null:
		confirm.pressed.emit()
	check(run.overflow() == 0 and "capacity" in player.tutorial.completed and "absorb" in player.tutorial.completed
		and "imprint" in player.tutorial.completed, "A confirmed absorption advances capacity, absorption, and imprint lessons")
	run.army[0].xp = Run.Growth.xp_at(5)
	screen._pick(0)
	check(not screen.guide.visible and "promotion" in player.tutorial.encountered
		and is_instance_valid(screen.overlay), "Eligible promotion shows its ordinary choice dialog first")
	if is_instance_valid(screen.overlay):
		screen._commit_promotion(run.unit_key(0), 0, 0)
	check("promotion" in player.tutorial.completed and run.army[0].promotions == [0], "Choosing a promotion completes its lesson")
	screen.queue_free()
	await process_frame

func make_screen(run: Run) -> Control:
	var screen := Screen.instantiate()
	screen.profile = run.profile
	screen.run = run
	root.add_child(screen)
	return screen

func button(parent: Control, text: String) -> Button:
	if not is_instance_valid(parent):
		return null
	for node: Button in parent.find_children("*", "Button", true, false):
		if node.text == text:
			return node
	return null

func tap(control: Control) -> void:
	if control == null:
		check(false, "Touch target is present")
		return
	var position := root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size * 0.5))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.window_id = root.get_window_id()
		event.position = position
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
