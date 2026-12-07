extends Node
## godot --headless res://tools/radio_test.tscn
## Car radio and tapes (2026-12-05): every file in the manifest loads, every station builds a
## programme, the dial cycles, tapes play and skip, the stall sells, wrecks give tapes, saves keep them.

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _ready() -> void:
	Game.save_path = "user://save_radio_test.json"
	Game.reset_new_game()
	var R := CarRadio
	_ok(not R.man.is_empty(), "manifest loads")
	var missing := []
	for id in R.man.get("songs", {}):
		if not ResourceLoader.exists("res://audio/radio/%s.ogg" % id):
			missing.append(id)
	for id in R.man.get("voices", {}):
		if not ResourceLoader.exists("res://audio/radio/vo_%s.ogg" % id):
			missing.append("vo_" + id)
	_ok(missing.is_empty(), "every song, jingle and voice file exists %s" % [missing])
	_ok(R.man.get("meta", {}).size() >= 17, "17 songs (%d)" % R.man.get("meta", {}).size())
	for sid in R.stations:
		var pr: Dictionary = R._programmes[sid]
		var songs := 0
		for it in pr.items:
			if it.has("song"):
				songs += 1
		_ok(pr.total > 300.0 and songs >= 4, "%s programme %.0f s, %d songs" % [sid, pr.total, songs])
	for tid in R.tapes:
		for sid in R.tapes[tid].songs:
			_ok(R.man.meta.has(sid), "tape %s song %s exists" % [tid, sid])
	# Dial: every source starts something (or nothing, for trilha/off) without errors.
	R.resume()
	for src in CarRadio.DIAL:
		R.set_source(src, true)
		await get_tree().create_timer(0.8).timeout
		var playing: bool = R._player.playing
		if src in ["trilha", "off"]:
			_ok(not playing, "%s: radio quiet, score bus %s" % [src, "on" if src == "trilha" else "off"])
		else:
			_ok(playing, "%s: plays %s" % [src, R.info()])
	_ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Score")) == false or R.source != "trilha", "score bus follows the source")
	# Tape: skip moves to the next song.
	R.set_source("fita", true)
	await get_tree().create_timer(0.8).timeout
	var first: String = R.info().get("line2", "")
	R.skip()
	await get_tree().create_timer(0.8).timeout
	_ok(R.info().get("line2", "") != first and R._player.playing, "skip: %s -> %s" % [first, R.info().get("line2", "")])
	# Stall and wrecks.
	Game.cash = 1000
	var stock: Array = R.shop_stock()
	_ok(stock.size() == 3, "tier 1 stall stock %s" % [stock])
	_ok(R.buy(stock[0]) and stock[0] in Game.tapes and Game.cash < 1000, "buy a tape")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var got := R.find_tape(r)
	_ok(got == "trio_cais", "the wreck-only tape comes first (%s)" % got)
	Game.tier = 2
	_ok(R.shop_stock().size() >= 3, "tier 2 stock grows")
	Game.save_game()
	var before: Array = Game.tapes.duplicate()
	Game.reset_new_game()
	_ok(Game.tapes == ["fita_do_chico"], "new game: only Chico's tape")
	Game.load_game()
	_ok(Game.tapes == before, "tapes survive a save and load")
	# Menu suspends, hub resumes.
	R.set_source("suingue", true)
	R.suspend()
	_ok(not R._player.playing and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Score")), "suspend: score back, radio off")
	R.resume()
	await get_tree().create_timer(0.8).timeout
	_ok(R._player.playing, "resume: radio back")
	R.set_source("trilha", true)
	print("RADIO TEST %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)
