extends SceneTree

const Run := preload("res://game/progression/campaign_run.gd")
const Screen := preload("res://game/screens/campaign_screen.tscn")
const Battle := preload("res://game/progression/auto_battle.gd")
const Art := preload("res://game/components/visual_assets.gd")
const Research := Run.Profile.Research
var failures := 0
var captures := OS.get_environment("RUNE_ICON_SCREENSHOTS")

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	root.size = Vector2i(1600, 900)
	_coverage()
	_combat()
	var profile := Run.Profile.new("")
	profile.crystals = 40
	var run := Run.new(profile, "", false)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = profile
	root.add_child(screen)
	screen.tutorial.skip_all()
	await _research(screen)
	screen._close()
	run.start_campaign("whispering_forest", "Easy", true)
	screen._resume_campaign()
	await _shop_and_cores(screen)
	screen.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.25).timeout
	print("Phase 8.3B.6: %d failures" % failures)
	quit(failures)

func _coverage() -> void:
	var groups := {"shop": Run.Shop.DATA.relics, "research": Research.DATA.nodes, "cores": Run.Cores.DEFINITIONS}
	var unique := {}
	var pixel_bytes := 0
	for group: String in groups:
		var mapping: Dictionary = Art.APPROVED_ICONS[group]
		check(mapping.size() == groups[group].size(), group + " mapping matches dataset size")
		for id: String in groups[group]:
			var icon := Art.approved_icon(group, id)
			check(icon != null, "Valid icon resource for " + id)
			if icon == null:
				continue
			check(icon == Art.approved_icon(group, id), "Repeated lookup reuses " + id)
			if not unique.has(icon.resource_path):
				var pixels := icon.get_image()
				check(pixels != null and not pixels.is_empty(), "Decoded texture for " + id)
				pixel_bytes += pixels.get_data().size()
				unique[icon.resource_path] = true
		print("%s: %d assignments" % [group, mapping.size()])
	check(unique.size() == 201, "201 distinct loaded texture paths")
	print("Unique textures: %d, decoded pixel bytes: %d" % [unique.size(), pixel_bytes])

func _combat() -> void:
	var run := Run.new(Run.Profile.new(""), "", false)
	run.start_campaign("whispering_forest", "Easy", true)
	run.shop.state.slots[0] = {"id": "wooden_watchtower", "level": 1, "invested": 5}
	run.shop.state.slots[1] = {"id": "guardian_golem", "level": 1, "position": [0.4, 0.4]}
	run.shop.state.slots[2] = {"id": "guardian_totem", "level": 1, "position": [0.5, 0.6]}
	check(run.mount_watchtower(run.unit_key(1)), "Starting Archer mounts")
	var joker := Run.Cores.WILD
	var spun := run._spin_transaction([joker, joker, joker, "Tank", "Healer", "Archer", "Archer", "Mage", "Tank"], -1)
	check(spun.get("summons", []).any(func(reward): return reward["class"] == Run.Jester.CLASS),
		"Paid Joker line recruits a Jester in the tower fixture")
	var battle := Battle.new(run)
	var knight := battle.units[0]
	var archer := battle.units[1]
	var enemy: Dictionary = battle.units.back()
	var golem: Dictionary = battle.tactical.structure("guardian_golem")
	var totem: Dictionary = battle.tactical.structure("guardian_totem")
	# Model a target-selection record without actor fields, as in the report.
	golem.erase("friendly")
	enemy.position = golem.position
	check(not battle.tactical.occupies_tower(golem), "Partial structure is never the tower occupant")
	check(battle.tactical.enemy_target(enemy, archer) == golem, "Retargeting the mounted Archer handles a partial structure")
	check(battle.tactical.enemy_target(enemy, knight) == golem, "Continues scanning structures after choosing one")
	check(not battle.tactical.occupies_tower({}) and not battle.tactical.occupies_tower({"slot": archer.slot})
		and not battle.tactical.occupies_tower({"slot": archer.slot, "friendly": true, "kind": "Jester"}),
		"Empty, unknown and non-Archer entities are ineligible")
	battle._act(enemy, 0.0)
	check(not battle.tactical.occupies_tower(totem) and battle.tactical.occupies_tower(archer),
		"Archer-only tower occupancy remains intact")

func _research(screen: Control) -> void:
	screen._research()
	var panel = screen.permanent_research
	panel.buy.pressed.emit()
	check(screen.profile.research_level(Research.ROOT) == 1, "Awakening purchases through the actual panel")
	check(panel.node_reward_icon.texture == Art.approved_icon("research", Research.ROOT), "Research details show the selected icon")
	var map: Control = panel.map
	var start: Vector2 = map.offset
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(400, 320)
	map._gui_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(450, 355)
	map._gui_input(motion)
	press.position = motion.position
	press.pressed = false
	map._gui_input(press)
	check(map.offset != start, "Constellation pans through the drag handler")
	var zoom: float = map.zoom
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = map.size * 0.5
	map._gui_input(wheel)
	check(map.zoom > zoom, "Constellation zooms through the wheel handler")
	for id: String in Research.DATA.nodes:
		if Research.DATA.nodes[id].branch == "army":
			screen.profile.research_ledger[id] = [Research.cost(id)]
	panel._filter("army")
	await _capture("research")

func _shop_and_cores(screen: Control) -> void:
	var run: Run = screen.run
	run.shop.state.essence = 50
	run.shop.state.stock = [{"id": "aegis_charm", "sold": false}, {"id": "decoy_dummy", "sold": false},
		{"id": "reinforced_barricade", "sold": false}]
	screen.relic_shop_panel.show_shop()
	await _capture("shop")
	var buy := screen.overlay.find_child("RelicOffer0", true, false) as Button
	check(buy != null and not buy.disabled, "Aegis offer is available")
	if buy != null:
		buy.pressed.emit()
	var equipped: Button = screen.relic_shop_panel.relic_buttons[0]
	check(run.shop.level("aegis_charm") == 1 and equipped.icon == Art.approved_icon("shop", "aegis_charm"),
		"Purchase equips the approved Tactical Skill icon")
	screen._close()
	run.cores.state.offer = ["tricksters_note", "golden", "joker_seed"]
	run.cores.state.milestone = 5
	screen.core_panel.show_offer()
	await _capture("cores")
	var choose := screen.overlay.find_child("Offertricksters_note", true, false) as Button
	check(choose != null, "Trickster's Note is selectable on the offer card")
	if choose != null:
		choose.pressed.emit()
	check(run.cores.equipped("tricksters_note") and screen.core_panel.sockets[0].icon == Art.approved_icon("cores", "tricksters_note"),
		"Selection equips the approved Trickster's Note icon")
	screen.relic_shop_panel._inspect(0)
	check(screen.context_tooltip.icon.texture == equipped.icon, "Tactical details use the equipped icon")
	await _capture("equipped")

func _capture(name: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(captures.path_join(name + ".png")) == OK,
		"Capture " + name)
