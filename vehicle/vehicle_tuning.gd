class_name VehicleTuning
extends Resource
## Every handling number for one car, per BB_VEHICLE_FEEL_SPEC v0.1.
## SI units: kg, m, N, N/m, N·s/m, N·m. Forward is -Z, up is +Y.
## Spring and damper rates are derived from ride frequency and corner mass
## unless an override is set (> 0), so they rescale when mass changes.

@export_group("Body")
@export var mass_stock := 1170.0
@export var armour_mass := 230.0           ## starting kit plates, guns and ammo
@export var size := Vector3(1.8, 1.35, 4.6)
@export var wheelbase := 2.67
@export var track_front := 1.42
@export var track_rear := 1.40
@export_range(0.3, 0.7) var weight_front := 0.55
@export var com_height := 0.48
@export var inertia := Vector3(2700.0, 3300.0, 650.0)  ## pitch (X), yaw (Y), roll (Z)
@export var drag_coefficient := 0.55       ## N per (m/s)^2
@export var rolling_resistance := 0.015    ## x wheel load

@export_group("Suspension")
@export var ride_freq_front := 1.45
@export var ride_freq_rear := 1.55
@export var zeta_bump := 0.42
@export var zeta_rebound := 0.66
@export var spring_override_front := 0.0
@export var spring_override_rear := 0.0
@export var rest_length := 0.30
@export var bump_stop_length := 0.03
@export var bump_stop_factor := 5.0
@export var arb_front := 11000.0
@export var arb_rear := 3000.0
@export var wheel_radius := 0.33
@export var max_damper_speed := 2.5        ## m/s clamp: keeps curbs from launching the car
@export var use_shapecast := false         ## sphere cast instead of a ray (curb zone fallback)

@export_group("Tyres")
@export var peak_mu := 1.05               ## tuned from 0.95 (2026-11-27): 0.95 capped the skidpad at 0.78 g
@export var lateral_curve: Curve           ## slip angle (deg, 0..30 mapped 0..1) -> grip share
@export var longitudinal_curve: Curve      ## slip ratio (0..1) -> grip share
@export var load_sensitivity := 0.08       ## mu drops this much per 100% load above static
@export var long_weight := 0.9             ## friction ellipse: longitudinal axis weight
@export var lat_weight := 1.0
@export var rear_grip := 1.15               ## rear tyre grip x this (wider rear rubber, as muscle cars ran): > 1 keeps the tail behind the nose at the limit
@export var rear_grip_slide_deg := 11.0    ## rear slip where the extra rear grip starts fading (gone 6° later): a real slide is just rubber sliding
@export var low_speed_blend := 3.0         ## m/s
@export var handbrake_rear_lat := 0.55
@export var tyre_relaxation := 0.6         ## m, smooths slip angle (lag ~ length / speed)

@export_group("Drivetrain")
@export var torque_curve: Curve            ## rpm / redline (0..1) -> share of peak torque
@export var peak_torque := 335.0          ## pace tune: period 4.1 is ~290; raised to meet the 9 s 0–100 target
@export var idle_rpm := 800.0
@export var redline_rpm := 4800.0
@export var gear_ratios := PackedFloat32Array([2.50, 1.75, 1.30, 1.00])
@export var reverse_ratio := 3.0
@export var final_drive := 3.20
@export var driveline_efficiency := 0.85
@export var diff_lock := 0.25              ## 0 = open diff
@export var power_oversteer := 0.25        ## throttle eats rear lateral grip in proportion to drive torque vs available grip (low gears)
@export var shift_time := 0.25
@export var upshift_rpm := 4600.0
@export var downshift_rpm := 2000.0
@export var wheel_inertia := 1.4           ## kg·m² per wheel incl. driveline share
@export var engine_brake := 35.0           ## N·m at the crank when off throttle

@export_group("Nitro")
## Nitro v2 (vehicle/nitro.gd). Garage parts lean these through their mods like any other key.
@export var nitro_capacity_s := 6.0        ## seconds of burn in a full bottle
@export var nitro_thrust := 6.5            ## m/s² of shove at low speed, fading to 20% at 240 km/h
@export var nitro_kick := 2.0              ## x the thrust in the first half second of a light (the tranco)
@export var nitro_heat_s := 4.5            ## seconds of burn without a break before it boils
@export var nitro_fill := 1.0              ## x what takedowns and raspões pay into the bottle

@export_group("Ram")
## The para-choque slot (named-part garage, 2026-12-10): x the crash damage this car's nose deals to
## another car, and x the damage its own nose takes when it is the one ramming.
@export var ram_dealt := 1.0
@export var ram_taken := 1.0

@export_group("Steering and brakes")
@export var max_steer_deg := 34.0
@export var steer_deg_at_speed := 10.0
@export var steer_falloff_kmh := 120.0
@export var steer_slip_limit_deg := 7.5    ## turning in stops where the front tyres reach this slip (just past the 7° grip peak); 0 = off
@export var steer_slip_free_deg := 15.0    ## body slip past this (a deliberate slide) lets the steering go to full lock again
@export var steer_rate_in := 0.18          ## s to full lock (keyboard)
@export var steer_rate_out := 0.12         ## s to centre (keyboard)
@export var brake_torque := 4450.0         ## N·m total at full pedal
@export var brake_build_time := 0.15       ## s for line pressure to reach the pedal (lets weight transfer arrive)
@export_range(0.0, 1.0) var brake_bias_front := 0.72
@export var handbrake_torque := 3000.0     ## N·m per rear wheel
@export var handbrake_yaw_assist := 5000.0     ## N·m of yaw torque per unit steer while the handbrake is held (arcade pivot)

@export_group("Assists")
@export_range(0.0, 1.0) var countersteer_assist := 0.3
@export var impact_yaw_damping := 2.3      ## 1/s, yaw-rate bleed for 0.4 s after a side hit
@export var air_self_level := 900.0        ## N·m per rad
@export var air_level_damping := 400.0
@export var flip_seconds := 3.0
@export var flip_damage := 10.0            ## chassis % lost per auto-right


func _init() -> void:
	if lateral_curve == null:
		lateral_curve = make_curve([Vector2(0.0, 0.0), Vector2(7.0 / 30.0, 1.0), Vector2(15.0 / 30.0, 0.85), Vector2(1.0, 0.75)])
	if longitudinal_curve == null:
		longitudinal_curve = make_curve([Vector2(0.0, 0.0), Vector2(0.12, 1.0), Vector2(0.30, 0.85), Vector2(1.0, 0.70)])
	if torque_curve == null:
		# 290 N·m at 2,600 rpm, ~225 at idle, ~200 at the 4,800 redline.
		torque_curve = make_curve([Vector2(0.0, 0.70), Vector2(800.0 / 4800.0, 0.78), Vector2(2600.0 / 4800.0, 1.0), Vector2(1.0, 0.69)])


static func make_curve(points: Array) -> Curve:
	var c := Curve.new()
	for p in points:
		c.add_point(p, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	c.bake()
	return c


func total_mass(armour_condition := 1.0) -> float:
	return mass_stock + armour_mass * armour_condition


## Distance from the front axle back to the CoM, from the weight split.
func com_behind_front_axle() -> float:
	return wheelbase * (1.0 - weight_front)


func corner_mass(front: bool, mass: float) -> float:
	return mass * (weight_front if front else 1.0 - weight_front) * 0.5


func spring_rate(front: bool, mass: float) -> float:
	var o := spring_override_front if front else spring_override_rear
	if o > 0.0:
		return o
	var f := ride_freq_front if front else ride_freq_rear
	return corner_mass(front, mass) * pow(TAU * f, 2.0)


func damper_rate(front: bool, mass: float, rebound: bool) -> float:
	var z := zeta_rebound if rebound else zeta_bump
	return 2.0 * z * sqrt(spring_rate(front, mass) * corner_mass(front, mass))


func lateral_share(slip_deg: float) -> float:
	return lateral_curve.sample_baked(clampf(slip_deg / 30.0, 0.0, 1.0))


func longitudinal_share(slip_ratio: float) -> float:
	return longitudinal_curve.sample_baked(clampf(slip_ratio, 0.0, 1.0))


func engine_torque(rpm: float) -> float:
	return peak_torque * torque_curve.sample_baked(clampf(rpm / redline_rpm, 0.0, 1.0))
