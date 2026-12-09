extends Control
## Memory census of a job's world: unique textures (by size, format, mipmaps) and meshes (by vertex count),
## grouped so the biggest owners show. godot --headless res://tools/mem_census.tscn -- --jobs=aterro_intercept
var jobs := ["aterro_intercept"]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			jobs = Array(a.substr(7).split(","))
	Game.save_path = "user://save_perf.json"
	Game.reset_new_game()
	for j in jobs:
		var m0 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		Game.current_job = j
		RunController.force_autoplay = true
		RunController.force_embedded = true
		var g: GameRoot = load("res://mission/run.tscn").instantiate()
		add_child(g)
		for i in 30:
			await get_tree().process_frame
		var m1 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		var texs := {}
		var meshes := {}
		var mats := {}
		var stack: Array[Node] = [g]
		var owners := {}
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if not n is GeometryInstance3D:
				continue
			var own := _owner_name(n)
			var mesh: Mesh = null
			if n is MeshInstance3D:
				mesh = n.mesh
			elif n is MultiMeshInstance3D and n.multimesh:
				mesh = n.multimesh.mesh
			var ms: Array[Material] = []
			if (n as GeometryInstance3D).material_override:
				ms.append(n.material_override)
			if mesh:
				if not meshes.has(mesh):
					var v := 0
					for s in mesh.get_surface_count():
						var arr := mesh.surface_get_arrays(s)
						if arr.size() > 0 and arr[0] != null:
							v += (arr[0] as PackedVector3Array).size()
						var sm := mesh.surface_get_material(s)
						if sm:
							ms.append(sm)
					meshes[mesh] = v
					owners[own] = owners.get(own, Vector3.ZERO) + Vector3(0, 1, v)
				if n is MeshInstance3D:
					for s in mesh.get_surface_count():
						var om: Material = n.get_surface_override_material(s)
						if om:
							ms.append(om)
			for m in ms:
				if mats.has(m):
					continue
				mats[m] = true
				for t in _textures(m):
					if texs.has(t):
						continue
					var b := _tex_bytes(t)
					texs[t] = b
					owners[own] = owners.get(own, Vector3.ZERO) + Vector3(b / 1048576.0, 0, 0)
		var tb := 0
		for t in texs:
			tb += texs[t]
		var vb := 0
		for m in meshes:
			vb += meshes[m]
		print("MEM %-22s static %.0f -> %.0f MB  textures=%d (%.0f MB as RGBA8)  meshes=%d verts=%dk materials=%d" % [j, m0, m1, texs.size(), tb / 1048576.0, meshes.size(), vb / 1000, mats.size()])
		var ok := owners.keys()
		ok.sort_custom(func(a, b): return owners[a].x + owners[a].z / 200000.0 > owners[b].x + owners[b].z / 200000.0)
		for k in ok.slice(0, 14):
			print("   %-40s tex=%.1fMB meshes=%d verts=%dk" % [k, owners[k].x, owners[k].y, owners[k].z / 1000])
		var big := texs.keys()
		big.sort_custom(func(a, b): return texs[a] > texs[b])
		var row := []
		for t in big.slice(0, 12):
			row.append("%dx%d" % [t.get_width(), t.get_height()])
		print("   biggest textures: ", ", ".join(row))
		g.queue_free()
		for i in 5:
			await get_tree().process_frame
	get_tree().quit()


func _owner_name(n: Node) -> String:
	# The nearest ancestor with a script names who built it.
	var p := n
	while p:
		var sc: Script = p.get_script()
		if sc and sc.resource_path != "":
			return sc.resource_path.get_file() + " / " + String(n.name).left(18)
		p = p.get_parent()
	return "(none) " + String(n.name).left(18)


func _textures(m: Material) -> Array:
	var out := []
	if m is BaseMaterial3D:
		for t in [m.albedo_texture, m.normal_texture, m.emission_texture, m.roughness_texture, m.orm_texture]:
			if t:
				out.append(t)
	elif m is ShaderMaterial and m.shader:
		for u in m.shader.get_shader_uniform_list():
			var v = m.get_shader_parameter(u.name)
			if v is Texture2D:
				out.append(v)
	if m and m.next_pass:
		out.append_array(_textures(m.next_pass))
	return out


func _tex_bytes(t: Texture2D) -> int:
	var b := t.get_width() * t.get_height() * 4
	if t is ImageTexture or t is CompressedTexture2D:
		var im: Image = t.get_image()
		if im:
			b = im.get_data_size()
	return b
