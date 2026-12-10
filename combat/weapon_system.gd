class_name WeaponSystem
extends Node3D
## The guns and mines fitted to one car. Drivers write aim_point and the two triggers;
## the player's comes from mouse/right-stick aim, the AI's from its target plus lead.
## Bullets are simulated points with travel time: each tick a bullet moves and sweeps a ray over
## the step, so they stay exact at 120 Hz on every machine, and you lead a crossing target.
## Bullets inherit the firing car's velocity, so lead against the relative velocity.
const _STIM := preload("res://mission/stimuli.gd")   ## gunfire is heard by the street (AI plan phase 1)

signal fired(id: String)
signal ammo_changed
signal mine_hit(car: BBVehicle)
## A bullet or shell of ours landed on an enemy: armour (plate still on that side) and kill flags.
signal hit_confirmed(armour: bool, killed: bool)
## One of ours landed on an enemy's tyre (blown: that one let go).
signal tyre_hit(blown: bool)

const SPECS := {
	"mg": {"name": "MG capô", "speed": 480.0, "rate": 11.0, "damage": 5.5, "spread": 0.7, "range": 260.0, "ammo": 900,
		"yaw": 14.0, "player_yaw": 75.0, "pitch_min": -13.0, "pitch_max": 22.0, "trigger": "primary"},
	# Heavy single hood gun (Gun Art Bible v1): fewer, harder hits.
	"ponto50": {"name": "Ponto 50", "speed": 560.0, "rate": 5.5, "damage": 14.0, "spread": 0.5, "range": 320.0, "ammo": 400,
		"yaw": 12.0, "player_yaw": 60.0, "pitch_min": -10.0, "pitch_max": 18.0, "trigger": "primary"},
	"turret": {"name": "Torre", "speed": 420.0, "rate": 6.0, "damage": 9.0, "spread": 0.9, "range": 320.0, "ammo": 300,
		"yaw": 180.0, "pitch_min": -8.0, "pitch_max": 35.0, "trigger": "primary", "turn_rate": 220.0},
	# Pickup with a gunner standing in the bed: slow, heavy, all-round.
	"bed_gun": {"name": "Metralhadora de caçamba", "speed": 340.0, "rate": 7.0, "damage": 4.5, "spread": 2.0, "range": 180.0, "ammo": -1,
		"yaw": 180.0, "pitch_min": -8.0, "pitch_max": 20.0, "trigger": "primary", "turn_rate": 140.0},
	"mines": {"name": "Minas", "rate": 1.4, "ammo": 6, "trigger": "secondary"},
	"oil": {"name": "Óleo", "rate": 0.8, "ammo": 5, "trigger": "secondary"},
	"smoke": {"name": "Fumaça", "rate": 0.22, "ammo": 3, "trigger": "secondary"},
	"estrepes": {"name": "Estrepes", "rate": 0.7, "ammo": 4, "trigger": "secondary"},
	# Broadside: one heavy shell out of whichever side you aim at.
	"cannon": {"name": "Canhão lateral", "speed": 210.0, "drop": 4.0, "rate": 0.8, "damage": 55.0, "spread": 0.35, "range": 220.0, "ammo": 30,
		"trigger": "heavy", "side_arc": 40.0},
	"rockets": {"name": "Foguetes", "rate": 2.5, "ammo": 12, "trigger": "heavy", "yaw": 10.0, "pitch_min": -9.0, "pitch_max": 12.0},
	# Passenger with a submachine gun, for enemy cars.
	"smg": {"name": "Passageiro", "speed": 300.0, "rate": 7.0, "damage": 3.2, "spread": 2.8, "range": 120.0, "ammo": -1,
		"yaw": 110.0, "pitch_min": -10.0, "pitch_max": 20.0, "trigger": "primary", "turn_rate": 160.0},
}

const _GPU := preload("res://art/people/people_gpu.gd")

var vehicle: BBVehicle
var aim_point := Vector3.ZERO
var fire_primary := false
var fire_secondary := false
var fire_heavy := false
const REAR := ["mines", "oil", "smoke", "estrepes"]
const HEAVY := ["cannon", "rockets"]
var rear_sel := ""                  ## which rear device the secondary trigger drops
var heavy_sel := ""                 ## which heavy weapon the third trigger fires
var damage_mult := 1.0
var spread_mult := 1.0
var shots_fired := 0
var shots_hit := 0
## For each weapon: {ammo, cd, dir (world, current barrel), muzzle (local), pivot Node3D}
var weapons := {}
var lock_target: Node3D = null         ## rockets curve toward this (player: nearest enemy or helicopter under the crosshair)
var gimbal_point := Vector3.ZERO     ## where the hood gun actually points (HUD second marker)

var _rng := RandomNumberGenerator.new()
## Live bullets: {id, pos, vel, life, mesh}
var _bullets: Array = []


## Muzzle speed of the main gun, for drivers that lead a target.
func primary_speed() -> float:
	for id in ["mg", "ponto50", "turret", "bed_gun", "smg"]:
		if weapons.has(id):
			return SPECS[id].speed
	return 400.0


func setup(v: BBVehicle, ids: Array) -> void:
	vehicle = v
	var g := -v.tuning.com_height
	var mp := GunArt.mounts(v)
	var rear_i := 0
	var n_rear := ids.filter(func(i): return i in REAR).size()
	for id in ids:
		if not SPECS.has(id):
			continue
		# The player's guns carry their garage Mk (Arsenal.MK): a scaled copy of the spec.
		var level := 1
		var make := ""
		if v.team == 0:
			level = Game.weapon_level(id)
			make = Game.weapon_make(id)
		var spec: Dictionary = SPECS[id].duplicate()
		var mods := Arsenal.mods(id, level, make)
		for k in mods:
			if k == "size":
				continue
			if spec.has(k) and typeof(spec[k]) in [TYPE_INT, TYPE_FLOAT]:
				spec[k] = int(round(float(spec[k]) * mods[k])) if k == "ammo" else float(spec[k]) * float(mods[k])
		var w := {"ammo": spec.ammo, "cd": 0.0, "dir": -v.global_transform.basis.z, "spec": spec, "level": level,
			"size": float(mods.get("size", 1.0)), "dmg_mult": float(mods.get("damage", 1.0))}
		match id:
			"mg", "ponto50":
				var hood: Vector3 = mp.hood
				if v.model_kind == "furacao":
					hood.x -= 0.24                    # left of the blower
				var h := 0.07                      # trunnion over the skin: the receiver sits low on the pedestal
				_static(GunArt.pedestal(h), hood, "Mount_" + id)
				w.pivot = _pivot(hood + Vector3(0, h, 0), GunArt.mg(level) if id == "mg" else GunArt.ponto50(level))
				var ln := 0.70 if id == "mg" else 1.05
				w.muzzle = hood + Vector3(0, h, -ln)
				w.barrel = ln
				# GunArt.mg: twin jackets at x ±0.055, muzzles at z -0.69. Ponto 50: one brake.
				if id == "mg":
					_fit_barrels(w, w.pivot, [Vector3(-0.055, 0, -0.69), Vector3(0.055, 0, -0.69)], 0.09)
				else:
					_fit_barrels(w, w.pivot, [Vector3(0, 0, -(1.08 if level < 3 else 1.13))], 0.15)
			"turret":
				var roof: Vector3 = mp.roof
				_static(GunArt.turret_ring(), roof, "Mount_turret")
				w.pivot = _pivot(roof + Vector3(0, 0.07, 0), GunArt.turret_drum(level))
				var pitch := _pivot(Vector3(0, 0.12, -0.30), GunArt.turret_guns(level), w.pivot)
				w.pitch = pitch
				w.muzzle = roof + Vector3(0, 0.19, -0.95)
				w.barrel = 0.95
				# GunArt.turret_guns: twin short guns at x ±0.06, flash hiders end at ln + 0.05.
				var tz := -((0.55 if level < 3 else 0.68) + 0.05)
				_fit_barrels(w, pitch, [Vector3(-0.06, 0, tz), Vector3(0.06, 0, tz)], 0.10)
			"bed_gun":
				var bz := v.tuning.size.z * 0.22
				var base := Vector3(0.0, g + 0.62, bz)
				_static(GunArt.bed_post(1.0), base, "Mount_bed")
				w.pivot = _pivot(base + Vector3(0, 1.06, 0), GunArt.bed_gun())
				w.muzzle = base + Vector3(0, 1.06, -0.9)
				w.barrel = 0.9
				_fit_barrels(w, w.pivot, [Vector3(0, 0, -0.88)], 0.11)
				# The gunner standing in the bed behind the gun, turning with it.
				var gm := GunArt.bed_gunner()
				if gm:
					var gunner := _GPU.single(gm, _GPU.clip_data(gm, "gunner", randf() * 2.0))
					gunner.name = "Gunner"
					gunner.position = Vector3(0, -1.04, 0.48)
					(w.pivot as Node3D).get_parent().add_child(gunner)
					w.gunner = gunner
					v.set_meta("bed_gunner", gunner)     # Mayhem throws him off on wrecks, flips, blasts
					v.set_meta("bed_ws", self)
			"smg":
				w.muzzle = Vector3(0.55, g + 1.15, -0.2)
				w.pivot = null
			"mines", "oil", "smoke", "estrepes":
				var rx := (float(rear_i) - (n_rear - 1) * 0.5) * 0.42 if id != "smoke" else 0.0
				rear_i += 1
				var rp := Vector3(rx, float((mp.rear as Vector3).y), float(mp.tail_z) - 0.02)
				_static(GunArt.rear_kit(id, level), rp, "Mount_" + id)
				w.muzzle = Vector3(rx, g + 0.35, v.tuning.size.z * 0.5 + 0.4)
				w.pivot = null
			"cannon":
				w.muzzle = Vector3(1.0, g + 0.85, -0.3)
				w.pivot = null
				var cm := GunArt.cannon(level)
				for sd in [-1.0, 1.0]:
					var cb := _static(cm, Vector3(sd * (float(mp.side_x) + 0.10), float(mp.sill_y) + 0.06, float(mp.side_z)), "Mount_cannon")
					cb.rotation.y = -sd * PI * 0.5
				w.side_x = float(mp.side_x) + 0.10
				w.side_y = float(mp.sill_y) + 0.06
				w.side_z = float(mp.side_z)
			"rockets":
				var roof: Vector3 = mp.roof
				_static(GunArt.roof_rack(), roof, "Mount_rockets")
				var hh := 0.13 * (3 if level >= 2 else 2) + 0.03
				w.pivot = _pivot(roof + Vector3(0, 0.105 + hh * 0.5, 0.0), GunArt.rocket_pod(level))
				w.muzzle = roof + Vector3(0, 0.105 + hh * 0.5, -0.5)
		weapons[id] = w
		if id in REAR and rear_sel == "":
			rear_sel = id
		if id in HEAVY and heavy_sel == "":
			heavy_sel = id
	aim_point = v.global_position - v.global_transform.basis.z * 100.0
	ammo_changed.emit()


## A fixed part of a gun (base plate, ring, rack, bracket) on the car.
func _static(mesh: Mesh, pos: Vector3, name_ := "Mount") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.position = pos
	mi.add_to_group(CarArt.ATTACH_GROUP)
	mi.set_meta("panel", "")
	vehicle.add_child(mi)
	return mi


## A moving part (barrel -Z) on a pivot at `pos`, under the car or under `parent`.
func _pivot(pos: Vector3, mesh: Mesh, parent: Node3D = null) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	if parent == null:
		p.add_to_group(CarArt.ATTACH_GROUP)
		p.set_meta("panel", "")
	(parent if parent else vehicle).add_child(p)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	p.add_child(mi)
	return p


## Barrels (2026-12-09, Daniel: "two barrels, two projectiles, two tracers"): every barrel of a
## gun fires its own round on each cycle, from its own muzzle, with its own flash and smoke.
## `tips` are muzzle points in `node`'s frame (the moving part the barrels sit on). Flash and
## smoke live on that node for the gun's life and are only shown/emitted: no per-shot nodes.
func _fit_barrels(w: Dictionary, node: Node3D, tips: Array, flash_r: float) -> void:
	w.bnode = node
	w.tips = tips
	w.flashes = []
	w.smokes = []
	w.flash_t = 0.0
	w.smoke_t = 0.0
	for t: Vector3 in tips:
		var f := MeshInstance3D.new()
		f.name = "MuzzleFlash"
		f.mesh = _flash_mesh()
		f.material_override = Effects.glow(Color(1.0, 0.8, 0.3))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = t + Vector3(0, 0, -flash_r * 1.1)
		f.scale = Vector3(flash_r, flash_r, flash_r * 2.4)
		f.visible = false
		node.add_child(f)
		w.flashes.append(f)
		var sm := _barrel_smoke()
		sm.position = t
		node.add_child(sm)
		w.smokes.append(sm)


static var _flash_m: ArrayMesh


## The flash: a six-point star (two crossed diamonds and a front cone), unit size, along -Z.
## Reads as a muzzle burst from the cockpit and the chase cam; scaled per gun.
static func _flash_mesh() -> ArrayMesh:
	if _flash_m:
		return _flash_m
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0, -1.0)
	var back := Vector3(0, 0, 0.35)
	for k in 6:
		var a0 := TAU * k / 6.0
		var a1 := TAU * (k + 1) / 6.0
		var r := 0.55 if k % 2 == 0 else 0.3
		var p0 := Vector3(cos(a0), sin(a0), 0) * r
		var p1 := Vector3(cos(a1), sin(a1), 0) * (0.3 if k % 2 == 0 else 0.55)
		for tri in [[back, p0, p1], [p0, tip, p1]]:
			for v: Vector3 in tri:
				st.add_vertex(v)
	_flash_m = st.commit()
	return _flash_m


## Gun smoke off one muzzle: a thin grey wisp while the gun runs, drifting up and back.
func _barrel_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "MuzzleSmoke"
	p.emitting = false
	p.amount = 10
	p.lifetime = 0.7
	p.local_coords = false
	p.mesh = Effects.puff()
	p.material_override = Effects.soft_smoke_mat()
	p.direction = Vector3(0, 0, -1)
	p.spread = 18.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.7, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.22
	p.scale_amount_curve = Effects._curve([[0.0, 0.5], [1.0, 1.6]])
	p.color_ramp = Effects.ramp([[0.0, Color(0.78, 0.76, 0.72, 0.38)], [0.5, Color(0.62, 0.61, 0.58, 0.18)], [1.0, Color(0.6, 0.6, 0.58, 0.0)]])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## World muzzle of each barrel, in barrel order. Empty when the gun has no barrel list.
func _barrel_tips(w: Dictionary) -> Array:
	if not w.has("tips") or not is_instance_valid(w.get("bnode")):
		return []
	var nx: Transform3D = (w.bnode as Node3D).global_transform
	var out := []
	for t: Vector3 in w.tips:
		out.append(nx * t)
	return out


## Flash every barrel for a frame or two and keep the smoke going (called on each shot cycle).
func _barrels_fired(w: Dictionary) -> void:
	w.flash_t = 0.035
	w.smoke_t = 0.12
	for f in w.flashes:
		if is_instance_valid(f):
			var fm := f as MeshInstance3D
			fm.visible = true
			fm.rotation.z = randf() * TAU
	for sm in w.smokes:
		if is_instance_valid(sm) and not (sm as CPUParticles3D).emitting:
			(sm as CPUParticles3D).emitting = true


## Flash and smoke timers, every tick (also when the car is wrecked, so nothing sticks on).
func _tick_barrels(delta: float) -> void:
	for id in weapons:
		var w: Dictionary = weapons[id]
		if not w.has("tips"):
			continue
		if w.flash_t > 0.0:
			w.flash_t -= delta
			if w.flash_t <= 0.0:
				for f in w.flashes:
					if is_instance_valid(f):
						(f as MeshInstance3D).visible = false
		if w.smoke_t > 0.0:
			w.smoke_t -= delta
			if w.smoke_t <= 0.0:
				for sm in w.smokes:
					if is_instance_valid(sm):
						(sm as CPUParticles3D).emitting = false


## Kept for old callers (lookdev tools): the welded roof pod as one mesh.
static func pod_mesh() -> ArrayMesh:
	return GunArt.rocket_pod(1)


## Point a gun's visual along `dir` (world). Turrets turn the drum in yaw and lift only the guns.
func _aim_visual(w: Dictionary, dir: Vector3, xf: Transform3D) -> void:
	var p: Node3D = w.pivot
	if w.has("pitch"):
		var l := xf.basis.inverse() * dir
		p.rotation = Vector3(0.0, atan2(-l.x, -l.z), 0.0)
		(w.pitch as Node3D).rotation = Vector3(asin(clampf(l.y, -1.0, 1.0)), 0.0, 0.0)
	elif absf(dir.dot(xf.basis.y)) < 0.99:
		p.look_at(p.global_position + dir, xf.basis.y)
	if w.has("gunner") and is_instance_valid(w.gunner):
		var l2 := xf.basis.inverse() * dir
		var yaw := atan2(-l2.x, -l2.z)
		var gn := w.gunner as Node3D
		var off := Vector3(0, -1.04 + 0.0, 0.48).rotated(Vector3.UP, yaw)
		gn.position = (p.position) + off
		# He rides the bed: leans back as the car accelerates, forward under braking, outward in
		# turns (2026-12-10). Smoothed acceleration in the car's frame, a few degrees at most.
		var dt := maxf(get_physics_process_delta_time(), 0.001)
		var lv := vehicle.linear_velocity if vehicle else Vector3.ZERO
		var acc := (lv - Vector3(w.get("pv", lv))) / dt
		w["pv"] = lv
		var la := xf.basis.inverse() * acc
		var lean: Vector2 = Vector2(w.get("lean", Vector2.ZERO)).lerp(Vector2(clampf(-la.z * 0.012, -0.22, 0.22), clampf(-la.x * 0.014, -0.25, 0.25)), clampf(dt * 6.0, 0.0, 1.0))
		w["lean"] = lean
		gn.basis = Basis(Vector3.FORWARD, lean.y) * Basis(Vector3.RIGHT, lean.x) * Basis(Vector3.UP, yaw)
		# GPU clip (people_gpu GUNNER): braced at the grips, shaking while the gun runs.
		var firing := 1 if fire_primary and int(w.get("ammo", 1)) != 0 else 0
		if int(gn.get_meta("firing", -1)) != firing and gn is MultiMeshInstance3D:
			gn.set_meta("firing", firing)
			var gmi := gn as MultiMeshInstance3D
			_GPU.set_clip(gmi, _GPU.clip_data(gmi.multimesh.mesh as ArrayMesh, "gunner_fire" if firing else "gunner", randf() * 2.0))


## The bed gunner was thrown off (Mayhem): the bed gun falls silent and stays where it points.
func gunner_lost() -> void:
	for id in weapons:
		var w: Dictionary = weapons[id]
		if w.has("gunner"):
			w.ammo = 0
			w.erase("gunner")
	ammo_changed.emit()


## World muzzle of a pivoted gun: the barrel tip, following where the gun points.
func _muzzle_of(w: Dictionary, xf: Transform3D) -> Vector3:
	if w.has("barrel") and w.pivot and is_instance_valid(w.pivot):
		var base: Vector3 = (w.pitch as Node3D).global_position if w.has("pitch") else (w.pivot as Node3D).global_position
		return base + (w.dir as Vector3) * float(w.barrel)
	return xf * (w.muzzle as Vector3)


func cycle_rear() -> void:
	rear_sel = _cycle(REAR, rear_sel)
	ammo_changed.emit()


func cycle_heavy() -> void:
	heavy_sel = _cycle(HEAVY, heavy_sel)
	ammo_changed.emit()


func _cycle(group: Array, cur: String) -> String:
	var have := group.filter(func(i): return weapons.has(i))
	if have.is_empty():
		return ""
	return have[(have.find(cur) + 1) % have.size()]


func has(id: String) -> bool:
	return weapons.has(id)


func ammo(id: String) -> int:
	return weapons[id].ammo if weapons.has(id) else 0


func _physics_process(delta: float) -> void:
	if not _bullets.is_empty():
		_step_bullets(delta)
	_tick_barrels(delta)
	if vehicle == null or vehicle.is_wrecked:
		return
	var xf := vehicle.global_transform
	for id in weapons:
		var w: Dictionary = weapons[id]
		var spec: Dictionary = w.spec
		w.cd = maxf(0.0, w.cd - delta)
		if id in REAR:
			if id == rear_sel and fire_secondary and w.cd <= 0.0 and w.ammo != 0:
				match id:
					"mines":
						_drop_mine(xf * w.muzzle, w.dmg_mult)
					"oil":
						_drop_oil(xf, w.size)
					"smoke":
						_lay_smoke(w.size)
					"estrepes":
						_drop_estrepes(xf, w.size)
				w.ammo -= 1
				w.cd = 1.0 / spec.rate
				fired.emit(id)
				ammo_changed.emit()
			continue
		if id == "cannon":
			if id == heavy_sel and fire_heavy and w.cd <= 0.0 and w.ammo != 0:
				_fire_cannon(xf, spec)
				w.ammo -= 1
				w.cd = 1.0 / spec.rate
				fired.emit(id)
				ammo_changed.emit()
			continue
		if id == "rockets":
			var rm: Vector3 = xf * w.muzzle
			var rd := _aim_dir(xf, rm, spec)
			if w.pivot:
				(w.pivot as Node3D).look_at(w.pivot.global_position + rd, xf.basis.y)
			if id == heavy_sel and fire_heavy and w.cd <= 0.0 and w.ammo != 0:
				var r := Rocket.new()
				r.shooter = vehicle
				r.damage_mult = w.dmg_mult
				r.dir = rd
				r.target = lock_target if lock_target and is_instance_valid(lock_target) else null
				vehicle.get_parent().add_child(r)
				r.global_position = rm + rd * 0.6
				Sfx.at(Sfx.alt("rocket_launch", "backfire"), rm, -2.0, 0.08)
				w.ammo -= 1
				w.cd = 1.0 / spec.rate
				fired.emit(id)
				ammo_changed.emit()
			continue
		var muzzle: Vector3 = xf * w.muzzle
		var want := _aim_dir(xf, muzzle, spec)
		if spec.has("turn_rate"):
			var cur: Vector3 = w.dir
			var ang := cur.angle_to(want)
			var step := deg_to_rad(spec.turn_rate) * delta
			if ang > step and ang > 0.0001:
				w.dir = cur.slerp(want, step / ang).normalized()
			else:
				w.dir = want
		else:
			w.dir = want
		if w.pivot:
			_aim_visual(w, w.dir, xf)
		muzzle = _muzzle_of(w, xf)
		if id == "mg" or id == "ponto50":
			gimbal_point = muzzle + w.dir * muzzle.distance_to(aim_point)
		if fire_primary and w.cd <= 0.0 and w.ammo != 0:
			var tips := _barrel_tips(w)
			if tips.is_empty():
				_shoot(id, spec, muzzle, w.dir)
			else:
				# One round per barrel, same cycle; the gun's damage is split across them so the
				# tuned time-to-kill holds (DPS per gun, not per barrel). One ammo = one cycle.
				for i in tips.size():
					_shoot(id, spec, tips[i], w.dir, 1.0 / tips.size(), i)
				_barrels_fired(w)
			if w.ammo > 0:
				w.ammo -= 1
			w.cd = 1.0 / spec.rate
			fired.emit(id)
			ammo_changed.emit()


## Direction from the muzzle toward the aim point, clamped to the mount's arc (in car frame).
func _aim_dir(xf: Transform3D, muzzle: Vector3, spec: Dictionary) -> Vector3:
	var d := aim_point - muzzle
	if d.length() < 0.5:
		d = -xf.basis.z
	var l := xf.basis.inverse() * d.normalized()
	var yaw := atan2(-l.x, -l.z)
	var pitch := asin(clampf(l.y, -1.0, 1.0))
	# Daniel 2026-12-06: the player's bonnet MG swings ~75° each side; AI cars keep the narrow arc.
	var ylim := deg_to_rad(float(spec.get("player_yaw", spec.yaw)) if vehicle.team == 0 else float(spec.yaw))
	yaw = clampf(yaw, -ylim, ylim)
	pitch = clampf(pitch, deg_to_rad(spec.pitch_min), deg_to_rad(spec.pitch_max))
	var local := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	return (xf.basis * local).normalized()


func _shoot(id: String, spec: Dictionary, muzzle: Vector3, dir: Vector3, share := 1.0, barrel := -1) -> void:
	var sp := deg_to_rad(spec.spread * spread_mult)
	var axis1 := dir.cross(Vector3.UP).normalized()
	if axis1.length() < 0.1:
		axis1 = Vector3.RIGHT
	var axis2 := dir.cross(axis1).normalized()
	var d := dir.rotated(axis1, _rng.randfn(0.0, sp)).rotated(axis2, _rng.randfn(0.0, sp))
	var world := vehicle.get_parent()
	shots_fired += 1
	_STIM.post("gun", muzzle, -1.0, vehicle)       # the street hears it (AI plan phase 1)
	# Twin guns: each barrel its own take (Sfx never plays the same take twice running), the
	# second a touch lower and quieter, so the pair stacks into a thicker report, not a louder one.
	var vol := -3.0 if id != "smg" else -6.0
	Sfx.at(_shot_sound(id), muzzle, vol - (1.5 if barrel > 0 else 0.0), 0.06 if id != "cannon" else 0.02, 0.0,
		0.96 if barrel > 0 else 1.0)
	var spd: float = spec.get("speed", 400.0)
	var b := {"id": id, "pos": muzzle, "vel": d * spd + vehicle.linear_velocity, "life": spec.range / spd,
		"dmg": spec.damage * damage_mult * share * (0.7 if id == "cannon" and vehicle.team != 0 else 1.0), "dir": d,
		"mesh": _bullet_mesh(world, id), "barrel": maxi(barrel, 0)}
	_bullets.append(b)
	if Feel.is_player(vehicle) and barrel <= 0:
		Feel.recoil(id == "cannon")
	if barrel >= 0:
		pass                      # the barrel's own pooled flash (_barrels_fired)
	elif id != "smg":
		Effects.muzzle_flash(vehicle, vehicle.global_transform.affine_inverse() * muzzle)


## Each gun its own report (Gun Art Bible / feel review D2: the gun is the loudest moment). New
## library sounds (cannon_shot, ponto50_shot, bedgun_shot) take over when their files exist.
static func _shot_sound(id: String) -> String:
	match id:
		"mg":
			return "mg_shot"
		"ponto50":
			return Sfx.alt("ponto50_shot", "turret_shot")
		"turret":
			return "turret_shot"
		"cannon":
			return Sfx.alt("cannon_shot", "explosion")
		"bed_gun":
			return Sfx.alt("bedgun_shot", "mg_shot")
	return "smg_shot"


## Tracer meshes are pooled per gun system (2026-12-09: twin barrels doubled them; 60 fps at
## 3440x1440 rule): one shared BoxMesh per calibre, nodes reused, never freed mid-fight.
static var _tracer_meshes := {}
var _tracer_pool: Array[MeshInstance3D] = []


static func _tracer_mesh(id: String) -> BoxMesh:
	var k := "cannon" if id == "cannon" else ("ponto50" if id == "ponto50" else "mg")
	if not _tracer_meshes.has(k):
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.22, 1.2) if k == "cannon" else (Vector3(0.08, 0.08, 3.6) if k == "ponto50" else Vector3(0.05, 0.05, 3.2))
		_tracer_meshes[k] = bm
	return _tracer_meshes[k]


func _release_tracer(mi: Variant) -> void:
	if is_instance_valid(mi):
		(mi as MeshInstance3D).visible = false
		_tracer_pool.append(mi)


func _bullet_mesh(world: Node, id: String) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	while not _tracer_pool.is_empty() and mi == null:
		var c = _tracer_pool.pop_back()
		if is_instance_valid(c) and c.is_inside_tree() and c.get_parent() == world:
			mi = c
		elif is_instance_valid(c):
			c.queue_free()
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
	var heavy := id == "cannon"
	mi.mesh = _tracer_mesh(id)
	var col := Color(1.0, 0.85, 0.35)
	if vehicle.team != 0:
		col = Color(1.0, 0.45, 0.3)       # enemy tracers run redder: you can read where fire comes from
	if heavy:
		col = Color(1.0, 0.6, 0.2)
	mi.material_override = Effects.glow(col)
	mi.visible = false
	return mi


func _step_bullets(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var world := vehicle.get_parent() if vehicle and is_instance_valid(vehicle) else get_parent()
	var keep: Array = []
	for b in _bullets:
		var from: Vector3 = b.pos
		var drop: float = SPECS[b.id].get("drop", 0.0) if SPECS.has(b.id) else 0.0
		b.vel += Vector3.DOWN * drop * delta
		var to: Vector3 = from + b.vel * delta
		var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4)
		if vehicle and is_instance_valid(vehicle):
			q.exclude = [vehicle.get_rid()]
		var hit := space.intersect_ray(q)
		b.life -= delta
		var th := _tyre_on_path(from, to, hit)
		if not th.is_empty():
			_release_tracer(b.mesh)
			_impact_tyre(b, th, world)
			continue
		var mi: MeshInstance3D = b.mesh
		if hit.is_empty() and b.life > 0.0:
			b.pos = to
			if is_instance_valid(mi):
				var dir: Vector3 = (b.vel as Vector3).normalized()
				mi.visible = true
				mi.global_position = to - dir * 1.0
				mi.look_at(to + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
			keep.append(b)
			continue
		_release_tracer(mi)
		if hit.is_empty():
			if b.id == "cannon":
				Effects.explosion(world, to, 0.4)
			continue
		_impact(b, hit, world)
	_bullets = keep


func _impact(b: Dictionary, hit: Dictionary, world: Node) -> void:
	var id: String = b.id
	var d: Vector3 = (b.vel as Vector3).normalized()
	var car := vehicle_of(hit.collider)
	var mine: bool = vehicle != null and is_instance_valid(vehicle)
	var heli := Helicopter.of(hit.collider)
	if heli:
		if mine and not heli.is_wrecked:
			heli.apply_hit(b.dmg * (1.0 if id != "cannon" else 1.6), hit.position, vehicle, id == "cannon")
			shots_hit += 1
			Sfx.at("bullet_hit", hit.position, -4.0, 0.2, 0.06)
			hit_confirmed.emit(true, heli.is_wrecked)
			if id == "cannon":
				Effects.explosion(world, hit.position, 0.5)
		Effects.sparks(world, hit.position, true)
		return
	if car:
		if mine and car.team != vehicle.team and not car.is_wrecked:
			var f := car.facing_of(hit.position)
			var armoured: bool = car.condition.get("armour_" + f, 0.0) > 0.0
			car.apply_hit(b.dmg, hit.position, vehicle, id == "cannon")
			if id == "cannon":
				car.apply_impulse(d * car.mass * 1.6, hit.position - car.global_position)
				Effects.explosion(world, hit.position, 0.5)
			shots_hit += 1
			Sfx.at("bullet_hit", hit.position, -8.0 if armoured else -5.0, 0.2 if armoured else 0.05, 0.06, 1.0,
				"bullet_hit#%d" % int(b.get("barrel", 0)))
			if armoured and id != "cannon" and randf() < 0.3:
				Sfx.at(Sfx.alt("ricochet", "bullet_hit"), hit.position, -10.0, 0.12, 0.12)
			hit_confirmed.emit(armoured, car.is_wrecked)
			Effects.sparks(world, hit.position, armoured)
		else:
			Effects.sparks(world, hit.position, true)
	else:
		if hit.collider is RigidBody3D:
			(hit.collider as RigidBody3D).apply_impulse(d * (40.0 if id != "cannon" else 600.0), hit.position - hit.collider.global_position)
		Effects.sparks(world, hit.position, false)
		if id == "cannon":
			Effects.explosion(world, hit.position, 0.4)
		elif mine and Feel.is_player(vehicle):
			# Misses that hit the street or a wall used to land silent: a chip of concrete, now and then a whine.
			var wn := Sfx.alt("ricochet", "bullet_hit") if randf() < 0.25 else Sfx.alt("bullet_world", "bullet_hit")
			Sfx.at(wn, hit.position, -12.0, 0.15, 0.07, 1.0, wn + "#%d" % int(b.get("barrel", 0)))


## Wheels are hit zones without collision shapes: test the bullet's step against each nearby
## wheel (a sphere a touch bigger than the tyre). A hit on the body right around a wheel arch
## counts too, since the side panel sits just outside the tyre.
static var _veh_frame := -1
static var _veh_cache: Array = []


func _tyre_on_path(from: Vector3, to: Vector3, hit: Dictionary) -> Dictionary:
	var end := to
	var hit_car: BBVehicle = null
	if not hit.is_empty():
		hit_car = vehicle_of(hit.collider)
		if hit_car == null:
			end = hit.position        # a wall or the road got it first
		else:
			# Past the skin into the arch: 0.6 m since the hood guns sit on the hood (2026-12-07),
			# shooting down a touch steeper than the old buried block did.
			end = hit.position + (to - from).normalized() * 0.6
	var frame := Engine.get_physics_frames()
	if frame != _veh_frame:
		_veh_frame = frame
		_veh_cache = get_tree().get_nodes_in_group("vehicles")
	var seg := end - from
	var seg_len := seg.length()
	if seg_len < 0.001:
		return {}
	var dir := seg / seg_len
	var mid := from + seg * 0.5
	var best := {}
	var best_t := INF
	var mine: bool = vehicle != null and is_instance_valid(vehicle)
	for v in _veh_cache:
		var car := v as BBVehicle
		if car == null or not is_instance_valid(car) or car.is_wrecked or (mine and (car == vehicle or car.team == vehicle.team)):
			continue
		if car.global_position.distance_to(mid) > seg_len * 0.5 + 4.0:
			continue
		var r: float = car.tuning.wheel_radius * 1.15
		for i in car.wheels.size():
			var c := car.wheel_centre(car.wheels[i])
			var t := clampf((c - from).dot(dir), 0.0, seg_len)
			if t >= best_t:
				continue
			if (from + dir * t).distance_to(c) < r:
				best_t = t
				best = {"car": car, "wheel": i, "pos": from + dir * t}
	return best


func _impact_tyre(b: Dictionary, th: Dictionary, world: Node) -> void:
	var car: BBVehicle = th.car
	var wi: int = th.wheel
	var was: bool = car.wheels[wi].rim
	var dmg: float = b.dmg
	car.hit_tyre(wi, dmg, th.pos, vehicle if vehicle and is_instance_valid(vehicle) else null)
	if b.id == "cannon":
		# A shell through the wheel also takes the corner of the car with it.
		car.apply_hit(dmg * 0.6, th.pos, vehicle, true)
		car.apply_impulse((b.vel as Vector3).normalized() * car.mass * 1.2, th.pos - car.global_position)
		Effects.explosion(world, th.pos, 0.4)
	if vehicle and is_instance_valid(vehicle) and car.team != vehicle.team:
		shots_hit += 1
		tyre_hit.emit(car.wheels[wi].rim and not was)


func _exit_tree() -> void:
	for b in _bullets:
		if is_instance_valid(b.mesh):
			b.mesh.queue_free()
	_bullets.clear()
	for mi in _tracer_pool:
		if is_instance_valid(mi):
			mi.queue_free()
	_tracer_pool.clear()


static func vehicle_of(o: Variant) -> BBVehicle:
	if not is_instance_valid(o):
		return null
	var n := o as Node
	while n:
		if n is BBVehicle:
			return n
		n = n.get_parent()
	return null


func _drop_oil(xf: Transform3D, size := 1.0) -> void:
	var o := OilSlick.new()
	o.owner_vehicle = vehicle
	vehicle.get_parent().add_child(o)
	var back: Vector3 = xf * Vector3(0, 0, vehicle.tuning.size.z * 0.5 + 4.5)
	var q := PhysicsRayQueryParameters3D.create(back + Vector3.UP * 2.0, back + Vector3.DOWN * 4.0, 1)
	q.exclude = [vehicle.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var fwd := -xf.basis.z
	fwd.y = 0.0
	o.global_transform = Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP).scaled(Vector3(size, 1.0, size)), hit.position if not hit.is_empty() else back)
	Sfx.at("scrape", back, -6.0, 0.2)


func _lay_smoke(size := 1.0) -> void:
	var sm := SmokeScreen.new()
	sm.source = vehicle
	sm.emit_mult = size
	vehicle.get_parent().add_child(sm)
	Sfx.at("wind", vehicle.global_position, -4.0, 0.1)


## The broadside: the side nearest the aim point, within ±side_arc of square-on.
func _fire_cannon(xf: Transform3D, spec: Dictionary) -> void:
	var g := -vehicle.tuning.com_height
	var local_aim := xf.affine_inverse() * aim_point
	var sd := -1.0 if local_aim.x < 0.0 else 1.0
	var muzzle_l := Vector3(sd * (vehicle.tuning.size.x * 0.5 + 0.6), g + 0.85, -0.3)
	var cw: Dictionary = weapons.get("cannon", {})
	if cw.has("side_x"):
		muzzle_l = Vector3(sd * (float(cw.side_x) + 0.72), float(cw.side_y), float(cw.side_z))
	var muzzle := xf * muzzle_l
	var want := (aim_point - muzzle).normalized()
	var l := xf.basis.inverse() * want
	var yaw := atan2(l.z, absf(l.x))             # 0 = square out of the side
	var arc := deg_to_rad(spec.side_arc)
	yaw = clampf(yaw, -arc, arc)
	var pitch := clampf(asin(clampf(l.y, -1.0, 1.0)), deg_to_rad(-12.0), deg_to_rad(16.0))
	var dl := Vector3(sd * cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch))
	var dir := (xf.basis * dl).normalized()
	_shoot("cannon", spec, muzzle, dir)
	vehicle.apply_impulse(-dir * vehicle.mass * 0.6, muzzle - vehicle.global_position)


func _drop_mine(pos: Vector3, dmg := 1.0) -> void:
	Sfx.at("mine_drop", pos)
	var m := Mine.new()
	m.owner_vehicle = vehicle
	m.damage_mult = dmg
	m.mine_hit.connect(func(c): mine_hit.emit(c))
	vehicle.get_parent().add_child(m)
	# Cars sit on layer 1 too: a tailgater's bonnet must not hold the mine up in the air.
	# Look through any car under the drop point to the road, and fuse that car (Mine.fuse_car).
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP, pos + Vector3.DOWN * 4.0, 1)
	var skip: Array[RID] = [vehicle.get_rid()]
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	for _i in 3:
		if hit.is_empty() or not (hit.collider is BBVehicle):
			break
		if m.fuse_car == null and not (hit.collider as BBVehicle).is_wrecked:
			m.fuse_car = hit.collider
		skip.append((hit.collider as BBVehicle).get_rid())
		q.exclude = skip
		hit = get_world_3d().direct_space_state.intersect_ray(q)
	m.global_position = hit.position if not hit.is_empty() and not (hit.collider is BBVehicle) else pos


## Estrepes: a chain of caltrops laid across the lane 4 m behind the car (Gun Art Bible v1).
func _drop_estrepes(xf: Transform3D, size := 1.0) -> void:
	var back: Vector3 = xf * Vector3(0, 0, vehicle.tuning.size.z * 0.5 + 3.5)
	var q := PhysicsRayQueryParameters3D.create(back + Vector3.UP * 2.0, back + Vector3.DOWN * 4.0, 1)
	q.exclude = [vehicle.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var e := Estrepes.new()
	e.owner_vehicle = vehicle
	e.width = Estrepes.LENGTH * size
	vehicle.get_parent().add_child(e)
	var fwd := -xf.basis.z
	fwd.y = 0.0
	e.global_transform = Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), hit.position if not hit.is_empty() else back)
	Sfx.at("clank", back, -4.0, 0.2)
