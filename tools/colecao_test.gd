extends Node
## godot --headless res://tools/colecao_test.tscn
## Daniel's dev-only music collection (2026-12-09): Music_mp3/ is found, every file is matched to
## its story cue, the "Sua coleção" spot is on the dial, plays, skips, and story cues use it.

const DevMusic := preload("res://core/dev_music.gd")
var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _ready() -> void:
	Game.save_path = "user://save_colecao_test.json"
	Game.reset_new_game()
	var tr: Array = DevMusic.tracks()
	_ok(not tr.is_empty(), "%d tracks in Music_mp3" % tr.size())
	var unmatched := []
	for t in tr:
		print("   %-24s %s — %s" % [t.cue, t.title, t.artist])
		if t.cue == "":
			unmatched.append(t.path.get_file())
	print("   (no story cue, radio only: %s)" % [unmatched])
	_ok(tr.size() - unmatched.size() >= 15, "the 15 real-song cues all found (%d)" % (tr.size() - unmatched.size()))
	var cues := {}
	for t in tr:
		if t.cue != "":
			cues[t.cue] = cues.get(t.cue, 0) + 1
	var dup := cues.keys().filter(func(k): return cues[k] > 1)
	_ok(dup.is_empty(), "no cue matched twice %s" % [dup])
	var R := CarRadio
	_ok("colecao" in R.DIAL and R.DIAL.find("colecao") == 1, "dial %s" % [R.DIAL])
	R.resume()
	R.set_source("colecao", true)
	await get_tree().create_timer(1.5).timeout
	_ok(R._player.playing, "colecao plays %s" % [R.info()])
	var first: String = R.info().get("line2", "")
	R.skip()
	await get_tree().create_timer(1.5).timeout
	_ok(R._player.playing and R.info().get("line2", "") != first, "skip: %s -> %s" % [first, R.info().get("line2", "")])
	R.set_source("suingue", true)
	await get_tree().create_timer(0.8).timeout
	_ok(R.info().get("line1", "").begins_with("Suingue"), "dial moves on: %s" % [R.info()])
	Story._song_cache.clear()
	var m: Dictionary = Story.music_stream("maria_fumaca")
	_ok(m.stream != null and m.label.contains("Maria Fumaça"), "story cue maria_fumaca uses the collection (%s)" % m.label)
	Story._song_cache.clear()
	var ab: Dictionary = Story.music_stream("abertura")
	_ok(ab.label.contains("Kilario"), "opening plays Daniel's song (%s)" % ab.label)
	var mn: Dictionary = Story.music_stream("menu")
	_ok(mn.label.contains("Futebol"), "title plays Daniel's song (%s)" % mn.label)
	_ok(DevMusic.find("BR-3").is_empty(), "BR-3 is off the radio")
	R.set_source("colecao", true)
	Game.current_job = "prologo_chico"
	R.resume()
	await get_tree().create_timer(1.5).timeout
	_ok(R.info().get("line2", "").contains("Futebol") and R._player.playing, "first job opens on its song: %s" % [R.info()])
	Game.current_job = ""
	print("colecao_test: %s (%d fails)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)
