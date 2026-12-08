extends Node
## A seated driver's hands and head follow the car's steering (2026-12-08). The driver is a merged,
## GPU-skinned mesh (people_gpu.gd, DRIVER clips): this picks a frame of its steering strip from
## the car's steer_input, so a car turning in traffic has someone turning the wheel and looking
## into the bend. Writes only when the frame moves. No class_name: preloaded by occupants.gd.

const _GPU := preload("res://art/people/people_gpu.gd")

var car: Node                       ## BBVehicle
var driver: MeshInstance3D
var _st := 0.0
var _last := -99.0


func _ready() -> void:
	name = "DriverAnim"
	if driver:
		driver.set_instance_shader_parameter("anim_clip", _GPU.strip_data(driver.mesh as ArrayMesh, "drive_steer", 4.0))


func _process(delta: float) -> void:
	if not is_instance_valid(car) or not is_instance_valid(driver) or not driver.is_visible_in_tree():
		return
	# The strip runs from a full left turn (frame 0) to full right (frame 8); hands lag the wheel.
	var want := clampf(float(car.get("steer_input")), -1.0, 1.0)
	if bool(car.get("is_wrecked")):
		want = 0.0
	_st = lerpf(_st, want, 1.0 - exp(-delta * 7.0))
	var f := (_st + 1.0) * 0.5 * float(_GPU.STEER_FRAMES - 1)
	if absf(f - _last) > 0.08:
		_last = f
		driver.set_instance_shader_parameter("anim_clip", _GPU.strip_data(driver.mesh as ArrayMesh, "drive_steer", f))
