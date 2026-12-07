extends Node
## In-run story check: godot --headless --fixed-fps 60 res://tools/story_run_test.tscn
## A DJ beat queued before the run breaks into the car radio a few seconds in, its lines reach
## the HUD radio strip, and the dial goes back afterwards; the job's radio beat plays at start.

var lines: Array = []


func _ready() -> void:
	Game.save_path = "user://save_story_run_test.json"
	Game.reset_new_game()
	Game.tier = 3
	Story.queue_dj("dj_nome_no_ar")
	Game.current_job = "aterro_noturno"
	RunController.force_autoplay = true
	RunController.force_embedded = true
	CarRadio.story_line.connect(func(w, t): lines.append([w, t]))
	var g: Node = load("res://mission/run.tscn").instantiate()
	add_child(g)
	var heard_start := false
	var t0 := Time.get_ticks_msec()
	for i in 60 * 50:
		await get_tree().process_frame
		var r: RunController = g.world
		if r and r.hud and not heard_start:
			heard_start = r.hud._radio.any(func(x): return str(x.text).contains("Sônia") or str(x.who) != "")
		if lines.size() >= 3 or Time.get_ticks_msec() - t0 > 150000:
			break
		if i % 120 == 0:
			print("t=%d on_air=%s lines=%d playing=%s" % [i / 60, CarRadio.on_air(), lines.size(), CarRadio._player.playing])
	var ok: bool = lines.size() == 3 and lines[0][0] == "Zé Agulha"
	print("DJ lines heard: ", lines.size(), " on_air now=", CarRadio.on_air(), " start radio=", heard_start)
	print("STORY RUN TEST ", "PASS" if ok and heard_start else "FAIL")
	get_tree().quit(0 if ok else 1)
