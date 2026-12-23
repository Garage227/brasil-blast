extends Node
## Headless check of SteamManager against a stand-in "Steam" singleton, plus a report of the real
## one. Run: godot --headless res://tools/steam_test.tscn   (add -- --real to require live Steam)

class FakeSteam extends Object:
	var status := 0
	var init_args := []
	var pumps := 0
	var stored := 0
	var done := {}
	func steamInitEx(app_id: int, embed: bool) -> Dictionary:
		init_args = [app_id, embed]
		return {"status": status, "verbal": "fake"}
	func restartAppIfNecessary(_id: int) -> bool: return false
	func run_callbacks() -> void: pumps += 1
	func getAchievement(n: String) -> Dictionary: return {"ret": n != "NOPE", "achieved": done.has(n)}
	func setAchievement(n: String) -> bool:
		if n == "NOPE": return false
		done[n] = true
		return true
	func storeStats() -> bool:
		stored += 1
		return true

const Manager := preload("res://core/steam_manager.gd")
var fails := 0


func _ready() -> void:
	print("addon loaded: ", Engine.has_singleton("Steam"), "  live manager: ", SteamManager.status_text)
	if Engine.has_singleton("Steam"):
		var s = Engine.get_singleton("Steam")
		print("GodotSteam ", s.get_godotsteam_version())
		for m in ["steamInitEx", "restartAppIfNecessary", "run_callbacks", "getAchievement", "setAchievement", "storeStats"]:
			_check("addon has " + m, s.has_method(m))
		for m in s.get_method_list():
			if m.name == "steamInitEx":
				print("steamInitEx args: ", m.args.map(func(a): return [a.name, type_string(a.type)]), " defaults: ", m.default_args)
				_check("steamInitEx takes (int, bool)", m.args.size() == 2 and m.args[0].type == TYPE_INT and m.args[1].type == TYPE_BOOL)
	if "--real" in OS.get_cmdline_user_args():
		_check("live Steam started", SteamManager.is_ready)
	else:
		await _fake_run()
	print("STEAM TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(1 if fails else 0)


func _fake_run() -> void:
	var real = null
	if Engine.has_singleton("Steam"):
		real = Engine.get_singleton("Steam")
		Engine.unregister_singleton("Steam")
	var m := Manager.new()
	add_child(m)
	_check("no addon: off, no crash", not m.is_ready and not m.unlock_achievement("A"))
	m.free()
	var f := FakeSteam.new()
	Engine.register_singleton("Steam", f)
	f.status = 2
	m = Manager.new()
	add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("failed init: off, no callbacks", not m.is_ready and f.pumps == 0)
	m.free()
	f.status = 0
	m = Manager.new()
	add_child(m)
	get_tree().paused = true
	for i in 5:
		await get_tree().process_frame
	get_tree().paused = false
	_check("good init: on with (APP_ID, false)", m.is_ready and f.init_args == [Manager.APP_ID, false])
	_check("callbacks run every frame, paused too", f.pumps >= 4)
	_check("achievement unlocks and is stored", m.unlock_achievement("A") and f.stored == 1)
	_check("repeat unlock does not store again", m.unlock_achievement("A") and f.stored == 1)
	_check("unknown achievement returns false", not m.unlock_achievement("NOPE"))
	m.free()
	Engine.unregister_singleton("Steam")
	f.free()
	if real:
		Engine.register_singleton("Steam", real)


func _check(what: String, ok: bool) -> void:
	print("  ", "ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1
