extends Node
## Spawn-on-ocean audit (Daniel 2026-12-14: on the Ponte Rio–Niterói "car is starting on road but
## game detects it as being on ocean. Check all spawn points for the players cars and cars").
##
## Fails if any car reads as "sea" (District/Zone.out_of_bounds) where it is put down, or once it
## has settled on its wheels a moment later. Two parts:
##   sweep   every district and zone, statically: every lane (both shoulders too) every 10 m along
##           the route, at spawn height and at resting height; every street of every zone.
##   live    every mission .tres plus a joy ride per district: the run is played by the test driver
##           for a few seconds and every BBVehicle that enters the tree (player, enemies, rivals,
##           escorts, crew wingmen, traffic, bosses) is checked when it lands and when it settles.
## Run: godot --headless --fixed-fps 120 res://tools/spawn_sea_test.tscn [-- --only=ponte_gaviao,passeio_ponte --secs=8 --skip-live]

const REST_Y := 0.45        ## a car's body origin above the road once it sits on its wheels
const SPAWN_Y := 0.9        ## RunController/Traffic put cars down this high

var only := ""
var secs := 6.0
var skip_live := false
var skip_sweep := false
var fails := 0
var checks := 0
var run: RunController
var watch := {}             ## BBVehicle -> {age, spawn, tag}
var sea_flagged := false
var run_t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a == "--skip-live":
			skip_live = true
		elif a == "--skip-sweep":
			skip_sweep = true
	Game.save_path = "user://save_spawnseatest.json"
	Game.reset_new_game()
	get_tree().node_added.connect(_on_added)
	if not skip_sweep:
		await _sweep()
	if not skip_live:
		for jid in _jobs():
			if only == "" or jid in only.split(","):
				await _live(jid)
	print("SPAWN SEA TEST %s (%d checks, %d fails)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _jobs() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(MissionDef.DIR):
		if f.ends_with(".tres"):
			out.append(f.get_basename())
	out.sort()
	for d in District.DISPLAY_NAMES:
		out.append("passeio_" + d)
	return out


func _fail(msg: String) -> void:
	fails += 1
	print("  FAIL  " + msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------- static sweep

func _sweep() -> void:
	for d in District.DISPLAY_NAMES:
		if only != "" and not ("passeio_" + d) in only.split(",") and not d in only.split(","):
			continue
		var dist := District.new()
		dist.district_id = d
		add_child(dist)
		await _frames(1)
		var bad := 0
		var s := 0.0
		var lanes: Array = District.LANES + [-District.ROAD_HALF + 0.6, District.ROAD_HALF - 0.6]
		while s <= dist.length:
			for lane: float in lanes:
				for h: float in [SPAWN_Y, REST_Y]:
					var p := dist.point_at(s, lane) + Vector3.UP * h
					checks += 1
					if dist.out_of_bounds(p) == "sea":
						bad += 1
						fails += 0 if bad <= 5 else 1
						if bad <= 5:
							_fail("sweep %s s=%.0f lane=%.2f y=%.2f reads as sea" % [d, s, lane, p.y])
			s += 10.0
		# And the fix must not blind the check: a car really out in the water still reads as sea.
		var wet: Array[Vector3] = []
		if dist.sea_lat != 0.0:
			wet.append(dist.point_at(dist.length * 0.5, dist.sea_lat * 1.5 + signf(dist.sea_lat) * 10.0) * Vector3(1, 0, 1) + Vector3.UP * 0.2)
		if d == "ponte":
			wet.append(dist.point_at(dist.length * 0.5, 60.0) * Vector3(1, 0, 1) + Vector3.DOWN * 1.5)
			wet.append(dist.point_at(5.0, 40.0) * Vector3(1, 0, 1) + Vector3.DOWN * 3.5)
		for p in wet:
			checks += 1
			if dist.out_of_bounds(p) != "sea":
				bad += 1
				_fail("sweep %s: a car in the water at %s no longer reads as sea" % [d, p])
		print("  sweep %-14s %5.0f m  %s" % [d, dist.length, "PASS" if bad == 0 else "FAIL (%d)" % bad])
		dist.queue_free()
		await _frames(2)
	var zones := {}
	for jid in _jobs():
		if jid.begins_with("passeio_"):
			continue
		var def := MissionDef.load_id(jid)
		if def and def.layout != "":
			zones[def.layout] = def.district
	for zid in zones:
		if only != "" and not zid in only.split(","):
			var hit := false
			for jid in only.split(","):
				var def := MissionDef.load_id(jid) if ResourceLoader.exists(MissionDef.DIR + jid + ".tres") else null
				hit = hit or (def != null and def.layout == zid)
			if not hit:
				continue
		var z := Zone.new()
		z.zone_id = zid
		z.district_id = zones[zid]
		add_child(z)
		await _frames(1)
		var bad := 0
		for ed: Dictionary in z.zdef.edges:
			var a: Vector3 = z.zdef.nodes[ed.a]
			var b: Vector3 = z.zdef.nodes[ed.b]
			var n := maxi(1, int(a.distance_to(b) / 8.0))
			for i in n + 1:
				var q := a.lerp(b, float(i) / n)
				for h: float in [SPAWN_Y, REST_Y]:
					checks += 1
					if z.out_of_bounds(q + Vector3.UP * h) == "sea":
						bad += 1
						fails += 0 if bad <= 5 else 1
						if bad <= 5:
							_fail("sweep zone %s edge %d-%d at %s reads as sea" % [zid, ed.a, ed.b, q])
		print("  sweep zone %-10s %s" % [zid, "PASS" if bad == 0 else "FAIL (%d)" % bad])
		z.queue_free()
		await _frames(2)


# ---------------------------------------------------------------- live runs

func _on_added(n: Node) -> void:
	if n is BBVehicle and run != null:
		watch[n] = {"age": 0.0, "spawn": Vector3.INF, "tag": ""}


func _tag(v: BBVehicle) -> String:
	if v == run.player:
		return "player"
	if v in run.enemies:
		return "enemy " + String(v.name)
	if v.has_meta("traffic_kind"):
		return "traffic " + str(v.get_meta("traffic_kind"))
	return String(v.name)


func _physics_process(delta: float) -> void:
	if run == null or not is_instance_valid(run) or run.district == null:
		return
	if run._oob_t >= 0.0 and not sea_flagged:
		sea_flagged = true
		_fail("%s: the run put the player in the sea (Caiu no mar!) at %s, %.1f s in" % [Game.current_job, run.player.global_position, run_t])
	run_t += delta
	for v in watch.keys():
		if not is_instance_valid(v):
			watch.erase(v)
			continue
		var w: Dictionary = watch[v]
		w.age += delta
		if w.spawn == Vector3.INF and w.age >= 2.0 / Engine.physics_ticks_per_second:
			# Landed where its spawner put it (teleport happens right after add_child).
			w.spawn = v.global_position
			w.tag = _tag(v)
			checks += 1
			if run.district.out_of_bounds(v.global_position) == "sea":
				_fail("%s: %s spawned at %s reads as sea" % [Game.current_job, w.tag, v.global_position])
				watch.erase(v)
				continue
		elif w.spawn != Vector3.INF and w.age >= 1.2:
			# Settled on its wheels; only judged if it is still where it was put (not knocked off).
			var flat := Vector2(v.global_position.x - w.spawn.x, v.global_position.z - w.spawn.z)
			if flat.length() < 30.0 and not v.is_wrecked:
				checks += 1
				if run.district.out_of_bounds(v.global_position) == "sea":
					_fail("%s: %s settled at %s reads as sea" % [Game.current_job, w.tag, v.global_position])
			watch.erase(v)


func _live(jid: String) -> void:
	var before := fails
	Game.current_job = jid
	if jid.begins_with("passeio_"):
		Game.joyride = {"district": jid.substr(8), "tod": "dusk", "weather": "clear", "back": "menu", "slot": 0, "playtest": false}
	else:
		Game.joyride = {}
	watch.clear()
	sea_flagged = false
	run_t = 0.0
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await _frames(int(secs * Engine.physics_ticks_per_second))
	print("  live  %-26s %s" % [jid, "PASS" if fails == before else "FAIL"])
	var r := run
	run = null
	watch.clear()
	r.queue_free()
	await _frames(3)
