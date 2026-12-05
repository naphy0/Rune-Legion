extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const Sprites := preload("res://game/components/unit_sprite.gd")
const Art := Sprites.Art
const Visuals := preload("res://game/components/visual_settings.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_assets()
	await _interface()
	print("Phase 6 visuals: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)

func _assets() -> void:
	for kind: String in Sprites.CLASSES:
		var key := kind.to_lower()
		var sprite := Sprites.icon({"class": kind})
		var portrait := Sprites.portrait(kind)
		check(sprite == Art.texture("chibi", key) and sprite is CompressedTexture2D, kind + " chibi resolves")
		check(portrait == Art.texture("portraits", key) and portrait != sprite and portrait.get_height() > 300, kind + " full-body portrait resolves")
		for rarity: String in Sprites.RARITIES:
			check(Sprites.icon({"class": kind, "rarity": rarity, "role": "Spearman", "level": 50}) == sprite, kind + " shares artwork at " + rarity)
		check(Art.texture("symbols", key) != null, kind + " reel symbol resolves")
	var groups := {
		"environment": Run.Campaign.CHAPTERS + ["sanctum"],
		"cores": Run.Cores.DATA.cores.keys(), "relics": Run.Shop.DATA.relics.keys(),
		"currency": ["gold", "essence", "crystals"],
		"research": Run.Profile.Research.DATA.branches.keys(),
	}
	for category: String in groups:
		for id: String in groups[category]:
			check(Art.texture(category, id) != null, "%s/%s loads" % [category, id])
	for id: String in Run.Campaign.DATA.archetypes.keys() + Run.Campaign.DATA.bosses.keys():
		var actor := Battle.CombatAnimation.enemy_actor(id)
		check(Battle.CombatAnimation.sample(actor, "idle", 0.0).has("texture"), id + " battlefield art loads")
	check(Art.background("missing") == Art.SANCTUM and Sprites.icon({"class": "missing"}) is AtlasTexture,
		"Missing scenery and sprites fall back to bundled art")
	check(Art.texture("cores", "missing") == null, "Missing icon leaves room for the glyph fallback")

func _interface() -> void:
	root.size = Vector2i(960, 540)
	var run := Run.new(Run.Profile.new(""), "", false)
	var screen := Screen.instantiate()
	screen.run = run
	screen.profile = run.profile
	root.add_child(screen)
	await process_frame
	screen._main_menu()
	var campaign := _button(screen.overlay, "Campaign")
	check(campaign != null and _button(screen.overlay, "Continue").disabled, "Main menu and disabled Continue are visible")
	await _tap(campaign)
	check(_button(screen.overlay, "Start campaign") != null, "Simulated landscape touch opens the campaign map")
	for node: Button in screen.overlay.find_children("*", "Button", true, false):
		check(Rect2(Vector2.ZERO, screen.size).encloses(node.get_global_rect()), "Campaign control fits landscape bounds: " + node.text)
	await _tap(_button(screen.overlay, "Start campaign"))
	check(run.chapter_id == "whispering_forest" and run.active, "Touch starts the selected chapter")
	run.spin(["Knight", "Knight", "Knight", "Archer", "Mage", "Assassin", "Healer", "Tank", "Mage"])
	screen._pick(0)
	check(screen.inspection_sprite.texture == Sprites.portrait("Knight"), "Character details show the full-body art")
	screen._main_menu()
	await _tap(_button(screen.overlay, "Continue"))
	check(not is_instance_valid(screen.overlay) and run.active, "Continue restores preparation")
	screen._main_menu()
	await _tap(_button(screen.overlay, "Settings"))
	check(screen.overlay.find_children("*", "CheckButton", true, false).size() == 1, "Reduced effects is available")
	screen._close()
	var outcomes := []
	for quality in [0, 1]:
		Visuals.quality = quality
		run.battle_id = "test"
		run.battle_seed = "491"
		var battle := Battle.new(run)
		while not battle.finished:
			battle.advance(1.0 / 60.0)
		outcomes.append([battle.elapsed, battle.victory, battle.kills, battle.essence_kills, battle.rng.state])
	check(outcomes[0] == outcomes[1], "Visual quality does not alter battle outcomes or RNG")
	screen.queue_free()
	await process_frame

func _button(parent: Control, caption: String) -> Button:
	if not is_instance_valid(parent):
		return null
	for node: Button in parent.find_children("*", "Button", true, false):
		if node.text == caption:
			return node
	return null

func _tap(button: Button) -> void:
	if button == null:
		return
	var position := root.get_final_transform() * (button.get_global_transform_with_canvas() * (button.size * 0.5))
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.window_id = root.get_window_id()
		event.position = position
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
