class_name PlayerDriver
extends Node
## Reads keyboard and gamepad and writes the vehicle's inputs.
## Keyboard steering ramps at the spec's rates (full lock 0.18 s, return 0.12 s);
## the gamepad stick is analog with a deadzone and a light response curve.
## The mouse never steers: it is kept for weapon aim.

@export var vehicle: BBVehicle
@export var stick_deadzone := 0.12
@export var trigger_deadzone := 0.05
@export var stick_exponent := 1.4

var device := 0
var _kb_steer := 0.0
## Stick rest calibration (playtest 2026-12-06, "pulls to the right again" on keyboard): a pad,
## wheel or other joystick whose steer axis rests off-centre past the deadzone used to take over
## the steering. The first reading of each device is its rest; input is measured from there, and
## the pad only takes over once the stick has really moved (or a trigger/button is used).
var _rest := {}                 ## device -> steer axis rest value
var _pad_live := {}             ## device -> true once the stick moved away from rest
var using_pad := false
var hold := false               ## start-line countdown: brakes on, revs allowed
var suspended := false          ## a crash cam's autopilot drives instead (RunController._crash_hold)
var _gearbox_for: BBVehicle      ## the vehicle that got the saved gearbox setting (Options > Jogo)


func _ready() -> void:
	# Options changed (pause menu included): pick up the gearbox setting again.
	Game.display_changed.connect(func(): _gearbox_for = null)


func _physics_process(delta: float) -> void:
	if vehicle == null or suspended:
		if vehicle:
			vehicle.steer_spread = false   # an autopilot steers by fractions of the old lock
		_kb_steer = 0.0
		return
	if _gearbox_for != vehicle:
		_gearbox_for = vehicle
		vehicle.manual_gearbox = str(Game.settings.get("gearbox", "auto")) == "manual"
	var t := vehicle.tuning
	# Keyboard.
	var kb_dir := Input.get_action_raw_strength("steer_right") - Input.get_action_raw_strength("steer_left")
	var kb_throttle := Input.get_action_raw_strength("accelerate")
	var kb_brake := Input.get_action_raw_strength("brake")
	if kb_dir != 0.0:
		if signf(kb_dir) != signf(_kb_steer) and _kb_steer != 0.0:
			_kb_steer = move_toward(_kb_steer, 0.0, delta / t.steer_rate_out)
		_kb_steer = move_toward(_kb_steer, kb_dir, delta / t.steer_rate_in)
	else:
		_kb_steer = move_toward(_kb_steer, 0.0, delta / t.steer_rate_out)
	# Gamepad.
	var pads := Input.get_connected_joypads()
	var pad_steer := 0.0
	var pad_throttle := 0.0
	var pad_brake := 0.0
	if pads.size() > 0:
		device = pads[0]
		var raw := Input.get_joy_axis(device, GameInput.PAD_STEER_AXIS)
		if not _rest.has(device):
			_rest[device] = raw if absf(raw) < 0.5 else 0.0
		var sx: float = raw - float(_rest[device])
		if absf(sx) > 0.35:
			_pad_live[device] = true
		if not _pad_live.get(device, false):
			sx = 0.0
		if absf(sx) > stick_deadzone:
			var m := (absf(sx) - stick_deadzone) / (1.0 - stick_deadzone)
			pad_steer = signf(sx) * pow(m, stick_exponent)
		pad_throttle = _trigger(Input.get_joy_axis(device, GameInput.PAD_THROTTLE_AXIS))
		pad_brake = _trigger(Input.get_joy_axis(device, GameInput.PAD_BRAKE_AXIS))
	if absf(pad_steer) > 0.0 or pad_throttle > 0.0 or pad_brake > 0.0:
		using_pad = true
	elif kb_dir != 0.0 or kb_throttle > 0.0 or kb_brake > 0.0:
		using_pad = false
	vehicle.steer_input = clampf(pad_steer if using_pad else _kb_steer, -1.0, 1.0)
	vehicle.steer_spread = true
	vehicle.throttle_input = maxf(kb_throttle, pad_throttle)
	vehicle.brake_input = maxf(kb_brake, pad_brake)
	vehicle.handbrake_input = Input.is_action_pressed("handbrake")
	if hold:
		vehicle.throttle_input = 0.0
		vehicle.brake_input = 0.0      # brake at a standstill would select reverse
		vehicle.handbrake_input = true
		vehicle.steer_input = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if vehicle == null:
		return
	if event.is_action_pressed("shift_up"):
		vehicle.shift(1)
	elif event.is_action_pressed("shift_down"):
		vehicle.shift(-1)
	elif event.is_action_pressed("gearbox_mode"):
		vehicle.manual_gearbox = not vehicle.manual_gearbox
		Game.settings["gearbox"] = "manual" if vehicle.manual_gearbox else "auto"
		Game.save_settings()


func _trigger(v: float) -> float:
	return clampf((v - trigger_deadzone) / (1.0 - trigger_deadzone), 0.0, 1.0)
