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


## The handset rides in the left hand for phone calls.
func _prop_for(name: String) -> void:
	var want := name in ["phone", "dial"]
	if want and _handset == null and _j.has("wr_L"):
		_handset = Node3D.new()
		_handset.name = "Handset"
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.21, 0.055)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.05, 0.055)
		m.roughness = 0.35
		mi.material_override = m
		mi.position = Vector3(0.0, -0.09, -0.02)
		_handset.add_child(mi)
		for e in [-1.0, 1.0]:
			var cup := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.06, 0.05, 0.07)
			cup.mesh = cb
			cup.material_override = m
			cup.position = Vector3(0.012, -0.09 + e * 0.1, -0.03)
			_handset.add_child(cup)
		(_j["wr_L"] as Node3D).add_child(_handset)
		# Across the palm: earpiece up by the ear, mouthpiece down toward the chin.
		_handset.position = Vector3(0.0, -0.07, -0.02)
		_handset.rotation_degrees = Vector3(-62, 0, 0)
	if _handset:
		_handset.visible = want
