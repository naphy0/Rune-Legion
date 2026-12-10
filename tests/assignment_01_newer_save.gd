extends SceneTree

const Screen := preload("res://game/screens/campaign_screen.tscn")
const Run := preload("res://game/progression/campaign_run.gd")
const Profile := Run.Profile
const Store := Run.Store
const TEMPS := [".tmp", ".recovery.tmp", ".bak.tmp"]

var fixtures: String
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)

func paths(name: String) -> Dictionary:
	var folder := fixtures.path_join(name)
	DirAccess.make_dir_recursive_absolute(folder)
	var active := folder.path_join("active.json")
	return {"folder": folder, "profile": folder.path_join("profile.json"), "active": active,
		"milestone": Run.milestone_path(active), "reset": folder.path_join("profile.json.reset_pending"),
		"abandon": active + ".abandoned"}

func text_file(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "Create fixture " + path)
	if file != null:
		file.store_string(contents)

func write_copy(path: String, data: Dictionary, revision: int, damage := false) -> void:
	var payload: Dictionary = JSON.parse_string(JSON.stringify(data, "", true, true))
	if revision > 0:
		payload._revision = float(revision)
		payload._checksum = "bad checksum" if damage else JSON.stringify(payload, "", true, true).sha256_text()
	check(Store.write(path, payload), "Write synthetic copy " + path)

func manifest(p: Dictionary, phase: String, milestone_only := false) -> Dictionary:
	var names: PackedStringArray = DirAccess.get_files_at(p.folder)
	var result := {}
	var original: String = p.folder.path_join("original")
	if phase == "before":
		DirAccess.make_dir_absolute(original)
	for name in names:
		var path: String = p.folder.path_join(name)
		if milestone_only and not path.begins_with(p.milestone):
			continue
		result[name] = FileAccess.get_sha256(path)
		if phase == "before":
			check(DirAccess.copy_absolute(path, original.path_join(name)) == OK, "Retain original bytes " + name)
	print(p.folder.get_file(), " ", phase, " ", JSON.stringify(result))
	return result

func seed_temps(p: Dictionary) -> void:
	for family in [p.profile, p.active, p.milestone]:
		for suffix in TEMPS:
			text_file(family + suffix, "existing temporary bytes " + suffix)
	for marker in [p.reset, p.abandon]:
		text_file(marker + ".tmp", "existing marker temporary bytes")

func versioned(data: Dictionary, version: Variant) -> Dictionary:
	var copy := data.duplicate(true)
	copy.version = version
	return copy

func profile_for(p: Dictionary) -> Profile:
	return Profile.new(p.profile, p.active)

func protected_cases(profile_data: Dictionary, active_data: Dictionary) -> void:
	for family in ["profile", "active"]:
		var supported := profile_data if family == "profile" else active_data
		var version := Profile.VERSION if family == "profile" else Run.SAVE_VERSION
		var future := versioned(supported, version + 1)
		# Future and supported files exercise both sides of revision sorting, ties,
		# and the automatic writes that legacy migrations would otherwise trigger.
		var cases := [
			["future-only", "", 2, "", -1, false],
			["primary", "", 2, ".bak", 1, false],
			["recovery-tie", ".recovery", 3, "", 3, false],
			["backup-older", ".bak", 1, "", 4, false],
			["legacy-fallback", "", 2, ".bak", 0, true],
		]
		for scenario in cases:
			var p := paths(family + "-" + str(scenario[0]))
			write_copy(p[family] + scenario[1], future, scenario[2])
			if scenario[4] >= 0:
				write_copy(p[family] + scenario[3], versioned(supported, version - 1) if scenario[5] else supported, scenario[4])
			if family == "active":
				write_copy(p.profile, versioned(profile_data, Profile.VERSION - 1), 0)
				if scenario[0] == "backup-older":
					check(Store.write(p.abandon, {"abandoned": true}), "Seed existing abandonment marker")
			else:
				write_copy(p.active, versioned(active_data, Run.SAVE_VERSION - 1), 0)
			seed_temps(p)
			var before := manifest(p, "before")
			for launch in range(2):
				var player := profile_for(p)
				var run := Run.new(player, p.active, true)
				check(player.newer_save and not player.unreadable and not run.unreadable_checkpoint
					and player.notice == Profile.NEWER_SAVE_NOTICE, "Distinct compatibility state on launch %d" % launch)
				check(not run.active and not run.load_run() and not run.start() and not run.start_campaign("endless", "Easy"),
					"No resume or fresh campaign")
				check(not player.grant(50) and not player.save_tutorial({}) and not player.reset() and not run.save()
					and not run.abandon_campaign() and not run.restore_milestone() and not run.decide_milestone(true, true),
					"Mutations refuse across the protected pair")
			check(manifest(p, "after") == before, "All protected family and marker bytes survive " + p.folder)

func compatible_cases(profile_data: Dictionary, active_data: Dictionary) -> void:
	for family in ["profile", "active"]:
		var supported := profile_data if family == "profile" else active_data
		var version := Profile.VERSION if family == "profile" else Run.SAVE_VERSION
		for scenario in ["corrupt-recovery", "bad-checksum", "bad-version", "unusable", "healthy", "empty", "legacy"]:
			var p := paths(family + "-control-" + scenario)
			var target: String = p[family]
			match scenario:
				"corrupt-recovery":
					text_file(target, "{invalid JSON")
					write_copy(target + ".recovery", supported, 3)
					write_copy(target + ".bak", supported, 2)
				"bad-checksum":
					write_copy(target, versioned(supported, version + 1), 9, true)
					write_copy(target + ".bak", supported, 2)
				"bad-version":
					write_copy(target, versioned(supported, version + 1.5), 9)
					write_copy(target + ".bak", supported, 2)
				"unusable":
					text_file(target, "{invalid JSON")
				"healthy":
					write_copy(target, supported, 3)
				"legacy":
					write_copy(target, versioned(supported, version - 1), 0)
			manifest(p, "before")
			var player := profile_for(p)
			var run := Run.new(player, p.active, false)
			var unusable: bool = scenario == "unusable"
			var recovered: bool = scenario in ["corrupt-recovery", "bad-checksum", "bad-version"]
			check(not player.newer_save and (player.unreadable or run.unreadable_checkpoint) == unusable,
				"Recognize compatible vs unreadable " + p.folder)
			if family == "profile":
				check(player.notice.contains("Recovered") == recovered, "Profile recovery notice " + scenario)
				check(player.grant(1) != unusable, "Profile writes only usable or new " + scenario)
			else:
				check(run.recovered_checkpoint == recovered and run.resumed_checkpoint == (not unusable and scenario != "empty"),
					"Run recovery vs fresh state " + scenario)
				check(run.save() != unusable, "Active writes only usable or new " + scenario)
			if scenario == "legacy":
				check(int(Store.read(target).get("version", 0)) == version, "Migrate valid unwrapped legacy " + family)
			manifest(p, "after")

func button_disabled(screen: Control, caption: String) -> bool:
	for button: Button in screen.overlay.find_children("*", "Button", true, false):
		if button.text == caption:
			return button.disabled
	return true

func has_notice(screen: Control) -> bool:
	for label: Label in screen.overlay.find_children("*", "Label", true, false):
		if label.text == Profile.NEWER_SAVE_NOTICE:
			return true
	return false

func open_screen(p: Dictionary) -> Control:
	var screen := Screen.instantiate()
	screen.profile_path = p.profile
	screen.campaign_path = p.active
	root.add_child(screen)
	return screen

func screen_cases(profile_data: Dictionary, active_data: Dictionary) -> void:
	for scenario in ["future-profile", "future-active", "reset-marker", "milestone-reset-marker", "late-change", "late-reset"]:
		var p := paths(scenario)
		write_copy(p.profile, profile_data, 4)
		write_copy(p.active, active_data, 4)
		if scenario == "future-profile":
			write_copy(p.profile + ".bak", versioned(profile_data, Profile.VERSION + 1), 1)
		elif scenario in ["future-active", "reset-marker"]:
			write_copy(p.active + ".recovery", versioned(active_data, Run.SAVE_VERSION + 1), 4)
		if scenario == "milestone-reset-marker":
			write_copy(p.milestone, versioned(active_data, Run.SAVE_VERSION + 1), 1)
		if scenario.ends_with("reset-marker"):
			check(Store.write(p.reset, {"confirmed": true}), "Seed legacy reset marker")
		seed_temps(p)
		var before := {}
		if not scenario.begins_with("late-"):
			before = manifest(p, "before")
		for launch in range(2):
			var screen := open_screen(p)
			await process_frame
			if launch == 0 and scenario.begins_with("late-"):
				check(screen.run.active, "Compatible active model loaded before external change")
				if scenario == "late-reset":
					screen._reset_progress_prompt()
					var phrase := screen.overlay.find_child("ResetPhrase", true, false) as LineEdit
					var confirm := screen.overlay.find_child("ConfirmProgressReset", true, false) as Button
					write_copy(p.active + ".bak", versioned(active_data, Run.SAVE_VERSION + 1), 1)
					before = manifest(p, "before")
					phrase.text = "RESET"
					phrase.text_changed.emit("RESET")
					confirm.pressed.emit()
					check(has_notice(screen), "Reset rechecks after confirmation opens")
				else:
					write_copy(p.active + ".bak", versioned(active_data, Run.SAVE_VERSION + 1), 1)
					before = manifest(p, "before")
					check(not screen.profile.grant(50) and not screen.run.abandon_campaign(),
						"Profile write and abandonment recheck the active family")
			for event in [Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_WM_GO_BACK_REQUEST, Node.NOTIFICATION_WM_CLOSE_REQUEST]:
				screen.notification(event)
			if not screen.progress_reset_pending:
				screen._main_menu()
			check(has_notice(screen) and button_disabled(screen, "Play") and button_disabled(screen, "Continue"),
				"Launch/repeat displays the compatibility notice and blocks progression " + scenario)
			screen.queue_free()
			await process_frame
		check(manifest(p, "after") == before, "Screen and lifecycle preserved all file names and SHA-256 values " + scenario)

func milestone_cases(profile_data: Dictionary, active_data: Dictionary) -> void:
	var p := paths("milestone-future")
	write_copy(p.profile, profile_data, 2)
	var boundary := active_data.duplicate(true)
	boundary.wave = 51
	boundary.highest = 50
	write_copy(p.active, boundary, 4)
	write_copy(p.milestone, boundary, 4)
	var higher := boundary.duplicate(true)
	higher.wave = 101
	higher.highest = 100
	write_copy(p.milestone + ".bak", higher, 3)
	write_copy(p.milestone + ".recovery", versioned(higher, Run.SAVE_VERSION + 1), 1)
	for suffix in TEMPS:
		text_file(p.milestone + suffix, "milestone temporary")
	var before := manifest(p, "before", true)
	var player := profile_for(p)
	var run := Run.new(player, p.active, false)
	check(run.active and run.milestone_pending() and not run.progress_protected(), "Milestone does not block compatible active progress")
	check(run.milestone_protected() and run.saved_milestone().is_empty() and not run.restore_milestone()
		and not run.decide_milestone(true, true), "Future milestone refuses fallback restore and confirmed lower overwrite")
	check(run.decide_milestone(false) and not run.milestone_pending(), "Continue Without Saving advances the active run")
	var screen := open_screen(p)
	await process_frame
	screen._endless_entry()
	check(has_notice(screen), "Endless entry explains the unavailable milestone")
	var before_reset := manifest(p, "before-reset")
	screen._reset_progress_prompt()
	check(has_notice(screen) and screen.overlay.find_child("ConfirmProgressReset", true, false) == null,
		"Reset refuses a protected milestone")
	check(manifest(p, "after-reset") == before_reset, "Reset refusal changes no family")
	screen.queue_free()
	await process_frame
	check(manifest(p, "after", true) == before, "Milestone files remain byte-identical")

	var normal := paths("milestone-compatible")
	write_copy(normal.profile, profile_data, 2)
	write_copy(normal.active, boundary, 4)
	manifest(normal, "before")
	var current := Run.new(profile_for(normal), normal.active, false)
	check(current.decide_milestone(true) and int(current.saved_milestone().get("wave", 0)) == 51, "Save compatible Wave 51")
	var lineage := current.run_id
	var resume := Run.new(profile_for(normal), normal.active, false)
	check(resume.resumed_checkpoint and resume.run_id == lineage and not resume.milestone_pending(), "Healthy resume preserves lineage and decision")
	check(resume.restore_milestone() and resume.run_id != lineage, "Deliberate milestone restore gets a new lineage")
	write_copy(normal.active, boundary, 20)
	var skip := Run.new(profile_for(normal), normal.active, false)
	var milestone := FileAccess.get_sha256(normal.milestone)
	check(skip.decide_milestone(false) and FileAccess.get_sha256(normal.milestone) == milestone, "Compatible skip keeps its milestone")
	manifest(normal, "after")

func reset_and_receipt(profile_data: Dictionary, active_data: Dictionary) -> void:
	var p := paths("legacy-reset")
	write_copy(p.profile, versioned(profile_data, Profile.VERSION - 1), 0)
	write_copy(p.active, active_data, 4)
	check(Store.write(p.reset, {"confirmed": true}), "Seed supported old reset marker")
	manifest(p, "before")
	var screen := open_screen(p)
	await process_frame
	check(not screen.progress_reset_pending and not FileAccess.file_exists(p.reset) and not Store.exists(p.active),
		"Startup finishes supported legacy reset")
	screen.queue_free()
	await process_frame
	manifest(p, "after")

	p = paths("confirmed-reset")
	var premium := profile_data.duplicate(true)
	premium.speed_three_unlocked = true
	write_copy(p.profile, premium, 4)
	write_copy(p.active, active_data, 4)
	write_copy(p.milestone + ".bak", active_data, 3)
	seed_temps(p)
	manifest(p, "before")
	screen = open_screen(p)
	await process_frame
	screen._reset_progress_prompt()
	var phrase := screen.overlay.find_child("ResetPhrase", true, false) as LineEdit
	var confirm := screen.overlay.find_child("ConfirmProgressReset", true, false) as Button
	phrase.text = "RESET"
	phrase.text_changed.emit("RESET")
	confirm.pressed.emit()
	check(not screen.progress_reset_pending and not FileAccess.file_exists(p.reset)
		and not Store.exists(p.active) and not Store.exists(p.milestone)
		and profile_for(p).speed_three_unlocked, "Confirmed supported reset clears run and milestone and preserves entitlement")
	screen.queue_free()
	await process_frame
	manifest(p, "after")

	p = paths("pending-replay")
	write_copy(p.profile, profile_data, 2)
	var pending := active_data.duplicate(true)
	pending.wave = 5
	pending.pending = {"victory": true, "survivors": {}, "kills": 1, "essence_kills": 1, "attempt_id": ""}
	write_copy(p.active, pending, 3)
	manifest(p, "before")
	var player := profile_for(p)
	var run := Run.new(player, p.active, false)
	check(run.resumed_checkpoint and run.pending.is_empty() and player.wave_receipts.has(run.run_id),
		"Startup settles compatible pending outcome and records its receipt")
	var first := player.crystals
	write_copy(p.active, pending, 100)
	player = profile_for(p)
	run = Run.new(player, p.active, false)
	check(run.pending.is_empty() and player.crystals == first, "Replay of the same pending outcome cannot duplicate the receipt")
	manifest(p, "after")

func _run() -> void:
	var base := ProjectSettings.globalize_path("user://")
	var isolated := OS.get_environment("XDG_DATA_HOME")
	if isolated.is_empty() or not base.begins_with(isolated + "/"):
		printerr("Run with verified disposable Godot user data. Resolved user:// was " + base)
		quit(2)
		return
	fixtures = base.path_join("assignment-01-" + Crypto.new().generate_random_bytes(8).hex_encode())
	print("Synthetic fixture root: ", fixtures)
	var player := Profile.new("")
	var run := Run.new(player, "", false)
	check(run.start_campaign("endless", "Easy"), "Build a valid active fixture")
	protected_cases(player._snapshot(), run.snapshot())
	compatible_cases(player._snapshot(), run.snapshot())
	await screen_cases(player._snapshot(), run.snapshot())
	await milestone_cases(player._snapshot(), run.snapshot())
	await reset_and_receipt(player._snapshot(), run.snapshot())
	print("Assignment 01: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
