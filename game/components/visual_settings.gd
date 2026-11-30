extends RefCounted

const PATH := "user://legion_visuals.cfg"

static var quality := 1
static var reduced := false
static var battle_speed := 1

static func restore() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		quality = clampi(int(config.get_value("visuals", "quality", 1)), 0, 1)
		reduced = config.get_value("visuals", "reduced_effects", false) == true
		battle_speed = clampi(int(config.get_value("battle", "speed", 1)), 1, 3)

static func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("visuals", "quality", quality)
	config.set_value("visuals", "reduced_effects", reduced)
	config.set_value("battle", "speed", battle_speed)
	return config.save(PATH)

static func decorative() -> bool:
	return quality > 0 and not reduced
