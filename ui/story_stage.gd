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
## cam: wide, low, side, front, sky, skyline, cockpit, close, single, insert, orelhao, orelhao_wide
## spot: orelhao (the first of people= is at a street orelhão on the pavement, on the phone),
##   orelhao_dial (the same, dialling); cam=orelhao frames them under the hood (50 mm),
##   cam=orelhao_wide the booth on its street (35 mm), on=orelhao an insert on the dial
## move: none, push, pull, pan, orbit, rise, zoom, zoomout (a 70s zoom on the lens, Bacurau row)
## lens: focal length in mm, full-frame equivalent (18, 24, 35, 50, 85, 135, 300); fov= still wins
## zoom: the lens a zoom move ends on (default lens x2.4)
## cover: auto (default) cuts from the master to the speaker's single when the speaker changes; off
## who: the single's subject (cam=single)        on: an insert's subject (cam=insert): car, bonnet,
##   gun, plate, keys, crates, phone, banca, mask; car= picks the car (0 = first)
## block: 1 turns the second car across the lane in front of the first (a roadblock)
## A car id can carry a colour: cars=hero_coupe,sedan:#121214
## cars: Game.CARS ids or enemy kinds (sedan, pickup, van, blindado, patrol), comma list; first is the hero
## burn: car ids shown burnt out                          people: cast ids standing by the first car
##
## Split-screen kit (opening montage 2026-12-22, ui/panel_board.gd; works in a full shot too):
## cam=portrait a chest-up of one person (who=, default the first): dist= metres, deg= degrees round
##   from the face, eye= lens height, look= height looked at, lens= mm
## cam=walk     the first of people= walks down the pavement (walk= m/s, lat= metres from the crown,
##   steps on the beat) and the lens dollies ahead of him, easing round to his side
## cam=insert on=tape  a hand pushes a cassette into the car's tape deck
## acts: what people do and when, "who:clip@seconds,..." (clips of art/people/idle_motion.gd, and
##   turn+50 / turn-50 to turn that many degrees); poses: held poses for people= in the oficina
## lamps: seconds until the parked cars' headlamps come on (0 = on from the start)
## tail: a car that crawls after the walker (tail_in= seconds, tail_gap= metres)
## faixa: cloth banners over the pavement on the walk, "text@metres;text@metres" (/ breaks a line)
## muro: the same text painted on the walls he passes
## Cast members are placeholders (coloured figures with a name) until art/characters/<id>.tscn exists.

const _IDLE := preload("res://art/people/idle_motion.gd")
const _RIG := preload("res://ui/cine_rig.gd")
const _GOV := preload("res://render/res_governor.gd")      ## Resolução dinâmica (60 fps target)
const _STREET := preload("res://art/street_props_art.gd")   ## orelhão set + bancas (2026-12-08)
const _BG := preload("res://core/bg_build.gd")
const _OPALA := preload("res://art/opala_art.gd")          ## hero Opala (2026-12-18)
const LAMP_ON := 0.12              ## s a lamp takes to warm up
const TOD_ALIAS := {"dawn": "dusk", "sunrise": "dusk", "day": "noon", "": "dusk"}
const KIND_COLOURS := {"sedan": Color(0.62, 0.10, 0.08), "pickup": Color(0.10, 0.10, 0.10), "van": Color(0.30, 0.36, 0.26),
	"blindado": Color(0.22, 0.24, 0.20), "patrol": Color(0.06, 0.06, 0.07), "wagon": Color(0.30, 0.42, 0.26)}

## Panels (ui/panel_board.gd): a guest films a place another stage built (host), with its own lens and
## its own cast and cars; a mate's cast and cars are filmed by this one too (same moment, other lens).
var board := false                ## an off-screen stage: the board sizes, updates and shows its viewport
var host: StoryStage = null
var mate: StoryStage = null
var beat := -1.0                  ## the music's clock in beats, for what moves on it (-1 = no clock)
var clock := 0.0                  ## seconds this shot has been on screen
var _walk_s := 0.0
var _held_tweens: Array = []
var _acts: Array = []             ## [seconds, person, clip]
var _lamp_nodes: Array = []       ## [seconds, light, energy]
var _pulse: Array = []            ## [node, kind]: speaker cones and bulbs on the beat
var _tail_car: Node3D = null
var visible_in_board := false     ## the board has this shot on screen (or a mate of it)

var viewport: SubViewport
var governor: Node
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
var _fov_from := 55.0
var _fov_to := 55.0
var _cover := false               ## auto coverage: master, then the speaker's single
var _line_n := 0
var _single_of: Node3D = null
var _master := {}                 ## the master setup, to cut back to (with its cull mask)
## Cull masks: outside shots hide the cockpit cabin (layer 4), the cockpit shot hides the car's
## own greenhouse shell (2); both hide the door-mirror heads (8). Every cut sets one of them.
const EXTERIOR_MASK := 0xFFFFF & ~(4 | 8)
const COCKPIT_MASK := 0xFFFFF & ~(2 | 8)
var _tod := "dusk"
var _props: Array[Node3D] = []
var frozen := false
var oficina := false              ## district=oficina: the built shed instead of a street
var rig: Node3D = null            ## ui/cine_rig.gd when the shot has chase=: moving cars, rigged camera
var _cache := {}                  ## built stages by key, so a cut between districts never rebuilds
var set_root: Node3D
var _orelhao: Dictionary = {}     ## the street orelhão set (art/street_props_art.gd orelhao_set) when spot=orelhao
## Where the cast stands in the shed, in order, with a pose each (people=a,b,c...).
## Default lens per camera (mm, full-frame equivalent). The 2026-12-08 review found one 23 mm lens
## on everything; the film guide's references cut between a wide master and long singles.
const LENS := {"wide": 24.0, "low": 24.0, "side": 35.0, "front": 35.0, "sky": 35.0, "skyline": 85.0,
	"cockpit": 18.0, "close": 50.0, "single": 85.0, "insert": 50.0, "phone": 35.0, "behind": 35.0,
	"orelhao": 50.0, "orelhao_wide": 35.0, "portrait": 50.0, "walk": 35.0}
const PHONE_AT := Vector3(-6.28, 0.0, 0.6)   ## the oficina's wall phone, on the left wall
const PARK_LAT := -5.9             ## kerb lane, where a stage parks its cars
const MAX_CAST := 4                ## Character Art Bible: at most 4 people in frame
const _VANITY_ART := preload("res://art/vanity_art.gd")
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


## Vertical field of view for a focal length on a 36x24 mm frame (Camera3D keeps the height).
static func lens_fov(mm: float) -> float:
	return rad_to_deg(2.0 * atan(12.0 / maxf(mm, 6.0)))


func _lens(kv: Dictionary, cam_name: String) -> float:
	if kv.has("fov"):
		return float(kv.fov)
	return lens_fov(float(kv.get("lens", LENS.get(cam_name, 24.0))))


func _ready() -> void:
	_match_picture()
	get_viewport().size_changed.connect(_match_picture)
	Game.display_changed.connect(_match_picture)


## Same picture as gameplay: native pixels (see GameRoot.native_fit) at the Escala 3D setting,
## undoing any shrink above us so cutscenes and the hub backdrop are as sharp as the bibles ask.
func _match_picture() -> void:
	if board:
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		(material as ShaderMaterial).set_shader_parameter("dither", 1 if Game.settings.get("dither_on", false) else 0)
		process_mode = Node.PROCESS_MODE_ALWAYS
		return
	GameRoot.native_fit(self)
	var rs := GameRoot.render_scale()
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	if governor == null:
		governor = _GOV.attach(viewport)
	governor.scale = rs if not _GOV.enabled() else minf(governor.scale, rs)
	governor._apply()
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
	_tod = tod
	_line_n = 0
	_single_of = null
	_master = {}
	var wx := str(kv.get("weather", "clear"))
	var key := "%s|%s|%s|%s" % [did, tod, wx, kv.get("landmark", "")]
	if key != _built_key:
		_use(key, did, tod, wx, str(kv.get("landmark", "")))
		_built_key = key
		if not board:
			_set_beds(did, tod, wx)
	if rig and is_instance_valid(rig):
		rig.stop_audio()
		rig.queue_free()
	rig = null
	frozen = false
	clock = 0.0
	_walk_s = 0.0
	_acts.clear()
	_lamp_nodes.clear()
	_pulse.clear()
	_tail_car = null
	if mate:
		_borrow(kv, tod)
		return
	if kv.has("chase") and district:
		_place_chase(kv, tod)
		_key_light(tod)
		return
	_place(kv)
	_camera(kv)
	_key_light(tod, _single_of if str(kv.get("cam", "")) != "portrait" else _cast_node(str(kv.get("who", ""))))
	_stage_business(kv)


## Another panel's cast and cars, through this one's lens. The mate owns them: nothing is freed here.
func _borrow(kv: Dictionary, tod: String) -> void:
	_cars = mate._cars.duplicate()
	_people = mate._people.duplicate()
	_focus = mate._focus
	_cockpit = mate._cockpit
	if mate.rig and is_instance_valid(mate.rig) and (kv.has("rig") or not kv.has("cam") or str(kv.cam) in _RIG.RIGS):
		rig = _RIG.new()
		rig.name = "CineLens"
		root.add_child(rig)
		rig.setup(self, district, cam, kv, float(kv.get("dur", 8.0)), tod in ["night", "dusk"], mate.rig)
		return
	_camera(kv)
	_acts_of(kv)
	if str(kv.get("key", "")) == "1":
		_key_light(tod, _cast_node(str(kv.get("who", ""))))


## Night and dusk: the cast stands under a street lamp. A warm sodium key from above and beside the
## camera, so a face reads in the shot (Cidade de Deus nights: amber light, deep shadow around it).
var _key: SpotLight3D


func _key_light(tod: String, subject: Node3D = null) -> void:
	if _key and is_instance_valid(_key):
		_key.queue_free()
	_key = null
	if _people.is_empty() or cam == null:
		return
	# Character Art Bible: a hard warm key and one practical; never flat, even light on a face.
	# Night and dusk get it on every setup; noon only on a single (the sun is the key otherwise).
	var night := tod in ["night", "dusk", "dawn"]
	if not night and subject == null:
		return
	var c := (subject.global_position if subject else _people_centre(Vector3.ZERO)) + Vector3.UP * 1.45
	var to_cam := cam.global_position - c
	to_cam.y = 0.0
	to_cam = to_cam.normalized() if to_cam.length() > 0.1 else Vector3.FORWARD
	# 55 degrees off the lens axis and 40 up: one side of the face lit, the other falls off.
	var kd := to_cam.rotated(Vector3.UP, deg_to_rad(55.0))
	var from := c + kd * 3.0 + Vector3.UP * 2.4
	_key = SpotLight3D.new()
	_key.light_color = Color(1.0, 0.72, 0.42)
	_key.light_energy = (3.4 if tod == "night" else 1.6) if night else 1.1
	_key.spot_range = 9.0
	_key.spot_angle = 18.0 if subject else 28.0
	_key.spot_attenuation = 0.5
	_key.shadow_enabled = true
	_key.light_size = 0.0
	root.add_child(_key)
	_key.look_at_from_position(from, c, Vector3.UP)


## Switch to a built stage, building it (and keeping it) the first time. A cut back to a
## district already seen is instant: no hitch on the music. Built stages all stay in the tree:
## the one not on screen is hidden with its processing and physics off. Taking a district out of
## the tree and back in re-entered ~3,000 nodes and bodies on the cut (0.4 s cloud CPU, 1-1.6 s
## on Daniel's opening, 2026-12-09). Each stage's camera carries its own Environment.
func _use(key: String, did: String, tod: String, wx: String, landmark: String) -> void:
	if host:
		# A guest: its own lens in its own viewport, its cast and cars under the host's place.
		root = Node3D.new()
		root.name = "Guest"
		host.root.add_child(root)
		set_root = root
		district = host.district
		env = host.env
		sun = host.sun
		oficina = host.oficina
		cam = Camera3D.new()
		cam.fov = 55.0
		cam.far = host.cam.far
		cam.environment = env
		viewport.add_child(cam)
		cam.current = true
		return
	if root and is_instance_valid(root):
		if _cache.values().any(func(e): return e.root == root):
			_park(root)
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
		_unpark(root)
		cam.current = true
		_cars.clear()
		_people.clear()
		return
	_build(did, tod, wx, landmark)
	cam.environment = env
	_cache[key] = {"root": root, "district": district, "env": env, "sun": sun, "cam": cam, "oficina": oficina, "set_root": set_root}


static func _park(r: Node3D) -> void:
	r.visible = false
	r.process_mode = Node.PROCESS_MODE_DISABLED     # no scripts, and its bodies leave the physics space


static func _unpark(r: Node3D) -> void:
	r.process_mode = Node.PROCESS_MODE_INHERIT
	r.visible = true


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
	warm_draw()


## Cine mode, behind the title: loads every cast member and builds every parked car the coming
## shots name, so a cut to a shot with people or a paredão truck doesn't load them on the bar
## (0.2-0.5 s cloud CPU per such cut in the opening, 2026-12-09). Car templates stay cached in
## CarArt; character scenes stay referenced here for the stage's life.
var _warm_refs: Array = []
func prewarm_shots(steps: Array) -> void:
	var seen := {}
	for st in steps:
		if not (st is Dictionary) or not str(st.get("op", "")) in ["shot", "panel"]:
			continue
		var kv: Dictionary = st.get("kv", {})
		for id in str(kv.get("people", "")).split(",", false):
			var path := "res://art/characters/%s.tscn" % id
			if not seen.has(path) and ResourceLoader.exists(path):
				seen[path] = true
				_warm_refs.append(load(path))
		# The chase pack too (CineRig picks the same paint): with districts building on a worker
		# during the opening, the main thread should only copy car templates, never paint them.
		for id in str(kv.get("chase", "")).split(",", false):
			var cm: String = Game.CARS[id].model if Game.CARS.has(id) else id
			var cc: Color = Game.CARS[id].colour if Game.CARS.has(id) else (Color(0.06, 0.06, 0.07) if id.begins_with("police") else Color(0.5, 0.5, 0.5))
			var ck := "%s|%s" % [cm, cc.to_html()]
			if not seen.has(ck):
				seen[ck] = true
				CarArt.display(cm, cc).free()
		for entry in (str(kv.get("park", "")) + "," + str(kv.get("cars", "")) + "," + str(kv.get("tail", ""))).split(",", false):
			var id: String = entry.get_slice(":", 0)
			var model: String = Game.CARS[id].model if Game.CARS.has(id) else id
			var colour: Color = Game.CARS[id].colour if Game.CARS.has(id) else KIND_COLOURS.get(id, Color(0.5, 0.5, 0.5))
			if ":" in entry:
				colour = Color.from_string(entry.get_slice(":", 1), colour)
			var k := "%s|%s" % [model, colour.to_html()]
			if not seen.has(k):
				seen[k] = true
				CarArt.display(model, colour).free()


## Draws every cached stage once, off screen, right after a prebuild: the first frame of a stage
## (and of a parked cockpit car's cabin) compiles its pipelines and fills its shadow maps, which
## landed as a 1-1.6 s freeze on the cut that first showed it (opening, 2026-12-09). Done here,
## behind the title, the cuts are instant. RenderingServer.force_draw renders synchronously.
func warm_draw() -> void:
	if DisplayServer.get_name() == "headless" or _cache.is_empty():
		return
	var live := root
	var mode := viewport.render_target_update_mode
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if live and is_instance_valid(live):
		_park(live)
	for e in _cache.values():
		var r: Node3D = e.root
		var c: Camera3D = e.cam
		if not is_instance_valid(r) or not is_instance_valid(c):
			continue
		_unpark(r)
		c.current = true
		var keep_xf := c.global_transform
		var keep_fov := c.fov
		var d: District = e.district
		var f := d.frame_at(200.0, 3.6, 0.0) if d else Transform3D(Basis(), Vector3.ZERO)
		# A wide look down the road from a little above it: most of the kit's materials in frame.
		c.fov = 80.0
		c.global_transform = Transform3D(f.basis, f.origin + Vector3.UP * 6.0)
		RenderingServer.force_draw(false)
		# The parked cockpit cars: once from the driver's seat, cabin and dash in view.
		for k in r.get_meta_list():
			if not str(k).begins_with("cockpit_"):
				continue
			var car = r.get_meta(k)
			if not is_instance_valid(car):
				continue
			var cn := car as Node3D
			var was := cn.global_transform
			cn.visible = true
			cn.global_transform = Transform3D(f.basis, f.origin + Vector3.UP * 0.6)
			c.global_transform = Transform3D(f.basis, f.origin + f.basis * Vector3(-0.35, 1.15, 0.2))
			RenderingServer.force_draw(false)
			c.global_transform = Transform3D(f.basis, f.origin + f.basis * Vector3(0.0, 2.0, 7.0))
			RenderingServer.force_draw(false)
			cn.global_transform = was
			cn.visible = false
		c.global_transform = keep_xf
		c.fov = keep_fov
		_park(r)
	if live and is_instance_valid(live):
		_unpark(live)
		cam.current = true
	viewport.render_target_update_mode = mode


func _exit_tree() -> void:
	if host and root and is_instance_valid(root):
		root.queue_free()
	for e in _cache.values():
		if is_instance_valid(e.root) and e.root.get_parent() == null:
			e.root.free()


func _build(did: String, tod: String, wx: String, landmark: String) -> void:
	root = Node3D.new()
	root.name = "Stage"
	viewport.add_child(root)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = Atmosphere.sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	root.add_child(sun)
	Atmosphere.apply(env, sun, tod, wx)
	# Cine rigs move the lens ~35 m/s: the fog's temporal history smeared the headlight beams
	# into a cream wash over the hero (2026-12-08 review). Stages take the fog frame by frame.
	env.volumetric_fog_temporal_reprojection_enabled = false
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
	var did2: String = did if District.DISPLAY_NAMES.has(did) else "aterro"
	var pre: District = _BG.take("stage:" + did2)    # built on a worker during the opening (core/bg_build.gd)
	district = pre if pre else District.new()
	district.district_id = did if District.DISPLAY_NAMES.has(did) else "aterro"
	root.add_child(district)
	district.set_night(tod == "night" or wx == "storm")
	if tod == "night":
		_moon()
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


## Night in a cutscene (Daniel 2026-12-08, "both"): the sodium lamps stay, and a cool moon fills
## the dark between the pools, so the orange Ventania is the one hot colour (Story Bible).
func _moon() -> void:
	sun.light_color = Color(0.50, 0.62, 1.0)
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-38, 150, 0)
	env.fog_light_color = Color(0.09, 0.11, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.26, 0.42)
	env.ambient_light_energy = 0.55


func _place(kv: Dictionary) -> void:
	for c in _cars:
		c.queue_free()
	for p in _people:
		p.queue_free()
	_cars.clear()
	_people.clear()
	for pr in _props:
		if is_instance_valid(pr):
			pr.queue_free()
	_props.clear()
	_orelhao = {}
	_cockpit = null
	_park_cockpits()
	if oficina:
		_place_oficina(kv)
		return
	var s := _at(kv)
	var burn: PackedStringArray = str(kv.get("burn", "")).split(",", false)
	var ids: PackedStringArray = str(kv.get("cars", "")).split(",", false)
	var side_line := str(kv.get("cam", "")) == "side" and ids.size() > 1
	for i in ids.size():
		var id: String = ids[i]
		var tint := ""
		if ":" in id:
			tint = id.get_slice(":", 1)
			id = id.get_slice(":", 0)
		var model := "coupe"
		var colour := Color(0.86, 0.40, 0.07)
		if Game.CARS.has(id):
			model = Game.CARS[id].model
			colour = Game.CARS[id].colour
		else:
			model = id
			colour = KIND_COLOURS.get(id, Color(0.5, 0.5, 0.5))
		if tint != "":
			colour = Color.from_string(tint, colour)
		# Parked nose to tail in the kerb lane (2026-12-08 review: cars and cast stood in the
		# traffic lanes by the median); the cast stands on the pavement beside them.
		var ds := s + 6.6 * i
		var lat := PARK_LAT
		var f := district.frame_at(ds, lat, 0.0)
		if i == 1 and str(kv.get("block", "")) == "1":
			# A roadblock: the second car stops across the lane, nose toward the kerb.
			f = district.frame_at(s + 7.5, PARK_LAT + 1.2, 0.0)
			f.basis = f.basis.rotated(Vector3.UP, deg_to_rad(90.0))
		var car: Node3D
		if i == 0 and str(kv.get("cam", "")) == "cockpit":
			car = _cockpit_car(model, colour, f)
		elif id == "hero_coupe" and tint == "":
			car = _OPALA.display(_OPALA.chosen_paint())       # the hero is the Blender Opala (2026-12-18)
		else:
			car = CarArt.display(model, colour)
			root.add_child(car)
			car.global_transform = f
		if kv.has("wear") and i == 0 and car.has_node("Model"):
			CarArt.set_wear(car.get_node("Model"), float(kv.wear))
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
	_focus = district.point_at(s, PARK_LAT - 0.8) + Vector3.UP * 1.0
	if kv.has("focus") and int(kv.focus) < _cars.size():
		_focus = _cars[int(kv.focus)].global_position + Vector3.UP * 0.9
	# The cast: placeholders until art/characters/<id>.tscn exists (the character art thread's slot).
	var who := _cast_list(kv)
	var road_cam := not ids.is_empty() and str(kv.get("cam", "wide")) in ["side", "low", "front"]
	for i in who.size():
		var p := _person(who[i])
		root.add_child(p)
		# On the pavement by the kerb, a step apart. Cameras on the road side of the car get the
		# cast just ahead of its nose, so the car never hides them.
		var lat := -(District.ROAD_HALF + 0.7 + 0.45 * (i % 2))
		var ps := s - 1.2 + 1.3 * i
		if road_cam:
			ps = s + 3.4 + 1.15 * i
			lat = -(District.ROAD_HALF - 0.4 + 0.45 * (i % 2))
		var f := district.frame_at(ps, lat, 0.0)
		p.global_transform = f
		p.set_meta("cast_id", who[i])
		_people.append(p)
		_IDLE.attach.call_deferred(p)
	if str(kv.get("spot", "")).begins_with("orelhao"):
		_place_orelhao(kv, s)


## spot=orelhao: a street orelhão on the pavement a few metres on from the cars, and the first of
## the cast under its hood with the handset at the ear (the character thread's "phone" clip when it
## exists, a held receiver otherwise). spot=orelhao_dial: the same, a hand on the dial.
func _place_orelhao(kv: Dictionary, s: float) -> void:
	var o := _STREET.orelhao_set(0, false)
	var booth: Node3D = o.node
	root.add_child(booth)
	_props.append(booth)
	var f := district.frame_at(s + float(kv.get("booth", 5.0)), -(District.ROAD_HALF + 1.7), 0.0)
	var x := f.basis.x                     # from this pavement toward the road
	booth.global_transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), f.origin)
	_orelhao = o
	_focus = booth.global_transform * (o.look as Vector3)
	if _people.is_empty():
		return
	var p: Node3D = _people[0]
	# On a call the caller turns out of the hood to the street, back to the phone, the cord across
	# the shoulder (the film shot: the face framed by the orange shell). Dialling faces the phone.
	var dialling := str(kv.get("spot", "")) == "orelhao_dial"
	p.global_position = booth.global_transform * ((o.stand as Vector3) + (Vector3.ZERO if dialling else Vector3(-0.06, 0, 0)))
	var face := booth.global_basis * (Vector3(cos(deg_to_rad(25.0)), 0.0, sin(deg_to_rad(25.0))) if dialling
		else Vector3(-cos(deg_to_rad(30.0)), 0.0, sin(deg_to_rad(30.0))))
	p.global_basis = Basis.looking_at(face, Vector3.UP)
	p.set_meta("keep_facing", true)
	var clip := "dial" if dialling else "phone"
	var call_pose := func() -> void:
		if not is_instance_valid(p):
			return
		var m: Node = _IDLE.attach(p)
		if m and m.has_method("play"):
			m.call("play", clip)
			if m.has_method("tether"):
				# The cord from the phone to the receiver in the hand (idle_motion draws it).
				m.call("tether", booth.global_transform * (_STREET.PHONE_C + Vector3(-0.07, -0.14, 0.12)))
			if dialling:
				# The right hand goes to the dial face (idle_motion aims the arm at it).
				m.set("reach_at", booth.global_transform * (_STREET.PHONE_C + Vector3(-0.135, -0.03, -0.02)))
		elif clip == "phone":
			var hs := _STREET.handset_mesh()
			p.add_child(hs)
			hs.position = Vector3(-0.12, 1.58, -0.03)
			hs.rotation_degrees = Vector3(15.0, 0.0, -10.0)
			# The coiled cord from the phone to the receiver, slack across the shoulder.
			var a: Vector3 = p.to_local(booth.global_transform * (_STREET.PHONE_C + Vector3(-0.07, -0.14, 0.12)))
			var b := hs.position + Vector3(0.0, -0.12, 0.0)
			var cord := MeshInstance3D.new()
			var im := ImmediateMesh.new()
			im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for k in 13:
				var t := float(k) / 12.0
				im.surface_add_vertex(a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * 0.22)
			im.surface_end()
			cord.mesh = im
			cord.material_override = _prop_mat(Color(0.04, 0.04, 0.04))
			p.add_child(cord)
	call_pose.call_deferred()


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
		p.global_transform = _grounded(district.frame_at(s - 0.9 + 1.4 * i, float(spot.lat) + signf(float(spot.lat)) * 0.5 * (i % 2), 0.0))
		p.set_meta("cast_id", who[i])
		_people.append(p)
		_IDLE.attach.call_deferred(p)
	var parked: PackedStringArray = str(kv.get("park", "")).split(",", false)
	for i in parked.size():
		var id: String = parked[i].get_slice(":", 0)
		var model: String = Game.CARS[id].model if Game.CARS.has(id) else id
		var colour: Color = Game.CARS[id].colour if Game.CARS.has(id) else KIND_COLOURS.get(id, Color(0.5, 0.5, 0.5))
		if ":" in parked[i]:
			colour = Color.from_string(parked[i].get_slice(":", 1), colour)
		var car := CarArt.display(model, colour)
		root.add_child(car)
		var ps := s + (5.5 if i == 0 else -6.5 - 5.5 * (i - 1))
		if i == 0 and str(kv.get("prop", "")) == "paredao":
			ps = s + 17.0        # down the street, in the depth of the shot: a truck up close fills the lens
		# On the road, never in a kerb extension: the Lapa narrow's paving stands 18 cm proud, and
		# the paredão truck parked in it sat with its wheels sunk in the stones (playtest 2026-12-08).
		var pl := _road_lat(ps, float(spot.get("park_lat", -(District.ROAD_HALF - 1.3))), 4.0 if model in ["truck", "bus"] else 2.4)
		var pf := district.frame_at(ps, pl, 0.0)
		# Facing on down the street, so its tail and the speaker wall face the lens.
		car.global_transform = pf
		_cars.append(car)
		if i == 0 and str(kv.get("prop", "")) == "paredao":
			_paredao(car)
	for pr in _props:
		if is_instance_valid(pr):
			pr.queue_free()
	_props.clear()
	if str(kv.get("prop", "")) == "banca":
		# The bicho's point: a banca on the pavement behind the cast (the bankers' kiosk).
		var bf := district.frame_at(s - 3.5, float(spot.lat) + signf(float(spot.lat)) * 1.8, 0.0)
		district._banca(bf.origin, bf.basis, -signf(float(spot.lat)))
		_props.append(district.get_child(district.get_child_count() - 1))
	_focus = district.point_at(s, float(spot.lat)) + Vector3.UP * 1.3
	_face_people(district.point_at(s, 0.0) + Vector3.UP * 1.5)
	_acts_of(kv)


## A frozen real vehicle with the gameplay cockpit, so a first-person cut looks like the game.
func _cockpit_car(model: String, colour: Color, f: Transform3D) -> Node3D:
	# Kept per stage once built (a car with its whole cabin is the slowest thing a cut can ask for):
	# a cine cut to the cockpit then lands on the bar instead of after a load.
	var mkey := "cockpit_%s_%s" % [model, colour.to_html()]
	var keep := host.root if host else root
	if keep.has_meta(mkey) and is_instance_valid(keep.get_meta(mkey)):
		var c: BBVehicle = keep.get_meta(mkey)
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
	if model == Game.CARS.hero_coupe.model and colour == Game.CARS.hero_coupe.colour:
		_OPALA.mark(v, "hero_coupe")
	keep.add_child(v)
	v.teleport(Transform3D(f.basis, f.origin + Vector3.UP * v.tuning.com_height))
	v.freeze = true
	v.set_physics_process(false)
	var interior := CockpitInterior.new()
	interior.vehicle = v
	v.add_child(interior)
	LetreiroDash.attach(interior)
	for n in v.find_children("Greenhouse*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = 8 if String(n.name).begins_with("GreenhouseMirror") else 2
	# The underbody's bay and wheel-well boxes stood over the dash from the driver's seat on
	# some frames of a moving cine cut (2026-12-08 review): the cockpit cut never needs them.
	var under := v.get_node_or_null("Underbody") as MeshInstance3D
	if under:
		under.layers = 2
	_cockpit = v
	keep.set_meta(mkey, v)
	return v


## Hide a kept cockpit car (a cut away from it): it stays built for the next cockpit cut.
func _park_cockpits() -> void:
	if root == null:
		return
	if host:
		return              # the host keeps the cabin car; another panel may be sitting in it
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


## Stand a frame on whatever is under it (pavement, kerb extension, road).
func _grounded(xf: Transform3D) -> Transform3D:
	var space := district.get_world_3d().direct_space_state if district.is_inside_tree() else null
	if space == null:
		return xf
	var q := PhysicsRayQueryParameters3D.create(xf.origin + Vector3.UP * 2.0, xf.origin + Vector3.DOWN * 2.0)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit:
		xf.origin.y = float(hit.position.y)
	return xf


## The nearest lateral to `lat` (stepping toward the crown) where a parked car of this half
## length sits on flat road: the collision under its four corners is at road height.
func _road_lat(s: float, lat: float, half_len: float) -> float:
	var space := district.get_world_3d().direct_space_state if district.is_inside_tree() else null
	if space == null:
		return lat
	var step := -signf(lat) * 0.25
	for k in 16:
		var l := lat + step * k
		var flat := true
		for dz in [-half_len, half_len]:
			for dx in [-1.0, 1.0]:
				var at := district.point_at(s + dz, l + dx)
				var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0)
				q.collision_mask = 1
				var hit := space.intersect_ray(q)
				if hit and float(hit.position.y) > at.y + 0.05:
					flat = false
		if flat:
			return l
	return lat


func _place_oficina(kv: Dictionary) -> void:
	var ids: PackedStringArray = str(kv.get("cars", "")).split(",", false)
	if not ids.is_empty():
		var id: String = ids[0]
		var model: String = Game.CARS[id].model if Game.CARS.has(id) else id
		var colour: Color = Game.CARS[id].colour if Game.CARS.has(id) else Color(0.86, 0.40, 0.07)
		var whole := id == "hero_coupe" and not kv.has("wear")     # the shot-up wreck is still the old body
		var car := _OPALA.display(_OPALA.chosen_paint()) if whole else CarArt.display(model, colour)
		set_root.add_child(car)
		car.position = Vector3(0.4, 0, 1.0)
		car.rotation_degrees.y = 28.0
		if not whole:
			CarArt.set_wear(car.get_node("Model"), float(kv.get("wear", 0.45)))
		_cars.append(car)
	var who := _cast_list(kv)
	var poses := str(kv.get("poses", "")).split(",", false)
	for i in mini(who.size(), OFICINA_SPOTS.size()):
		var spot: Array = OFICINA_SPOTS[i]
		var spec := PeopleCast.by_id(who[i])
		if i < poses.size():
			spot = [spot[0], spot[1], poses[i]]
		var p: Node3D = PeopleKit.build(spec, "D", str(spot[2])) if not spec.is_empty() else _person(who[i])
		set_root.add_child(p)
		p.position = spot[0]
		p.rotation_degrees.y = spot[1]
		if i == 0 and str(kv.get("spot", "")) == "phone":
			# At the wall phone, handset to the ear, half turned to the shed.
			p.position = PHONE_AT + Vector3(0.55, 0.0, 0.35)
			var to_cam := Vector3(-2.4, 0.0, -1.9) - p.position
			to_cam.y = 0.0
			p.basis = Basis.looking_at((to_cam.normalized() + Vector3(-1.1, 0, 0)).normalized(), Vector3.UP)
			p.set_meta("keep_facing", true)
			var ph := _phone(PHONE_AT)
			ph.get_child(ph.get_child_count() - 1).visible = false    # the handset is off the hook
			var hs := _prop_box(p, Vector3(-0.13, 1.6, -0.02), Vector3(0.06, 0.24, 0.07), Color(0.04, 0.04, 0.045))
			hs.rotation_degrees.x = 15.0
		p.set_meta("cast_id", who[i])
		_people.append(p)
		_IDLE.attach.call_deferred(p)
	_focus = Vector3(-0.6, 1.3, -1.0)


## The people= list, capped at MAX_CAST (the first ones listed are kept).
func _cast_list(kv: Dictionary) -> PackedStringArray:
	var who: PackedStringArray = str(kv.get("people", "")).split(",", false)
	if who.size() > MAX_CAST:
		who = who.slice(0, MAX_CAST)
	return who


## Whoever has the line moves like they are talking; everyone else idles (cutscene_player calls it).
func set_speaker(cast_id: String) -> void:
	var who: Node3D = null
	for p in _people:
		if not is_instance_valid(p):
			continue
		var m := _IDLE.attach(p)
		if m:
			m.talking = cast_id != "" and str(p.get_meta("cast_id", "")) == cast_id
		if cast_id != "" and str(p.get_meta("cast_id", "")) == cast_id:
			who = p
	_line_n += 1
	if not _cover or frozen or (rig and is_instance_valid(rig)):
		return
	# Coverage (2026-12-08 review, fix 5): the first line plays on the master; after that a new
	# speaker on stage gets their single. A voice off stage (narrator, a phone) returns to the master.
	if _hold > 0:
		_hold -= 1
		return
	if _line_n == 1:
		return
	if who == null:
		if _single_of != null:
			_single_of = null
			_cut_master()
		return
	if who != _single_of:
		_single(who)


func _cut_master() -> void:
	if _master.is_empty():
		return
	_cam_from = _master.from
	_cam_to = _master.to
	_fov_from = _master.fov0
	_fov_to = _master.fov1
	_move = _master.move
	cam.cull_mask = int(_master.get("mask", EXTERIOR_MASK))
	cam.fov = _fov_from
	cam.global_transform = _cam_from
	_t = 0.0
	_key_light(_tod)


## The speaker's single: chest height, a long lens, on the master's side of the eyeline, looking
## past the listener (a dirty single when the listener's shoulder falls in frame).
func _single(p: Node3D) -> void:
	_single_of = p
	var others: Array[Node3D] = []
	for q in _people:
		if q != p and is_instance_valid(q):
			others.append(q)
	var head := p.global_position + Vector3.UP * 1.62
	var to_l := -p.global_basis.z
	if not others.is_empty():
		var c := Vector3.ZERO
		for q in others:
			c += q.global_position
		to_l = c / others.size() - p.global_position
	to_l.y = 0.0
	to_l = to_l.normalized() if to_l.length() > 0.05 else Vector3.FORWARD
	var side := to_l.cross(Vector3.UP).normalized()
	var ms := signf(side.dot(Transform3D(_master.from).origin - p.global_position))
	if ms == 0.0:
		ms = 1.0
	var mm := float(params.get("single", 85.0 if others.size() <= 1 else 50.0))
	if oficina:
		mm = minf(mm, 50.0)         # the shed walls are close
	var fov := lens_fov(mm)
	var dist := 0.62 / tan(deg_to_rad(fov * 0.5))     # chest up: 1.24 m of frame height
	# Candidate angles off the eyeline, the master's side first; the first that is clear wins:
	# no other actor in front of the lens, looking into the shed (oficina) or from the road side
	# of the pavement (streets: behind the cast are walls and shop fronts).
	var road_x := district.frame_at(_at(params), 0.0, 0.0).basis.x if district else Vector3.ZERO
	var best := Vector3.ZERO
	var best_score := -1e9
	for a in [0.62, -0.62, 0.95, -0.95, 0.35, -0.35]:
		var d := (to_l * cos(a) + side * ms * sin(a)).normalized()
		var cpos := head + d * dist
		var score := -absf(a) * 0.5 + (0.3 if signf(a) == 1.0 else 0.0)
		for q in others:
			var qh := q.global_position + Vector3.UP * 1.45
			var seg := cpos - head
			var k := clampf((qh - head).dot(seg) / seg.length_squared(), 0.0, 1.0)
			var miss := (head + seg * k).distance_to(qh)
			if k > 0.05 and miss < 0.38:
				score -= 4.0           # the listener's head would cover the face
			elif k > 0.05 and miss < 0.6:
				score -= 0.6           # a dirty single: some shoulder in frame is fine
		if _in_car(cpos, 0.5):
			score -= 6.0               # inside a parked car
		if oficina:
			score += -d.z * 1.2 + d.x * 3.0   # look in at the left wall and the back: the front and right side are open
		elif district:
			score += clampf(d.dot(road_x) * 2.0, -2.0, 1.0)
		if score > best_score:
			best_score = score
			best = d
	var dir := best
	var pos := head + dir * dist
	pos.y = p.global_position.y + 1.38                 # chest height, a touch below the eyes
	pos = _unclip(head, pos)
	var look := head - Vector3.UP * 0.1
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_cam_to = Transform3D(Basis(), pos + (look - pos).normalized() * 0.25).looking_at(look, Vector3.UP)
	_fov_from = fov
	_fov_to = fov
	_move = "push"
	cam.fov = fov
	# A single is always from outside. Without this, a cockpit master left the cockpit mask on,
	# and the stage car showed its cabin pillars and headliner where its roof shell should be
	# (Daniel 2026-12-10, "that thing on top of the car").
	cam.cull_mask = EXTERIOR_MASK
	cam.global_transform = _cam_from
	_t = 0.0
	_key_light(_tod, p)


## True when a point is inside (or within pad metres of) a parked car's box.
func _in_car(pt: Vector3, pad := 0.3) -> bool:
	for c in _cars:
		if not is_instance_valid(c):
			continue
		var l := c.global_transform.affine_inverse() * pt
		if absf(l.x) < 1.0 + pad and absf(l.z) < 2.5 + pad and l.y < 1.6 + pad:
			return true
	return false


## Of a few lens positions, the one whose line to the subject passes furthest from anyone's body.
func _clearest(cands: Array, look: Vector3) -> Vector3:
	var best: Vector3 = cands[0]
	var best_d := -1.0
	for c in cands:
		var md := 99.0
		for q in _people:
			if not is_instance_valid(q):
				continue
			var seg: Vector3 = look - c
			var qc := q.global_position + Vector3.UP * clampf(c.y, 0.3, 1.6)
			var k := clampf((qc - c).dot(seg) / seg.length_squared(), 0.0, 1.0)
			md = minf(md, (c + seg * k).distance_to(qc))
		if md > best_d:
			best_d = md
			best = c
	return best


func _unclip(from: Vector3, to: Vector3) -> Vector3:
	if root == null or not root.is_inside_tree():
		return to
	var space := root.get_world_3d().direct_space_state
	if space == null:
		return to
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return to
	return hit.position + (from - hit.position).normalized() * 0.4


func _people_centre(fallback: Vector3) -> Vector3:
	if _people.is_empty():
		return fallback
	var c := Vector3.ZERO
	for p in _people:
		c += p.global_position
	return c / _people.size()


## Eyelines (2026-12-08 review, fix 6): the cast talk to each other, cheated a quarter toward the
## lens so the master reads as a 3/4 two-shot, never a row of people facing the camera.
func _face_people(eye: Vector3) -> void:
	for i in _people.size():
		var p := _people[i]
		if p.has_meta("keep_facing"):
			continue
		var to_eye := eye - p.global_position
		to_eye.y = 0.0
		var to_o := Vector3.ZERO
		for q in _people:
			if q != p:
				to_o += q.global_position - p.global_position
		to_o.y = 0.0
		var d := to_eye.normalized()
		if to_o.length() > 0.1:
			# face=cam: they play to the lens more than to each other.
			var k := 0.72 if str(params.get("face", "")) == "cam" else 0.26
			d = to_o.normalized() * (1.0 - k) + to_eye.normalized() * k
		if d.length() < 0.05:
			continue
		p.global_basis = Basis.looking_at(d.normalized(), Vector3.UP)   # figures face -Z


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
		"phone":
			# Juca at the wall phone, the shed and the car behind him in the light from the door.
			pos = Vector3(-2.4, 1.3, -1.9)
			look = PHONE_AT + Vector3(0.5, 1.45, 0.3)
	if kv.has("campos"):
		pos = _v3(kv.campos)
		look = _v3(kv.get("camlook", "0/1.2/0"))
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_move = str(kv.get("move", "push"))
	var to := pos + (look - pos).normalized() * (0.8 if _move == "push" else (-0.8 if _move == "pull" else 0.0))
	_cam_to = Transform3D(Basis(), to).looking_at(look, Vector3.UP)
	_lens_move(kv, str(kv.get("cam", "wide")))
	if str(kv.get("cam", "wide")) == "insert":
		_insert(kv)
	elif str(kv.get("face", "")) != "off":
		_face_people(_cam_from.origin)
	cam.cull_mask = EXTERIOR_MASK
	cam.global_transform = _cam_from
	_t = 0.0


func _camera(kv: Dictionary) -> void:
	_camera_setup(kv)
	var cn := str(kv.get("cam", "wide"))
	if cn != "single" and cn != "insert":
		_master = {"from": _cam_from, "to": _cam_to, "fov0": _fov_from, "fov1": _fov_to, "move": _move, "mask": cam.cull_mask}
	if cn != "insert":
		_cover = str(kv.get("cover", "auto")) != "off" and _people.size() >= 2 \
			and cn in ["wide", "low", "side", "front", "close", "phone", "single", "orelhao", "orelhao_wide"]
	if _camera_kv_single:
		var sp := _camera_kv_single
		_camera_kv_single = null
		if _master.is_empty():
			_master = {"from": _cam_from, "to": _cam_to, "fov0": _fov_from, "fov1": _fov_to, "move": _move, "mask": cam.cull_mask}
		_single(sp)


func _camera_setup(kv: Dictionary) -> void:
	_single_of = null
	if str(kv.get("cam", "")) == "portrait" and _portrait(kv):
		return
	if str(kv.get("cam", "")) == "walk" and _walk_cam(kv):
		return
	if str(kv.get("cam", "")) == "insert" and str(kv.get("on", "")) == "tape":
		_tape_insert(kv)
		return
	# An insert holds over the next line (the line is about the thing in frame).
	_hold = int(kv.get("hold", 1 if str(kv.get("cam", "")) == "insert" else 0))
	if oficina:
		_camera_oficina(kv)
		return
	var s := _at(kv)
	var f := district.frame_at(s, PARK_LAT, 0.0)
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
		"behind":
			# Over the hero's roof from behind, at a crouch: what the driver faces.
			pos = o - fwd * 7.5 + up * 1.15 + right * 1.4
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
		"single":
			var sp := _cast_node(str(kv.get("who", "")))
			if sp:
				_camera_kv_single = sp
		"orelhao", "orelhao_wide":
			# Under the hood from the pavement side, a touch below eye height: the caller in
			# three-quarter with the phone and the street behind; the wide holds the booth on its block.
			if not _orelhao.is_empty():
				var bx: Transform3D = (_orelhao.node as Node3D).global_transform
				if str(kv.cam) == "orelhao":
					look = bx * Vector3(-0.15, 1.55, 0.0)
					pos = bx * Vector3(-2.1, 1.45, 0.95)
				else:
					# Down the pavement: the booth side-on, the street on one side, the shops on the other.
					look = bx * Vector3(-0.1, 1.5, 0.0)
					pos = bx * Vector3(-0.9, 1.7, 7.5)
		"close":
			# On the people: a two-shot square to their eyeline from the road side, so both
			# faces read in 3/4 (a lens down the eyeline showed one of them from behind).
			var c := _people_centre(o + right * -4.2)
			look = c + up * 1.45
			pos = look + fwd * 3.6 + right * 1.6 + up * 0.05
			if _people.size() >= 2:
				var ax := _people[1].global_position - _people[0].global_position
				ax.y = 0.0
				if ax.length() > 0.2:
					var perp := ax.normalized().cross(Vector3.UP)
					if perp.dot(right) < 0.0:
						perp = -perp
					pos = look + (perp * 0.93 + ax.normalized() * 0.36).normalized() * 3.8 - up * 0.1
		_:
			pos = o - fwd * 13.0 + up * 5.5 + right * 4.0
	if kv.has("campos"):
		# Right / up / forward of the parked car, in metres.
		var cp := _v3(kv.campos)
		var cl := _v3(kv.get("camlook", "0/1/0"))
		pos = o + right * cp.x + up * cp.y + fwd * cp.z
		look = o + right * cl.x + up * cl.y + fwd * cl.z
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_move = str(kv.get("move", "push"))
	var to := pos
	match _move:
		"push":
			# Under an orelhão hood the push is a breath, not a dolly (the caller is 2 m away).
			to = pos + (look - pos).normalized() * (0.45 if str(kv.get("cam", "")) == "orelhao" else 3.0)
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
	_lens_move(kv, str(kv.get("cam", "wide")))
	if str(kv.get("cam", "")) == "insert":
		_insert(kv)
	# The player's own cabin shell (layer 2) is hidden in the cockpit, like CarCameras does.
	cam.cull_mask = COCKPIT_MASK if _cockpit and str(kv.get("cam", "")) == "cockpit" else EXTERIOR_MASK
	if str(kv.get("face", "")) != "off":
		_face_people(_cam_from.origin)
	cam.global_transform = _cam_from
	_t = 0.0


var _camera_kv_single: Node3D = null
var _hold := 0


static func _hero_plate() -> String:
	var t := Vanity.plate_text("hero_coupe")
	return t if t != "" else str(_VANITY_ART.STOCK_PLATES.coupe)


## "x/y/z", the way campos= and camlook= are written.
static func _v3(t: Variant) -> Vector3:
	var a := str(t).split_floats("/")
	return Vector3(a[0], a[1], a[2]) if a.size() >= 3 else Vector3.ZERO


## at= metres along the district; a negative value counts back from its end (the tunnel mouth).
func _at(kv: Dictionary) -> float:
	var a := float(kv.get("at", 400.0))
	if a < 0.0:
		a = district.length + a
	return clampf(a, 10.0, district.length - 10.0)


func _cast_node(id: String) -> Node3D:
	for p in _people:
		if is_instance_valid(p) and str(p.get_meta("cast_id", "")) == id:
			return p
	return _people[0] if not _people.is_empty() else null


## The lens and any zoom on it: zoom/zoomout run the focal length at a constant rate like a
## 70s zoom lens, while the dolly moves keep it fixed.
func _lens_move(kv: Dictionary, cam_name: String) -> void:
	_fov_from = _lens(kv, cam_name)
	_fov_to = _fov_from
	var mm := float(kv.get("lens", LENS.get(cam_name, 24.0)))
	if _move == "zoom":
		_fov_to = lens_fov(float(kv.get("zoom", mm * 2.4)))
		_cam_to = _cam_from
	elif _move == "zoomout":
		_fov_to = lens_fov(float(kv.get("zoom", mm / 2.4)))
		_cam_to = _cam_from
	cam.fov = _fov_from


func _process(delta: float) -> void:
	if board and not visible_in_board:
		return
	if not frozen:
		clock += delta
		_business(delta)
	if rig and is_instance_valid(rig):
		rig.frozen = frozen
		rig.step(delta)
		return
	if cam == null or frozen:
		return
	_t = minf(_t + delta / float(params.get("time", 9.0)), 1.0)
	var k := _t * _t * (3.0 - 2.0 * _t)
	cam.global_transform = _cam_from.interpolate_with(_cam_to, k)
	if _fov_to != _fov_from:
		# A zoom crosses its range in the first 40% of the shot, then holds (a crash zoom).
		var z := minf(_t / 0.4, 1.0)
		cam.fov = lerpf(_fov_from, _fov_to, z * z)


# ---------------------------------------------------------------- inserts (fix 5: props in close-up)

## cam=insert on=...: a close shot of a prop or a part of a car. Props the scene needs and the
## set lacks (crates, phone, keys, mask) are built here and go with the next shot.
func _insert(kv: Dictionary) -> void:
	var what := str(kv.get("on", "car"))
	var ci := clampi(int(kv.get("car", 0)), 0, maxi(_cars.size() - 1, 0))
	var car: Node3D = _cars[ci] if not _cars.is_empty() else null
	var ct := car.global_transform if car else Transform3D(Basis(), _focus - Vector3.UP)
	var pos := Vector3.ZERO
	var look := Vector3.ZERO
	var mm := float(kv.get("lens", 50.0))
	match what:
		"bonnet", "gun":
			if car and not car.has_node("BonnetGun"):
				# Neusa, the bonnet MG (Gun Art Bible model), on the display car.
				var g := GunArt.node(GunArt.mg(1), "BonnetGun")
				car.add_child(g)
				g.position = Vector3(0.0, float(kv.get("gun_h", 0.98)), -1.35)
			look = ct * Vector3(0.0, 0.95, -1.3)
			# The side of the bonnet nobody stands on.
			pos = _clearest([ct * Vector3(0.95, 1.35, -3.6), ct * Vector3(-0.95, 1.35, -3.6),
				ct * Vector3(1.9, 1.5, -2.6), ct * Vector3(-1.9, 1.5, -2.6), ct * Vector3(0.0, 1.7, -3.9)], look)
			mm = float(kv.get("lens", 85.0 if what == "gun" else 50.0))
		"plate":
			if car and car.has_node("Model") and car.get_node("Model").has_meta("opala") and not car.has_node("Plate"):
				_VANITY_ART.display_plate(car, car.get_node("Model"), _hero_plate())
			pos = ct * Vector3(0.55, 0.50, 4.5)
			look = ct * Vector3(0.0, 0.52, 2.5)
		"holes", "car":
			# Low along the flank: the bullet holes and the dents.
			pos = ct * Vector3(2.9, 0.42, -2.4)
			look = ct * Vector3(0.9, 0.65, 0.6)
			mm = float(kv.get("lens", 24.0))
		"crates":
			var at := ct * Vector3(-2.6, 0.0, 3.6) if car else _focus - Vector3.UP
			_crates(at, ct.basis)
			pos = at + Vector3.UP * 3.3 + ct.basis.x * 1.7 + ct.basis.z * 1.9
			look = at + Vector3.UP * 0.6 + ct.basis.x * 0.2
			mm = float(kv.get("lens", 35.0))
			_torch(at + Vector3.UP * 0.9, pos + ct.basis.x * 0.6)
		"phone":
			var at := (_people_centre(_focus) if not _people.is_empty() else _focus) + Vector3(-0.9, 0, 0.6)
			if oficina:
				at = PHONE_AT
			var ph := _phone(at)
			pos = ph.global_transform * Vector3(0.0, 0.05, 0.9)
			look = ph.global_transform * Vector3(0.0, 0.0, 0.0)
			mm = float(kv.get("lens", 50.0))
		"keys":
			var a: Node3D = _cast_node(str(kv.get("from", "")))
			var b: Node3D = _cast_node(str(kv.get("to", "")))
			if a == null or b == null:
				return
			if a == b and _people.size() > 1:
				b = _people[1]
			var k := _keys()
			var p0 := a.global_position + Vector3.UP * 1.1
			var p1 := b.global_position + Vector3.UP * 1.15
			k.global_position = p0
			var tw := k.create_tween()
			tw.tween_interval(0.5)
			tw.tween_method(func(x: float):
				k.global_position = p0.lerp(p1, x) + Vector3.UP * sin(x * PI) * 0.9
				k.rotation.x = x * 9.0, 0.0, 1.0, 0.85)
			var mid := (p0 + p1) * 0.5 + Vector3.UP * 0.55
			var side := (p1 - p0).cross(Vector3.UP).normalized()
			if district and side.dot(district.frame_at(_at(params), 0.0, 0.0).basis.x) < 0.0:
				side = -side
			pos = mid + side * 2.4 - Vector3.UP * 0.45
			look = mid
			mm = float(kv.get("lens", 50.0))
		"mask":
			var who: Node3D = _cast_node(str(kv.get("who", "lia")))
			if who == null:
				return
			var m := _mask(who)
			var head := who.global_position + Vector3.UP * 1.55
			var fwd := -who.global_basis.z
			pos = head + fwd * 2.1 + who.global_basis.x * 0.5 - Vector3.UP * 0.15
			look = head
			mm = float(kv.get("lens", 85.0))
			var tw := m.create_tween()
			tw.tween_interval(0.7)
			tw.tween_property(m, "rotation_degrees:x", 95.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_on_show(tw)
		"banca":
			# A standalone banca (the district's own are MultiMesh street props since 2026-12-08).
			var f := district.frame_at(float(kv.get("at", 400.0)) - 3.0, -(District.ROAD_HALF + 2.6), 0.0) if district else Transform3D()
			if district:
				var b := _STREET.node("banca", 0)
				root.add_child(b)
				b.global_transform = Transform3D(Basis(f.basis.x, Vector3.UP, f.basis.x.cross(Vector3.UP)), f.origin)
				_props.append(b)
			return
		"orelhao":
			# The dial and the handset, close: whose hand, which number.
			if _orelhao.is_empty():
				return
			var bx: Transform3D = (_orelhao.node as Node3D).global_transform
			look = bx * (_STREET.PHONE_C + Vector3(-0.08, -0.02, 0.0))
			pos = bx * (_STREET.PHONE_C + Vector3(-0.85, 0.08, 0.28))
			mm = float(kv.get("lens", 85.0))
		_:
			return
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_cam_to = Transform3D(Basis(), pos + (look - pos).normalized() * 0.3).looking_at(look, Vector3.UP)
	if _move in ["zoom", "zoomout"]:
		_cam_to = _cam_from
	_fov_from = lens_fov(mm)
	_fov_to = _fov_from if not _move in ["zoom", "zoomout"] else lens_fov(float(kv.get("zoom", mm * (2.4 if _move == "zoom" else 1.0 / 2.4))))
	cam.fov = _fov_from


func _prop_mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _prop_box(parent: Node3D, c: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _prop_mat(col)
	mi.position = c
	parent.add_child(mi)
	return mi


## Trovão Black's paredão: a wall of speaker boxes on the truck's bed, lit by the baile's own
## coloured practicals (Story Bible faction table; Character Art Bible: saturated colour belongs
## to the beach and the baile).
func _paredao(truck: Node3D) -> void:
	var n := Node3D.new()
	truck.add_child(n)
	n.position = Vector3(0, 1.35, 1.2)
	var box := Color(0.06, 0.06, 0.065)
	for row in 3:
		for col in 4:
			var c := Vector3(-1.05 + col * 0.7, 0.35 + row * 0.66, 0.0)
			_prop_box(n, c, Vector3(0.66, 0.62, 0.7), box)
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.24
			cm.bottom_radius = 0.16
			cm.height = 0.04
			cone.mesh = cm
			cone.material_override = _prop_mat(Color(0.22, 0.22, 0.24), 0.6)
			cone.rotation_degrees.x = 90.0
			for side in [-1.0, 1.0]:
				var cc := cone.duplicate() as MeshInstance3D
				cc.position = c + Vector3(0, 0, 0.36 * side)
				n.add_child(cc)
				_pulse.append([cc, "cone"])
	var cols := [Color(0.95, 0.15, 0.55), Color(0.15, 0.85, 0.35), Color(0.20, 0.45, 1.0)]
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = cols[i]
		l.light_energy = 3.0
		l.omni_range = 9.0
		l.position = Vector3(-1.2 + 1.2 * i, 2.3, 0.0)
		n.add_child(l)
		_pulse.append([l, "bulb"])
		var bulb := _prop_box(n, l.position + Vector3(0, 0.1, 0), Vector3(0.12, 0.12, 0.12), cols[i])
		var m := bulb.material_override as StandardMaterial3D
		m.emission_enabled = true
		m.emission = cols[i]
		m.emission_energy_multiplier = 4.0


## Seized crates with the stencil the whole Story Bible turns on: "DELEGACIA DO PORTO".
func _crates(at: Vector3, b: Basis) -> void:
	var n := Node3D.new()
	root.add_child(n)
	n.global_transform = Transform3D(b, at)
	_props.append(n)
	var wood := Color(0.52, 0.40, 0.26)
	var spots := [[Vector3(0, 0.35, 0), 0.0], [Vector3(1.05, 0.35, 0.1), 6.0], [Vector3(0.45, 1.05, 0.05), -4.0], [Vector3(-1.0, 0.35, -0.2), 12.0]]
	for i in spots.size():
		var c := Node3D.new()
		n.add_child(c)
		c.position = spots[i][0]
		c.rotation_degrees.y = spots[i][1]
		_prop_box(c, Vector3.ZERO, Vector3(1.0, 0.7, 0.7), wood.darkened(0.08 * i))
		for y in [-0.22, 0.22]:
			_prop_box(c, Vector3(0, y, 0.352), Vector3(1.0, 0.06, 0.01), wood.darkened(0.3))
		_prop_box(c, Vector3(0, 0.352, 0), Vector3(1.02, 0.01, 0.72), wood.lightened(0.05))
		var lab := Label3D.new()
		lab.text = "DELEGACIA DO PORTO\nAPREENSÃO" if i != 3 else "APREENDIDO"
		lab.font_size = 52
		lab.pixel_size = 0.0034
		lab.modulate = Color(0.12, 0.09, 0.07, 0.92)
		lab.outline_size = 0
		lab.shaded = true
		lab.double_sided = false
		# On the lid, read from the camera above.
		lab.position = Vector3(0, 0.358, 0.02)
		lab.rotation_degrees.x = -90.0
		c.add_child(lab)


## A torch beam as the practical over the crates.
func _torch(target: Vector3, from: Vector3) -> void:
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.86, 0.62)
	l.light_energy = 6.0
	l.spot_range = 6.0
	l.spot_angle = 14.0
	l.spot_attenuation = 0.8
	l.shadow_enabled = true
	root.add_child(l)
	l.look_at_from_position(from, target, Vector3.UP)
	_props.append(l)


## The oficina's black wall phone (bakelite, rotary dial), ringing: the handset shivers.
func _phone(at: Vector3) -> Node3D:
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at + Vector3.UP * 1.45
	n.rotation_degrees.y = 90.0 if oficina else 0.0
	_props.append(n)
	var blk := Color(0.04, 0.04, 0.045)
	_prop_box(n, Vector3(0, 0, -0.05), Vector3(0.24, 0.3, 0.1), blk)
	var dial := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.085
	cm.height = 0.02
	dial.mesh = cm
	dial.material_override = _prop_mat(Color(0.85, 0.83, 0.76), 0.4)
	dial.rotation_degrees.x = 90.0
	dial.position = Vector3(0, -0.03, 0.01)
	n.add_child(dial)
	var hs := Node3D.new()
	n.add_child(hs)
	hs.position = Vector3(0, 0.12, 0.04)
	var hm := _prop_box(hs, Vector3.ZERO, Vector3(0.3, 0.06, 0.07), blk)
	hm.material_override = _prop_mat(blk, 0.3)
	var tw := hs.create_tween().set_loops(12)
	tw.tween_property(hs, "rotation_degrees:z", 2.5, 0.04)
	tw.tween_property(hs, "rotation_degrees:z", -2.5, 0.04)
	tw.tween_interval(0.5)
	return n


func _keys() -> Node3D:
	var n := Node3D.new()
	root.add_child(n)
	_props.append(n)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.022
	tm.outer_radius = 0.03
	ring.mesh = tm
	ring.material_override = _prop_mat(Color(0.8, 0.78, 0.72), 0.25)
	ring.material_override.metallic = 1.0
	n.add_child(ring)
	for i in 2:
		var k := _prop_box(n, Vector3(0.03 + 0.01 * i, -0.04, 0.0), Vector3(0.012, 0.07, 0.004), Color(0.78, 0.66, 0.32))
		k.rotation_degrees.z = 20.0 * i
		(k.material_override as StandardMaterial3D).metallic = 1.0
		(k.material_override as StandardMaterial3D).roughness = 0.3
	var tag := _prop_box(n, Vector3(-0.02, -0.06, 0), Vector3(0.035, 0.05, 0.01), Color(0.80, 0.12, 0.08))
	tag.name = "Tag"
	n.scale = Vector3.ONE * 2.6       # a prop reads bigger than life in an insert
	return n


## Lia's welding mask over the face, hinged at the top so it lifts.
func _mask(who: Node3D) -> Node3D:
	var hinge := Node3D.new()
	who.add_child(hinge)
	hinge.position = Vector3(0, 1.74, -0.04)
	_props.append(hinge)
	var shell := _prop_box(hinge, Vector3(0, -0.17, -0.13), Vector3(0.26, 0.32, 0.05), Color(0.10, 0.10, 0.09))
	(shell.material_override as StandardMaterial3D).roughness = 0.55
	_prop_box(hinge, Vector3(0, -0.13, -0.158), Vector3(0.13, 0.05, 0.01), Color(0.05, 0.12, 0.06))
	for x in [-0.13, 0.13]:
		_prop_box(hinge, Vector3(x, -0.08, -0.02), Vector3(0.02, 0.04, 0.24), Color(0.10, 0.10, 0.09))
	return hinge


# ---------------------------------------------------------------- the opening montage's kit (2026-12-22)

## A chest-up of one person, placed by distance and angle round from the face.
func _portrait(kv: Dictionary) -> bool:
	var p := _cast_node(str(kv.get("who", "")))
	if p == null:
		return false
	if mate == null and str(kv.get("face", "")) != "off":
		# Out to the street (or to the shed's open front), as the masters have them.
		if oficina:
			_face_people(Vector3(-0.6, 1.65, -5.6))
		else:
			var f := district.frame_at(_at(kv), PARK_LAT, 0.0)
			_face_people(f.origin + f.basis.x * 7.0 - f.basis.z * 0.5)
	var fd := (-p.global_basis.z).rotated(Vector3.UP, deg_to_rad(float(kv.get("deg", 20.0))))
	var at := p.global_position
	var pos := at + fd * float(kv.get("dist", 2.0)) + Vector3.UP * float(kv.get("eye", 1.5))
	var look := at + Vector3.UP * float(kv.get("look", 1.45))
	_cam_from = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	_cam_to = _cam_from.translated(-fd * 0.35) if _move_of(kv) != "none" else _cam_from
	_move = "push"
	_fov_from = lens_fov(float(kv.get("lens", 50.0)))
	_fov_to = _fov_from
	cam.fov = _fov_from
	cam.cull_mask = EXTERIOR_MASK
	cam.global_transform = _cam_from
	_t = 0.0
	return true


## A shot staged ahead for a panel holds its own motion until the panel opens.
func _on_show(tw: Tween) -> void:
	if board and not visible_in_board:
		tw.pause()
		_held_tweens.append(tw)


## A freeze-frame stops the acting too: the cast, and the driver in the cabin car.
func freeze_people() -> void:
	for p in _people:
		if is_instance_valid(p):
			p.process_mode = Node.PROCESS_MODE_DISABLED
	if _cockpit and is_instance_valid(_cockpit):
		for c in _cockpit.get_children():
			if c.has_meta("cine_driver"):
				c.process_mode = Node.PROCESS_MODE_DISABLED


func board_show() -> void:
	visible_in_board = true
	if root and is_instance_valid(root):
		root.visible = true
	for tw in _held_tweens:
		if tw.is_valid():
			tw.play()
	_held_tweens.clear()


func _move_of(kv: Dictionary) -> String:
	return str(kv.get("move", "push"))


## The long walk: the lens backs down the pavement ahead of the first of the cast.
func _walk_cam(kv: Dictionary) -> bool:
	if district == null or _people.is_empty():
		return false
	_fov_from = lens_fov(float(kv.get("lens", 35.0)))
	_fov_to = _fov_from
	cam.fov = _fov_from
	cam.cull_mask = EXTERIOR_MASK
	var m := _IDLE.attach(_people[0])
	if m:
		m.play("walk", 0.0)
		m._t = 0.0
		# Two steps a second: the walk cycle lasts exactly two beats at 120 bpm.
		m.speed = float(m._p.get("tempo", 1.0)) * 1.08 / (4.0 * 60.0 / float(kv.get("bpm", 120.0)) * 0.5)
	_walk_step(0.0)
	return true


func _walk_step(delta: float) -> void:
	_walk_s += delta * float(params.get("walk", 1.45))
	var lat := float(params.get("lat", -9.0))
	var a := district.frame_at(_at(params) + _walk_s, lat, 0.0)
	var p := _people[0]
	if is_instance_valid(p):
		var g := _grounded(a)
		if delta > 0.0:
			g.origin.y = lerpf(p.global_position.y, g.origin.y, minf(delta * 8.0, 1.0))   # kerbs are a step, not a jump
		p.global_transform = g
	var fw := -a.basis.z
	var rt := a.basis.x
	var k := clampf(clock / maxf(float(params.get("dur", 20.0)), 1.0), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	# Once the tail is out there the lens drifts toward the road, so it shows over his shoulder.
	var aside := 0.0
	if _tail_car:
		aside = 1.15 * smoothstep(0.0, 4.0, clock - float(params.get("tail_in", 0.0)))
	var off := fw * lerpf(4.2, 2.6, k) + rt * lerpf(1.0, 3.2, k)
	cam.global_transform = Transform3D(Basis(), a.origin + off + Vector3.UP * 1.35).looking_at(a.origin + Vector3.UP * 1.25 - fw * 0.5 + rt * aside, Vector3.UP)
	_cam_from = cam.global_transform
	_cam_to = _cam_from
	if _tail_car and is_instance_valid(_tail_car):
		# The car with nobody's plates on it, at walking pace behind him, closing a little.
		var wait := float(params.get("tail_in", 0.0))
		_tail_car.visible = clock >= wait
		var gap := lerpf(float(params.get("tail_gap", 30.0)) + 14.0, float(params.get("tail_gap", 30.0)), clampf((clock - wait) / 6.0, 0.0, 1.0))
		_tail_car.global_transform = district.frame_at(_at(params) + _walk_s - gap, -5.4, 0.0)


## Everything timed inside a shot: acting beats, headlamps, the tail, banners.
func _stage_business(kv: Dictionary) -> void:
	_acts_of(kv)
	if kv.has("lamps"):
		for c in _cars:
			var n0 := c.get_child_count()
			_RIG.lamps(c, true, 1.2)
			for i in range(n0, c.get_child_count()):
				var l := c.get_child(i) as Light3D
				_lamp_nodes.append([float(kv.lamps), l, l.light_energy])
				l.light_energy = 0.0
	if kv.has("tail") and district:
		var id := str(kv.tail)
		var model: String = Game.CARS[id].model if Game.CARS.has(id) else id
		var colour: Color = Game.CARS[id].colour if Game.CARS.has(id) else Color(0.05, 0.05, 0.055)
		_tail_car = CarArt.display(model, colour)
		root.add_child(_tail_car)
		_RIG.lamps(_tail_car, true, 1.2)
		_tail_car.visible = false
		_props.append(_tail_car)
	if district:
		for it in str(kv.get("faixa", "")).split(";", false):
			_faixa(it.get_slice("@", 0), _at(kv) + float(it.get_slice("@", 1)), float(kv.get("lat", -9.0)))
		for it in str(kv.get("muro", "")).split(";", false):
			_muro(it.get_slice("@", 0), _at(kv) + float(it.get_slice("@", 1)), float(kv.get("lat", -9.0)))


func _acts_of(kv: Dictionary) -> void:
	for a in str(kv.get("acts", "")).split(",", false):
		var who := a.get_slice(":", 0)
		var rest := a.get_slice(":", 1)
		var p := _cast_node(who)
		if p:
			_acts.append([float(rest.get_slice("@", 1)) if "@" in rest else 0.0, p, rest.get_slice("@", 0)])


func _business(delta: float) -> void:
	for a in _acts:
		if a[0] >= 0.0 and clock >= a[0]:
			var quick: bool = a[0] <= 0.01
			a[0] = -1.0
			if not is_instance_valid(a[1]):
				continue
			if str(a[2]).begins_with("turn"):
				var p: Node3D = a[1]
				var tw := p.create_tween()
				tw.tween_property(p, "rotation:y", p.rotation.y + deg_to_rad(float(str(a[2]).substr(4))), 0.7).set_trans(Tween.TRANS_SINE)
				continue
			var m := _IDLE.attach(a[1])
			if m:
				m.play(str(a[2]), 0.0 if quick else 0.3)
	for l in _lamp_nodes:
		if is_instance_valid(l[1]):
			(l[1] as Light3D).light_energy = float(l[2]) * clampf((clock - float(l[0])) / LAMP_ON, 0.0, 1.0)
	if beat >= 0.0 and not _pulse.is_empty():
		var kick := exp(-5.0 * fposmod(beat, 1.0))
		for n in _pulse:
			if not is_instance_valid(n[0]):
				continue
			if n[1] == "cone":
				(n[0] as Node3D).scale = Vector3(1.0 + 0.10 * kick, 1.0 + 2.5 * kick, 1.0 + 0.10 * kick)
			else:
				(n[0] as Light3D).light_energy = 1.4 + 3.6 * kick
	if str(params.get("cam", "")) == "walk" and mate == null and district and not _people.is_empty():
		_walk_step(delta)


func _painted(text: String, px: int, m_per_px: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text.replace("/", "\n")
	l.font = UIStyle.font("slab")
	l.font_size = px
	l.pixel_size = m_per_px
	l.modulate = col
	l.outline_size = 0
	l.line_spacing = -px * 0.12
	l.shaded = true
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A painted cloth banner tied across the pavement, read from down the street (the walking lens
## looks back at it): the way Rio announced everything in 1974.
func _faixa(text: String, s: float, lat: float) -> void:
	var f := district.frame_at(s, lat + 1.2, 0.0)
	var n := Node3D.new()
	root.add_child(n)
	_props.append(n)
	n.global_transform = Transform3D(Basis(-f.basis.x, Vector3.UP, f.basis.z * -1.0), f.origin + Vector3.UP * 3.75)
	var w := 6.4
	_prop_box(n, Vector3.ZERO, Vector3(w, 1.05, 0.03), Color(0.90, 0.86, 0.76))
	for y in [-0.47, 0.47]:
		_prop_box(n, Vector3(0, y, 0.004), Vector3(w, 0.07, 0.034), Color(0.72, 0.14, 0.08))
	var l := _painted(text, 96, 0.0038, Color(0.10, 0.13, 0.32))
	l.position = Vector3(0, 0, 0.03)
	n.add_child(l)
	for x in [-1.0, 1.0]:
		var pole := _prop_box(n, Vector3(x * (w * 0.5 + 0.05), -1.4, 0.0), Vector3(0.07, 4.7, 0.07), Color(0.45, 0.34, 0.22))
		pole.name = "Pole"


## The same words painted on a tapume, the plank hoarding round a building site (Rio in 1974 was one
## long building site: metro, ponte, viadutos), along the wall side of the pavement.
func _muro(text: String, s: float, lat: float) -> void:
	var f := district.frame_at(s, lat - 1.7, 0.0)
	var n := Node3D.new()
	root.add_child(n)
	_props.append(n)
	n.global_transform = Transform3D(Basis(f.basis.z * -1.0, Vector3.UP, f.basis.x), f.origin)
	if n.global_basis.determinant() < 0.0:
		n.global_basis = Basis(f.basis.z, Vector3.UP, f.basis.x)
	var planks := 24
	var w := 0.42
	for i in planks:
		var h := 2.35 + 0.05 * float((i * 7) % 4)
		var tint := Color(0.52, 0.40, 0.27).darkened(0.06 * float((i * 5) % 4))
		_prop_box(n, Vector3((i - (planks - 1) * 0.5) * w, h * 0.5, 0.0), Vector3(w - 0.012, h, 0.03), tint)
	var l := _painted(text, 128, 0.0046, Color(0.95, 0.90, 0.76))
	l.position = Vector3(0, 1.45, 0.03)
	n.add_child(l)


## The tape goes in: the deck under the dash, a cassette in Chico's hand, his cuff. Built off the
## set, so nothing of the shed is in frame.
func _tape_insert(kv: Dictionary) -> void:
	var n := Node3D.new()
	root.add_child(n)
	_props.append(n)
	n.global_position = Vector3(0, -40.0, 0)
	var blk := Color(0.035, 0.034, 0.033)
	_prop_box(n, Vector3(0, 0, -0.10), Vector3(1.2, 0.8, 0.04), Color(0.07, 0.05, 0.04))
	_prop_box(n, Vector3(0, 0, -0.045), Vector3(0.200, 0.066, 0.09), blk)
	var rim := _prop_box(n, Vector3(0, 0, -0.002), Vector3(0.194, 0.060, 0.008), Color(0.55, 0.54, 0.50))
	(rim.material_override as StandardMaterial3D).metallic = 0.9
	(rim.material_override as StandardMaterial3D).roughness = 0.35
	_prop_box(n, Vector3(0, 0, 0.0035), Vector3(0.186, 0.052, 0.005), blk)
	_prop_box(n, Vector3(0, -0.006, 0.0065), Vector3(0.112, 0.018, 0.002), Color(0.004, 0.004, 0.004))     # the slot
	for x in [-0.078, 0.078]:
		var knob := MeshInstance3D.new()
		var km := CylinderMesh.new()
		km.top_radius = 0.0105
		km.bottom_radius = 0.0125
		km.height = 0.016
		km.radial_segments = 14
		knob.mesh = km
		knob.material_override = _prop_mat(Color(0.60, 0.59, 0.55), 0.3)
		knob.rotation_degrees.x = 90.0
		knob.position = Vector3(x, 0.0, 0.012)
		n.add_child(knob)
	var dial := _prop_box(n, Vector3(0, 0.0165, 0.007), Vector3(0.112, 0.012, 0.002), Color(0.95, 0.62, 0.22))
	var dm := dial.material_override as StandardMaterial3D
	dm.emission_enabled = true
	dm.emission = Color(1.0, 0.55, 0.15)
	dm.emission_energy_multiplier = 1.6
	for i in 9:
		_prop_box(n, Vector3(-0.048 + 0.012 * i, 0.0165, 0.0085), Vector3(0.0012, 0.007, 0.001), blk)
	# Hand and cassette, moving as one until the deck takes it.
	var hand := Node3D.new()
	n.add_child(hand)
	var tape := Node3D.new()
	hand.add_child(tape)
	_prop_box(tape, Vector3(0, -0.006, 0.032), Vector3(0.100, 0.0125, 0.064), Color(0.10, 0.10, 0.11))
	_prop_box(tape, Vector3(0, 0.0006, 0.034), Vector3(0.086, 0.0012, 0.040), Color(0.88, 0.82, 0.66))
	_prop_box(tape, Vector3(0, 0.0013, 0.026), Vector3(0.086, 0.0008, 0.007), Color(0.80, 0.27, 0.03))
	var skin: Color = PeopleCast.by_id("chico").get("skin", Color(0.60, 0.40, 0.27))
	# Thumb on top, fingers below, the back of the hand and the cuff toward the lens.
	_prop_box(hand, Vector3(0.012, 0.012, 0.075), Vector3(0.020, 0.018, 0.058), skin.lightened(0.04)).rotation_degrees.x = 14.0
	for i in 4:
		_prop_box(hand, Vector3(-0.030 + 0.019 * i, -0.024, 0.072 + 0.003 * absf(i - 1.5)), Vector3(0.017, 0.018, 0.062), skin.darkened(0.03 * i)).rotation_degrees.x = -8.0
	_prop_box(hand, Vector3(0.004, -0.006, 0.128), Vector3(0.086, 0.040, 0.074), skin)
	_prop_box(hand, Vector3(0.006, -0.004, 0.205), Vector3(0.064, 0.046, 0.10), skin)
	_prop_box(hand, Vector3(0.006, -0.004, 0.185), Vector3(0.072, 0.052, 0.020), Color(0.80, 0.66, 0.28))     # the watch
	_prop_box(hand, Vector3(0.006, -0.004, 0.290), Vector3(0.092, 0.072, 0.12), Color(0.86, 0.78, 0.60))
	hand.position.z = 0.115
	var tw := n.create_tween()
	var wait := float(kv.get("in", 0.45))
	tw.tween_property(hand, "position:z", 0.028, wait * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(hand, "position:z", -0.028, wait * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		tape.reparent(n)
		dm.emission_energy_multiplier = 4.5)
	tw.tween_interval(0.25)
	tw.tween_property(hand, "position:z", 0.16, 0.7).set_trans(Tween.TRANS_SINE)
	_on_show(tw)
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.74, 0.45)
	key.light_energy = 1.3
	key.spot_range = 2.0
	key.spot_angle = 30.0
	key.shadow_enabled = true
	n.add_child(key)
	key.look_at_from_position(n.global_position + Vector3(-0.42, 0.55, 0.55), n.global_position, Vector3.UP)
	var o := n.global_position
	_cam_from = Transform3D(Basis(), o + Vector3(0.20, 0.17, 0.36)).looking_at(o + Vector3(0.0, -0.004, 0.035), Vector3.UP)
	_cam_to = Transform3D(Basis(), o + Vector3(0.17, 0.145, 0.31)).looking_at(o + Vector3(0.0, -0.004, 0.03), Vector3.UP)
	_move = "push"
	_fov_from = lens_fov(50.0)
	_fov_to = _fov_from
	cam.near = 0.02
	cam.fov = _fov_from
	cam.cull_mask = EXTERIOR_MASK
	cam.global_transform = _cam_from
	_t = 0.0


# ---------------------------------------------------------------- ambience

var _beds: Array[AudioStreamPlayer] = []
var _beds_key := ""

## The place under every shot (Daniel 2026-12-09: cutscenes need full sound): the same street beds
## a run in that district plays (city life, traffic, the bay, a botequim at night, rain), on the SFX
## bus so the Options sliders hold. Crossfades when a cut changes place or time of day.
func _set_beds(did: String, tod: String, wx: String) -> void:
	var night := tod in ["night", "dusk"]
	var amb: Array = []
	if did == "oficina":
		amb = [["city_day", -26.0], ["traffic_bed", -30.0]]
	else:
		amb = [["city_day", -22.0 if night else -16.0], ["traffic_bed", -24.0]]
		match did:
			"aterro", "copacabana":
				amb.append(["sea_bed", -22.0])
			"porto":
				amb.append(["sea_bed", -25.0])
			"lapa":
				if night:
					amb.append(["samba_bar", -28.0])
	if wx in ["rain", "storm"]:
		amb.append(["rain_ext", -16.0])
	if wx == "storm":
		amb.append(["storm_bed", -20.0])
	var key := str(amb)
	if key == _beds_key:
		return
	_beds_key = key
	for b in _beds:
		if is_instance_valid(b):
			var tw := b.create_tween()
			tw.tween_property(b, "volume_db", -60.0, 0.6)
			tw.tween_callback(b.queue_free)
	_beds.clear()
	for a in amb:
		var st := Sfx.stream(str(a[0]))
		if st == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "World"
		p.volume_db = -50.0
		add_child(p)
		p.play(randf() * maxf(st.get_length() - 1.0, 0.0))
		var tw2 := p.create_tween()
		# -1: a scene's street sits well under the lines (Daniel 2026-12-10: "sounds from gameplay
		# were running under the cinematics"; these beds played at run level, +7, under dialogue).
		tw2.tween_property(p, "volume_db", float(a[1]) - 1.0, 0.8)
		_beds.append(p)
