extends RefCounted
## Traffic moods (AI plan phase 2, 2026-12-10). Civilian drivers hear the stimulus bus
## (mission/stimuli.gd) and react in character instead of cruising through a gunfight:
##
##   alert    heard trouble further off: slows to about half speed, maybe a honk
##   panic    trouble close by. Behind them: floor it away. Ahead of them: brake hard and pull to
##            the kerb, and some then get out and run (abandon)
##   abandon  the driver has bailed (Mayhem.bail): the car sits where it stopped, engine off
##   furious  rammed by the player: one in five drivers (never a bus or truck) chases them down,
##            leaning on the horn, and shoves back for 12-20 s (canon: "Motorista revoltado"
##            grudge, approved 2026-12-10). It never shoots and gives up beyond 130 m.
##   yield    (corridors) the player closing fast from behind: most drivers move over a lane;
##            the stubborn ones stay put and honk
##
## Civilian hits still cost the player nothing (R-rated street life with no fines, approved
## 2026-12-10). The bus is the only input, so phase 3's enemy hearing reads the same posts.
## Owned by Traffic / ZoneTraffic. Preloaded (no class_name): see the grey-screen rule.

const _STIM := preload("res://mission/stimuli.gd")
const _MAYHEM := preload("res://combat/mayhem.gd")

const ALERT_S := Vector2(4.0, 8.0)
const PANIC_S := Vector2(5.0, 9.0)
const FURY_S := Vector2(12.0, 20.0)
const PANIC_SHARE := 0.55          ## inside this fraction of a stimulus radius, drivers panic
var abandon_p := 0.3              ## chance a stopped panicking driver gets out (blast: x1.8)
var fury_p := 0.2                 ## chance a rammed driver comes after the player
const FURY_GIVE_UP := 130.0
const YIELD_P := 0.7               ## share of drivers who move over for the player
const YIELD_REACH := 38.0
const HONK_GAP := 1.2              ## seconds between one car's honks

var traffic: Node                  ## Traffic or ZoneTraffic
var zone := false
var _m := {}                       ## BBVehicle -> {m, t, threat, ahead, stop_t, honk_t, kerb}
var _hooked := {}
var _yield_cd := {}
var _rng := RandomNumberGenerator.new()
var _now := 0.0                    ## game seconds (honk gaps follow slow-mo and fixed-fps tests)

## Tallies for tests and the AI trace.
var alerted := 0
var panicked := 0
var abandoned := 0
var furious := 0
var yielded := 0
var honks := 0


func _init(t: Node, is_zone: bool) -> void:
	traffic = t
	zone = is_zone
	_rng.randomize()


func mood_of(car: BBVehicle) -> String:
	return str((_m[car] as Dictionary).get("m", "")) if _m.has(car) else ""


func counts() -> Dictionary:
	return {"alert": alerted, "panic": panicked, "abandon": abandoned, "furious": furious,
		"yield": yielded, "honk": honks}


func forget(car: BBVehicle) -> void:
	_m.erase(car)
	_hooked.erase(car)
	_yield_cd.erase(car)


## Stimulus bus listener.
func hear(kind: String, pos: Vector3, r: float, source: Node) -> void:
	if kind == "horn":
		return
	for car: BBVehicle in traffic.cars:
		if car == source or car.is_wrecked or not is_instance_valid(car):
			continue
		var d := car.global_position.distance_to(pos)
		if d > r:
			continue
		var cur := mood_of(car)
		if cur in ["abandon", "furious"]:
			continue
		var close := d < r * PANIC_SHARE or (kind in ["blast", "wreck"] and d < r * 0.75)
		if close and kind != "siren":
			_mood(car, "panic", pos, _rng.randf_range(PANIC_S.x, PANIC_S.y))
			if _rng.randf() < 0.6:
				_honk(car, true)
		elif cur == "":
			_mood(car, "alert", pos, _rng.randf_range(ALERT_S.x, ALERT_S.y))
			if _rng.randf() < 0.25:
				_honk(car, false)


func _mood(car: BBVehicle, m: String, threat: Vector3, t: float) -> void:
	var was := mood_of(car)
	var e: Dictionary = _m.get(car, {"honk_t": 0.0})
	e.m = m
	e.t = maxf(t, float(e.get("t", 0.0)) if was == m else 0.0)
	e.threat = threat
	var fwd := -car.global_transform.basis.z
	e.ahead = (threat - car.global_position).dot(fwd) > -4.0
	e.stop_t = 0.0
	e.rolled = false
	_m[car] = e
	if was != m:
		match m:
			"alert": alerted += 1
			"panic": panicked += 1
			"furious": furious += 1


func _honk(car: BBVehicle, long: bool) -> void:
	var e: Dictionary = _m.get(car, {})
	if _now - float(e.get("honk_at", -99.0)) < HONK_GAP:
		return
	e["honk_at"] = _now
	_m[car] = e
	var name := "bus_horn" if car.model_kind in ["bus", "truck"] else ("car_horn_long" if long else "car_horn")
	Sfx.at(name, car.global_position, 0.0, 0.04)
	_STIM.post("horn", car.global_position, -1.0, car)
	honks += 1


## Hook rams: a driver the player rams may come after them.
func _hook(car: BBVehicle) -> void:
	if _hooked.has(car):
		return
	_hooked[car] = true
	car.hit_taken.connect(_on_hit.bind(car))


func _on_hit(amount: float, _facing: String, attacker: Node, car: BBVehicle) -> void:
	if not is_instance_valid(car) or car.is_wrecked or amount < 4.0 or not car.last_hit_crash:
		return
	if attacker == null or not Feel.is_player(attacker) or car.model_kind in ["bus", "truck"]:
		return
	var cur := mood_of(car)
	if cur in ["abandon", "furious"] or _m.get(car, {}).get("grudge_rolled", false):
		return
	var e: Dictionary = _m.get(car, {"honk_t": 0.0})
	e["grudge_rolled"] = true
	_m[car] = e
	if _rng.randf() >= fury_p or car.chassis_hp <= 0.0:
		_mood(car, "panic", (attacker as Node3D).global_position, _rng.randf_range(PANIC_S.x, PANIC_S.y))
		return
	_mood(car, "furious", (attacker as Node3D).global_position, _rng.randf_range(FURY_S.x, FURY_S.y))
	var d: AIDriver = traffic.drivers.get(car)
	if d:
		d.mode = "pursue"
		d.target = attacker as BBVehicle
		d.ram = true
		d.avoid_traffic = true
		d.top_kmh = float(traffic.base_kmh.get(car, 70.0)) + 45.0
	_honk(car, true)
	_announce(car)


const FURY_BARKS := [
	["Juca", "Ih, esse aí ficou puto! Tá vindo atrás de você."],
	["Juca", "O motorista que você amassou tá na sua cola!"],
	["Juca", "Olha o retrovisor: civil revoltado vindo pra cima!"],
]
var _bark_at := -99.0

## Make a driver turning on the player readable: headlights flash, the HUD marks the car (red
## chevron with "!"), and Juca calls it on the radio (at most every 20 s).
func _announce(car: BBVehicle) -> void:
	car.set_lights(true)
	var tw := car.create_tween()
	for i in 2:
		tw.tween_callback(func(): if is_instance_valid(car): car.set_lights(false)).set_delay(0.16)
		tw.tween_callback(func(): if is_instance_valid(car): car.set_lights(true)).set_delay(0.16)
	var run: Node = traffic.get("run")
	if run == null:
		return
	tw.tween_callback(func(): if is_instance_valid(car) and run.has_method("lights_on"): car.set_lights(run.lights_on()))
	if _now - _bark_at < 20.0:
		return
	_bark_at = _now
	var hud: Node = run.get("hud")
	if hud and hud.has_method("radio"):
		var b: Array = FURY_BARKS[_rng.randi() % FURY_BARKS.size()]
		hud.radio(b[0], b[1])


## Every 0.1 s from the owner: timers, hooks, expiry.
func tick(dt: float) -> void:
	_now += dt
	for car: BBVehicle in traffic.cars:
		if is_instance_valid(car) and not car.is_wrecked:
			_hook(car)
	for car in _m.keys():
		if not is_instance_valid(car) or car.is_wrecked:
			_m.erase(car)
			continue
		var e: Dictionary = _m[car]
		if not e.has("m"):
			continue
		if e.m == "abandon":
			continue
		e.t = float(e.t) - dt
		if e.m == "furious":
			var p: Node3D = traffic.run.player if traffic.run else null
			if p == null or not is_instance_valid(p) or car.global_position.distance_to(p.global_position) > FURY_GIVE_UP:
				e.t = 0.0
			else:
				e["next_honk"] = float(e.get("next_honk", 1.5)) - dt
				if float(e.next_honk) <= 0.0:
					e.next_honk = _rng.randf_range(1.4, 3.0)
					_honk(car, _rng.randf() < 0.5)
		if float(e.t) <= 0.0:
			_calm(car)
	for car in _yield_cd.keys():
		_yield_cd[car] = float(_yield_cd[car]) - dt
		if float(_yield_cd[car]) <= 0.0:
			_yield_cd.erase(car)


func _calm(car: BBVehicle) -> void:
	var e: Dictionary = _m[car]
	var was: String = e.m
	e.erase("m")
	var d: AIDriver = traffic.drivers.get(car)
	if d == null:
		return
	if was == "furious":
		d.mode = "cruise"
		d.target = null
		d.ram = true
		d.avoid_traffic = zone
		d.top_kmh = 175.0
	d.cruise_kmh = float(traffic.base_kmh.get(car, 60.0)) * (0.7 if zone else 1.0)


## Corridor traffic, before the usual following logic. True = the mood drives this car now and
## the following logic must leave it alone.
func steer(car: BBVehicle, d: AIDriver, me: Array, info: Array) -> bool:
	var e: Dictionary = _m.get(car, {})
	var m: String = e.get("m", "")
	match m:
		"abandon":
			d.cruise_kmh = 0.0
			return true
		"furious":
			return true
		"panic":
			if e.ahead:
				_pull_over(car, d, e)
				return true
			return false
	if m == "" and not zone and not me.is_empty():
		_maybe_yield(car, d, me, info)
	return false


## The speed the following logic should aim for.
func want(car: BBVehicle, base: float) -> float:
	match mood_of(car):
		"alert":
			return base * 0.55
		"panic":
			return base + 35.0
	return base


## Zone traffic: route driving stays AIDriver's; moods only set the speed (and pull-overs).
func drive_zone(car: BBVehicle, d: AIDriver) -> void:
	var e: Dictionary = _m.get(car, {})
	var m: String = e.get("m", "")
	var base: float = float(traffic.base_kmh.get(car, 50.0)) * 0.7
	match m:
		"abandon":
			d.cruise_kmh = 0.0
		"furious":
			pass
		"panic":
			if e.ahead:
				_pull_over(car, d, e)
			else:
				d.cruise_kmh = base + 30.0
		"alert":
			d.cruise_kmh = base * 0.55


## Brake to a stop at the kerb; once stopped, some drivers get out and run.
func _pull_over(car: BBVehicle, d: AIDriver, e: Dictionary) -> void:
	d.cruise_kmh = 0.0
	if not zone:
		var side := signf(d.lane) if d.lane != 0.0 else 1.0
		var outer := d.lane
		for l in District.LANES:
			if signf(l) == side and absf(l) > absf(outer):
				outer = l
		d.lane = outer
		e["kerb"] = side
	if car.speed < 2.0:
		e.stop_t = float(e.stop_t) + 0.1
		if float(e.stop_t) > 0.8 and not e.rolled:
			e.rolled = true
			var p := abandon_p * (1.8 if (e.threat as Vector3).distance_to(car.global_position) < 30.0 else 1.0)
			if _rng.randf() < p:
				var kerb := float(e.get("kerb", 0.0))
				# The kerb in world terms: lanes are signed to the road's right (District lateral).
				var to_right := 1.0 if kerb >= 0.0 else -1.0
				if _MAYHEM.bail(car, to_right if not zone else 0.0):
					e.m = "abandon"
					car.set_meta("abandoned", true)
					abandoned += 1


## The player closing fast in this lane from behind: move over, or honk if stubborn.
func _maybe_yield(car: BBVehicle, d: AIDriver, me: Array, info: Array) -> void:
	if _yield_cd.has(car) or traffic.run == null:
		return
	var p: BBVehicle = traffic.run.player
	if p == null or not is_instance_valid(p):
		return
	var pi: Array = []
	for i in info:
		if i[0] == p:
			pi = i
			break
	if pi.is_empty():
		return
	var behind: float = me[1] - pi[1]
	if behind < 4.0 or behind > YIELD_REACH or absf(pi[2] - me[2]) > 2.4 or pi[3] < me[3] + 4.0:
		return
	_yield_cd[car] = 4.0
	if hash(car.get_instance_id() * 13) % 100 < int(YIELD_P * 100.0):
		var other: float = traffic._free_lane(me, d.lane, info)
		if other != d.lane:
			d.lane = other
			yielded += 1
	elif behind < 20.0:
		_honk(car, false)
