extends SceneTree

const Battle := preload("res://game/progression/auto_battle.gd")
const Motion := preload("res://game/components/combat_animation.gd")
const Run := preload("res://game/progression/campaign_run.gd")
const CLIPS := {"idle": 6, "walk": 8, "normal_attack": 8, "special_attack": 12, "hit": 4}
const PATHS := {
	"Knight": [["Royal Guardian", "Divine Guardian"], ["Rune Blademaster", "Sword Emperor"]],
	"Archer": [["Sharpshooter", "Deadeye"], ["Wind Ranger", "Storm Ranger"]],
}
const RANGER_TIMING := {"idle": 170.0, "walk": 120.0, "normal_attack": 100.0, "special_attack": 120.0, "hit": 160.0}

func _initialize() -> void:
	# Exit with an error if an assertion aborts before the verification completes.
	create_timer(20.0).timeout.connect(func() -> void: quit(1))
	var frames := 0
	var clips := 0
	for kind: String in PATHS:
		for branch in 2:
			for tier in 2:
				var run := Run.new(Run.Profile.new(""), "", false)
				var started := run.start_campaign("whispering_forest", "Easy")
				assert(started)
				run.army[0] = Run.new_recruit(run.pools[kind + ":N"][0])
				run.army[0].absorb_lv = 12
				run.army[0].promotions = [branch] if tier == 0 else [branch, branch]
				var battle := Battle.new(run, true)
				var unit: Dictionary = battle.units[0]
				var appearance: String = PATHS[kind][branch][tier]
				assert(unit.display_name == appearance and unit.visual_stage == tier + 1)
				var actor := Motion.actor_for(unit)
				var sheet := "appearances/%s/%s_%d" % [kind.to_lower(), appearance.to_snake_case(), tier + 2]
				var ranged := kind == "Archer"
				var poses := {"idle": "idle", "walk": "walk", "normal_attack": "ranged" if ranged else "melee",
					"special_attack": "special", "hit": "hit"}
				unit.visual_walk_started = 0.0
				unit.visual_action_at = 0.0
				unit.visual_special_at = 0.0
				unit.visual_hit_at = 0.0
				for clip: String in CLIPS:
					var ms: float = RANGER_TIMING[clip] if ranged and branch == 1 else 1000.0 / (6.0 if clip == "idle" else 12.0)
					var initial := Motion.frame_for(actor, unit, poses[clip], 0.0)
					assert(initial.has("texture"), sheet + "/" + clip)
					var data: Dictionary = Motion.clips[sheet + "/" + clip]
					assert(data.frames.size() == CLIPS[clip])
					assert(data.loop == (clip in ["idle", "walk"]))
					assert(is_equal_approx(data.duration, CLIPS[clip] * ms / 1000.0))
					var foot_sum := 0.0
					for index in CLIPS[clip]:
						var before := Motion.sample(sheet, clip, (index + 0.5) * ms / 1000.0)
						assert(before.has("texture") and before.bounds.has_area())
						assert(data.cache.has(index))
						assert(absf(before.bounds.end.y) < 7.0, "%s/%s frame %d" % [sheet, clip, index + 1])
						foot_sum += before.bounds.end.y
						assert(Motion.clips.size() <= Motion.CLIP_CACHE_LIMIT)
						assert(Motion.sheet_cache_bytes <= Motion.SHEET_CACHE_BUDGET)
						frames += 1
					assert(absf(foot_sum / CLIPS[clip]) < 2.0)
					clips += 1
				assert(Motion.frame_for(actor, unit, "death", 0.0).is_empty())
				verify_combat(run, sheet, ranged)
	assert(clips == 40 and frames == 304)
	print("Phase 7.11: 40 clips, 304 frames, both paths, ground anchors, authored durations, combat event playback and cache limits passed")
	quit()

func verify_combat(run: Run, sheet: String, ranged: bool) -> void:
	var battle := Battle.new(run, true)
	var unit: Dictionary = battle.units[0]
	var enemy: Dictionary = battle.units[1]
	# Keep the first foe alive for both the opening special and a regular attack.
	# Put it within melee range after verifying approach movement.
	enemy.max_hp = 2000.0
	enemy.hp = enemy.max_hp
	battle.advance(1.0 / 60.0)
	assert(Motion.state(unit, battle.elapsed) == "walk")
	enemy.position = Vector2(unit.position) + Vector2(50.0, 0.0)
	var saw_special := false
	var saw_normal := false
	var saw_hit := false
	var saw_windup := false
	for step in 300:
		battle.advance(1.0 / 60.0)
		var time := battle.elapsed
		var pose := Motion.state(unit, time)
		var visual := Motion.frame_for(Motion.actor_for(unit), unit, pose, time)
		assert(visual.has("texture"), pose)
		if Motion.projectile_windup(unit, time):
			assert(unit.visual_release_in > 0.0)
			saw_windup = true
		if is_equal_approx(unit.get("visual_action_at", -INF), time):
			var clip := "special_attack" if pose == "special" else "normal_attack"
			var phase := Motion.BOW_RELEASE + 0.001 / Motion.action_duration(unit) if ranged else 0.0
			assert(visual.texture == Motion.sample(sheet, clip, phase, 1.0).texture)
			if pose == "special":
				saw_special = true
				# Take the target below the Archer's opening threshold. Remove the
				# Knight's strike modifier so its next attack uses the normal clip.
				enemy.hp = minf(enemy.hp, enemy.max_hp * 0.7)
				unit.modifiers.erase("strike")
			else:
				saw_normal = true
		if pose == "hit":
			saw_hit = true
		if saw_special and saw_normal and saw_hit:
			break
	assert(saw_special and saw_normal and saw_hit, "%s special=%s normal=%s hit=%s" % [sheet, saw_special, saw_normal, saw_hit])
	assert(saw_windup or not ranged)
