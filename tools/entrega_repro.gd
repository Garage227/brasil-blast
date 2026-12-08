extends Node
## Repro/regression (Phase 1, 2026-12-07): Daniel's save_2 starts prologo_entrega in the real run
## scene. An Esc in the first frames (left over from skipping story beats) must not open the pause,
## and Abandonar must ask before it ends the job.
## Run: godot --headless --fixed-fps 120 res://tools/entrega_repro.tscn [-- --save=PATH]
var run: RunController
var tt := 0.0
var step := 0
var fails := []


func _ready() -> void:
	var src := "/mnt/user-data/uploads/Brasil Blast/save_2.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			src = a.substr(7)
	Game.save_path = "user://save_repro.json"
	Game.reset_new_game()
	if FileAccess.file_exists(src):
		var w := FileAccess.open(Game.save_path, FileAccess.WRITE)
		w.store_string(FileAccess.get_file_as_string(src))
		w.close()
		Game.load_game()
	Game.current_job = "prologo_entrega"
	_go.call_deferred()


func _go() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://mission/run.tscn")


func _esc() -> void:
	var e := InputEventAction.new()
	e.action = "pause"
	e.pressed = true
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _process(delta: float) -> void:
	tt += delta
	if step == 5:
		if tt > 2.3:
			var gone := not is_instance_valid(run)
			_check(gone or run.state == "ending" or run.state == "done", "Confirming ends the job")
			print("REPRO ", "OK" if fails.is_empty() else "FAILED %s" % str(fails))
			get_tree().quit(0 if fails.is_empty() else 1)
			step = 6
		return
	if step == 6:
		return
	if run == null:
		var l := get_tree().root.find_children("*", "RunController", true, false)
		if l.is_empty():
			return
		run = l[0]
		tt = 0.0
	match step:
		0:
			if tt > 0.1:
				_esc()
				step = 1
		1:
			if tt > 0.4:
				_check(not get_tree().paused, "Esc in the first frames does not pause")
				step = 2
		2:
			if tt > 1.5:
				_esc()
				step = 3
		3:
			if tt > 1.8:
				_check(get_tree().paused and run.hud.pause_panel.visible, "Esc later opens the pause")
				run.hud._pause_confirm_menu(true, "abandon")
				step = 4
		4:
			if tt > 2.0:
				_check(run.state != "ending" and run.state != "done", "Abandonar asks before ending")
				_check(not run.hud._confirm_yes.has_focus(), "Confirm does not focus 'yes'")
				run.hud._confirm_go()
				step = 5
	if tt > 20.0:
		print("REPRO timeout")
		get_tree().quit(1)
