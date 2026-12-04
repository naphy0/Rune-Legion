extends RefCounted

const LIMIT := 40
const LIFETIME := 0.9
const COLORS := [Color("#ffffff"), Color("#ffe170"), Color("#ff858b"), Color("#a1ffb8"), Color("#8eeaff")]
enum Kind { DAMAGE, CRITICAL, RECEIVED, HEAL, BLOCKED }

var entries: Array[Dictionary] = []
var cursor := 0

func _init() -> void:
	for index in LIMIT:
		entries.append({"position": Vector2.ZERO, "at": -INF, "kind": Kind.DAMAGE, "text": "", "offset": 0.0, "lane": 0})

func record(unit: Dictionary, value: float, kind: Kind, impact: float) -> void:
	var position: Vector2 = unit.position
	var lane := 0
	for previous in entries:
		if absf(float(previous.at) - impact) < 0.24 and position.distance_squared_to(previous.position) < 1600.0:
			lane = maxi(lane, int(previous.lane) + 1)
	var entry := entries[cursor]
	entry.position = position
	entry.at = impact
	entry.kind = kind
	entry.text = ("+" if kind == Kind.HEAL else "") + str(roundi(value))
	entry.offset = float(cursor % 5 - 2) * 18.0
	entry.lane = lane % 4
	cursor = (cursor + 1) % LIMIT

func time_remaining(time: float) -> float:
	var remaining := 0.0
	for entry in entries:
		remaining = maxf(remaining, entry.at + LIFETIME - time)
	return remaining
