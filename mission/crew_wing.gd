extends Node
## Crew wingmen (Mission Builder Manual > "Crew wingmen (Equipe)", 2026-12-08).
## The oficina crew drives with Juca in chosen jobs: they follow, pick fights with whoever is on
## Juca, call out on the radio with a face (comm box), get into trouble and need saving, go down,
## get back up if you keep the hostiles off them, or get grabbed by the Major's men.
## Wingman feel only (comms with a face, "tira esse cara de mim", friends you protect while you
## fight); never another game's names or assets.
##
## A job opts in with MissionDef.crew = [{id, marker | offset+lane, on_down, script}]. Dials per crew
## member are in data/crew/crew.json. Barks are radio beats in data/story/equipe/
## (on: job_event * crew_<id>_<bark>); FALLBACK below is used when a beat is missing.
##
## Story rules (Story Bible, 2026-12-08): flags preso_<id> (captured) and morto_<id> (dead) live in
## Game.story. Before the chapter 3 jailbreak (flag JAILBREAK_FLAG) a grabbed wingman is captured,
## never killed; after it, story jobs are lethal. Captured or dead crew don't join jobs.
## Loaded with preload (no class_name): runtime code must not depend on the editor's class cache.

const ROSTER := "res://data/crew/crew.json"
const JAILBREAK_FLAG := "grande_fuga_feita"
const DOWN_AT := 0.15            ## chassis fraction where a crew car stalls instead of wrecking
const REVIVE_S := 12.0           ## seconds with no hostile near before a downed car gets going
const REVIVE_AT := 35.0          ## chassis % after getting going
const GRAB_S := 8.0              ## seconds a hostile sits beside a downed car (Juca away) to grab the driver
const GRAB_R := 11.0
const CLEAR_R := 24.0            ## hostiles closer than this hold the revive clock
const GUARD_R := 35.0            ## Juca this close to the downed car: no grab
const TROUBLE_S := 15.0
const LEASH_M := 70.0            ## further than this from Juca: break off and regroup
const JUCA_RANGE := 110.0        ## only fight hostiles this close to Juca (the fight is where he is)
const ENGAGE_M := 85.0
const BARK_GAP := 6.0
const AGGRO_EVERY := Vector2(7.0, 11.0)
const CREW_COL := Color(0.35, 0.85, 0.55)
const TROUBLE_COL := Color(1.0, 0.62, 0.12)
const DOWN_COL := Color(0.95, 0.2, 0.12)

## Placeholder barks (Daniel writes the script; data/story/equipe/ overrides these). {n} = crew name.
const FALLBACK := {
	"hello": ["Tô na tua cola, Juca. Bora."],
	"attack": ["Esse é meu!", "Deixa comigo!", "Vou pelo lado!"],
	"kill": ["Peguei um!", "Mais um pro ferro-velho!", "Esse não levanta!"],
	"trouble": ["Juca! Tem um na minha cola!", "Tira esse cara de mim!", "Tão me furando aqui!"],
	"saved": ["Valeu, Juca! Te devo uma.", "Ufa! Na hora certa!"],
	"down": ["Motor morreu! Juca, me cobre!", "Tô parada! Segura eles longe!"],
	"revived": ["Pegou no tranco! Voltei!", "Tô de pé, bora!"],
	"grabbed": ["Juca! Me tiraram do carro! JUCA!"],
	"out": ["Pulei fora antes do fogo. Tô inteira, mas tô fora."],
	"player_hurt": ["Juca, tão te furando!", "Cuidado, tem um atrás de você!"],
	"praise": ["Isso, laranjinha!", "Belo tiro!", "O Chico ia gostar dessa."],
	"win": ["Acabou. Vamo embora antes que chegue mais."],
	"bait": ["Ei, vocês! Aqui, ó! Vem pegar a caçamba!"],
	"hurry": ["Aguenta, Juca! Tô ouvindo o motor do Ademar!"],
}
const URGENT := ["trouble", "down", "grabbed", "out", "saved", "revived"]

var run: Node                    ## RunController
var members: Array = []          ## one Dictionary per crew car (see _spawn)
var layer: CanvasLayer
var canvas: Control
var t := 0.0
var _comm := {}                  ## {who, text, life, col, tex, urgent}
var _comm_q: Array = []
var _bark_next := 0.0
var _events := {}
var _seen_wrecks := {}
var _player_hp := []             ## [[t, health]] for the player_hurt bark
var stats := {"troubles": 0, "saves": 0, "downs": 0, "revives": 0, "grabs": 0, "kills": 0, "barks": 0}   ## tests read it
var _rng := RandomNumberGenerator.new()
static var _roster := {}


static func roster() -> Dictionary:
	if _roster.is_empty():
		var f := FileAccess.open(ROSTER, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_roster = d
	return _roster


## Can this crew member ride in a job now? (not captured, not dead)
static func available(id: String) -> bool:
	return not Story.flag("preso_" + id) and not Story.flag("morto_" + id)


func setup(r: Node) -> void:
	run = r
	_rng.randomize()
	name = "CrewWing"
	for spec in run.def.crew:
		var id := str(spec.get("id", ""))
		if id == "" or not roster().has(id) or not available(id):
			continue
		if id == "chico" and not Story.flag("chico_livre"):
			continue                     # Story Bible rule 4: Chico never rides before ponte_gaviao
		_spawn(spec)
	layer = CanvasLayer.new()
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw)
	layer.add_child(canvas)


func _spawn(spec: Dictionary) -> void:
	var id := str(spec.id)
	var rs: Dictionary = roster()[id]
	var v := BBVehicle.new()
	var tune: VehicleTuning
	if str(rs.get("body", "")) != "":
		tune = Traffic.scaled_tuning(Traffic.KINDS[rs.body], float(rs.get("torque", 1.0)))
	else:
		tune = load("res://data/tuning/hero_coupe.tres").duplicate(true)
		tune.peak_torque *= float(rs.get("torque", 1.0))
	v.tuning = tune
	v.model_kind = str(rs.get("model", "sedan"))
	var c: Array = rs.get("colour", [0.8, 0.8, 0.8])
	v.body_color = Color(c[0], c[1], c[2])
	v.team = 0                                   # Juca's side: no friendly fire either way
	v.armour_hp = float(rs.get("armour", 80.0))
	v.chassis_hp = float(rs.get("chassis", 150.0))
	v.name = "Crew_" + id
	v.set_meta("driver_id", id)                  # the seated driver is the crew member (occupants.gd)
	v.set_meta("crew", id)
	run.add_child(v)
	v.teleport(_spawn_frame(spec))
	var a := AIDriver.new()
	a.vehicle = v
	a.district = run.district
	a.nav = run.zone
	a.mode = "escort"
	a.protect = run.player
	a.target = null
	a.lane = float(spec.get("lane", -1.75))
	a.top_kmh = float(rs.get("top_kmh", 160.0))
	a.cruise_kmh = 90.0
	a.aggression = maxf(0.05, float(rs.get("aggression", 1.0)))
	a.tactic = str(rs.get("tactic", "flank"))
	a.can_shoot = float(rs.get("dmg", 0.6)) > 0.0
	a.corner_grip = 0.84
	a.name = "CrewAI_" + id
	run.add_child(a)
	var loadout: Array = rs.get("weapons", [])
	if not loadout.is_empty():
		var ws := WeaponSystem.new()
		run.player_safe_add(v, ws)
		ws.setup(v, loadout)
		ws.damage_mult = float(rs.get("dmg", 0.6))
		a.weapons = ws
	v.set_lights(run.lights_on())
	var m := {"id": id, "name": str(rs.get("name", id)), "tag": str(rs.get("tag", id.to_upper())), "car": v, "ai": a,
		"spec": spec, "rs": rs, "state": "form", "hits": [], "trouble_by": null, "trouble_t": 0.0,
		"clear_t": 0.0, "grab_t": 0.0, "grabbers": [], "aggro_t": _rng.randf_range(AGGRO_EVERY.x, AGGRO_EVERY.y),
		"script": (spec.get("script", []) as Array).duplicate(true), "act": {}, "act_t": 0.0, "kills": 0, "saves": 0,
		"tex": Story.portrait(str(rs.get("name", id))), "col": Story.speaker_colour(str(rs.get("name", id)))}
	members.append(m)
	run.ai[v] = a
	run.roles[v] = "crew"
	v.hit_taken.connect(_on_hit.bind(m))
	v.destroyed.connect(_on_wrecked.bind(m))


## Where a crew car starts: its marker in a zone, or offset/lane on a corridor, else just behind Juca.
func _spawn_frame(spec: Dictionary) -> Transform3D:
	if run.zone and spec.has("marker") and run.zone.zdef.markers.has(String(spec.marker)):
		return run.zone.marker_frame(String(spec.marker))
	if run.zone == null and spec.has("offset"):
		var lane := float(spec.get("lane", -1.75))
		return run.district.frame_at(float(spec.offset), run.district.steer_clear(float(spec.offset), lane), 0.9)
	var p: Transform3D = run.player.global_transform
	var back := Vector3(float(spec.get("side", -3.4)), 0.0, float(spec.get("behind", 11.0)))
	var xf := p.translated_local(back)
	xf.origin.y = p.origin.y + 0.4
	return xf


func alive() -> Array:
	return members.filter(func(m): return m.state in ["form", "attack", "trouble", "down", "script"] and is_instance_valid(m.car))


# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	if run == null or run.player == null or not is_instance_valid(run.player):
		return
	t += delta
	_scan_events()
	_scan_wrecks()
	_scan_player(delta)
	for m in members:
		if not is_instance_valid(m.car) or not m.state in ["form", "attack", "trouble", "down", "script"]:
			continue
		var a: AIDriver = m.ai
		if run.state == "countdown":
			a.hold = true
			continue
		if m.state == "down":
			_tick_down(m, delta)
			continue
		a.hold = false
		if m.car.health_fraction() * 100.0 <= DOWN_AT * 100.0:
			_go_down(m)
			continue
		if not m.act.is_empty():
			_tick_act(m, delta)
		else:
			_pick_target(m)
		_tick_trouble(m, delta)
		_tick_aggro(m, delta)


func _process(delta: float) -> void:
	if not _comm.is_empty():
		_comm.life -= delta
		if _comm.life <= 0.0:
			_comm = {}
	if _comm.is_empty() and not _comm_q.is_empty():
		_comm = _comm_q.pop_front()
	if canvas:
		canvas.queue_redraw()


func _hostiles() -> Array:
	var out: Array = []
	for e in run.enemies:
		if is_instance_valid(e) and not e.is_wrecked and e.team in [1, 2] and not run.roles.get(e, "") in ["lead", "patrol"]:
			out.append(e)
	return out


## Ataque: whoever is closest to Juca and coming for him first, then whoever is on this car,
## then the nearest; nothing within reach = Formação (follow Juca).
func _pick_target(m: Dictionary) -> void:
	var a: AIDriver = m.ai
	var car: BBVehicle = m.car
	var best: BBVehicle = null
	var best_score := INF
	var reach := ENGAGE_M * maxf(a.aggression, 0.05)
	var leashed: bool = car.global_position.distance_to(run.player.global_position) > LEASH_M
	for e in _hostiles():
		var d: float = car.global_position.distance_to(e.global_position)
		if d > reach or e.global_position.distance_to(run.player.global_position) > JUCA_RANGE:
			continue
		if leashed and m.trouble_by != e:
			continue
		var ea: AIDriver = run.ai.get(e)
		var score := d
		if ea and ea.target == run.player:
			score -= 40.0 + maxf(0.0, 60.0 - e.global_position.distance_to(run.player.global_position))
		elif ea and ea.target == car:
			score -= 30.0
		if m.trouble_by == e:
			score -= 200.0
		# Same brain, ally side (AI plan phase 6): whoever holds an attack turn on Juca is the
		# real threat; the ones waiting in the mirror can wait.
		var br: Node = run.get("brain")
		if br and br.brains.has(e) and br.brains[e].turn and ea and ea.target == run.player:
			score -= 50.0
			var behind: bool = (-run.player.global_transform.basis.z).dot(e.global_position - run.player.global_position) < -4.0
			if behind and e.global_position.distance_to(run.player.global_position) < 40.0 and t > float(m.get("warn_t", 0.0)):
				m["warn_t"] = t + 25.0
				bark(m, "player_hurt")        # call trouble early: one with a turn is on his tail
		if score < best_score:
			best_score = score
			best = e
	if a.aggression <= 0.05:
		best = null                      # non-combat crew (Zezé) only follow
	if m.state == "trouble" and car.global_position.distance_to(run.player.global_position) > 35.0:
		best = null                      # in trouble and alone: run to Juca and bring the attacker with you
	var was: String = m.state
	a.target = best
	a.mode = "escort"
	a.protect = run.player
	a.nav_dest = Vector3.INF
	var gap: float = car.global_position.distance_to(run.player.global_position)
	if best == null and gap > 45.0:
		# Far behind: catch up at speed (escort mode only closes slowly on a fast leader).
		if run.zone:
			a.mode = "cruise"
			a.nav_dest = run.player.global_position
			a.cruise_kmh = clampf(gap * 1.3, 50.0, a.top_kmh)
		elif run.district.offset_of(car.global_position) < run.district.offset_of(run.player.global_position):
			a.mode = "cruise"
			a.cruise_kmh = clampf(absf(run.player.kmh()) + gap * 0.8, 60.0, a.top_kmh)
	if m.state != "trouble":
		m.state = "attack" if best else "form"
	if was == "form" and m.state == "attack" and _rng.randf() < 0.35:
		bark(m, "attack")


## Every so often one hostile near the crew car turns on it: trouble comes on its own.
func _tick_aggro(m: Dictionary, delta: float) -> void:
	m.aggro_t -= delta
	if m.aggro_t > 0.0:
		return
	m.aggro_t = _rng.randf_range(AGGRO_EVERY.x, AGGRO_EVERY.y)
	if m.car.global_position.distance_to(run.player.global_position) > 60.0:
		return                           # trouble is started near Juca, where he can answer it
	var near: Array = []
	for e in _hostiles():
		if e.global_position.distance_to(m.car.global_position) < 80.0 and run.ai.has(e) and run.ai[e].target == run.player and run.roles.get(e, "") != "target":
			near.append(e)
	if near.size() < 2:
		return                           # with one hostile left, it stays on Juca
	var e: BBVehicle = near[_rng.randi() % near.size()]
	run.ai[e].target = m.car


func _on_hit(amount: float, _facing: String, by: Node, m: Dictionary) -> void:
	m.hits.append([t, amount])
	if not m.state in ["form", "attack", "script"] or not (by is BBVehicle) or not is_instance_valid(by):
		return
	if t < float(m.get("calm_until", 0.0)) or not run.ai.has(by) or run.ai[by].target != m.car:
		return                           # only a car that's after this one is trouble, and not again right away
	var sum := 0.0
	for h in m.hits:
		if t - h[0] < 4.0:
			sum += h[1]
	m.hits = m.hits.filter(func(h): return t - h[0] < 4.0)
	if sum >= float(m.rs.get("nerve", 16.0)) or m.car.health_fraction() < 0.5:
		m.state = "trouble"
		stats.troubles += 1
		m.trouble_by = by
		m.trouble_t = TROUBLE_S
		bark(m, "trouble")


## Em apuros: a hostile is on this car. Wreck it (or ram it off) inside the window and the crew
## member thanks you; it ends on its own when the attacker drops away.
func _tick_trouble(m: Dictionary, delta: float) -> void:
	if m.state != "trouble":
		return
	m.trouble_t -= delta
	var e: BBVehicle = m.trouble_by if is_instance_valid(m.trouble_by) else null
	if e == null or e.is_wrecked:
		if e and (Feel.is_player(e.last_attacker) or e.global_position.distance_to(run.player.global_position) < 30.0):
			_saved(m)
		m.state = "form"
		m.trouble_by = null
		m["calm_until"] = t + 10.0
		return
	if m.trouble_t <= 0.0 or e.global_position.distance_to(m.car.global_position) > 120.0:
		m.state = "form"
		m.trouble_by = null
		m["calm_until"] = t + 10.0


func _saved(m: Dictionary) -> void:
	m.saves += 1
	stats.saves += 1
	Story.set_flag("salvou_" + m.id)
	bark(m, "saved")
	if run.hud:
		run.hud.flair("SALVOU %s!" % m.tag)
	if run.director:
		run.director.add_nitro(0.15)


# ---------------------------------------------------------------- down, revive, grabbed

func _go_down(m: Dictionary) -> void:
	m.state = "down"
	stats.downs += 1
	m.clear_t = 0.0
	m.grab_t = 0.0
	m.act = {}
	var car: BBVehicle = m.car
	car.shielded = true                  # stalled and smoking, but it doesn't burn while it's down
	var a: AIDriver = m.ai
	a.hold = true
	a.target = null
	if a.weapons:
		a.weapons.fire_primary = false
	bark(m, "down")
	if run.hud:
		run.hud.callout("%s CAIU!" % m.tag, "Segura os homens longe do carro", false)
	# The two nearest hostiles go for the stalled car.
	var hs := _hostiles()
	hs.sort_custom(func(x, y): return x.global_position.distance_to(car.global_position) < y.global_position.distance_to(car.global_position))
	m.grabbers = []
	for e in hs.slice(0, 2):
		if run.ai.has(e) and e.global_position.distance_to(car.global_position) < 160.0:
			run.ai[e].target = car
			m.grabbers.append(e)


func _tick_down(m: Dictionary, delta: float) -> void:
	var car: BBVehicle = m.car
	var a: AIDriver = m.ai
	a.hold = true
	var near_hostile := false
	var grabbing := false
	for e in _hostiles():
		var d: float = e.global_position.distance_to(car.global_position)
		if d < CLEAR_R:
			near_hostile = true
		if d < GRAB_R and absf(e.kmh()) < 20.0:
			grabbing = true
	var guarded: bool = run.player.global_position.distance_to(car.global_position) < GUARD_R
	if grabbing and not guarded:
		m.grab_t += delta
	else:
		m.grab_t = maxf(0.0, m.grab_t - delta * 0.5)
	if near_hostile:
		m.clear_t = maxf(0.0, m.clear_t - delta * 0.25)
	else:
		m.clear_t += delta
	if m.grab_t >= GRAB_S:
		_grabbed(m)
	elif m.clear_t >= REVIVE_S:
		_revive(m)


func _revive(m: Dictionary) -> void:
	var car: BBVehicle = m.car
	car.shielded = false
	car.condition["chassis"] = maxf(car.condition["chassis"], REVIVE_AT)
	car.update_wear()
	m.state = "form"
	stats.revives += 1
	m.ai.hold = false
	m.hits = []
	_release_grabbers(m)
	bark(m, "revived")


func _release_grabbers(m: Dictionary) -> void:
	for e in m.grabbers:
		if is_instance_valid(e) and run.ai.has(e) and run.ai[e].target == m.car:
			run.ai[e].target = run.player
	m.grabbers = []


## What a grab does: the job's on_down, or "auto" = the Story Bible rule (captured before the
## chapter 3 jailbreak; after it, story jobs kill and side jobs capture).
func outcome(m: Dictionary) -> String:
	var od := str(m.spec.get("on_down", "auto"))
	if od == "auto":
		var story_job: bool = run.def.id in MissionDef.IDS
		od = "die" if Story.flag(JAILBREAK_FLAG) and story_job else "capture"
	return od


func _grabbed(m: Dictionary) -> void:
	var od := outcome(m)
	var car: BBVehicle = m.car
	_release_grabbers(m)
	stats.grabs += 1
	bark(m, "grabbed")
	match od:
		"fail":
			m.state = "grabbed"
			run._end(false, "Levaram %s." % m.name)
		"die":
			m.state = "dead"
			Story.set_flag("morto_" + m.id)
			car.shielded = false
			car.wreck()
			if run.hud:
				run.hud.callout("MATARAM %s" % m.tag, "", false)
		_:
			m.state = "grabbed"
			Story.set_flag("preso_" + m.id)
			if run.hud:
				run.hud.callout("LEVARAM %s!" % m.tag, "Os homens do Major levaram %s" % m.name, false)
			_take_away(m)


## The captured driver is pulled out and the car is left behind, dark.
func _take_away(m: Dictionary) -> void:
	var car: BBVehicle = m.car
	var a: AIDriver = m.ai
	a.hold = true
	car.set_lights(false)
	car.set_meta("driver_id", "")
	car.remove_meta("crew")
	run.roles.erase(car)


func _on_wrecked(_by: Node, m: Dictionary) -> void:
	if m.state in ["dead", "grabbed"]:
		return
	if outcome(m) == "die":
		m.state = "dead"
		Story.set_flag("morto_" + m.id)
		bark(m, "grabbed")
		if run.hud:
			run.hud.callout("PERDEU %s" % m.tag, "", false)
		return
	m.state = "out"
	bark(m, "out")


# ---------------------------------------------------------------- script beats

## Crew script: [{on, do, marker, bark, text, seconds, delay}]. on = a run radio event (start, go,
## half, hurry, crane, win, ...), "t>=N" seconds into the run, or "kills>=N".
func _scan_events() -> void:
	for ev in run._radio_done.keys():
		if not _events.has(ev):
			_events[ev] = t
			for m in members:
				if ev == "win" and m.state in ["form", "attack", "trouble"]:
					bark(m, "win")
	for m in members:
		if not m.state in ["form", "attack", "trouble", "script"]:
			continue
		for s in m.script:
			if s.get("_done", false):
				continue
			if _fires(str(s.get("on", "")), float(s.get("delay", 0.0))):
				s["_done"] = true
				_start_act(m, s)


func _fires(on: String, delay: float) -> bool:
	if on.begins_with("t>="):
		return t >= float(on.substr(3)) + delay
	if on.begins_with("kills>="):
		return run.kills >= int(on.substr(7))
	return _events.has(on) and t - float(_events[on]) >= delay


func _start_act(m: Dictionary, s: Dictionary) -> void:
	var what := str(s.get("do", "say"))
	if s.has("bark") or s.has("text"):
		if s.has("text"):
			_say(m.name, str(s.text), m, true)
		else:
			bark(m, str(s.bark), true)
	if what == "say":
		return
	m.act = s
	m.act_t = float(s.get("seconds", 20.0))
	var a: AIDriver = m.ai
	match what:
		"lead", "split", "hold", "leave":
			var dest := Vector3.INF
			if run.zone and s.has("marker"):
				dest = run.zone.zdef.marker(String(s.marker))
			a.mode = "cruise"
			a.nav_dest = dest
			a.cruise_kmh = float(s.get("kmh", 70.0))
			a.target = null
			m.state = "script"
		"bait":
			for e in _hostiles():
				if e.global_position.distance_to(m.car.global_position) < 110.0 and run.ai.has(e):
					run.ai[e].target = m.car
			m.act = {}
		"rejoin":
			m.act = {}
			m.state = "form"


func _tick_act(m: Dictionary, delta: float) -> void:
	var s: Dictionary = m.act
	var a: AIDriver = m.ai
	m.act_t -= delta
	var what := str(s.get("do", ""))
	var arrived: bool = a.nav_dest != Vector3.INF and m.car.global_position.distance_to(a.nav_dest) < 14.0
	if what == "hold" and arrived:
		a.hold = true
	if what == "leave" and (arrived or m.act_t <= 0.0):
		m.state = "left"
		a.hold = true
		run.roles.erase(m.car)
		m.car.queue_free()
		a.queue_free()
		return
	var done: bool = m.act_t <= 0.0 or (what == "lead" and arrived)
	if what == "split":
		done = false                     # until a rejoin beat
	if done:
		m.act = {}
		a.hold = false
		a.nav_dest = Vector3.INF
		a.mode = "escort"
		m.state = "form"


# ---------------------------------------------------------------- watching the fight

func _scan_wrecks() -> void:
	for e in run.enemies:
		if not is_instance_valid(e) or not e.is_wrecked or _seen_wrecks.has(e):
			continue
		_seen_wrecks[e] = true
		for m in members:
			if is_instance_valid(m.car) and e.last_attacker == m.car:
				m.kills += 1
				stats.kills += 1
				bark(m, "kill")
				break
		if Feel.is_player(e.last_attacker) and _rng.randf() < 0.3:
			var live := alive().filter(func(m): return m.state in ["form", "attack"])
			if not live.is_empty():
				bark(live[_rng.randi() % live.size()], "praise")


func _scan_player(_delta: float) -> void:
	var hp: float = run.player.health_fraction()
	_player_hp.append([t, hp])
	while _player_hp.size() > 0 and t - _player_hp[0][0] > 4.0:
		_player_hp.pop_front()
	if _player_hp.size() > 1 and _player_hp[0][1] - hp > 0.18:
		_player_hp.clear()
		var live := alive().filter(func(m): return m.state in ["form", "attack"])
		if not live.is_empty():
			bark(live[0], "player_hurt")


# ---------------------------------------------------------------- comms

## A bark: one line from the roteiro's beats for this crew member and moment (a random one when
## several exist), else the placeholder table. Rate-limited, except the urgent ones.
func bark(m: Dictionary, key: String, force := false) -> void:
	var urgent := force or key in URGENT
	if not urgent and t < _bark_next:
		return
	var trig := "job_event:%s:crew_%s_%s" % [run.def.id, m.id, key]
	var beats: Array = Story.pick(trig, ["radio"])
	var who: String = m.name
	var text := ""
	if not beats.is_empty():
		var b: Dictionary = beats[_rng.randi() % beats.size()]
		for st in b.steps:
			if st.op == "line":
				who = Story.display_name(str(st.who))
				text = str(st.text)
				break
	if text == "":
		var lines: Array = FALLBACK.get(key, [])
		if lines.is_empty():
			return
		text = str(lines[_rng.randi() % lines.size()])
	_say(who, text, m, urgent)


func _say(who: String, text: String, m: Dictionary, urgent: bool) -> void:
	stats.barks += 1
	if OS.has_feature("editor") == false and DisplayServer.get_name() == "headless":
		print("   [crew] %s: %s" % [who, text])
	_bark_next = t + BARK_GAP
	var c := {"who": who, "text": text, "life": clampf(text.length() * 0.06, 2.2, 4.5), "col": m.col,
		"tex": Story.portrait(who) if Story.portrait(who) else m.tex, "urgent": urgent, "alarm": m.state in ["trouble", "down", "grabbed", "dead"]}
	if urgent:
		_comm = c
	elif _comm.is_empty():
		_comm = c
	elif _comm_q.size() < 2:
		_comm_q.append(c)
	Sfx.ui("radio_squelch", -10.0)


# ---------------------------------------------------------------- HUD

func _draw() -> void:
	if run == null or run.player == null or run.state == "done":
		return
	var vs := canvas.size
	var k := UIStyle.hud_k()
	var cam: Camera3D = run.cams.current_camera() if run.cams else null
	var cine: bool = run.cams != null and run.cams.in_cinematic()
	var font := UIStyle.font("head")
	var body := UIStyle.font("body")
	# Crew cards under the minimap: face, name, state, chassis.
	var y := 182.0 * k
	for m in members:
		if m.state == "left":
			continue
		_card(Rect2(26 * k, y, 196 * k, 46 * k), m, k, font)
		y += 52 * k
	if not cine and cam:
		for m in alive():
			_marker(cam, vs, k, m, font)
	if not _comm.is_empty():
		_comm_box(vs, k, font, body)


func _state_word(m: Dictionary) -> Array:
	match m.state:
		"trouble":
			return ["EM APUROS", TROUBLE_COL]
		"down":
			return ["ABATIDA" if m.id in ["lia", "sonia", "zeze"] else "ABATIDO", DOWN_COL]
		"grabbed":
			return ["CAPTURADA" if m.id in ["lia", "sonia", "zeze"] else "CAPTURADO", DOWN_COL]
		"dead":
			return ["MORTA" if m.id in ["lia", "sonia", "zeze"] else "MORTO", DOWN_COL]
		"out":
			return ["FORA", Color(0.6, 0.6, 0.6)]
		"attack":
			return ["ATACANDO", CREW_COL]
		"script":
			return ["NO PLANO", CREW_COL]
	return ["NA COLA", CREW_COL]


func _card(r: Rect2, m: Dictionary, k: float, font: Font) -> void:
	var sw := _state_word(m)
	var col: Color = sw[1]
	var pulse := 0.5 + 0.5 * sin(t * 9.0) if m.state in ["trouble", "down"] else 1.0
	canvas.draw_rect(r, Color(0.05, 0.05, 0.06, 0.78))
	canvas.draw_rect(Rect2(r.position, Vector2(4 * k, r.size.y)), Color(col, 0.5 + 0.5 * pulse))
	var face := Rect2(r.position + Vector2(8 * k, 4 * k), Vector2(38 * k, 38 * k))
	if m.tex:
		canvas.draw_texture_rect(m.tex, face, false, Color(1, 1, 1, 0.45) if m.state in ["grabbed", "dead", "out"] else Color.WHITE)
	else:
		canvas.draw_rect(face, Color(m.col, 0.6))
	canvas.draw_rect(face, Color(col, 0.9), false, 1.5 * k)
	var x := face.end.x + 8 * k
	canvas.draw_string(font, Vector2(x, r.position.y + 17 * k), m.tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.TEXT)
	canvas.draw_string(font, Vector2(x, r.position.y + 31 * k), sw[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * k), Color(col, 0.6 + 0.4 * pulse))
	var bar := Rect2(Vector2(x, r.position.y + 36 * k), Vector2(r.end.x - x - 8 * k, 5 * k))
	canvas.draw_rect(bar, Color(0.2, 0.2, 0.22, 0.9))
	var hp: float = m.car.health_fraction() if is_instance_valid(m.car) and m.state != "dead" else 0.0
	if m.state == "down":
		# Two clocks on one bar: green from the left = getting the car going, red from the right =
		# them grabbing the driver. Whichever fills first wins.
		var gw: float = bar.size.x * clampf(m.clear_t / REVIVE_S, 0.0, 1.0)
		var rw: float = bar.size.x * clampf(m.grab_t / GRAB_S, 0.0, 1.0)
		canvas.draw_rect(Rect2(bar.position, Vector2(gw, bar.size.y)), CREW_COL)
		canvas.draw_rect(Rect2(Vector2(bar.end.x - rw, bar.position.y), Vector2(rw, bar.size.y)), DOWN_COL)
	else:
		canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp, 0.0, 1.0), bar.size.y)), col)


func _marker(cam: Camera3D, vs: Vector2, k: float, m: Dictionary, font: Font) -> void:
	var car: BBVehicle = m.car
	var top := car.global_position + Vector3.UP * 3.0
	var d: float = car.global_position.distance_to(run.player.global_position)
	var sw := _state_word(m)
	var col: Color = sw[1]
	var urgent: bool = m.state in ["trouble", "down"]
	var label: String = m.tag if not urgent else "%s: %s" % [m.tag, "SOCORRO!" if m.state == "trouble" else sw[0]]
	var scale: float = run.hud._scale() if run.hud and run.hud.has_method("_scale") else 1.0
	if not cam.is_position_behind(top):
		var p := cam.unproject_position(top) * scale
		if Rect2(Vector2.ZERO, vs).grow(-20.0 * k).has_point(p):
			if d < 9.0 and not urgent:
				return
			var sz := (9.0 if not urgent else 11.0 + 2.0 * sin(t * 10.0)) * k
			canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-sz, -sz * 0.6), p + Vector2(sz, -sz * 0.6), p + Vector2(0, sz * 0.7)]), col)
			var txt := "%s  %d m" % [label, int(d)] if d > 25.0 or urgent else label
			var fs := int(12 * k)
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14 * k
			var tr := Rect2(p + Vector2(-w * 0.5, -sz - 24 * k), Vector2(w, 18 * k))
			canvas.draw_rect(tr, Color(0.06, 0.06, 0.07, 0.8))
			canvas.draw_rect(Rect2(tr.position, Vector2(w, 3 * k)), col)
			canvas.draw_string(font, tr.position + Vector2(0, 14 * k), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, UIStyle.TEXT)
			return
	if not urgent and d < 60.0:
		return
	# Off screen: an arrow on the edge toward the crew car.
	var l := cam.global_transform.basis.inverse() * (car.global_position - cam.global_transform.origin)
	var b := atan2(l.x, -l.z)
	var dir := Vector2(sin(b), -cos(b))
	var p2 := vs * 0.5 + Vector2(dir.x * vs.x * 0.44, dir.y * vs.y * 0.40)
	var s2 := (14.0 if not urgent else 18.0) * k
	var side := Vector2(-dir.y, dir.x)
	canvas.draw_colored_polygon(PackedVector2Array([p2 + dir * s2, p2 - dir * s2 * 0.4 + side * s2 * 0.9, p2 - dir * s2 * 0.4 - side * s2 * 0.9]), col)
	var t2 := "%s %d m" % [label, int(d)]
	var w2 := font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x + 14 * k
	var tr2 := Rect2(p2 - dir * s2 * 2.2 - Vector2(w2 * 0.5, 9 * k), Vector2(w2, 18 * k))
	canvas.draw_rect(tr2, Color(0.06, 0.06, 0.07, 0.8))
	canvas.draw_rect(Rect2(tr2.position, Vector2(w2, 3 * k)), col)
	canvas.draw_string(font, tr2.position + Vector2(0, 14 * k), t2, HORIZONTAL_ALIGNMENT_CENTER, w2, int(12 * k), UIStyle.TEXT)


## The comm box: the crew member's face and line, left of centre, low; urgent calls in red.
func _comm_box(vs: Vector2, k: float, font: Font, body: Font) -> void:
	var a := clampf(_comm.life * 3.0, 0.0, 1.0)
	var w := 380.0 * k
	var h := 76.0 * k
	var r := Rect2(Vector2(26 * k, vs.y * 0.52), Vector2(w, h))
	var edge: Color = DOWN_COL if _comm.alarm else Color(_comm.col)
	canvas.draw_rect(r, Color(0.04, 0.04, 0.05, 0.82 * a))
	canvas.draw_rect(Rect2(r.position, Vector2(w, 3 * k)), Color(edge, a))
	var face := Rect2(r.position + Vector2(8 * k, 9 * k), Vector2(60 * k, 60 * k))
	if _comm.tex:
		canvas.draw_texture_rect(_comm.tex, face, false, Color(1, 1, 1, a))
		# Scan lines: the radio picture.
		for i in range(0, int(face.size.y), int(maxf(3.0 * k, 2.0))):
			canvas.draw_line(face.position + Vector2(0, i), face.position + Vector2(face.size.x, i), Color(0, 0, 0, 0.18 * a), 1.0)
	else:
		canvas.draw_rect(face, Color(Color(_comm.col), 0.5 * a))
	canvas.draw_rect(face, Color(edge, a), false, 2.0 * k)
	var x := face.end.x + 12 * k
	canvas.draw_string(font, Vector2(x, r.position.y + 24 * k), String(_comm.who).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), Color(UIStyle.YELLOW, a))
	canvas.draw_multiline_string(body, Vector2(x, r.position.y + 44 * k), _comm.text, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - 10 * k, int(15 * k), 2, Color(UIStyle.TEXT, a))
