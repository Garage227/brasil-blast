extends RefCounted
## People animated on the GPU (2026-12-08): crowds, drivers in every car and bed gunners are merged
## meshes (one draw per material), so they can't move joints on the CPU. Each merged person carries
## its joint index in UV2.x, and a small float texture holds every joint's matrix for every frame of
## the clips it needs, baked from the same procedural clips the cast uses (people_moves.gd).
## person.gdshader skins the vertex from that texture. The clip plays from:
##   INSTANCE_CUSTOM = (first row, frames, start time, rate). A single figure (a driver, a gunner)
##   is a one-instance MultiMesh (single() / set_clip()): an instance uniform would give every
##   person part in the game a slot, and the global buffer runs out at 4096.
## rate > 0 loops at rate x FPS, rate < 0 plays once and holds the last frame, rate = 0 shows the
## frame in .z (a pose strip, e.g. steering from full left to full right).
## No class_name: preload("res://art/people/people_gpu.gd").

const _MOVES := preload("res://art/people/people_moves.gd")
const FPS := 15.0
const JOINTS := ["hips", "chest", "neck", "head", "sh_L", "el_L", "wr_L", "sh_R", "el_R", "wr_R",
	"hip_L", "kn_L", "an_L", "hip_R", "kn_R", "an_R"]          ## texture column = (index + 1) * 3; 0 = root
const STEER_FRAMES := 9

## Clip sets: name -> [length s (0 = one walk period), loop]
const CROWD := {"idle": [8.0, true], "talk": [7.2, true], "smoke": [9.0, true], "walk": [0.0, true],
	"cower": [3.0, true], "dive": [2.9, false], "knocked": [1.6, false], "cheer": [5.0, true], "dance": [2.3077, true]}
const DRIVER := {"drive_steer": [0.0, false], "drive": [6.0, true], "ride": [6.0, true]}
const GUNNER := {"gunner": [2.0, true], "gunner_fire": [0.6, true]}

static var _cache := {}


## A merged, skinned person with its clips baked. Cached by spec name, pose, detail and clip set.
## The mesh's meta "clips" maps clip -> Vector3(first row, frames, loop 1/0).
static func mesh(spec: Dictionary, pose := "stand", lite := true, clips := CROWD) -> ArrayMesh:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		return _mesh(spec, pose, lite, clips)
	# A district building on the worker (core/bg_build.gd): one person at a time, and never while the
	# main thread is dressing a cutscene (the kit's detail switch and caches are shared).
	while main_waits and not District.abort_detached:
		OS.delay_msec(2)
	gate.lock()
	var m := _mesh(spec, pose, lite, clips)
	gate.unlock()
	return m


## Held while people are built off the main thread. The main thread only ever try_lock()s it: a
## worker's rendering calls wait for the main thread's frame, so blocking there would deadlock.
static var gate := Mutex.new()
static var main_waits := false


## Main thread, before building people while a worker may be: false means try again next frame.
static func main_enter() -> bool:
	main_waits = not gate.try_lock()
	return not main_waits


static func main_leave() -> void:
	gate.unlock()


static func _mesh(spec: Dictionary, pose: String, lite: bool, clips: Dictionary) -> ArrayMesh:
	var key := "%s|%s|%s|%s|%s" % [spec.get("name", "?"), pose, lite, clips.keys(), str(spec.get("top_col", ""))]
	if _cache.has(key):
		return _cache[key]
	var was: bool = PeopleKit.hi
	PeopleKit.hi = not lite
	var root := PeopleKit.build(spec, "D", pose)
	PeopleKit.hi = was
	var joints: Dictionary = root.get_meta("joints")
	var jidx := {}
	for i in JOINTS.size():
		if joints.has(JOINTS[i]):
			jidx[joints[JOINTS[i]]] = i + 1
	var rest := _rel_all(root, joints)
	var out := _merge(root, jidx)
	var info := {}
	var tex := _bake(root, joints, rest, clips, info, pose)
	out.set_meta("clips", info)
	out.set_meta("bones", tex)
	for si in out.get_surface_count():
		var m := out.surface_get_material(si) as ShaderMaterial
		if m:
			# Kit materials are shared by everyone: each skinned mesh needs its own bone page.
			m = m.duplicate() as ShaderMaterial
			m.set_shader_parameter("bones", tex)
			out.surface_set_material(si, m)
	root.free()
	_cache[key] = out
	return out


## Custom data / anim_clip value to play `clip` on `m`, starting now (`phase` shifts loops).
static func clip_data(m: ArrayMesh, clip: String, phase := 0.0, rate := 1.0) -> Color:
	var info: Dictionary = m.get_meta("clips", {}) if m else {}
	if not info.has(clip):
		return Color(0, 0, 0, 0)
	var c: Vector3 = info[clip]
	var loop := c.z > 0.5
	return Color(c.x, c.y, now() - phase, rate if loop else -rate)


## A held frame of a pose strip (rate 0): frame f in [0, frames - 1], fractional frames blend.
static func strip_data(m: ArrayMesh, clip: String, f: float) -> Color:
	var info: Dictionary = m.get_meta("clips", {}) if m else {}
	if not info.has(clip):
		return Color(0, 0, 0, 0)
	var c: Vector3 = info[clip]
	return Color(c.x, c.y, clampf(f, 0.0, c.y - 1.0), 0.0)


## One animated figure as a one-instance MultiMesh (instance at the node's origin).
static func single(m: ArrayMesh, clip := Color(0, 0, 0, 0)) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, clip)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


static func set_clip(mi: MultiMeshInstance3D, clip: Color) -> void:
	if mi and mi.multimesh:
		mi.multimesh.set_instance_custom_data(0, clip)


## The shader's TIME (seconds since the engine started, wrapping at an hour).
static func now() -> float:
	return fmod(float(Time.get_ticks_usec()) / 1000000.0, 3600.0)


# ---- build ----------------------------------------------------------------------------------
static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var p: Node = n
	while p != root and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


static func _rel_all(root: Node3D, joints: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for name in JOINTS:
		out.append(_rel(joints[name], root) if joints.has(name) else Transform3D.IDENTITY)
	return out


## Every MeshInstance under the root, baked into root space, one surface per material, with the
## index of the joint it hangs from in UV2.x.
static func _merge(root: Node3D, jidx: Dictionary) -> ArrayMesh:
	var by_mat := {}
	var order: Array = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not n is MeshInstance3D:
			continue
		var mi := n as MeshInstance3D
		var xf := _rel(mi, root)
		var ji := 0
		var p: Node = mi.get_parent()
		while p != null and p != root:
			if jidx.has(p):
				ji = jidx[p]
				break
			p = p.get_parent()
		var mat: Material = mi.material_override
		if not by_mat.has(mat):
			by_mat[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
				"uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
			order.append(mat)
		var acc: Dictionary = by_mat[mat]
		# Packed arrays are values: work on locals and store them back.
		var av: PackedVector3Array = acc.v
		var an: PackedVector3Array = acc.n
		var ac: PackedColorArray = acc.c
		var auv: PackedVector2Array = acc.uv
		var auv2: PackedVector2Array = acc.uv2
		var ai: PackedInt32Array = acc.i
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base: int = av.size()
			for vi in vs.size():
				av.append(xf * vs[vi])
				an.append((xf.basis * ns[vi]).normalized() if ns.size() > vi else Vector3.UP)
				ac.append(cs[vi] if cs.size() > vi else Color(1, 1, 1, 0))
				auv.append(uvs[vi] if uvs.size() > vi else Vector2.ZERO)
				auv2.append(Vector2(float(ji), 0.0))
			if idx.size() > 0:
				for q in idx:
					ai.append(base + q)
			else:
				for q in vs.size():
					ai.append(base + q)
		acc.v = av
		acc.n = an
		acc.c = ac
		acc.uv = auv
		acc.uv2 = auv2
		acc.i = ai
	var out := ArrayMesh.new()
	for mat in order:
		var acc: Dictionary = by_mat[mat]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = acc.v
		arrays[Mesh.ARRAY_NORMAL] = acc.n
		arrays[Mesh.ARRAY_COLOR] = acc.c
		arrays[Mesh.ARRAY_TEX_UV] = acc.uv
		arrays[Mesh.ARRAY_TEX_UV2] = acc.uv2
		arrays[Mesh.ARRAY_INDEX] = acc.i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Bake every clip: one row per frame, three RGBA float texels (matrix rows) per joint.
static func _bake(root: Node3D, joints: Dictionary, rest: Array[Transform3D], clips: Dictionary, info: Dictionary, pose: String) -> ImageTexture:
	var p := _MOVES.persona(root.get_meta("spec", {}))
	var inv: Array[Transform3D] = []
	for r in rest:
		inv.append(r.affine_inverse())
	var rest_rot := {}
	for name in JOINTS:
		if joints.has(name):
			rest_rot[name] = (joints[name] as Node3D).rotation_degrees
	var leg := float(root.get_meta("leg", 0.88))
	var k := leg / 0.885
	var seated := pose in ["drive", "ride", "sit", "lean_out"]
	var rows: Array[PackedFloat32Array] = []
	var o := {}
	for clip: String in clips:
		var spec_c: Array = clips[clip]
		var length := float(spec_c[0])
		var loop: bool = spec_c[1]
		if clip == "walk" and length <= 0.0:
			length = float(p.tempo) * 1.08
		var frames := STEER_FRAMES if clip == "drive_steer" else maxi(2, roundi(length * FPS))
		info[clip] = Vector3(rows.size(), frames, 1.0 if loop else 0.0)
		var periodic := clip in ["walk", "dance", "drive_steer", "gunner", "gunner_fire"]
		var xfade := minf(1.0, length * 0.25)
		for f in frames:
			var t := float(f) / FPS
			if clip == "drive_steer":
				# Frame 0 = full left turn, last = full right (people_moves' steer is + to the left).
				_MOVES.sample("drive", 0.0, p, o, {"steer": lerpf(1.0, -1.0, float(f) / float(frames - 1))})
				o["head"] = Vector3(o.get("head", Vector3.ZERO)).lerp(Vector3(-2, 0, 0), 0.6)
			else:
				var ex := {"fire": 1.0 if clip.ends_with("_fire") else 0.0}
				_MOVES.sample(clip.trim_suffix("_fire"), t, p, o, ex)
				if loop and not periodic and t > length - xfade:
					# Seamless loop: ease into the first frame's pose over the last stretch.
					var o2 := {}
					_MOVES.sample(clip.trim_suffix("_fire"), t - length, p, o2, ex)
					var w := (t - (length - xfade)) / xfade
					w = w * w * (3.0 - 2.0 * w)
					_MOVES._mix(o, o2, w)
			_pose(joints, o, rest_rot, leg, k, seated)
			var row := PackedFloat32Array()
			row.resize((JOINTS.size() + 1) * 12)
			_put(row, 0, Transform3D.IDENTITY)
			for i in JOINTS.size():
				var m := Transform3D.IDENTITY
				if joints.has(JOINTS[i]):
					m = _rel(joints[JOINTS[i]], root) * inv[i]
				_put(row, i + 1, m)
			rows.append(row)
	# Back to the rest pose (the caller frees the root anyway).
	var w := (JOINTS.size() + 1) * 3
	var img := Image.create(w, maxi(1, rows.size()), false, Image.FORMAT_RGBAF)
	for y in rows.size():
		var row: PackedFloat32Array = rows[y]
		for x in w:
			img.set_pixel(x, y, Color(row[x * 4], row[x * 4 + 1], row[x * 4 + 2], row[x * 4 + 3]))
	return ImageTexture.create_from_image(img)


static func _pose(joints: Dictionary, o: Dictionary, rest_rot: Dictionary, leg: float, k: float, seated: bool) -> void:
	for name in JOINTS:
		if not joints.has(name):
			continue
		(joints[name] as Node3D).rotation_degrees = o[name] if o.has(name) else Vector3.ZERO
	if joints.has("hips"):
		(joints["hips"] as Node3D).position.y = (0.0 if seated else leg) - float(o.get("drop", 0.0)) * k


static func _put(row: PackedFloat32Array, j: int, m: Transform3D) -> void:
	var b := m.basis
	var o := m.origin
	var vals := [b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z]
	for i in 12:
		row[j * 12 + i] = vals[i]
