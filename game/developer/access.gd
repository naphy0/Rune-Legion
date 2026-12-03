extends RefCounted

const DIRECTORY := "user://developer"
const PROFILE := DIRECTORY + "/profile.json"
const CHECKPOINT := DIRECTORY + "/campaign.json"

static func available() -> bool:
	return OS.is_debug_build() and (OS.has_feature("editor") or OS.has_feature("rune_legion_developer"))

static func isolated(run: RefCounted) -> bool:
	return available() and run != null and run.profile.path == PROFILE and run.save_path == CHECKPOINT
