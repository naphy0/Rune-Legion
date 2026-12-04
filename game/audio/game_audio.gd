extends Node

const Access := preload("res://game/developer/access.gd")
const CUES := preload("res://game/audio/cues.json").data
const DEFAULTS := {"Master": 1.0, "Music": 0.6, "SFX": 0.8}
const SETTINGS := "user://audio_settings.cfg"
const COMBAT_LIMIT := 4
const FADE := 0.35

static var instance: Node

var volumes := DEFAULTS.duplicate()
var muted := false
var music_key := ""
var music_players: Array[AudioStreamPlayer] = []
var effects: Array[AudioStreamPlayer] = []
var combat: Array[AudioStreamPlayer] = []
var preview: AudioStreamPlayer
var cache := {}
var music_index := 0
var transition: Tween
var last_combat := {}
var backgrounded := false
var combat_paused := false
var has_recordings := false
var combat_generation := 0
var closing := false

func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(request_quit)
	has_recordings = DirAccess.dir_exists_absolute("res://assets/audio") or (
		Access.available() and DirAccess.dir_exists_absolute("user://audio_pack"))
	for i in 2:
		music_players.append(_player("Music"))
	for i in 6:
		effects.append(_player("SFX"))
	for i in COMBAT_LIMIT:
		combat.append(_player("SFX"))
	preview = _player("SFX")
	preview.finished.connect(stop_preview)
	load_preferences()

func _player(bus: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player

func load_preferences() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS)
	for bus: String in DEFAULTS:
		var value: Variant = config.get_value("audio", bus, DEFAULTS[bus])
		volumes[bus] = clampf(float(value), 0.0, 1.0) if (value is float or value is int) and is_finite(value) else DEFAULTS[bus]
	muted = config.get_value("audio", "muted", false) == true
	_apply_preferences()

func _apply_preferences() -> void:
	for bus: String in volumes:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, volumes[bus])))
		AudioServer.set_bus_mute(index, volumes[bus] == 0.0 or (bus == "Master" and muted))

func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_preferences()

func set_muted(value: bool) -> void:
	muted = value
	_apply_preferences()

func restore_defaults() -> Error:
	volumes = DEFAULTS.duplicate()
	muted = false
	_apply_preferences()
	return save_preferences()

func save_preferences() -> Error:
	var config := ConfigFile.new()
	for bus: String in volumes:
		config.set_value("audio", bus, volumes[bus])
	config.set_value("audio", "muted", muted)
	return config.save(SETTINGS)

func stream(cue: String) -> AudioStreamOggVorbis:
	if cue not in CUES:
		return null
	if not cache.has(cue):
		var approved := "res://assets/audio/" + cue
		var local := "user://audio_pack/" + cue
		var recording: AudioStreamOggVorbis
		if ResourceLoader.exists(approved):
			recording = load(approved)
		elif Access.available() and FileAccess.file_exists(local):
			recording = AudioStreamOggVorbis.load_from_file(local)
		cache[cue] = recording
	return cache[cue]

func music(key: String) -> void:
	if closing or key == music_key:
		return
	music_key = key
	if transition != null:
		transition.kill()
	var previous := music_players[music_index]
	music_index = 1 - music_index
	var next := music_players[music_index]
	_release_player(next)
	var recording := stream("music/" + key + ".ogg")
	var outcome := key in ["victory", "defeat"]
	if recording == null and not previous.playing:
		return
	transition = create_tween()
	if outcome or recording == null:
		if previous.playing:
			transition.tween_property(previous, "volume_db", -45.0, FADE)
			transition.tween_callback(_release_player.bind(previous))
		if recording != null:
			transition.tween_callback(_play_music.bind(next, recording, false, 0.0))
	else:
		_play_music(next, recording, true, -38.0)
		transition.set_parallel()
		transition.tween_property(next, "volume_db", 0.0, FADE)
		if previous.playing:
			transition.tween_property(previous, "volume_db", -45.0, FADE)
			transition.chain().tween_callback(_release_player.bind(previous))

func _play_music(player: AudioStreamPlayer, recording: AudioStreamOggVorbis, loop: bool, db: float) -> void:
	player.stream = recording
	recording.loop = loop
	player.volume_db = db
	player.play()
	player.stream_paused = backgrounded or preview.playing

func sfx(key: String, in_combat := false) -> void:
	if closing or backgrounded or muted or (in_combat and combat_paused):
		return
	var bank := combat if in_combat else effects
	var index := bank.find_custom(func(player): return not player.playing)
	if index < 0:
		return
	if in_combat:
		var now := Time.get_ticks_msec()
		if now - int(last_combat.get(key, -1000)) < 95:
			return
		last_combat[key] = now
	var recording := stream("sfx/" + key + ".ogg")
	if recording == null:
		return
	var player: AudioStreamPlayer = bank[index]
	player.stream = recording
	player.volume_db = -8.0 if in_combat else -3.0
	player.play()
	player.stream_paused = false

func preview_cue(cue: String) -> bool:
	if closing or not Access.available():
		return false
	var recording := stream(cue)
	if recording == null:
		return false
	preview.stop()
	# Separate loop policy from the gameplay stream using the same compressed packets.
	preview.stream = recording.duplicate()
	preview.stream.loop = false
	preview.bus = "Music" if cue.begins_with("music/") else "SFX"
	preview.play()
	preview.stream_paused = backgrounded
	for player in music_players:
		player.stream_paused = true
	return true

func stop_preview() -> void:
	_release_player(preview)
	for player in music_players:
		player.stream_paused = backgrounded

func finish_combat(cue: String, wait: float) -> void:
	var generation := combat_generation
	await get_tree().create_timer(maxf(0.0, wait)).timeout
	if generation == combat_generation:
		sfx(cue, true)

func stop_combat() -> void:
	combat_generation += 1
	for player in combat:
		_release_player(player)
	last_combat.clear()
	pause_combat(false)

func active_counts() -> Vector3i:
	return Vector3i(music_players.filter(func(p): return p.playing).size(),
		effects.filter(func(p): return p.playing).size() + combat.filter(func(p): return p.playing).size(),
		int(preview.playing))

func pause_combat(paused: bool) -> void:
	combat_paused = paused
	for player in combat:
		player.stream_paused = paused or backgrounded

func _notification(what: int) -> void:
	if preview == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		backgrounded = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		backgrounded = false
	else:
		return
	if transition != null and transition.is_valid():
		if backgrounded:
			transition.pause()
		else:
			transition.play()
	for player in music_players:
		player.stream_paused = backgrounded or preview.playing
	for player in effects:
		player.stream_paused = backgrounded
	pause_combat(combat_paused)
	preview.stream_paused = backgrounded


func _release_player(player: AudioStreamPlayer) -> void:
	player.stop()
	player.stream = null

func stop_all() -> void:
	combat_generation += 1
	if transition != null:
		transition.kill()
	for player: AudioStreamPlayer in music_players + effects + combat + [preview]:
		if is_instance_valid(player):
			_release_player(player)

func request_quit() -> void:
	if closing:
		return
	closing = true
	stop_all()
	# Give the audio server a mix cycle to release its Ogg playback references.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()

func _exit_tree() -> void:
	stop_all()
	cache.clear()
	instance = null
