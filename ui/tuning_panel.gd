class_name TuningPanel
extends CanvasLayer
## F4: edits the car's VehicleTuning live. "Save copy" writes a timestamped .tres to
## user://tuning/ so each session's changes are kept (copy the good one into data/tuning/).

@export var vehicle: BBVehicle
var _root: PanelContainer
var _list: VBoxContainer

const FIELDS := [
	"armour_mass", "com_height", "weight_front", "drag_coefficient",
	"ride_freq_front", "ride_freq_rear", "zeta_bump", "zeta_rebound", "arb_front", "arb_rear",
	"peak_mu", "load_sensitivity", "handbrake_rear_lat", "tyre_relaxation",
	"peak_torque", "final_drive", "diff_lock", "shift_time",
	"max_steer_deg", "steer_deg_at_speed", "steer_rate_in", "steer_rate_out",
	"brake_torque", "brake_bias_front", "handbrake_torque",
	"countersteer_assist", "air_self_level",
]


func _ready() -> void:
	layer = 20
	_root = PanelContainer.new()
	_root.position = Vector2(860, 170)
	_root.size = Vector2(400, 520)
	_root.visible = false
	add_child(_root)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400, 520)
	_root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var save := Button.new()
	save.text = "Save copy to user://tuning/"
	save.pressed.connect(_save)
	_list.add_child(save)
	var mgb := CheckBox.new()
	mgb.text = "Manual gearbox (E/Q or bumpers)"
	mgb.toggled.connect(func(on): vehicle.manual_gearbox = on)
	_list.add_child(mgb)
	var sc := CheckBox.new()
	sc.text = "Sphere-cast wheels (curb fallback)"
	sc.toggled.connect(func(on): vehicle.tuning.use_shapecast = on)
	_list.add_child(sc)
	for f in FIELDS:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = f
		l.custom_minimum_size = Vector2(190, 0)
		row.add_child(l)
		var sb := SpinBox.new()
		sb.min_value = -100000
		sb.max_value = 100000
		sb.step = 0.001
		sb.custom_minimum_size = Vector2(170, 0)
		sb.value = vehicle.tuning.get(f)
		sb.value_changed.connect(_set_field.bind(f))
		row.add_child(sb)
		_list.add_child(row)


func _set_field(value: float, field: String) -> void:
	vehicle.tuning.set(field, value)
	vehicle.apply_tuning()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("tuning_panel") and Game.dev_keys():
		_root.visible = not _root.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _save() -> void:
	DirAccess.make_dir_recursive_absolute("user://tuning")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://tuning/hero_coupe_%s.tres" % stamp
	var copy := vehicle.tuning.duplicate(true)
	ResourceSaver.save(copy, path)
	print("Saved tuning copy: ", ProjectSettings.globalize_path(path))
