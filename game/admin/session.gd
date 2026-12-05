extends RefCounted

const VERIFIER_PATH := "user://rune-legion-admin.json"
const ITERATIONS := 210000
const COOLDOWN_MS := 15000

static var unlocked := false
static var free_spins := false
static var invincible := false
static var premium_preview := false
static var failures := 0
static var retry_at := 0

static func disable_cheats() -> void:
	free_spins = false
	invincible = false
	premium_preview = false

static func lock() -> void:
	unlocked = false
	disable_cheats()

static func verifier(path := VERIFIER_PATH) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 2048:
		return {}
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or data.get("version") != 1 or data.get("iterations") != ITERATIONS:
		return {}
	var salt: String = str(data.get("salt", ""))
	var digest: String = str(data.get("digest", ""))
	if salt.length() != 32 or digest.length() != 64 or salt.hex_decode().size() != 16 or digest.hex_decode().size() != 32:
		return {}
	return {"version": 1, "iterations": ITERATIONS, "salt": salt, "digest": digest}

static func verify(code: String, data: Dictionary) -> bool:
	if code.is_empty() or code.to_utf8_buffer().size() > 256 or data.is_empty():
		return false
	var crypto := Crypto.new()
	var key := code.to_utf8_buffer()
	var salt: PackedByteArray = data.salt.hex_decode()
	var block := crypto.hmac_digest(HashingContext.HASH_SHA256, key, salt + PackedByteArray([0, 0, 0, 1]))
	var digest := block.duplicate()
	for iteration in range(1, ITERATIONS):
		block = crypto.hmac_digest(HashingContext.HASH_SHA256, key, block)
		for offset in 32:
			digest[offset] ^= block[offset]
	return crypto.constant_time_compare(digest, String(data.digest).hex_decode())
