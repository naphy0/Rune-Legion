extends RefCounted

const LESSONS: Array = preload("res://game/data/tutorial_lessons.json").data
const ABSORPTION_LESSON := "absorb_drag_v2"
const WATCHTOWER_LESSON := "mount_watchtower"
const SPEED_LESSON := "speed_unlock"
const CONTEXTUAL_LESSONS := [WATCHTOWER_LESSON, SPEED_LESSON]
const LEGACY_LESSONS := ["welcome", "summon", "formation", "nudge", "battle", "absorb", "capacity", "core", "shop", "upgrade", "relic", "promotion", "imprint", "crystals", "research_tree"]
const Profile := preload("res://game/progression/profile.gd")

var profile: Profile
var had_campaign: bool

func _init(player: Profile, existing_campaign: bool) -> void:
	profile = player
	had_campaign = existing_campaign
	if profile.tutorial.is_empty():
		var skipped := ids().filter(func(id): return id not in CONTEXTUAL_LESSONS) if existing_campaign else []
		profile.save_tutorial({
			"completed": [], "skipped": skipped, "encountered": [], "skip_all": existing_campaign
		})

static func ids() -> Array:
	return LESSONS.map(func(lesson): return lesson.id)

func is_done(id: String) -> bool:
	if id == ABSORPTION_LESSON and _skipped_old_course():
		return true
	return id in profile.tutorial.get("completed", []) or id in profile.tutorial.get("skipped", [])

func _skipped_old_course() -> bool:
	var progress := profile.tutorial
	if progress.has("skip_all"):
		return progress.skip_all == true
	# Prior saves recorded Skip All by resolving every remaining lesson.
	var skipped: Array = progress.get("skipped", []).filter(func(id): return id not in CONTEXTUAL_LESSONS)
	var resolved: Array = progress.get("completed", []) + skipped
	for id: String in CONTEXTUAL_LESSONS:
		resolved.erase(id)
	var phase_67 := ids().filter(func(id): return id != ABSORPTION_LESSON and id not in CONTEXTUAL_LESSONS)
	return not skipped.is_empty() and (phase_67.all(func(id): return id in resolved)
		or (resolved.all(func(id): return id in LEGACY_LESSONS) and LEGACY_LESSONS.all(func(id): return id in resolved)))

func observe(facts: Dictionary) -> void:
	var next := profile.tutorial.duplicate(true)
	if next.is_empty():
		return
	var changed := false
	for lesson: Dictionary in LESSONS:
		if lesson.get("remember", false) and facts.get(lesson.trigger, false) and not is_done(lesson.id) and lesson.id not in next.encountered:
			next.encountered.append(lesson.id)
			changed = true
	if changed:
		profile.save_tutorial(next)

func next_lesson(facts: Dictionary) -> Dictionary:
	var best := {}
	if not facts.get("safe", false) or profile.tutorial.is_empty():
		return best
	for lesson: Dictionary in LESSONS:
		if lesson.get("obsolete", false) or lesson.get("reference", false) or is_done(lesson.id) or not lesson.get("after", []).all(is_done):
			continue
		if not facts.get(lesson.trigger, false):
			continue
		if best.is_empty() or lesson.priority < best.priority:
			best = lesson
	return best

func starter_opening_available() -> bool:
	return not had_campaign and not profile.tutorial.get("campaign_started", false) \
		and "campaign_select" not in profile.tutorial.get("completed", [])

func event(action: String) -> void:
	if action == "choose_campaign":
		had_campaign = true
		var next := profile.tutorial.duplicate(true)
		if not next.is_empty():
			next.campaign_started = true
			if not is_done("campaign_select"):
				next.completed.append("campaign_select")
			profile.save_tutorial(next)
		return
	for lesson: Dictionary in LESSONS:
		if lesson.get("action") == action:
			resolve(lesson.id, false)
			return

func resolve(id: String, skipped: bool) -> bool:
	if profile.tutorial.is_empty() or id not in ids() or is_done(id):
		return false
	var next := profile.tutorial.duplicate(true)
	next["skipped" if skipped else "completed"].append(id)
	return profile.save_tutorial(next)

func skip_all() -> bool:
	if profile.tutorial.is_empty():
		return false
	var next := profile.tutorial.duplicate(true)
	next.skip_all = true
	next.skipped = ids().filter(func(id): return id not in next.completed)
	return profile.save_tutorial(next)

func replay() -> bool:
	return profile.save_tutorial({
		"completed": [], "skipped": [], "encountered": [], "skip_all": false,
		"campaign_started": not starter_opening_available()
	})
