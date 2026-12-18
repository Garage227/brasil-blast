class_name CarPreview
extends Control
## The car on the ramp, live, inside the garage tab (Ch1 polish phase 2, 2026-12-07): the real
## vehicle as the player will drive it (fitted guns at their Mk, vanity, the wear of its chassis),
## turning slowly on the shed floor under a work lamp. Its own small 3D world; rebuilt by the hub
## whenever Game.changed fires (a part bought, a gun fitted, a repair).

const _OPALA := preload("res://art/opala_art.gd")       ## hero Opala (2026-12-18)
const SPIN_DEG_S := 9.0
## Named-part garage (2026-12-10): picking a slot frames that part on the car. slot -> [camera
## position, look-at point, lift the car on the jack (m)]. The car stops turning while framed.
const FOCUS := {
	"engine": [Vector3(-2.3, 2.5, -5.2), Vector3(0.0, 0.7, -1.5), 0.0],
	"gearbox": [Vector3(-5.2, 0.9, -0.8), Vector3(0.0, 0.35, 0.0), 0.35],
	"diff": [Vector3(-3.0, 0.8, 4.8), Vector3(0.0, 0.35, 1.3), 0.35],
	"suspension": [Vector3(-5.6, 1.5, -4.2), Vector3(-0.5, 0.65, -0.9), 0.35],
	"tyres": [Vector3(-5.0, 1.2, -3.9), Vector3(-0.7, 0.4, -1.1), 0.0],
	"brakes": [Vector3(-4.3, 1.1, -3.4), Vector3(-0.8, 0.65, -1.3), 0.35],
	"ram": [Vector3(-1.9, 1.0, -6.4), Vector3(0.0, 0.5, -2.0), 0.0],
	"nitro": [Vector3(-2.5, 1.6, 5.8), Vector3(0.0, 0.6, 1.8), 0.0],
	"hp:hood": [Vector3(-2.6, 2.7, -5.2), Vector3(0.0, 0.9, -1.2), 0.0],
	"hp:roof": [Vector3(-4.6, 4.3, -3.2), Vector3(0.0, 1.3, 0.0), 0.0],
	"hp:side": [Vector3(-5.8, 1.2, 0.0), Vector3(0.0, 0.6, 0.0), 0.0],
	"hp:rear": [Vector3(-2.5, 1.5, 5.8), Vector3(0.0, 0.6, 1.8), 0.0],
}

## The slot to frame ("" = the slow turn on the ramp). Set before the preview enters the tree.
var focus := ""

var _pivot: Node3D
var _car: BBVehicle
var _vp: SubViewport
var _tex: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var vp := _vp
	# Rendered at screen pixels, not canvas units: on a 3440x1440 screen the UI is scaled 2x, and a
	# stretched SubViewportContainer drew the car at half resolution.
	_tex = TextureRect.new()
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tex.texture = _vp.get_texture()
	add_child(_tex)
	resized.connect(_fit)
	_fit.call_deferred()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.075, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.72, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true                      # the floor fades into the dark shed instead of ending in a line
	env.fog_light_color = Color(0.09, 0.075, 0.06)
	env.fog_density = 0.06
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()         # the work lamp, warm, from the front left
	key.light_color = Color(1.0, 0.86, 0.66)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()         # the open door behind, cool
	rim.light_color = Color(0.6, 0.72, 0.95)
	rim.light_energy = 0.55
	rim.rotation_degrees = Vector3(-20.0, 150.0, 0.0)
	vp.add_child(rim)
	var floor := MeshInstance3D.new()           # oily concrete
	var pm := PlaneMesh.new()
	pm.size = Vector2(80.0, 80.0)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.27, 0.25, 0.22)
	fm.roughness = 0.85
	floor.material_override = fm
	vp.add_child(floor)
	var cam := Camera3D.new()
	cam.fov = 27.0
	cam.position = Vector3(-5.6, 2.6, -5.8)
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.5, 0.0), Vector3.UP)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	_build_car()
	if FOCUS.has(focus):
		var f: Array = FOCUS[focus]
		# A short dolly in from a little further out, so the eye follows the move to the part.
		var to: Vector3 = f[0]
		var at: Vector3 = f[1]
		cam.position = to + (to - at).normalized() * 1.2
		cam.look_at(at, Vector3.UP)
		_pivot.position.y = float(f[2])
		var tw := cam.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(k: float):
			cam.position = (to + (to - at).normalized() * 1.2).lerp(to, k)
			cam.look_at(at, Vector3.UP), 0.0, 1.0, 0.45)


func _build_car() -> void:
	var info: Dictionary = Game.CARS.get(Game.current_car, Game.CARS.hero_coupe)
	_car = BBVehicle.new()
	_car.name = "RampCar"
	_car.tuning = Game.build_tuning()
	_car.set_meta("brand_tints", Game.brand_tints())
	_car.body_color = info.colour
	_car.model_kind = info.model
	_OPALA.mark(_car, Game.current_car)
	_car.team = 0
	_pivot.add_child(_car)
	for a in _car.find_children("*", "CarAudio", true, false):
		a.queue_free()                          # a parked car on the ramp makes no engine noise
	_car.freeze = true
	_car.set_physics_process(false)
	_car.teleport(Transform3D(Basis(), Vector3.UP * _car.tuning.com_height))
	Game.apply_to_vehicle(_car)
	VanityArt.dress(_car)
	var ws := WeaponSystem.new()
	ws.name = "Weapons"
	_car.add_child(ws)
	ws.setup(_car, Game.weapons_fitted)
	ws.set_process(false)
	ws.set_physics_process(false)


func _fit() -> void:
	var root := get_tree().root
	var vis := root.get_visible_rect().size.y
	var k := 1.0 if vis <= 0.0 else maxf(0.25, float(root.size.y) / vis)
	_vp.size = Vector2i(maxi(16, int(size.x * k)), maxi(16, int(size.y * k)))


func _process(delta: float) -> void:
	if _pivot and not FOCUS.has(focus):
		_pivot.rotate_y(deg_to_rad(SPIN_DEG_S) * delta)
