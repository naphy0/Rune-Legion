extends RefCounted

# Release configuration. See docs/phase-8-6b/README.md.
const CODE_VERIFIER := ""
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

static func verify(code: String) -> bool:
	var key := code.to_utf8_buffer()
	if key.is_empty() or key.size() > 256 or CODE_VERIFIER.length() != 97 or CODE_VERIFIER.substr(32, 1) != ":":
		return false
	var salt := CODE_VERIFIER.left(32).hex_decode()
	var expected := CODE_VERIFIER.right(64).hex_decode()
	if salt.size() != 16 or expected.size() != 32:
		return false
	var crypto := Crypto.new()
	var block := crypto.hmac_digest(HashingContext.HASH_SHA256, key, salt + PackedByteArray([0, 0, 0, 1]))
	var digest := block.duplicate()
	for iteration in range(1, ITERATIONS):
		block = crypto.hmac_digest(HashingContext.HASH_SHA256, key, block)
		for offset in 32:
			digest[offset] ^= block[offset]
	return crypto.constant_time_compare(digest, expected)
