extends Node
## O Imprevisto: rogue moments (AI plan phase 5, 2026-12-10). Now and then one NPC goes off
## script and does something you didn't see coming.
##
## Rules (approved 2026-12-10): about one every 90-120 s in a normal job, never in the first 20 s,
## one at a time, always telegraphed 1-2 s before (horn, headlight flash, radio bark), never the
## reason a job is lost on its own (no hostile moment while the player's chassis is under 35%, and
## none against a scripted objective car), and always logged (AITrace "rogue" lines).
##
##   kamikaze    a hurt capanga stops caring: flat out at you, horn held, ignores turns (8 s)
##   rendicao    a hostile under 15% with low nerve stops, the driver bails and runs; the car is
##               left whole (salvage)
##   desertor    a convoy escort with low nerve leaves the convoy and drives off
##   briga       two hostiles that hit each other forget you and fight each other (10 s)
##   exibido     a rival just ahead brake-checks you and taunts on the radio
##   onibus      a panicked bus ahead floors it and weaves across the lanes (8 s)
##   vinganca    a hostile you hurt that fell back comes again, named on the radio, grudge full
##   valentao    a man on the pavement pulls a revolver on a hostile car
##
## The Motorista revoltado (a rammed civilian comes after you) lives in traffic_moods.gd.
## Preloaded, no class_name. One per run.

const _STIM := preload("res://mission/stimuli.gd")
const _MAYHEM := preload("res://combat/mayhem.gd")

const GAP := Vector2(90.0, 120.0)
const FIRST := 20.0
const TELEGRAPH := Vector2(1.2, 2.0)
const SAFE_CHASSIS := 35.0

var run: Node
var on := true
var next_t := 0.0
var _pending := {}                     ## {kind, car, other, at}
var _active := []                      ## [{kind, car, other, until}]
var _rng := RandomNumberGenerator.new()
var log: Array = []                    ## [[t, kind]] for tests
var _brawl_hits := {}                  ## hostile -> [other, t]
var _hooked := {}


func _ready() -> void:
	name = "Imprevisto"
	_rng.randomize()
	on = not ("--no-brain" in OS.get_cmdline_user_args()) and bool(Game.settings.get("imprevisto", true))
	next_t = FIRST + _rng.randf_range(GAP.x * 0.5, GAP.y * 0.6)   # the first one comes a little sooner


func _physics_process(delta: float) -> void:
	if not on or run == null or run.get("player") == null or not is_instance_valid(run.player):
		return
	if str(run.get("state")) != "live":
		return
	var t: float = run.t
	_hook_hits()
	_tick_active(t)
	if not _pending.is_empty():
		if t >= float(_pending.at):
			_fire(_pending, t)
			_pending = {}
		return
	if t < maxf(FIRST, next_t) or not _active.is_empty():
		return
	var pick := _choose()
	if pick.is_empty():
		next_t = t + 8.0                  # nothing fits right now: look again soon
		return
	pick.at = t + _rng.randf_range(TELEGRAPH.x, TELEGRAPH.y)
	_telegraph(pick)
	_pending = pick
	next_t = t + _rng.randf_range(GAP.x, GAP.y)


# ------------------------------------------------------------------ choosing

func _hostiles() -> Array:
	var out := []
	for e in run.enemies:
		if is_instance_valid(e) and not e.is_wrecked and e.team != run.player.team and e.team != 4 \
				and not e.has_meta("boss") and not e.has_meta("surrendered") and run.ai.has(e):
			out.append(e)
	return out


func _choose() -> Dictionary:
	var p: BBVehicle = run.player
	var pp := p.global_position
	var safe := float(p.condition.get("chassis", 100.0)) >= SAFE_CHASSIS
	var brain: Node = run.get("brain")
	var deck := []
	for e: BBVehicle in _hostiles():
		var a: AIDriver = run.ai[e]
		var role: String = run.roles.get(e, "")
		var d := e.global_position.distance_to(pp)
		var b: Dictionary = brain.brains.get(e, {}) if brain else {}
		var nerve: float = float(b.get("nerve", 0.5))
		var hp := e.health_fraction()
		if role in ["target", "lead", "racer", "brawler"]:
			continue                      # objective cars stay on script
		if safe and hp < 0.55 and str(b.get("faction", "")) == "capanga" and d < 120.0 and not a.hold:
			deck.append({"kind": "kamikaze", "car": e, "w": 1.0})
		if hp < 0.15 and nerve < 0.6 and role in ["hunter", "police", "escort", "chaser"]:
			deck.append({"kind": "rendicao", "car": e, "w": 2.0})
		if role == "escort" and a.protect != null and nerve < 0.5 and d < 200.0:
			deck.append({"kind": "desertor", "car": e, "w": 0.8})
		if safe and hp < 0.75 and float(b.get("grudge", 0.0)) > 0.2 and d > 110.0 and d < 260.0:
			deck.append({"kind": "vinganca", "car": e, "w": 0.8})
		if role == "rival" and safe:
			var ahead := (-p.global_transform.basis.z).dot(e.global_position - pp)
			if ahead > 6.0 and ahead < 50.0:
				deck.append({"kind": "exibido", "car": e, "w": 1.2})
	for e in _brawl_hits:
		var h: Array = _brawl_hits[e]
		if is_instance_valid(e) and is_instance_valid(h[0]) and not e.is_wrecked and not (h[0] as BBVehicle).is_wrecked and run.t - float(h[1]) < 6.0:
			deck.append({"kind": "briga", "car": e, "other": h[0], "w": 2.5})
	var tr = run.get("traffic")
	if tr and run.get("zone") == null:
		for c: BBVehicle in tr.cars:
			if c.model_kind == "bus" and not c.is_wrecked:
				var rel := c.global_position - pp
				if (-p.global_transform.basis.z).dot(rel) > 50.0 and rel.length() < 220.0:
					deck.append({"kind": "onibus", "car": c, "w": 0.7})
					break
	var cv = run.get("civilians")
	if cv and cv.pedestrian_count() > 0:
		for e: BBVehicle in _hostiles():
			if e.global_position.distance_to(pp) < 90.0 and _ped_near(cv, e.global_position, 22.0) >= 0:
				deck.append({"kind": "valentao", "car": e, "w": 0.6})
				break
	if deck.is_empty():
		return {}
	var total := 0.0
	for c in deck:
		total += float(c.w)
	var r := _rng.randf() * total
	for c in deck:
		r -= float(c.w)
		if r <= 0.0:
			return c
	return deck[deck.size() - 1]


func _ped_near(cv: Node, at: Vector3, r: float) -> int:
	var pos: PackedVector3Array = cv.get("_pos")
	var st: PackedByteArray = cv.get("_state")
	for i in range(0, pos.size(), 3):          # a coarse look is enough
		if st[i] == 0 and pos[i].distance_to(at) < r:
			return i
	return -1


# ------------------------------------------------------------------ telegraph and fire

const BARKS := {
	"kamikaze": ["Capanga", "Esse aí endoidou! Vem pra cima de você!"],
	"rendicao": ["Juca", "Olha lá, o cara largou o carro e saiu correndo!"],
	"desertor": ["Capanga", "Tô fora, não me pagam pra isso!"],
	"briga": ["Juca", "Eles tão se batendo entre eles. Deixa brigar!"],
	"exibido": ["Rival", "Tá devagar aí, carioca? Aprende!"],
	"onibus": ["Juca", "O ônibus perdeu o freio! Sai da frente!"],
	"vinganca": ["Juca", "Aquele que você amassou voltou. E tá puto."],
	"valentao": ["Juca", "Tem um maluco na calçada sacando o trezoitão!"],
}


func _telegraph(m: Dictionary) -> void:
	var car: BBVehicle = m.car
	var b: Array = BARKS.get(m.kind, ["", ""])
	if run.get("hud") and run.hud.has_method("radio"):
		run.hud.radio(b[0], b[1])
	if is_instance_valid(car):
		var horn := "bus_horn" if car.model_kind in ["bus", "truck"] else "car_horn_long"
		if m.kind in ["kamikaze", "onibus", "exibido", "vinganca", "briga"]:
			Sfx.at(horn, car.global_position, 2.0, 0.03)
			_STIM.post("horn", car.global_position, -1.0, car)
		_flash(car)
	_note({"k": "rogue", "phase": "telegraph", "kind": m.kind})


func _flash(car: BBVehicle) -> void:
	car.set_lights(true)
	var tw := create_tween()
	for i in 3:
		tw.tween_callback(func(): if is_instance_valid(car): car.set_lights(false)).set_delay(0.18)
		tw.tween_callback(func(): if is_instance_valid(car): car.set_lights(true)).set_delay(0.18)
	tw.tween_callback(func(): if is_instance_valid(car) and run.has_method("lights_on"): car.set_lights(run.lights_on()))


func _fire(m: Dictionary, t: float) -> void:
	var car: BBVehicle = m.car
	if not is_instance_valid(car) or car.is_wrecked:
		return
	var a: AIDriver = run.ai.get(car) if run.ai.has(car) else null
	var dur := 0.0
	match m.kind:
		"kamikaze":
			dur = 8.0
			_brain_off(car, true)
			a.mode = "pursue"
			a.ram = true
			a.target = run.player
			m.top = a.top_kmh
			a.top_kmh += 25.0
			a.aggression = 1.4
		"rendicao":
			_brain_off(car, true)
			a.mode = "cruise"
			a.cruise_kmh = 0.0
			a.target = null
			a.can_shoot = false
			car.set_meta("surrendered", true)
			var kerb := 1.0 if _rng.randf() < 0.5 else -1.0
			get_tree().create_timer(1.6, false).timeout.connect(func():
				if is_instance_valid(car) and not car.is_wrecked:
					_MAYHEM.bail(car, kerb))
		"desertor":
			_brain_off(car, true)
			a.protect = null
			a.target = null
			a.mode = "cruise"
			a.cruise_kmh = 125.0
			a.lane = District.LANES[0] if run.get("zone") == null else a.lane
			car.set_meta("deserted", true)
		"briga":
			var o: BBVehicle = m.other
			dur = 10.0
			for pair in [[car, o], [o, car]]:
				var x: BBVehicle = pair[0]
				if is_instance_valid(x) and run.ai.has(x):
					_brain_off(x, true)
					var xa: AIDriver = run.ai[x]
					xa.mode = "pursue"
					xa.ram = true
					xa.target = pair[1]
					xa.protect = null
		"exibido":
			dur = 1.4
			m.top = a.top_kmh
			a.top_kmh = maxf(30.0, car.speed * 3.6 * 0.55)
		"onibus":
			dur = 8.0
			var d: AIDriver = run.traffic.drivers.get(car)
			if d:
				m.top = d.cruise_kmh
				car.set_meta("desgovernado", true)
		"vinganca":
			dur = 12.0
			_brain_off(car, true)
			a.mode = "pursue"
			a.ram = true
			a.target = run.player
			a.hold = false
			a.protect = null
			m.top = a.top_kmh
			a.top_kmh += 30.0
			var brain: Node = run.get("brain")
			if brain and brain.brains.has(car):
				brain.brains[car].grudge = 1.0
		"valentao":
			var cv = run.get("civilians")
			var id := _ped_near(cv, car.global_position, 26.0) if cv else -1
			if id >= 0:
				var from: Vector3 = (cv.get("_pos") as PackedVector3Array)[id] + Vector3.UP * 1.4
				for k in 3:
					get_tree().create_timer(0.25 * k, false).timeout.connect(func():
						if is_instance_valid(car) and not car.is_wrecked:
							Sfx.at("smg_shot", from, -2.0, 0.08)
							_STIM.post("gun", from)
							car.apply_hit(3.0, car.global_position + Vector3.UP, null))
	log.append([t, m.kind])
	_note({"k": "rogue", "phase": "go", "kind": m.kind, "id": _trace_id(car)})
	if dur > 0.0:
		m.until = t + dur
		_active.append(m)


func _tick_active(t: float) -> void:
	for m in _active.duplicate():
		var car: BBVehicle = m.car
		var alive := is_instance_valid(car) and not car.is_wrecked
		if alive and m.kind == "onibus":
			var d: AIDriver = run.traffic.drivers.get(car)
			if d:
				d.cruise_kmh = 95.0
				if fmod(t, 1.6) < 0.1:
					d.lane = District.LANES[_rng.randi() % District.LANES.size()]
		if t < float(m.until) and alive:
			continue
		_active.erase(m)
		if not alive:
			continue
		var a: AIDriver = run.ai.get(car) if run.ai.has(car) else null
		match m.kind:
			"kamikaze", "vinganca":
				a.top_kmh = float(m.top)
				a.aggression = 1.0
				_brain_off(car, false)
			"exibido":
				a.top_kmh = float(m.top)
			"briga":
				for x in [car, m.other]:
					if is_instance_valid(x) and run.ai.has(x) and not x.is_wrecked:
						run.ai[x].target = run.player
						_brain_off(x, false)
			"onibus":
				car.remove_meta("desgovernado")


## The brain leaves a car alone while it is off script.
func _brain_off(car: BBVehicle, off: bool) -> void:
	var brain: Node = run.get("brain")
	if brain == null:
		return
	if off:
		car.set_meta("rogue", true)
		brain.brains.erase(car)
	else:
		car.remove_meta("rogue")


func _hook_hits() -> void:
	for e: BBVehicle in _hostiles():
		if not _hooked.has(e):
			_hooked[e] = true
			e.hit_taken.connect(_on_hostile_hit.bind(e))


func _on_hostile_hit(amount: float, _facing: String, attacker: Node, e: BBVehicle) -> void:
	if amount < 2.0 or attacker == null or not (attacker is BBVehicle) or attacker == e:
		return
	var o := attacker as BBVehicle
	if o.team == e.team and o.team != run.player.team and o.team != 4 and run.ai.has(o) and not o.has_meta("boss"):
		_brawl_hits[e] = [o, run.t]


func _note(line: Dictionary) -> void:
	var tr = run.get("ai_trace")
	if tr and tr.has_method("note"):
		tr.note(line)


func _trace_id(car: Node) -> int:
	var tr = run.get("ai_trace")
	return tr._id(car) if tr else -1
