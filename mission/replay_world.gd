extends Node3D
## Film-director replay of the last run (ReplayLog.last): the district rebuilt, every car
## played back as a ghost of its own model, and a director that cuts between chase, roadside,
## bumper, helicopter and orbit shots, jumping to a roadside angle when something explodes.
## Space pause · ← → 5 s · C next shot · Esc back to the workshop.

var data: Dictionary
var district: District
var cam: Camera3D
var ghosts := {}               ## id -> Node3D
var t := 0.0
var t0 := 0.0
var t1 := 0.0
var paused := false
var shot := "chase"
var shot_left := 0.0
var _shot_pos := Vector3.ZERO
var _orbit := 0.0
var _rng := RandomNumberGenerator.new()
var _fired := {}               ## event index -> true
var _overlay: CanvasLayer
var _label: Label
const SHOTS := ["chase", "roadside", "bumper", "heli", "orbit", "roadside", "chase", "low"]


func _ready() -> void:
	data = ReplayLog.last
	_rng.seed = 74
	if data.is_empty() or (data.frames as Array).is_empty():
		_back.call_deferred()
		return
	t0 = data.frames[0].t
	t1 = data.frames[-1].t
	# Start 40 s from the end (or the start), where the action usually is.
	t = maxf(t0, t1 - 40.0)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = Atmosphere.sky_material()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	Atmosphere.apply(env, sun, data.tod, data.get("weather", "clear"))
	if str(data.get("layout", "")) != "":
		var z := Zone.new()                  # a mission zone job: rebuild the zone
		z.zone_id = str(data.layout)
		district = z
	else:
		district = District.new()
	district.district_id = data.district
	add_child(district)
	district.set_night(data.tod == "night")
	for id in data.templates:
		var g: Node3D = (data.templates[id] as Node3D).duplicate()
		g.visible = false
		add_child(g)
		ghosts[id] = g
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 6000.0
	cam.current = true
	add_child(cam)
	_overlay = CanvasLayer.new()
	_overlay.layer = 6
	add_child(_overlay)
	var bars := Control.new()
	bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.draw.connect(func():
		var vs := bars.size
		var h := vs.y * 0.09
		bars.draw_rect(Rect2(0, 0, vs.x, h), Color.BLACK)
		bars.draw_rect(Rect2(0, vs.y - h, vs.x, h), Color.BLACK))
	_overlay.add_child(bars)
	_label = UIStyle.label("", 16, UIStyle.AMBER)
	_label.position = Vector2(24, 12)
	_overlay.add_child(_label)
	var hint := UIStyle.label("REPLAY   ·   Espaço pausa   ·   ← → 5 s   ·   C troca a câmera   ·   Esc volta", 14, UIStyle.DIM)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(24, -36)
	_overlay.add_child(hint)
	Sfx.music("music_perseguicao", -12.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_cut()


func _player_xf() -> Variant:
	return _xf_of(data.player)


## Interpolated transform of one car at the current time, or null when it isn't on the road.
func _xf_of(id: int) -> Variant:
	var fr: Array = data.frames
	var i := _frame_index()
	var a: Dictionary = fr[i]
	var b: Dictionary = fr[mini(i + 1, fr.size() - 1)]
	if not a.cars.has(id):
		return null
	var xa: Transform3D = a.cars[id]
	if not b.cars.has(id) or b.t <= a.t:
		return xa
	var k := clampf((t - a.t) / (b.t - a.t), 0.0, 1.0)
	return xa.interpolate_with(b.cars[id], k)


var _fi := 0
func _frame_index() -> int:
	var fr: Array = data.frames
	_fi = clampi(_fi, 0, fr.size() - 1)
	while _fi < fr.size() - 2 and fr[_fi + 1].t <= t:
		_fi += 1
	while _fi > 0 and fr[_fi].t > t:
		_fi -= 1
	return _fi


func _process(delta: float) -> void:
	if data.is_empty():
		return
	if not paused:
		t += delta
		if t >= t1:
			t = maxf(t0, t1 - 40.0)
			_fired.clear()
			_cut()
	for id in ghosts:
		var xf: Variant = _xf_of(id)
		var g: Node3D = ghosts[id]
		g.visible = xf != null
		if xf != null:
			g.global_transform = xf
			var wt: float = data.wrecked.get(id, INF)
			if t >= wt and not g.has_meta("burnt"):
				g.set_meta("burnt", true)
				for m in g.find_children("*", "MeshInstance3D", true, false):
					(m as MeshInstance3D).material_override = RetroMaterials.solid(Color(0.08, 0.075, 0.07))
				g.add_child(Effects.smoke_column())
	# Explosions replay as they happened; the director cuts to them.
	var evs: Array = data.events
	for i in evs.size():
		var e: Dictionary = evs[i]
		if not _fired.has(i) and t >= e.t and t - e.t < 0.3:
			_fired[i] = true
			Effects.explosion(self, e.pos, e.scale)
	if not paused:
		shot_left -= delta
		if shot_left <= 0.0:
			_cut()
		else:
			_cut_to_action()
	_place_camera(delta)
	_label.text = "REPLAY  %d:%02d  ·  %s" % [int(t - t0) / 60, int(t - t0) % 60, {"chase": "Perseguição", "roadside": "Beira da pista", "bumper": "Para-choque", "heli": "Helicóptero", "orbit": "Volta", "low": "Rente ao chão"}.get(shot, shot)]


## Cut to a roadside angle a moment before something blows up near the player.
func _cut_to_action() -> void:
	var pxf: Variant = _player_xf()
	if pxf == null:
		return
	for i in (data.events as Array).size():
		var e: Dictionary = data.events[i]
		if e.t > t and e.t - t < 0.6 and not _fired.has(-i - 1) and (e.pos as Vector3).distance_to((pxf as Transform3D).origin) < 80.0:
			_fired[-i - 1] = true
			shot = "roadside"
			shot_left = 3.0
			var s := district.offset_of(e.pos)
			_shot_pos = district.point_at(s + 25.0, 9.5 * (1.0 if _rng.randf() < 0.5 else -1.0)) + Vector3.UP * 1.6
			return


func _cut() -> void:
	var i := (SHOTS.find(shot) + 1 + _rng.randi() % 2) % SHOTS.size()
	shot = SHOTS[i]
	shot_left = _rng.randf_range(3.5, 6.0)
	_orbit = _rng.randf() * TAU
	var pxf: Variant = _player_xf()
	if shot == "roadside" and pxf != null:
		var s := district.offset_of((pxf as Transform3D).origin)
		_shot_pos = district.point_at(s + 70.0, 9.5 * (1.0 if _rng.randf() < 0.5 else -1.0)) + Vector3.UP * _rng.randf_range(0.8, 3.0)


func _place_camera(delta: float) -> void:
	var pxf: Variant = _player_xf()
	if pxf == null:
		return
	var p: Transform3D = pxf
	var fwd := -p.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var focus := p.origin + Vector3.UP * 0.8
	match shot:
		"chase":
			var want := p.origin - fwd * 7.5 + Vector3.UP * 2.3
			cam.global_position = cam.global_position.lerp(want, clampf(delta * 5.0, 0.0, 1.0)) if cam.global_position.distance_to(want) < 20.0 else want
			cam.fov = 62.0
		"roadside":
			cam.global_position = _shot_pos
			cam.fov = lerpf(cam.fov, clampf(70.0 - _shot_pos.distance_to(focus) * 0.4, 25.0, 70.0), clampf(delta * 3.0, 0.0, 1.0))
		"bumper":
			cam.global_position = p * Vector3(0.0, -0.05, -2.5)
			cam.fov = 75.0
			cam.global_transform.basis = Basis.looking_at(fwd, Vector3.UP)
			return
		"low":
			cam.global_position = p * Vector3(1.2, -0.3, 1.0)
			cam.fov = 80.0
			cam.global_transform.basis = Basis.looking_at(fwd, Vector3.UP)
			return
		"heli":
			cam.global_position = p.origin - fwd * 26.0 + Vector3.UP * 22.0
			cam.fov = 45.0
		"orbit":
			_orbit += delta * 0.35
			cam.global_position = p.origin + Vector3(cos(_orbit), 0.0, sin(_orbit)) * 9.0 + Vector3.UP * 1.8
			cam.fov = 58.0
	if cam.global_position.distance_to(focus) > 0.5:
		cam.look_at(focus, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_back()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				paused = not paused
			KEY_LEFT:
				t = maxf(t0, t - 5.0)
				_fired.clear()
			KEY_RIGHT:
				t = minf(t1 - 0.1, t + 5.0)
			KEY_C:
				_cut()
	elif event.is_action_pressed("camera_toggle"):
		_cut()


func _back() -> void:
	Sfx.music("music_oficina", -8.0)
	if Game.quick_mode:
		Game.quick_mode = false
		Game.save_path = Game.slot_path(Game.slot)
		Game.reset_new_game()
		Game.load_game()
		get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	else:
		get_tree().change_scene_to_file("res://ui/hub.tscn")
