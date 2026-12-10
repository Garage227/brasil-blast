class_name BossRunner
extends RefCounted

const _BOSS_DEF := preload("res://mission/boss_def.gd")   ## not by class_name: stale class caches
## Runs one boss fight inside a ZoneJob (Mission Builder Manual, approved 2026-12-08).
## Phases by health; the stalk gimmick: lights off, the boss hides in the blocks, shows on the
## radar only when close or after a strike, rams from a side street, then slips away. At the last
## phase he runs for an exit: if he gets out, the job is lost.
## Radio events: boss_hidden, boss_strike, boss_phase2, boss_phase3, boss_escape, boss_weak.
## Other gimmicks (BossDef.gimmick) hunt you in the open and fire a special every every_s:
## boss_drums/boss_volley, boss_call, boss_glare, boss_harpoon/boss_free, boss_slab, boss_pinch,
## boss_twin_down. See BossDef for what each does.

var run: Node                      ## RunController
var job: Node                      ## ZoneJob
var zone: Zone
var bdef: _BOSS_DEF
var boss: BBVehicle
var ai: AIDriver
var phase := 0
var last_seen := Vector3.INF
var visible := false
var _strike_t := 0.0
var _cool_t := 4.0
var _hide_t := 0.0
var _flee_to := ""
var _weak_said := false
var _rng := RandomNumberGenerator.new()
var boss2: BBVehicle = null        ## twins: the brother
var ai2: AIDriver = null
var _g_t := 6.0                    ## countdown to the next special
var _warn_t := -1.0                ## volley: drums before the rockets
var _salvo := 0
var _salvo_cd := 0.0
var _hook_t := 0.0                 ## harpoon: seconds left on the cable
var _cable: MeshInstance3D = null
var _glare: ColorRect = null       ## searchlight: the white-out over the screen
var _beam: SpotLight3D = null
var _drops := 0
var _calls := 0
var _helpers: Dictionary = {}      ## numbers: henchman car -> trick
var _trick_t := 0.0
var _pinch_t := 0.0
var _twin_said := false
var _pass: Dictionary = {}        ## car -> {close, away}: open-hunt passes, not a clinch


func setup(p_run: Node, p_job: Node, p_zone: Zone, p_def: _BOSS_DEF, spawn_marker: String) -> void:
	run = p_run
	job = p_job
	zone = p_zone
	bdef = p_def
	_rng.randomize()
	var xf := zone.marker_frame(spawn_marker)
	boss = run._spawn_enemy(bdef.kind, 0.0, 1.75, "boss", bdef.model, bdef.colour, xf)
	boss.armour_hp = bdef.armour
	boss.chassis_hp = bdef.chassis
	boss.set_meta("boss", bdef.name)
	if boss.team == 3:
		boss.team = 1                     # a rival-model boss is a fighter, not a race rival
	boss.set_lights(false)
	boss.hit_taken.connect(_on_hit)
	ai = run.ai[boss]
	ai.top_kmh = bdef.top_kmh
	ai.can_shoot = true
	ai.ram = true
	ai.tactic = "ram"
	ai.aggression = 1.2
	last_seen = boss.global_position
	_g_t = bdef.every_s * 0.6
	match bdef.gimmick:
		"stalk":
			_hide()
		"twins":
			var o: Dictionary = bdef.opts
			var xf2 := zone.marker_frame(String(o.get("spawn2", spawn_marker)))
			boss2 = run._spawn_enemy(bdef.kind, 0.0, 1.75, "boss", bdef.model, o.get("colour2", Color(0.08, 0.08, 0.09)), xf2)
			boss2.armour_hp = bdef.armour
			boss2.chassis_hp = bdef.chassis
			boss2.set_meta("boss", String(o.get("name2", bdef.name)))
			boss2.team = 1
			boss2.hit_taken.connect(_on_hit2)
			ai2 = run.ai[boss2]
			ai2.top_kmh = bdef.top_kmh
			ai2.can_shoot = true
			ai2.ram = true
			ai2.aggression = 1.2
			boss.set_meta("boss", String(o.get("name1", bdef.name)))
			_hunt(ai)
			_hunt(ai2)
		_:
			boss.set_lights(true)
			_hunt(ai)
			if bdef.gimmick == "searchlight":
				_beam = SpotLight3D.new()
				_beam.light_color = Color(1.0, 0.97, 0.85)
				_beam.light_energy = 9.0
				_beam.spot_range = 80.0
				_beam.spot_angle = 14.0
				_beam.position = Vector3(0, 1.6, -0.6)
				boss.add_child(_beam)
				var cl := CanvasLayer.new()
				cl.layer = 5
				job.add_child(cl)
				_glare = ColorRect.new()
				_glare.color = Color(1.0, 0.98, 0.9, 0.0)
				_glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_glare.set_anchors_preset(Control.PRESET_FULL_RECT)
				cl.add_child(_glare)


func health() -> float:
	var h := clampf(boss.health_fraction(), 0.0, 1.0) if _alive(boss) else 0.0
	if bdef.gimmick == "twins":
		h = (h + (clampf(boss2.health_fraction(), 0.0, 1.0) if _alive(boss2) else 0.0)) * 0.5
	return h


## The fight is won when every boss car is down.
func is_down() -> bool:
	return not _alive(boss) and not _alive(boss2)


func _alive(v: BBVehicle) -> bool:
	return v != null and is_instance_valid(v) and not v.is_wrecked


## The open hunt: lights on, after you.
func _hunt(a: AIDriver) -> void:
	a.target = run.player
	a.aim_mult = 0.85                    # a boss shoots straighter than his men (AI plan phase 6)
	# One pass in three is a PIT at the rear quarter instead of a ram, once it's moving (the same
	# tactic the brain gives the Major's men and the Radio Patrulha).
	if _rng.randf() < 0.33 and a.vehicle and a.vehicle.speed > 12.0 and not a.has_meta("blocking"):
		a.mode = "escort"
		a.protect = null
		a.tactic = "pit"
		a._tac_phase = ""
		a.tac_side = 0.0
		return
	a.mode = "pursue"
	a.tactic = "ram"


func tick(delta: float, pp: Vector3) -> void:
	if bdef.gimmick != "stalk":
		_tick_open(delta, pp)
		return
	if boss == null or not is_instance_valid(boss) or boss.is_wrecked:
		return
	_phases()
	var d := pp.distance_to(boss.global_position)
	visible = d < bdef.see_m or _strike_t > 0.0 or _flee_to != ""
	if visible:
		last_seen = boss.global_position
	if _flee_to != "":
		_tick_flee()
	elif _strike_t > 0.0:
		_strike_t -= delta
		if _strike_t <= 0.0:
			_hide()
	else:
		_cool_t -= delta
		_hide_t -= delta
		if _hide_t <= 0.0:
			_hide()
		if _cool_t <= 0.0 and d < bdef.strike_m:
			_strike()
	job.goal_point = last_seen
	run.objective = "Cace o %s" % bdef.name if _flee_to == "" else "Não deixa o %s fugir!" % bdef.name
	var where := ("%d m" % int(d)) if visible else "sumiu: último sinal a %d m" % int(pp.distance_to(last_seen))
	run.objective_sub = "%s  ·  %d%%  ·  %s" % [where, int(health() * 100.0), job._clock_text()]


## Lights off, wander the blocks away from you.
func _hide() -> void:
	_strike_t = 0.0
	_cool_t = _rng.randf_range(3.0, 6.0)
	_hide_t = _rng.randf_range(8.0, 12.0)
	boss.set_lights(false)
	ai.mode = "cruise"
	ai.cruise_kmh = 70.0
	ai.nav_dest = Vector3.INF            # wander the zone
	run.radio("boss_hidden")


## Lights on full, straight at you.
func _strike() -> void:
	_strike_t = bdef.strike_s
	boss.set_lights(true)
	ai.mode = "pursue"
	ai.target = run.player
	Sfx.at("tyre_chirp", boss.global_position, 0.0, 0.1)
	run.radio("boss_strike")


func _phases() -> void:
	var h := health()
	var m := _main()
	if m == null:
		return
	var mai: AIDriver = run.ai[m]
	while phase + 1 < bdef.phases.size() and h <= float(bdef.phases[phase + 1].get("at", 0.0)):
		phase += 1
		var p: Dictionary = bdef.phases[phase]
		run.radio("boss_phase%d" % (phase + 1))
		for k in int(p.get("crew", 0)):
			_crew(String(p.get("crew_kind", "sedan")), k)
		if p.get("flee", false):
			var exits: Array = zone.zdef.markers_with("x")
			var bp := m.global_position
			exits.sort_custom(func(a, b): return bp.distance_to(zone.zdef.marker(a)) < bp.distance_to(zone.zdef.marker(b)))
			_flee_to = String(exits[0]) if not exits.is_empty() else ""
			if _flee_to != "":
				m.set_lights(true)
				mai.mode = "cruise"
				mai.cruise_kmh = 95.0
				mai.nav_dest = zone.zdef.marker(_flee_to)
				job._beacon(_flee_to, Color(0.95, 0.2, 0.15))


func _tick_flee() -> void:
	var e := zone.zdef.marker(_flee_to)
	var boss := _main()
	if boss == null:
		return
	if Vector2(boss.global_position.x - e.x, boss.global_position.z - e.z).length() < 14.0:
		run.radio("boss_escape")
		run._end(false, "%s escapou pela barreira." % bdef.name)


## His crew: dark cars out of the side streets, away from you.
func _crew(kind: String, k: int) -> void:
	var spots := _crew_spots()
	if spots.is_empty():
		return
	var pp: Vector3 = run.player.global_position
	spots.sort_custom(func(a, b): return pp.distance_to(zone.zdef.marker(a)) > pp.distance_to(zone.zdef.marker(b)))
	var xf := zone.marker_frame(String(spots[k % spots.size()]))
	var e: BBVehicle = run._spawn_enemy(kind, 0.0, 1.75, "brawler", "", bdef.crew_colour, xf)
	run.ai[e].can_shoot = true
	e.set_lights(true)


## The weak point takes extra chassis damage.
func _on_hit(amount: float, facing: String, attacker: Node) -> void:
	_weak_hit(boss, amount, facing, attacker)


func _weak_hit(v: BBVehicle, amount: float, facing: String, attacker: Node) -> void:
	if not _alive(v) or not Feel.is_player(attacker):
		return
	if bdef.gimmick == "searchlight" and facing == "front":
		_beam_hit()
	if bdef.gimmick == "harpoon" and facing == bdef.weak_facing and _hook_t > 0.0:
		_drop_cable()
		run.radio("boss_free")
	var weak := facing == bdef.weak_facing or (bdef.gimmick == "twins" and _twins_apart())
	if not weak:
		return
	var extra := amount * (bdef.weak_mult - 1.0)
	v.condition["chassis"] = maxf(0.0, v.condition["chassis"] - extra / v.chassis_hp * 100.0)
	if not _weak_said:
		_weak_said = true
		run.radio("boss_weak")
	if bdef.gimmick == "numbers":
		# The trunk full of cash: every weak hit spills some, and it is yours (a negative pay cut).
		var spill := int(bdef.opts.get("spill", 120))
		run.set_meta("pay_cut", int(run.get_meta("pay_cut", 0)) - spill)
		if run.hud and _rng.randf() < 0.35:
			run.hud.toast("Dinheiro voando do porta-malas! +Cr$ %d" % spill)
	if v.condition["chassis"] <= 0.0:
		v.wreck()


## Called once the boss is down: the signature salvage.
func reward() -> void:
	if not bdef.reward.is_empty():
		run.salvage.append(bdef.reward.duplicate())


# ================================================================ open-hunt gimmicks

## The boss car that leads (twins: whichever brother is still running).
func _main() -> BBVehicle:
	if _alive(boss):
		return boss
	if _alive(boss2):
		return boss2
	return null


func _tick_open(delta: float, pp: Vector3) -> void:
	var m := _main()
	if m == null:
		_end_gimmick()
		return
	_phases()
	last_seen = m.global_position
	visible = true
	var d := pp.distance_to(m.global_position)
	if _flee_to != "":
		_tick_flee()
	else:
		_g_t -= delta
		for v in [boss, boss2]:
			if _alive(v):
				_tick_pass(v, delta, pp)
		match bdef.gimmick:
			"volley":
				_tick_volley(delta, m)
			"numbers":
				_tick_numbers(delta, m)
			"searchlight":
				_tick_searchlight(delta, m, pp)
			"harpoon":
				_tick_harpoon(delta, m, pp)
			"slabs":
				_tick_slabs(m, pp)
			"twins":
				_tick_twins(delta, pp)
	job.goal_point = last_seen
	var who := bdef.name
	run.objective = "Derrube: %s" % who if _flee_to == "" else "Não deixa fugir: %s!" % who
	run.objective_sub = "%d m  ·  %d%%  ·  %s" % [int(d), int(health() * 100.0), job._clock_text()]


func _end_gimmick() -> void:
	if _glare:
		_glare.color.a = 0.0
	_drop_cable()


## Volley: the drums on the float roll for two seconds, then six rockets bracket you,
## and the float lays confetti smoke behind it.
func _tick_volley(delta: float, m: BBVehicle) -> void:
	if _g_t <= 0.0 and _warn_t < 0.0 and _salvo == 0:
		_warn_t = 2.0
		run.radio("boss_drums")
		if run.hud:
			run.hud.toast("Os tambores! Lá vem rajada!")
		Sfx.at("backfire", m.global_position, -2.0, 0.4)
	if _warn_t >= 0.0:
		_warn_t -= delta
		if _warn_t < 0.0:
			_salvo = int(bdef.opts.get("rockets", 6))
			_salvo_cd = 0.0
			_g_t = bdef.every_s
			run.radio("boss_volley")
			var sm := SmokeScreen.new()
			sm.source = m
			m.get_parent().add_child(sm)
	if _salvo > 0:
		_salvo_cd -= delta
		if _salvo_cd <= 0.0:
			_salvo_cd = 0.28
			_salvo -= 1
			var r := Rocket.new()
			r.shooter = m
			r.exclude = [m.get_rid()]
			r.damage_mult = float(bdef.opts.get("rocket_mult", 0.6))
			var from := m.global_transform * Vector3(0.0, 3.2, -1.0)
			var p: BBVehicle = run.player
			var aim := p.global_position + p.linear_velocity * 0.7 + Vector3(_rng.randf_range(-5, 5), 0.3, _rng.randf_range(-5, 5))
			r.dir = (aim - from).normalized()
			m.get_parent().add_child(r)
			r.global_position = from
			Sfx.at("backfire", from, 0.0, 0.2)


## Numbers: the banker calls a car in by its bicho number. Each animal has a trick:
## ram (heavy van), guns (sedan), oil (pours behind it), smoke (lays a wall). Three at a time.
const BICHO := [
	{"num": 3, "animal": "Burro", "trick": "ram", "kind": "van"},
	{"num": 16, "animal": "Leão", "trick": "guns", "kind": "sedan"},
	{"num": 9, "animal": "Cobra", "trick": "oil", "kind": "sedan"},
	{"num": 17, "animal": "Macaco", "trick": "smoke", "kind": "sedan"},
]


func _tick_numbers(delta: float, m: BBVehicle) -> void:
	for h in _helpers.keys():
		if not _alive(h):
			_helpers.erase(h)
	if _g_t <= 0.0:
		_g_t = bdef.every_s
		if _helpers.size() < int(bdef.opts.get("max_helpers", 3)):
			var list: Array = bdef.opts.get("bicho", BICHO)
			var b: Dictionary = list[_calls % list.size()]
			_calls += 1
			var spots := _crew_spots()
			if spots.is_empty():
				return
			var pp: Vector3 = run.player.global_position
			spots.sort_custom(func(x, y): return pp.distance_to(zone.zdef.marker(x)) > pp.distance_to(zone.zdef.marker(y)))
			var col: Color = bdef.crew_colour
			var e: BBVehicle = run._spawn_enemy(String(b.kind), 0.0, 1.75, "brawler", "", col, zone.marker_frame(String(spots[0])))
			var a: AIDriver = run.ai[e]
			a.can_shoot = String(b.trick) == "guns"
			_hunt(a)
			e.set_lights(true)
			e.set_meta("bicho", "%s (%d)" % [b.animal, int(b.num)])
			_helpers[e] = String(b.trick)
			run.radio("boss_call")
			if run.hud:
				run.hud.toast("%s chamou o %d, o %s!" % [bdef.name, int(b.num), b.animal])
	_trick_t -= delta
	if _trick_t <= 0.0:
		_trick_t = 4.0
		for h in _helpers:
			match String(_helpers[h]):
				"oil":
					var o := OilSlick.new()
					o.owner_vehicle = h
					h.get_parent().add_child(o)
					var back: Vector3 = h.global_transform * Vector3(0, -0.4, 5.0)
					o.global_transform = Transform3D(h.global_transform.basis.orthonormalized(), Vector3(back.x, h.global_position.y - 0.45, back.z))
				"smoke":
					if _rng.randf() < 0.5:
						var sm := SmokeScreen.new()
						sm.source = h
						h.get_parent().add_child(sm)


## Searchlight: when the convertible faces you inside the beam the screen whites out;
## every every_s she lays smoke on the avenue and swings round for another pass.
func _tick_searchlight(delta: float, m: BBVehicle, pp: Vector3) -> void:
	var to := pp - m.global_position
	var d := to.length()
	var fwd := -m.global_transform.basis.z
	var face := fwd.dot(to / maxf(d, 0.01))
	var want := 0.0
	if _beam and is_instance_valid(_beam) and d < 75.0 and face > 0.93:
		want = clampf((face - 0.93) / 0.07, 0.0, 1.0) * clampf(1.0 - d / 75.0, 0.0, 1.0) * 1.6
		want = minf(want, float(bdef.opts.get("glare_max", 0.8)))
		if want > 0.45 and _g_t > 1.0 and not run.has_meta("boss_glare_said"):
			run.set_meta("boss_glare_said", true)
			run.radio("boss_glare")
	if _glare:
		_glare.color.a = move_toward(_glare.color.a, want, delta * 3.0)
	if _g_t <= 0.0:
		_g_t = bdef.every_s
		var sm := SmokeScreen.new()
		sm.source = m
		m.get_parent().add_child(sm)


## The beam is her weak point: once the front takes enough, the light goes out.
func _beam_hit() -> void:
	if _beam and is_instance_valid(_beam) and boss.condition.get("armour_front", 100.0) < 25.0:
		_beam.queue_free()
		_beam = null
		if _glare:
			_glare.color.a = 0.0
		if run.hud:
			run.hud.toast("O holofote apagou!")


## Harpoon: within range and behind him, the cable flies; for a few seconds you are dragged
## toward the tow truck. Drive hard away (over 45 m) or hit the winch drum to snap it.
func _tick_harpoon(delta: float, m: BBVehicle, pp: Vector3) -> void:
	var p: BBVehicle = run.player
	var d := pp.distance_to(m.global_position)
	if _hook_t > 0.0:
		_hook_t -= delta
		var pull := (m.global_position - pp)
		pull.y = 0.0
		p.apply_central_force(pull.normalized() * p.mass * float(bdef.opts.get("pull", 7.0)))
		_draw_cable(m, p)
		if _hook_t <= 0.0 or d > 45.0:
			_drop_cable()
			run.radio("boss_free")
		return
	if _g_t <= 0.0 and d < float(bdef.opts.get("reach", 32.0)):
		_g_t = bdef.every_s
		_hook_t = float(bdef.opts.get("hold", 4.0))
		Sfx.at("scrape", pp, 0.0, 0.3)
		run.radio("boss_harpoon")
		if run.hud:
			run.hud.toast("Arpão! Acelera pra arrebentar o cabo!")


func _draw_cable(m: BBVehicle, p: BBVehicle) -> void:
	if _cable == null:
		_cable = MeshInstance3D.new()
		_cable.mesh = ImmediateMesh.new()
		_cable.material_override = RetroMaterials.solid(Color(0.12, 0.11, 0.1))
		job.add_child(_cable)
	var im := _cable.mesh as ImmediateMesh
	im.clear_surfaces()
	var a := m.global_transform * Vector3(0, 1.6, 2.4)
	var b := p.global_transform * Vector3(0, 0.6, -2.0)
	var side := (b - a).cross(Vector3.UP).normalized() * 0.05
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [a - side, a + side, b + side, a - side, b + side, b - side]:
		im.surface_add_vertex(v)
	im.surface_end()


func _drop_cable() -> void:
	_hook_t = 0.0
	if _cable:
		_cable.queue_free()
		_cable = null


## Slabs: the contractor's crane drops a load across the street just ahead of you
## (it stays shut), and the mixer pours wet cement behind it.
func _tick_slabs(m: BBVehicle, pp: Vector3) -> void:
	if _g_t > 0.0:
		return
	_g_t = bdef.every_s
	var p: BBVehicle = run.player
	if _drops < int(bdef.opts.get("drops", 3)) and p.linear_velocity.length() > 4.0:
		var ahead := pp + p.linear_velocity.normalized() * 45.0
		var na := zone.nearest_node(pp + p.linear_velocity.normalized() * 15.0)
		var nb := zone.nearest_node(ahead)
		if na != nb and zone.drop_stack(zone.zdef.nodes[na], zone.zdef.nodes[nb]) >= 0:
			_drops += 1
			run.radio("boss_slab")
			if run.hud:
				run.hud.toast("Carga caindo na rua!")
	var o := OilSlick.new()
	o.owner_vehicle = m
	m.get_parent().add_child(o)
	var back: Vector3 = m.global_transform * Vector3(0, 0, 7.0)
	o.global_transform = Transform3D(m.global_transform.basis.orthonormalized(), Vector3(back.x, m.global_position.y - 0.4, back.z))


## Twins: one brother runs ahead to cut you off while the other rams; they swap every few
## seconds. Apart (over 80 m), either one takes weak-point damage on every facing.
func _tick_twins(delta: float, pp: Vector3) -> void:
	_pinch_t -= delta
	var p: BBVehicle = run.player
	var both := _alive(boss) and _alive(boss2)
	if not both:
		if not _twin_said:
			_twin_said = true
			run.radio("boss_twin_down")
			var left := _main()
			if left:
				run.ai[left].top_kmh = bdef.top_kmh + 20.0
				_hunt(run.ai[left])
		return
	if _pinch_t <= 0.0:
		_pinch_t = bdef.every_s
		# swap who blocks
		var blocker: AIDriver = ai2 if run.get_meta("twin_block", 0) == 0 else ai
		var rammer: AIDriver = ai if blocker == ai2 else ai2
		run.set_meta("twin_block", 1 - int(run.get_meta("twin_block", 0)))
		_hunt(rammer)
		blocker.mode = "cruise"
		blocker.cruise_kmh = bdef.top_kmh
		blocker.set_meta("blocking", true)
		rammer.remove_meta("blocking")
		run.radio("boss_pinch")
	for a in [ai, ai2]:
		if a.has_meta("blocking"):
			a.nav_dest = pp + p.linear_velocity * 3.0 + (-p.global_transform.basis.z) * 20.0


func _twins_apart() -> bool:
	return _alive(boss) and _alive(boss2) and boss.global_position.distance_to(boss2.global_position) > 80.0


func _on_hit2(amount: float, facing: String, attacker: Node) -> void:
	_weak_hit(boss2, amount, facing, attacker)


## Where his crew comes from: the zone's m*/h* side-street markers, else its bb* (Madureira).
func _crew_spots() -> Array:
	for pre in ["m", "h", "bb"]:
		var a: Array = zone.zdef.markers_with(pre)
		if not a.is_empty():
			return a
	return []


## Open hunt rhythm: a boss that has been glued to you for a few seconds peels off, runs out
## a block or two, and comes round for another pass (I'76 duels), instead of a stalled clinch.
func _tick_pass(v: BBVehicle, delta: float, pp: Vector3) -> void:
	var a: AIDriver = run.ai[v]
	var st: Dictionary = _pass.get(v, {"close": 0.0, "away": 0.0})
	if st.away > 0.0:
		st.away -= delta
		if st.away <= 0.0:
			_hunt(a)
			if a.has_meta("blocking"):
				a.remove_meta("blocking")
	elif v.global_position.distance_to(pp) < 12.0:
		st.close += delta
		if st.close > 3.5:
			st.close = 0.0
			st.away = _rng.randf_range(4.0, 6.0)
			var away := v.global_position + (v.global_position - pp).normalized() * 120.0
			a.mode = "cruise"
			a.cruise_kmh = bdef.top_kmh * 0.7
			a.nav_dest = zone.zdef.nodes[zone.nearest_node(away)]
	else:
		st.close = maxf(0.0, st.close - delta)
	_pass[v] = st
