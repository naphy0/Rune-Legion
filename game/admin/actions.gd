extends RefCounted

const Run := preload("res://game/progression/campaign_run.gd")
const Session := preload("res://game/admin/session.gd")
const Profile := Run.Profile
const Store := Profile.Store
const LIMIT := 1000000000
const BACKUP := "user://rune-legion-admin-backup.json"
const SAFETY_COPY := "user://rune-legion-before-admin.json"
const BEFORE_RESTORE := "user://rune-legion-before-restore.json"

var screen: Control

func _init(owner_screen: Control) -> void:
	screen = owner_screen

func ready_to_edit() -> bool:
	return Session.unlocked and not screen.progress_reset_pending and not screen.loading_transition and not screen.rolling and not screen.profile.unreadable and not screen.run.unreadable_checkpoint and screen.run.pending.is_empty()

func preparing() -> bool:
	return ready_to_edit() and screen.battle == null and screen.run.can_manage_cores()

func fighting() -> bool:
	return ready_to_edit() and screen.battle != null and not screen.battle.finished

func backup(path := BACKUP) -> bool:
	if not ready_to_edit() or screen.profile.path.is_empty():
		return false
	var checkpoint: Dictionary = screen.run.snapshot() if screen.run.active or not screen.run.result.is_empty() else {}
	return Store.write(path, {"profile": screen.profile._snapshot(), "checkpoint": checkpoint})

func protect() -> bool:
	if not ready_to_edit():
		return false
	var profile: Profile = screen.profile
	if not FileAccess.file_exists(SAFETY_COPY) and not backup(SAFETY_COPY):
		return false
	var before := profile._snapshot()
	if profile.admin_assisted:
		return true
	profile.admin_assisted = true
	return profile._commit(before)

func restore(source := BACKUP) -> bool:
	if not ready_to_edit() or screen.battle != null:
		return false
	if source not in [BACKUP, SAFETY_COPY, BEFORE_RESTORE]:
		return false
	var data := Store.read(source)
	var profile: Profile = screen.profile
	var run: Run = screen.run
	if not data.get("profile") is Dictionary or not data.get("checkpoint") is Dictionary:
		return false
	var incoming := profile._validate(data.profile)
	var checkpoint: Dictionary = data.checkpoint
	var validator := Run.new(Profile.new(""), "", false)
	if incoming.is_empty() or (not checkpoint.is_empty() and not validator._validate_run(checkpoint)):
		return false
	if not backup(BEFORE_RESTORE):
		return false
	var previous := profile._snapshot()
	incoming.speed_three_unlocked = profile.speed_three_unlocked
	incoming.admin_assisted = true
	profile._apply(incoming)
	if not profile._commit(previous):
		return false
	var previous_run := run.snapshot()
	var restored: bool
	if checkpoint.is_empty():
		restored = true
		if Store.exists(run.save_path):
			restored = Store.write(run.save_path + ".abandoned", {"abandoned": true}) and run._finish_abandonment() == OK
		if restored and not run.save_path.is_empty():
			screen.run = Run.new(profile, run.save_path, false)
			screen.field.run = screen.run
	else:
		run._restore_snapshot(checkpoint)
		restored = run.save()
	if not restored:
		var failed := profile._snapshot()
		profile._apply(previous)
		profile._commit(failed)
		run._restore_snapshot(previous_run)
		return false
	profile.campaign_active = screen.run.active
	if screen.run.active:
		screen._resume_campaign()
	else:
		screen._main_menu()
	return true

func resource(resource_name: String, amount: int, add: bool) -> bool:
	if amount < 0 or amount > LIMIT or (resource_name == "Lives" and amount < 1 and not add):
		return false
	if resource_name != "Rune Crystals" and not preparing():
		return false
	if not protect():
		return false
	var profile: Profile = screen.profile
	var run: Run = screen.run
	if resource_name == "Rune Crystals":
		var previous := profile._snapshot()
		profile.crystals = mini(LIMIT - profile.research_refund(), (profile.crystals if add else 0) + amount)
		return profile._commit(previous)
	var before := run.snapshot().duplicate(true)
	match resource_name:
		"Gold":
			run.gold = mini(LIMIT, (run.gold if add else 0) + amount)
		"Essence":
			run.shop.state.essence = mini(LIMIT, (int(run.shop.state.essence) if add else 0) + amount)
		"Lives":
			run.lives = clampi((run.lives if add else 0) + amount, 1, 999)
		_:
			return false
	return run.admin_save_edit(before)

func unlock_map(chapter: String, mode: String) -> bool:
	if not protect():
		return false
	var profile: Profile = screen.profile
	var before := profile._snapshot()
	var key := Run.Campaign.key(chapter, mode)
	var record: Dictionary = profile.campaign_records.get(key, {"highest": 0, "clears": 0, "paid_wave": 0})
	record.discovered = true
	profile.campaign_records[key] = record
	return profile._commit(before)

func grant_research(ids: Array) -> bool:
	if not protect():
		return false
	var profile: Profile = screen.profile
	var before := profile._snapshot()
	for id: String in ids:
		if Profile.Research.DATA.nodes.has(id) and profile.research_level(id) == 0:
			profile.research_ledger[id] = [Profile.Research.cost(id)]
	profile.crystals = mini(profile.crystals, LIMIT - profile.research_refund())
	return profile._commit(before)

func unlock_asset(kind: String, id: String) -> bool:
	if not protect():
		return false
	var profile: Profile = screen.profile
	var before := profile._snapshot()
	if kind == "Rune Core":
		if not Run.Cores.DATA.cores.has(id):
			return false
		if id not in profile.admin_core_unlocks:
			profile.admin_core_unlocks.append(id)
	else:
		if not Profile.ADMIN_SKILLS.has(id):
			return false
		if id not in profile.admin_shop_unlocks:
			profile.admin_shop_unlocks.append(id)
	return profile._commit(before)

func grant_asset(kind: String, id: String, rank: int) -> bool:
	if rank < 1 or not preparing() or not protect():
		return false
	var run: Run = screen.run
	var before := run.snapshot().duplicate(true)
	if kind == "Rune Core":
		var core: Dictionary = run.cores.rules.cores.get(id, {})
		if core.is_empty() or (core.has("requires_core") and not run.cores.equipped(core.requires_core)):
			return false
		if run.cores.equipped(id):
			return true
		var socket: int = run.cores.state.sockets.find("")
		if socket < 0 or socket >= int(run.cores.state.unlocked):
			return false
		run.cores.equip(socket, id)
	else:
		if not Profile.ADMIN_SKILLS.has(id):
			return false
		var slot: int = run.shop.slot_of(id)
		if slot < 0:
			slot = run.shop.state.slots.find({})
		if slot < 0 or slot >= int(run.shop.state.unlocked):
			return false
		var entry: Dictionary = run.shop.state.slots[slot].duplicate()
		if entry.is_empty():
			entry = {"id": id, "level": 0, "invested": 0}
		var new_rank := mini(rank, run.shop.max_rank(id))
		var additional := maxi(0, new_rank - int(entry.level))
		entry.level += additional
		entry.admin_granted = int(entry.get("admin_granted", 0)) + additional
		run.shop.state.slots[slot] = entry
	return run.admin_save_edit(before)
