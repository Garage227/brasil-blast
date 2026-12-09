extends Control
## Whole-game perf sweep: per job, load time, CPU per frame (scripts/process and physics),
## node and physics-body counts, memory, and (with a renderer) draw calls, objects and triangles.
## CPU:    godot --headless --fixed-fps 60 res://tools/perf_sweep.tscn -- --jobs=a,b [--frames=600]
## Render: xvfb-run godot --resolution 1720x720 res://tools/perf_sweep.tscn -- --jobs=a,b --frames=60
## frame = wall time per frame (avg/p95/max); headless that is the whole CPU cost of a frame.
## proc/phys = the engine's per-second worst step (Performance monitors).
## Prints one PERF line per job and a PROC table of the scripts with the most nodes processing.
var jobs := ["aterro_intercept"]
var frames := 600
var warm := 120


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			jobs = Array(a.substr(7).split(","))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--warm="):
			warm = int(a.substr(7))
	Game.save_path = "user://save_perf.json"
	Game.reset_new_game()
	var tier := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tier="):
			tier = int(a.substr(7))
	Game.tier = tier
	Game.weapons_owned = ["mg", "mines", "oil", "smoke", "cannon", "rockets"]
	Game.weapons_fitted = ["mg", "mines"]
	var headless := DisplayServer.get_name() == "headless"
	for j in jobs:
		Game.current_job = j
		RunController.force_autoplay = true
		RunController.force_embedded = true
		var tl := Time.get_ticks_usec()
		var g: GameRoot = load("res://mission/run.tscn").instantiate()
		add_child(g)
		await get_tree().process_frame
		var load_ms := (Time.get_ticks_usec() - tl) / 1000.0
		for i in warm:
			await get_tree().process_frame
		var proc: Array[float] = []
		var phys: Array[float] = []
		var draws := 0.0
		var prims := 0.0
		var objs := 0.0
		var nodes_max := 0
		var bodies_max := 0
		var pairs_max := 0
		var vp_rid := (g.world as Node).get_viewport().get_viewport_rid()
		var wall: Array[float] = []
		var tw := Time.get_ticks_usec()
		for i in frames:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			wall.append((now - tw) / 1000.0)
			if headless and (now - tw) > 40000:
				print("HITCH %s frame %d (t=%.1fs) %.0f ms nodes=%d" % [j, warm + i, (warm + i) / 60.0, (now - tw) / 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
			tw = now
			proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			nodes_max = maxi(nodes_max, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			bodies_max = maxi(bodies_max, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
			pairs_max = maxi(pairs_max, int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
			if not headless:
				draws += RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
				prims += RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
				objs += RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
		var shadow := 0
		if not headless:
			shadow = RenderingServer.viewport_get_render_info(vp_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		# Census: geometry, lights, and which scripts keep how many nodes processing every frame.
		var geo := 0
		var omni := 0
		var spot := 0
		var mm_inst := 0
		var per_script := {}
		var stack: Array[Node] = [g]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is GeometryInstance3D and n.is_visible_in_tree():
				geo += 1
				if n is MultiMeshInstance3D and n.multimesh:
					mm_inst += n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			if n is OmniLight3D and n.is_visible_in_tree():
				omni += 1
			if n is SpotLight3D and n.is_visible_in_tree():
				spot += 1
			var sc: Script = n.get_script()
			if sc and (n.is_processing() or n.is_physics_processing()):
				var key := sc.resource_path.get_file()
				if key == "":
					key = "(inline) " + n.get_class()
				per_script[key] = int(per_script.get(key, 0)) + 1
			stack.append_array(n.get_children())
		if g.governor:
			print("GOV %s gpu=%.2fms scale=%.2f" % [j, g.governor.gpu_ms(), g.governor.scale])
		print("PERF %-24s load=%.0fms frame=%.2f/%.2f/%.2fms proc=%.2f/%.2f/%.2fms phys=%.2f/%.2f/%.2fms nodes=%d bodies=%d pairs=%d geo=%d mm=%d omni=%d spot=%d draws=%.0f shadow=%d objs=%.0f prims=%.0fk mem=%.0fMB vmem=%.0fMB" % [
			j, load_ms, _avg(wall), _pct(wall, 0.95), _max(wall), _avg(proc), _pct(proc, 0.95), _max(proc), _avg(phys), _pct(phys, 0.95), _max(phys),
			nodes_max, bodies_max, pairs_max, geo, mm_inst, omni, spot, draws / frames, shadow, objs / frames, prims / frames / 1000.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		var keys := per_script.keys()
		keys.sort_custom(func(a, b): return per_script[a] > per_script[b])
		var row := []
		for k in keys.slice(0, 10):
			row.append("%s:%d" % [k, per_script[k]])
		print("PROC %-24s %s" % [j, ", ".join(row)])
		g.queue_free()
		for i in 5:
			await get_tree().process_frame
	get_tree().quit()


func _avg(a: Array[float]) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(1.0, a.size())


func _max(a: Array[float]) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, v)
	return m


func _pct(a: Array[float], p: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[mini(b.size() - 1, int(b.size() * p))]
