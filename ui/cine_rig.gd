extends Node3D
## A moving chase for cutscene shots (opening v2, 2026-12-08): the cars really drive down the
## district at speed, and the camera is rigged to them the way the reference films shot cars.
## Built by StoryStage when a [shot: stage ...] has chase=:
##
##   [shot: stage district=aterro tod=night chase=hero_coupe,viuva_negra,police_sedan at=300 speed=125 cam=heli bars=4]
##
## chase: Game.CARS ids or car kinds, first is the one the camera follows (on=N picks another)
## speed: km/h of the lead car (default 120); the pack closes on it slowly
## gap: metres between cars (default 15)
## cam (rigs):
##   heli     high and behind, sliding down toward the pack (Vanishing Point aerials)
##   bumper   on the lead car's nose looking back at it, the pack in its lights (Bullitt)
##   track    a camera car alongside at the same speed, long lens (Bullitt)
##   chase    low behind the lead car, the street pouring past (Baby Driver)
##   hood     on the bonnet looking in through the windscreen at the driver (driver=cast id)
##   cockpit  the driver's seat of the lead car, the real game cockpit, moving
##   passenger from the passenger seat across at the driver (driver=cast id), the street
##            streaming past his window (Drive)
##   passby   locked off at the kerb; the pack blows past and the lens whips after it (Drive)
##   across   long lens across the road at the cast on the far pavement; the pack crosses the
##            frame between them (people=..., park=kinds parked beside them)
##   ground   low in the road ahead; the lead car comes straight at the lens and splits past it
## cabin: 1 builds the lead car with its real cabin on any rig, so a panel that shares the pack can
##   sit inside it (ui/panel_board.gd, with=)
## shake: 0..1 handheld/mount vibration (each rig has its own default)
## Engine and siren sound is rendered from the same motion, so pass-bys whoosh and doppler.
## Loaded by path from StoryStage (no class_name).

const _IDLE := preload("res://art/people/idle_motion.gd")
const _CarFX := preload("res://art/car_fx.gd")
const _OPALA := preload("res://art/opala_art.gd")          ## hero Opala (2026-12-18)
const _CarAudio := preload("res://vehicle/car_audio.gd")
const LANE := 3.5
## The driver figure's own render layer: seen from every lens but the driver's own eyes.
const DRIVER_LAYER := 1 << 11
const RIGS := ["heli", "bumper", "track", "chase", "hood", "cockpit", "passenger", "passby", "across", "ground"]

var district: District
var cam: Camera3D
var stage: Node                      ## StoryStage (for its cockpit car and cast helpers)
var kv := {}
var frozen := false
var t := 0.0
var dur := 8.0                       ## shot length (s): pass-bys are timed to its middle
var night := true
var rig := "track"
var on := 0
var shake := 0.0
var share: Node3D = null            ## a rig whose cars this one only films (split screen: one pack, many lenses)
var ct := 0.0                        ## this lens's own clock (t is the pack's)
var cars: Array = []                 ## {node, s0, lat0, v, phase, weave, wheels, r, beacon, kind}
var _fixed := Transform3D()
var _look := Vector3.ZERO
var _look_init := false
var _pass_s := 0.0
var _noise := FastNoiseLite.new()
var _engs: Array = []                ## [player, car index] per engine heard (one per car, up to 6)
var _siren: AudioStreamPlayer
var _tyre: AudioStreamPlayer         ## squeal on the hard lane changes (the smoke puffs)
var _wind: AudioStreamPlayer         ## air past the car on the rigs that ride with it
var _road: AudioStreamPlayer         ## cabin road roar inside the car (cockpit, passenger, hood)
var _alat := {}                      ## car index -> lateral accel this frame
var _prev_d := {}
var _dt := 0.016


func setup(p_stage: Node, p_district: District, p_cam: Camera3D, p_kv: Dictionary, shot_len: float, is_night: bool, p_share: Node3D = null) -> void:
	stage = p_stage
	district = p_district
	cam = p_cam
	kv = p_kv
	dur = maxf(shot_len, 1.0)
	night = is_night
	rig = str(kv.get("cam", "track"))
	on = int(kv.get("on", 0))
	_noise.seed = hash(str(kv)) & 0xffff
	_noise.frequency = 0.9
	if p_share:
		share = p_share
		cars = share.cars
		on = clampi(on, 0, maxi(0, cars.size() - 1))
		_lens()
		step(0.0)
		return
	var v := float(kv.get("speed", 120.0)) / 3.6
	var gap := float(kv.get("gap", 15.0))
	var at := float(kv.get("at", 300.0))
	var ids: PackedStringArray = str(kv.get("chase", "")).split(",", false)
	# Everyone stays on one carriageway, clear of the median (viaduct pillars stand there):
	# the lead in the middle of it, the pack spread across it behind.
	var lanes := [3.6, 5.8, 2.4, 4.6, 6.2, 2.8]
	for i in ids.size():
		var id: String = ids[i]
		var model := id
		var colour := Color(0.5, 0.5, 0.5)
		if Game.CARS.has(id):
			model = Game.CARS[id].model
			colour = Game.CARS[id].colour
		elif id.begins_with("police"):
			colour = Color(0.06, 0.06, 0.07)
		var node: Node3D
		if i == 0 and (rig in ["cockpit", "passenger"] or str(kv.get("cabin", "")) == "1") and stage.has_method("_cockpit_car"):
			node = stage._cockpit_car(model, colour, district.frame_at(at, 3.6, 0.0))   # kept by the stage
		else:
			node = _OPALA.display(_OPALA.chosen_paint()) if id == "hero_coupe" else CarArt.display(model, colour)
			add_child(node)
		var c := {"node": node, "s0": at - gap * i - (2.0 if i > 0 else 0.0), "lat0": lanes[i % lanes.size()],
			"v": v * (1.0 + 0.025 * minf(i, 2)), "phase": float(i) * 1.7, "weave": 1.0 if i == 0 else 0.55,
			"wheels": [], "r": 0.32, "beacon": null, "kind": model, "id": id}
		for w in node.get_children():
			if w is MeshInstance3D and w.name != "Model":
				(c.wheels as Array).append(w)
				c.r = maxf(0.2, (w as MeshInstance3D).position.y)
		# Rear-wheel puffs: a faint road-dust wake at speed, tyre smoke on the hard lane changes
		# (2026-12-09). The cockpit car is a real BBVehicle and brings its own.
		if _CarFX.Lib.enabled and not (node is BBVehicle) and i < 5:
			var rear: Array = []
			var zmax := -INF
			for w in c.wheels:
				zmax = maxf(zmax, (w as Node3D).position.z)
			for w in c.wheels:
				if (w as Node3D).position.z > zmax - 0.1:
					rear.append(w)
			# No dust wake at night (lamp-lit specks read as fireflies) or on the rigs riding with the car
			# (the puffs it leaves stream through the lens).
			c["fx"] = _CarFX.CineWheels.new(node, rear, not night and rig not in ["chase", "bumper", "hood", "cockpit", "passenger"])
		if night and i < 5:
			# A lens in front of the lead looks straight down its beams: the fog glow washed the
			# orange Ventania to cream (2026-12-08 review). Those rigs get dry beams on the lead.
			var facing := i == on and rig in ["bumper", "hood", "ground"]
			# The pack's beams land on the lead from behind: at full power they bleached it.
			lamps(node, i == on, 0.15 if facing else 2.0)
		if id.begins_with("police") or model == "police_sedan":
			c.beacon = _beacon(node, i)
		cars.append(c)
	# The driver seen through the windscreen on the hood rig (a seated cast figure).
	# The cabin car is kept from shot to shot: last shot's driver gets out first.
	if not cars.is_empty() and share == null:
		for old in (cars[0].node as Node3D).get_children():
			if old.has_meta("cine_driver"):
				old.visible = false
				old.queue_free()
	var drv := str(kv.get("driver", ""))
	if drv != "" and not cars.is_empty() and rig != "cockpit":
		var spec := PeopleCast.by_id(drv)
		if not spec.is_empty():
			var fig := PeopleKit.build(spec, "D", "drive")
			var host: Node3D = cars[0].node
			fig.set_meta("cine_driver", true)
			host.add_child(fig)
			var base := Vector3(-0.38, float(kv.get("seat_y", 0.36)), float(kv.get("seat_z", 0.32)))
			if host is BBVehicle:
				base.y -= (host as BBVehicle).tuning.com_height
			fig.position = base
			for m in fig.find_children("*", "VisualInstance3D", true, false):
				(m as VisualInstance3D).layers = DRIVER_LAYER
			if night:
				# The dial lamps on his face, and on nothing else.
				var glow := OmniLight3D.new()
				glow.light_color = Color(1.0, 0.70, 0.38)
				glow.light_energy = 1.1
				glow.omni_range = 1.6
				glow.omni_attenuation = 0.7
				glow.light_cull_mask = DRIVER_LAYER
				glow.set_meta("cine_driver", true)
				host.add_child(glow)
				glow.position = base + Vector3(0.32, 0.62, -0.62)
			# Hands on the wheel, glances, breathing (idle_motion plays "drive" for a seated figure).
			_IDLE.attach(fig)
	on = clampi(on, 0, maxi(0, cars.size() - 1))
	# A lens riding on the car turns every lane change into a swing of the whole frame: the filmed
	# car holds its line there (weave= overrides), the pack behind still weaves.
	if not cars.is_empty():
		if kv.has("weave"):
			cars[on].weave = float(kv.weave)
		elif rig in ["bumper", "chase", "hood", "cockpit", "passenger"]:
			cars[on].weave = 0.3
	# Locked-off rigs: where the lead car is halfway through the shot.
	_pass_s = at + v * dur * float(kv.get("pass", 0.5))
	match rig:
		"passby":
			# On the pavement beside the pack's carriageway, looking up the road at it coming.
			_fixed = Transform3D(Basis(), district.point_at(_pass_s + 8.0, District.ROAD_HALF + 0.7) + Vector3.UP * 0.8)
		"across":
			# On the near pavement (it stood in the pack's outer lane and a car drove through the
			# lens, 2026-12-08 review); the pack crosses the frame between it and the cast.
			_fixed = Transform3D(Basis(), district.point_at(_pass_s - 1.5, District.ROAD_HALF + 1.3) + Vector3.UP * 1.5)
			_look = district.point_at(_pass_s, -(District.ROAD_HALF + 1.4)) + Vector3.UP * 1.35
		"ground":
			# The lead splits past a lens low on the lane line; every other car keeps its lane
			# clear of it (a police car drove through the lens, 2026-12-08 review).
			var glat := float(cars[on].lat0) - 2.4
			_fixed = Transform3D(Basis(), district.point_at(_pass_s, glat) + Vector3.UP * 0.45)
			cars[on].weave = 0.4
			_clear_lanes(glat, on)
		"track":
			_clear_lanes(clampf(float(cars[on].lat0) + (1.0 if float(cars[on].lat0) > 0.0 else -1.0) * 7.5, -(District.ROAD_HALF + 2.5), District.ROAD_HALF + 2.5), on)
	_lens()
	_audio()
	step(0.0)


## The lens of this rig: vibration, field of view and what it may see.
func _lens() -> void:
	shake = float(kv.get("shake", {"heli": 0.35, "bumper": 0.5, "track": 0.4, "chase": 0.5, "hood": 0.45,
		"cockpit": 0.55, "passenger": 0.5, "passby": 0.15, "across": 0.1, "ground": 0.0}.get(rig, 0.2)))
	cam.fov = float(kv.get("fov", {"heli": 44.0, "bumper": 60.0, "track": 38.0, "chase": 62.0, "hood": 52.0,
		"cockpit": 72.0, "passenger": 58.0, "passby": 46.0, "across": 16.0, "ground": 70.0}.get(rig, 50.0)))
	# The cabin shell (layer 2) hides in the cockpit, as in the game; mirrors (8) never show here.
	cam.cull_mask = ((0xFFFFF & ~(2 | 8)) if rig in ["cockpit", "passenger"] else (0xFFFFF & ~(4 | 8))) & ~(1 << 18)   # never the mirrors' sun
	if rig == "cockpit":
		cam.cull_mask &= ~DRIVER_LAYER


## Move every car but `keep` off a lateral line by at least CLEAR metres from its weave edge
## (cars are ~1.9 m wide), so a locked-off lens in the road is never driven through.
const CLEAR := 1.9


func _clear_lanes(lat: float, keep: int) -> void:
	for i in cars.size():
		if i == keep:
			continue
		var c: Dictionary = cars[i]
		var reach: float = float(c.weave) + 0.35
		var lo: float = 1.4 + reach
		var hi: float = District.ROAD_HALF - 1.2 - reach
		var l: float = c.lat0
		if absf(l - lat) < reach + CLEAR:
			var up_: float = lat + reach + CLEAR
			var down_: float = lat - reach - CLEAR
			if up_ <= hi:
				l = up_
			elif down_ >= lo:
				l = down_
			else:
				# No room across the carriageway: tighten its weave and take the far edge.
				c.weave = 0.15
				l = hi if absf(hi - lat) > absf(lo - lat) else lo
			c.lat0 = l


## Pull a moving camera in front of any wall, pillar or sign between it and what it films
## (the track rig opened inside a viaduct pillar, 2026-12-08 review).
func _unclip(from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return to
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return to
	var p: Vector3 = hit.position
	return p + (from - p).normalized() * 0.5


## Where people stand for this shot (StoryStage places the cast and parked cars there): across
## the road for the long lens, or right beside the pass-by camera, in the foreground.
func cast_spot() -> Dictionary:
	if rig == "passby":
		return {"s": _pass_s + 3.0, "lat": District.ROAD_HALF + 1.8, "park_lat": District.ROAD_HALF - 1.3}
	return {"s": _pass_s, "lat": -(District.ROAD_HALF + 1.4), "park_lat": -(District.ROAD_HALF - 1.3)}


static func lamps(node: Node3D, strong: bool, fog := 2.0) -> void:
	for x in [-0.55, 0.55]:
		var s := SpotLight3D.new()
		s.position = Vector3(x, 0.62, -2.25)
		s.rotation_degrees = Vector3(-5, 0, 0)
		s.light_color = Color(1.0, 0.92, 0.72)
		s.light_energy = 6.0 if strong else 2.2
		s.spot_range = 70.0
		s.spot_angle = 26.0
		s.spot_attenuation = 0.8
		s.light_volumetric_fog_energy = fog
		node.add_child(s)
	var tail := OmniLight3D.new()
	tail.position = Vector3(0, 0.7, 2.6)
	tail.light_color = Color(1.0, 0.12, 0.05)
	tail.light_energy = 1.2
	tail.omni_range = 4.0
	node.add_child(tail)


func _beacon(node: Node3D, i: int) -> OmniLight3D:
	var b := OmniLight3D.new()
	b.position = Vector3(0, 2.1, -0.1)
	b.light_color = Color(1.0, 0.08, 0.04)
	b.light_energy = 0.0
	b.omni_range = 9.0
	b.set_meta("phase", 0.37 * i)
	node.add_child(b)
	return b


## Full chase sound (Daniel 2026-12-09: the opening had only the siren). Every car gets its own
## recorded engine (the same loops the game drives, CarAudio maps, Game.CARS engine for the named
## cars), tyres squeal on the hard lane changes, wind and road roar on the rigs riding with a car.
## Engines, tyres, wind and road play on PlayerCar, the siren on Traffic (both under Carros).
## Audio rebuild 2026-12-10: the "cutscene" mix state lifts Cars +5 dB (Sfx.STATES), measured with
## tools/mix_probe.gd on abertura_akira: engines level with the score, the siren 6 dB under them.
const MIX_LIFT := 5.0
const SIREN_LIFT := 5.0

func _audio() -> void:
	for i in mini(cars.size(), 6):
		var name := _engine_loop(cars[i])
		var p := _loop(name, -60.0, "PlayerCar")
		if p:
			p.set_meta("single", not name.contains("rec_"))
			p.seek(randf() * 2.0)
			_engs.append([p, i])
	_tyre = _loop("tyre_skid", -60.0, "PlayerCar")
	if rig in ["bumper", "hood", "chase", "cockpit", "passenger", "track"]:
		_wind = _loop("wind", -60.0, "PlayerCar")
	if rig in ["hood", "cockpit", "passenger"]:
		_road = _loop("road_roll", -60.0, "PlayerCar")
	for c in cars:
		if c.beacon != null:
			_siren = _loop("siren", -60.0, "Traffic")
			break


## The loop a chase car's engine plays: its recorded layer at high revs where it has one.
func _engine_loop(c: Dictionary) -> String:
	var id := str(c.id)
	var kind := str(c.kind)
	var eng := ""
	if Game.CARS.has(id):
		eng = str(Game.CARS[id].get("engine", ""))
	if eng == "":
		eng = str(_CarAudio.REC.get(kind, _CarAudio.ENGINE.get(kind, "engine")))
	if eng.ends_with("rec"):
		return eng + "_on_3800"
	return eng + "_on"


func _loop(name: String, db: float, bus := "World") -> AudioStreamPlayer:
	var st := Sfx.stream(name)
	if st == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = bus
	p.volume_db = db
	add_child(p)
	p.play()
	return p


func stop_audio() -> void:
	var all: Array = [_siren, _tyre, _wind, _road]
	for e in _engs:
		all.append(e[0])
	for p in all:
		if p and is_instance_valid(p):
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -60.0, 0.12)
			tw.tween_callback(p.stop)


# ---------------------------------------------------------------- motion

## Where a chase car at path offset s may run: like District.steer_clear, but a whole car's
## width off any median kerb (steer_clear puts the car's centre on the kerb line; at 7 cm proud
## that sank a pair of tyres into the island in the opening).
func _clear(s: float, lat: float) -> float:
	for c in district.closures:
		if s > c[0] and s < c[1] and lat * c[2] > 2.0:
			lat = c[2] * 1.75
	for m in district.medians:
		var half: float = m[2] if m.size() > 2 else 1.8
		if s > m[0] and s < m[1] and absf(lat) < half + 1.05:
			var sd := signf(lat) if lat != 0.0 else 1.0
			lat = sd * (District.LANES[3] if half >= 3.0 else half + 1.05)
	for b in district.blocks:
		if s > b[0] and s < b[1]:
			lat = b[2]
	return lat


func _car_frame(c: Dictionary, tt: float) -> Array:
	var s: float = c.s0 + c.v * tt
	s = clampf(s, 5.0, district.length - 5.0)
	# Lane weave: a lead car changing lanes, the pack mirroring it a beat late.
	var w: float = c.weave
	var ph: float = c.phase
	# The quick second wiggle scales with the weave: at a fixed 0.35 m every 2.2 s it kept the car
	# swinging side to side all through the final chase (Daniel 2026-12-09 playtest).
	var j: float = 0.12 * clampf(w, 0.0, 1.0)
	var lat: float = clampf(c.lat0 + w * sin(tt * 1.25 + ph) + j * sin(tt * 2.9 + ph * 2.0), 1.4, District.ROAD_HALF - 1.2)
	# Out of closed lanes and off islands (narrows, branch and pier islands), eased in step().
	lat += float(c.get("ofs", 0.0))
	var dlat: float = w * 1.25 * cos(tt * 1.25 + ph) + j * 2.9 * cos(tt * 2.9 + ph * 2.0)
	var alat: float = -w * 1.5625 * sin(tt * 1.25 + ph) - j * 8.41 * sin(tt * 2.9 + ph * 2.0)
	var f := district.frame_at(s, lat, 0.0)
	var yaw := -atan2(dlat, c.v)
	var b := f.basis * Basis(Vector3.UP, yaw)
	# Body roll out of the turn and a little squat at speed: returned apart, for the body only
	# (rolling the whole car about the road lifted one pair of tyres and sank the other 6 cm).
	var roll := clampf(alat * 0.018, -0.06, 0.06)
	var body := Basis(Vector3.FORWARD, roll) * Basis(Vector3.RIGHT, 0.012)
	return [Transform3D(b, f.origin), s, lat, body, alat]


func step(delta: float) -> void:
	if share:
		if not is_instance_valid(share):
			return
		t = share.t
		if not frozen:
			ct += delta
		_camera(delta)
		return
	if not frozen:
		t += delta
		ct = t
	for i in cars.size():
		var c: Dictionary = cars[i]
		var fr := _car_frame(c, t)
		var node: Node3D = c.node
		if not is_instance_valid(node):
			continue
		if not frozen:
			var s_now: float = fr[1]
			var raw: float = float(fr[2]) - float(c.get("ofs", 0.0))
			var want: float = _clear(s_now + 30.0, raw) - raw
			want = want if absf(want) > absf(_clear(s_now, raw) - raw) else _clear(s_now, raw) - raw
			if not c.has("ofs"):
				c["ofs"] = _clear(s_now, raw) - raw      # the first frame starts clear
			c["ofs"] = move_toward(float(c.get("ofs", 0.0)), want, 3.5 * delta)
		var xf: Transform3D = fr[0]
		if node is BBVehicle:
			xf.origin += xf.basis.y * (node as BBVehicle).tuning.com_height
			xf.basis = xf.basis * (fr[3] as Basis)
		else:
			var model := node.get_node_or_null("Model") as Node3D
			if model:
				# Roll and squat about the body's middle, the wheels stay on the road.
				var piv := Vector3(0, 0.55, 0)
				var bb: Basis = fr[3]
				model.transform = Transform3D(bb, piv - bb * piv)
		node.global_transform = xf
		if not frozen:
			for w in c.wheels:
				(w as Node3D).rotate_x(-c.v * delta / c.r)
		_alat[i] = float(fr[4])
		if c.has("fx"):
			(c.fx as RefCounted).update(float(c.v), float(fr[4]), frozen)
		if c.beacon != null:
			var on_ := fmod(t * 2.6 + float((c.beacon as Node).get_meta("phase")), 1.0) < 0.45
			(c.beacon as OmniLight3D).light_energy = 3.5 if on_ else 0.0
	_camera(delta)
	if not frozen:
		_sound(delta)


func _hero() -> Node3D:
	return cars[on].node if not cars.is_empty() else null


func _camera(delta: float) -> void:
	var h := _hero()
	if h == null:
		return
	var T := h.global_transform
	if h is BBVehicle:
		T.origin -= T.basis.y * (h as BBVehicle).tuning.com_height
	var k := clampf(ct / dur, 0.0, 1.0)
	var pos := cam.global_position
	var look := T.origin
	var road := district.frame_at(cars[on].s0 + cars[on].v * t, 0.0, 0.0)
	var fwd := -road.basis.z
	var right := road.basis.x
	# Bumper and chase mounts take only part of the car's yaw: hard-mounted, every heading change
	# swung the whole frame (2026-12-09 playtest). The car still visibly turns in the frame.
	var Tm := Transform3D(road.basis.orthonormalized().slerp(T.basis.orthonormalized(), 0.35), T.origin)
	match rig:
		"heli":
			pos = T.origin - fwd * lerpf(34.0, 22.0, k) + right * lerpf(16.0, 8.0, k) + Vector3.UP * lerpf(30.0, 14.0, k)
			look = T.origin + fwd * 14.0
		"bumper":
			pos = Tm * Vector3(0.35, 0.7, -6.5)
			look = Tm * Vector3(0.0, 0.85, 10.0)
		"track":
			# A camera car on the shoulder at the same speed (Bullitt), long lens, drifting back.
			var side := 1.0 if float(cars[on].lat0) > 0.0 else -1.0
			var hs: float = cars[on].s0 + cars[on].v * t
			var tl: float = clampf(float(cars[on].lat0) + side * 7.5, -(District.ROAD_HALF + 2.5), District.ROAD_HALF + 2.5)
			pos = district.point_at(hs + lerpf(1.5, -1.5, k), tl) + Vector3.UP * 0.9
			look = T.origin + Vector3.UP * 0.7 + fwd * 0.6
		"chase":
			pos = Tm * Vector3(0.0, 1.25, 7.0)
			look = Tm * Vector3(0.0, 0.9, -14.0)
		"hood":
			pos = T * Vector3(0.2, 1.22, -2.0)
			look = T * Vector3(-0.36, 1.05, 0.35)
		"passenger":
			var vt := h.global_transform
			pos = vt * Vector3(0.45, 0.72, 0.22)
			look = vt * Vector3(-0.40, float(kv.get("aim", 0.74)), 0.0)
		"cockpit":
			pos = T * Vector3(-0.38, 0.74 + 0.6, 0.15)
			look = T * Vector3(-0.38, 0.6 + 0.6, -40.0)
			if h is BBVehicle:
				var vt := h.global_transform
				pos = vt * Vector3(-0.38, 0.74, 0.15)
				look = vt * Vector3(-0.38, 0.6, -40.0)
		"passby", "ground":
			pos = _fixed.origin
			var want := T.origin + Vector3.UP * 0.7
			if not _look_init:
				_look = want
				_look_init = true
			# A camera operator whipping after the car: lags a touch, then catches up.
			_look = _look.lerp(want, 1.0 - exp(-delta * (7.0 if rig == "passby" else 3.0)))
			look = _look
		"across":
			pos = _fixed.origin
			look = _look
	if rig in ["heli", "track", "chase", "bumper"]:
		pos = _unclip(T.origin + Vector3.UP * 0.9, pos)
	var sh := Vector3.ZERO
	if shake > 0.0:
		var n := t * 7.0
		sh = Vector3(_noise.get_noise_2d(n, 0.0), _noise.get_noise_2d(0.0, n), _noise.get_noise_2d(n, n)) * 0.06 * shake
		# Mount vibration at speed on the car rigs.
		if rig in ["bumper", "hood", "chase", "cockpit", "passenger"]:
			sh += Vector3(0, sin(t * 53.0) * 0.006, 0) * shake
	if pos.distance_squared_to(look) < 0.01:
		return
	cam.global_transform = Transform3D(Basis(), pos + sh).looking_at(look + sh * 0.5, Vector3.UP)


## Engines, tyres and siren from where the cars actually are: loudness by distance, doppler by
## closing speed, so a pass-by roars in and drops away, and a car-mounted rig holds a steady howl.
func _sound(delta: float) -> void:
	if cam == null:
		return
	var eye := cam.global_position
	_dt = maxf(delta, 0.004)
	for e in _engs:
		var i: int = e[1]
		_drive_player(e[0], eye, i, 0.0 if i == on else -3.0)
	var onboard := rig in ["bumper", "hood", "chase", "cockpit", "passenger"]
	var v: float = cars[on].v if not cars.is_empty() else 30.0
	# Tyres: the hardest-turning car near the lens.
	if _tyre:
		var best := -60.0
		for i in cars.size():
			if not is_instance_valid(cars[i].node):
				continue
			var a := absf(float(_alat.get(i, 0.0)))
			if a < 1.6:
				continue
			var d := eye.distance_to((cars[i].node as Node3D).global_position)
			var db := -16.0 + 6.0 * clampf((a - 1.6) / 2.5, 0.0, 1.0) - 18.0 * log(maxf(d, 4.0) / 4.0) / log(10.0)
			best = maxf(best, db)
		_tyre.volume_db = lerpf(_tyre.volume_db, clampf(best, -60.0, -10.0) + MIX_LIFT, 0.2)
	if _wind:
		_wind.volume_db = clampf(-30.0 + v * 0.35, -30.0, -12.0) + MIX_LIFT if onboard or rig == "track" else -60.0
		_wind.pitch_scale = Sfx.safe_pitch(clampf(0.8 + v / 120.0, 0.8, 1.3))
	if _road:
		_road.volume_db = -12.0 + MIX_LIFT
	if _siren:
		var best := 1e9
		for c in cars:
			if c.beacon != null and is_instance_valid(c.node):
				best = minf(best, eye.distance_to((c.node as Node3D).global_position))
		# Kept under the engines: a cue of who is chasing, not a lead instrument.
		_siren.volume_db = clampf(-12.0 - 20.0 * log(maxf(best, 6.0) / 6.0) / log(10.0), -40.0, -12.0) + MIX_LIFT + SIREN_LIFT


func _drive_player(p: AudioStreamPlayer, eye: Vector3, i: int, top_db: float) -> void:
	if p == null or i >= cars.size() or not is_instance_valid(cars[i].node):
		return
	var pos: Vector3 = (cars[i].node as Node3D).global_position
	var d := eye.distance_to(pos)
	var last: float = _prev_d.get(i, d)
	var closing := (last - d) / _dt
	_prev_d[i] = d
	var onboard := rig in ["bumper", "hood", "chase", "cockpit", "passenger"] and i == on
	# Gentler roll-off than the free field (the street's walls carry it): -16 dB per tenfold.
	var db := top_db - 16.0 * log(maxf(d, 4.0) / 4.0) / log(10.0)
	if onboard:
		db = top_db - 1.0
	p.volume_db = clampf(db, -50.0, top_db) + MIX_LIFT
	var dop := 1.0 if onboard else clampf(343.0 / (343.0 - clampf(closing, -60.0, 60.0)), 0.82, 1.2)
	# Single-loop engines (flat four, four, diesel) are made at 2,000 rpm: chase revs are ~3,800.
	var base := 1.0
	if p.has_meta("single") and p.get_meta("single"):
		base = 1.6
	p.pitch_scale = Sfx.safe_pitch(lerpf(p.pitch_scale, base * dop, 0.35))
