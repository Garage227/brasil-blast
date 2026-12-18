extends Node
## Threat telegraph (launch review Phase 2, 2026-12-18): nothing hostile arrives unannounced.
## Every mid-run spawn of a car that comes for you goes through incoming():
##   heard first   a siren or an engine moves in from where the car will appear, for `lead` s
##   seen on map   a pulsing ring at the spot on the minimap (pings()), police cones as before
##   told first    a radio warning (the job's "warn_<kind>" line, else a placeholder)
##   out of sight  the car appears only where the camera cannot see it (frustum + line of
##                 sight), pushed further along when the spot has come into view
## Canon: Concept Doc Driver layer (readable threats), feel review "first contact within 20 s"
## (lead stays short: 2-4 s), launch quality review Phase 2 item 11, the package job's patrol
## (mission/cargo_run.gd) as the worked example.
## No class_name: preload("res://mission/telegraph.gd"); RunController owns one as run.telegraph.

const LEAD := 3.0                  ## default seconds between the warning and the car
const PING_HOLD := 2.5             ## the map ring stays this long after the car appears
const MIN_HIDDEN := 55.0           ## never appear closer than this, seen or not
const RADIO_GAP := 14.0            ## seconds between two placeholder warnings
## Placeholder warnings (story text is Daniel's; these only hold the slot, like the radio lines in
## MissionDefs). A job overrides any of them with a radio line under "warn_<kind>".
const PLACEHOLDER := {
	"police": ["Rádio", "Sirene vindo aí. Se liga no mapa."],
	"hunter": ["Rádio", "Tem carro vindo atrás de você!"],
	"block": ["Rádio", "Tão fechando a rua lá na frente."],
	"ambush": ["Rádio", "Os homens do Major tão chegando."],
	"brawler": ["Rádio", "Mais um entrando na briga!"],
}

var run: Node = null
var _pending: Array = []           ## {at, kind, t, spawn, herald, from}
var _pings: Array = []             ## {at, kind, ttl}
var _last_radio := -100.0
var _clock := 0.0
var warned := 0                    ## tests read it


## Announce a car of `kind` ("police", "hunter", "block", "ambush", "brawler") that will appear at
## `at` in `lead` seconds; `spawn` is called with the final Transform3D and returns the car.
## `xf` is the spawn frame; `route` (optional) gives fallback points further from the player.
func incoming(kind: String, xf: Transform3D, spawn: Callable, lead := LEAD, route: Array = []) -> void:
	warned += 1
	var at := xf.origin
	_pings.append({"at": at, "kind": kind, "ttl": lead + PING_HOLD})
	_warn(kind)
	var herald := _herald(kind, at)
	_pending.append({"xf": xf, "kind": kind, "t": lead, "spawn": spawn, "herald": herald, "route": route})


## A threat that is already placed (a parked car waking, a roadblock ahead): ring on the map, the
## warning, and a burst of sound from it, without a spawn.
func announce(kind: String, at: Vector3, sound := true) -> void:
	warned += 1
	_pings.append({"at": at, "kind": kind, "ttl": 3.5})
	_warn(kind)
	if sound:
		var cops := kind == "police" or kind == "block"
		Sfx.at("siren" if cops else "tyre_chirp", at, 6.0)
		if not cops:
			Sfx.at("backfire", at, 4.0)


## Cars announced but not on the road yet (spawners count them against their caps).
func pending_n() -> int:
	return _pending.size()


## Map rings for the HUD: [{pos: Vector3, kind, pulse 0..1}].
func pings() -> Array:
	var out: Array = []
	for p in _pings:
		out.append({"pos": p.at, "kind": p.kind, "pulse": fmod(_clock * 1.6, 1.0)})
	return out


## True when a car at `p` would not be on screen: outside the camera's view, or behind a wall.
func out_of_sight(p: Vector3) -> bool:
	if run == null or run.player == null:
		return true
	if p.distance_to(run.player.global_position) < MIN_HIDDEN:
		return false
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	var top := p + Vector3.UP * 1.2
	if not cam.is_position_in_frustum(top):
		return true
	var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, top, 1)
	var hit := space.intersect_ray(q)
	return not hit.is_empty() and (hit.position as Vector3).distance_to(top) > 3.0


func _process(delta: float) -> void:
	_clock += delta
	for i in range(_pings.size() - 1, -1, -1):
		_pings[i].ttl -= delta
		if _pings[i].ttl <= 0.0:
			_pings.remove_at(i)
	if run == null or run.player == null:
		return
	var pp: Vector3 = run.player.global_position
	for i in range(_pending.size() - 1, -1, -1):
		var p: Dictionary = _pending[i]
		p.t -= delta
		var h: Node3D = p.herald
		if is_instance_valid(h):
			# The sound closes in on you along the line it will come from, never past the spot.
			var to: Vector3 = (p.xf as Transform3D).origin
			h.global_position = h.global_position.lerp(to.lerp(pp, 0.25), clampf(delta * 0.8, 0.0, 1.0))
		if p.t > 0.0:
			continue
		var xf: Transform3D = p.xf
		if not out_of_sight(xf.origin):
			var alt := _hidden_alt(p.route)
			if alt == Transform3D.IDENTITY:
				if p.t > -4.0:
					continue                # wait for it to drop out of view, up to 4 s
			else:
				xf = alt
		_pending.remove_at(i)
		if is_instance_valid(h):
			var tw := h.create_tween()
			tw.tween_interval(1.5)
			tw.tween_callback(h.queue_free)
		if run.state != "running":
			continue
		var car: Variant = p.spawn.call(xf)
		if car is Node3D and is_instance_valid(car):
			for pg in _pings:
				if pg.at == (p.xf as Transform3D).origin:
					pg.at = (car as Node3D).global_position
					pg.ttl = PING_HOLD


func _hidden_alt(route: Array) -> Transform3D:
	for f in route:
		if f is Transform3D and out_of_sight((f as Transform3D).origin):
			return f
	return Transform3D.IDENTITY


func _warn(kind: String) -> void:
	var ev := "warn_" + kind
	if run.def != null and not run.def.radio_for(ev).is_empty():
		run.radio(ev)
		return
	if _clock - _last_radio < RADIO_GAP or not PLACEHOLDER.has(kind):
		return
	_last_radio = _clock
	run.hud.radio(PLACEHOLDER[kind][0], PLACEHOLDER[kind][1])


## The sound that comes before the car: a siren for police, a big engine for everyone else, with a
## horn blast for an ambush. Starts at the spawn spot and drifts in.
func _herald(kind: String, at: Vector3) -> Node3D:
	if run == null:
		return null
	var n := Node3D.new()
	n.name = "Herald_" + kind
	run.add_child(n)
	n.global_position = at
	var a := AudioStreamPlayer3D.new()
	a.bus = &"World"
	a.unit_size = 22.0
	a.max_distance = 420.0
	a.attenuation_filter_cutoff_hz = 3000.0
	if kind == "police":
		a.stream = Sfx.stream("siren")
		a.volume_db = 2.0
	else:
		a.stream = Sfx.stream("v8rec_on_3800")
		a.volume_db = 4.0
		a.pitch_scale = 0.9
	n.add_child(a)
	a.play()
	if kind == "ambush" or kind == "block":
		Sfx.at("car_horn_long", at, 6.0)
	return n
