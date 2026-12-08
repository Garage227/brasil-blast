extends Node
## Life for the posed cast (presentation polish 2026-12-08, same look): nobody stands frozen.
## Added under a PeopleKit figure (a root whose meta "joints" maps joint names to Node3Ds), it
## layers small motions over whatever pose the figure holds:
##   breathing    chest rises and the shoulders follow, ~4 s a breath
##   weight       the hips shift side to side every 8-12 s, the chest counters it
##   glances      the head looks somewhere new every 2.5-6 s and eases there
##   talking      while `talking`, the head nods on the words and the free hand gestures
## Rest rotations are read once, so a pose change (apply_pose) must call `rebase()`.
## Loaded by path (preload), no class_name: safe for the .bat launch.

var talking := false
var amount := 1.0                  ## 0 = still (a corpse, a dummy), 1 = normal

var _j := {}
var _rest := {}
var _t := 0.0
var _seed := 0.0
var _look := Vector2.ZERO          ## current head yaw/pitch offset (deg)
var _look_to := Vector2.ZERO
var _look_t := 0.0
var _rng := RandomNumberGenerator.new()
var _seated := false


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
	_seed = _rng.randf() * 100.0
	_look_t = _rng.randf_range(0.5, 2.0)
	rebase()


func rebase() -> void:
	var root := get_parent()
	if root == null or not root.has_meta("joints"):
		return
	_j = root.get_meta("joints")
	_seated = str(root.get_meta("pose", "")) in ["drive", "ride", "sit", "lean_out"]
	_rest.clear()
	for k in _j:
		if is_instance_valid(_j[k]):
			_rest[k] = (_j[k] as Node3D).rotation


func _rot(k: String, add_deg: Vector3) -> void:
	if not _j.has(k) or not _rest.has(k):
		return
	var n := _j[k] as Node3D
	if is_instance_valid(n):
		n.rotation = _rest[k] + add_deg * (amount * PI / 180.0)


func _process(delta: float) -> void:
	if _j.is_empty():
		return
	_t += delta
	var t := _t + _seed
	var breath := sin(t * TAU / 4.2)
	var sway := sin(t * TAU / 10.5)
	# Glances: pick a new place to look now and then; ease the head there.
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = _rng.randf_range(2.5, 6.0) * (0.6 if talking else 1.0)
		_look_to = Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-5.0, 4.0))
		if _rng.randf() < 0.35:
			_look_to = Vector2.ZERO               # back to whoever they are with
	_look = _look.lerp(_look_to, 1.0 - exp(-delta * 3.0))
	var nod := 0.0
	var gest := 0.0
	if talking:
		nod = sin(t * TAU * 1.7) * 2.6 + sin(t * TAU * 0.6) * 1.5
		gest = (sin(t * TAU * 0.9) * 0.5 + 0.5) * (sin(t * TAU * 0.37) * 0.5 + 0.5)
	if _seated:
		sway *= 0.25                          # sitting: no weight shift through the legs
	else:
		_rot("hips", Vector3(0, sway * 2.0, sway * 1.6))
	_rot("chest", Vector3(breath * 1.3, -sway * 1.4, -sway * 1.2))
	_rot("neck", Vector3(_look.y * 0.4 + nod * 0.4, _look.x * 0.35, 0))
	_rot("head", Vector3(_look.y * 0.6 + nod, _look.x * 0.65, sway * 0.8))
	_rot("sh_L", Vector3(breath * 0.8, 0, -breath * 0.6))
	_rot("sh_R", Vector3(breath * 0.8 + gest * 18.0, 0, breath * 0.6 + gest * 6.0))
	_rot("el_R", Vector3(gest * 22.0, 0, 0))
	_rot("el_L", Vector3(0, 0, 0))
