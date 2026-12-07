extends Node3D
## LOOK-DEV SAMPLE: a stretch of empty avenue to photograph the look-dev cars against.
## lookdev/lookdev_render.gd drives the camera through SHOTS.

var tod := "noon"
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var hero: Node3D
var cars: Array[Node3D] = []


func _ready() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm := ShaderMaterial.new()
	gm.shader = load("res://render/retro_tex.gdshader")
	gm.set_shader_parameter("tex", _asphalt())
	gm.set_shader_parameter("metres", Vector2(5, 5))
	ground.material_override = gm
	add_child(ground)
	for z in range(-60, 60, 6):
		var l := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.01, 3.0)
		l.mesh = bm
		l.material_override = RetroMaterials.solid(Color(0.92, 0.88, 0.75))
		l.position = Vector3(-3.4, 0.005, z)
		add_child(l)
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true
	hero = LoftCar.build(CarSpecs.hero_spec())
	add_child(hero)
	cars = [hero]
	var line := [CarSpecs.beetle_spec(), CarSpecs.sedan_spec(), CarSpecs.police_spec()]
	for i in line.size():
		var c := LoftCar.build(line[i])
		c.position = Vector3(-7.0 + i * 0.0, 0, 0)
		add_child(c)
		cars.append(c)
	set_tod(tod)


func set_tod(name: String) -> void:
	tod = name
	var p: Dictionary = Atmosphere.apply(env, sun, name)
	# Explicit ambient: the sky radiance map updates lazily in the compatibility renderer.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (p.sky_top as Color).lerp(p.sky_horizon, 0.5)
	var sky: Color = p.get("sky_top", Color(0.5, 0.6, 0.8))
	var hor: Color = p.get("sky_horizon", Color(0.9, 0.85, 0.7))
	LoftCar.set_env(self, sky, hor, Color(0.12, 0.11, 0.11), 1.2 if name == "night" else 0.0)


## Arrange cars: "hero" alone at the origin, "line" all four side by side, "compare" old vs new.
func layout(kind: String) -> void:
	for c in cars:
		c.visible = kind == "line" or c == hero
	hero.position = Vector3.ZERO
	hero.rotation = Vector3.ZERO
	if kind == "line":
		for i in cars.size():
			cars[i].position = Vector3(-4.5 + i * 3.0, 0, 0)
			cars[i].rotation.y = 0.0
	for n in get_tree().get_nodes_in_group("old_model"):
		n.queue_free()
	if kind == "compare":
		hero.position = Vector3(1.6, 0, 0)
		var old := Node3D.new()
		old.add_to_group("old_model")
		add_child(old)
		old.position = Vector3(-1.6, 0, 0)
		var m := CarModel.build("coupe", CarSpecs.hero_spec().paint, 0.0)
		old.add_child(m)
		for wz in [-1.20, 1.47]:
			for wx in [-0.78, 0.78]:
				var w := MeshInstance3D.new()
				w.mesh = CarModel.wheel_mesh(0.33)
				w.position = Vector3(wx, 0.33, wz)
				old.add_child(w)


func look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.fov = fov
	cam.global_transform = Transform3D(Basis.looking_at((at - from).normalized()), from)


func _asphalt() -> ImageTexture:
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var n := float((x * 73 + y * 151 + (x * y) % 7) % 11) / 10.0
			im.set_pixel(x, y, Color(0.22, 0.21, 0.22).lightened(n * 0.07))
	return ImageTexture.create_from_image(im)
