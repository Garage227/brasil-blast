extends Node
## Autoload SteamManager: starts the Steam API through the GodotSteam GDExtension
## (addons/godotsteam) and pumps its callbacks. Everything here is optional: with no addon, no
## Steam client or a failed start it logs one warning and the game runs as before.
##
## Never write `Steam` as a global name anywhere in the project. Without the addon that is a parse
## error and the whole script fails to load. Ask SteamManager instead.

## Valve's public test app (Spacewar). Going live is this one line, plus deleting any
## steam_appid.txt next to the .exe (that file forces its own ID and must never ship).
const APP_ID := 480
const TEST_APP_ID := 480
const INIT_OK := 0              ## SteamAPIInitResult STEAM_API_INIT_RESULT_OK

signal ready_changed(is_ready: bool)

var is_ready := false
var status_text := "not started"    ## why Steam is or isn't on, for logs and debug screens
var _steam = null                   ## the "Steam" singleton, untyped on purpose (see above)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # callbacks keep running while the game is paused
	set_process(false)
	if not Engine.has_singleton("Steam"):
		_off("GodotSteam addon not loaded")
		return
	_steam = Engine.get_singleton("Steam")
	# With the real ID, a copy started outside Steam hands over to the client and closes.
	if APP_ID != TEST_APP_ID and not OS.has_feature("editor") and _steam.restartAppIfNecessary(APP_ID):
		status_text = "restarting through Steam"
		get_tree().quit()
		return
	# Second argument = embed_callbacks: false, because _process below runs them.
	var res: Dictionary = _steam.steamInitEx(APP_ID, false)
	if int(res.get("status", -1)) != INIT_OK:
		_off("init failed (%s): %s" % [res.get("status", "?"), res.get("verbal", "no message")])
		return
	is_ready = true
	status_text = "on, app %d" % APP_ID
	set_process(true)
	print("SteamManager: Steam is ", status_text)
	ready_changed.emit(true)


func _process(_dt: float) -> void:
	_steam.run_callbacks()


## Unlocks an achievement by its API name from the Steamworks site. Safe to call at any time and
## more than once. Returns true when Steam accepted it (or it was already unlocked).
func unlock_achievement(api_name: String) -> bool:
	if not is_ready:
		return false
	var have: Dictionary = _steam.getAchievement(api_name)
	if have.get("achieved", false):
		return true
	if not _steam.setAchievement(api_name):
		push_warning("SteamManager: Steam does not know the achievement '%s'" % api_name)
		return false
	return _steam.storeStats()


func _off(why: String) -> void:
	_steam = null
	status_text = "off: " + why
	push_warning("SteamManager: Steam is %s. The game runs without it." % status_text)
