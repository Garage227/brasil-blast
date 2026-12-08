extends Node
## The animator for a posed PeopleKit figure (a root whose meta "joints" maps joint names to
## Node3Ds). Started 2026-12-08 as small idle life; rebuilt the same day ("polish and animate the
## characters") into the cast's full animation: clips from art/people/people_moves.gd, played per
## persona (heroi, ginga, peso, frio, eletrico, diva), cross-faded, with the talking layer on top.
##
##   var m = _ANIM.attach(figure)       # const _ANIM := preload("res://art/people/idle_motion.gd")
##   m.play("walk")                     # idle, talk, walk, run, phone, dial, smoke, cower, dive,
##                                      # knocked, getup, cheer, dance, drive, ride, gunner, wave
##   m.talking = true                   # gestures and nods on whatever the clip allows
##   m.steer = -0.4                     # drive clip input
##
## A figure built in a held pose (cross, point, lean, work, gun...) keeps that pose and gets the
## old layered life (breath, weight, glances, talking nods and the free hand); "stand" figures
## play the persona's own idle. Rest rotations are read once: after apply_pose, call `rebase()`.
## Loaded by path (preload), no class_name: safe for the .bat launch.

const _MOVES := preload("res://art/people/people_moves.gd")
const HELD := ["cross", "point", "lean", "work", "gun", "gunner", "lean_out", "sit", "talk", "hips", "relaxed", "dance"]

var talking := false
var amount := 1.0                  ## 0 = still (a corpse, a dummy), 1 = normal
var steer := 0.0
var fire := 0.0
var clip := ""                     ## current clip ("" = held pose with life)
var speed := 1.0

var _j := {}
var _rest := {}
var _leg := 0.88
var _k := 1.0
var _t := 0.0
var _clip_t := 0.0
var _p := {}
var _o := {}
var _from := {}                    ## pose we fade from
var _from_drop := 0.0
var _fade := 0.0
var _fade_len := 0.0
var _seated := false
var _held := false
var _handset: Node3D = null
var _cord: MeshInstance3D = null
var _cord_from := Vector3.INF          ## world point the handset's cord hangs from (the phone)
var reach_at := Vector3.INF            ## "dial": world point the right hand dials (the phone's dial)
var _rng := RandomNumberGenerator.new()


static func attach(figure: Node3D, talking_now := false) -> Node:
	if figure == null or not figure.has_meta("joints"):
		var inner := _find_rig(figure)
		if inner == null:
			return null
		figure = inner
	for c in figure.get_children():
		if c.get_script() == load("res://art/people/idle_motion.gd"):
			return c
	var m: Node = load("res://art/people/idle_motion.gd").new()
	m.name = "IdleMotion"
	m.talking = talking_now
	figure.add_child(m)
	m.rebase()
	return m


static func _find_rig(n: Node) -> Node3D:
	if n == null:
		return null
	for c in n.get_children():
		if c is Node3D and c.has_meta("joints"):
			return c as Node3D
	return null


func _ready() -> void:
	_rng.seed = hash(get_parent().name) ^ get_parent().get_instance_id()
	_t = _rng.randf() * 20.0
	if _j.is_empty():
		rebase()


func rebase() -> void:
	var root := get_parent()
	if root == null or not root.has_meta("joints"):
		return
	_j = root.get_meta("joints")
	var pose := str(root.get_meta("pose", ""))
	_seated = pose in ["drive", "ride", "sit", "lean_out"]
	_held = pose in HELD or (_seated and pose in ["sit", "lean_out"])
	_leg = float(root.get_meta("leg", 0.88))
	_k = _leg / 0.885
	var spec: Dictionary = root.get_meta("spec", {})
	_p = _MOVES.persona(spec)
	_rest.clear()
	for k in _j:
		if is_instance_valid(_j[k]):
			_rest[k] = (_j[k] as Node3D).rotation
	if clip == "":
		if pose == "drive":
			clip = "drive"
		elif pose == "ride":
			clip = "ride"
		elif not _held:
			clip = "idle"


## Switch clips with a cross-fade (seconds). Re-playing the current clip restarts one-shots only.
func play(name: String, fade := 0.25) -> void:
	if name == clip and _MOVES.is_loop(name):
		return
	_from.clear()
	for k in _j:
		if is_instance_valid(_j[k]):
			_from[k] = (_j[k] as Node3D).rotation_degrees
	_from_drop = _cur_drop()
	_fade_len = fade
	_fade = fade
	clip = name
	_clip_t = 0.0
	_seated = name in _MOVES.SEATED
	_prop_for(name)


## Hold the held pose again (the pose the figure was built in), with life on top.
func hold(fade := 0.3) -> void:
	play("", fade)


## Evaluate at an absolute clip time, no fade (contact sheets and tests).
func pose_at(t: float) -> void:
	_fade = 0.0
	_clip_t = t
	_t = t
	_apply()


func _cur_drop() -> float:
	if _j.has("hips") and is_instance_valid(_j["hips"]):
		var base := 0.0 if _seated else _leg
		return (base - (_j["hips"] as Node3D).position.y) / maxf(_k, 0.01)
	return 0.0


## A coiled cord from a world point (the orelhão's phone) to the handset in the hand, slack and
## redrawn as the hand moves. Vector3.INF removes it.
func tether(world_from: Vector3) -> void:
	_cord_from = world_from
	if world_from == Vector3.INF:
		if _cord:
			_cord.queue_free()
			_cord = null
		return
	if _cord == null:
		_cord = MeshInstance3D.new()
		_cord.name = "Cord"
		_cord.top_level = true
		_cord.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.04, 0.04, 0.04)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cord.material_override = m
		_cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cord)


func _draw_cord() -> void:
	if _cord == null or _handset == null or not _handset.is_visible_in_tree():
		if _cord:
			_cord.visible = false
		return
	_cord.visible = true
	_cord.global_transform = Transform3D.IDENTITY
	var a := _cord_from
	var b := _handset.global_transform * Vector3(0.0, -float(_handset.get_meta("length", 0.2)) + 0.01, 0.0)
	var im := _cord.mesh as ImmediateMesh
	im.clear_surfaces()
	# Two strands a centimetre apart read as a thick coiled cord at cutscene distance.
	for off: Vector3 in [Vector3.ZERO, Vector3(0.008, 0.006, 0.0)]:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for k in 17:
			var t := float(k) / 16.0
			var coil := Vector3(sin(t * 60.0), cos(t * 60.0), 0.0) * 0.008
			im.surface_add_vertex(a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * 0.20 + coil + off)
		im.surface_end()


func _process(delta: float) -> void:
	if _j.is_empty():
		return
	_t += delta * speed
	_clip_t += delta * speed
	if _fade > 0.0:
		_fade = maxf(0.0, _fade - delta)
	# One-shots end on their last frame, then (dive, getup) go back to idle.
	if clip != "" and not _MOVES.is_loop(clip) and _clip_t >= _MOVES.length(clip):
		if clip in ["dive", "getup"]:
			play("idle", 0.3)
		else:
			_clip_t = _MOVES.length(clip)
	_apply()
	if _cord:
		_draw_cord()


func _apply() -> void:
	var o := _o
	var drop := 0.0
	if clip == "":
		_held_life(o)
	else:
		var name := clip
		if name == "idle" and talking:
			name = "talk"
		var tt := _clip_t if not _MOVES.is_loop(clip) else _t
		_MOVES.sample(name, tt, _p, o, {"steer": steer, "fire": fire})
		if name == "dial" and reach_at != Vector3.INF:
			_aim_dial(o)
	drop = float(o.get("drop", 0.0))
	var w := 1.0 - (_fade / _fade_len if _fade_len > 0.0 and _fade > 0.0 else 0.0)
	for k in _j:
		var n := _j[k] as Node3D
		if not is_instance_valid(n):
			continue
		var target: Vector3
		if o.has(k):
			target = o[k]
		elif clip == "":
			target = (_rest.get(k, Vector3.ZERO) as Vector3) * (180.0 / PI)
		else:
			target = Vector3.ZERO
		target = target * amount + ((_rest.get(k, Vector3.ZERO) as Vector3) * (180.0 / PI)) * (1.0 - amount)
		if w < 1.0 and _from.has(k):
			target = (_from[k] as Vector3).lerp(target, _ease(w))
		n.rotation_degrees = target
	if w < 1.0:
		drop = lerpf(_from_drop, drop, _ease(w))
	if _j.has("hips") and is_instance_valid(_j["hips"]):
		var base := 0.0 if _seated else _leg
		(_j["hips"] as Node3D).position.y = base - drop * _k


## Swing the dialling arm to the dial: sh_R yaw (+ = toward the figure's left) by the bearing of
## the dial from the chest, and lift / straighten it for height and distance.
func _aim_dial(o: Dictionary) -> void:
	var chest := _j.get("chest") as Node3D
	var sh := _j.get("sh_R") as Node3D
	if chest == null or sh == null or not sh.is_inside_tree():
		return
	var fig := get_parent() as Node3D
	var fwd := -fig.global_basis.z
	fwd.y = 0.0
	var from := sh.global_position
	var d := reach_at - from
	var flat := Vector3(d.x, 0.0, d.z)
	if flat.length() < 0.05 or fwd.length() < 0.01:
		return
	var yaw := rad_to_deg(fwd.normalized().signed_angle_to(flat.normalized(), Vector3.UP))
	var lift := rad_to_deg(atan2(d.y, flat.length()))
	var r: Vector3 = o.get("sh_R", Vector3.ZERO)
	o["sh_R"] = Vector3(clampf(90.0 + lift - 20.0, 40.0, 110.0), clampf(yaw, -20.0, 70.0), 0.0) + Vector3(0, 0, r.z * 0.3)
	var ext := clampf((flat.length() - 0.30) / 0.30, 0.0, 1.0)
	var el: Vector3 = o.get("el_R", Vector3.ZERO)
	o["el_R"] = Vector3(lerpf(70.0, 18.0, ext) + (el.x - 38.0), 0.0, 0.0)


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## A held pose (arms crossed, leaning, pointing) with breath, weight, glances, and when talking,
## nods plus the free hand opening out of the pose now and then.
func _held_life(o: Dictionary) -> void:
	o.clear()
	var t := _t + float(_p.get("seed", 0.0))
	var breath := sin(t * TAU / 4.2)
	var sway := sin(t * TAU / 10.5)
	var look_x := _MOVES._drift(t, 3.6, 3.0) * 14.0
	var look_y := _MOVES._drift(t, 4.4, 9.0) * 4.0
	var deg := 180.0 / PI
	for k in _rest:
		o[k] = (_rest[k] as Vector3) * deg
	var nod := 0.0
	if talking:
		nod = sin(t * TAU * 1.7) * 2.6 + sin(t * TAU * 0.6) * 1.5
	if not _seated:
		_MOVES._add(o, "hips", Vector3(0, sway * 2.0, sway * 1.6))
	_MOVES._add(o, "chest", Vector3(breath * 1.3, -sway * 1.4, -sway * 1.2))
	_MOVES._add(o, "neck", Vector3(look_y * 0.4 + nod * 0.4, look_x * 0.35, 0))
	_MOVES._add(o, "head", Vector3(look_y * 0.6 + nod, look_x * 0.65, sway * 0.8))
	_MOVES._add(o, "sh_L", Vector3(breath * 0.8, 0, -breath * 0.6))
	_MOVES._add(o, "sh_R", Vector3(breath * 0.8, 0, breath * 0.6))
	if talking:
		var g := {}
		_MOVES._talk(_t, _p, g, "R")
		var arm := {}
		for k in ["sh_R", "el_R"]:
			if g.has(k):
				arm[k] = g[k]
		_MOVES._mix(o, arm, 0.75)


## The handset for phone calls: held to the left ear by the left hand, earpiece on the ear and
## mouthpiece at the chin. It hangs from the head joint, sized from the head's own mesh, so it sits
## outside the hair on every head (in the hand it sank into the skull, 2026-12-08 orelhão check).
func _prop_for(name: String) -> void:
	var want := name in ["phone", "dial"]
	if want and _handset == null and _j.has("head"):
		var head := _j["head"] as Node3D
		var box := AABB()
		var first := true
		for c in head.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				var bb := (c as MeshInstance3D).transform * (c as MeshInstance3D).mesh.get_aabb()
				box = bb if first else box.merge(bb)
				first = false
		if first:
			box = AABB(Vector3(-0.09, 0.0, -0.10), Vector3(0.18, 0.24, 0.20))
		var cy := box.position.y + box.size.y * 0.45
		var ear := Vector3(box.position.x - 0.022, cy, box.get_center().z + 0.01)
		var mouth := Vector3(box.position.x + box.size.x * 0.22, box.position.y + 0.015, box.position.z + 0.005)
		var yv := (ear - mouth).normalized()
		var xv := (Vector3.LEFT - yv * Vector3.LEFT.dot(yv)).normalized()   # away from the cheek
		var zv := xv.cross(yv)
		var length := ear.distance_to(mouth) + 0.05
		_handset = Node3D.new()
		_handset.name = "PhoneHandset"
		_handset.transform = Transform3D(Basis(xv, yv, zv), ear + yv * 0.025)
		_handset.set_meta("length", length)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.05, 0.055)
		m.roughness = 0.35
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.035, length, 0.045)
		body.mesh = bm
		body.material_override = m
		body.position = Vector3(0.012, -length * 0.5, 0.0)
		_handset.add_child(body)
		for e in [0.0, 1.0]:
			# Ear and mouth cups, turned in to the face.
			var cup := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.04, 0.065, 0.06)
			cup.mesh = cb
			cup.material_override = m
			cup.position = Vector3(-0.004, -0.03 - e * (length - 0.06), 0.0)
			_handset.add_child(cup)
		head.add_child(_handset)
	if _handset:
		_handset.visible = want
