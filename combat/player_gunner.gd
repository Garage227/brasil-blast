class_name PlayerGunner
extends Node
## Mouse (or right stick) aim for the player's guns. Aim is an angle relative to the car,
## so it rides along through bends; the cockpit head follows part of it. The mouse never
## steers the car. Left click fires the guns, right click drops a mine.

@export var vehicle: BBVehicle
var weapons: WeaponSystem
var cams: CarCameras
var sensitivity := 0.12          ## degrees per mouse pixel
var pad_rate := 140.0            ## degrees per second at full stick
var aim_yaw := 0.0               ## rad, + = left (car frame)
var aim_pitch := 0.0
var aim_point := Vector3.ZERO
var aim_hit: Object = null
var enabled := true
var _idle := 0.0
var _pad_aim := false            ## last aim input came from the stick (assist only applies then)
var aim_assist := true           ## pad only; off on Pro assists
signal swapped(id: String)       ## a weapon swap picked this heavy weapon or rear item (HUD names it)

const YAW_LIMIT := 160.0
## Pad aim assist (feel pass Phase 3): near a hostile the stick slows down (friction) and the aim
## is pulled gently toward it. Never on the mouse, never snaps, only while you aim or fire.
const ASSIST_CONE := 9.0         ## degrees from the crosshair where assist starts
const ASSIST_RANGE := 160.0
const ASSIST_SLOW := 0.45        ## stick rate multiplier on target
const ASSIST_PULL := 14.0        ## degrees per second of pull at the cone's centre

const PITCH_MIN := -14.0
const PITCH_MAX := 32.0


func _ready() -> void:
	sensitivity = float(Game.settings.get("mouse_sensitivity", 0.12))
	aim_assist = Game.settings.get("assists", "standard") != "pro"


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		aim_yaw -= deg_to_rad(event.relative.x * sensitivity)
		aim_pitch -= deg_to_rad(event.relative.y * sensitivity)
		_idle = 0.0
		_pad_aim = false
		_clamp()


func _clamp() -> void:
	aim_yaw = clampf(aim_yaw, -deg_to_rad(YAW_LIMIT), deg_to_rad(YAW_LIMIT))
	aim_pitch = clampf(aim_pitch, deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))


func _physics_process(delta: float) -> void:
	if vehicle == null:
		return
	var pads := Input.get_connected_joypads()
	if enabled and pads.size() > 0:
		var ax := Input.get_joy_axis(pads[0], GameInput.PAD_AIM_X)
		var ay := Input.get_joy_axis(pads[0], GameInput.PAD_AIM_Y) * (-1.0 if Game.settings.get("invert_aim", false) else 1.0)
		var stick := absf(ax) > 0.15 or absf(ay) > 0.15
		var tgt := _assist_target() if aim_assist and (_pad_aim or stick) else {}
		if stick:
			var slow: float = lerpf(ASSIST_SLOW, 1.0, tgt.get("k", 1.0)) if not tgt.is_empty() else 1.0
			aim_yaw -= deg_to_rad(ax * pad_rate * slow) * delta
			aim_pitch -= deg_to_rad(ay * pad_rate * 0.6 * slow) * delta
			_idle = 0.0
			_pad_aim = true
		if not tgt.is_empty() and (stick or Input.is_action_pressed("fire_primary") or Input.is_action_pressed("fire_heavy")):
			var pull := deg_to_rad(ASSIST_PULL * (1.0 - float(tgt.k))) * delta
			aim_yaw += clampf(angle_difference(aim_yaw, tgt.yaw), -pull, pull)
			aim_pitch += clampf(float(tgt.pitch) - aim_pitch, -pull, pull)
		_clamp()
	# Drift back to straight ahead after a while without aim input.
	_idle += delta
	if _idle > 2.0:
		aim_yaw = lerp_angle(aim_yaw, 0.0, delta * 1.2)
		aim_pitch = lerpf(aim_pitch, deg_to_rad(1.0), delta * 1.2)
	var xf := vehicle.global_transform
	var dir := (xf.basis * Basis(Vector3.UP, aim_yaw) * Basis(Vector3.RIGHT, aim_pitch) * Vector3.FORWARD).normalized()
	var eye := cams.eye_position() if cams else xf.origin + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 400.0, 1 | 2 | 4)
	q.exclude = [vehicle.get_rid()]
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(q)
	aim_point = hit.position if not hit.is_empty() else eye + dir * 400.0
	aim_hit = hit.collider if not hit.is_empty() else null
	if cams:
		cams.head_yaw = clampf(aim_yaw * 0.55, -deg_to_rad(70.0), deg_to_rad(70.0))
		cams.head_pitch = aim_pitch * 0.4
	if weapons and enabled:
		weapons.lock_target = _find_lock(eye, dir) if weapons.has("rockets") else null
	if weapons and enabled:
		weapons.aim_point = aim_point
		weapons.fire_primary = Input.is_action_pressed("fire_primary")
		weapons.fire_secondary = Input.is_action_pressed("fire_secondary")
		weapons.fire_heavy = Input.is_action_pressed("fire_heavy")
		if Input.is_action_just_pressed("cycle_rear"):
			weapons.cycle_rear()
		if Input.is_action_just_pressed("cycle_heavy"):
			weapons.cycle_heavy()
		_weapon_swap(delta)


## The hostile nearest the crosshair inside ASSIST_CONE: {yaw, pitch (car frame), k = angle/cone}.
func _assist_target() -> Dictionary:
	var xf := vehicle.global_transform
	var eye := cams.eye_position() if cams else xf.origin + Vector3.UP
	var inv := xf.basis.inverse()
	var best := {}
	var best_a := deg_to_rad(ASSIST_CONE)
	for n in vehicle.get_tree().get_nodes_in_group("vehicles"):
		var c := n as BBVehicle
		if c == null or c == vehicle or c.is_wrecked or c.team == vehicle.team or c.team == 4:
			continue
		var to := c.global_position + Vector3.UP * 0.5 - eye
		if to.length() > ASSIST_RANGE:
			continue
		var l := inv * to
		var yaw := atan2(-l.x, -l.z)
		var pitch := atan2(l.y, Vector2(l.x, l.z).length())
		var a := Vector2(angle_difference(aim_yaw, yaw), pitch - aim_pitch).length()
		if a < best_a:
			best_a = a
			best = {"yaw": yaw, "pitch": pitch, "k": a / deg_to_rad(ASSIST_CONE)}
	# Helicopters: a wider cone and longer reach (it's a big slow shape that sits ahead in the hover).
	for h in vehicle.get_tree().get_nodes_in_group("helicopters"):
		var heli := h as Helicopter
		var to := heli.global_position + Vector3.UP * 1.2 - eye
		if to.length() > ASSIST_RANGE * 1.3:
			continue
		var l := inv * to
		var yaw := atan2(-l.x, -l.z)
		var pitch := atan2(l.y, Vector2(l.x, l.z).length())
		var a := Vector2(angle_difference(aim_yaw, yaw), pitch - aim_pitch).length()
		if a < best_a * 1.4:
			best_a = a / 1.4
			best = {"yaw": yaw, "pitch": pitch, "k": clampf(a / deg_to_rad(ASSIST_CONE * 1.4), 0.0, 1.0)}
	return best


## Rocket lock: the enemy nearest the crosshair within 7° and 220 m, in clear view.
func _find_lock(eye: Vector3, dir: Vector3) -> Node3D:
	var best: Node3D = null
	var best_a := deg_to_rad(7.0)
	for n in vehicle.get_tree().get_nodes_in_group("vehicles"):
		var c := n as BBVehicle
		if c == null or c == vehicle or c.is_wrecked or c.team == vehicle.team or c.team == 4:
			continue
		var to := c.global_position - eye
		if to.length() > 220.0:
			continue
		var a := dir.angle_to(to)
		if a < best_a:
			best_a = a
			best = c
	for h in vehicle.get_tree().get_nodes_in_group("helicopters"):
		var heli := h as Helicopter
		var to := heli.global_position + Vector3.UP * 1.2 - eye
		if to.length() > 300.0:
			continue
		var a := dir.angle_to(to)
		if a < best_a * 1.5:
			best_a = a / 1.5
			best = heli
	return best


## Pad Y (Moderno): a tap swaps the heavy weapon, holding it 0.4 s swaps the rear item.
var _swap_t := -1.0
var _swap_done := false

func _weapon_swap(delta: float) -> void:
	if Input.is_action_pressed("weapon_swap"):
		_swap_t = maxf(_swap_t, 0.0) + delta
		if _swap_t >= SWAP_HOLD and not _swap_done:
			_swap_done = true
			weapons.cycle_rear()
			swapped.emit(weapons.rear_sel)
	elif _swap_t >= 0.0:
		if not _swap_done:
			weapons.cycle_heavy()
			swapped.emit(weapons.heavy_sel)
		_swap_t = -1.0
		_swap_done = false

const SWAP_HOLD := 0.4
