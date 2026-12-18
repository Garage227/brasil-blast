class_name BBVehicle
extends RigidBody3D
## Custom raycast-suspension car on a RigidBody3D (not VehicleBody3D), per BB_VEHICLE_FEEL_SPEC v0.1.
## Origin is the centre of mass. Forward is -Z. All forces are applied in _integrate_forces.
## Drivers (player, autotest, later AI) only write the four inputs below.

signal flipped_and_righted
signal part_condition_changed(part: String, value: float)
signal hit_taken(amount: float, facing: String, attacker: Node)
signal destroyed(by: Node)
signal spiked
## A tyre went bang (radials only): which wheel, who did it, and whether the car rolled.
signal tyre_blown(wheel_id: String, attacker: Node, flipped: bool)
## A critical hit landed on this car: "pneu", "capotou", "motor", "tanque", "motorista", "municao".
signal critical(kind: String, attacker: Node)
## The player shunted this car and it crashed out within the takedown window.
signal taken_down(by: Node, kind: String)

const G := 9.81
const SUBSTEPS := 8
const CarFX := preload("res://art/car_fx.gd")
const _MAYHEM := preload("res://combat/mayhem.gd")
const _OPALA := preload("res://art/opala_art.gd")       ## hero Opala from Blender (2026-12-18), meta "opala" = paint set   ## flying factory parts and thrown drivers (2026-12-09)
const COUNTER_MARGIN_DEG := 6.0   ## counter-steer may reach body slip + this, beyond the speed lock
const FACINGS := ["front", "rear", "left", "right", "top"]
const WHEEL_IDS := ["fl", "fr", "rl", "rr"]

@export var tuning: VehicleTuning
@export var body_color := Color(0.86, 0.40, 0.07)   ## burnt orange, black stripes
@export_enum("coupe", "wagon", "beetle", "besouro", "rival", "cometa", "furacao", "viuva", "sedan", "cab", "police_sedan", "bus", "truck", "van", "pickup", "besouro_civ") var model_kind := "coupe"
@export var team := 0                     ## 0 player, 1 criminals, 2 police, 3 rival (racing)
@export var armour_hp := 70.0             ## hit points per facing at 100% plates
@export var chassis_hp := 140.0           ## hit points of the chassis at 100%
@export var collision_damage := true
## Tyre set on all four wheels: "radial", "runflat" or "blindado" (see Tyres).
## No damage at all while set (the player during a full crash cam, RunController._crash_hold).
var shielded := false
var chassis_floor := 0.0      ## % the chassis can't be shot below (the cold open's Chico lives to the tunnel)
var tyre_kind := "radial"

var is_wrecked := false
var last_attacker: Node = null

# --- Driver inputs ---------------------------------------------------------
var throttle_input := 0.0   ## 0..1
var brake_input := 0.0      ## 0..1
var steer_input := 0.0      ## -1 left .. +1 right
var steer_spread := false   ## PlayerDriver: the stick spans the grip-limited lock (grip pass); others clip at it
var handbrake_input := false
var manual_gearbox := false

# --- Surface (global wet toggle on the track multiplies this) --------------
var surface_multiplier := 1.0

# --- State -------------------------------------------------------------------
var wheels: Array[Wheel] = []
var gear := 1               ## -1 reverse, 0 neutral, 1..n
var engine_rpm := 800.0
## Per-car engine voice (feel pass D4): a recorded set ("v8rec", "sixrec") or a synth loop name
## ("flat4", "four"); empty = by body. engine_pitch nudges the recorded set (bigger engine < 1).
var engine_sound := ""
var engine_pitch := 1.0
var oil_until_ms := 0             ## on an oil slick until this time: tyres barely grip
var shift_timer := 0.0
var steer_angle := 0.0      ## rad, applied at the front wheels (+ = right)
var speed := 0.0            ## m/s, signed along forward
var boosting := false       ## nitro burning (written by the car's Nitro each physics frame)
var nitro: Nitro = null     ## the bottle, on cars that have one (ensure_nitro)
var grounded_count := 0
var g_lateral := 0.0
var g_longitudinal := 0.0
var body_slip_deg := 0.0
var flip_timer := 0.0
var odometer := 0.0

## Part condition 0..100, saved with the car. Damage changes handling numbers.
var condition := {}

var _prev_local_vel := Vector3.ZERO
var _v_pre := Vector3.ZERO        ## velocity entering this physics frame (before the contacts it reports were solved)
var _v_pre_frame := -1
var _mass_now := 1400.0
var _rng := RandomNumberGenerator.new()
var _misfire_timer := 0.0
var _brake_pressure := 0.0
var _hb_timer := 0.0
var _pull_sign := 1.0            ## which way a bent chassis pulls (set by the side hit hardest)
## Lost control (AI cars only): for this many seconds the driver's inputs are replaced by a
## swerve toward _stun_steer. Blowouts, takedowns and a hit driver set it.
var stun := 0.0
var _stun_steer := 0.0
var _grind := 0.0
var _grind_frame := -100
var _stun_shove := false         ## the stun is a shove lurch: coast into it instead of braking
var _stun_hb := false            ## yank the handbrake too (takedowns, a hit driver)
## Takedowns: the player's car shunted this one at this time (ms). A crash, a roll or a wreck
## inside TAKEDOWN_WINDOW counts as the player's takedown.
const TAKEDOWN_WINDOW := 4.0
const SHUNT_KMH := 25.0          ## the player's car must be doing at least this to shove
const SHOVE_CARRY := 0.4       ## extra sideways speed given to a shoved AI car, per m/s of shove
const SHOVE_WOBBLE_DV := 1.2   ## side-shove strength (m/s) that makes an AI driver lurch away (more for harder shoves)
const TAKEDOWN_DV := 1.5         ## how hard (m/s) the shoved car must meet the wall or traffic
const GRIND_S := 0.10             ## seconds scraping a wall at TAKEDOWN_KMH inside the window that also count
const TAKEDOWN_KMH := 34.0       ## and the victim must hit the wall / traffic at least this fast
const PILE_MS := 5000            ## a taken-down car still takes others down this long after the shove
const PILE_DV := 1.8             ## and it must hit them at least this hard (m/s; was 2.5 and 4 s)
## The run can lower that for slow arenas: a container-yard brawl (pancadaria in a zone) runs
## at 40-60 km/h through tight aisles, where 34 km/h impacts were rare (polish 2026-12-08).
static var takedown_kmh := TAKEDOWN_KMH
var last_hit_crash := false      ## the latest apply_hit came from a collision, not a weapon
var _crash_pending := false
## Ram pass (2026-12-06): car-on-car crash damage is worked out from the closing speed the two
## cars had just before they met, shared by mass, and scaled by the facing that took it. Hitting
## with your nose is the strong way to ram (bumper, rails, engine block), a flank is the weak spot.
const RAM_FACING := {"front": 0.6, "rear": 1.0, "left": 1.2, "right": 1.2, "top": 1.0}
const SHOVE_PUSH := 1.0           ## the player must be moving into the victim at least this fast (m/s) to own a shove
var shunt_kmh := 0.0             ## victim's speed when it was shoved
var _td_kmh := 0.0               ## speed of the crash that took it down (pay and callouts scale with it)
var hurt_player_ms := -100000    ## last time this car hurt the player (a takedown on it is revenge)
var shunt_by: Node = null
var shunt_ms := -100000
var _taken_down := false
## Pseudo-random criticals: every hit that doesn't crit banks its chance, so a car you keep
## working on goes critical sooner (no long dry streaks, no lucky first-bullet crits).
var _crit_luck := 0.0
var deform: CarDeform = null       ## dents and parts that come off (null on the old flat models)
var _spark_t := 0.0


class Wheel:
	var id := ""
	var front := false
	var left := false
	var driven := false
	var hardpoint := Vector3.ZERO     ## local, top of travel
	var compression := 0.0
	var prev_compression := 0.0
	var grounded := false
	var contact := Vector3.ZERO       ## world
	var normal := Vector3.UP
	var load := 0.0                   ## N
	var omega := 0.0                  ## rad/s
	var spin := 0.0                   ## visual angle
	var slip_angle := 0.0             ## deg, relaxed
	var slip_ratio := 0.0
	var grip_share := 0.0
	var fx := 0.0
	var fy := 0.0
	var surface := 1.0
	var surface_name := "asphalt"
	var visual: Node3D
	var visual_len := 0.0
	var static_load := 0.0
	var rim := false                  ## blown radial: rolling on the rim
	var lost := false                 ## the wheel came off: the corner drags on its hub
	var rim_hp := 30.0                ## what a bare rim takes before an AI car's wheel lets go
	var radius := 0.33


func _ready() -> void:
	if tuning == null:
		tuning = load("res://data/tuning/hero_coupe.tres") as VehicleTuning
		if tuning == null:
			tuning = VehicleTuning.new()
	for id in WHEEL_IDS:
		condition["tyre_" + id] = 100.0
		condition["susp_" + id] = 100.0
	for f in FACINGS:
		condition["armour_" + f] = 100.0
	condition["engine"] = 100.0
	condition["brakes"] = 100.0
	condition["chassis"] = 100.0

	_rng.randomize()
	can_sleep = false
	continuous_cd = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	pm.bounce = 0.0
	physics_material_override = pm
	collision_layer = 1 | 2
	collision_mask = 1 | 2 | 4
	contact_monitor = true
	max_contacts_reported = 6
	add_to_group("vehicles")

	_build_wheels()
	_build_body()
	apply_tuning()
	var dfx := DamageFX.new()
	dfx.name = "DamageFX"
	add_child(dfx)
	if CarDeform.enabled_for(self):
		deform = CarDeform.new()
		deform.name = "CarDeform"
		add_child(deform)
	var audio := CarAudio.new()
	audio.vehicle = self
	add_child(audio)


## Re-derive mass, inertia and static loads. Call after editing the tuning or condition.
func apply_tuning() -> void:
	var t := tuning
	var armour := 0.0
	for f in FACINGS:
		armour += t.armour_mass / FACINGS.size() * condition["armour_" + f] / 100.0
	_mass_now = t.mass_stock + armour
	mass = _mass_now
	inertia = t.inertia * (_mass_now / 1400.0)
	var ahead := t.com_behind_front_axle()
	var behind := t.wheelbase - ahead
	for w in wheels:
		var k := t.spring_rate(w.front, _mass_now)
		var cm := t.corner_mass(w.front, _mass_now)
		w.static_load = cm * G
		var sag := w.static_load / k
		var len_rest := t.rest_length - sag
		var half := (t.track_front if w.front else t.track_rear) * 0.5
		var y := (t.wheel_radius - t.com_height) + len_rest
		w.hardpoint = Vector3(-half if w.left else half, y, -ahead if w.front else behind)
	sync_tyres()


func _build_wheels() -> void:
	wheels.clear()
	for id in WHEEL_IDS:
		var w := Wheel.new()
		w.id = id
		w.front = id.begins_with("f")
		w.left = id.ends_with("l")
		w.driven = not w.front
		w.radius = tuning.wheel_radius if tuning else 0.33
		var mi := MeshInstance3D.new()
		mi.name = "Wheel_" + id
		mi.mesh = CarArt.wheel_mesh(model_kind, body_color, tuning.wheel_radius if tuning else 0.33)
		add_child(mi)
		w.visual = mi
		wheels.append(w)


func _build_body() -> void:
	var t := tuning
	var ground := -t.com_height
	var lower := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(t.size.x, 0.62, t.size.z)
	lower.shape = lb
	lower.position = Vector3(0, ground + 0.19 + 0.31, 0.2)
	if model_kind in ["bus", "truck", "van", "pickup"]:
		# Work vehicles are built around their axles: centre the box on the body.
		var a0 := -t.com_behind_front_axle()
		lower.position.z = (a0 + a0 + t.wheelbase) * 0.5 + 0.15
	add_child(lower)
	var upper := CollisionShape3D.new()
	var ub := BoxShape3D.new()
	ub.size = Vector3(t.size.x - 0.3, 0.52, 2.1)
	upper.shape = ub
	upper.position = Vector3(0, ground + 0.81 + 0.26, 0.45)
	if t.size.y > 1.7:
		# Vans, trucks and buses: the upper box covers the whole tall body.
		ub.size = Vector3(t.size.x - 0.1, t.size.y - 0.81, t.size.z - 0.3)
		upper.position = Vector3(0, ground + 0.81 + ub.size.y * 0.5, lower.position.z)
	add_child(upper)
	var ahead := t.com_behind_front_axle()
	var model := CarArt.build(model_kind, body_color, ground, t.size, Vector2(-ahead, t.wheelbase - ahead))
	model.name = "Model"
	add_child(model)
	if has_meta("opala"):
		# The Blender Opala brings its own wells, engine bay, boot tub and cabin.
		if CarParts.detail:
			Occupants.fill(self, model)
			var cab := get_node_or_null("Cabin")
			if cab:
				remove_child(cab)
				cab.queue_free()
		_OPALA.dress(self, model, str(get_meta("opala")))
	elif CarParts.detail:
		Occupants.fill(self, model)
		CarUnder.fill(self, model)      # closed wheel wells, suspension, floor, engine bay (2026-12-07)
	# Contact shadow on the road under the body and each tyre; tyre smoke, dust, spray (2026-12-09).
	add_child(CarFX.VehicleFX.new())
	update_wear()


# =============================================================================
# Physics
# =============================================================================

var _last_good := Transform3D.IDENTITY
var nan_resets := 0                ## tests and the bug report read it

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	# NaN guard (signal-11 hunt, 2026-12-08): a body that goes non-finite in a pile-up poisons
	# its audio pitch, ray casts and the AI. Put it back where it last was, at rest.
	if not (state.linear_velocity.is_finite() and state.angular_velocity.is_finite() and state.transform.origin.is_finite()) \
			or not is_finite(engine_rpm):
		nan_resets += 1
		if nan_resets == 1:
			push_warning("vehicle %s went non-finite; reset to its last good transform" % name)
		state.transform = _last_good
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		engine_rpm = tuning.idle_rpm if tuning else 800.0
		return
	_last_good = state.transform
	var t := tuning
	var dt := state.step
	var xf := state.transform
	var up := xf.basis.y
	var fwd := -xf.basis.z
	var right := xf.basis.x
	var lin := state.linear_velocity
	var ang := state.angular_velocity
	var space := state.get_space_state()
	_v_pre = _prev_local_vel
	_v_pre_frame = Engine.get_physics_frames()

	# A stunned AI driver has lost the car: off the throttle, sawing at the wheel.
	if stun > 0.0:
		stun -= dt
		if ai_controlled and not is_wrecked:
			throttle_input = 0.0
			brake_input = 0.0 if _stun_shove else 0.25
			steer_input = _stun_steer
			handbrake_input = _stun_hb and stun > 0.5

	speed = lin.dot(fwd)
	var speed_abs := lin.length()
	var kmh := absf(speed) * 3.6

	# --- Steering angle (speed-sensitive lock + counter-steer assist + chassis pull)
	var lock := deg_to_rad(lerpf(t.max_steer_deg, t.steer_deg_at_speed, clampf(kmh / t.steer_falloff_kmh, 0.0, 1.0)))
	var v_planar := lin - up * lin.dot(up)
	body_slip_deg = 0.0
	var assist := 0.0
	if speed_abs > 4.0 and speed > 0.0:
		var beta := atan2(v_planar.dot(right), v_planar.dot(fwd))
		body_slip_deg = rad_to_deg(beta)
		var w_slide := smoothstep(deg_to_rad(3.0), deg_to_rad(10.0), absf(beta))
		assist = beta * t.countersteer_assist * w_slide
	# A deliberate handbrake turn shouldn't be fought by the assist.
	_hb_timer = 0.4 if handbrake_input else maxf(0.0, _hb_timer - dt)
	if _hb_timer > 0.0:
		assist = 0.0
	# A badly bent chassis (below 40%) pulls gently toward the side that took the damage.
	var bent := clampf((40.0 - condition["chassis"]) / 40.0, 0.0, 1.0)
	var chassis_pull: float = deg_to_rad(0.5) * bent * _pull_sign / (1.0 + absf(speed) * 0.05)
	# Counter-steer allowance (feel pass D3): the speed-sensitive lock only limits turning INTO a
	# corner. Steering against a slide may go as far as the body slip plus a few degrees, so the
	# fronts can line up with where the car is travelling and a slide at speed stays catchable.
	var in_lock := lock
	if body_slip_deg != 0.0 and signf(steer_input) == signf(body_slip_deg):
		in_lock = maxf(lock, minf(deg_to_rad(t.max_steer_deg), deg_to_rad(absf(body_slip_deg) + COUNTER_MARGIN_DEG)))
	# Grip-limited lock (grip pass, Daniel 2026-12-10: "no corner is ever possible to be turned into").
	# Full keyboard lock used to put the fronts 16-23 deg past where the tyre grips best (~7 deg), so
	# they ploughed and screeched and the car turned less than it could. Turning INTO a corner, full
	# lock now sits where the front tyres reach their grip peak, measured from where the front axle is
	# really travelling, so full lock is the fastest turn the car can make. The whole input range is
	# spread over that lock (not clipped), so a pad stick has its full travel: half stick is half the
	# grip-limited angle. It never steers for the player: it only trims how far they turn in, and it
	# lets go for slow manoeuvres, handbrake turns and deliberate slides past steer_slip_free_deg.
	if t.steer_slip_limit_deg > 0.0 and speed > 3.0 and _hb_timer <= 0.0 and steer_input != 0.0:
		var p_front := fwd * t.com_behind_front_axle()
		var v_front := lin + ang.cross(p_front)
		var theta_f := atan2(v_front.dot(right), maxf(v_front.dot(fwd), 0.5))
		var room := deg_to_rad(t.steer_slip_limit_deg)
		var cap := maxf(0.0, signf(steer_input) * theta_f + room)
		var w_lim := smoothstep(3.0, 7.0, speed) * (1.0 - smoothstep(t.steer_slip_free_deg, t.steer_slip_free_deg + 8.0, absf(body_slip_deg)))
		if steer_spread:
			in_lock = lerpf(in_lock, minf(in_lock, cap), w_lim)
		else:
			# AI drivers and scripted tests steer by fractions of the old lock: clip, don't rescale.
			var r0 := absf(steer_input) * in_lock
			in_lock *= lerpf(1.0, minf(r0, cap) / maxf(r0, 0.0001), w_lim)
	var raw_steer := steer_input * in_lock
	steer_angle = clampf(raw_steer + assist, -deg_to_rad(t.max_steer_deg), deg_to_rad(t.max_steer_deg)) + chassis_pull + _tyre_pull()

	# --- Suspension rays
	var was_airborne := grounded_count == 0
	grounded_count = 0
	for w in wheels:
		_cast_wheel(w, xf, up, space)
		if w.grounded:
			grounded_count += 1

	if was_airborne and grounded_count > 0:
		if _air_time > 0.35 and Feel.is_player(self):
			Feel.landing(-lin.dot(Vector3.UP))
		_air_time = 0.0
	elif grounded_count == 0:
		_air_time += dt

	# --- Spring, damper, bump stop, anti-roll
	var chassis_c: float = condition["chassis"] / 100.0
	var arb_mul := lerpf(0.6, 1.0, chassis_c)
	var loads := [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var w := wheels[i]
		if not w.grounded:
			w.load = 0.0
			continue
		var sc: float = condition["susp_" + w.id] / 100.0
		var k := t.spring_rate(w.front, _mass_now) * lerpf(0.75, 1.0, sc)
		var vel := clampf((w.compression - w.prev_compression) / dt, -t.max_damper_speed, t.max_damper_speed)
		var c := t.damper_rate(w.front, _mass_now, vel < 0.0) * lerpf(0.5, 1.0, sc)
		var f := k * w.compression + c * vel
		var bump_start := t.rest_length - t.bump_stop_length
		if w.compression > bump_start:
			f += k * t.bump_stop_factor * (w.compression - bump_start)
		loads[i] = f
	for axle in [[0, 1], [2, 3]]:
		var a: Wheel = wheels[axle[0]]
		var b: Wheel = wheels[axle[1]]
		var kr := (t.arb_front if a.front else t.arb_rear) * arb_mul
		var d := (a.compression if a.grounded else 0.0) - (b.compression if b.grounded else 0.0)
		if a.grounded:
			loads[axle[0]] += kr * d
		if b.grounded:
			loads[axle[1]] -= kr * d
	for i in 4:
		var w := wheels[i]
		w.load = maxf(0.0, loads[i])
		if w.grounded and w.load > 0.0:
			state.apply_force(up * w.load, w.contact - xf.origin)

	# --- Drivetrain torque for this tick
	_update_gearbox(dt)
	var drive_torque := _drive_torque(dt)  # at the axle, N·m, signed by gear

	# --- Tyres
	var brake_c: float = condition["brakes"] / 100.0
	var pedal_b := throttle_input if gear == -1 else brake_input
	_brake_pressure = move_toward(_brake_pressure, pedal_b, dt / maxf(t.brake_build_time, 0.001)) if pedal_b > _brake_pressure else pedal_b
	var total_brake := t.brake_torque * _brake_pressure * lerpf(0.7, 1.0, brake_c)
	var sub_dt := dt / SUBSTEPS
	var r := t.wheel_radius

	var frames := []
	for w in wheels:
		var steer := steer_angle if w.front else 0.0
		var sc: float = condition["susp_" + w.id] / 100.0
		steer += deg_to_rad(1.5) * (1.0 - sc) * (-1.0 if w.left else 1.0)
		var wf := fwd.rotated(up, -steer)
		var n := w.normal if w.grounded else up
		wf = (wf - n * wf.dot(n)).normalized()
		var wr := wf.cross(n)
		var pv := lin + ang.cross((w.contact if w.grounded else xf * w.hardpoint) - xf.origin)
		frames.append([wf, wr, pv.dot(wf), pv.dot(wr), n])

	# Longitudinal: integrate wheel spin in substeps against the tyre.
	var fx_acc := [0.0, 0.0, 0.0, 0.0]
	var mu := [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var w := wheels[i]
		mu[i] = _wheel_mu(w)
	for s in SUBSTEPS:
		var tl := 0.0
		var tr := 0.0
		if drive_torque != 0.0:
			var dw := wheels[2].omega - wheels[3].omega
			var bias := t.diff_lock * absf(drive_torque) + 20.0
			var transfer := clampf(dw * 400.0, -bias, bias) if t.diff_lock > 0.0 else 0.0
			tl = drive_torque * 0.5 - transfer * 0.5
			tr = drive_torque * 0.5 + transfer * 0.5
		for i in 4:
			var w := wheels[i]
			var v_long: float = frames[i][2]
			var fmax: float = mu[i] * w.load
			var fx := 0.0
			if w.grounded and fmax > 0.0:
				var sr := (w.omega * r - v_long) / maxf(absf(v_long), 1.0)
				fx = signf(sr) * t.longitudinal_share(absf(sr)) * fmax
				# Never let the tyre overshoot syncing the wheel to the road in one substep.
				var sync := absf(w.omega * r - v_long) / r * t.wheel_inertia / sub_dt
				fx = clampf(fx, -sync / r, sync / r)
				w.slip_ratio = sr
			else:
				w.slip_ratio = 0.0
			var t_drive := (tl if w.id == "rl" else tr) if w.driven else 0.0
			var om := w.omega + (t_drive - fx * r) / t.wheel_inertia * sub_dt
			var tb := total_brake * (t.brake_bias_front if w.front else 1.0 - t.brake_bias_front) * 0.5
			if handbrake_input and not w.front:
				tb += t.handbrake_torque
			var db := tb / t.wheel_inertia * sub_dt
			if absf(om) <= db:
				om = 0.0
			else:
				om -= signf(om) * db
			w.omega = om
			fx_acc[i] += fx
	# Lateral + combine + apply.
	for i in 4:
		var w := wheels[i]
		var wf: Vector3 = frames[i][0]
		var wr: Vector3 = frames[i][1]
		var v_long: float = frames[i][2]
		var v_lat: float = frames[i][3]
		var fx: float = fx_acc[i] / SUBSTEPS
		w.fx = fx
		if not w.grounded or w.load <= 0.0:
			w.fy = 0.0
			w.grip_share = 0.0
			w.slip_angle = 0.0
			continue
		var fmax: float = mu[i] * w.load
		var alpha := rad_to_deg(atan2(v_lat, maxf(absf(v_long), 0.5)))
		var vmag := Vector2(v_long, v_lat).length()
		w.slip_angle += (alpha - w.slip_angle) * clampf(vmag * dt / t.tyre_relaxation, 0.05, 1.0)
		var lat_mu := 1.0
		if w.driven and drive_torque > 0.0 and throttle_input > 0.5 and not ai_controlled:
			# Power oversteer: torque near what the tyre can carry pushes the rear wide. Only past
			# half throttle, so holding a steady line on part throttle stays planted.
			var share := clampf(absf(drive_torque) * 0.5 / maxf(mu[i] * _mass_now * G * 0.25 * r, 1.0), 0.0, 1.0)
			var floor_it := clampf((throttle_input - 0.5) / 0.5, 0.0, 1.0)
			lat_mu *= 1.0 - t.power_oversteer * share * share * floor_it
		if handbrake_input and not w.front:
			lat_mu = t.handbrake_rear_lat
		var fy_hi := -signf(w.slip_angle) * t.lateral_share(absf(w.slip_angle)) * fmax * lat_mu * t.lat_weight
		var cm := w.load / G
		var fy_lo := clampf(-v_lat * cm / dt * 0.5, -fmax, fmax)
		var blend := clampf(vmag / t.low_speed_blend, 0.0, 1.0)
		var fy := lerpf(fy_lo, fy_hi, blend)
		# Friction ellipse, longitudinal priority.
		var lx := clampf(fx / fmax * t.long_weight, -1.0, 1.0)
		var fy_lim := fmax * lat_mu * sqrt(maxf(0.0, 1.0 - lx * lx))
		fy = clampf(fy, -fy_lim, fy_lim)
		w.fy = fy
		w.grip_share = Vector2(fx, fy).length() / maxf(fmax, 1.0)
		# Rolling resistance.
		var rr: float = t.rolling_resistance * w.load * clampf(absf(v_long) / 0.5, 0.0, 1.0) * float(Tyres.spec(tyre_kind).rr)
		if w.lost:
			rr *= 14.0
		elif w.rim:
			rr *= 6.0
		elif condition["tyre_" + w.id] < Tyres.LEAK:
			rr *= 2.0 if tyre_kind == "radial" else 1.4
		var force := wf * (fx - signf(v_long) * rr) + wr * fy
		state.apply_force(force, w.contact - xf.origin)

	# --- Handbrake pivot assist: lets a held handbrake + steer swing the tail round.
	if handbrake_input and grounded_count >= 2 and absf(speed) > 3.0:
		var sp_w := clampf(absf(speed) / 12.0, 0.0, 1.0)
		state.apply_torque(-up * steer_input * t.handbrake_yaw_assist * sp_w)

	# --- Nitro: a shove along the nose while it burns (grounded, rolling forward); see Nitro.
	if nitro and boosting and grounded_count >= 2 and speed > 2.0 and not is_wrecked:
		state.apply_central_force(fwd * _mass_now * nitro.accel(kmh))

	# --- Aero drag
	state.apply_central_force(-lin * lin.length() * t.drag_coefficient)

	# --- Air control: no steering, gentle self-level
	if grounded_count == 0:
		var axis := up.cross(Vector3.UP)
		var ang_flat := ang - Vector3.UP * ang.dot(Vector3.UP)
		state.apply_torque(axis * t.air_self_level * (_mass_now / 1400.0) - ang_flat * t.air_level_damping)

	# --- Impact stability: side contacts (cars, walls) shouldn't spin the car like a top.
	_impact_stability(state, up)

	# --- Collision damage from contact impulses (walls, ramming)
	if collision_damage and not is_wrecked:
		_collision_damage(state, xf)

	# --- Telemetry
	# World-frame acceleration projected on the body axes (includes centripetal).
	var acc_w := (lin - _prev_local_vel) / dt
	_prev_local_vel = lin
	g_lateral = lerpf(g_lateral, acc_w.dot(right) / G, 0.15)
	g_longitudinal = lerpf(g_longitudinal, acc_w.dot(fwd) / G, 0.15)
	odometer += speed_abs * dt


func _cast_wheel(w: Wheel, xf: Transform3D, up: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var t := tuning
	var from := xf * w.hardpoint
	var reach := t.rest_length + w.radius
	w.prev_compression = w.compression
	var hit := {}
	if t.use_shapecast:
		hit = _sphere_cast(from, up, reach, space, w.radius)
	else:
		var q := PhysicsRayQueryParameters3D.create(from, from - up * reach, 1)
		q.exclude = [get_rid()]
		hit = space.intersect_ray(q)
	if hit.is_empty():
		w.grounded = false
		w.compression = 0.0
		w.contact = from - up * reach
		w.normal = up
		return
	var dist := from.distance_to(hit.position)
	if t.use_shapecast:
		dist = hit.distance
	w.grounded = true
	w.compression = clampf(t.rest_length - (dist - w.radius), 0.0, t.rest_length)
	w.contact = hit.position
	w.normal = hit.normal
	var col: Object = hit.collider
	w.surface_name = "asphalt"
	w.surface = 1.0
	if col and col.has_meta("surface_grip"):
		w.surface = col.get_meta("surface_grip")
		w.surface_name = col.get_meta("surface_name", "asphalt")
	if oil_until_ms > Time.get_ticks_msec():
		w.surface *= OilSlick.GRIP
		w.surface_name = "oil"


func _sphere_cast(from: Vector3, up: Vector3, reach: float, space: PhysicsDirectSpaceState3D, r: float) -> Dictionary:
	var sph := SphereShape3D.new()
	sph.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.transform = Transform3D(Basis(), from + up * 0.0)
	q.motion = -up * (reach - r)
	q.exclude = [get_rid()]
	q.collision_mask = 1
	var res := space.cast_motion(q)
	if res[1] >= 1.0:
		return {}
	var centre := from - up * (reach - r) * res[1]
	q.transform = Transform3D(Basis(), centre - up * 0.01)
	q.motion = Vector3.ZERO
	var info := space.get_rest_info(q)
	if info.is_empty():
		return {}
	var obj := instance_from_id(info.collider_id)
	return {"position": info.point, "normal": info.normal, "collider": obj, "distance": from.distance_to(centre) + r}


func _wheel_mu(w: Wheel) -> float:
	var t := tuning
	if w.lost:
		return t.peak_mu * 0.22 * w.surface      # steel hub on tarmac
	var cond: float = condition["tyre_" + w.id]
	var ts := Tyres.spec(tyre_kind)
	var tyre := lerpf(0.85, 1.0, clampf((cond - Tyres.LEAK) / (100.0 - Tyres.LEAK), 0.0, 1.0))
	if cond <= 0.0:
		tyre = float(ts.flat_mu)
	elif cond < Tyres.LEAK:
		tyre = lerpf(maxf(float(ts.flat_mu), 0.62), 0.85, cond / Tyres.LEAK)
	tyre *= 1.0 + float(ts.mu)
	var over := maxf(0.0, w.load / maxf(w.static_load, 1.0) - 1.0)
	var sens := maxf(0.5, 1.0 - t.load_sensitivity * over)
	# Wider rear rubber holds the tail behind the nose while the car is gripping; once the rear is
	# really sliding (a deliberate power or handbrake slide) it is just rubber sliding, so the slide holds.
	var rear := 1.0
	if not w.front:
		rear = lerpf(t.rear_grip, 1.0, smoothstep(t.rear_grip_slide_deg, t.rear_grip_slide_deg + 6.0, absf(w.slip_angle)))
	return t.peak_mu * tyre * sens * w.surface * surface_multiplier * rear


func driven_rpm() -> float:
	var t := tuning
	var om := (wheels[2].omega + wheels[3].omega) * 0.5
	var ratio := _ratio()
	return absf(om * ratio * t.final_drive) * 60.0 / TAU


func road_rpm() -> float:
	return absf(speed / tuning.wheel_radius * _ratio() * tuning.final_drive) * 60.0 / TAU


func _ratio() -> float:
	var t := tuning
	if gear == -1:
		return t.reverse_ratio
	if gear <= 0:
		return 0.0
	return t.gear_ratios[gear - 1]


func _update_gearbox(dt: float) -> void:
	var t := tuning
	shift_timer = maxf(0.0, shift_timer - dt)
	# Reverse logic: hold brake at a standstill to back up.
	if gear >= 1 and absf(speed) < 0.8 and brake_input > 0.3 and throttle_input < 0.05:
		gear = -1
	elif gear == -1 and absf(speed) < 0.8 and throttle_input > 0.3 and brake_input < 0.05:
		gear = 1
	if gear < 1 or manual_gearbox or shift_timer > 0.0:
		return
	# Shift on road speed, not wheel speed, so wheelspin doesn't make the box hunt.
	var rpm := road_rpm()
	if rpm > t.upshift_rpm and gear < t.gear_ratios.size() and throttle_input > 0.1:
		gear += 1
		shift_timer = t.shift_time
	elif rpm < t.downshift_rpm and gear > 1:
		gear -= 1
		shift_timer = t.shift_time * 0.6


func shift(delta_gear: int) -> void:
	var n := tuning.gear_ratios.size()
	var g := clampi(gear + delta_gear, 1, n)
	if g != gear:
		gear = g
		shift_timer = tuning.shift_time


## Axle torque this tick (N·m), signed: + drives forward.
func _drive_torque(dt: float) -> float:
	var t := tuning
	var ratio := _ratio()
	var wheel_rpm := driven_rpm()
	var pedal := throttle_input if gear >= 1 else brake_input
	# Clutch slip at launch: the engine holds a launch rpm until the wheels catch up.
	var launch := t.idle_rpm + pedal * 1800.0
	engine_rpm = lerpf(engine_rpm, maxf(wheel_rpm, launch if gear == 1 or gear == -1 else t.idle_rpm), clampf(dt * 12.0, 0.0, 1.0))
	if ratio == 0.0 or shift_timer > 0.0:
		return 0.0
	var eng: float = condition["engine"] / 100.0
	var tq := t.engine_torque(engine_rpm) * pedal * lerpf(0.6, 1.0, eng)
	if eng < 0.2:
		_misfire_timer -= dt
		if _misfire_timer <= 0.0:
			_misfire_timer = _rng.randf_range(0.05, 0.4)
		if _misfire_timer < 0.08:
			tq = 0.0
	if wheel_rpm > t.redline_rpm:
		tq = 0.0
	# Engine braking off throttle; the driver declutches under hard braking.
	if pedal < 0.05 and wheel_rpm > t.idle_rpm * 1.2 and brake_input < 0.3:
		tq = -t.engine_brake
	var axle := tq * ratio * t.final_drive * t.driveline_efficiency
	return -axle if gear == -1 else axle


# =============================================================================
# Frame-rate side: visuals, flips
# =============================================================================

func _process(delta: float) -> void:
	var t := tuning
	for w in wheels:
		var length := t.rest_length - w.compression
		w.visual_len = lerpf(w.visual_len, length, clampf(delta * 30.0, 0.0, 1.0))
		w.spin = fmod(w.spin + w.omega * delta, TAU)
		var steer := steer_angle if w.front else 0.0
		var b := Basis(Vector3.UP, -steer) * Basis(Vector3.RIGHT, -w.spin)
		if w.rim:
			b = b * Basis.from_scale(Vector3(0.9, Tyres.RIM_RADIUS, Tyres.RIM_RADIUS))
		w.visual.transform = Transform3D(b, w.hardpoint - Vector3.UP * w.visual_len)
	_rim_sparks(delta)


func _physics_process(delta: float) -> void:
	if is_wrecked:
		return
	var upright := global_transform.basis.y.dot(Vector3.UP)
	if _fuse > 0.0:
		_fuse -= delta
		_spark_t -= delta
		if _spark_t <= 0.0:
			_spark_t = 0.08
			Effects.sparks(get_parent(), global_transform * Vector3(0, 0.1 - tuning.com_height + 0.6, tuning.size.z * 0.5), true)
		if _fuse <= 0.0:
			_fuel_tank_blows()
			return
	if upright < 0.45 and has_meta("bed_gunner") and team != 0:
		# Rolling over (or up on two wheels and going): the bed gunner can't hold on.
		_MAYHEM.throw_gunner(self, global_transform.basis.y * -3.0 + Vector3.UP * 4.0)
	if upright < 0.25 and _shunt_live() and not _taken_down and shunt_kmh >= 35.0:
		_td_kmh = shunt_kmh
		_takedown("capotou")
	if upright < 0.35 and linear_velocity.length() < 5.0 / 3.6 * 3.0:
		flip_timer += delta
		if flip_timer > tuning.flip_seconds:
			right_car()
			damage_part("chassis", tuning.flip_damage)
			flipped_and_righted.emit()
	else:
		flip_timer = 0.0


func right_car() -> void:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = Vector3.FORWARD
	var p := global_position + Vector3.UP * 1.2
	teleport(Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), p))
	flip_timer = 0.0


## Give this car a nitro bottle (the player's car; pega rivals), filled to `fill` of a full one.
func ensure_nitro(fill := 0.0) -> Nitro:
	if nitro == null:
		nitro = Nitro.new()
		nitro.vehicle = self
		nitro.own = Feel.is_player(self) or team == 0
		add_child(nitro)
	nitro.amount = clampf(fill, 0.0, 1.0)
	return nitro


func teleport(xf: Transform3D) -> void:
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_local_vel = Vector3.ZERO
	for w in wheels:
		w.omega = 0.0
		w.compression = 0.0
		w.prev_compression = 0.0
		w.slip_angle = 0.0
	gear = 1
	shift_timer = 0.0


## Rolling hand-off (Daniel 2026-12-10: "after opening cutscene players car should be running
## continuing the chase, not spawned"): the car comes in already at `kmh` along its nose, wheels
## turning with the road, in the gear that speed wants. Call after teleport().
func rolling_start(kmh: float) -> void:
	var v := kmh / 3.6
	var lin := -global_transform.basis.z * v
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, lin)
	linear_velocity = lin
	_prev_local_vel = lin
	speed = v
	for w in wheels:
		w.omega = v / w.radius
	var t := tuning
	if t:
		gear = 1
		while gear < t.gear_ratios.size() and v / t.wheel_radius * _ratio() * t.final_drive * 60.0 / TAU > t.upshift_rpm * 0.92:
			gear += 1
		engine_rpm = road_rpm()
	shift_timer = 0.0


var _lights: Array[Light3D] = []


## Headlights and tail-lights: the "modern" lighting layer, on at night.
func set_lights(on: bool) -> void:
	if _lights.is_empty():
		var g := -tuning.com_height
		for x in [-0.55, 0.55]:
			var s := SpotLight3D.new()
			s.position = Vector3(x, g + 0.62, -2.2)
			s.rotation_degrees = Vector3(-4, 0, 0)
			s.light_color = Color(1.0, 0.93, 0.75)
			s.light_energy = 14.0
			s.spot_range = 90.0
			s.spot_angle = 28.0
			s.spot_attenuation = 0.8
			s.shadow_enabled = false
			s.distance_fade_enabled = true
			s.distance_fade_begin = 160.0
			s.distance_fade_length = 40.0
			add_child(s)
			_lights.append(s)
		var tail := OmniLight3D.new()
		tail.position = Vector3(0, g + 0.62, 2.7)
		tail.light_color = Color(1.0, 0.1, 0.05)
		tail.light_energy = 0.8
		tail.omni_range = 3.0
		tail.distance_fade_enabled = true
		tail.distance_fade_begin = 60.0
		tail.distance_fade_length = 20.0
		add_child(tail)
		_lights.append(tail)
	for l in _lights:
		l.visible = on


# =============================================================================
# Combat damage: per-facing armour over chassis HP, components take hits
# =============================================================================

var _impact_cooldown := 0.0
var _knock_cd := 0.0
var _tank_blown := false
var _hit_at := Vector3.ZERO        ## where the last hit landed (world), for the wreck's crumple
var _hit_impact := false
## The wreck's second stage has played (the crash cam waits for it before it lets go).
var tank_done := false
var _hit_dir := Vector3.ZERO      ## flat world direction of the last hit (attacker -> this car)


## Car-frame direction from a world contact point toward the car's centre: where a hit throws the head.
func _away_from(xf: Transform3D, world_point: Vector3) -> Vector3:
	var d := xf.basis.inverse() * (xf.origin - world_point)
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


## Velocity this car had before this frame's contacts were solved. Safe to read from another car
## in its own physics callback whichever of the two ran first.
func pre_impact_velocity() -> Vector3:
	return _v_pre if _v_pre_frame == Engine.get_physics_frames() else _prev_local_vel


## The speed change a crash can physically give this car: closing speed along the contact, shared
## by mass (a perfectly plastic hit). Contact impulses can spike far above this when a car keeps
## pushing into another (penetration recovery), which used to turn a gentle nudge into a big hit.
func _crash_dv(other: Object, where: Vector3, nrm: Vector3) -> float:
	var v_me := pre_impact_velocity()
	if other is BBVehicle:
		var o := other as BBVehicle
		var d := o.global_position - global_position
		d.y = 0.0
		if d.length() < 0.05:
			return 0.0
		var closing := maxf(0.0, (v_me - o.pre_impact_velocity()).dot(d.normalized()))
		return closing * o.mass / (mass + o.mass)
	if other is RigidBody3D:
		var rb := other as RigidBody3D
		var closing := absf((v_me - rb.linear_velocity).dot(nrm))
		return closing * rb.mass / (mass + rb.mass)
	return absf(v_me.dot(nrm)) if nrm.length() > 0.1 else v_me.length()


func _collision_damage(state: PhysicsDirectBodyState3D, xf: Transform3D) -> void:
	_impact_cooldown = maxf(0.0, _impact_cooldown - state.step)
	_knock_cd = maxf(0.0, _knock_cd - state.step)
	var total := Vector3.ZERO
	var where := Vector3.ZERO
	var nrm := Vector3.ZERO
	var other: Object = null
	var best := 0.0
	var wsum := 0.0
	# Strongest contact with another car, kept apart: a pile-up hit often arrives in the same frame
	# as a stronger contact with the ground or a panel the wreck just threw, and the takedown chain
	# must still see the car (tyre_test "pile-up" failed about half the runs after the crash pass).
	var car: BBVehicle = null
	var car_imp := 0.0
	var car_nrm := Vector3.ZERO
	for i in state.get_contact_count():
		var imp := state.get_contact_impulse(i)
		var col := state.get_contact_collider_object(i)
		if col is BBVehicle and imp.length() > car_imp:
			car = col as BBVehicle
			car_imp = imp.length()
			car_nrm = state.get_contact_local_normal(i)
		if imp.length() > best:
			best = imp.length()
			nrm = state.get_contact_local_normal(i)
			other = state.get_contact_collider_object(i)
		# Impulse-weighted centre of the contact patch: box-on-box manifolds report the corners,
		# and the single strongest corner of a nose-to-tail hit can read as a flank.
		var wgt := imp.length() + 1e-4
		where += state.get_contact_local_position(i) * wgt
		wsum += wgt
		total += imp
	if wsum > 0.0:
		where /= wsum
	var dv := total.length() / mass
	if state.get_contact_count() > 0:
		dv = minf(dv, _crash_dv(other, where, nrm) * 1.2 + 0.6)
	_track_takedown(other, dv)
	if car != null and car != other:
		_track_takedown(car, minf(car_imp / mass, _crash_dv(car, where, car_nrm) * 1.2 + 0.6))
	if _impact_cooldown > 0.0:
		return
	if dv < 4.0:
		if dv > 0.4 and absf(speed) > 8.0 and state.get_contact_count() > 0:
			Sfx.at("scrape", where, linear_to_db(clampf(dv / 3.0, 0.2, 1.0)) - 4.0, 0.15, 0.35)
		if dv > 1.5 and Feel.is_player(self) and _knock_cd <= 0.0:
			# Rubbing and light shoves still rock the driver's head (cockpit feel pass).
			_knock_cd = 0.2
			Feel.knock(_away_from(xf, where), dv / 10.0)
		return
	_impact_cooldown = 0.25
	# Ramming hurts both cars but one crash never totals a healthy car on its own.
	var dmg := minf(60.0, pow(dv - 4.0, 1.3) * 4.0)
	if other is BBVehicle:
		var face := facing_of(where)
		dmg *= float(RAM_FACING.get(face, 1.0))
		# Nitro rams: the burning car hits harder and its nose takes less (nitro v2).
		var o := other as BBVehicle
		if o.nitro and o.boosting:
			dmg *= o.nitro.ram_dealt()
		if nitro and boosting and face == "front":
			dmg *= Nitro.RAM_TAKEN
		# Para-choque parts: a bar on the other car's nose hits harder, one on ours soaks it up.
		if o.tuning and o.facing_of(where) == "front":
			dmg *= o.tuning.ram_dealt
		if tuning and face == "front":
			dmg *= tuning.ram_taken
		dmg = minf(dmg, 85.0)
	# Loose street props (cones, barrels, newsstands) get shoved; they only scuff the paint.
	if other is RigidBody3D and not (other as Node).is_in_group("vehicles"):
		dmg = minf(dmg, 4.0)
	var by: Node = other as Node
	Sfx.at("impact", where, linear_to_db(clampf(dmg / 30.0, 0.15, 1.5)), 0.12, 0.08)
	if dmg > 22.0:
		Sfx.at("crash_heavy", where, linear_to_db(clampf(dmg / 40.0, 0.4, 1.4)), 0.1, 0.15)
		Sfx.at("glass", where, -4.0, 0.15, 0.3)
	if dmg > 10.0:
		# Sparks only: no flying shards (Daniel 2026-12-07: cars deform or shed whole stamped
		# panels, CarDeform does that; they never break into bits).
		Effects.sparks(get_parent(), where, true)
	if dmg > 22.0 and by is BBVehicle and _rng.randf() < 0.75:
		# A hard car-on-car hit knocks a hubcap, a mirror or a strip of trim off (whole parts).
		var away := global_position - where
		_MAYHEM.burst(self, where, away, clampf(dmg / 45.0, 0.4, 1.0))
	if Feel.is_player(self) or (by != null and Feel.is_player(by)):
		Feel.crash(dmg)
	if Feel.is_player(self):
		Feel.knock(_away_from(xf, where), clampf(dmg / 30.0, 0.25, 1.0))
		if by is BBVehicle and dmg > 6.0:
			Feel.look_at_node(by, 0.9)
	elif by != null and Feel.is_player(by) and dmg > 6.0 and is_in_group("vehicles"):
		# You rammed someone: the driver's eyes follow the car you hit.
		Feel.look_at_node(self, 1.0)
	_crash_pending = true
	apply_hit(dmg, where, by if (by and by.is_in_group("vehicles")) else null, true)
	_crash_pending = false


var _settle := 0.0
var _air_time := 0.0
## AI drivers have no feel for the throttle: their cars skip power oversteer (an implicit traction control).
var ai_controlled := false


## After a side hit, bleed off part of the yaw rate for a moment (about 60% over 0.4 s).
## Arcade-leaning assist so rams and wall scrapes stay drivable; handbrake turns are untouched.
func _impact_stability(state: PhysicsDirectBodyState3D, up: Vector3) -> void:
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		if absf(n.dot(Vector3.UP)) < 0.6 and state.get_contact_impulse(i).length() > mass * 0.4:
			_settle = 0.4
			break
	if _settle <= 0.0 or is_wrecked:
		return
	_settle -= state.step
	if handbrake_input:
		return
	var ang := state.angular_velocity
	var yaw := ang.dot(up)
	state.angular_velocity = ang - up * yaw * (1.0 - exp(-tuning.impact_yaw_damping * state.step))


## Which facing a world point hits, from the car's own frame.
func facing_of(world_point: Vector3) -> String:
	var l := global_transform.affine_inverse() * world_point
	if l.y > 0.45:
		return "top"
	var nx := l.x / (tuning.size.x * 0.5)
	var nz := l.z / (tuning.size.z * 0.5)
	if absf(nz) >= absf(nx):
		return "front" if nz < 0.0 else "rear"
	return "left" if nx < 0.0 else "right"


## Damage from bullets, mines or impacts. Armour plates on that facing absorb first; once
## they are gone the chassis takes it and a nearby component may be hit.
func apply_hit(amount: float, world_point: Vector3, attacker: Node = null, impact := false, blast := false) -> void:
	last_hit_crash = _crash_pending        # the civilian tally tells a ram from a shot (mission/civilians.gd)
	if is_wrecked or amount <= 0.0 or shielded:
		return
	_hit_at = world_point
	_hit_impact = impact or blast
	if attacker and attacker != self:
		last_attacker = attacker
		if attacker is Node3D:
			var hd := global_position - (attacker as Node3D).global_position
			hd.y = 0.0
			if hd.length() > 0.1:
				_hit_dir = hd.normalized()
	if attacker != null and attacker != self and Feel.is_player(attacker):
		amount *= Game.player_damage_mult()           # campaign option "dano causado"
	if Feel.is_player(self) and attacker != null and attacker != self:
		amount *= Game.enemy_damage_mult()
		if attacker is BBVehicle:
			(attacker as BBVehicle).hurt_player_ms = clock_ms()
	var f := facing_of(world_point)
	if f == "left":
		_pull_sign = -1.0
	elif f == "right":
		_pull_sign = 1.0
	var key := "armour_" + f
	var through := amount
	if condition[key] > 0.0:
		var armour_left: float = condition[key] / 100.0 * armour_hp
		var absorbed := minf(armour_left, amount * (0.3 if blast else 0.85))
		condition[key] = maxf(0.0, (armour_left - absorbed) / armour_hp * 100.0)
		through = amount - absorbed
		if condition[key] <= 0.0:
			apply_tuning()   # plates fell off: lighter car
	condition["chassis"] = maxf(0.0, condition["chassis"] - through / chassis_hp * 100.0)
	# Components near the hit.
	if through > 2.0 and _rng.randf() < 0.45:
		var part := _component_near(f, world_point)
		condition[part] = maxf(0.0, condition[part] - through * _rng.randf_range(0.4, 1.0))
		part_condition_changed.emit(part, condition[part])
	_maybe_crit(f, amount, world_point, attacker, impact, blast)
	update_wear()
	if deform:
		deform.on_hit(amount, world_point, f, impact, blast)
		if impact and amount >= 12.0 and can_lose_wheels():
			# A hard knock on a corner already down to the rim knocks the wheel off.
			for wi in wheels.size():
				var w := wheels[wi]
				if w.rim and not w.lost and wheel_centre(w).distance_to(world_point) < 1.4:
					deform.lose_wheel(wi, _hit_dir * 2.0)
					break
	hit_taken.emit(amount, f, attacker)
	if not impact and Feel.is_player(self):
		Feel.hurt(amount, blast)
		if blast or amount >= 12.0:
			Feel.knock(_away_from(global_transform, world_point), amount / (35.0 if blast else 60.0))
			if attacker is BBVehicle and attacker != self:
				Feel.look_at_node(attacker, 0.7)
	if chassis_floor > 0.0 and condition["chassis"] < chassis_floor:
		condition["chassis"] = chassis_floor
	if condition["chassis"] <= 0.0:
		wreck()


func _component_near(f: String, world_point: Vector3) -> String:
	var l := global_transform.affine_inverse() * world_point
	var side := "l" if l.x < 0.0 else "r"
	match f:
		"front":
			return ["engine", "susp_f" + side, "tyre_f" + side, "brakes"][_rng.randi() % 4]
		"rear":
			return ["tyre_r" + side, "susp_r" + side, "brakes"][_rng.randi() % 3]
		"left", "right":
			var end := "f" if l.z < 0.0 else "r"
			return ["tyre_" + end + side, "susp_" + end + side][_rng.randi() % 2]
	return "engine"


func wreck() -> void:
	if is_wrecked:
		return
	is_wrecked = true
	throttle_input = 0.0
	handbrake_input = true
	brake_input = 1.0
	condition["chassis"] = 0.0
	# Wreck pass (2026-12-04): a two-stage death. First the engine goes: a pop, fire under the
	# bonnet, the car lurches. Then, a beat later, the tank: a big blast that throws the car
	# away from whoever killed it, tears panels and a wheel off, and leaves a smoke column.
	var model := get_node_or_null("Model")
	# Crash pass (2026-12-06): the killing blow crumples the body where it landed and the panels
	# on that side tear off with it; glass bursts out; the rest of the parts hang loose until the
	# tank throws them.
	if deform:
		var at := _hit_at if _hit_at != Vector3.ZERO and _hit_at.distance_to(global_position) < 4.0 else global_position - _hit_dir * tuning.size.z * 0.4
		deform.crash(at, _hit_dir, _hit_impact)
	# (No glass burst: no broken glass for now, Daniel 2026-12-07.)
	Sfx.at("crumple", global_position, 2.0, 0.1)
	Sfx.at("glass", global_position, 0.0, 0.15)
	# Full destruction (2026-12-09): the hubcaps, trim and plate go with the killing blow, and the
	# driver bails out (or, at speed, is thrown out through the door).
	_MAYHEM.burst(self, _hit_at if _hit_at.distance_to(global_position) < 4.0 else global_position, _hit_dir, 1.3)
	_MAYHEM.on_wreck(self)
	if model:
		CarArt.burn(model, 2.6)
	CarArt.burn_attachments(self, 2.6)
	var bonnet := Vector3(0, -tuning.com_height + 0.85, -tuning.size.z * 0.38)
	var fire := Effects.engine_fire()
	fire.position = bonnet
	add_child(fire)
	Effects.explosion(get_parent(), global_transform * bonnet, 0.7)
	apply_central_impulse(Vector3.UP * mass * 1.6 + _hit_dir * mass * 1.2)
	apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * mass * 0.5)
	if is_inside_tree():
		get_tree().create_timer(_rng.randf_range(0.65, 1.0), false).timeout.connect(_tank_goes)
	if not is_instance_valid(last_attacker):
		last_attacker = null          # the shooter was itself removed before this car burned out
	if _shunt_live() and not _taken_down and _takedown_team() and shunt_kmh >= SHUNT_KMH:
		# Rammed and finished inside the window: the player's takedown, whoever landed the last hit.
		_taken_down = true
		last_attacker = shunt_by
		set_meta("td_revanche", clock_ms() - hurt_player_ms < 10000)
		set_meta("td_kmh", shunt_kmh)
		taken_down.emit(shunt_by, "destruiu")
		Feel.combat_event.emit("takedown_destruiu", self, shunt_by)
	if Feel.is_player(last_attacker):
		Feel.kill(mass > 1900.0)
	destroyed.emit(last_attacker)


## Second stage of a wreck: the tank goes. Bigger the heavier the car; the throw follows the
## direction of the killing blow, so a car shot from the left flies right.
func _tank_goes() -> void:
	if not is_inside_tree():
		return
	var big := mass > 1900.0
	tank_done = true
	if _tank_blown or has_meta("no_tank"):
		add_child(Effects.smoke_column())     # a holed tank already went up in the first stage
		return
	Effects.big_explosion(get_parent(), global_position + Vector3.UP * 0.3, 2.0 if big else 1.6)
	add_child(Effects.smoke_column())
	add_child(Effects.wreck_fire())
	var push := _hit_dir if _hit_dir.length() > 0.1 else Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	apply_central_impulse(Vector3.UP * mass * (3.5 if big else 5.0) + push * mass * (2.0 if big else 3.5))
	apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.6), _rng.randf_range(-1, 1)).normalized() * mass * 2.2)
	_MAYHEM.burst(self, global_position + Vector3.UP * 0.2, push, 2.0)
	if deform:
		deform.blow_apart(push * 3.0)
		deform.roof_sag()
	else:
		Effects.wreck_debris(get_parent(), self, body_color, push)
	if Feel.player and is_instance_valid(Feel.player) and Feel.player != self:
		var d: float = (Feel.player as Node3D).global_position.distance_to(global_position)
		if d < 50.0:
			var k := 1.0 - d / 50.0
			Feel.add_trauma(0.45 * k)
			Feel.rumble(0.5 * k, 0.9 * k, 0.35)
			Feel.knock(_away_from((Feel.player as Node3D).global_transform, global_position), 0.6 * k)


func health_fraction() -> float:
	return condition["chassis"] / 100.0


func damage_part(part: String, amount: float) -> void:
	if not condition.has(part):
		return
	if part.begins_with("tyre_"):
		# Spikes and other tyre damage: the tyre kind decides how much gets through.
		var ts := Tyres.spec(tyre_kind)
		var before: float = condition[part]
		condition[part] = clampf(before - amount * float(ts.spike), float(ts.floor), 100.0)
		part_condition_changed.emit(part, condition[part])
		if before > 0.0 and condition[part] <= 0.0 and ts.blow:
			blowout(WHEEL_IDS.find(part.substr(5)), null, false)
		return
	condition[part] = clampf(condition[part] - amount, 0.0, 100.0)
	part_condition_changed.emit(part, condition[part])
	if part.begins_with("armour_"):
		apply_tuning()


## Set every part to one condition (fresh 100, beaten 60, wrecked 30).
func set_all_condition(value: float) -> void:
	for k in condition:
		condition[k] = value
	apply_tuning()
	update_wear()
	sync_tyres()


## The paint shows the chassis: scrapes and bullet holes grow as it loses condition.
func update_wear() -> void:
	var model := get_node_or_null("Model")
	if model and not is_wrecked:
		CarArt.set_wear(model, pow(1.0 - condition.get("chassis", 100.0) / 100.0, 0.8))


func kmh() -> float:
	return speed * 3.6


# =============================================================================
# Tyres: hit zones, leaks and blowouts (see Tyres)
# =============================================================================

## Match each wheel's rim state and rolling radius to its tyre condition and the fitted kind.
func sync_tyres() -> void:
	if tuning == null:
		return
	var ts := Tyres.spec(tyre_kind)
	for w in wheels:
		var k := "tyre_" + w.id
		if not condition.has(k):
			continue
		condition[k] = maxf(float(condition[k]), float(ts.floor))
		if w.lost:
			continue
		w.rim = bool(ts.blow) and condition[k] <= 0.0
		w.radius = tuning.wheel_radius * (Tyres.RIM_RADIUS if w.rim else 1.0)


## A front tyre going soft drags the nose toward its side; on the rim it pulls hard.
## Rear tyres pull through their own drag (rolling resistance at that corner).
func _tyre_pull() -> float:
	var p := 0.0
	var soft := 1.0 if tyre_kind == "radial" else 0.35
	for w in wheels:
		if not w.front:
			continue
		var c: float = condition["tyre_" + w.id]
		if c >= Tyres.LEAK:
			continue
		var k := 1.0 - c / Tyres.LEAK
		p += deg_to_rad((2.6 if w.rim else 1.3) * k * soft) * (-1.0 if w.left else 1.0)
	return p / (1.0 + absf(speed) * 0.03)


## Centre of a wheel in world space (moves with the suspension).
func wheel_centre(w: Wheel) -> Vector3:
	return global_transform * (w.hardpoint - Vector3.UP * (tuning.rest_length - w.compression))


## Only ordinary AI cars shed wheels: never the player, a rival or a boss (their fights must last).
func can_lose_wheels() -> bool:
	return ai_controlled and not Feel.is_player(self) and team != 3 and not has_meta("boss") and not is_wrecked


## CarDeform took the wheel off: the corner drops onto the hub, drags and sparks.
func wheel_lost(wi: int) -> void:
	var w := wheels[wi]
	w.lost = true
	w.rim = true
	w.radius = tuning.wheel_radius * 0.5
	condition["tyre_" + w.id] = 0.0
	part_condition_changed.emit("tyre_" + w.id, 0.0)
	if ai_controlled:
		stun = maxf(stun, 1.8)
		_stun_steer = -0.7 if w.left else 0.7
		_stun_hb = false
		_stun_shove = false


## A bullet, shell or blast landed on a wheel. Tyres have no armour: the rubber takes it all.
func hit_tyre(wi: int, amount: float, point: Vector3, attacker: Node = null, crit_ok := true) -> void:
	if shielded or is_wrecked or wi < 0 or wi >= wheels.size() or amount <= 0.0:
		return
	var w := wheels[wi]
	var key := "tyre_" + w.id
	var ts := Tyres.spec(tyre_kind)
	var foe := attacker != null and attacker != self
	if foe:
		last_attacker = attacker
	if Feel.is_player(self) and foe:
		amount *= Game.enemy_damage_mult()
	elif foe and Feel.is_player(attacker):
		amount *= Game.player_damage_mult()
	var before: float = condition[key]
	if w.rim or before <= float(ts.floor):
		# Nothing left to hurt (or solid rubber at its floor): just a spark off the wheel.
		Effects.sparks(get_parent(), point, true)
		if w.rim and not w.lost and foe and deform and can_lose_wheels():
			w.rim_hp -= amount
			if w.rim_hp <= 0.0:
				deform.lose_wheel(wi)
				Feel.combat_event.emit("roda", self, attacker)
		return
	var after := maxf(float(ts.floor), before - amount / Tyres.HP * 100.0 * float(ts.hit))
	var crit := false
	if crit_ok and foe and ts.blow and after > 0.0:
		# A worn tyre is more likely to let go: the longer you work one, the surer the bang.
		var ch := (0.03 + 0.32 * pow(1.0 - after / 100.0, 2.0)) * clampf(amount / 5.5, 0.5, 3.0)
		if Feel.is_player(self):
			ch *= 0.3
		crit = _crit_roll(ch)
	condition[key] = 0.0 if crit else after
	part_condition_changed.emit(key, condition[key])
	Effects.tyre_puff(get_parent(), point)
	Sfx.at("bullet_hit", point, -9.0, 0.3, 0.06)
	if condition[key] <= 0.0 and ts.blow:
		blowout(wi, attacker, crit)
	elif before >= Tyres.LEAK and condition[key] < Tyres.LEAK:
		# Now it's leaking: a twitch the driver has to catch.
		Sfx.at("wind", point, -10.0, 0.2)
		if ai_controlled:
			stun = maxf(stun, 0.35)
			_stun_steer = -0.5 if w.left else 0.5
			_stun_hb = false
			_stun_shove = false
		if foe:
			Feel.combat_event.emit("pneu_murcho", self, attacker)
	hit_taken.emit(amount * 0.3, "left" if w.left else "right", attacker)
	if Feel.is_player(self) and foe:
		Feel.hurt(amount * 0.5)


## The radial lets go: bang, a spin toward that corner (harder at speed and at the front), a
## chance to roll at speed, then it runs on the rim. The player's own car spins less and never rolls.
func blowout(wi: int, attacker: Node = null, crit := false) -> void:
	if is_wrecked or wi < 0:
		return
	var w := wheels[wi]
	condition["tyre_" + w.id] = 0.0
	w.rim = true
	w.radius = tuning.wheel_radius * Tyres.RIM_RADIUS
	var c := wheel_centre(w)
	Sfx.at("backfire", c, 3.0, 0.15)
	Sfx.at("bullet_hit", c, 0.0, 0.2)
	Effects.blowout(get_parent(), c)
	var kmh_now := absf(speed) * 3.6
	var side := -1.0 if w.left else 1.0
	var up := global_transform.basis.y
	var you := Feel.is_player(self)
	var spd_k := clampf(kmh_now / 100.0, 0.0, 1.4)
	var yaw := inertia.y * 1.0 * spd_k * (1.3 if w.front else 1.0) * (0.3 if you else 1.0)
	apply_torque_impulse(-up * side * yaw)
	var flipped := false
	if not you and kmh_now > 55.0 and grounded_count >= 2:
		var p := clampf((kmh_now - 60.0) / 100.0, 0.0, 0.25) * (1.4 if crit else 1.0)
		p *= 1.3 if mass < 1250.0 else (0.35 if mass > 2400.0 else 1.0)
		if has_meta("boss"):
			p *= 0.25
		if _rng.randf() < p:
			flipped = true
			# Lift the far side: the car tips over the blown corner and barrel-rolls.
			var far := global_transform.basis.x * (-side) * tuning.size.x * 0.5
			apply_impulse(Vector3.UP * mass * 4.2, far)
			apply_central_impulse(Vector3.UP * mass * 1.5)
	if ai_controlled:
		stun = maxf(stun, 0.9 + spd_k)
		_stun_steer = side * 0.6
		_stun_hb = false
		_stun_shove = false
	if you:
		Feel.crash(18.0)
	tyre_blown.emit(w.id, attacker, flipped)
	if attacker != null and attacker != self:
		critical.emit("capotou" if flipped else "pneu", attacker)
	Feel.combat_event.emit("capotou" if flipped else "pneu", self, attacker)


func _rim_sparks(delta: float) -> void:
	if is_wrecked or absf(speed) < 4.0:
		return
	_spark_t -= delta
	if _spark_t > 0.0:
		return
	_spark_t = 0.05
	for w in wheels:
		if w.rim and w.grounded:
			Effects.sparks(get_parent(), w.contact + Vector3.UP * 0.05, true)
			if _rng.randf() < 0.12:
				Sfx.at("scrape", w.contact, -12.0, 0.2, 0.3)


# =============================================================================
# Critical hits
# =============================================================================

## Pseudo-random roll: a miss banks its chance, so a car you keep hitting crits sooner.
func _crit_roll(chance: float) -> bool:
	if Time.get_ticks_msec() < _crit_next_ms or chance <= 0.0:
		return false
	_crit_luck += chance
	if _rng.randf() < chance or _crit_luck >= 1.0:
		_crit_luck = 0.0
		_crit_next_ms = Time.get_ticks_msec() + 1500
		return true
	return false


var _crit_next_ms := 0
var _fuse := 0.0


## Shots on bare metal can crit: the side decides what breaks. Plates still on that side
## make it rare. The player's own car only ever loses engine power to a crit.
func _maybe_crit(f: String, amount: float, world_point: Vector3, attacker: Node, impact: bool, blast: bool) -> void:
	if impact or is_wrecked or attacker == null or attacker == self or not (attacker is BBVehicle) or _fuse > 0.0:
		return
	var you := Feel.is_player(self)
	var bare: bool = condition.get("armour_" + f, 0.0) <= 0.0
	var chance := 0.0025 * amount * (2.5 if bare else 0.4) * (1.5 if blast else 1.0)
	if you:
		chance *= 0.35
	if has_meta("boss") or team == 3:
		chance *= 0.5
	if deform and deform.exposed(f):
		chance *= 1.6        # the bonnet, boot lid or door is gone: engine, tank or driver in plain view
	if not _crit_roll(minf(chance, 0.35)):
		return
	var kind := "motor"
	match f:
		"rear":
			kind = "tanque"
		"left", "right":
			kind = "motorista"
		"top":
			kind = "municao" if get_node_or_null("Weapons") != null or _has_weapons() else "motorista"
	if you:
		kind = "motor"
	_apply_crit(kind, attacker, world_point, f)


func _has_weapons() -> bool:
	for c in get_children():
		if c is WeaponSystem:
			return true
	return false


func _apply_crit(kind: String, attacker: Node, at: Vector3, f: String) -> void:
	var you := Feel.is_player(self)
	var boss := has_meta("boss") or team == 3
	match kind:
		"motor":
			condition["engine"] = maxf(0.0, condition["engine"] - (35.0 if you or boss else 92.0))
			part_condition_changed.emit("engine", condition["engine"])
			Effects.explosion(get_parent(), global_transform * Vector3(0, 0.4 - tuning.com_height + 0.5, -tuning.size.z * 0.4), 0.3)
		"tanque":
			if boss:
				condition["chassis"] = maxf(1.0, condition["chassis"] - 22.0)
				Effects.explosion(get_parent(), at, 0.6)
			else:
				# The tank is holed and burning: it goes up in a moment.
				_fuse = 1.1
				Effects.explosion(get_parent(), at, 0.3)
				Sfx.at("glass", at, -2.0, 0.2)
		"motorista":
			if ai_controlled:
				stun = maxf(stun, 1.6 if boss else 2.4)
				_stun_hb = true
				_stun_shove = false
				_stun_steer = (0.9 if f == "left" else -0.9) * (1.0 if _rng.randf() < 0.7 else -1.0)
			Sfx.at("glass", at, 0.0, 0.15)
		"municao":
			for c in get_children():
				if c is WeaponSystem:
					for id in c.weapons:
						if c.weapons[id].ammo > 0 or c.weapons[id].ammo < 0:
							c.weapons[id].ammo = 0
			condition["chassis"] = maxf(1.0, condition["chassis"] - 12.0)
			Effects.explosion(get_parent(), global_position + Vector3.UP * 1.2, 0.5)
	critical.emit(kind, attacker)
	Feel.combat_event.emit(kind, self, attacker)


## The holed tank goes up: a fireball under the boot that throws the car end over end.
func _fuel_tank_blows() -> void:
	if is_wrecked:
		return
	var rear := global_transform * Vector3(0, -tuning.com_height + 0.4, tuning.size.z * 0.45)
	Effects.big_explosion(get_parent(), rear, 1.6)
	_tank_blown = true
	apply_impulse(Vector3.UP * mass * 6.5, rear - global_position)
	apply_central_impulse(Vector3.UP * mass * 3.0)
	condition["chassis"] = 0.0
	wreck()
	Feel.combat_event.emit("explodiu", self, last_attacker)


# =============================================================================
# Takedowns
# =============================================================================

## Game-time milliseconds (physics frames), so takedown windows mean the same in a sped-up test.
static func clock_ms() -> int:
	return Engine.get_physics_frames() * 1000 / Engine.physics_ticks_per_second


func _takedown_team() -> bool:
	return team in [1, 2, 3]


func _shunt_live() -> bool:
	return shunt_by != null and is_instance_valid(shunt_by) and clock_ms() - shunt_ms < int(TAKEDOWN_WINDOW * 1000.0)


## Contact bookkeeping. A real shove from the player's car (it moving at SHUNT_KMH or more) opens
## the window; inside it, hitting a wall or traffic at TAKEDOWN_KMH or more is a takedown. A low
## speed nudge into the kerb is just a bump. A wreck the player just took down that slams into
## another enemy takes that one down too (engavetamento), which is how chains start.
func _track_takedown(other: Object, dv: float) -> void:
	if other == null or not _takedown_team() or is_wrecked:
		return
	var now := clock_ms()
	var v_kmh := _prev_local_vel.length() * 3.6
	if other is BBVehicle:
		var o := other as BBVehicle
		if Feel.is_player(o):
			# Only a shove the player gave counts: a car that rear-ends you, or swerves into
			# you, did the pushing itself (Daniel 2026-12-06: braking in front of enemies and
			# letting them bump you was taking them down at any speed).
			var dn := global_position - o.global_position
			dn.y = 0.0
			dn = dn.normalized() if dn.length() > 0.05 else Vector3.ZERO
			var push := o.pre_impact_velocity().dot(dn)
			var mine := pre_impact_velocity().dot(-dn)
			if dv > 1.2 and o.linear_velocity.length() * 3.6 >= SHUNT_KMH and push >= SHOVE_PUSH and push >= mine:
				if now - shunt_ms > int(TAKEDOWN_WINDOW * 1000.0):
					_taken_down = false
				shunt_by = o
				shunt_ms = now
				shunt_kmh = v_kmh
				# A real side shove unsettles the driver: a short twitch away from you, toward the
				# kerb or the next lane. That is the opening a takedown needs.
				var lx := (global_transform.affine_inverse() * o.global_position).x
				if ai_controlled and dv > SHOVE_WOBBLE_DV and absf(lx) > 1.0 and not has_meta("boss"):
					var heft := clampf(o.mass / mass, 0.6, 1.3)
					stun = maxf(stun, clampf((0.9 + dv * 0.3) * heft, 1.0, 1.8))
					_stun_steer = -signf(lx) * clampf((0.55 + dv * 0.2) * heft, 0.6, 1.0)
					# Arcade weight to the shove: the hit carries the car sideways, not just its driver.
					apply_central_impulse(global_transform.basis.x * (-signf(lx)) * mass * dv * SHOVE_CARRY * heft)
					_stun_hb = false
					_stun_shove = true
			return
		# Pile-ups (Daniel 2026-12-09: multi-car takedowns should land more often). A car the
		# player took down, or one still flying from the player's shove at takedown speed (its own
		# takedown may land on the same frame, after this one), takes this one down with it.
		var o_flying := o._shunt_live() and o._prev_local_vel.length() * 3.6 >= takedown_kmh and Feel.is_player(o.shunt_by)
		if (o._taken_down or o_flying) and o.shunt_by != null and is_instance_valid(o.shunt_by) and now - o.shunt_ms < PILE_MS \
				and dv > PILE_DV and not _taken_down:
			shunt_by = o.shunt_by
			shunt_ms = now
			_td_kmh = maxf(v_kmh, o._td_kmh)
			_takedown("engavetamento")
			return
	if other is RigidBody3D and not other is BBVehicle:
		return        # cones, barrels, loose body panels: knocked aside, never a wall
	# Shoved into the wall and ground along it at speed: as good as hitting it (Burnout's grind).
	if not other is BBVehicle and v_kmh >= takedown_kmh and not _taken_down and _shunt_live():
		var f := Engine.get_physics_frames()
		if f != _grind_frame:
			_grind = (_grind if f - _grind_frame <= 4 else 0.0) + 1.0 / float(Engine.physics_ticks_per_second)
			_grind_frame = f
		if _grind >= GRIND_S:
			_td_kmh = v_kmh
			_takedown("parede")
			return
	if dv > TAKEDOWN_DV and v_kmh >= takedown_kmh and not _taken_down and _shunt_live() and now - shunt_ms > 120:
		_td_kmh = v_kmh
		_takedown("trafego" if other is BBVehicle else "parede")


## Flat world direction the car was travelling in before its last contact.
func _prev_vel_dir() -> Vector3:
	var v := _prev_local_vel          # (world frame, despite the name)
	v.y = 0.0
	return v.normalized() if v.length() > 0.5 else -global_transform.basis.z


## Crashed out: normal cars are finished, rivals and bosses lose a big chunk and the car.
func _takedown(kind: String) -> void:
	if _taken_down or is_wrecked:
		return
	_taken_down = true
	var by := shunt_by
	last_attacker = by
	# Flavour the player sees: off the ground when it hit (voadora), or the car that just hurt you.
	if _air_time > 0.3 and kind != "engavetamento":
		kind = "aereo"
	set_meta("td_revanche", clock_ms() - hurt_player_ms < 10000)
	set_meta("td_kmh", _td_kmh)
	var tough := has_meta("boss") or team == 3
	# Burnout rules: a takedown crashes an ordinary car out for good.
	condition["chassis"] = maxf(1.0, condition["chassis"] - 22.0) if tough else 0.0
	if ai_controlled:
		stun = maxf(stun, 1.4 if tough else 3.0)
		_stun_hb = true
		_stun_shove = false
		_stun_steer = 1.0 if _rng.randf() < 0.5 else -1.0
	update_wear()
	# Finisher (2026-12-09): the struck side sheds a panel and its loose bits (whole factory
	# parts: CarDeform for panels, Mayhem for hubcaps, trim, mirror, plate, lamp).
	var at := _hit_at if _hit_at != Vector3.ZERO and _hit_at.distance_to(global_position) < 4.0 else global_position - _prev_vel_dir() * tuning.size.z * 0.45
	_MAYHEM.burst(self, at, global_position - at, 1.4 if kind in ["aereo", "engavetamento"] else 1.1)
	if deform and condition["chassis"] > 0.0:
		var f := facing_of(at)
		deform.shed(f if f != "top" else "front", (global_position - at).normalized() * 3.0)
	taken_down.emit(by, kind)
	Feel.combat_event.emit("takedown_" + kind, self, by)
	if condition["chassis"] <= 0.0:
		wreck()
	else:
		hit_taken.emit(0.0, "front", by)
