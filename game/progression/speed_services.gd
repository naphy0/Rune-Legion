extends RefCounted

# Platform adapters must return "verified" only after validating the platform
# callback or purchase receipt. The default adapter has no provider attached.
const PRODUCT := "rune_legion_speed_x3"
const REWARDED_DURATION_SECONDS := 0 # Zero lasts for the current campaign.

func rewarded_available() -> bool:
	return false

func billing_available() -> bool:
	return false

func localized_price() -> String:
	return ""

func request_reward(_run_id: String) -> Dictionary:
	return {"status": "unavailable"}

func purchase(_product: String) -> Dictionary:
	return {"status": "unavailable"}

func restore(_product: String) -> Dictionary:
	return {"status": "unavailable"}
