extends SceneTree

const Battle := preload("res://game/progression/auto_battle.gd")
const Field := preload("res://game/screens/campaign_field.gd")
const Settings := preload("res://game/components/visual_settings.gd")
const DT := 1.0 / 60.0

class ObservedField extends Field:
	var rings := 0
	var decorations := 0

	func _draw() -> void:
		rings = 0
		decorations = 0
		super._draw()

	func _draw_warning(warning: Dictionary) -> void:
		rings += 1
		super._draw_warning(warning)

	func _draw_added_clip(id: String, position: Vector2, ms: float, angle := 0.0,
			width := 0.0, emphasis := 1.0, opacity := 1.0) -> bool:
		var drawn := super._draw_added_clip(id, position, ms, angle, width, emphasis, opacity)
		if drawn and id == "sorcerer_warning":
			decorations += 1
		return drawn

var failures := 0
var baseline := "--baseline" in OS.get_cmdline_user_args()
var field: ObservedField
var run: Battle.Run

func _initialize() -> void:
	call_deferred("_verify")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func fixture(boss := false, caster_ability := true) -> Battle:
	var battle := Battle.new(run, true)
	battle.rng.seed = 6
	var ally := battle.units[0]
	var other := battle.units[1]
	ally.position = Vector2(500, 340)
	other.position = Vector2(260, 340)
	for unit: Dictionary in [ally, other]:
		unit.cooldown = 99.0
		unit.motion = 0.0
	var id := "sorcerer" if caster_ability else "warrior"
	var caster := battle._enemy(Battle.Run.Campaign.DATA.archetypes[id], 0, Vector2(570, 340),
		500.0, 30.0, 0.0, 1, boss, false, id)
	caster.cooldown = 99.0 if caster_ability else 0.0
	caster.ability_due = 0.0
	caster.motion = 0.0
	battle.units.assign([ally, other, caster])
	field.battle = battle
	return battle

func render() -> void:
	field.queue_redraw()
	await RenderingServer.frame_post_draw

func tick_until(battle: Battle, time: float, ticks_per_frame := 1) -> void:
	while battle.elapsed < time and not battle.finished:
		for tick in ticks_per_frame:
			battle.advance(DT)
			if battle.elapsed >= time or battle.finished:
				break

func _verify() -> void:
	var data_root := OS.get_environment("XDG_DATA_HOME").simplify_path()
	var user_root := ProjectSettings.globalize_path("user://").simplify_path()
	if data_root.is_empty() or not user_root.begins_with(data_root + "/") or DisplayServer.get_name() == "headless":
		printerr("BLOCKED: rendered display and disposable XDG_DATA_HOME required")
		quit(2)
		return
	print("Disposable fixture path ", user_root)
	root.size = Vector2i(1320, 760)
	Settings.quality = 1
	Settings.reduced = false
	run = Battle.Run.new(Battle.Run.Profile.new(""), "", false)
	assert(run.start_campaign("whispering_forest", "Easy", true))
	field = ObservedField.new()
	field.size = Vector2(1240, 670)
	field.run = run
	root.add_child(field)

	var normal := fixture()
	normal.advance(DT)
	var due: float = normal.units[2].ability_warning.due
	await render()
	check(normal.ability_events.size() == 1 and field.rings == 1 and field.decorations == 1, "One normal warning renders at queue")
	var normal_hp: float = normal.units[0].hp
	tick_until(normal, due - DT * 1.5)
	check(normal.units[0].hp == normal_hp and normal.units[2].get("ability_uses", 0) == 0, "No pre-due damage or release")
	tick_until(normal, due)
	var normal_damage: float = normal_hp - normal.units[0].hp
	await render()
	check(normal_damage > 0.0 and normal.units[2].ability_uses == 1 and normal.elapsed < due + DT,
		"Normal release occurs on the due tick and applies damage once")
	if not baseline:
		check(field.rings == 0 and normal.ability_events.is_empty(), "Normal resolution removes warning on the same tick")

	var battle := fixture()
	battle.advance(DT)
	var caster := battle.units[2]
	var original: Dictionary = caster.ability_warning.duplicate()
	var target := battle.units[0]
	var other := battle.units[1]
	var hp: float = target.hp
	var other_hp: float = other.hp
	# Move the original target within the locked radius, but across its edge from the other ally.
	tick_until(battle, original.due - DT * 2)
	battle.tactical._freeze_frontline(battle)
	var thaw: float = caster.freeze_until
	check(is_equal_approx(thaw - battle.elapsed, 1.0), "Real Frozen Scepter path applies the ordinary freeze duration")
	target.position = Vector2(615, 340)
	tick_until(battle, original.due + 0.5, 3)
	var held_at := battle.elapsed
	await render()
	if baseline:
		check(caster.has("ability_warning") and battle.ability_events.is_empty() and field.rings == 0,
			"REPRODUCED: old expiry removes the rendered warning while the frozen cast is still pending")
	else:
		check(battle.ability_events.size() == 1 and field.rings == 1 and field.decorations == 1,
			"Exactly one warning and its existing decoration render past the old expiry")
		Settings.reduced = true
		await render()
		check(field.rings == 1 and field.decorations == 0 and battle.elapsed == held_at,
			"Reduced effects keeps the mandatory warning during a render-only pause")
		Settings.reduced = false
	check(caster.ability_warning == original and original.point == Vector2(500, 340) and original.radius == 145.0
		and target.hp == hp and other.hp == other_hp, "Pending payload, locked footprint and both HP values survive the freeze")
	print("Timeline: due=%.4f held=%.4f thaw=%.4f" % [original.due, held_at, thaw])
	tick_until(battle, thaw, 3)
	await render()
	check(caster.get("ability_uses", 0) == 1 and not caster.has("ability_warning")
		and is_equal_approx(hp - target.hp, normal_damage) and other.hp == other_hp
		and caster.visual_cast_at >= thaw and caster.visual_cast_at < thaw + DT,
		"Thaw releases once on the first eligible tick with unchanged damage and footprint")
	print("Release=%.4f damage=%.4f point=%s radius=%.1f" % [caster.visual_cast_at, hp - target.hp, original.point, original.radius])
	check(field.rings == 0 and battle.ability_events.is_empty(), "Delayed release leaves no orphan warning")

	if not baseline:
		var boss := fixture(true)
		boss.advance(DT)
		var boss_caster := boss.units[2]
		tick_until(boss, boss_caster.ability_warning.due - DT * 2)
		boss.tactical._freeze_frontline(boss)
		check(is_equal_approx(boss_caster.freeze_until - boss.elapsed, 0.25), "Boss freeze resistance is unchanged")
		tick_until(boss, boss_caster.ability_warning.due + DT)
		await render()
		check(field.rings == 1 and boss_caster.get("ability_uses", 0) == 0, "Short boss freeze retains one overdue warning")
		tick_until(boss, boss_caster.freeze_until)
		await render()
		check(field.rings == 0 and boss_caster.ability_uses == 1, "Boss thaw resolves and clears the warning")
		var killed := fixture()
		killed.advance(DT)
		var dead := killed.units[2]
		var escort := killed._enemy(Battle.Run.Campaign.DATA.archetypes.warrior, 1, Vector2(950, 500),
			500.0, 0.0, 0.0, 1)
		killed.units.append(escort)
		killed._damage(dead, dead.hp * 100.0)
		killed.advance(DT)
		await render()
		check(not killed.finished and field.rings == 0 and dead.get("ability_uses", 0) == 0,
			"Caster death clears its warning during an ongoing battle")
		var necromancer := killed._enemy(Battle.Run.Campaign.DATA.archetypes.necromancer, 2, Vector2(925, 500),
			500.0, 0.0, 0.0, 1, false, false, "necromancer")
		necromancer.ability_due = 0.0
		necromancer.cooldown = 99.0
		killed.units.append(necromancer)
		killed.advance(DT)
		var revive_due: float = necromancer.ability_warning.due
		dead.freeze_until = revive_due + 0.2
		tick_until(killed, revive_due)
		await render()
		check(dead.hp > 0.0 and dead.has("ability_warning") and field.rings == 1
			and is_same(killed.ability_events[0].unit, dead),
			"Revival restores one marker for the still-pending payload and clears the revive warning")
		tick_until(killed, dead.freeze_until)
		await render()
		check(dead.ability_uses == 1 and field.rings == 0, "A revived caster resolves its original attack only once")
		var canceled := fixture()
		canceled.advance(DT)
		canceled.units[2].erase("ability_warning")
		canceled.units[2].ability_due = INF
		canceled.advance(DT)
		await render()
		check(field.rings == 0 and canceled.units[2].get("ability_uses", 0) == 0,
			"An explicitly canceled payload clears without casting")
		var ended := fixture()
		ended.advance(DT)
		ended.units[0].hp = 0.0
		ended.units[1].hp = 0.0
		ended.advance(DT)
		await render()
		check(ended.finished and field.rings == 0 and ended.ability_events.is_empty(), "Battle termination clears unresolved warnings")
		var ordinary := fixture(false, false)
		var starting_hp: float = ordinary.units[0].hp
		ordinary.units[2].position.x = 540.0
		ordinary.advance(DT)
		await render()
		check(ordinary.units[0].hp < starting_hp and field.rings == 0, "Ordinary weapon attacks deal damage without ability warnings")

	print("Assignment 06 ", "baseline reproduction" if baseline else "candidate", ": ", "PASS" if failures == 0 else "FAIL")
	quit(int(failures > 0))
