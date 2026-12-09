extends Node
## Freeze-frame hunt: plays whole jobs with the bot (as loop_test) and logs every frame over a
## threshold with what entered the scene tree in that frame (by script or class) and how long
## the frame's own process / physics took. Headless shows CPU stalls; GPU pipeline compiles only
## show on a real renderer.
## godot --headless --fixed-fps 60 res://tools/hitch_trace.tscn -- --jobs=a,b [--ms=40] [--max=240]
var jobs := ["prologo_entrega"]
var ms_limit := 40.0
var max_time := 240.0
var run: RunController
var _added := {}
var _done := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			jobs = Array(a.substr(7).split(","))
		elif a.begins_with("--ms="):
			ms_limit = float(a.substr(5))
		elif a.begins_with("--max="):
			max_time = float(a.substr(6))
	Game.save_path = "user://save_hitch.json"
	Game.reset_new_game()
	Game.tier = 1
	Game.weapons_owned = ["mg", "mines", "oil", "smoke", "cannon", "rockets"]
	Game.weapons_fitted = ["mg", "mines"]
	get_tree().node_added.connect(_on_added)
	for j in jobs:
		await _play(j)
	get_tree().quit()


func _on_added(n: Node) -> void:
	var sc: Script = n.get_script()
	var key := sc.resource_path.get_file() if sc and sc.resource_path != "" else n.get_class()
	_added[key] = int(_added.get(key, 0)) + 1


func _play(j: String) -> void:
	Game.current_job = j
	_done = false
	var t0 := Time.get_ticks_usec()
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.ended.connect(func(_r): _done = true)
	_added.clear()
	add_child(run)
	print("HT %s load %.0f ms" % [j, (Time.get_ticks_usec() - t0) / 1000.0])
	var tw := Time.get_ticks_usec()
	var n := 0
	var worst := 0.0
	var over := 0
	var frames := 0
	_added.clear()
	while not _done and run.t < max_time:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - tw) / 1000.0
		tw = now
		frames += 1
		worst = maxf(worst, dt)
		if dt > ms_limit and frames > 2:
			over += 1
			var keys := _added.keys()
			keys.sort_custom(func(a, b): return _added[a] > _added[b])
			var row := []
			for k in keys.slice(0, 6):
				row.append("%s:%d" % [k, _added[k]])
			print("HITCH %s t=%.1f %.0f ms  added: %s" % [j, run.t, dt, ", ".join(row)])
		_added.clear()
	print("HT %s done t=%.0f frames=%d worst=%.0f ms over_%dms=%d" % [j, run.t, frames, worst, int(ms_limit), over])
	run.queue_free()
	for i in 5:
		await get_tree().process_frame
