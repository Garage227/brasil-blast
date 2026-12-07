extends Node
## godot --headless res://tools/save_test.tscn : save writes atomically, keeps a backup, and a
## corrupted or hand-broken save still loads into a playable career.
func _ready() -> void:
	var ok := true
	Game.save_path = "user://save_savetest.json"
	for p in [Game.save_path, Game.save_path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Game.reset_new_game()
	Game.cash = 1234
	Game.save_game()
	Game.cash = 5678
	Game.save_game()
	ok = ok and FileAccess.file_exists(Game.save_path + ".bak")
	# Corrupt the main file: the backup (cash 1234) should load.
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string("{\"cash\": 99, broken")
	f.close()
	Game.reset_new_game()
	var loaded := Game.load_game()
	print("corrupt main -> loaded=%s cash=%d" % [loaded, Game.cash])
	ok = ok and loaded and Game.cash == 1234
	# A hand-edited save with nonsense values stays playable.
	f = FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"cash": -50, "tier": 9, "current_car": "batmobile", "weapons_owned": ["laser"], "weapons_fitted": ["laser"],
		"upgrades": {"engine": 12}, "condition": {"chassis": 400}}))
	f.close()
	loaded = Game.load_game()
	print("nonsense -> tier=%d cash=%d car=%s weapons=%s fitted=%s engine=T%d chassis=%.0f" % [Game.tier, Game.cash, Game.current_car,
		Game.weapons_owned, Game.weapons_fitted, Game.upgrades.engine, Game.condition.chassis])
	ok = ok and loaded and Game.tier == 4 and Game.cash == 0 and Game.current_car == "hero_coupe" and Game.weapons_owned == ["mg"] \
		and Game.upgrades.engine == 4 and Game.condition.chassis == 100.0
	print("SAVE %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()
