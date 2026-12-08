class_name StoryStage
extends SubViewportContainer
## In-engine shots for cutscenes: a real district, light and weather, parked cars and the cast
## standing by them, seen from a named camera that drifts slowly. Rendered low-res and graded
## like the game. Built from a [shot: stage ...] directive:
##
##   [shot: stage district=ponte tod=dusk weather=clear at=1800 cam=low move=push cars=hero_coupe people=juca,chico]
##
## district: aterro, lapa, copacabana, porto, santa_teresa, ponte (World District ids)
## tod: noon, dusk, night, dawn (dawn = dusk light)      weather: clear, overcast, rain, storm
## at: metres along the district path (default 400)       landmark: a world/landmarks.gd set piece
## cam: wide, low, side, front, sky, skyline, cockpit, close   move: none, push, pull, pan, orbit, rise
## cars: Game.CARS ids or enemy kinds (sedan, pickup, van, blindado, patrol), comma list; first is the hero
## burn: car ids shown burnt out                          people: cast ids standing by the first car
## Cast members are placeholders (coloured figures with a name) until art/characters/<id>.tscn exists.

const _IDLE := preload("res://art/people/idle_motion.gd")
const _RIG := preload("res://ui/cine_rig.gd")
const TOD_ALIAS := {"dawn": "dusk", "sunrise": "dusk", "day": "noon", "": "dusk"}
const KIND_COLOURS := {"sedan": Color(0.62, 0.10, 0.08), "pickup": Color(0.10, 0.10, 0.10), "van": Color(0.30, 0.36, 0.26),
	"blindado": Color(0.22, 0.24, 0.20), "patrol": Color(0.06, 0.06, 0.07), "wagon": Color(0.30, 0.42, 0.26)}

var viewport: SubViewport
var root: Node3D
var district: District
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var params := {}
var _built_key := ""
var _cars: Array[Node3D] = []
var _people: Array[Node3D] = []
var _cockpit: BBVehicle = null   ## the first car, built as a real vehicle with its interior for cam=cockpit
var _t := 0.0
var _move := "none"
var _cam_from := Transform3D()
var _cam_to := Transform3D()
var _focus := Vector3.ZERO
var frozen := false
var oficina := false              ## district=oficina: the built shed instead of a street
var rig: Node3D = null            ## ui/cine_rig.gd when the shot has chase=: moving cars, rigged camera
var _cache := {}                  ## built stages by key, so a cut between districts never rebuilds
var set_root: Node3D
## Where the cast stands in the shed, in order, with a pose each (people=a,b,c...).
const OFICINA_SPOTS := [[Vector3(-1.6, 0, -1.25), 30.0, "point"], [Vector3(-0.45, 0, -1.95), -30.0, "cross"],
	[Vector3(1.9, 0, 0.3), -20.0, "lean"], [Vector3(2.3, 0, -0.5), 35.0, "talk"], [Vector3(-3.0, 0, 0.4), 25.0, "cross"]]


func _init() -> void:
	stretch = true
	stretch_shrink = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X   # 2026-12-07: native-res edges (was off)
	viewport.audio_listener_enable_3d = false
	viewport.own_world_3d = true
	add_child(viewport)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://render/grade.gdshader")
	gm.set_shader_parameter("look", GameRoot.LOOK)
	material = gm


func _ready() -> void:
	_match_picture()
	get_viewport().size_changed.connect(_match_picture)
	Game.display_changed.connect(_match_picture)


## Same picture as gameplay: native pixels (see GameRoot.native_fit) at the Escala 3D setting,
## undoing any shrink above us so cutscenes and the hub backdrop are as sharp as the bibles ask.
func _match_picture() -> void:
	GameRoot.native_fit(self)
	var rs := GameRoot.render_scale()
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if rs >= 0.999 else Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = rs
	(material as ShaderMaterial).set_shader_parameter("dither", 1 if Game.settings.get("dither_on", false) else 0)
	var want := 1
	var above := 1
	var n := get_parent()
	while n:
		if n is SubViewportContainer and (n as SubViewportContainer).stretch:
			above *= (n as SubViewportContainer).stretch_shrink
		n = n.get_parent()
	stretch_shrink = maxi(1, roundi(float(want) / float(above)))
	process_mode = Node.PROCESS_MODE_ALWAYS


## Set up a shot. Rebuilds the district only when district/time/weather/landmark change.
func setup(kv: Dictionary) -> void:
	params = kv
	var did := str(kv.get("district", "aterro"))
	var tod := str(kv.get("tod", "dusk"))
	tod = TOD_ALIAS.get(tod, tod)
	var wx := str(kv.get("weather", "clear"))
	var key := "%s|%s|%s|%s" % [did, tod, wx, kv.get("landmark", "")]
	if key != _built_key:
		_use(key, did, tod, wx, str(kv.get("landmark", "")))
		_built_key = key
	if rig and is_instance_valid(rig):
		rig.stop_audio()
		rig.queue_free()
	rig = null
	frozen = false
	if kv.has("chase") and district:
		_place_chase(kv, tod)
		_key_light(tod)
		return
	_place(kv)
	_camera(kv)
	_key_light(tod)


## Night and dusk: the cast stands under a street lamp. A warm sodium key from above and beside the
## camera, so a face reads in the shot (Cidade de Deus nights: amber light, deep shadow around it).
var _key: SpotLight3D


func _key_light(tod: String) -> void:
	if _key and is_instance_valid(_key):
		_key.queue_free()
	_key = null
	if _people.is_empty() or not tod in ["night", "dusk", "dawn"] or cam == null:
		return
	var c := _people_centre(Vector3.ZERO) + Vector3.UP * 1.4
	var side := cam.global_transform.basis.x
	var from := c + (cam.global_position - c).normalized() * 3.5 + side * 2.0 + Vector3.UP * 3.2
	_key = SpotLight3D.new()
	_key.light_color = Color(1.0, 0.74, 0.44)
	_key.light_energy = 3.0 if tod == "night" else 1.4
	_key.spot_range = 14.0
	_key.spot_angle = 28.0
	_key.spot_attenuation = 0.6
	_key.shadow_enabled = true
	root.add_child(_key)
	_key.look_at_from_position(from, c, Vector3.UP)


## Switch to a built stage, building it (and keeping it) the first time. A cut back to a
## district already seen is instant: no hitch on the music.
func _use(key: String, did: String, tod: String, wx: String, landmark: String) -> void:
	if root and is_instance_valid(root):
		if _cache.values().any(func(e): return e.root == root):
			viewport.remove_child(root)
		else:
			root.queue_free()
	if _cache.has(key):
		var e: Dictionary = _cache[key]
		root = e.root
		district = e.district
		env = e.env
		sun = e.sun
		cam = e.cam
		oficina = e.oficina
		set_root = e.set_root
		viewport.add_child(root)
		cam.current = true
		_cars.clear()
		_people.clear()
		return
	_build(did, tod, wx, landmark)
	_cache[key] = {"root": root, "district": district, "env": env, "sun": sun, "cam": cam, "oficina": oficina, "set_root": set_root}


## Build stages ahead (cine mode, behind the opening title): "aterro:night,lapa:night".
func prebuild(list: String) -> void:
	var keep := _built_key
	for item in list.split(",", false):
		var parts := item.split(":")
		var did := parts[0]
		var tod: String = TOD_ALIAS.get(parts[1] if parts.size() > 1 else "night", parts[1] if parts.size() > 1 else "night")
		var wx := parts[2] if parts.size() > 2 else "clear"
		var key := "%s|%s|%s|%s" % [did, tod, wx, ""]
		if not _cache.has(key):
			_use(key, did, tod, wx, "")
			_built_key = key
		var cp := parts[3] if parts.size() > 3 else ""
		if cp != "" and district:
			# "aterro:night:clear:hero_coupe" also builds that car's cockpit ahead.
			var model: String = Game.CARS[cp].model if Game.CARS.has(cp) else cp
			var colour: Color = Game.CARS[cp].colour if Game.CARS.has(cp) else Color(0.86, 0.40, 0.07)
			_cockpit_car(model, colour, district.frame_at(50.0, 3.6, 0.0))
			_park_cockpits()
	if root and keep == "":
		pass


func _exit_tree() -> void:
	for e in _cache.values():
		if is_instance_valid(e.root) and e.root.get_parent() == null:
			e.root.free()


func _build(did: String, tod: String, wx: String, landmark: String) -> void:
	root = Node3D.new()
	root.name = "Stage"
	viewport.add_child(root)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = Atmosphere.sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	root.add_child(sun)
	Atmosphere.apply(env, sun, tod, wx)
	oficina = did == "oficina"
	if oficina:
		# Seu Dito's shed in Madureira: the built set, light through the open front.
		set_root = Node3D.new()
		set_root.name = "Oficina"
		root.add_child(set_root)
		OficinaSet.build(set_root)
		sun.rotation_degrees = Vector3(-14 if tod != "noon" else -40, 120, 0)
		env.ambient_light_energy = 0.3
		district = null
		cam = Camera3D.new()
		cam.fov = 55.0
		cam.far = 300.0
		root.add_child(cam)
		cam.current = true
		_cars.clear()
		_people.clear()
		return
	district = District.new()
	district.district_id = did if District.DISPLAY_NAMES.has(did) else "aterro"
	root.add_child(district)
	district.set_night(tod == "night" or wx == "storm")
	if landmark != "":
		var lm := Landmarks.new()
		lm.district = district
		lm.id = landmark
		lm.night = tod == "night"
		root.add_child(lm)
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 3000.0
	root.add_child(cam)
	cam.current = true
	_cars.clear()
	_people.clear()


func _place(kv: Dictionary) -> void:
	for c in _cars:
		c.queue_free()
	for p in _people:
		p.queue_free()
	_cars.clear()
	_people.clear()
	_cockpit = null
	_park_cockpits()
	if oficina:
		_place_oficina(kv)
		return
	var s := float(kv.get("at", 400.0))
	s = clampf(s, 10.0, district.length - 10.0)
	var burn: PackedStringArray = str(kv.get("burn", "")).split(",", false)
	var ids: PackedStringArray = str(kv.get("cars", "")).split(",", false)
	var side_line := str(kv.get("cam", "")) == "side" and ids.size() > 1
	for i in ids.size():
		var id: String = ids[i]
		var model := "coupe"
		var colour := Color(0.86, 0.40, 0.07)
		if Game.CARS.has(id):
			model = Game.CARS[id].model
			colour = Game.CARS[id].colour
		else:
			model = id
			colour = KIND_COLOURS.get(id, Color(0.5, 0.5, 0.5))
		var ds := s + 9.0 * i
		var lat := -1.75 if i % 2 == 0 else 1.75
		if side_line:
			# Side-on shots line the cars up nose to tail in one lane, so the frame holds them all.
			ds = s + 6.4 * i
			lat = -1.75
		var f := district.frame_at(ds, lat, 0.0)
		var car: Node3D
		if i == 0 and str(kv.get("cam", "")) == "cockpit":
			car = _cockpit_car(model, colour, f)
		else:
			car = CarArt.display(model, colour)
			root.add_child(car)
			car.global_transform = f
		if id in burn:
			CarArt.burn(car.get_node("Model"))
			var fire := Effects.engine_fire()
			fire.position = Vector3(0, 1.0, -1.2)
			car.add_child(fire)
			fire.emitting = true
			var smoke := Effects.smoke_column()
			smoke.position = Vector3(0, 1.4, 0)
			car.add_child(smoke)
			smoke.emitting = true
		_cars.append(car)
	if side_line:
		s += 3.2 * (ids.size() - 1)          # frame (and stand the cast) between the cars
	_focus = district.point_at(s, -1.75) + Vector3.UP * 1.0
	# The cast: placeholders until art/characters/<id>.tscn exists (the character art thread's slot).
	var who: PackedStringArray = str(kv.get("people", "")).split(",", false)
	for i in who.size():
		var p := _person(who[i])
		root.add_child(p)
		# By the hero car on the kerb side (on the pavement when there is no car), a step apart.
		var lat := (-4.1 - 0.45 * (i % 2)) if not ids.is_empty() else -(District.ROAD_HALF + 1.2 + 0.5 * (i % 2))
		if not ids.is_empty() and str(kv.get("cam", "wide")) in ["side", "low", "front"]:
			lat = 0.7 + 0.45 * (i % 2)          # those cameras sit on the road side of the car
		var f := district.frame_at(s - 1.2 + 1.3 * i, lat, 0.0)
		p.global_transform = f
		p.set_meta("cast_id", who[i])
		_people.append(p)
		_IDLE.attach.call_deferred(p)


## A moving chase (ui/cine_rig.gd) and the cast standing where it passes.
func _place_chase(kv: Dictionary, tod: String) -> void:
	for c in _cars:
		if is_instance_valid(c):
			c.queue_free()
	for p in _people:
		if is_instance_valid(p):
			p.queue_free()
	_cars.clear()
	_people.clear()
	_cockpit = null
	_park_cockpits()
	rig = _RIG.new()
	rig.name = "CineRig"
	root.add_child(rig)
	rig.setup(self, district, cam, kv, float(kv.get("dur", 8.0)), tod in ["night", "dusk"])
	var spot: Dictionary = rig.cast_spot()
	var s: float = spot.s
	var who: PackedStringArray = str(kv.get("people", "")).split(",", false)
	for i in who.size():
		var p := _person(who[i])
		root.add_child(p)
		p.global_transform = district.frame_at(s - 0.9 + 1.4 * i, float(spot.lat) + signf(float(spot.lat)) * 0.5 * (i % 2), 0.0)
		p.set_meta("cast_id", who[i])
		_people.append(p)
		_IDLE.attach.call_deferred(p)
	var parked: PackedStringArray = str(kv.get("park", "")).split(",", false)
	for i in parked.size():
		var id: String = parked[i]
		var model: String = Game.CARS[id].model if Game.CARS.has(id) else id
		var colour: Color = Game.CARS[id].colour if Game.CARS.has(id) else KIND_COLOURS.get(id, Color(0.5, 0.5, 0.5))
		var car := CarArt.display(model, colour)
		root.add_child(car)
		car.global_transform = district.frame_at(s + (5.5 if i == 0 else -6.5 - 5.5 * (i - 1)), float(spot.get("park_lat", -(District.ROAD_HALF - 1.3))), 0.0)
		_cars.append(car)
	_focus = district.point_at(s, float(spot.lat)) + Vector3.UP * 1.3
	_face_people(district.point_at(s, 0.0) + Vector3.UP * 1.5)


## A frozen real vehicle with the gameplay cockpit, so a first-person cut looks like the game.
func _cockpit_car(model: String, colour: Color, f: Transform3D) -> Node3D:
	# Kept per stage once built (a car with its whole cabin is the slowest thing a cut can ask for):
	# a cine cut to the cockpit then lands on the bar instead of after a load.
	var mkey := "cockpit_%s_%s" % [model, colour.to_html()]
	if root.has_meta(mkey) and is_instance_valid(root.get_meta(mkey)):
		var c: BBVehicle = root.get_meta(mkey)
		c.visible = true
		c.global_transform = Transform3D(f.basis, f.origin + Vector3.UP * c.tuning.com_height)
		_cockpit = c
		return c
	var v := BBVehicle.new()
	v.name = "StageCockpitCar"
	v.tuning = Game.build_tuning()
	v.body_color = colour
	v.model_kind = model
	v.team = 0
	root.add_child(v)
	v.teleport(Transform3D(f.basis, f.origin + Vector3.UP * v.tuning.com_height))
	v.freeze = true
	v.set_physics_process(false)
	var interior := CockpitInterior.new()
	interior.vehicle = v
	v.add_child(interior)
	for n in v.find_children("Greenhouse*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = 8 if String(n.name).begins_with("GreenhouseMirror") else 2
	_cockpit = v
	root.set_meta(mkey, v)
	return v


## Hide a kept cockpit car (a cut away from it): it stays built for the next cockpit cut.
func _park_cockpits() -> void:
	if root == null:
		return
	for k in root.get_meta_list():
		if str(k).begins_with("cockpit_"):
			var c = root.get_meta(k)
			if is_instance_valid(c):
				(c as Node3D).visible = false
				(c as Node3D).global_position = Vector3(0, -500, 0)


func _person(id: String) -> Node3D:
	var path := "res://art/characters/%s.tscn" % id
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var e: Dictionary = Story.cast.get(id, {})
	var col := Color.from_string(str(e.get("colour", "#c8b090")), Color(0.8, 0.7, 0.55))
	var n := Node3D.new()
	n.name = id
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.26 * float(e.get("build", 1.0))
	cm.height = 1.45
	body.mesh = cm
	body.position.y = 0.72
	body.material_override = mat
	n.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	head.mesh = sm
	head.position.y = 1.6
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.55, 0.38, 0.26)
	head.material_override = hm
	n.add_child(head)
	var tag := Label3D.new()
	tag.text = str(e.get("name", id))
	tag.font_size = 40
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.0
	tag.modulate = Color(1, 0.85, 0.5)
	tag.no_depth_test = true
	n.add_child(tag)
	return n


func _place_oficina(kv: Dictionary) -> void:
	var ids: PackedStringArray = str(kv.get("cars", "")).split(",", false)
	if not ids.is_empty():
		var id: String = ids[0]
		var model: String = Game.CARS[id].model if Game.CARS.has(id) else id
		var colour: Color = Game.CARS[id].colour if Game.CARS.has(id) else Color(0.86, 0.40, 0.07)
		var car := CarArt.display(model, colour)
		set_root.add_child(car)
		car.position = Vector3(0.4, 0, 1.0)
		car.rotation_degrees.y = 28.0
		CarArt.set_wear(car.get_node("Model"), float(kv.get("wear", 0.45)))
		_cars.append(car)
	var who: PackedStringArray = str(kv.get("people", "")).split(",", false)
	for i in mini(who.size(), OFICINA_SPOTS.size()):
		var spot: Array = OFICINA_SPOTS[i]
		var spec := PeopleCast.by_id(who[i])
		var p: Node3D = PeopleKit.build(spec, "D", str(spot[2])) if not spec.is_empty() else _person(who[i])
		set_root.add_child(p)
		p.position = spot[0]
		p.rotation_degrees.y = spot[1]
		p.set_meta("cast_id", who[i])
		_people.append(p)
		_IDLE.attach.call_deferred(p)
	_focus = Vector3(-0.6, 1.3, -1.0)


## Whoever has the line moves like they are talking; everyone else idles (cutscene_player calls it).
func set_speaker(cast_id: String) -> void:
	for p in _people:
		if not is_instance_valid(p):
			continue
		var m := _IDLE.attach(p)
		if m:
			m.talking = cast_id != "" and str(p.get_meta("cast_id", "")) == cast_id


func _people_centre(fallback: Vector3) -> Vector3:
	if _people.is_empty():
		return fallback
	var c := Vector3.ZERO
	for p in _people:
		c += p.global_position
	return c / _people.size()


## Everyone turns toward the camera, then a little toward each other, so a shot never shows backs.
func _face_people(eye: Vector3) -> void:
	for i in _people.size():
		var p := _people[i]
		var d := eye - p.global_position
		d.y = 0.0
		if d.length() < 0.1:
			continue
		p.global_basis = Basis.looking_at(d.normalized(), Vector3.UP)   # figures face -Z
		p.rotate_y(0.45 if i % 2 == 0 else -0.45)


func _camera_oficina(kv: Dictionary) -> void:
	var pos := Vector3(-0.6, 1.65, -5.6)
	var look := Vector3(0.2, 1.0, 0.6)
	match str(kv.get("cam", "wide")):
		"close":
			pos = Vector3(-1.3, 1.5, -4.9)
			look = Vector3(-0.95, 1.35, -1.4)
		"low":
			pos = Vector3(1.8, 0.5, -4.2)
			look = Vector3(0.0, 1.4, 0.0)
		"side":
			pos = Vector3(-4.6, 1.6, -1.8)
			look = Vector3(0.4, 1.1, 0.4)
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_move = str(kv.get("move", "push"))
	var to := pos + (look - pos).normalized() * (0.8 if _move == "push" else (-0.8 if _move == "pull" else 0.0))
	_cam_to = Transform3D(Basis(), to).looking_at(look, Vector3.UP)
	cam.fov = float(kv.get("fov", 46.0 if str(kv.get("cam", "wide")) == "close" else 56.0))
	cam.global_transform = _cam_from
	_t = 0.0


func _camera(kv: Dictionary) -> void:
	if oficina:
		_camera_oficina(kv)
		return
	var s := clampf(float(kv.get("at", 400.0)), 10.0, district.length - 10.0)
	var f := district.frame_at(s, -1.75, 0.0)
	var fwd := -f.basis.z
	var right := f.basis.x
	var up := Vector3.UP
	var o := f.origin
	var look := _focus
	var pos := o
	match str(kv.get("cam", "wide")):
		"low":
			pos = o + fwd * 6.5 + right * 2.6 + up * 0.45
		"side":
			pos = o + right * 7.0 + up * 1.2 + fwd * 0.5
		"front":
			pos = o + fwd * 9.0 + up * 1.3
		"sky":
			pos = o - fwd * 10.0 + up * 45.0
		"skyline":
			pos = o - fwd * 14.0 + up * 2.2 + right * 1.5
			look = o + fwd * 300.0 + up * 25.0
		"cockpit":
			if _cockpit:
				var vt := _cockpit.global_transform
				pos = vt * Vector3(-0.38, 0.74, 0.15)
				look = vt * Vector3(-0.38, 0.6, -40.0)
			else:
				pos = o + up * 1.12 + right * -0.35 + fwd * -0.2
				look = o + fwd * 40.0 + up * 1.0
		"close":
			# On the people: a two-shot from just ahead of them, a little toward the road.
			var c := _people_centre(o + right * -4.2)
			look = c + up * 1.45
			pos = look + fwd * 3.6 + right * 1.6 + up * 0.05
		_:
			pos = o - fwd * 13.0 + up * 5.5 + right * 4.0
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_move = str(kv.get("move", "push"))
	var to := pos
	match _move:
		"push":
			to = pos + (look - pos).normalized() * 3.0
		"pull":
			to = pos - (look - pos).normalized() * 3.0
		"pan":
			to = pos + right * 4.0
		"rise":
			to = pos + up * 6.0
		"orbit":
			var rel := pos - look
			to = look + rel.rotated(Vector3.UP, 0.6)
	_cam_to = Transform3D(Basis(), to).looking_at(look, Vector3.UP)
	cam.fov = float(kv.get("fov", 70.0 if str(kv.get("cam", "")) == "cockpit" else 55.0))
	# The player's own cabin shell (layer 2) is hidden in the cockpit, like CarCameras does.
	cam.cull_mask = (0xFFFFF & ~(2 | 8)) if _cockpit and str(kv.get("cam", "")) == "cockpit" else (0xFFFFF & ~(4 | 8))
	_face_people(_cam_from.origin)
	cam.global_transform = _cam_from
	_t = 0.0


func _process(delta: float) -> void:
	if rig and is_instance_valid(rig):
		rig.frozen = frozen
		rig.step(delta)
		return
	if cam == null or frozen:
		return
	_t = minf(_t + delta / float(params.get("time", 9.0)), 1.0)
	var k := _t * _t * (3.0 - 2.0 * _t)
	cam.global_transform = _cam_from.interpolate_with(_cam_to, k)
