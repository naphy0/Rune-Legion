extends SceneTree

const Art := preload("res://game/components/assignment4_art.gd")
const Fx := preload("res://game/components/assignment4_effects.gd")
const Menu := preload("res://game/components/assignment4_menu.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const Battle := preload("res://game/progression/auto_battle.gd")
const TacticalArt := preload("res://game/components/tactical_art.gd")
const Settings := preload("res://game/components/visual_settings.gd")
const FILLS := ["necromancer_revive", "frost_dragon_chilled"]

func _initialize() -> void:
	create_timer(35.0).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run() -> void:
	assert(_assets())
	assert(_hostile())
	assert(_playable())
	assert(_tactical())
	assert(await _menu())
	print("Phase 8.5B: 61 combat clips, 8 menu tracks, projectile bindings, hostile casts, tactical gating, automatic structure assets and cache limits passed")
	quit()

func _assets() -> bool:
	var cache := Art.new()
	var checked := {}
	var start := Time.get_ticks_usec()
	var max_bytes := 0
	assert(Art.COMBAT.size() == 61 and Art.MENU.size() == 8 and Art.STRUCTURES.size() == 4)
	for catalog: Dictionary in [Art.COMBAT, Art.MENU]:
		for id: String in catalog:
			var spec: Dictionary = catalog[id]
			var previous := 0
			for frame: Array in spec.frames:
				assert(frame[1] > previous and Art.frame(spec, previous)[0] == frame[0], id)
				previous = frame[1]
				if not checked.has(frame[0]):
					var image := cache.texture(frame[0])
					assert(image != null and image.get_width() + frame[2] <= spec.canvas[0]
						and image.get_height() + frame[3] <= spec.canvas[1], id)
					checked[frame[0]] = true
					assert(cache.bytes <= Art.BUDGET)
					max_bytes = maxi(max_bytes, cache.bytes)
			assert(previous == spec.ms)
			if spec.loop:
				assert(Art.frame(spec, spec.ms) == spec.frames[0])
			else:
				assert(Art.frame(spec, spec.ms).is_empty())
	for id: String in Art.STRUCTURES:
		var sprite := cache.texture("structures/" + id + "/static.webp")
		assert(sprite != null and Run.FIXED_STRUCTURES.has(id))
	assert(TacticalArt.STRUCTURES.size() == 5 and TacticalArt.VFX.size() == 4)
	for id: String in ["heavy_bowstring", "scatter_lens", "infernal_strike", "guardian_blades"]:
		assert(TacticalArt.shop_icon(id, "").get_width() == 128)
	print("%d unique frames resolved in %.1f ms. Peak cache estimate %.2f MiB RGBA." %
		[checked.size(), (Time.get_ticks_usec() - start) / 1000.0, max_bytes / 1048576.0])
	cache.clear()
	assert(cache.bytes == 0 and cache.textures.is_empty())
	return true

func _hostile() -> bool:
	var run := Run.new(Run.Profile.new(""), "", false)
	assert(run.start_campaign("whispering_forest", "Easy", true))
	var battle := Battle.new(run)
	var ally := battle.units[0]
	var data := Run.Campaign.DATA
	var matched := {}
	for key: String in Fx.HOSTILE:
		var id := key
		var phase := 0
		if key in ["abyssal_emperor_1", "abyssal_emperor_2"]:
			id = "abyssal_emperor"
			phase = int(key.right(1))
		var definition: Dictionary = data.bosses[id] if data.bosses.has(id) else data.archetypes[id]
		var enemy := battle._enemy(definition, 0, ally.position + Vector2(45, 0),
			8000.0, 10.0, 1.0, 1, data.bosses.has(id), false, id)
		if id == "abyssal_emperor":
			enemy.hp = enemy.max_hp * [1.0, 0.6, 0.3][phase]
		var fallen := battle._enemy(data.archetypes.warrior, 1, enemy.position, 100.0, 10.0, 1.0, 1)
		fallen.hp = 0.0
		battle.units.assign([ally, enemy, fallen])
		battle.reinforcements.clear()
		battle.ability_events.clear()
		battle.advanced_fx.events.clear()
		ally.hp = ally.max_hp
		battle.elapsed = 4.0
		battle._enemy_ability(enemy)
		assert(enemy.has("ability_warning") and enemy.ability_warning.phase == phase, id)
		assert(is_equal_approx(enemy.ability_warning.due - battle.elapsed, 0.9))
		assert(battle.advanced_fx.events.is_empty())
		var actual := [Fx.hostile(enemy, Fx.Cue.WARNING, phase)]
		battle.elapsed = enemy.ability_warning.due
		battle._enemy_ability(enemy)
		assert(enemy.ability_uses == 1)
		for event in battle.advanced_fx.events:
			actual.append(event.id)
		var expected: Array = Fx.HOSTILE[key].filter(func(value): return value != "")
		if id == "necromancer":
			expected.append(FILLS[0])
			assert(fallen.hp > 0.0)
		if id == "frost_dragon":
			expected.append(FILLS[1])
			assert(ally.chilled_until > battle.elapsed)
		actual.sort()
		expected.sort()
		assert(actual == expected, str([key, expected, actual]))
		for effect in actual:
			assert(Art.COMBAT.has(effect))
			matched[effect] = true
	assert(matched.size() == 29)
	assert(Fx.arrow({"friendly": false, "art_id": "ranger"}) == "ranger_fletched_arrow")
	assert(Fx.heal({"friendly": false, "art_id": "shaman"}) == "shaman_mending_wisps")
	assert(Fx.arrow({"friendly": true, "kind": "Archer", "display_name": "Storm Ranger"}) == "archer_wind_ribbon")
	assert(Fx.arrow({"friendly": true, "kind": "Archer", "display_name": "Deadeye"}) == "archer_marksman_trail")
	assert(Fx.arrow({"friendly": true, "kind": "Archer", "visual_bow_special": true}) == "archer_opening_nature")
	var archer := battle.units[0]
	archer.kind = "Archer"
	archer.display_name = "Deadeye"
	archer.range = 280.0
	archer.cooldown = 0.0
	battle.units[1].position = archer.position + Vector2(180, 0)
	battle._act(archer, 0.0)
	var shot: Dictionary = battle.effects.back()
	assert(shot.advanced_arrow == "archer_marksman_trail" and shot.impact_delay == battle.CombatAnimation.PROJECTILE_TIME)
	assert(shot.from == archer.position and shot.to == battle.units[1].position)
	return true

func _has_effect(battle: Battle, id: String) -> bool:
	return battle.advanced_fx.events.any(func(event: Dictionary) -> bool: return event.id == id)

func _playable() -> bool:
	var run := Run.new(Run.Profile.new(""), "", false)
	assert(run.start_campaign("whispering_forest", "Easy", true))
	var battle := Battle.new(run)
	var hero := battle.units[0].duplicate(true)
	var foe := battle._enemy(Run.Campaign.DATA.archetypes.warrior, 0, hero.position + Vector2(40, 0), 30000.0, 5.0, 20.0, 1)
	var other := battle._enemy(Run.Campaign.DATA.archetypes.warrior, 1, foe.position + Vector2(10, 10), 30000.0, 5.0, 20.0, 1)
	battle.units.assign([hero, foe, other])
	for fixture in [
		["Knight", "Knight", {"strike": 0.2}, {"forge_edge": 1}, "knight_forge_crest"],
		["Knight", "Royal Guardian", {"push": 80}, {}, "knight_guardian_rebuff"],
		["Mage", "Flamecaller", {"strike": 0.25}, {}, "mage_flamecaller_strike"],
		["Assassin", "Phantom", {"strike": 0.25}, {}, "assassin_phantom_edge"],
		["Assassin", "Assassin", {"pierce": 0.2}, {}, "assassin_pierce_notch"],
		["Tank", "Rune Sentinel", {"push": 80}, {}, "tank_sentinel_quake"],
		["Tank", "Tank", {"push": 90}, {"stone_rebuff": 1}, "tank_stone_rebuff"],
		["Healer", "Healer", {}, {}, "healer_mending_mote"],
		["Healer", "Priestess", {}, {}, "healer_priestess_bloom"],
		["Healer", "Oracle", {}, {}, "healer_oracle_thread"],
	]:
		battle.advanced_fx.events.clear()
		hero.kind = fixture[0]
		hero.display_name = fixture[1]
		hero.modifiers = fixture[2]
		hero.unit_skills = fixture[3]
		hero.cooldown = 0.0
		hero.hp = hero.max_hp * 0.5
		foe.position = hero.position + Vector2(40, 0)
		other.position = foe.position + Vector2(12, 10)
		battle._act(hero, 0.0)
		assert(_has_effect(battle, fixture[4]), str(fixture))
	for fixture in [
		["Knight", "Sword Emperor", {}, "knight_blademaster_chain"],
		["Mage", "Arcanist", {}, "mage_arcanist_chain"],
		["Mage", "Mage", {"echo_thread": 1}, "mage_echo_sigil"],
	]:
		battle.advanced_fx.events.clear()
		hero.kind = fixture[0]
		hero.display_name = fixture[1]
		hero.unit_skills = fixture[2]
		hero.modifiers = {"chain": 0.3}
		assert(battle._chain(hero, foe, foe.position, 20.0))
		assert(_has_effect(battle, fixture[3]), str(fixture))
	battle.advanced_fx.events.clear()
	hero.kind = "Tank"
	hero.display_name = "Iron Guardian"
	hero.modifiers = {"guard": 0.15}
	battle._damage(hero, 5.0, 0.1)
	assert(_has_effect(battle, "tank_iron_guard_cap"))
	assert(battle.advanced_fx.events[0].at == battle.elapsed + 0.1)
	battle.advanced_fx.events.clear()
	hero.kind = "Assassin"
	hero.display_name = "Shadowblade"
	hero.modifiers = {}
	foe.position = hero.position + Vector2(300, 0)
	other.position = foe.position
	battle._act(hero, 1.0 / 60.0)
	assert(_has_effect(battle, "assassin_shadow_step"))
	hero.kind = "Jester"
	for fixture in [
		["Jester", Battle.Jester.CARDS[0], "jester_crimson_deck"],
		["Jester", Battle.Jester.CARDS[1], "jester_violet_deck"],
		["Jester", Battle.Jester.CARDS[2], "jester_golden_deck"],
		["Chaos Harlequin", Battle.Jester.SPECIALS["Chaos Harlequin"], "jester_harlequin_rake"],
		["Phantom Maestro", Battle.Jester.SPECIALS["Phantom Maestro"], "jester_maestro_refrain"],
		["Arcane Showman", Battle.Jester.SPECIALS["Arcane Showman"], "jester_showman_flourish"],
		["Grand Illusionist", Battle.Jester.SPECIALS["Grand Illusionist"], "jester_illusionist_canopy"],
	]:
		battle.advanced_fx.events.clear()
		hero.display_name = fixture[0]
		hero.visual_stage = 0 if fixture[0] == "Jester" else 1
		hero.jester_cast = {"point": foe.position, "card": fixture[1]}
		battle._jester_special(hero)
		assert(_has_effect(battle, fixture[2]), str(fixture))
	return true

func _tactical() -> bool:
	var run := Run.new(Run.Profile.new(""), "", false)
	assert(run.start_campaign("whispering_forest", "Easy", true))
	var battle := Battle.new(run)
	var foe: Dictionary = battle.units.back()
	battle.tactical.levels.merge({"venom_fang": 1, "burning_blade": 1, "frost_trap": 1})
	battle.tactical.on_primary_hit(battle, foe, 50.0, 10.0, false)
	assert(battle.advanced_fx.events.size() == 3)
	battle.tactical.on_primary_hit(battle, foe, 50.0, 10.0, false)
	assert(battle.advanced_fx.events.size() == 3)
	battle.relics.emit(battle, "slow", foe.position, foe.position, "", 0.0, 0.0, 0, true)
	assert(battle.advanced_fx.events.size() == 3)
	battle.relics.meteor_hit(battle, foe.position, 120.0, 0.1, true)
	battle.relics.emit(battle, "ricochet", foe.position - Vector2(60, 0), foe.position, "", 0.0, 0.0, 0, true)
	assert(battle.advanced_fx.events.size() == 5)
	battle.advanced_fx.prune(5.0)
	assert(battle.advanced_fx.events.is_empty())
	return true

func _menu() -> bool:
	var quality := Settings.quality
	Settings.quality = 1
	var menu := Menu.new()
	menu.size = Vector2(1920, 1080)
	root.add_child(menu)
	menu.clock = 5.95
	menu._process(0.1)
	assert(is_equal_approx(menu.clock, 0.05))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(not menu.cache.textures.is_empty())
	menu.cache.texture(Art.MENU[Art.MENU_LAYOUT.order[0]].frames[0][0])
	root.remove_child(menu)
	assert(menu.cache.textures.is_empty())
	menu.free()
	Settings.quality = quality
	return true
