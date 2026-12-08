class_name JobMods
extends Node
## Job modifiers (Mission Builder Manual 2026-12-08, cityscape + Assalto additions). Any job can carry
## up to two in MissionDef.mods; ZoneJob adds this node for zone jobs (corridor jobs get it from a
## RunController hook). Each key is optional:
##   discreet {max_kmh: 60}            Discreto: police leave you alone until you speed, shoot or hit.
##   fragile {per_hit: 40, min: 4}     Frágil: every hard hit costs Cr$ per_hit (run meta "pay_cut").
##   hot_cargo {min_kmh: 50, seconds: 3, after: "start"|"loaded"|"escape"}
##                                     Carga quente: nitro crates; under min_kmh for seconds and they blow.
##   tape {seconds: 150}               Na fita: the job's clock is one tape-deck track; the cue
##                                     events tape_half and tape_last fire on its sections.

var run: Node
var mods: Dictionary = {}
var noticed := false
var pay_cut := 0
var _slow := 0.0
var _armed := false
var _tape_t := 0.0


func setup(r: Node, m: Dictionary) -> void:
	run = r
	mods = m
	if mods.has("fragile"):
		run.player.hit_taken.connect(_on_hit)
	if mods.has("tape"):
		_tape_t = float(mods.tape.get("seconds", 150.0))
		if run.zone_job and run.zone_job.clock <= 0.0:
			run.zone_job.clock = _tape_t


func _on_hit(amount: float, _f: String, _by: Node) -> void:
	var o: Dictionary = mods.fragile
	if amount < float(o.get("min", 4.0)):
		return
	var cut := int(round(amount * float(o.get("per_hit", 40.0)) / 10.0)) * 10
	pay_cut += cut
	run.set_meta("pay_cut", pay_cut)
	if run.hud:
		run.hud.toast("Frágil! -Cr$ %d" % cut)


func _physics_process(delta: float) -> void:
	if run == null or run.state != "live" or run.player == null or not is_instance_valid(run.player):
		return
	if mods.has("discreet"):
		_tick_discreet()
	if mods.has("hot_cargo"):
		_tick_hot(delta)
	if mods.has("tape"):
		_tick_tape(delta)


## Discreto: the police cruise past while you drive like a citizen.
func _tick_discreet() -> void:
	var p: BBVehicle = run.player
	if not noticed:
		var fast: bool = p.kmh() > float(mods.discreet.get("max_kmh", 60.0))
		var shot: bool = run.gunner and run.gunner.weapons and run.gunner.weapons.shots_fired > 0
		var hit := false
		for e in run.enemies:
			if is_instance_valid(e) and e.last_attacker == p:
				hit = true
		if fast or shot or hit:
			_notice("Correu demais!" if fast else "Chamou atenção!")
			return
		for e in run._alive("police"):
			var a: AIDriver = run.ai[e]
			if a.mode == "pursue":
				a.mode = "cruise"
				a.cruise_kmh = 40.0
			a.can_shoot = false


func _notice(why: String) -> void:
	noticed = true
	if run.hud:
		run.hud.toast(why)
	run.radio("noticed")
	if run.zone_job and run.zone_job.has_method("_raise_alarm"):
		run.zone_job._raise_alarm()
	run.heat = maxi(run.heat, 1)
	for e in run._alive("police"):
		run.ai[e].mode = "pursue"
		e.set_lights(true)


## Carga quente: once armed, dropping under the line for too long sets the crates off.
func _tick_hot(delta: float) -> void:
	var o: Dictionary = mods.hot_cargo
	var after := String(o.get("after", "start"))
	if not _armed:
		var zj = run.zone_job
		_armed = after == "start" or (zj != null and ((after == "loaded" and zj._stage == "deliver") or (after == "escape" and zj.p_stage == "escape")))
		if _armed and run.hud:
			run.hud.toast("Carga quente! Não passe de %d km/h pra baixo" % int(o.get("min_kmh", 50.0)))
		return
	var p: BBVehicle = run.player
	var limit := float(o.get("seconds", 3.0))
	if p.kmh() < float(o.get("min_kmh", 50.0)):
		_slow += delta
		if run.hud and int((_slow - delta) * 2.0) != int(_slow * 2.0):
			Sfx.ui("beep", -2.0)
		run.objective_sub = "DEVAGAR DEMAIS: %.1f s" % maxf(0.0, limit - _slow)
		if _slow >= limit:
			mods.erase("hot_cargo")
			Effects.explosion(p.get_parent(), p.global_position + Vector3.UP, 1.2)
			p.wreck()
	else:
		_slow = maxf(0.0, _slow - delta * 2.0)


## Na fita: cue events on the song's sections (the clock is the track).
func _tick_tape(delta: float) -> void:
	_tape_t -= delta
	var total := float(mods.tape.get("seconds", 150.0))
	if _tape_t < total * 0.5:
		run.radio("tape_half")
	if _tape_t < 20.0:
		run.radio("tape_last")
