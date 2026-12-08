extends Node
## Census of what a job's world draws: geometry nodes grouped by kind, their size, LOD ranges.
## godot --headless res://tools/scene_census.tscn -- --jobs=aterro_intercept
var jobs := ["aterro_intercept"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			jobs = Array(a.substr(7).split(","))
	Game.save_path = "user://save_census.json"
	Game.reset_new_game()
	for j in jobs:
		Game.current_job = j
		RunController.force_autoplay = true
		RunController.force_embedded = true
		var g: Node = load("res://mission/run.tscn").instantiate()
		add_child(g)
		for i in 30:
			await get_tree().process_frame
		var groups := {}
		var stack: Array[Node] = [g]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if not n is GeometryInstance3D or not (n as Node3D).is_visible_in_tree():
				continue
			var gi := n as GeometryInstance3D
			var key := String(n.name).rstrip("0123456789_-").left(18)
			var par := String(n.get_parent().name).rstrip("0123456789_-").left(14)
			key = par + "/" + key
			var inst := 1
			var tris := 0
			var aabb := gi.get_aabb()
			if gi is MultiMeshInstance3D:
				var mm := (gi as MultiMeshInstance3D).multimesh
				if mm:
					inst = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
					if mm.mesh:
						tris = _tris(mm.mesh) * inst
			elif gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
				tris = _tris((gi as MeshInstance3D).mesh)
			var surf := 1
			if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
				surf = (gi as MeshInstance3D).mesh.get_surface_count()
			if not groups.has(key):
				groups[key] = {"n": 0, "inst": 0, "tris": 0, "big": 0, "lod": 0, "surf": 0, "shadow": 0}
			var r: Dictionary = groups[key]
			r.n += 1
			r.inst += inst
			r.tris += tris
			r.surf += surf
			if aabb.get_longest_axis_size() * (gi as Node3D).global_transform.basis.get_scale().x > 150.0:
				r.big += 1
			if gi.visibility_range_end > 0.0:
				r.lod += 1
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				r.shadow += 1
		var keys := groups.keys()
		keys.sort_custom(func(a, b): return groups[a].surf > groups[b].surf)
		print("CENSUS ", j)
		for k in keys.slice(0, 40):
			var r: Dictionary = groups[k]
			print("  %-34s nodes=%4d surf=%4d inst=%5d tris=%7dk big=%3d lod=%4d shadow=%4d" % [k, r.n, r.surf, r.inst, r.tris / 1000, r.big, r.lod, r.shadow])
		g.queue_free()
		for i in 3:
			await get_tree().process_frame
	get_tree().quit()

func _tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		if a[Mesh.ARRAY_INDEX] != null and (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			t += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		else:
			t += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
