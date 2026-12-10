extends RefCounted

const COPY_SUFFIXES := ["", ".recovery", ".bak"]

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var data: Variant = parser.data
	if not data is Dictionary:
		return {}
	if data.has("_revision") or data.has("_checksum"):
		var checksum: Variant = data.get("_checksum")
		var revision: Variant = data.get("_revision")
		if not checksum is String or not revision is float or revision < 1 or revision != floorf(revision):
			return {}
		data.erase("_checksum")
		if JSON.stringify(data, "", true, true).sha256_text() != checksum:
			return {}
	return data

static func candidates(path: String) -> Array[Dictionary]:
	var saves: Array[Dictionary] = []
	if path.is_empty():
		return saves
	for index in COPY_SUFFIXES.size():
		var candidate: String = path + COPY_SUFFIXES[index]
		var data := read(candidate)
		if not data.is_empty():
			saves.append({"path": candidate, "data": data, "priority": index})
	saves.sort_custom(func(a, b):
		var left: float = a.data.get("_revision", 0)
		var right: float = b.data.get("_revision", 0)
		return a.priority < b.priority if left == right else left > right)
	return saves

# Check all readable copies before choosing a supported payload. Revision orders
# generations, while the schema determines whether this build can use them.
static func has_newer_schema(path: String, supported_version: int) -> bool:
	if path.is_empty():
		return false
	for suffix in COPY_SUFFIXES:
		var version: Variant = read(path + suffix).get("version")
		if (version is int or version is float) and is_finite(version) and version == floorf(version) and version > supported_version:
			return true
	return false

static func exists(path: String) -> bool:
	return not path.is_empty() and COPY_SUFFIXES.any(
		func(suffix): return FileAccess.file_exists(path + suffix))

static func write(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "", true, true))
	file.flush()
	var result := file.get_error()
	file.close()
	return result == OK and DirAccess.rename_absolute(path + ".tmp", path) == OK

static func commit(path: String, data: Dictionary, previous: Dictionary, reset := false) -> Dictionary:
	var next: Dictionary = JSON.parse_string(JSON.stringify(data, "", true, true))
	next._revision = float(previous.get("_revision", 0)) + 1.0
	next._checksum = JSON.stringify(next, "", true, true).sha256_text()
	var backup := previous.duplicate()
	if backup.has("_revision"):
		backup._checksum = JSON.stringify(backup, "", true, true).sha256_text()
	if not backup.is_empty() and not reset and not write(path + ".bak", backup):
		return {}
	# After the recovery copy is replaced, this revision is committed even
	# if the process stops before the primary catches up.
	if not write(path + ".recovery", next):
		return {}
	write(path, next)
	if reset:
		write(path + ".bak", next)
	next.erase("_checksum")
	return next

# A durable marker prevents an interrupted wipe from reopening the surviving backup.
static func finish_progress_reset(marker: String, paths: PackedStringArray, retained := {}) -> Error:
	for path in paths:
		if path.is_empty():
			continue
		for suffix in ["", ".bak", ".recovery", ".tmp", ".bak.tmp", ".recovery.tmp"]:
			var file: String = path + suffix
			if DirAccess.dir_exists_absolute(file):
				return ERR_CANT_CREATE
			if FileAccess.file_exists(file):
				var result := DirAccess.remove_absolute(file)
				if result != OK:
					return result
	if FileAccess.file_exists(marker + ".tmp"):
		var result := DirAccess.remove_absolute(marker + ".tmp")
		if result != OK:
			return result
	for path: String in retained:
		if commit(path, retained[path], {}, true).is_empty():
			return ERR_CANT_CREATE
	return DirAccess.remove_absolute(marker)
