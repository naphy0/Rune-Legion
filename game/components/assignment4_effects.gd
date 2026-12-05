extends RefCounted

const Art := preload("res://game/components/assignment4_art.gd")
const HOSTILE := {
	"judgment": ["judgment_barrier_seal", "", "judgment_barrier_raise", ""],
	"forest_guardian": ["forest_regrowth_warning", "forest_regrowth", "", "forest_reinforcement_arrival"],
	"cursed_king": ["cursed_king_curse_warning", "cursed_king_curse_impact", "", "cursed_king_summon"],
	"eternal_pharaoh": ["pharaoh_sandstorm_warning", "pharaoh_sandstorm_impact", "pharaoh_barrier", ""],
	"frost_dragon": ["frost_dragon_freeze_warning", "frost_dragon_freeze_impact", "", ""],
	"abyssal_emperor": ["emperor_guard_warning", "", "emperor_guard", ""],
	"abyssal_emperor_1": ["emperor_shockwave_warning", "emperor_shockwave_impact", "", ""],
	"abyssal_emperor_2": ["emperor_fury_warning", "emperor_fury_impact", "", "emperor_thrall_arrival"],
	"necromancer": ["necromancer_warning", "", "", ""],
	"shield_bearer": ["shield_bearer_warning", "", "shield_bearer_barrier", ""],
	"sorcerer": ["sorcerer_warning", "sorcerer_arcane_impact", "", ""],
	"summoner": ["summoner_warning", "", "", "summoner_arrival"],
}
enum Cue { WARNING, RELEASE, BARRIER, ARRIVAL }

const JESTER := {
	"Chaos Harlequin": "jester_harlequin_rake",
	"Phantom Maestro": "jester_maestro_refrain",
	"Arcane Showman": "jester_showman_flourish",
	"Grand Illusionist": "jester_illusionist_canopy",
}

const TACTICAL := {
	"burn": "tactical_burn_application", "poison": "tactical_poison_application",
	"chill": "tactical_chill_application", "meteor": "tactical_meteor_impact",
	"ricochet": "tactical_ricochet_tracer",
}
const LIMIT := 40

var events: Array[Dictionary] = []

static func presentation_duration(id: String) -> float:
	var seconds := float(Art.COMBAT[id].ms) / 1000.0
	if id.ends_with("_impact") or id.begins_with("jester_"):
		return maxf(seconds, 0.65)
	return maxf(seconds, 0.52)

static func hostile(unit: Dictionary, cue: Cue, phase: int) -> String:
	var id: String = unit.get("art_id", "")
	if id == "abyssal_emperor" and phase > 0:
		id += "_%d" % phase
	var mapped: Array = HOSTILE.get(id, [])
	return "" if mapped.is_empty() else mapped[cue]

static func arrow(unit: Dictionary) -> String:
	if not unit.friendly:
		return "ranger_fletched_arrow" if unit.get("art_id") == "ranger" else ""
	if unit.kind != "Archer":
		return ""
	if unit.get("visual_bow_special", false):
		return "archer_opening_nature"
	if unit.display_name in ["Sharpshooter", "Deadeye"]:
		return "archer_marksman_trail"
	if unit.display_name in ["Wind Ranger", "Storm Ranger"]:
		return "archer_wind_ribbon"
	return ""

static func heal(unit: Dictionary) -> String:
	if not unit.friendly:
		return "shaman_mending_wisps" if unit.get("art_id") == "shaman" else ""
	if unit.kind != "Healer":
		return ""
	if unit.display_name in ["Oracle", "Divine Oracle"]:
		return "healer_oracle_thread"
	if unit.display_name in ["Priestess", "High Priestess"]:
		return "healer_priestess_bloom"
	return "healer_mending_mote"

func add(id: String, start: float, point: Vector2, actor := {}, origin := Vector2.INF,
		duration := 0.0, state := "") -> void:
	if id.is_empty():
		return
	if duration <= 0.0:
		duration = presentation_duration(id)
	if not state.is_empty():
		for index in range(events.size() - 1, -1, -1):
			var event: Dictionary = events[index]
			if event.state == state and is_same(event.actor, actor):
				events.remove_at(index)
	if events.size() >= LIMIT:
		events.pop_front()
	events.append({"id": id, "at": start, "until": start + duration, "point": point,
		"actor": actor, "origin": origin, "state": state})

func has_state(actor: Dictionary, state: String, time: float) -> bool:
	for event in events:
		if event.state == state and is_same(event.actor, actor) and time < event.until:
			return true
	return false

func prune(time: float) -> void:
	for index in range(events.size() - 1, -1, -1):
		if events[index].until <= time:
			events.remove_at(index)

func tail(time: float) -> float:
	var remaining := 0.0
	for event in events:
		if event.state.is_empty():
			remaining = maxf(remaining, event.until - time)
	return remaining
