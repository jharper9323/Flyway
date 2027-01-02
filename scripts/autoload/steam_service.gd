extends Node

const MAIN_APP_ID: int = 0
const DEMO_APP_ID: int = 0
const MAIN_STORE_URL: String = ""
const DEMO_STORE_URL: String = ""

var is_steam_active: bool = false
var _steam = null

func _ready() -> void:
	if Engine.has_singleton("Steam"):
		_steam = Engine.get_singleton("Steam")
		if _steam != null:
			var result = null
			if _steam.has_method("steamInitEx"):
				result = _steam.call("steamInitEx")
			elif _steam.has_method("steamInit"):
				result = _steam.call("steamInit")
			if result == null or (typeof(result) == TYPE_DICTIONARY and result.get("status", 0) == 0):
				is_steam_active = true
			# best-effort: if result is bool
			if typeof(result) == TYPE_BOOL:
				is_steam_active = result

func _process(_delta: float) -> void:
	if is_steam_active and _steam != null and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")

func open_wishlist() -> void:
	if is_steam_active and MAIN_APP_ID > 0 and _steam != null and _steam.has_method("activateGameOverlayToStore"):
		_steam.call("activateGameOverlayToStore", MAIN_APP_ID, 0)
		return
	if MAIN_STORE_URL != "":
		OS.shell_open(MAIN_STORE_URL)
	print_debug("[SteamService] Steam inactive or no AppID; opened store URL fallback")

func open_demo_feedback() -> void:
	if is_steam_active and DEMO_APP_ID > 0 and _steam != null and _steam.has_method("activateGameOverlayToStore"):
		_steam.call("activateGameOverlayToStore", DEMO_APP_ID, 0)
		return
	if DEMO_STORE_URL != "":
		OS.shell_open(DEMO_STORE_URL)
	print_debug("[SteamService] Steam inactive or no AppID; opened demo store URL fallback")

func unlock_achievement(api_name: String) -> void:
	if not is_steam_active or _steam == null:
		return
	if _steam.has_method("setAchievement"):
		_steam.call("setAchievement", api_name)
	if _steam.has_method("storeStats"):
		_steam.call("storeStats")

func is_running_on_steam_deck() -> bool:
	if not is_steam_active or _steam == null:
		return false
	if _steam.has_method("isSteamRunningOnSteamDeck"):
		var r = _steam.call("isSteamRunningOnSteamDeck")
		return bool(r)
	return false
