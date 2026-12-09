extends Node
## Hitch hunt in a cutscene: plays a beat and logs every frame over --ms (default 40) with the music
## clock and what entered the tree that frame. Headless = CPU stalls only.
##   godot --headless --fixed-fps 60 res://tools/cine_hitch.tscn -- --beat=abertura_akira
var beat := "abertura_akira"
var ms_limit := 40.0
var _added := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--beat="):
			beat = a.substr(7)
		elif a.begins_with("--ms="):
			ms_limit = float(a.substr(5))
	Game.save_path = "user://save_cine_hitch.json"
	Game.reset_new_game()
	Story.repeat_seen = true
	get_tree().node_added.connect(func(n: Node):
		var k: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
		_added[k] = int(_added.get(k, 0)) + 1)
	var done := [false]
	var t0 := Time.get_ticks_usec()
	var p: Node = Story.play_beat(beat, self, func(): done[0] = true)
	print("CH start %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var tw := Time.get_ticks_usec()
	var worst := 0.0
	var n := 0
	var over := 0
	while not done[0] and n < 60 * 240:
		_added.clear()
		await get_tree().process_frame
		n += 1
		var now := Time.get_ticks_usec()
		var dt := (now - tw) / 1000.0
		tw = now
		worst = maxf(worst, dt)
		if dt > ms_limit:
			over += 1
			var clock: float = p._now() if p and p.get("_clock0") != null and int(p._clock0) >= 0 else -1.0
			var row := []
			for k in _added:
				row.append("%s:%d" % [k, _added[k]])
			print("CHITCH clock=%.2f frame=%d %.0f ms added: %s" % [clock, n, dt, ", ".join(row).left(300)])
	print("CH done frames=%d worst=%.0f over=%d" % [n, worst, over])
	for i in 30:
		await get_tree().process_frame
	print("CH after-free nodes=%d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	get_tree().quit()
