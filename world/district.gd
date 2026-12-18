class_name District
extends Node3D
## A greybox corridor district built in code around one Curve3D: a 4-lane road with walls
## on both sides, so every job is a run from one end to the other (Driver-style corridor).
## "aterro": seafront park road, bay on the right, city on the left, tunnel at the end.
## "lapa": old town, two-storey colonial fronts both sides, the white arches over the road.
## "copacabana": the beach avenue: hotel slabs on the left, wave-pattern promenade, sand, kiosks and sea.
## "porto": the docks and Av. Brasil: warehouses, cranes, containers, rail crossings, an elevated
##   highway, crests and construction ramps to jump.
## "santa_teresa": the hill: cobbles, tram rails, colonial houses, steep climbs and blind crests.
## "ponte": the new bridge to Niterói: toll plaza, a long climb onto the deck high over the bay,
##   the steel central span on its crest, piers marching into the water, ships far below.
## Landmarks are generic low-poly cards; nothing is copied from any other game.

const ROAD_HALF := 8.0                ## 4 lanes of 3.5 m plus 1 m shoulders
const LANES := [-5.25, -1.75, 1.75, 5.25]
const WALK := 4.0                     ## sidewalk width outside the road
const _OCEAN := preload("res://world/ocean.gd")   ## preloaded: a .bat launch with a stale class cache does not know Ocean
const _BEACH := preload("res://world/beach_kit.gd")   ## beach life MultiMeshes (2026-12-09), preloaded for the same reason
const _PROPS := preload("res://world/street_props.gd")   ## destructible street furniture (2026-12-08)
const STEP := 6.0                     ## geometry sampling step along the path
const RUN_OUT := 220.0                ## the job's finish sits this far before the end wall, so a car
                                      ## crossing it flat out can pull up before the tunnel mouth
const TUNNEL_DEPTH := 70.0            ## the tunnel mouth is this far before the end wall


## The job's finish line: the run-up to the tunnel (the bridge's toll plaza on the Ponte).
func goal_s() -> float:
	return length - RUN_OUT

@export var district_id := "aterro"

var curve: Curve3D
var length := 0.0
var route_length := 0.0               ## length without the run-out past the finish: fractions of the route use it
var _rng := RandomNumberGenerator.new()
var mirantes: Array[Vector3] = []          ## Mirante balconies (look-out beats), for cameras and jobs
var _deco := RandomNumberGenerator.new()   ## decoration only, so the layout above stays put
var _st: SurfaceTool                  ## the static scenery tool in use (one per CHUNK cell, see _route)
## Perf 2026-12-09: the static scenery was one mesh of up to ~1.9M vertices with one bounding box, so the
## whole 4 km district went to the GPU every frame, into every shadow split and every mirror. Primitives
## now land in a SurfaceTool per CHUNK x CHUNK m cell and each cell is its own MeshInstance3D, so the
## renderer culls what is behind or beside the camera.
const CHUNK := 180.0
var _chunks := {}                     ## Vector2i cell -> SurfaceTool
var _chunk_of := {}                   ## SurfaceTool -> cell: the scenery tools that _route may swap between
var lamp_spots: Array[Vector3] = []
## Street light by district (2026-12-09, Daniel approved; Env Art Bible night revision): 1970s Rio
## streets ran on mercury vapour (cool blue-white; sodium only spread in Brazil after 1992), so the
## avenues are mercury; the new elevados keep sodium orange as the period's modern lamp; the old
## streets of Lapa and Santa Teresa keep warm incandescent lanterns.
const LAMP_MERCURY := Color(0.78, 0.90, 1.0)
const LAMP_SODIUM := Color(1.0, 0.62, 0.25)
const LAMP_WARM := Color(1.0, 0.80, 0.52)
const LAMP_TINT := {"copacabana": LAMP_MERCURY, "aterro": LAMP_MERCURY, "niemeyer": LAMP_MERCURY, "niteroi": LAMP_MERCURY,
	"porto": LAMP_SODIUM, "ponte": LAMP_SODIUM, "lapa": LAMP_WARM, "santa_teresa": LAMP_WARM}


func lamp_tint() -> Color:
	return LAMP_TINT.get(district_id, LAMP_MERCURY)
var props: Node3D = null              ## world/street_props.gd: lamps, orelhões, bancas, bins... (breakable)
var _prng := RandomNumberGenerator.new()   ## street-prop extras only, so no layout RNG moves
var closures: Array = []              ## [s0, s1, side] lane closures (roadworks)
var medians: Array = []               ## [s0, s1, half] kerbed median sections (half = island half-width, 1.8 if absent)
var narrows: Array = []               ## [s0, s1] two-lane stretches: kerbs and bollards close both outer lanes
var branches: Array = []              ## [s0, s1] islands that split the road: left or right of the block
var blocks: Array = []                ## [s0, s1, open_lat] police roadblocks: one lane left open
var ramp_spots: Array[float] = []    ## construction kickers (Porto), in the left lane
var traffic_info: Array = []          ## [car, s, lateral, speed, team] for every vehicle (Traffic fills it)
var _night := false
## LOOK-DEV 2026-12-06 (environment matched to the car look): window surrounds, iron balconies,
## floor bands, sills, AC boxes, awning valances, blade signs, kerbs and lamp heads as geometry.
static var detail := true
var flood_spots: Array[Vector3] = []   ## floodlights on monuments, lit at night
var _gst: SurfaceTool                 ## glowing vertex-colour parts (blade signs, lamp lenses), lit at night
var _gmat: ShaderMaterial
var kit: CityKit                      ## textured facades, pavements and ground, merged per texture
var palms: EnvKit                      ## kit palms (Fab pack, restyled), MultiMeshes per chunk

const POINTS := {
	"aterro": [Vector2(0, 0), Vector2(0, -260), Vector2(50, -560), Vector2(170, -820), Vector2(200, -1080),
		Vector2(130, -1330), Vector2(50, -1540), Vector2(40, -1760), Vector2(-20, -2040), Vector2(-70, -2330),
		Vector2(-10, -2620), Vector2(30, -2860), Vector2(130, -3060), Vector2(280, -3170), Vector2(440, -3220),
		Vector2(560, -3300), Vector2(610, -3470), Vector2(520, -3640), Vector2(400, -3810), Vector2(380, -4000),
		Vector2(440, -4200)],
	# Elevado da Orla (cityscape build 2026-12-08): the avenue climbs onto a 10 m seawall terrace so
	# the car looks down over the sand to the Atlantic, then climbs on round the Leme rock to a 25 m
	# cliff road with the Mirante, and dives into the tunnel.
	"copacabana": [Vector3(0, 0, 0), Vector3(0, 0, -300), Vector3(30, 2, -620), Vector3(90, 8, -930), Vector3(170, 10, -1230),
		Vector3(230, 10, -1540), Vector3(260, 10, -1860), Vector3(250, 10, -2180), Vector3(210, 10, -2500), Vector3(170, 10, -2820),
		Vector3(160, 10, -3140), Vector3(195, 14, -3440), Vector3(255, 21, -3720), Vector3(320, 25, -3940), Vector3(350, 25, -4060)],
	# Vector3 = (x, height, z): the road climbs and dives.
	"porto": [Vector3(0, 0, 0), Vector3(0, 0, -260), Vector3(-60, 0, -520), Vector3(-200, 0, -700),
		Vector3(-330, 0, -820), Vector3(-380, 0, -1040), Vector3(-370, 3, -1180), Vector3(-360, 9, -1290),
		Vector3(-350, 9, -1400), Vector3(-340, 2, -1500), Vector3(-330, 0, -1620), Vector3(-250, 0, -1860),
		Vector3(-120, 0, -2000), Vector3(40, 0, -2080), Vector3(160, 0, -2240), Vector3(180, 4, -2420),
		Vector3(190, 0, -2520), Vector3(200, 0, -2780), Vector3(140, 0, -3020), Vector3(40, 0, -3200),
		Vector3(30, 0, -3460), Vector3(80, 0, -3720), Vector3(120, 0, -3960)],
	"santa_teresa": [Vector3(0, 0, 0), Vector3(0, 2, -160), Vector3(-50, 9, -330), Vector3(-140, 17, -460),
		Vector3(-170, 24, -640), Vector3(-110, 30, -800), Vector3(-10, 33, -900), Vector3(80, 38, -1040),
		Vector3(70, 45, -1220), Vector3(-30, 50, -1350), Vector3(-90, 52, -1520), Vector3(-60, 57, -1700),
		Vector3(20, 54, -1840), Vector3(110, 48, -1960), Vector3(150, 46, -2120), Vector3(120, 51, -2280),
		Vector3(40, 55, -2400), Vector3(-40, 53, -2560), Vector3(-60, 47, -2740), Vector3(-10, 42, -2920),
		Vector3(60, 40, -3080)],
	"ponte": [Vector3(0, 0, 0), Vector3(0, 0, -200), Vector3(10, 8, -400), Vector3(40, 22, -650), Vector3(80, 34, -950),
		Vector3(120, 42, -1300), Vector3(150, 47, -1650), Vector3(160, 56, -1900), Vector3(160, 62, -2100),
		Vector3(150, 56, -2300), Vector3(120, 47, -2600), Vector3(70, 43, -2950), Vector3(20, 38, -3300),
		Vector3(-20, 28, -3600), Vector3(-40, 14, -3850), Vector3(-50, 3, -4050), Vector3(-50, 0, -4250)],
	# Av. Niemeyer and the Elevado do Joá (cityscape build 2026-12-08): from the Leblon end the road
	# climbs onto a ledge cut into the cliff, 25 to 40 m over the open Atlantic, under Vidigal and
	# Dois Irmãos; the last third is the double-deck viaduct, ending in the tunnel under the Gávea.
	"niemeyer": [Vector3(0, 0, 0), Vector3(0, 0, -240), Vector3(-30, 6, -480), Vector3(-110, 16, -700),
		Vector3(-140, 26, -950), Vector3(-90, 33, -1200), Vector3(10, 38, -1400), Vector3(60, 40, -1640),
		Vector3(30, 38, -1900), Vector3(-60, 36, -2120), Vector3(-90, 34, -2380), Vector3(-40, 32, -2620),
		Vector3(40, 30, -2860), Vector3(80, 30, -3120), Vector3(60, 30, -3380), Vector3(10, 30, -3640),
		Vector3(0, 30, -3900), Vector3(20, 30, -4120)],
	# Niterói (cityscape build 2026-12-08): the Icaraí seafront facing Rio across the bay, the
	# Itapuca rock in the water, then a climb onto the headland where the saucer museum stands.
	"niteroi": [Vector3(0, 0, 0), Vector3(0, 0, -300), Vector3(-20, 0, -650), Vector3(-30, 0, -1000),
		Vector3(-10, 0, -1350), Vector3(30, 0, -1700), Vector3(60, 0, -2050), Vector3(70, 1, -2350),
		Vector3(40, 6, -2600), Vector3(-20, 13, -2820), Vector3(-80, 18, -3040), Vector3(-90, 18, -3260),
		Vector3(-40, 16, -3480), Vector3(20, 12, -3700), Vector3(40, 10, -3920)],
	"lapa": [Vector2(0, 0), Vector2(0, -190), Vector2(-70, -380), Vector2(-90, -600), Vector2(20, -790),
		Vector2(50, -1000), Vector2(-40, -1210), Vector2(-60, -1480), Vector2(20, -1700), Vector2(60, -1950),
		Vector2(0, -2160), Vector2(-80, -2300), Vector2(-110, -2450), Vector2(-20, -2530), Vector2(130, -2560),
		Vector2(210, -2680), Vector2(170, -2840), Vector2(40, -2920), Vector2(-10, -3110), Vector2(20, -3320)],
}


## Background build (Daniel 2026-12-10: "We dont really need a loading screen before the opening
## cinematic"): BgBuild calls build_detached() on a worker thread before the district enters the
## tree, so the opening plays while the city is built; _ready then has nothing left to do.
var _prebuilt := false
var _detached := false
var _props_finish := false
## Set (by BgBuild) to stop a detached build at its next phase; the half-built district is thrown away.
static var abort_detached := false


func _aborted() -> bool:
	return _detached and abort_detached


func build_detached() -> void:
	_detached = true
	_build()
	if _props_finish and props:
		props.finish()
	_detached = false
	_prebuilt = not abort_detached


## Path maths before the district is in the tree: its own transform stands in for the global one.
func _tg(p: Vector3) -> Vector3:
	return to_global(p) if is_inside_tree() else transform * p


func _tl(p: Vector3) -> Vector3:
	return to_local(p) if is_inside_tree() else transform.affine_inverse() * p


func _ready() -> void:
	if not _prebuilt:
		_build()


func _build() -> void:
	_rng.seed = hash(district_id)
	_deco.seed = hash(district_id) + 5
	_build_curve()
	_begin_chunks()
	_gst = SurfaceTool.new()
	_gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	kit = CityKit.new(hash(district_id) + 11)
	palms = EnvKit.new()
	_ground()
	if _aborted(): return
	_road()
	if _aborted(): return
	_walls()
	match district_id:
		"lapa":
			_lapa_scenery()
		"copacabana":
			_copacabana_scenery()
		"porto":
			_porto_scenery()
		"santa_teresa":
			_santa_teresa_scenery()
		"ponte":
			_ponte_scenery()
		"niemeyer":
			_niemeyer_scenery()
		"niteroi":
			_niteroi_scenery()
		_:
			_aterro_scenery()
	if _aborted(): return
	_features()
	_tunnel()
	if _aborted(): return
	_commit_chunks()
	if detail:
		_gst.generate_normals()
		var gm := MeshInstance3D.new()
		gm.name = "SceneryGlow"
		gm.mesh = _gst.commit()
		_gmat = ShaderMaterial.new()
		_gmat.shader = RetroMaterials.shader()
		_gmat.set_shader_parameter("use_vertex_color", true)
		_gmat.set_shader_parameter("roughness", 0.6)
		_gmat.set_shader_parameter("emission_strength", 1.5 if _night else 0.0)
		gm.material_override = _gmat
		add_child(gm)
	kit.finish(self)
	palms.finish(self)
	if detail and district_id != "ponte":
		_pedestrians()
	var sky := RioSkyline.new()
	sky.district = self
	add_child(sky)
	if _detached:
		sky.build()


# ---------------------------------------------------------------- path queries

func _build_curve() -> void:
	curve = Curve3D.new()
	curve.bake_interval = 2.0
	var pts: Array = POINTS.get(district_id, POINTS.aterro)
	var p3: Array[Vector3] = []
	for p in pts:
		p3.append(p if p is Vector3 else Vector3(p.x, 0.0, p.y))
	# Run-out: the path carries on past the old finish so the finish line stays where every job was
	# tuned (RUN_OUT before the new end) and a car crossing it flat out has room to pull up.
	var tail := p3[p3.size() - 1] - p3[p3.size() - 2]
	tail.y = 0.0
	p3.append(p3[p3.size() - 1] + tail.normalized() * (RUN_OUT - TUNNEL_DEPTH))
	for i in p3.size():
		var prev: Vector3 = p3[maxi(i - 1, 0)]
		var next: Vector3 = p3[mini(i + 1, p3.size() - 1)]
		var t := (next - prev) / 6.0
		curve.add_point(p3[i], -t, t)
	length = curve.get_baked_length()
	route_length = length - (RUN_OUT - TUNNEL_DEPTH)


func offset_of(world_pos: Vector3) -> float:
	return curve.get_closest_offset(_tl(world_pos))


func forward_at(s: float) -> Vector3:
	var a := curve.sample_baked(clampf(s - 1.5, 0.0, length))
	var b := curve.sample_baked(clampf(s + 1.5, 0.0, length))
	var f := b - a
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func right_at(s: float) -> Vector3:
	return forward_at(s).cross(Vector3.UP).normalized()


func point_at(s: float, lateral := 0.0) -> Vector3:
	var c := curve.sample_baked(clampf(s, 0.0, length))
	return _tg(c + right_at(s) * lateral)


func frame_at(s: float, lateral := 0.0, height := 0.0) -> Transform3D:
	var f := forward_at(s)
	return Transform3D(Basis.looking_at(f, Vector3.UP), point_at(s, lateral) + Vector3.UP * height)


func lateral_of(world_pos: Vector3, s: float) -> float:
	return (world_pos - point_at(s)).dot(right_at(s))


## Out of bounds (Daniel 2026-12-09: "reposition car back when out of bounds"; he was thrown off
## the road and drove out over the sea). sea_lat is the waterline's lateral (0 = no sea beside
## the route), set by _add_ocean. Returns "" when the car is fine, "sea" when it is in the water
## past the swash, "out" when it is far off the route or has fallen below it.
var sea_lat := 0.0
const OOB_LATERAL := ROAD_HALF + WALK + 60.0   ## past the facades on a street with no sea
const OOB_DROP := 12.0                         ## metres under the road: fell off a ledge or the bridge
const SEA_DROP := 3.0                          ## metres under the road before a car beside it is in the bay


## On the drivable road or its sidewalk (plus a metre of kerb) and not fallen below it: the one
## place no out-of-bounds rule may fire. Spawns all land here (tools/spawn_sea_test.tscn).
func on_road(world_pos: Vector3, s := NAN, lat := NAN) -> bool:
	if is_nan(s):
		s = offset_of(world_pos)
	if is_nan(lat):
		lat = lateral_of(world_pos, s)
	return absf(lat) <= ROAD_HALF + WALK + 1.0 and world_pos.y > point_at(s).y - SEA_DROP

func out_of_bounds(world_pos: Vector3) -> String:
	var s := offset_of(world_pos)
	var road := point_at(s)
	var lat := lateral_of(world_pos, s)
	# On the road or its sidewalk, at or above the surface: never the sea, whatever the absolute
	# height (2026-12-14: the Ponte's toll plaza and Niterói landing sit at y = 0, so every car
	# resting there, the player's included, read as "Caiu no mar!" the moment it spawned).
	if not on_road(world_pos, s, lat):
		if sea_lat != 0.0 and lat * signf(sea_lat) > absf(sea_lat) + 6.0:
			return "sea" if world_pos.y < 3.0 else ""      # still falling off a ledge: wait for the splash
		# The bridge: the bay is everywhere below the deck. In the water means under the surface
		# (y < 0.5, the bay sits at -1) AND well below the road, so the plaza ends at sea level
		# only count once the car has dropped past the water.
		if district_id == "ponte" and world_pos.y < minf(0.5, road.y - SEA_DROP):
			return "sea"
	if world_pos.y < road.y - OOB_DROP and district_id != "ponte":   # off the bridge: fall to the water
		return "out"
	var seaward := sea_lat != 0.0 and lat * signf(sea_lat) > 0.0
	if absf(lat) > OOB_LATERAL and not seaward:
		return "out"
	# Past either end of the route (beyond the run-out tunnels).
	var past := (world_pos - road).dot(forward_at(s))
	if (s <= 0.5 and past < -40.0) or (s >= length - 0.5 and past > 40.0):
		return "out"
	return ""


## Off the drivable road (Daniel 2026-12-09: "off the road? can't get back anyways, so it should
## just spawn back"): past the sidewalk and a little verge, and not at a Mirante balcony. The run
## puts a car back when it stays off the road (RunController._out_of_bounds).
const OFF_ROAD_LAT := ROAD_HALF + WALK + 3.0

func off_road(world_pos: Vector3) -> bool:
	var s := offset_of(world_pos)
	if absf(lateral_of(world_pos, s)) <= OFF_ROAD_LAT:
		return false
	for m in mirantes:
		if world_pos.distance_to(m) < 40.0:
			return false
	return true

## Where the car goes back after leaving the map: on the road abreast of where it left, facing
## along the route (Zone overrides this with the nearest street).
func reset_frame(p: Vector3, _face: Vector3) -> Transform3D:
	var s := clampf(offset_of(p), 2.0, length - 2.0)
	var lat := clampf(lateral_of(p, s), -6.0, 6.0)
	return frame_at(s, lat, 0.9)

## Where an AI wanting lateral `lat` at path offset `s` should actually drive: out of closed
## lanes and off the median kerb.
func steer_clear(s: float, lat: float) -> float:
	for c in closures:
		if s > c[0] and s < c[1] and lat * c[2] > 2.0:
			lat = c[2] * 1.75
	for m in medians:
		var half: float = m[2] if m.size() > 2 else 1.8
		if s > m[0] and s < m[1] and absf(lat) < half:
			var sd := signf(lat) if lat != 0.0 else -1.0
			lat = sd * (LANES[3] if half >= 3.0 else half)      # islands go to the outer lanes
	for b in blocks:
		if s > b[0] and s < b[1]:
			lat = b[2]
	return lat


## True inside (or within `margin` m of) a narrow or a branch: roadblocks and full-width spawns
## move out of these.
func special_at(s: float, margin := 40.0) -> bool:
	for a in narrows + branches:
		if s > a[0] - margin and s < a[1] + margin:
			return true
	return false


func narrow_at(s: float, margin := 0.0) -> bool:
	for a in narrows:
		if s > a[0] - margin and s < a[1] + margin:
			return true
	return false


## The first offset at or after `s` that is clear of narrows and branches.
func clear_s(s: float, margin := 40.0) -> float:
	var guard := 0
	while special_at(s, margin) and guard < 40:
		s += 20.0
		guard += 1
	return s


## Slow civilian traffic in the way of a car at (s, lat) doing v m/s: returns the lateral to
## swing out to (another lane, or the same one when every gap is shut) and the speed cap that
## keeps it off the bumper (INF when the road is clear).
func avoid_traffic(me: Node, s: float, lat: float, v: float) -> Vector2:
	var reach := clampf(v * 3.0, 30.0, 140.0)
	var block := _blocker(me, s, lat, reach)
	if block.is_empty():
		return Vector2(lat, INF)
	var gap: float = block[1] - s
	var best := lat
	var best_d := gap
	var best_b := []
	# Candidates are lane centres, nearest first. (They were lat +-3.5/7: a race line between two
	# lanes, 0.875, then only ever tried off-lane spots, which a narrow closes, so a rival sat
	# behind a 50 km/h car through the whole Lapa narrow; loop_test lapa_pega 2026-12-08.)
	var cands: Array = LANES.duplicate()
	cands.sort_custom(func(x, y): return absf(x - lat) < absf(y - lat))
	for cand in cands:
		if absf(cand - lat) < 1.5 or steer_clear(s + 20.0, cand) != cand:
			continue
		if cand * lat < 0.0 and absf(lat) > 1.0 and _island_near(s - 5.0, s + 45.0):
			continue      # never across an island (a rival cut over a branch nose at 120 km/h); low medians are fair game
		var b := _blocker(me, s - 10.0, cand, reach + 10.0)
		var d: float = reach + 10.0 if b.is_empty() else b[1] - s
		if d > best_d + 12.0 and (b.is_empty() or b[1] - s > 6.0):
			best_d = d
			best = cand
			best_b = b
	# Speed from which a firm 6 m/s² stop ends 12 m behind the slow car.
	var lead_v: float = maxf(0.0, block[3])
	var cap := sqrt(lead_v * lead_v + 2.0 * 6.0 * maxf(0.0, gap - 12.0))
	if best != lat:
		# Going round: the cap is whatever sits in the new lane, not the car being passed. (It was
		# max(cap, 0.9 v), which bled speed every tick until the passer sat beside the slow car:
		# loop_test final_coronel 2026-12-08 rode beside a bus at 50 km/h for 15 s.) The caller
		# still brakes for what is where the car actually is while it moves across.
		cap = INF
		if not best_b.is_empty():
			var bv: float = maxf(0.0, best_b[3])
			cap = sqrt(bv * bv + 2.0 * 6.0 * maxf(0.0, float(best_b[1]) - s - 12.0))
	return Vector2(best, cap)


## A branch island or the Arcos pier island between s0 and s1 (medians with their own width);
## the low planted medians (no width given) can be driven over.
func _island_near(s0: float, s1: float) -> bool:
	for m in medians:
		if m.size() > 2 and s1 > m[0] and s0 < m[1]:
			return true
	return false


## Speed cap for the car straight ahead in this lane only (no lane change considered).
func blocker_cap(me: Node, s: float, lat: float, v: float) -> float:
	var block := _blocker(me, s, lat, clampf(v * 3.0, 30.0, 140.0))
	if block.is_empty():
		return INF
	var lead_v: float = maxf(0.0, block[3])
	return sqrt(lead_v * lead_v + 2.0 * 6.0 * maxf(0.0, float(block[1]) - s - 12.0))


func _blocker(me: Node, s: float, lat: float, reach: float) -> Array:
	var best := []
	var bd := reach
	# Civilians and parked wrecks, plus (2026-12-10, Daniel: "I don't think they see each other")
	# the car's own side: a hostile queues behind or goes round a teammate instead of rear-ending it.
	var my_team: int = (me as BBVehicle).team if me is BBVehicle else -1
	for i in traffic_info:
		if i[0] == me or (i[4] != 4 and i[4] != my_team):
			continue
		var ds: float = i[1] - s
		if ds > -4.0 and ds < bd and absf(i[2] - lat) < 2.3:
			bd = ds
			best = i
	return best


## Tightest bend radius between s0 and s1 (metres), for AI corner speed.
func min_radius(s0: float, s1: float) -> float:
	var r := 1.0e6
	var step := 8.0
	var s := s0
	while s < s1:
		var a := forward_at(s)
		var b := forward_at(s + step)
		var ang := a.angle_to(b)
		if ang > 0.0001:
			r = minf(r, step / ang)
		s += step
	return r


## The path as 2D points (x, z) for the map and minimap.
func polyline_2d(step := 20.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := 0.0
	while s <= length:
		var p := point_at(s)
		out.append(Vector2(p.x, p.z))
		s += step
	return out


static func path_preview(id: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in POINTS.get(id, POINTS.aterro):
		out.append(Vector2(p.x, p.z) if p is Vector3 else p)
	return out


# ---------------------------------------------------------------- geometry helpers

func _obox(xf: Transform3D, size: Vector3, col: Color) -> void:
	_route(xf.origin)
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
	_st.set_color(col)
	for f in faces:
		var a: Vector3 = xf * c[f[0]]
		var b: Vector3 = xf * c[f[1]]
		var cc: Vector3 = xf * c[f[2]]
		var d: Vector3 = xf * c[f[3]]
		for p in [a, b, cc, a, cc, d]:
			_st.add_vertex(p)


## One triangle, wound so it faces `out` (the scenery shader culls back faces).
func _tri_out(a: Vector3, b: Vector3, c: Vector3, col: Color, out: Vector3) -> void:
	_route((a + b + c) / 3.0)
	_st.set_color(col)
	if (b - a).cross(c - a).dot(out) < 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		_st.add_vertex(v)


## Street props (2026-12-08): every lamp, orelhão, banca, bench and bin goes to StreetProps, which
## draws them as MultiMeshes and breaks them when a car hits them. `road` points at the road.
func _street_props() -> Node3D:
	if props == null:
		props = _PROPS.new()
		props.host = self
		props.lamp_tint = lamp_tint()
		_prng.seed = hash(district_id) + 77
		add_child(props)
		props.set_night(_night)
		if _detached:
			_props_finish = true          # finished at the end of build_detached, on the worker
		else:
			props.finish.call_deferred()
	return props


func _prop_xf(p: Vector3, road: Vector3) -> Transform3D:
	var x := Vector3(road.x, 0.0, road.z).normalized()
	if x.length() < 0.5:
		x = Vector3.RIGHT
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), p)


## The 1971 orelhão (art/street_props_art.gd): egg-shaped fibreglass hood, orange outside, cream
## inside, the grey phone with its dial on the back wall. `away` points from the pavement to the
## road; the hood opens onto the pavement. Often two or three stand in a row.
func _orelhao(p: Vector3, b: Basis, away: Vector3) -> void:
	var sp := _street_props()
	var along := b.z.normalized()
	sp.add("orelhao", _prop_xf(p, away))
	var roll := _prng.randf()
	if roll < 0.35:
		sp.add("orelhao", _prop_xf(p + along * 1.25, away))
		if roll < 0.12:
			sp.add("orelhao", _prop_xf(p + along * 2.5, away))
	elif roll < 0.55:
		sp.add("mailbox", _prop_xf(p - along * 1.4, away))


## A DER-style overhead direction board (playtest 2026-12-06: it was a bare green slab): green
## sheet on a dark frame, white border, two lines of white "lettering" blocks and arrows,
## painted the same on both faces. Lettering is abstract bars, so no words to localise.
func _direction_sign(xf: Transform3D) -> void:
	var green := Color(0.06, 0.34, 0.18)
	var white := Color(0.93, 0.93, 0.88)
	_obox(xf, Vector3(7.0, 1.6, 0.12), green)
	_obox(xf.translated_local(Vector3(0, 0.86, 0)), Vector3(7.1, 0.1, 0.16), Color(0.2, 0.2, 0.2))
	for z in [-0.075, 0.075]:
		var f := xf.translated_local(Vector3(0, 0, z))
		for e in [-1.0, 1.0]:
			_obox(f.translated_local(Vector3(0, e * 0.7, 0)), Vector3(6.8, 0.06, 0.03), white)
			_obox(f.translated_local(Vector3(e * 3.38, 0, 0)), Vector3(0.06, 1.4, 0.03), white)
		var words := [[-2.2, 0.32, 1.5], [-0.6, 0.32, 0.9], [0.55, 0.32, 1.1], [-2.0, -0.22, 1.1], [-0.55, -0.22, 1.5]]
		for w in words:
			_obox(f.translated_local(Vector3(w[0], w[1], 0)), Vector3(w[2], 0.26, 0.03), white)
		# Arrows: straight on (right) and bear left (left end).
		_obox(f.translated_local(Vector3(2.5, -0.05, 0)), Vector3(0.14, 0.8, 0.03), white)
		for e in [-1.0, 1.0]:
			_obox(Transform3D(f.basis * Basis(Vector3.BACK, e * 0.75), f * Vector3(2.5 + e * 0.13, 0.25, 0)), Vector3(0.12, 0.42, 0.03), white)
		_obox(f.translated_local(Vector3(1.4, 0.05, 0)), Vector3(0.12, 0.8, 0.03), white)
		_obox(Transform3D(f.basis * Basis(Vector3.BACK, 0.75), f * Vector3(1.26, 0.38, 0)), Vector3(0.12, 0.4, 0.03), white)


## Start the chunked scenery: _st is a scenery tool until something swaps in another (the glow tool,
## a temporary mesh), and only scenery tools get re-routed by cell.
func _begin_chunks() -> void:
	_chunks = {}
	_chunk_of = {}
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_chunk_of[_st] = Vector2i(1 << 20, 0)


## Point _st at the scenery tool of the cell holding p (only while _st is a scenery tool).
func _route(p: Vector3) -> void:
	if not _chunk_of.has(_st):
		return
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	var st: SurfaceTool = _chunks.get(key)
	if st == null:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_chunks[key] = st
		_chunk_of[st] = key
	_st = st


## One MeshInstance3D per used cell, all sharing the vertex-colour material.
func _commit_chunks() -> void:
	var mat := RetroMaterials.vertex_colour()
	for key in _chunks:
		var st: SurfaceTool = _chunks[key]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Scenery_%d_%d" % [key.x, key.y]
		mi.mesh = st.commit()
		mi.material_override = mat
		add_child(mi)
	_chunks = {}
	_chunk_of = {}


## The same box on the glowing surface (lit at night).
func _gbox(xf: Transform3D, size: Vector3, col: Color) -> void:
	var keep := _st
	_st = _gst
	_obox(xf, size, col)
	_st = keep


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_route((a + c) * 0.5)
	_st.set_color(col)
	for p in [a, b, c, a, c, d]:
		_st.add_vertex(p)


## A strip along the path between two lateral offsets, at height y.
func _strip(l0: float, l1: float, y: float, col: Color, s0 := 0.0, s1 := -1.0, dash := 0.0) -> void:
	if s1 < 0.0:
		s1 = length
	var s := s0
	while s < s1:
		var e := minf(s + (dash if dash > 0.0 else STEP), s1)
		if dash <= 0.0 or int(s / dash) % 2 == 0:
			var a0 := point_at(s, l0) + Vector3.UP * y
			var a1 := point_at(s, l1) + Vector3.UP * y
			var b0 := point_at(e, l0) + Vector3.UP * y
			var b1 := point_at(e, l1) + Vector3.UP * y
			_quad(a0, b0, b1, a1, col)
		s = e


## The same strip, painted with a kit texture mapped in world metres.
const PATH_MAPPED := ["waves", "mosaic"]


func _tstrip(key: String, l0: float, l1: float, y: float, s0 := 0.0, s1 := -1.0) -> void:
	if s1 < 0.0:
		s1 = length
	var s := s0
	if key in PATH_MAPPED:
		# Calçadão pages follow the curve: u across the walk from the kerb, v along the road (4 m tiles).
		var u0 := (absf(l0) - ROAD_HALF) / 4.0
		var u1 := (absf(l1) - ROAD_HALF) / 4.0
		while s < s1:
			var e := minf(s + STEP, s1)
			kit.quad_uv(key + "_path", [point_at(s, l0) + Vector3.UP * y, point_at(e, l0) + Vector3.UP * y,
				point_at(e, l1) + Vector3.UP * y, point_at(s, l1) + Vector3.UP * y],
				[Vector2(u0, s / 4.0), Vector2(u0, e / 4.0), Vector2(u1, e / 4.0), Vector2(u1, s / 4.0)])
			s = e
		return
	while s < s1:
		var e := minf(s + STEP, s1)
		kit.quad(key, point_at(s, l0) + Vector3.UP * y, point_at(e, l0) + Vector3.UP * y,
			point_at(e, l1) + Vector3.UP * y, point_at(s, l1) + Vector3.UP * y)
		s = e


func _static_box(xf: Transform3D, size: Vector3, surface := "concrete") -> void:
	var sb := StaticBody3D.new()
	sb.transform = xf
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.set_meta("surface_name", surface)
	sb.set_meta("surface_grip", TrackKit.SURFACES.get(surface, 1.0))
	add_child(sb)


# ---------------------------------------------------------------- build

const HILLY := ["porto", "santa_teresa", "ponte"]
## Raised over flat ground: the road body is the collision, the ground stays at 0 (the beach).
const RAISED := ["copacabana", "niemeyer", "niteroi"]
const ROAD_SURFACE := {"santa_teresa": "cobble"}
const DISPLAY_NAMES := {"aterro": "Aterro", "lapa": "Lapa", "copacabana": "Copacabana", "porto": "Porto e Av. Brasil",
	"santa_teresa": "Santa Teresa", "ponte": "Ponte Rio–Niterói", "niemeyer": "Av. Niemeyer e Joá", "niteroi": "Niterói"}


func _ground() -> void:
	var hilly := district_id in HILLY
	var sb := StaticBody3D.new()
	sb.name = "Ground"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6000, 1, 7000)
	cs.shape = bs
	sb.position = Vector3(0, -0.5 - (80.0 if hilly else 0.0), -1500)
	sb.add_child(cs)
	sb.set_meta("surface_name", ROAD_SURFACE.get(district_id, "asphalt"))
	sb.set_meta("surface_grip", TrackKit.SURFACES.get(ROAD_SURFACE.get(district_id, "asphalt"), 1.0))
	add_child(sb)
	var grass: Color = {"aterro": Color(0.30, 0.42, 0.20), "copacabana": Color(0.78, 0.72, 0.56), "porto": Color(0.36, 0.34, 0.30),
		"niemeyer": Color(0.34, 0.32, 0.30), "niteroi": Color(0.76, 0.68, 0.50),
		"santa_teresa": Color(0.24, 0.36, 0.18)}.get(district_id, Color(0.32, 0.30, 0.27))
	if hilly:
		_road_body()
		# The hillside: the ground follows the road out to the buildings, then falls away.
		for side in [-1.0, 1.0]:
			if district_id == "ponte":
				break
			var l0: float = side * (ROAD_HALF + WALK)
			var l1: float = side * (ROAD_HALF + WALK + 70.0)
			_tstrip("lawn" if district_id == "santa_teresa" else "concrete", minf(l0, l1), maxf(l0, l1), -0.05)
		if district_id == "ponte":
			_ponte_water()
		else:
			_quad(Vector3(-3000, -60, 2000), Vector3(3000, -60, 2000), Vector3(3000, -60, -5000), Vector3(-3000, -60, -5000), grass.darkened(0.3))
	else:
		_quad(Vector3(-3000, 0, 2000), Vector3(3000, 0, 2000), Vector3(3000, 0, -5000), Vector3(-3000, 0, -5000), grass)
		if district_id in RAISED:
			_road_body()
			_raised_sides()


## Hilly districts: the road surface itself is the collision, a trimesh following every climb and crest.
func _road_body() -> void:
	var faces := PackedVector3Array()
	var w := ROAD_HALF + WALK + 1.0
	var s := 0.0
	while s < length:
		var e := minf(s + 3.0, length)
		var a0 := _tl(point_at(s, -w))
		var a1 := _tl(point_at(s, w))
		var b0 := _tl(point_at(e, -w))
		var b1 := _tl(point_at(e, w))
		faces.append_array([a0, b0, b1, a0, b1, a1])
		s = e
	var sb := StaticBody3D.new()
	sb.name = "RoadBody"
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	sb.add_child(cs)
	var surf: String = ROAD_SURFACE.get(district_id, "asphalt")
	sb.set_meta("surface_name", surf)
	sb.set_meta("surface_grip", TrackKit.SURFACES.get(surf, 1.0))
	add_child(sb)


## Raised districts: the city side is a paved terrace at road height with a retaining face at its
## back; the sea side drops 10 m to the sand down a seawall with buttresses and drain arches.
func _raised_sides() -> void:
	var cliff := district_id == "niemeyer"
	var wall := Color(0.70, 0.67, 0.60) if not cliff else Color(0.44, 0.41, 0.38)
	var stain := Color(0.52, 0.50, 0.46) if not cliff else Color(0.30, 0.29, 0.27)
	var back := ROAD_HALF + WALK + 70.0
	var sea := ROAD_HALF + WALK + 0.8
	if not cliff:
		_tstrip("paving", -back, -(ROAD_HALF + WALK), -0.05)
	var s := 0.0
	var i := 0
	var open_from := joa_s() if cliff else length + 1.0
	while s < length:
		var e := minf(s + STEP, length)
		if s >= open_from:
			s = e
			continue
		var a := point_at(s, sea)
		var b := point_at(e, sea)
		if a.y > 0.3 or b.y > 0.3:
			var a0 := Vector3(a.x, 0.0, a.z)
			var b0 := Vector3(b.x, 0.0, b.z)
			_quad(a + Vector3.UP * 0.02, b + Vector3.UP * 0.02, b0, a0, wall if i % 2 == 0 else wall.darkened(0.04))
			# A dark tide-and-rain band along the foot.
			var o := right_at(s) * 0.05
			_quad(a0 + o + Vector3.UP * minf(1.4, a.y), b0 + o + Vector3.UP * minf(1.4, b.y), b0 + o + Vector3.UP * 0.01, a0 + o + Vector3.UP * 0.01, stain)
			if cliff:
				s = e
				i += 1
				continue
			var ca := point_at(s, -back)
			var cb := point_at(e, -back)
			_quad(Vector3(ca.x, 0.0, ca.z), Vector3(cb.x, 0.0, cb.z), cb + Vector3.DOWN * 0.05, ca + Vector3.DOWN * 0.05, wall.darkened(0.1))
		s = e
		i += 1
	# Buttresses every 24 m and a drain arch every fourth bay, read from the sand and the air.
	s = 12.0
	i = 0
	while s < minf(length, open_from):
		var p := point_at(s, sea)
		if p.y > 2.0:
			var f := forward_at(s)
			var out := right_at(s)
			var b := Basis.looking_at(f, Vector3.UP)
			var foot := Vector3(p.x, 0.0, p.z)
			_obox(Transform3D(b, foot + out * 0.6 + Vector3.UP * p.y * 0.5), Vector3(1.2, p.y, 1.4), wall.lightened(0.05))
			_obox(Transform3D(b, foot + out * 0.45 + Vector3.UP * (p.y - 0.6)), Vector3(0.9, 0.5, 24.0), wall.lightened(0.08))
			if i % 4 == 2:
				_obox(Transform3D(b, foot + out * 0.04 + f * 12.0 + Vector3.UP * 1.1), Vector3(0.06, 2.2, 3.0), Color(0.16, 0.15, 0.14))
		s += 24.0
		i += 1


## A point on the flat ground (y = 0) beside the road: beach items under the raised avenue.
func _ground_at(s: float, lateral: float) -> Vector3:
	var p := point_at(s, lateral)
	if district_id in RAISED:
		p.y = 0.0
	return p


## _tstrip on the flat ground.
func _tstrip_ground(key: String, l0: float, l1: float, y: float, s0 := 0.0, s1 := -1.0) -> void:
	if s1 < 0.0:
		s1 = length
	var s := s0
	while s < s1:
		var e := minf(s + STEP, s1)
		kit.quad(key, _ground_at(s, l0) + Vector3.UP * y, _ground_at(e, l0) + Vector3.UP * y,
			_ground_at(e, l1) + Vector3.UP * y, _ground_at(s, l1) + Vector3.UP * y)
		s = e


func _road() -> void:
	_tstrip("cobble" if district_id == "santa_teresa" else "asphalt", -ROAD_HALF, ROAD_HALF, 0.02)
	# Lane dashes and edge lines.
	for l in [-3.5, 3.5]:
		_strip(l - 0.08, l + 0.08, 0.035, Color(0.9, 0.9, 0.85), 0.0, -1.0, 4.0)
	_strip(-0.12, 0.12, 0.035, Color(0.95, 0.78, 0.15))
	_strip(-ROAD_HALF + 0.3, -ROAD_HALF + 0.45, 0.035, Color(0.9, 0.9, 0.85))
	_strip(ROAD_HALF - 0.45, ROAD_HALF - 0.3, 0.035, Color(0.9, 0.9, 0.85))
	# Sidewalks: black-and-white wave stones on the seafront, plain stone in Lapa.
	# Sidewalks: wave stones on the beach side of Copacabana, mosaic along the Aterro park,
	# stone slabs everywhere else; a granite kerb between.
	for side in [-1.0, 1.0]:
		var l0: float = side * ROAD_HALF
		var l1: float = side * (ROAD_HALF + WALK)
		var key := "paving"
		if district_id == "copacabana":
			key = "waves" if side > 0.0 else "mosaic"
		elif district_id == "aterro":
			key = "waves" if side > 0.0 else "paving"     # the seafront calçadão (playtest 2026-12-08)
		elif district_id == "ponte":
			key = "concrete"
		_tstrip(key, minf(l0, l1), maxf(l0, l1), 0.03)
		if detail:
			_kerb(side)
		else:
			_strip(minf(l0, l0 + side * 0.25), maxf(l0, l0 + side * 0.25), 0.045, Color(0.72, 0.70, 0.66))


## Continuous walls just outside the sidewalks keep every car in the corridor.
func _walls() -> void:
	var wall_col := Color(0.62, 0.60, 0.55)
	var stripe := Color(0.95, 0.75, 0.10)
	for side in [-1.0, 1.0]:
		var l: float = side * (ROAD_HALF + WALK + 0.4)
		var s := 0.0
		var i := 0
		while s < length:
			var e := minf(s + STEP * 2.0, length)
			var a := point_at(s, l)
			var b := point_at(e, l)
			var mid := (a + b) * 0.5
			var f := (b - a)
			var seg := f.length() + 0.4
			var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), mid + Vector3.UP * 0.55)
			_static_box(xf, Vector3(0.8, 1.1, seg))
			_obox(xf, Vector3(0.8, 1.1, seg), wall_col if i % 2 == 0 else wall_col.darkened(0.06))
			_obox(xf.translated(Vector3.UP * 0.25), Vector3(0.82, 0.16, seg), stripe if i % 2 == 0 else Color(0.1, 0.1, 0.1))
			s = e
			i += 1
	# End caps.
	for s in [0.0, length]:
		var back := -1.0 if s == 0.0 else 1.0
		var xf := frame_at(s + back * 6.0, 0.0, 0.8)
		_static_box(xf, Vector3((ROAD_HALF + WALK) * 2.0 + 2.0, 1.6, 1.0))
		_obox(xf, Vector3((ROAD_HALF + WALK) * 2.0 + 2.0, 1.6, 1.0), Color(0.85, 0.85, 0.82))
		for k in 8:
			_obox(xf.translated_local(Vector3(-ROAD_HALF - WALK + 1.0 + k * 3.2, 0.2, -0.01 * back)), Vector3(1.6, 0.4, 1.02), Color(0.85, 0.1, 0.08))


func _lamp(s: float, lateral: float) -> void:
	var base := point_at(s, lateral)
	var inward := -signf(lateral) * right_at(s)
	# A galvanised cobra-head post (art/street_props_art.gd); breakable, and it goes dark when down.
	_street_props().add("lamp", _prop_xf(base, inward), -1, lamp_spots.size())
	lamp_spots.append(base + Vector3.UP * 9.3 + inward * 2.6)


func _palm(p: Vector3) -> void:
	# Coconut palms from the environment kit (EnvKit, 2026-12-05), drawn as MultiMeshes. Draws
	# exactly as many numbers from the layout RNG as the old greybox palm did (12), so the
	# roadworks, ramps and closures placed after the palms land where the jobs were tuned. The kit
	# palms are two to three times the old crowns, so only about half the spots get one.
	var r := RandomNumberGenerator.new()
	r.seed = _rng.randi()
	for i in 11:
		_rng.randf()
	if r.randf() < 0.45:
		return
	if district_id == "copacabana" and offset_of(p) < route_length * 0.035 + 15.0:
		return              # inside the Túnel Novo hill
	var v: int = [0, 1, 0, 3, 2, 1][r.randi() % 6]
	var sc := r.randf_range(0.8, 1.05) * (0.62 if v == 3 else 0.8)
	var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * sc)
	palms.add_palm(v, Transform3D(b, p + Vector3.DOWN * 0.2), offset_of(p))


const FACADES := [Color(0.90, 0.85, 0.70), Color(0.85, 0.62, 0.35), Color(0.62, 0.74, 0.80), Color(0.80, 0.45, 0.35),
	Color(0.92, 0.92, 0.88), Color(0.70, 0.78, 0.55), Color(0.95, 0.80, 0.45)]


## Inner-city streets (look revision 2026-12-06, Daniel: "feels like Cuba"; the target is Cidade de
## Deus): cement, dirty white, faded ochre, bare concrete, raw brick. The seafront and the landmarks
## keep FACADES. Awnings go to faded canvas; many shops just have a steel roll door.
const FACADES_INNER := [Color(0.60, 0.58, 0.54), Color(0.74, 0.71, 0.64), Color(0.70, 0.58, 0.38), Color(0.54, 0.53, 0.50),
	Color(0.60, 0.36, 0.26), Color(0.78, 0.70, 0.56)]
const AWNINGS_INNER := [Color(0.38, 0.42, 0.30), Color(0.52, 0.40, 0.26), Color(0.48, 0.46, 0.42), Color(0.30, 0.36, 0.42),
	Color(0.58, 0.48, 0.30)]
var awnings: Array = []          ## set by an inner-city scenery builder; empty = AWNINGS


## The Copacabana wall (2026-12-09, Daniel approved): white, cream, beige and grey slabs; colour
## only on awnings, tile panels and signs. Matches CityKit.WALLS from SEAFRONT_FROM.
const FACADES_SEAFRONT := [Color(0.93, 0.91, 0.86), Color(0.89, 0.85, 0.75), Color(0.82, 0.77, 0.66), Color(0.76, 0.76, 0.74),
	Color(0.86, 0.86, 0.84), Color(0.93, 0.91, 0.86), Color(0.89, 0.85, 0.75)]
const AWNINGS := [Color(0.85, 0.20, 0.15), Color(0.15, 0.45, 0.30), Color(0.95, 0.70, 0.15), Color(0.20, 0.35, 0.70),
	Color(0.90, 0.45, 0.10)]
const SHUTTERS := [Color(0.18, 0.42, 0.30), Color(0.20, 0.32, 0.60), Color(0.55, 0.20, 0.15), Color(0.85, 0.65, 0.20)]


## A block facing the road. Tall ones (Aterro, floor_h 3.2) are 60s/70s modernist slabs with
## balconies and a water tank on the roof; low ones (Lapa, floor_h 4) are colonial sobrados
## with white trim, coloured shutters and iron balconies. Most have a shop with an awning.
func _building(s: float, side: float, setback: float, width: float, depth: float, height: float, col: Color, floor_h := 3.2) -> void:
	var lat := side * (ROAD_HALF + WALK + setback + depth * 0.5)
	var base := point_at(s, lat)
	var face := -side * right_at(s)
	var b := Basis.looking_at(face, Vector3.UP)
	var xf := Transform3D(b, base + Vector3.UP * height * 0.5)
	_obox(xf, Vector3(width, height, depth), col)
	var front := base + face * (depth * 0.5)
	var across := -b.x                   # the viewer's right, standing in the road facing the front
	var wall_i := CityKit.wall_index(col)
	var warehouse := floor_h >= 5.5
	var colonial := floor_h >= 3.6 and not warehouse
	var shop := _deco.randf() < 0.65 and not warehouse
	var shop_h := floor_h if colonial else 4.2
	if warehouse:
		# Dock shed: corrugated front with a roll door and painted name, one texture across.
		var key := "warehouse_%d" % (_deco.randi() % 5)
		kit.panel(key, front + face * 0.03, across, width - 0.4, height - 0.6, Vector2(_deco.randi() % 2, 0), Vector2(_deco.randi() % 2 + width / 24.0, 1.0))
		if detail:
			# Steel frame showing through the sheet: columns every ~6 m, an eave with a gutter,
			# downpipes at the ends and a concrete plinth.
			var steel := col.darkened(0.45)
			var nc := maxi(2, int(width / 6.0))
			for i in nc + 1:
				var x := -width * 0.5 + 0.2 + (width - 0.4) * float(i) / nc
				_obox(Transform3D(b, front + b.x * x + Vector3.UP * (height * 0.5 - 0.3) + face * 0.12), Vector3(0.22, height - 0.6, 0.2), steel)
			_obox(Transform3D(b, front + Vector3.UP * (height - 0.25) + face * 0.45), Vector3(width + 0.6, 0.12, 0.9), col.darkened(0.3))
			_obox(Transform3D(b, front + Vector3.UP * (height - 0.42) + face * 0.86), Vector3(width + 0.6, 0.16, 0.16), Color(0.45, 0.45, 0.43))
			for e: float in [-0.5, 0.5]:
				_obox(Transform3D(b, front + b.x * (e * (width + 0.3)) + Vector3.UP * (height * 0.5 - 0.3) + face * 0.86), Vector3(0.12, height - 0.6, 0.12), Color(0.45, 0.45, 0.43))
			_obox(Transform3D(b, front + Vector3.UP * 0.3 + face * 0.08), Vector3(width, 0.6, 0.16), Color(0.62, 0.60, 0.56))
	if shop:
		# Ground floor: the painted shop strip (signs glow at night) under a striped awning.
		var bays := maxi(1, roundi((width - 1.0) / 3.2))
		var u0 := float(_deco.randi() % 8) / 8.0
		kit.panel(kit.shops_key(), front + face * 0.03, across, width - 1.0, shop_h - 0.4, Vector2(u0, 0), Vector2(u0 + bays / 8.0, 1))
		var aws: Array = AWNINGS if awnings.is_empty() else awnings
		var aw: Color = aws[_deco.randi() % aws.size()]
		var plain := not awnings.is_empty() and _deco.randf() < 0.6     # inner city: one faded canvas, no stripes
		var stripe := aw.lightened(0.25) if plain else Color(0.95, 0.93, 0.86)
		var slats := int((width - 1.0) / 0.9)
		var tilt := Basis(b.x, -0.32)
		for i in slats:
			var x := (i - (slats - 1) * 0.5) * 0.9
			_obox(Transform3D(tilt * b, front + b.x * x + Vector3.UP * (shop_h - 1.35) + face * 0.75), Vector3(0.9, 0.06, 1.6),
				aw if i % 2 == 0 or plain else stripe)
			if detail:
				# Scalloped valance hanging off the front edge, in the same stripes.
				var edge: Vector3 = front + b.x * x + Vector3.UP * (shop_h - 1.35) + face * 0.75 + (tilt * b) * Vector3(0, 0, -0.8)
				_obox(Transform3D(b, edge + Vector3.DOWN * 0.16), Vector3(0.9, 0.30, 0.04), aw if i % 2 == 0 or plain else stripe)
		if detail:
			_shop_detail(front, b, face, width, shop_h, aw)
	if colonial:
		var trim := Color(0.72, 0.70, 0.64) if wall_i >= CityKit.WORN_FROM else Color(0.96, 0.95, 0.90)
		var bays := maxi(1, roundi(width / 2.8))
		var y0 := shop_h if shop else 0.3
		var floors := maxi(1, int((height - 0.9 - y0) / floor_h))
		kit.panel(kit.colonial_key(wall_i), front + face * 0.03 + Vector3.UP * y0, across, width - 0.6, floors * floor_h,
			Vector2(0, 0), Vector2(bays / 2.0, floors / 2.0))
		# First-floor iron balconies stand out in 3D; cornice and pilasters in white.
		if detail:
			_colonial_detail(front, b, face, width, y0, floors, floor_h, bays, trim)
		else:
			for i in bays:
				var x := (i - (bays - 1) * 0.5) * ((width - 0.6) / bays)
				var at := front + b.x * x + Vector3.UP * y0
				_obox(Transform3D(b, at + face * 0.40 + Vector3.UP * 0.05), Vector3(1.6, 0.1, 0.8), Color(0.25, 0.25, 0.25))
		# Flanks: the same shuttered bays, seen where the row steps up or breaks for a side street.
		var bays_d := maxi(1, roundi((depth - 0.6) / 2.8))
		for e: float in [-1.0, 1.0]:
			var n: Vector3 = b.x * e
			kit.panel(kit.colonial_key(wall_i), base + n * (width * 0.5 + 0.03) + Vector3.UP * y0, Vector3.UP.cross(n), depth - 0.6, floors * floor_h,
				Vector2(0, 0), Vector2(bays_d / 2.0, floors / 2.0))
		if not shop and not awnings.is_empty() and width > 7.0 and _deco.randf() < 0.45:
			# Inner streets: posters and painted slogans on the ground floor (Rio reference doc 10).
			var pw := minf(width - 1.4, 9.0)
			kit.panel(kit.picha_key(wall_i), front + face * 0.05 + Vector3.UP * 0.05 + b.x * _deco.randf_range(-0.2, 0.2) * (width - pw), across, pw, pw * 0.25,
				Vector2(0, 0), Vector2(1, 1))
		_obox(Transform3D(b, front + Vector3.UP * (height - 0.4) + face * 0.15), Vector3(width + 0.2, 0.5, 0.3), trim)
		_obox(Transform3D(b, front + Vector3.UP * y0 + face * 0.1), Vector3(width + 0.1, 0.18, 0.22), trim)
		for e in [-0.5, 0.5]:
			_obox(Transform3D(b, front + b.x * (width * e) + Vector3.UP * height * 0.5 + face * 0.08), Vector3(0.35, height, 0.18), trim)
	elif not warehouse:
		var y0 := shop_h if shop else 0.8
		var floors := maxi(1, int((height - 1.0 - y0) / floor_h))
		var bays := maxi(1, roundi((width - 1.0) / 3.2))
		var u0 := float(_deco.randi() % 4)
		var v0 := float(_deco.randi() % 4)
		var seafront := wall_i >= CityKit.SEAFRONT_FROM
		var fkey := kit.slab_key(wall_i) if seafront else kit.modern_key(wall_i)
		kit.panel(fkey, front + face * 0.03 + Vector3.UP * y0, across, width - 1.0, floors * floor_h,
			Vector2(u0, v0) / 4.0, Vector2(u0 + bays, v0 + floors) / 4.0)
		if detail:
			_modern_detail(front, b, face, width, y0, floors, floor_h, bays, col)
		for fl in floors:
			if fl % 2 == 1 and width > 14.0:
				# Balcony slab with a parapet in front of every other floor.
				var y := y0 + fl * floor_h
				_obox(Transform3D(b, front + Vector3.UP * (y + 0.05) + face * 0.6), Vector3(width - 0.6, 0.16, 1.2), col.lightened(0.18))
				_obox(Transform3D(b, front + Vector3.UP * (y + 0.40) + face * 1.18), Vector3(width - 0.6, 0.55, 0.06), col.lightened(0.10))
		# The flanks get the same windows, so a tall block seen across a gap or over a lower
		# neighbour is not a flat painted slab.
		var bays_d := maxi(1, roundi((depth - 1.0) / 3.2))
		for e: float in [-1.0, 1.0]:
			var n: Vector3 = b.x * e
			var u1 := float(_deco.randi() % 4)
			kit.panel(fkey, base + n * (width * 0.5 + 0.03) + Vector3.UP * y0, Vector3.UP.cross(n), depth - 1.0, floors * floor_h,
				Vector2(u1, v0) / 4.0, Vector2(u1 + bays_d, v0 + floors) / 4.0)
		if wall_i == CityKit.BRICK and detail:
			# Auto-construção, never finished: the top slab with rebar sticking up for the next floor,
			# and an asbestos-cement water tank.
			var roof := front - face * (depth * 0.5) + Vector3.UP * height
			for i in int(width / 3.0):
				for j in 2:
					var rp := roof + b.x * (-width * 0.5 + 1.0 + i * 3.0) + face * (depth * (0.35 - 0.7 * j))
					_obox(Transform3D(b, rp + Vector3.UP * 0.6), Vector3(0.05, 1.2, 0.05), Color(0.36, 0.24, 0.16))
			_obox(Transform3D(b, roof + Vector3.UP * 0.7 + b.x * (width * 0.2)), Vector3(1.6, 1.2, 1.6), Color(0.56, 0.56, 0.54))
		if seafront and height > 34.0 and _deco.randf() < 0.3:
			# A hotel's name in neon on a steel frame at the roof's front edge (Copacabana night).
			var nw := minf(width * 0.85, 16.0)
			var nh := nw * 12.0 / 64.0
			var at := front + Vector3.UP * (height + 0.6) - face * 0.6
			kit.panel(kit.neon_key(), at, across, nw, nh, Vector2(0, 0), Vector2(1, 1))
			for e: float in [-0.45, 0.0, 0.45]:
				_obox(Transform3D(b, at + b.x * (e * nw) + Vector3.UP * 0.3 - face * 0.5), Vector3(0.12, 0.6 + nh, 0.12), Color(0.25, 0.25, 0.26))
		if height > 20.0:
			# Water tank and an aerial on the roof.
			var tp := base + Vector3.UP * (height + 1.6) + b.x * (_deco.randf_range(-0.3, 0.3) * width)
			_obox(Transform3D(b, tp), Vector3(3.0, 2.4, 3.0), Color(0.55, 0.55, 0.52))
			_obox(Transform3D(b, tp + Vector3.UP * 1.3 + face * 4.0), Vector3(0.08, 4.0, 0.08), Color(0.3, 0.3, 0.3))
	_obox(Transform3D(b, base + Vector3.UP * (height + 0.3)), Vector3(width + 0.3, 0.6, depth + 0.3), col.darkened(0.25))


## Pavement life on one side between s0 and s1: newsstands, orange phone hoods, bus shelters,
## benches and bins. The newsstands and shelters are solid.
func _street_furniture(side: float, s0: float, s1: float) -> void:
	var s := s0 + _deco.randf_range(10.0, 30.0)
	var lat := side * (ROAD_HALF + 1.2)
	while s < s1:
		var p := point_at(s, lat)
		var b := Basis.looking_at(forward_at(s), Vector3.UP)
		var pick := _deco.randi() % 5
		match pick:
			0:   # banca de jornal: a heavy box you can shove, so a crash never wedges a car
				_banca(p, b, side)
			1:   # orelhão
				_orelhao(p, b, -side * right_at(s))
			2:   # ponto de ônibus
				for z in [-1.6, 1.6]:
					_obox(Transform3D(b, p + Vector3.UP * 1.25 + forward_at(s) * z + side * right_at(s) * 0.4), Vector3(0.1, 2.5, 0.1), Color(0.2, 0.2, 0.2))
				_obox(Transform3D(b, p + Vector3.UP * 2.55 + side * right_at(s) * 0.2), Vector3(1.6, 0.12, 3.8), Color(0.25, 0.25, 0.25))
				_obox(Transform3D(b, p + Vector3.UP * 2.7 - side * right_at(s) * 0.55), Vector3(0.05, 0.3, 3.8), Color(0.95, 0.80, 0.10))
				_obox(Transform3D(b, p + Vector3.UP * 0.45 + side * right_at(s) * 0.45), Vector3(0.45, 0.08, 3.0), Color(0.55, 0.35, 0.2))
				# The stop's round plate on its post, and a bin.
				var road := -side * right_at(s)
				_street_props().add("sign", _prop_xf(p + forward_at(s) * 2.6 - road * 0.2, road), 0)
				_street_props().add("basket" if _prng.randf() < 0.6 else "drum", _prop_xf(p - forward_at(s) * 2.6, road))
			3:   # bench and bin, or a bar's tin table and crates, a hydrant, trash bags out for the lorry
				var road := -side * right_at(s)
				var sp := _street_props()
				if _prng.randf() < 0.25:
					sp.add("bar", _prop_xf(p + road * 0.2, road))
					sp.add("bags", _prop_xf(p + forward_at(s) * 1.9 - road * 0.3, road))
				else:
					sp.add("bench", _prop_xf(p, road))
				var roll := _prng.randf()
				var at := p + forward_at(s) * 1.6
				if roll < 0.5:
					sp.add("drum", _prop_xf(at, road))
				elif roll < 0.68:
					sp.add("basket", _prop_xf(at, road))
				elif roll < 0.84:
					sp.add("bags", _prop_xf(at - road * 0.3, road))
				else:
					sp.add("hydrant", _prop_xf(at + road * 0.5, road))
			_:   # a street tree in a square bed (was a placeholder green box on a pole: playtest 2026-12-06)
				_tree(p, _deco.randf_range(5.0, 6.5), _deco)
		s += _deco.randf_range(22.0, 55.0)


## Banca de jornal (art/street_props_art.gd): green steel cabinet, yellow roof, the hatch open on
## the road side over racks of magazines. Breakable: the roof tears off, magazines everywhere.
func _banca(p: Vector3, b: Basis, side: float) -> void:
	var road := -side * b.x
	var sp := _street_props()
	sp.add("banca", _prop_xf(p, road))
	var along := b.z.normalized()
	var roll := _prng.randf()
	if roll < 0.45:
		sp.add("drum", _prop_xf(p + along * 2.1 + road * 0.3, road))
	elif roll < 0.6:
		sp.add("bags", _prop_xf(p - along * 2.0, road))


## Aterro park life: beach-style kiosks with striped umbrellas and a few football pitches.
func _park_life() -> void:
	var s := 80.0
	while s < length - 120.0:
		var lat := ROAD_HALF + WALK + _deco.randf_range(10.0, 24.0)
		var p := point_at(s, lat)
		var b := Basis.looking_at(forward_at(s), Vector3.UP)
		if _deco.randf() < 0.3:
			# Pitch: white lines and two goals.
			var pw := 16.0
			var pl := 26.0
			for e in [-1.0, 1.0]:
				var g: Vector3 = p + forward_at(s) * e * pl * 0.5
				for z in [-1.8, 1.8]:
					_obox(Transform3D(b, g + Vector3.UP * 1.0 + right_at(s) * z), Vector3(0.12, 2.0, 0.12), Color(0.95, 0.95, 0.95))
				_obox(Transform3D(b, g + Vector3.UP * 2.0), Vector3(3.7, 0.12, 0.12), Color(0.95, 0.95, 0.95))
				_obox(Transform3D(b, p + Vector3.UP * 0.04 + forward_at(s) * e * pl * 0.5), Vector3(pw, 0.02, 0.15), Color(0.85, 0.88, 0.80))
			for e in [-1.0, 1.0]:
				_obox(Transform3D(b, p + Vector3.UP * 0.04 + right_at(s) * e * pw * 0.5), Vector3(0.15, 0.02, pl), Color(0.85, 0.88, 0.80))
			_obox(Transform3D(b, p + Vector3.UP * 0.035), Vector3(pw, 0.02, pl), Color(0.62, 0.52, 0.36))
			s += 70.0
			continue
		# Kiosk, with tables under umbrellas.
		_obox(Transform3D(b, p + Vector3.UP * 1.3), Vector3(2.6, 2.6, 2.6), Color(0.92, 0.90, 0.82))
		_obox(Transform3D(b, p + Vector3.UP * 2.8), Vector3(3.6, 0.3, 3.6), Color(0.85, 0.30, 0.15))
		_obox(Transform3D(b, p + Vector3.UP * 3.3), Vector3(1.4, 0.8, 1.4), Color(0.85, 0.30, 0.15))
		for k in 3:
			var u := p + right_at(s) * _deco.randf_range(-6.0, -3.0) + forward_at(s) * (k - 1) * 3.4
			var c: Color = AWNINGS[_deco.randi() % AWNINGS.size()]
			_obox(Transform3D(b, u + Vector3.UP * 1.1), Vector3(0.06, 2.2, 0.06), Color(0.85, 0.85, 0.85))
			_obox(Transform3D(b, u + Vector3.UP * 2.2 + forward_at(s) * 0.55), Vector3(2.2, 0.1, 1.1), c)
			_obox(Transform3D(b, u + Vector3.UP * 2.2 - forward_at(s) * 0.55), Vector3(2.2, 0.1, 1.1), Color(0.96, 0.94, 0.88))
			_obox(Transform3D(b, u + Vector3.UP * 0.7), Vector3(0.8, 0.06, 0.8), Color(0.95, 0.95, 0.95))
		s += _deco.randf_range(110.0, 190.0)


func _aterro_scenery() -> void:
	# City on the left: tall 60s/70s blocks.
	var s := 10.0
	while s < length - 90.0:
		var w := _rng.randf_range(16.0, 26.0)
		if int(s / 280.0) != int((s + w) / 280.0):
			_side_street(s + w * 0.5, -1.0)
			s += 22.0
			continue
		_building(s + w * 0.5, -1.0, 6.0 + _rng.randf() * 4.0, w, _rng.randf_range(16, 24), _rng.randf_range(14, 48),
			FACADES[_rng.randi() % FACADES.size()])
		s += w + _rng.randf_range(2.0, 8.0)
	_street_furniture(-1.0, 0.0, length - 90.0)
	_park_life()
	# Park on the right: lawn, palms, then the seawall and the bay.
	_tstrip("lawn", ROAD_HALF + WALK + 0.8, ROAD_HALF + WALK + 34.0, 0.02)
	_strip(ROAD_HALF + WALK + 34.0, ROAD_HALF + WALK + 37.0, 0.6, Color(0.70, 0.68, 0.62))
	_add_ocean(ROAD_HALF + WALK + 37.0, _OCEAN.BAY)
	# The park's very tall light masts (Rio reference doc enrichment 12; height unconfirmed, ~40 m):
	# slender steel shafts with a ring of lamps at the top, lit at night.
	var ms := 140.0
	while ms < length - 100.0:
		var mp := point_at(ms, ROAD_HALF + WALK + 22.0)
		var mb := Basis.looking_at(forward_at(ms), Vector3.UP)
		_obox(Transform3D(mb, mp + Vector3.UP * 0.6), Vector3(1.4, 1.2, 1.4), Color(0.60, 0.58, 0.54))
		_obox(Transform3D(mb, mp + Vector3.UP * 20.0), Vector3(0.55, 38.0, 0.55), Color(0.52, 0.53, 0.52))
		_obox(Transform3D(mb, mp + Vector3.UP * 39.2), Vector3(3.2, 0.5, 3.2), Color(0.40, 0.41, 0.40))
		_gbox(Transform3D(mb, mp + Vector3.UP * 38.8), Vector3(2.8, 0.25, 2.8), LAMP_MERCURY)
		ms += 300.0
	s = 15.0
	while s < length - 60.0:
		_palm(point_at(s, ROAD_HALF + WALK + _rng.randf_range(4.0, 28.0)))
		s += _rng.randf_range(14.0, 26.0)
	# The park's shade trees in loose groves, and rows of imperial palms on the city side.
	var tr := RandomNumberGenerator.new()
	tr.seed = 1965
	s = 40.0
	while s < length - 80.0:
		for g in tr.randi_range(1, 3):
			_tree(point_at(s + tr.randf_range(-12.0, 12.0), ROAD_HALF + WALK + tr.randf_range(8.0, 30.0)), tr.randf_range(6.5, 9.0), tr)
		s += tr.randf_range(55.0, 110.0)
	s = 300.0
	while s < length - 200.0:
		for k in 8:
			_imperial_palm(point_at(s + k * 9.0, -(ROAD_HALF + 2.2)), tr.randf_range(19.0, 23.0), tr)
		s += tr.randf_range(700.0, 1000.0)
	s = 20.0
	var k := 0
	while s < length - 40.0:
		_lamp(s, -(ROAD_HALF + WALK * 0.5) if k % 2 == 0 else ROAD_HALF + WALK * 0.5)
		s += 45.0
		k += 1
	_aterro_landmarks()
	# Boats on the bay.
	for i in 6:
		var p := point_at(_rng.randf_range(100, length - 100), ROAD_HALF + WALK + _rng.randf_range(80, 400))
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		_obox(Transform3D(b, p + Vector3.UP * 0.2), Vector3(3, 1.0, 9), Color(0.9, 0.9, 0.86))
		_obox(Transform3D(b, p + Vector3.UP * 1.0), Vector3(2, 0.8, 3), Color(0.3, 0.45, 0.6))


## The Aterro's two modernist landmarks near the Centro end (generic shapes after the real
## proportions): a long raw-concrete museum block lifted on a row of slanted portal frames, and
## a war memorial: two tall slender pillars holding a curved slab, an eternal flame at the foot.
func _aterro_landmarks() -> void:
	var raw := Color(0.66, 0.64, 0.60)
	var raw_dark := Color(0.48, 0.47, 0.44)
	var glass := Color(0.20, 0.26, 0.30)
	var sm := route_length * 0.10
	var fwd := forward_at(sm)
	var right := right_at(sm)
	var b := Basis(right, Vector3.UP, -fwd)
	var c := point_at(sm, ROAD_HALF + WALK + 30.0)
	var L := 130.0
	var D := 24.0
	# The block: glass band under a deep concrete box, roof slab.
	_obox(Transform3D(b, c + Vector3.UP * 9.0), Vector3(D - 4.0, 3.2, L - 6.0), glass)
	_obox(Transform3D(b, c + Vector3.UP * 12.4), Vector3(D, 3.6, L), raw)
	_obox(Transform3D(b, c + Vector3.UP * 14.4), Vector3(D + 0.6, 0.4, L + 0.6), raw_dark)
	# Portal frames: slanted legs from a narrow foot to the block's edges, a beam over the top.
	var n := 14
	for i in n:
		var z := -L * 0.5 + 4.0 + i * (L - 8.0) / (n - 1)
		for side: float in [-1.0, 1.0]:
			var foot := c + b * Vector3(side * 5.5, 0.0, z)
			var head := c + b * Vector3(side * (D * 0.5 + 0.6), 14.6, z)
			var mid := (foot + head) * 0.5
			var d := head - foot
			_obox(Transform3D(Basis.looking_at(d.normalized(), b.z), mid), Vector3(1.0, 0.7, d.length()), raw)
		_obox(Transform3D(b, c + b * Vector3(0, 14.9, z)), Vector3(D + 1.6, 0.6, 1.0), raw)
	# Pilotis floor: paving under the block, gardens either side.
	_obox(Transform3D(b, c + Vector3.UP * 0.06), Vector3(D + 8.0, 0.12, L + 8.0), Color(0.74, 0.72, 0.66))
	# The memorial a little further on.
	var sp := route_length * 0.17
	var bp := Basis(right_at(sp), Vector3.UP, -forward_at(sp))
	var mp := point_at(sp, ROAD_HALF + WALK + 22.0)
	_obox(Transform3D(bp, mp + Vector3.UP * 0.4), Vector3(26.0, 0.8, 18.0), Color(0.72, 0.70, 0.64))
	for x: float in [-2.6, 2.6]:
		_obox(Transform3D(bp, mp + bp * Vector3(x, 16.0, 0)), Vector3(1.1, 31.0, 1.6), Color(0.86, 0.85, 0.80))
	for k in 7:
		var a0 := lerpf(-0.6, 0.6, float(k) / 7.0)
		var a1 := lerpf(-0.6, 0.6, float(k + 1) / 7.0)
		var p0 := mp + bp * Vector3(sin(a0) * 6.0, 31.0 + cos(a0) * 1.8, 0)
		var p1 := mp + bp * Vector3(sin(a1) * 6.0, 31.0 + cos(a1) * 1.8, 0)
		var d := p1 - p0
		_obox(Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (p0 + p1) * 0.5), Vector3(4.0, 0.5, d.length() + 0.05), Color(0.86, 0.85, 0.80))
	_gbox(Transform3D(bp, mp + Vector3.UP * 1.2), Vector3(0.5, 0.6, 0.5), Color(1.0, 0.55, 0.15))
	flood_spots.append(mp + bp * Vector3(0, 2.0, 6.0))
	flood_spots.append(c + b * Vector3(-D * 0.5 - 6.0, 2.0, -30.0))
	flood_spots.append(c + b * Vector3(-D * 0.5 - 6.0, 2.0, 30.0))


## People on the pavements in the character-bible look: little groups at bars, bancas and bus
## stops (two or three together, one alone now and then), denser in Lapa and Copacabana, thin
## on the Porto's dock side. Static figures in a few MultiMeshes (CrowdKit), no collision.
func _pedestrians() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(district_id) + 404
	var gap: float = {"lapa": 26.0, "copacabana": 30.0, "santa_teresa": 40.0, "porto": 55.0}.get(district_id, 38.0)
	var near: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		# The Aterro's park side and the Porto's dock side see fewer people.
		var g := gap * (2.2 if side > 0.0 and district_id in ["aterro", "porto"] else 1.0)
		var s := r.randf_range(10.0, g)
		while s < length - 120.0:
			if not special_at(s, 12.0):
				var n := r.randi_range(1, 3)
				var lat := side * (ROAD_HALF + WALK * r.randf_range(0.55, 0.85))
				for k in n:
					near.append(point_at(s + k * r.randf_range(0.6, 0.9), lat + side * r.randf_range(-0.3, 0.4)))
			s += g * r.randf_range(0.6, 1.4)
	if near.is_empty():
		return
	# Period shirts: the Kodachrome palette, a lot of white and pale blue, some loud prints.
	# Wardrobe pass 2026-12-09 (Rio reference doc enrichment 11, O Agente Secreto costumes): mostly
	# earth tones and washed-out cotton, short sleeves; a few loud prints left for the 1978 Dancin'
	# Days look the fictional timeline allows.
	var shirts := [Color(0.90, 0.88, 0.82), Color(0.80, 0.74, 0.60), Color(0.62, 0.50, 0.32), Color(0.56, 0.36, 0.22),
		Color(0.70, 0.62, 0.36), Color(0.44, 0.46, 0.32), Color(0.58, 0.66, 0.74), Color(0.72, 0.30, 0.18),
		Color(0.36, 0.30, 0.26), Color(0.86, 0.62, 0.22)]
	var crowd := Node3D.new()
	crowd.name = "Pedestrians"
	add_child(crowd)
	CrowdKit.populate(crowd, near, [] as Array[Vector3], shirts, false, hash(district_id) % 997, "street", CrowdKit.STREET_CELL, CrowdKit.STREET_VIS)


## The bay under the bridge, at sea level far below the deck.
func _ponte_water() -> void:
	var o := _OCEAN.plane(Vector3(0, 0, -2250), Vector2(4500, 5200), -1.0, _OCEAN.BAY)
	o.top_level = true
	add_child(o)


## The sea beside the route (cityscape pass 2026-12-08): render/ocean.gdshader via world/ocean.gd.
## It sits just above the ground plane (the old "sea" strips sat under it and never showed).
func _add_ocean(shore_lat: float, preset: Dictionary) -> void:
	sea_lat = shore_lat
	var o := _OCEAN.along(self, shore_lat, 0.04, preset)
	o.top_level = true
	add_child(o)


## The bridge: box girder under the deck, piers down to the water every 80 m (taller on the
## crest), the steel central span painted blue-grey, lamps on both parapets, ships below.
func _ponte_scenery() -> void:
	var concrete := Color(0.70, 0.68, 0.63)
	var steel := Color(0.32, 0.42, 0.50)
	var w := (ROAD_HALF + WALK + 1.0) * 2.0
	var s := 0.0
	while s < length:
		var e := minf(s + STEP * 2.0, length)
		var a := point_at(s)
		var b := point_at(e)
		if a.y > 3.0:
			var mid := (a + b) * 0.5
			var f := (b - a)
			var central := absf(s - route_length * 0.5) < 260.0
			var depth := 4.0 if not central else 6.5
			var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), mid + Vector3.DOWN * (depth * 0.5 + 0.3))
			_obox(xf, Vector3(w * 0.8, depth, f.length() + 0.3), steel if central else concrete.darkened(0.08))
			_obox(xf.translated(Vector3.DOWN * depth * 0.5), Vector3(w + 1.0, 0.4, f.length() + 0.3), concrete.darkened(0.2))
		s = e
	# Piers: twin columns from the girder to the water.
	s = 60.0
	while s < length - 60.0:
		var p := point_at(s)
		if p.y > 6.0 and absf(s - route_length * 0.5) > 120.0:
			var bs := Basis.looking_at(forward_at(s), Vector3.UP)
			var h := p.y - 4.0 + 1.0
			for side in [-1.0, 1.0]:
				var c := point_at(s, side * 5.5)
				_obox(Transform3D(bs, Vector3(c.x, -1.0 + h * 0.5, c.z)), Vector3(3.2, h, 3.2), concrete)
			_obox(Transform3D(bs, Vector3(p.x, p.y - 4.6, p.z)), Vector3(w * 0.85, 1.6, 4.0), concrete.darkened(0.12))
			_obox(Transform3D(bs, Vector3(p.x, 0.2, p.z)), Vector3(w * 0.9, 2.4, 8.0), concrete.darkened(0.25))   # footing
		s += 80.0
	# The navigation span's two tall piers either side of the crest.
	for f: float in [-1.0, 1.0]:
		var cs: float = route_length * 0.5 + f * 150.0
		var p := point_at(cs)
		var bs := Basis.looking_at(forward_at(cs), Vector3.UP)
		_obox(Transform3D(bs, Vector3(p.x, -1.0 + (p.y - 6.0) * 0.5, p.z)), Vector3(w * 0.7, p.y - 6.0, 7.0), concrete)
	# Parapet lamps.
	s = 20.0
	var k := 0
	while s < length - 20.0:
		_lamp(s, -(ROAD_HALF + WALK * 0.5) if k % 2 == 0 else ROAD_HALF + WALK * 0.5)
		s += 50.0
		k += 1
	# Ships and a ferry crossing far below.
	for i in 9:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := point_at(_rng.randf_range(300, length - 300), side * _rng.randf_range(120, 900))
		p.y = -0.6
		var bs := Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4) + (PI * 0.5 if i % 3 == 0 else 0.0))
		var big := i % 3 != 2
		var hull := Vector3(14, 6, 90) if big else Vector3(10, 4, 30)
		_obox(Transform3D(bs, p + Vector3.UP * hull.y * 0.5), hull, Color(0.55, 0.12, 0.10) if big else Color(0.92, 0.92, 0.88))
		_obox(Transform3D(bs, p + Vector3.UP * (hull.y + 3.0) + bs.z * hull.z * 0.35), Vector3(hull.x * 0.8, 6.0, 12.0), Color(0.92, 0.90, 0.84))
		if big:
			for c in 4:
				_obox(Transform3D(bs, p + Vector3.UP * (hull.y + 1.3) + bs.z * (-30.0 + c * 12.0)), Vector3(hull.x * 0.9, 2.6, 11.0),
					[Color(0.2, 0.4, 0.6), Color(0.75, 0.45, 0.15), Color(0.3, 0.5, 0.3), Color(0.6, 0.6, 0.6)][c])
	_toll_plaza(90.0)


## Toll plaza: a canopy across the road on columns at the kerbs, booths on the pavements.
func _toll_plaza(s: float) -> void:
	var xf := frame_at(s)
	var w := (ROAD_HALF + WALK) * 2.0 + 2.0
	_obox(xf.translated_local(Vector3(0, 6.8, 0)), Vector3(w, 0.8, 12.0), Color(0.88, 0.86, 0.80))
	_obox(xf.translated_local(Vector3(0, 6.3, 0)), Vector3(w, 0.2, 12.2), Color(0.95, 0.70, 0.10))
	for side in [-1.0, 1.0]:
		var cx: float = side * (ROAD_HALF + WALK * 0.5)
		_obox(xf.translated_local(Vector3(cx, 3.2, 0)), Vector3(0.6, 6.4, 0.6), Color(0.6, 0.6, 0.58))
		_obox(xf.translated_local(Vector3(cx, 1.3, 3.0)), Vector3(2.4, 2.6, 2.4), Color(0.85, 0.82, 0.72))
		_obox(xf.translated_local(Vector3(cx, 1.7, 3.0)), Vector3(2.45, 0.8, 1.6), Color(0.35, 0.50, 0.60))


func _side_street(s: float, side: float) -> void:
	# A closed side street: police sawhorses across the gap in the wall line.
	var lat := side * (ROAD_HALF + WALK + 1.6)
	var f := forward_at(s)
	for k in 3:
		var p := point_at(s - 6.0 + k * 6.0, lat)
		var xf := Transform3D(Basis.looking_at(f, Vector3.UP), p + Vector3.UP * 0.9)
		_obox(xf, Vector3(0.2, 0.3, 4.5), Color(0.95, 0.95, 0.9))
		_obox(xf.translated(Vector3.UP * 0.01), Vector3(0.22, 0.12, 4.52), Color(0.85, 0.1, 0.08))
	var street := point_at(s, side * (ROAD_HALF + WALK + 30.0))
	_obox(Transform3D(Basis.looking_at(right_at(s), Vector3.UP), street + Vector3.UP * 0.03), Vector3(14, 0.02, 50), Color(0.22, 0.22, 0.22))


func _lapa_scenery() -> void:
	awnings = AWNINGS_INNER
	for side in [-1.0, 1.0]:
		var s := 6.0
		while s < length - 80.0:
			var w := _rng.randf_range(9.0, 14.0)
			var h := _rng.randf_range(8.0, 13.0)
			var col: Color = FACADES_INNER[_rng.randi() % FACADES_INNER.size()]
			if _deco.randf() < 0.33:
				# A grimy concrete block or a raw-brick infill between the sobrados.
				_building(s + w * 0.5, side, 0.6, w, 12.0, h * _deco.randf_range(1.3, 2.2), col, 3.0)
			else:
				_building(s + w * 0.5, side, 0.6, w, 12.0, h, col, 4.0)
			s += w + 0.3
	for side in [-1.0, 1.0]:
		_street_furniture(side, 0.0, length - 80.0)
	# The white arches cross the road at about a third of the way.
	_arcos_da_lapa(route_length * 0.42)
	var s := 12.0
	var k := 0
	while s < length - 40.0:
		_lamp(s, -(ROAD_HALF + WALK * 0.5) if k % 2 == 0 else ROAD_HALF + WALK * 0.5)
		s += 30.0
		k += 1


# ---------------------------------------------------------------- Arcos da Lapa

## A quad whose front face points along `out` (flips the winding when needed).
func _quad_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(out) < 0.0:
		_quad(a, d, c, b, col)
	else:
		_quad(a, b, c, d, col)


## The whitewashed double arcade carrying the bonde across the road, true to the real Arcos
## (2026-12-07; it had one wide modern span over the road): 22 identical bays in two tiers, tall
## round arches below and smaller round arches standing right over them, a cornice between the
## tiers, the deck on top at 18.3 m (rails and tram live in Landmarks "arcos"). The road goes
## through the arches as the streets do in Lapa: piers on the kerb lines and one on the centre
## line, on a short kerbed island the AI steers round (medians).
func _arcos_da_lapa(sa: float) -> void:
	var across := right_at(sa)
	var fwd := forward_at(sa)
	var o := point_at(sa)
	var at := func(x: float, y: float, z: float) -> Vector3: return o + across * x + Vector3.UP * y + fwd * z
	var b := Basis(across, Vector3.UP, fwd)        # x along the arcade, z through it
	var white := Color(0.93, 0.92, 0.87)
	var grime := Color(0.80, 0.78, 0.72)
	var stain := Color(0.70, 0.68, 0.62)
	var T := 3.2                                    # wall thickness
	var BAY := 8.0                                  # pier centres: x = 0, ±8 (kerb lines), ±16 ...
	var N := 11                                     # bays each side of the centre pier
	var L := BAY * N
	var PW := 1.9                                   # lower pier width
	var lo_spring := 8.4                            # lower arches: span 6.1, crown 11.45
	var lo_top := 11.9                              # lower cornice bottom
	var hi_base := 12.5                             # lower cornice top
	var PW2 := 2.3                                  # upper piers a little wider, so the upper arches are smaller
	var hi_spring := 14.4                           # upper arches: span 5.7, crown 17.25
	var deck0 := 17.7
	var deck1 := 18.3
	for k in range(-N, N + 1):
		var x := k * BAY
		# lower pier with its plinth and a weathering streak at the foot
		var pier_xf := Transform3D(b, at.call(x, lo_spring * 0.5, 0.0))
		_obox(pier_xf, Vector3(PW, lo_spring, T), white if absi(k) % 4 != 2 else grime)
		_obox(Transform3D(b, at.call(x, 0.5, 0.0)), Vector3(PW + 0.4, 1.0, T + 0.4), stain)
		_obox(Transform3D(b, at.call(x, lo_spring - 0.15, 0.0)), Vector3(PW + 0.3, 0.3, T + 0.2), grime)     # impost
		if absi(k) <= 1:
			_static_box(pier_xf, Vector3(PW, lo_spring, T), "concrete")
		# upper pier, straight over the lower one
		_obox(Transform3D(b, at.call(x, (hi_base + hi_spring) * 0.5, 0.0)), Vector3(PW2, hi_spring - hi_base, T), white)
		_obox(Transform3D(b, at.call(x, hi_spring - 0.12, 0.0)), Vector3(PW2 + 0.25, 0.24, T + 0.15), grime)
		if k < N:
			_arch_bay(at, x + PW * 0.5, x + BAY - PW * 0.5, lo_spring, lo_top, T, white, 0.0)
			_arch_bay(at, x + PW2 * 0.5, x + BAY - PW2 * 0.5, hi_spring, deck0, T, white, 0.0)
	# cornice between the tiers, and the deck with its parapets
	_obox(Transform3D(b, at.call(0.0, (lo_top + hi_base) * 0.5, 0.0)), Vector3(2.0 * L + PW, hi_base - lo_top, T + 0.5), grime)
	_obox(Transform3D(b, at.call(0.0, (deck0 + deck1) * 0.5, 0.0)), Vector3(2.0 * L + PW2, deck1 - deck0, T + 0.5), grime)
	for z: float in [-1.0, 1.0]:
		_obox(Transform3D(b, at.call(0.0, deck1 + 0.35, z * (T * 0.5 + 0.1))), Vector3(2.0 * L + PW2, 0.7, 0.25), white)
	# The centre pier stands on a short island; kerb and AI avoidance like the Aterro medians.
	_median(sa - 9.0, sa + 9.0)
	# Cars keep 2.4 m off the centre pier (1.9 m wide: an inner-lane car at 1.75 only just clears
	# it, a pickup or bus doesn't),
	# starting 150 m out (like the branches) so a car at 150 km/h is across in time (2026-12-08: rivals and traffic
	# hit the pier at 156 km/h and sat 12 s, the real reason lapa_pega margins ran 700+ m).
	medians.append([sa - 150.0, sa + 12.0, 2.4])
	# Floodlit at night from the pavements, as the real arches are.
	for x: float in [-12.0, 12.0, -36.0, 36.0, -60.0, 60.0]:
		for z: float in [-1.0, 1.0]:
			flood_spots.append(at.call(x, 1.5 if absf(x) < 20.0 else 3.0, z * (T * 0.5 + 5.0)))
	# Ends dropping into the hillside.
	for side: float in [-1.0, 1.0]:
		_obox(Transform3D(b, at.call(side * (L + 6.0), deck1 * 0.5, 0.0)), Vector3(12.0, deck1, T + 6.0), Color(0.42, 0.40, 0.34))


## One bay of arcade wall between x0 and x1: a round arch (or a segmental one when `sag` > 0,
## the rise above the springing) cut out of the wall that runs up to `top`. Both faces and the
## underside (soffit) of the arch.
func _arch_bay(at: Callable, x0: float, x1: float, spring: float, top: float, T: float, col: Color, sag: float) -> void:
	var half := (x1 - x0) * 0.5
	var cx := (x0 + x1) * 0.5
	var r := half
	var cy := spring
	if sag > 0.0:
		r = (half * half + sag * sag) / (2.0 * sag)
		cy = spring + sag - r
	var a0 := acos(clampf(-half / r, -1.0, 1.0))
	var a1 := acos(clampf(half / r, -1.0, 1.0))
	var n := 12 if sag <= 0.0 else 20
	var pts: Array[Vector2] = []
	for j in n + 1:
		var a := lerpf(a0, a1, float(j) / n)
		pts.append(Vector2(cx + r * cos(a), cy + r * sin(a)))
	var soffit := col.darkened(0.12)
	for zs: float in [-1.0, 1.0]:
		var z := zs * T * 0.5
		var out: Vector3 = at.call(0.0, 0.0, zs) - at.call(0.0, 0.0, 0.0)
		for j in n:
			var p0: Vector2 = pts[j]
			var p1: Vector2 = pts[j + 1]
			_quad_out(at.call(p0.x, p0.y, z), at.call(p1.x, p1.y, z), at.call(p1.x, top, z), at.call(p0.x, top, z), out, col)
	for j in n:
		var p0: Vector2 = pts[j]
		var p1: Vector2 = pts[j + 1]
		var mid := (p0 + p1) * 0.5
		var inward := Vector2(cx, cy) - mid
		var out3: Vector3 = (at.call(inward.x, inward.y, 0.0) as Vector3) - (at.call(0.0, 0.0, 0.0) as Vector3)
		_quad_out(at.call(p0.x, p0.y, -T * 0.5), at.call(p1.x, p1.y, -T * 0.5), at.call(p1.x, p1.y, T * 0.5), at.call(p0.x, p0.y, T * 0.5), out3, soffit)


func _lamps_every(gap: float) -> void:
	var s := 15.0
	var k := 0
	while s < length - 40.0:
		_lamp(s, -(ROAD_HALF + WALK * 0.5) if k % 2 == 0 else ROAD_HALF + WALK * 0.5)
		s += gap
		k += 1


## Copacabana: hotel and apartment slabs on the left, the wave promenade, then sand, kiosks,
## beach umbrellas, volleyball nets and the open sea on the right.
## Where the Copacabana buildings give way to the Leme rock and the cliff road.
func leme_s() -> float:
	return route_length * 0.86


func _copacabana_scenery() -> void:
	var bore_end := route_length * 0.035
	_bore(0.0, bore_end)     # Túnel Novo: the run starts in the bore and comes out onto the beach
	var s := 10.0
	while s < length - 90.0:
		if s > leme_s() or s < bore_end + 20.0:
			_rng.randf_range(14.0, 24.0)
			s += 20.0
			continue
		var w := _rng.randf_range(14.0, 24.0)
		if int(s / 320.0) != int((s + w) / 320.0):
			_side_street(s + w * 0.5, -1.0)
			s += 22.0
			continue
		_building(s + w * 0.5, -1.0, 3.0 + _rng.randf() * 3.0, w, _rng.randf_range(16, 22), _rng.randf_range(24, 58),
			FACADES_SEAFRONT[_rng.randi() % FACADES_SEAFRONT.size()])
		s += w + _rng.randf_range(1.0, 4.0)
	_street_furniture(-1.0, 0.0, length - 90.0)
	var shore := ROAD_HALF + WALK + 70.0
	_tstrip_ground("sand", ROAD_HALF + WALK + 0.8, shore - 6.5, 0.02, bore_end - 10.0, leme_s() + 60.0)
	_wet_band(shore, bore_end - 10.0, leme_s() + 60.0)
	_leme()
	_add_ocean(shore, _OCEAN.ATLANTIC)   # breaker rows, swash and foam come from the water shader
	# Beach life (Rio reference doc enrichment 6, 2026-12-09): the packed 1970s beach.
	var beach: Node3D = _BEACH.dress(self, bore_end + 30.0, leme_s() - 20.0, ROAD_HALF + WALK + 4.0, shore, 1.0, hash(district_id) + 70)
	add_child(beach)
	s = bore_end + 40.0
	var football_s := bore_end + 300.0
	while s < leme_s():
		var lat := ROAD_HALF + WALK + _deco.randf_range(14.0, 60.0)
		var p := _ground_at(s, lat)
		var b := Basis.looking_at(forward_at(s), Vector3.UP)
		var r := _deco.randf()
		if r < 0.25:
			# Volleyball net between two white posts.
			for e in [-1.0, 1.0]:
				_obox(Transform3D(b, p + Vector3.UP * 1.2 + forward_at(s) * e * 4.0), Vector3(0.1, 2.4, 0.1), Color(0.9, 0.9, 0.9))
			_obox(Transform3D(b, p + Vector3.UP * 2.2), Vector3(0.04, 0.8, 8.0), Color(0.95, 0.95, 0.92))
		elif r < 0.45:
			_barraca(_ground_at(s, ROAD_HALF + WALK + _deco.randf_range(3.0, 7.0)), b)
		s += _deco.randf_range(60.0, 120.0)
		if s > football_s:
			# Beach football on the hard sand near the water: timber goals and a game on.
			var fl := shore - 16.0
			for e in [-1.0, 1.0]:
				var gp := _ground_at(football_s + e * 18.0, fl)
				var gb := Basis.looking_at(forward_at(football_s), Vector3.UP)
				for w in [-1.0, 1.0]:
					_obox(Transform3D(gb, gp + Vector3.UP * 0.9 + right_at(football_s) * w * 1.6), Vector3(0.12, 1.8, 0.12), Color(0.86, 0.84, 0.78))
				_obox(Transform3D(gb, gp + Vector3.UP * 1.8), Vector3(3.3, 0.12, 0.12), Color(0.86, 0.84, 0.78))
			_BEACH._emit(beach.get_node("Day"), "standing", _BEACH.football(self, football_s, fl, _deco), 450.0)
			football_s += _deco.randf_range(420.0, 600.0)
	s = 25.0
	while s < length - 60.0:
		_palm(_ground_at(s, ROAD_HALF + WALK + _rng.randf_range(2.5, 5.0)))
		s += _rng.randf_range(30.0, 50.0)
	# Lifeguard posts on the sand every 700 m or so (art pass 2026-12-05): a white cabin on
	# stilts with a red band, a lookout deck, a flag on a pole, the post number on a board.
	var pr := RandomNumberGenerator.new()
	pr.seed = 1976
	var post_s := 260.0
	var num := 3
	while post_s < leme_s() - 60.0:
		_lifeguard_post(post_s, ROAD_HALF + WALK + pr.randf_range(28.0, 40.0), num)
		post_s += pr.randf_range(620.0, 780.0)
		num += 1
	_lamps_every(40.0)


## The wet band at the waterline (2026-12-09): dry sand fading to dark glossy wet sand over the
## last 7 m, a ragged tide line at its top; the swash of the ocean shader runs up over it.
func _wet_band(shore: float, s0: float, s1: float) -> void:
	var s := s0
	var l0 := shore - 6.5
	var l1 := shore + 0.6
	while s < s1:
		var e := minf(s + STEP, s1)
		kit.quad_uv("wetsand", [_ground_at(s, l0) + Vector3.UP * 0.02, _ground_at(e, l0) + Vector3.UP * 0.02,
			_ground_at(e, l1) + Vector3.UP * 0.02, _ground_at(s, l1) + Vector3.UP * 0.02],
			[Vector2(s / 6.0, 0.0), Vector2(e / 6.0, 0.0), Vector2(e / 6.0, 1.0), Vector2(s / 6.0, 1.0)])
		s = e


## A 1970s beach barraca at the foot of the seawall: a timber counter under a striped canvas
## roof on four poles, a cool box and a crate. (Fixed beach kiosks only came in 1983-86, so the
## period stall is a tent, per the Rio reference doc.)
func _barraca(p: Vector3, b: Basis) -> void:
	var wood := Color(0.52, 0.40, 0.28)
	var aw: Color = AWNINGS[_deco.randi() % AWNINGS.size()]
	_obox(Transform3D(b, p + Vector3.UP * 0.5), Vector3(2.4, 1.0, 0.8), wood)
	_obox(Transform3D(b, p + Vector3.UP * 1.02), Vector3(2.5, 0.06, 0.9), wood.lightened(0.15))
	for x in [-1.25, 1.25]:
		for z in [-0.9, 0.9]:
			_obox(Transform3D(b, p + b.x * x + b.z * z + Vector3.UP * 1.15), Vector3(0.06, 2.3, 0.06), Color(0.80, 0.78, 0.72))
	for i in 5:
		var x := -1.2 + i * 0.6
		_obox(Transform3D(b * Basis(Vector3.RIGHT, 0.12), p + b.x * x + Vector3.UP * 2.3), Vector3(0.6, 0.05, 2.1), aw if i % 2 == 0 else Color(0.95, 0.93, 0.86))
	_obox(Transform3D(b, p + b.x * 1.6 + Vector3.UP * 0.3), Vector3(0.6, 0.6, 0.45), Color(0.85, 0.85, 0.82))
	_obox(Transform3D(b, p - b.x * 1.6 + Vector3.UP * 0.2), Vector3(0.5, 0.4, 0.4), Color(0.62, 0.48, 0.30))


## The Leme end: the morro's granite face on the city side, boulders and surf where the sand
## ends, and the Mirante, a balcony on the sea side at the top of the climb.
func _leme() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1922
	var s0 := leme_s()
	var granite := [Color(0.46, 0.43, 0.40), Color(0.52, 0.49, 0.45), Color(0.40, 0.38, 0.36)]
	var green := [Color(0.20, 0.34, 0.16), Color(0.26, 0.40, 0.18), Color(0.16, 0.30, 0.14)]
	# Rock face rising from the back of the walk, ledges of scrub, the hill climbing behind.
	var s := s0 - 40.0
	var i := 0
	while s < length - TUNNEL_DEPTH + 10.0:
		var e := minf(s + 12.0, length)
		var ramp := clampf((s - s0 + 40.0) / 80.0, 0.0, 1.0)
		var h0 := (14.0 + 22.0 * sin(s * 0.013) + 10.0 * sin(s * 0.041)) * ramp
		var h1 := (14.0 + 22.0 * sin(e * 0.013) + 10.0 * sin(e * 0.041)) * ramp
		var l0 := -(ROAD_HALF + WALK + 1.2)
		var a := point_at(s, l0)
		var b := point_at(e, l0)
		var a2 := point_at(s, l0 - 6.0) + Vector3.UP * (h0 + 4.0)
		var b2 := point_at(e, l0 - 6.0) + Vector3.UP * (h1 + 4.0)
		var col: Color = granite[i % 3]
		_quad(a, b, b2, a2, col)
		var a3 := point_at(s, l0 - 60.0) + Vector3.UP * (h0 + 45.0)
		var b3 := point_at(e, l0 - 60.0) + Vector3.UP * (h1 + 45.0)
		_quad(a2, b2, b3, a3, green[i % 3] if i % 4 != 1 else col.darkened(0.1))
		if i % 3 == 0 and ramp > 0.5:
			_foliage(point_at(s, l0 - 4.0) + Vector3.UP * (h0 * 0.7 + 2.0), Vector3(6.0, 3.0, 8.0), r, 4, green)
		s = e
		i += 1
	# Boulders and surf at the foot of the cliff on the sea side.
	s = s0 + 20.0
	while s < length - 40.0:
		var p := _ground_at(s, ROAD_HALF + WALK + r.randf_range(6.0, 40.0))
		var rad := Vector3(r.randf_range(3.0, 7.0), r.randf_range(2.0, 4.5), r.randf_range(3.0, 7.0))
		_clump(p + Vector3.UP * rad.y * 0.4, rad, Basis(Vector3.UP, r.randf() * TAU), granite[r.randi() % 3], r)
		s += r.randf_range(8.0, 18.0)
	_mirante(route_length * 0.93)


## A balcony out over the drop: a paved bay on cantilevers with a white balustrade, a
## coin telescope, a coconut stall, benches, two flame trees; the curve of the beach behind.
func _mirante(s: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1950
	var len := 46.0
	var out := 14.0
	var white := Color(0.94, 0.93, 0.88)
	var lat0 := ROAD_HALF + WALK + 0.8
	var a := s - len * 0.5
	while a < s + len * 0.5:
		var e := a + 2.0
		var y := point_at(a).y
		var p0 := point_at(a, lat0)
		var p1 := point_at(e, lat0)
		var q0 := point_at(a, lat0 + out)
		var q1 := point_at(e, lat0 + out)
		kit.quad("paving", p0 + Vector3.UP * 0.03, p1 + Vector3.UP * 0.03, q1 + Vector3.UP * 0.03, q0 + Vector3.UP * 0.03)
		_quad(p0 + Vector3.DOWN * 0.6, p1 + Vector3.DOWN * 0.6, q1 + Vector3.DOWN * 0.6, q0 + Vector3.DOWN * 0.6, Color(0.60, 0.58, 0.54))
		_quad(q0 + Vector3.DOWN * 0.6, q1 + Vector3.DOWN * 0.6, q1, q0, Color(0.66, 0.64, 0.60))
		# Balustrade: rail and balusters on the outer edge.
		var f := (q1 - q0).normalized()
		var b := Basis.looking_at(f, Vector3.UP)
		_obox(Transform3D(b, (q0 + q1) * 0.5 + Vector3.UP * 1.05), Vector3(0.25, 0.12, 2.0), white)
		_obox(Transform3D(b, (q0 + q1) * 0.5 + Vector3.UP * 0.12), Vector3(0.3, 0.24, 2.0), white.darkened(0.1))
		for k in 3:
			_obox(Transform3D(b, q0.lerp(q1, (k + 0.5) / 3.0) + Vector3.UP * 0.55), Vector3(0.12, 0.85, 0.12), white)
		# Cantilever struts down into the rock every 6 m.
		if int(a) % 6 == 0:
			var foot := point_at(a, lat0 + 1.0) + Vector3.DOWN * 7.0
			var d := q0 + Vector3.DOWN * 0.6 - foot
			_obox(Transform3D(Basis.looking_at(d.normalized(), Vector3.FORWARD), (foot + q0) * 0.5), Vector3(0.5, 0.5, d.length()), Color(0.62, 0.60, 0.56))
		a = e
	# The gap in the sea-side wall leading onto it is just paint: the barrier stays (collision), the
	# Mirante is a beat to look at while driving past at speed.
	var c := point_at(s, lat0 + out * 0.5)
	var fb := Basis.looking_at(forward_at(s), Vector3.UP)
	var tel := point_at(s + 6.0, lat0 + out - 1.2)
	_obox(Transform3D(fb, tel + Vector3.UP * 0.6), Vector3(0.14, 1.2, 0.14), Color(0.2, 0.3, 0.25))
	_obox(Transform3D(fb.rotated(fb.x, -0.3), tel + Vector3.UP * 1.3), Vector3(0.24, 0.24, 0.7), Color(0.25, 0.40, 0.30))
	var stall := point_at(s - 12.0, lat0 + 4.0)
	_obox(Transform3D(fb, stall + Vector3.UP * 1.0), Vector3(1.8, 2.0, 2.4), Color(0.18, 0.50, 0.30))
	_obox(Transform3D(fb, stall + Vector3.UP * 2.2), Vector3(2.6, 0.12, 3.2), Color(0.95, 0.80, 0.20))
	for k in 6:
		_obox(Transform3D(fb, stall + Vector3.UP * 0.25 + fb.z * (1.6 + 0.3 * k)), Vector3(0.35, 0.35, 0.35), Color(0.30, 0.55, 0.20))
	for k in 2:
		_bench(frame_at(s - 4.0 + k * 9.0, lat0 + out - 3.0, 0.0), 1.0, r)
	palms.add_tree("flamboyant", 0, Transform3D(Basis().scaled(Vector3.ONE * 8.8), point_at(s - 18.0, lat0 + 3.0)))
	palms.add_tree("flamboyant", 1, Transform3D(Basis(Vector3.UP, 1.3).scaled(Vector3.ONE * 7.7), point_at(s + 18.0, lat0 + 3.0)))
	mirantes.append(c)


## Road profiles (research doc section 6, built 2026-12-08): which kind of road each stretch
## of a corridor is, as fractions of route_length. Dev and mission-design data: the mission
## builder reads it to pick jobs per stretch (profile_at). Visuals come from the builders.
const PROFILES := {
	"aterro": [[0.0, 1.0, "aterro_expressway"]],
	"copacabana": [[0.0, 0.035, "tunel"], [0.035, 0.15, "avenida_orla"], [0.15, 0.86, "orla_elevada"], [0.86, 1.0, "estrada_encosta"]],
	"lapa": [[0.0, 1.0, "rua_centro"]],
	"porto": [[0.0, 1.0, "avenida_porto"]],
	"santa_teresa": [[0.0, 1.0, "ladeira"]],
	"ponte": [[0.0, 0.15, "pedagio"], [0.15, 1.0, "ponte"]],
	"niemeyer": [[0.0, 0.12, "avenida_orla"], [0.12, 0.64, "estrada_encosta"], [0.64, 1.0, "elevado_duplo"]],
	"niteroi": [[0.0, 0.62, "avenida_orla"], [0.62, 1.0, "estrada_encosta"]],
}


func profile_at(s: float) -> String:
	var f := s / maxf(route_length, 1.0)
	for p in PROFILES.get(district_id, []):
		if f >= float(p[0]) and f < float(p[1]):
			return str(p[2])
	return "avenida"


## A covered stretch: concrete portals, a dark bore with a strip of lamps on the ceiling, the
## hill heaped over it. The existing barriers stay the walls, so collision is unchanged.
func _bore(s0: float, s1: float) -> void:
	var w := (ROAD_HALF + WALK) * 2.0 + 2.0
	var portal := Color(0.75, 0.72, 0.66)
	var rock := Color(0.32, 0.38, 0.26)
	for sp in [s0, s1]:
		var xf := frame_at(sp)
		_obox(xf.translated_local(Vector3(0, 7.4, 0)), Vector3(w + 6.0, 1.6, 2.5), portal)
		for side in [-1.0, 1.0]:
			_obox(xf.translated_local(Vector3(side * (w * 0.5 + 1.5), 3.5, 0)), Vector3(3.0, 7.0, 2.5), portal)
	var a := s0
	var k := 0
	while a < s1:
		var b := minf(a + 10.0, s1)
		var e := frame_at((a + b) * 0.5)
		var ln := b - a + 0.3
		_obox(e.translated_local(Vector3(0, 7.2, 0)), Vector3(w, 0.4, ln), Color(0.10, 0.10, 0.11))
		for side in [-1.0, 1.0]:
			_obox(e.translated_local(Vector3(side * (w * 0.5 + 0.2), 3.6, 0)), Vector3(0.4, 7.2, ln), Color(0.42, 0.42, 0.40) if k % 2 == 0 else Color(0.38, 0.38, 0.36))
			_obox(e.translated_local(Vector3(side * (w * 0.5 - 0.05), 1.0, 0)), Vector3(0.1, 2.0, ln), Color(0.80, 0.70, 0.30))
		if k % 2 == 0:
			_gbox(e.translated_local(Vector3(0, 6.95, 0)), Vector3(0.5, 0.1, 4.0), Color(1.0, 0.78, 0.45))
			lamp_spots.append(e.origin + Vector3.UP * 6.5)
		_obox(e.translated_local(Vector3(0, 13.0, 0)).rotated_local(Vector3.UP, 0.12 * (k % 3 - 1)), Vector3(w + 50.0, 11.0, ln * 1.6), rock.darkened(0.04 * (k % 3)))
		a = b
		k += 1


## Where the Icaraí seafront ends and the headland climb begins.
func headland_s() -> float:
	return route_length * 0.62


func _niteroi_scenery() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1573
	var hs := headland_s()
	# Icaraí: a wall of white and pastel 60s/70s slabs on the city side, shops at the foot.
	var s := 10.0
	while s < hs:
		var w := r.randf_range(16.0, 26.0)
		if int(s / 300.0) != int((s + w) / 300.0):
			_side_street(s + w * 0.5, -1.0)
			s += 22.0
			continue
		var col: Color = [Color(0.94, 0.93, 0.88), Color(0.90, 0.86, 0.76), Color(0.86, 0.90, 0.88), Color(0.95, 0.85, 0.70),
			Color(0.82, 0.84, 0.86)][r.randi() % 5]
		_building(s + w * 0.5, -1.0, 4.0 + r.randf() * 3.0, w, r.randf_range(16, 22), r.randf_range(30, 64), col)
		s += w + r.randf_range(1.5, 4.0)
	_street_furniture(-1.0, 0.0, hs)
	# Narrow beach, then the bay with Rio on the far side.
	var shore := ROAD_HALF + WALK + 34.0
	_tstrip_ground("sand", ROAD_HALF + WALK + 0.8, shore - 6.5, 0.02, 0.0, hs + 40.0)
	_wet_band(shore, 0.0, hs + 40.0)
	_add_ocean(shore, _OCEAN.BAY)
	add_child(_BEACH.dress(self, 40.0, hs - 20.0, ROAD_HALF + WALK + 3.0, shore, 0.45, hash(district_id) + 70))
	s = 30.0
	while s < hs:
		_palm(_ground_at(s, ROAD_HALF + WALK + r.randf_range(2.5, 6.0)))
		s += r.randf_range(26.0, 44.0)
	s = 60.0
	while s < hs - 40.0:
		_tree(point_at(s, -(ROAD_HALF + 1.4)), r.randf_range(6.0, 7.5), r)
		s += r.randf_range(60.0, 110.0)
	_itapuca(route_length * 0.38)
	# The headland: granite and scrub on the city side, the museum out on the point.
	_cliff_face(hs, length, r)
	s = hs
	while s < length - 40.0:
		var p := _ground_at(s, ROAD_HALF + WALK + r.randf_range(4.0, 30.0))
		var rad := Vector3(r.randf_range(3.0, 7.0), r.randf_range(2.0, 4.5), r.randf_range(3.0, 7.0))
		_clump(p + Vector3.UP * rad.y * 0.3, rad, Basis(Vector3.UP, r.randf() * TAU), [Color(0.50, 0.46, 0.42), Color(0.44, 0.41, 0.38)][r.randi() % 2], r)
		s += r.randf_range(10.0, 20.0)
	_saucer_museum(route_length * 0.84)
	_mirante(route_length * 0.80)
	# Boats moored off the beach.
	for i in 8:
		var p := _ground_at(r.randf_range(100.0, hs), ROAD_HALF + WALK + r.randf_range(70.0, 300.0))
		var b := Basis(Vector3.UP, r.randf() * TAU)
		_obox(Transform3D(b, p + Vector3.UP * 0.3), Vector3(2.6, 0.9, 7.5), Color(0.92, 0.90, 0.86))
		_obox(Transform3D(b, p + Vector3.UP * 1.0), Vector3(1.8, 0.7, 2.6), [Color(0.20, 0.40, 0.70), Color(0.80, 0.25, 0.15)][i % 2])
	_lamps_every(40.0)


## Itapuca: the rock standing in the water off the beach, a hole worn through it.
func _itapuca(s: float) -> void:
	var c := _ground_at(s, ROAD_HALF + WALK + 70.0)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var granite := [Color(0.50, 0.46, 0.42), Color(0.56, 0.52, 0.47), Color(0.44, 0.41, 0.38)]
	var f := forward_at(s)
	for part in [[-9.0, 9.0, 11.0], [9.0, 8.0, 9.0], [0.0, 17.0, 5.0]]:
		var p: Vector3 = c + f * float(part[0]) + Vector3.UP * float(part[1])
		var rad := Vector3(7.0, float(part[2]), 7.5)
		_clump(p, rad, Basis(Vector3.UP, r.randf() * TAU), granite[r.randi() % 3], r)
	_foliage(c + Vector3.UP * 21.0, Vector3(8.0, 3.0, 6.0), r, 3, [Color(0.24, 0.38, 0.18), Color(0.30, 0.44, 0.20)])


## The museum on the point (invented for the game, not a copy of any building): two white
## discs stacked on three raked legs over a round pool, a band of dark glass between them, a
## straight white ramp climbing to the upper door. Floodlit at night.
func _saucer_museum(s: float) -> void:
	var c := point_at(s, ROAD_HALF + WALK + 48.0)
	var white := Color(0.96, 0.96, 0.93)
	var glass := Color(0.12, 0.18, 0.22)
	var f := forward_at(s)
	var rt := right_at(s)
	# Pool.
	_disc_d(c + Vector3.UP * 0.05, 34.0, 0.3, Color(0.30, 0.55, 0.62))
	_disc_d(c + Vector3.UP * 0.02, 37.0, 0.25, Color(0.80, 0.78, 0.72))
	# Three raked legs.
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		var foot := c + Vector3(cos(a), 0, sin(a)) * 9.0
		var head := c + Vector3(cos(a), 0, sin(a)) * 3.5 + Vector3.UP * 9.0
		var d := head - foot
		_obox(Transform3D(Basis.looking_at(d.normalized(), Vector3.FORWARD), (foot + head) * 0.5), Vector3(1.6, 1.6, d.length()), white.darkened(0.05))
	_trunk(c, c + Vector3.UP * 9.5, 4.0, white.darkened(0.08))
	# Lower disc flaring out, the glass band, the upper disc.
	for j in 4:
		var y := 9.0 + j * 1.0
		var rad := 12.0 + j * 4.5
		_disc_d(c + Vector3.UP * y, rad, 1.0, white)
	_disc_d(c + Vector3.UP * 13.0, 25.0, 2.4, glass)
	for j in 3:
		_disc_d(c + Vector3.UP * (15.4 + j * 0.9), 27.0 - j * 3.5, 0.9, white)
	# The ramp from the road side up to the glass band.
	var a0 := point_at(s - 30.0, ROAD_HALF + WALK + 6.0) + Vector3.UP * 0.2
	var a1 := c - rt * 22.0 + Vector3.UP * 13.0
	var d := a1 - a0
	var b := Basis.looking_at(d.normalized(), Vector3.UP)
	_obox(Transform3D(b, (a0 + a1) * 0.5), Vector3(4.0, 0.5, d.length()), white)
	for side in [-1.0, 1.0]:
		_obox(Transform3D(b, (a0 + a1) * 0.5 + b.x * side * 1.9 + Vector3.UP * 0.6), Vector3(0.12, 0.8, d.length()), white.darkened(0.1))
	for k in 5:
		var t := (k + 0.5) / 5.0
		var top := a0.lerp(a1, t)
		_obox(Transform3D(Basis(), (top + Vector3(top.x, 0.0, top.z)) * 0.5), Vector3(0.7, top.y, 0.7), white.darkened(0.06))
	lamp_spots.append(c + Vector3.UP * 4.0 - rt * 20.0)
	lamp_spots.append(c + Vector3.UP * 4.0 + f * 20.0)


func _disc_d(c: Vector3, r: float, h: float, col: Color) -> void:
	var seg := 32
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		_quad(p0, p1, p1 + Vector3.UP * h, p0 + Vector3.UP * h, col)
		_quad(c + Vector3.UP * h, p0 + Vector3.UP * h, p1 + Vector3.UP * h, c + Vector3.UP * h, col.lightened(0.04))
		_quad(c, p1, p0, c, col.darkened(0.15))


## Where the Niemeyer ledge becomes the Joá double-deck viaduct.
func joa_s() -> float:
	return route_length * 0.64


func _niemeyer_scenery() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1916
	_add_ocean(ROAD_HALF + WALK + 4.0, _OCEAN.COVE)   # surf on the boulders, no beach
	# The Leblon end: a few slab blocks on the city side before the climb.
	var s := 10.0
	while s < 220.0:
		var w := r.randf_range(14.0, 22.0)
		_building(s + w * 0.5, -1.0, 3.0, w, 18.0, r.randf_range(24.0, 40.0), FACADES[r.randi() % FACADES.size()])
		s += w + 2.0
	_cliff_face(240.0, length, r)
	_vidigal(route_length * 0.16, route_length * 0.50, r)
	_dois_irmaos(route_length * 0.30)
	_joa(joa_s(), length - TUNNEL_DEPTH)
	_gavea_over_tunnel()
	# Wave-washed boulders along the foot, the surf breaking on them.
	s = 260.0
	while s < length - 40.0:
		var p := _ground_at(s, ROAD_HALF + WALK + r.randf_range(2.0, 26.0))
		var rad := Vector3(r.randf_range(3.0, 8.0), r.randf_range(2.0, 5.0), r.randf_range(3.0, 8.0))
		_clump(p + Vector3.UP * rad.y * 0.3, rad, Basis(Vector3.UP, r.randf() * TAU), [Color(0.40, 0.38, 0.36), Color(0.48, 0.45, 0.42)][r.randi() % 2], r)
		s += r.randf_range(10.0, 22.0)
	_mirante(route_length * 0.40)
	# Almond and ipê trees clinging to the cliff ledge on the city side.
	s = 300.0
	while s < joa_s():
		_tree(point_at(s, -(ROAD_HALF + WALK + 0.6)), r.randf_range(5.0, 7.0), r)
		s += r.randf_range(70.0, 140.0)
	_lamps_every(50.0)


## A cut granite face on the city side from s0 to s1, ledges of scrub, the slope going on up.
func _cliff_face(s0: float, s1: float, r: RandomNumberGenerator) -> void:
	var granite := [Color(0.62, 0.58, 0.52), Color(0.68, 0.64, 0.57), Color(0.56, 0.53, 0.48)]
	var green := [Color(0.30, 0.46, 0.22), Color(0.36, 0.52, 0.24), Color(0.26, 0.42, 0.20)]
	var s := s0
	var i := 0
	while s < s1:
		var e := minf(s + 12.0, s1)
		var ramp := clampf((s - s0) / 80.0, 0.0, 1.0)
		var h0 := (16.0 + 14.0 * sin(s * 0.011) + 8.0 * sin(s * 0.037)) * ramp
		var h1 := (16.0 + 14.0 * sin(e * 0.011) + 8.0 * sin(e * 0.037)) * ramp
		var l0 := -(ROAD_HALF + WALK + 1.2)
		var a := point_at(s, l0)
		var b := point_at(e, l0)
		var a2 := point_at(s, l0 - 5.0) + Vector3.UP * (h0 + 3.0)
		var b2 := point_at(e, l0 - 5.0) + Vector3.UP * (h1 + 3.0)
		var col: Color = granite[i % 3]
		_quad(a, b, b2, a2, col)
		var a3 := point_at(s, l0 - 90.0) + Vector3.UP * (h0 + 28.0)
		var b3 := point_at(e, l0 - 90.0) + Vector3.UP * (h1 + 28.0)
		_quad(a2, b2, b3, a3, green[i % 3] if i % 5 != 2 else col.darkened(0.1))
		if i % 3 == 0 and ramp > 0.5:
			_foliage(point_at(s, l0 - 4.0) + Vector3.UP * (h0 * 0.8 + 2.0), Vector3(6.0, 3.0, 8.0), r, 4, green)
		s = e
		i += 1


## Vidigal: brick and raw-block houses stacked up the slope above the cliff, roofs of slab and
## asbestos sheet, water tanks, a few painted walls; lit windows at night come from the glow pass.
func _vidigal(s0: float, s1: float, r: RandomNumberGenerator) -> void:
	var walls := [Color(0.62, 0.36, 0.26), Color(0.70, 0.44, 0.30), Color(0.66, 0.64, 0.60), Color(0.80, 0.74, 0.62),
		Color(0.56, 0.34, 0.24), Color(0.74, 0.58, 0.40), Color(0.50, 0.62, 0.70), Color(0.86, 0.80, 0.52)]
	for n in 420:
		var s := r.randf_range(s0, s1)
		var lat := -(ROAD_HALF + WALK + r.randf_range(18.0, 150.0))
		var up := (-lat - ROAD_HALF - WALK - 6.0) / 85.0 * 25.0          # follows the slope plane
		var base := point_at(s, lat) + Vector3.UP * (up + 19.0 + 14.0 * sin(s * 0.011) + 8.0 * sin(s * 0.037))
		# Wood and brick (2026-12-09): timber shacks on the steep upper slope, brick lower down.
		var wood := r.randf() < lerpf(0.35, 0.85, clampf(up / 40.0, 0.0, 1.0))
		var w := r.randf_range(3.0, 4.8) if wood else r.randf_range(3.5, 6.0)
		var d := r.randf_range(3.0, 4.5) if wood else r.randf_range(3.5, 6.0)
		var h := 2.6 if wood else r.randf_range(2.8, 3.0) * r.randi_range(1, 3)
		var b := Basis(Vector3.UP, atan2(forward_at(s).x, forward_at(s).z) + r.randf_range(-0.2, 0.2))
		var col: Color = RioSkyline.WOOD[r.randi() % RioSkyline.WOOD.size()] if wood else walls[r.randi() % walls.size()]
		_obox(Transform3D(b, base + Vector3.UP * (h * 0.5 - 1.5)), Vector3(w, h + 3.0, d), col)
		var roof: Color = RioSkyline.WOOD_ROOF[r.randi() % 3] if wood else Color(0.58, 0.57, 0.54)
		_obox(Transform3D(b, base + Vector3.UP * (h - 1.4)), Vector3(w + 0.3, 0.18, d + 0.3), roof)
		if wood:
			# Plank seams down the front and a stilt or two where the slope falls away.
			for k in 3:
				_obox(Transform3D(b, base + Vector3.UP * (h * 0.5 - 1.0) + b.x * (w * (k - 1) * 0.3) + b.z * (d * 0.5 + 0.02)), Vector3(0.06, h + 1.0, 0.03), col.darkened(0.3))
			_obox(Transform3D(b, base + Vector3.UP * -2.6 + b.z * (d * 0.45)), Vector3(0.15, 2.6, 0.15), Color(0.36, 0.30, 0.24))
		if r.randf() < 0.35:
			_obox(Transform3D(b, base + Vector3.UP * (h - 0.6) + b.x * w * 0.25), Vector3(1.1, 1.1, 1.1), Color(0.20, 0.32, 0.52))
		if r.randf() < 0.5:
			_gbox(Transform3D(b, base + Vector3.UP * (h * 0.5 - 0.6) + b.z * (d * 0.5 + 0.02)), Vector3(0.8, 0.8, 0.03), Color(1.0, 0.80, 0.45))


## The two brothers standing over the cliff road: a pair of granite domes on forested shoulders,
## near enough that the camera looks up at them.
func _dois_irmaos(s: float) -> void:
	var granite := Color(0.48, 0.45, 0.42)
	var forest := Color(0.22, 0.34, 0.17)
	var peaks := [[s, -430.0, 240.0, 520.0], [s + 360.0, -470.0, 220.0, 450.0]]
	for pk in peaks:
		var c := point_at(pk[0], pk[1])
		c.y = 0.0
		var rad: float = pk[2]
		var h: float = pk[3]
		var seg := 28
		var rings := 10
		var lean := -right_at(s) * rad * 0.25
		for j in rings:
			for i in seg:
				var pts := []
				for yy in [float(j) / rings, float(j + 1) / rings]:
					for aa in [TAU * i / seg, TAU * (i + 1) / seg]:
						var w := pow(maxf(1.0 - pow(yy, 1.6), 0.0), 0.6) + 0.4 * pow(1.0 - yy, 3.0)
						var wob := 1.0 + 0.06 * sin(aa * 4.0 + yy * 3.0)
						pts.append(c + lean * yy * yy + Vector3(cos(aa), 0, sin(aa)) * rad * w * wob + Vector3.UP * yy * h)
				var y := (float(j) + 0.5) / rings
				var col := forest.lerp(granite, smoothstep(0.35, 0.6, y + 0.08 * sin(i * 1.7)))
				_quad(pts[0], pts[1], pts[3], pts[2], col)


## Pedra da Gávea: the flat-topped granite block the tunnel bores under, filling the forward
## view along the whole viaduct.
func _gavea_over_tunnel() -> void:
	var c := point_at(length, 0.0) + forward_at(length) * 380.0
	c.y = 0.0
	var granite := Color(0.50, 0.47, 0.43)
	var forest := Color(0.22, 0.34, 0.17)
	var seg := 32
	for tier in [[640.0, 0.0, 520.0], [430.0, 500.0, 300.0]]:
		var rad: float = tier[0]
		var y0: float = tier[1]
		var h: float = tier[2]
		for j in 8:
			for i in seg:
				var pts := []
				for yy in [float(j) / 8.0, float(j + 1) / 8.0]:
					for aa in [TAU * i / seg, TAU * (i + 1) / seg]:
						var w: float = 1.0 - 0.35 * yy * yy + (0.3 * pow(1.0 - yy, 3.0) if y0 == 0.0 else 0.0)
						var wob := 1.0 + 0.05 * sin(aa * 5.0 + yy * 2.0)
						pts.append(c + Vector3(cos(aa) * 1.25, 0, sin(aa)) * rad * w * wob + Vector3.UP * (y0 + yy * h))
				var y := (float(j) + 0.5) / 8.0
				var col: Color = forest.lerp(granite, smoothstep(0.3, 0.7, y)) if y0 == 0.0 else granite.darkened(0.06 * (i % 3))
				_quad(pts[0], pts[1], pts[3], pts[2], col)
	# The flat top.
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var top := c + Vector3.UP * 800.0
		var e0 := top + Vector3(cos(a0) * 1.25, 0, sin(a0)) * 430.0 * 0.65
		var e1 := top + Vector3(cos(a1) * 1.25, 0, sin(a1)) * 430.0 * 0.65
		_quad(top, e0, e1, top, granite.lightened(0.05))


## The Elevado do Joá: the road runs out over the water on a viaduct, a second deck carried
## overhead on portal frames; pillars stand outside the barriers so nothing new is in the lanes.
func _joa(s0: float, s1: float) -> void:
	var conc := Color(0.68, 0.66, 0.62)
	var dark := Color(0.40, 0.39, 0.37)
	var half := ROAD_HALF + WALK + 1.0
	var s := s0
	while s < s1:
		var e := minf(s + STEP, s1)
		# Deck edge fascia and underside of the lower deck.
		var a0 := point_at(s, -half)
		var a1 := point_at(s, half)
		var b0 := point_at(e, -half)
		var b1 := point_at(e, half)
		_quad(a0 + Vector3.DOWN * 1.6, b0 + Vector3.DOWN * 1.6, b1 + Vector3.DOWN * 1.6, a1 + Vector3.DOWN * 1.6, dark)
		_quad(a1, b1, b1 + Vector3.DOWN * 1.6, a1 + Vector3.DOWN * 1.6, conc)
		# Upper deck: slab, fascia both sides, the underside lit at night by the lamps below.
		var up := Vector3.UP * 9.0
		_quad(a0 + up, b0 + up, b1 + up, a1 + up, dark.darkened(0.2))
		_quad(a0 + up + Vector3.UP * 1.4, b0 + up + Vector3.UP * 1.4, b1 + up + Vector3.UP * 1.4, a1 + up + Vector3.UP * 1.4, conc.darkened(0.1))
		for side in [a0, a1]:
			var sb: Vector3 = b0 if side == a0 else b1
			_quad(side + up, sb + up, sb + up + Vector3.UP * 1.4, side + up + Vector3.UP * 1.4, conc)
		s = e
	s = s0 + 15.0
	var k := 0
	while s < s1:
		var xf := frame_at(s)
		var y := xf.origin.y
		for side in [-1.0, 1.0]:
			# Portal legs from the sea floor to the upper deck, outside the barrier line.
			var p := point_at(s, side * (half + 0.6))
			_obox(Transform3D(xf.basis, Vector3(p.x, (p.y + 10.4) * 0.5, p.z)), Vector3(1.4, p.y + 10.4, 1.6), conc if k % 2 == 0 else conc.darkened(0.04))
		_obox(xf.translated_local(Vector3(0, 9.0 - 0.7, 0)), Vector3(half * 2.0 + 2.6, 1.0, 1.8), conc.darkened(0.08))
		# Central pier under the lower deck.
		_obox(Transform3D(xf.basis, Vector3(xf.origin.x, (y - 1.6) * 0.5, xf.origin.z)), Vector3(6.0, y - 1.6, 2.4), conc.darkened(0.06))
		s += 32.0
		k += 1


func _lifeguard_post(s: float, lat: float, num: int) -> void:
	var b := Basis.looking_at(-right_at(s), Vector3.UP)    # the cabin faces the sea side
	var p := _ground_at(s, lat)
	var white := Color(0.95, 0.94, 0.90)
	var red := Color(0.80, 0.16, 0.12)
	for x in [-1.6, 1.6]:
		for z in [-1.3, 1.3]:
			_obox(Transform3D(b, p + b * Vector3(x, 1.4, z)), Vector3(0.22, 2.8, 0.22), white.darkened(0.1))
	_obox(Transform3D(b, p + b * Vector3(0, 2.9, 0)), Vector3(4.4, 0.2, 3.6), white.darkened(0.15))     # deck
	_obox(Transform3D(b, p + b * Vector3(0, 4.2, 0.2)), Vector3(3.6, 2.4, 2.8), white)                  # cabin
	_obox(Transform3D(b, p + b * Vector3(0, 4.8, 0.2)), Vector3(3.62, 0.5, 2.82), red)                  # band
	_obox(Transform3D(b, p + b * Vector3(0, 4.3, -1.22)), Vector3(2.6, 0.9, 0.05), Color(0.16, 0.22, 0.28))   # windows to the sea
	_obox(Transform3D(b, p + b * Vector3(0, 5.55, 0.2)), Vector3(4.0, 0.2, 3.2), red.darkened(0.2))    # roof
	_obox(Transform3D(b, p + b * Vector3(0, 3.35, -1.75)), Vector3(4.4, 0.7, 0.06), white)              # rail
	# The number board: white with the number in red bars (one bar per post past the third).
	var board := p + b * Vector3(0, 4.3, 1.62)
	_obox(Transform3D(b, board), Vector3(1.4, 1.0, 0.06), white)
	for k in clampi(num - 2, 1, 6):
		_obox(Transform3D(b, board + b * Vector3(-0.5 + k * 0.2, 0, 0.04)), Vector3(0.1, 0.7, 0.02), red)
	var pole := p + b * Vector3(2.4, 0, 1.0)
	_obox(Transform3D(b, pole + Vector3.UP * 4.0), Vector3(0.1, 8.0, 0.1), Color(0.8, 0.8, 0.78))
	_obox(Transform3D(b, pole + Vector3.UP * 7.4 + b.x * 0.7), Vector3(1.4, 0.8, 0.03), Color(0.95, 0.80, 0.12))
	_obox(Transform3D(b, p + b * Vector3(-1.0, 1.45, 2.6)).rotated_local(Vector3.RIGHT, 0.85), Vector3(0.8, 0.08, 3.6), white.darkened(0.2))   # stair


## Porto and Av. Brasil: low warehouses and sheds, cranes and container stacks on the right,
## an elevated highway on pillars to the left, rail crossings, two crests, and construction
## ramps in the left lane that throw a car through the air.
func _porto_scenery() -> void:
	var rust := [Color(0.55, 0.30, 0.20), Color(0.45, 0.47, 0.48), Color(0.62, 0.58, 0.48), Color(0.30, 0.38, 0.45), Color(0.70, 0.62, 0.40)]
	for side in [-1.0, 1.0]:
		var s := 8.0
		while s < length - 80.0:
			var w := _rng.randf_range(20.0, 40.0)
			# Left side: the warehouses stand back behind the Perimetral, the elevado over the gap.
			var back := _rng.randf_range(2.0, 10.0) if side > 0.0 else _rng.randf_range(25.0, 29.0)
			_building(s + w * 0.5, side, back, w, _rng.randf_range(18, 30), _rng.randf_range(7, 13),
				rust[_rng.randi() % rust.size()], 6.0)
			s += w + _rng.randf_range(4.0, 14.0)
	# Containers and cranes behind the sheds on the right.
	var s := 60.0
	var cols := [Color(0.75, 0.20, 0.12), Color(0.15, 0.35, 0.60), Color(0.85, 0.65, 0.15), Color(0.20, 0.50, 0.30), Color(0.6, 0.6, 0.58)]
	while s < length - 100.0:
		var base := frame_at(s, ROAD_HALF + WALK + 46.0)
		for k in _deco.randi_range(2, 5):
			for h in _deco.randi_range(1, 3):
				_obox(base.translated_local(Vector3(k * 2.6, 1.3 + h * 2.6, 0)), Vector3(2.4, 2.5, 12.0), cols[_deco.randi() % cols.size()])
		if _deco.randf() < 0.35:
			var yellow := Color(0.92, 0.70, 0.12)
			var c := base.translated_local(Vector3(16, 0, 0))
			for x in [-3.0, 3.0]:
				_obox(c.translated_local(Vector3(x, 12, 0)), Vector3(0.8, 24, 0.8), yellow)
			_obox(c.translated_local(Vector3(-10, 24.5, 0)), Vector3(40, 1.4, 1.4), yellow)
			_obox(c.translated_local(Vector3(6, 26, 0)), Vector3(4, 3, 3), yellow.darkened(0.2))
		s += _deco.randf_range(50.0, 90.0)
	# The Perimetral: an elevated highway along the left, on paired columns under hammerhead caps,
	# a slab deck with a raised fascia, parapets and lamp posts, its underside in shadow.
	_perimetral()
	# Rail crossings: steel rails across the road on a sleeper bed.
	for f in [0.22, 0.50, 0.80]:
		var c := frame_at(route_length * f)
		for z in [-0.75, 0.75]:
			_obox(c.translated_local(Vector3(0, 0.05, z)), Vector3((ROAD_HALF + WALK) * 2.0, 0.06, 0.12), Color(0.45, 0.45, 0.46))
		_obox(c.translated_local(Vector3(0, 0.03, 0)), Vector3((ROAD_HALF + WALK) * 2.0, 0.03, 2.8), Color(0.28, 0.24, 0.20))
		for side in [-1.0, 1.0]:
			var post := c.translated_local(Vector3(side * (ROAD_HALF + 1.0), 1.6, -3.0))
			_obox(post, Vector3(0.18, 3.2, 0.18), Color(0.95, 0.95, 0.92))
			_obox(post.translated_local(Vector3(0, 1.2, 0)), Vector3(1.4, 0.18, 0.08), Color(0.85, 0.1, 0.08))
	_street_furniture(-1.0, 0.0, length - 80.0)
	_lamps_every(50.0)


## Elevado da Perimetral along the Porto's left side (generic concrete viaduct, period look:
## board-marked grey concrete, grime at the foot of every column, rust streaks under the joints).
func _perimetral() -> void:
	var concrete := Color(0.62, 0.60, 0.56)
	var dark := Color(0.36, 0.35, 0.33)
	var grime := Color(0.46, 0.44, 0.40)
	var lat := -(ROAD_HALF + WALK + 15.0)
	var W := 18.0
	var H := 11.0
	var s := 30.0
	var bent := 0
	while s < length - 60.0:
		var e := minf(s + 32.0, length - 60.0)
		var a := point_at(s, lat)
		var bb := point_at(e, lat)
		var f := bb - a
		f.y = 0.0
		if f.length() > 1.0:
			var basis := Basis.looking_at(f.normalized(), Vector3.UP)
			var xf := Transform3D(basis, (a + bb) * 0.5)
			var span := f.length() + 0.4
			# Deck slab, the underside a shade darker, fascia beams on both edges, parapets on top.
			_obox(xf.translated_local(Vector3(0, H, 0)), Vector3(W, 0.9, span), concrete)
			_obox(xf.translated_local(Vector3(0, H - 0.75, 0)), Vector3(W - 3.0, 0.6, span), dark)
			for x: float in [-1.0, 1.0]:
				_obox(xf.translated_local(Vector3(x * (W * 0.5 - 0.2), H - 0.3, 0)), Vector3(0.5, 1.9, span), concrete.lightened(0.04))
				_obox(xf.translated_local(Vector3(x * (W * 0.5 - 0.2), H + 1.0, 0)), Vector3(0.45, 0.9, span), concrete)
				_obox(xf.translated_local(Vector3(x * (W * 0.5 - 1.6), H - 1.3, 0)), Vector3(1.0, 1.2, span), grime)   # girders
			# Rust streak under the expansion joint.
			_obox(xf.translated_local(Vector3(-W * 0.5 - 0.02, H - 0.9, -span * 0.5 + 0.6)), Vector3(0.05, 1.4, 0.5), Color(0.45, 0.28, 0.18))
			# The bent at the start of the span: two columns, a hammerhead cap.
			var c := Transform3D(basis, a)
			for x: float in [-4.5, 4.5]:
				var col_h := H - 1.9
				_obox(c.translated_local(Vector3(x, col_h * 0.5, 0)), Vector3(1.5, col_h, 1.5), concrete.darkened(0.06))
				_obox(c.translated_local(Vector3(x, col_h * 0.5, 0)).rotated_local(Vector3.UP, PI * 0.25), Vector3(1.3, col_h, 1.3), concrete.darkened(0.06))
				_obox(c.translated_local(Vector3(x, 0.9, 0)), Vector3(1.9, 1.8, 1.9), grime)
				# Posters and painted numbers at eye height on every other bent.
				if bent % 2 == 0:
					var pc: Color = [Color(0.85, 0.75, 0.30), Color(0.80, 0.25, 0.18), Color(0.25, 0.45, 0.70), Color(0.90, 0.88, 0.80)][(bent / 2 + int(x > 0.0)) % 4]
					_obox(c.translated_local(Vector3(x, 2.4, 0.78)), Vector3(1.0, 1.4, 0.03), pc)
			_obox(c.translated_local(Vector3(0, H - 1.45, 0)), Vector3(W - 1.0, 1.1, 2.0), concrete)
			_obox(c.translated_local(Vector3(0, H - 2.4, 0)), Vector3(10.6, 0.9, 1.8), concrete.darkened(0.04))
			# Deck lamp posts leaning over the carriageway.
			if bent % 2 == 0:
				for x: float in [-1.0, 1.0]:
					var lp := c.translated_local(Vector3(x * (W * 0.5 - 0.6), H + 3.5, 0))
					_obox(lp, Vector3(0.18, 6.0, 0.18), dark)
					_obox(lp.translated_local(Vector3(-x * 0.9, 3.0, 0)), Vector3(1.8, 0.15, 0.25), dark)
			bent += 1
		s = e


## Santa Teresa: colonial houses tight against narrow pavements, tram rails in the cobbles,
## trees hanging over walls, the city far below.
func _santa_teresa_scenery() -> void:
	awnings = AWNINGS_INNER
	for side in [-1.0, 1.0]:
		var s := 6.0
		while s < length - 80.0:
			var w := _rng.randf_range(8.0, 13.0)
			if _rng.randf() < 0.18:
				# A garden wall with a tree leaning over it.
				var p := point_at(s + w * 0.5, side * (ROAD_HALF + WALK + 1.5))
				var b := Basis.looking_at(forward_at(s), Vector3.UP)
				_obox(Transform3D(b, p + Vector3.UP * 1.2), Vector3(0.5, 2.4, w), Color(0.85, 0.80, 0.68))
				var t: Vector3 = p + right_at(s) * side * 4.0
				_obox(Transform3D(b, t + Vector3.UP * 3.0), Vector3(0.5, 6.0, 0.5), Color(0.35, 0.26, 0.18))
				_obox(Transform3D(b, t + Vector3.UP * 7.0), Vector3(6.0, 3.0, 6.0), Color(0.20, 0.40, 0.18).lightened(_deco.randf() * 0.1))
			else:
				_building(s + w * 0.5, side, 0.6, w, 11.0, _rng.randf_range(7.0, 11.0), FACADES_INNER[_rng.randi() % FACADES_INNER.size()], 3.8)
			s += w + 0.4
	# Tram rails in both directions.
	for l in [-3.5, 3.5]:
		for r in [-0.72, 0.72]:
			_strip(l + r - 0.05, l + r + 0.05, 0.04, Color(0.50, 0.50, 0.50))
	for side in [-1.0, 1.0]:
		_street_furniture(side, 0.0, length - 80.0)
	_lamps_every(32.0)


## A construction kicker in a closed lane: ride it at speed and the car flies.
func _ramp(s: float, lat: float) -> void:
	var xf := frame_at(s, lat, 0.0)
	var length_r := 7.0
	var height := 1.25
	var pitch := atan2(height, length_r)
	var rx := xf * Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(0, height * 0.5 - 0.35, 0))
	var size := Vector3(4.4, 0.7, sqrt(length_r * length_r + height * height))
	_obox(rx, size, Color(0.50, 0.48, 0.45))
	# Yellow-and-black hazard edges and chevrons on the deck.
	for x in [-2.15, 2.15]:
		_obox(rx.translated_local(Vector3(x, 0.36, 0)), Vector3(0.14, 0.02, size.z), Color(0.95, 0.75, 0.10))
	for k in 4:
		_obox(rx.translated_local(Vector3(0, 0.365, -size.z * 0.5 + 0.9 + k * 1.7)), Vector3(3.6, 0.02, 0.35), Color(0.95, 0.75, 0.10) if k % 2 == 0 else Color(0.08, 0.08, 0.08))
	_static_box(rx, size, "concrete")
	closures.append([s - 60.0, s + 20.0, signf(lat)])
	# Cones leading into it, a sign beside it.
	for k in 4:
		_prop(point_at(s + 12.0 + k * 6.0, lat + 1.9), false)
	var sign := frame_at(s + 18.0, lat - 2.4, 0.0)
	_obox(sign.translated_local(Vector3(0, 1.0, 0)), Vector3(0.1, 2.0, 0.1), Color(0.3, 0.3, 0.3))
	_obox(sign.translated_local(Vector3(0, 2.1, 0)), Vector3(1.2, 0.8, 0.06), Color(0.95, 0.75, 0.10))


# ---------------------------------------------------------------- road features

## What makes a run more than a straight line: overpasses/footbridges as landmarks, a low
## kerbed median on the Aterro (drivable, 14 cm, with gaps), and roadworks that close the
## right-hand lane behind a taper of knockable cones and barrels.
func _features() -> void:
	var concrete := Color(0.70, 0.68, 0.63)
	var span := (ROAD_HALF + WALK) * 2.0 + 24.0
	var spots: Array = {"aterro": [0.18, 0.47, 0.78], "porto": [0.12, 0.72], "copacabana": [0.55], "santa_teresa": [0.33, 0.83]}.get(district_id, [0.24, 0.64, 0.88])
	if district_id in ["ponte", "niemeyer"]:
		spots = []
	elif district_id == "niteroi":
		spots = [0.30]
	for f in spots:
		var xf := frame_at(route_length * f)
		if district_id in ["aterro", "porto"]:
			_obox(xf.translated_local(Vector3(0, 7.6, 0)), Vector3(span, 1.2, 11.0), concrete)
			_obox(xf.translated_local(Vector3(0, 7.0, 0)), Vector3(span, 0.2, 11.2), concrete.darkened(0.3))
			for side in [-1.0, 1.0]:
				_obox(xf.translated_local(Vector3(0, 8.7, side * 5.3)), Vector3(span, 1.0, 0.3), Color(0.85, 0.82, 0.74))
				for k in 3:
					var px: float = side * (ROAD_HALF + WALK + 3.0 + k * 9.0)
					var pxf := xf.translated_local(Vector3(px, 3.5, 0))
					_obox(pxf, Vector3(1.6, 7.0, 3.0), concrete.darkened(0.1))
					_static_box(pxf, Vector3(1.6, 7.0, 3.0))
			# A green direction sign hung under the deck (no text, just the board and arrows).
			_direction_sign(xf.translated_local(Vector3(-3.5, 6.2, -5.6)))
		else:
			# Footbridge between the old fronts.
			var w := (ROAD_HALF + WALK + 1.0) * 2.0
			_obox(xf.translated_local(Vector3(0, 6.2, 0)), Vector3(w, 0.4, 2.6), Color(0.55, 0.30, 0.20))
			for side in [-1.0, 1.0]:
				_obox(xf.translated_local(Vector3(0, 6.9, side * 1.25)), Vector3(w, 1.0, 0.08), Color(0.12, 0.12, 0.12))
	var med_segs: Array = {"aterro": [[0.08, 0.30], [0.52, 0.70]], "niteroi": [[0.05, 0.27], [0.34, 0.56]]}.get(district_id, [])
	if not med_segs.is_empty():
		for seg in med_segs:
			var s0: float = route_length * seg[0]
			while s0 < route_length * seg[1]:
				var s1 := minf(s0 + 110.0, route_length * seg[1])
				_median(s0, s1)
				medians.append([s0 - 15.0, s1 + 5.0])
				s0 = s1 + 24.0
	# Feel pass D5 (2026-12-04): road identity. The old-town districts squeeze to two lanes in
	# places; every district gets one island that splits the road so you pick a side.
	for n in NARROWS.get(district_id, []):
		_narrow(route_length * n[0], route_length * n[1])
	if BRANCH.has(district_id):
		_branch(route_length * float(BRANCH[district_id]), 130.0)
	_roadworks(route_length * (0.36 if district_id in ["aterro", "copacabana"] else 0.55), 1.0)
	_roadworks(route_length * (0.62 if district_id in ["aterro", "copacabana"] else 0.80), -1.0)
	if district_id == "porto":
		for f in [0.24, 0.55, 0.84]:
			# On a straight, flat stretch so a car lined up on it actually reaches it.
			var rs: float = route_length * f
			while rs < length - 200.0 and (min_radius(rs - 100.0, rs + 40.0) < 500.0 or absf(point_at(rs).y - point_at(rs - 80.0).y) > 0.5):
				rs += 20.0
			ramp_spots.append(rs)
			_ramp(rs, -5.25)


## Road profiles (D5): narrow stretches (fractions of the route) and where the branch island sits.
## Aterro, Copacabana, Porto and the Ponte stay wide four-lane avenues.
const NARROWS := {"santa_teresa": [[0.13, 0.27], [0.64, 0.76]], "lapa": [[0.08, 0.19]]}
const BRANCH := {"aterro": 0.80, "copacabana": 0.47, "porto": 0.40, "santa_teresa": 0.37, "lapa": 0.30, "ponte": 0.12}
const NARROW_EDGE := 3.7              ## the kerb line in a narrow: two lanes of 3.5 m and a shoulder
const TAPER := 28.0


## Two lanes between kerb extensions and bollards on both sides, tapering in and out.
## Art pass (2026-12-05): the extensions are paved in the district's stone with a granite kerb,
## the bollards are cast-iron colonial posts (green with a brass collar) on a low chain, and
## stone planters hold real-looking shrubs and flowers. Collision is unchanged.
func _narrow(s0: float, s1: float) -> void:
	narrows.append([s0, s1])
	for side in [-1.0, 1.0]:
		closures.append([s0 - 10.0, s1 + 10.0, side])
	var r := RandomNumberGenerator.new()
	r.seed = int(s0) * 31 + hash(district_id)
	var kerb := Color(0.62, 0.60, 0.56)
	var pave_key := "cobble" if district_id == "santa_teresa" else "paving"
	var s := s0
	var n := 0
	while s < s1:
		var e := minf(s + 4.0, s1)
		var m := (s + e) * 0.5
		var u := minf(m - s0, s1 - m)
		var inner := lerpf(ROAD_HALF - 0.4, NARROW_EDGE, clampf(u / TAPER, 0.0, 1.0))
		var inner_s := lerpf(ROAD_HALF - 0.4, NARROW_EDGE, clampf(minf(s - s0, s1 - s) / TAPER, 0.0, 1.0))
		var inner_e := lerpf(ROAD_HALF - 0.4, NARROW_EDGE, clampf(minf(e - s0, s1 - e) / TAPER, 0.0, 1.0))
		for side in [-1.0, 1.0]:
			var w := ROAD_HALF + 0.3 - inner
			var xf := frame_at(m, side * (inner + w * 0.5), 0.09)
			var size := Vector3(w, 0.18, e - s + 0.05)
			_static_box(xf, size, "concrete")
			# Paved top following the taper exactly, and the kerb face toward the road.
			var o := ROAD_HALF + 0.3
			kit.quad(pave_key, point_at(s, side * inner_s) + Vector3.UP * 0.18, point_at(e, side * inner_e) + Vector3.UP * 0.18,
				point_at(e, side * o) + Vector3.UP * 0.18, point_at(s, side * o) + Vector3.UP * 0.18)
			_obox(frame_at(m, side * (inner + 0.12), 0.1), Vector3(0.24, 0.2, e - s + 0.05), kerb)
			var rail := frame_at(m, side * (inner + 0.35), 0.55)
			var dir := point_at(e, side * (inner + 0.35)) - point_at(s, side * (inner + 0.35))
			rail.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
			_static_box(rail, Vector3(0.25, 1.1, dir.length() + 0.3), "concrete")
			if n % 2 == 0:
				_bollard(frame_at(m, side * (inner + 0.35), 0.18))
			# A sagging chain between the posts.
			var a0 := point_at(s, side * (inner_s + 0.35)) + Vector3.UP * 0.82
			var a1 := point_at(e, side * (inner_e + 0.35)) + Vector3.UP * 0.82
			var mid := (a0 + a1) * 0.5 + Vector3.DOWN * 0.12
			for seg in [[a0, mid], [mid, a1]]:
				var d: Vector3 = seg[1] - seg[0]
				_obox(Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (seg[0] + seg[1]) * 0.5), Vector3(0.03, 0.03, d.length()), Color(0.12, 0.14, 0.12))
			if u > TAPER and n % 7 == 3:
				var pl := frame_at(m, side * (inner + 1.6), 0.6)
				_planter(pl, r)
				_static_box(pl, Vector3(1.1, 0.7, 2.2), "concrete")
			elif u > TAPER and n % 9 == 6 and w > 3.2:
				_bench(frame_at(m, side * (inner + 2.4), 0.18), side, r)
		s = e
		n += 1


## A cast-iron colonial bollard: square foot, fluted shaft, brass collar, a ball on top.
func _bollard(base: Transform3D) -> void:
	var green := Color(0.10, 0.22, 0.15)
	var brass := Color(0.78, 0.62, 0.25)
	_obox(base.translated_local(Vector3(0, 0.08, 0)), Vector3(0.28, 0.16, 0.28), green.darkened(0.2))
	_obox(base.translated_local(Vector3(0, 0.45, 0)), Vector3(0.17, 0.62, 0.17), green)
	_obox(base.translated_local(Vector3(0, 0.45, 0)).rotated_local(Vector3.UP, PI / 4.0), Vector3(0.15, 0.6, 0.15), green.lightened(0.05))
	_obox(base.translated_local(Vector3(0, 0.66, 0)), Vector3(0.22, 0.06, 0.22), brass)
	_obox(base.translated_local(Vector3(0, 0.82, 0)), Vector3(0.14, 0.26, 0.14), green)
	_obox(base.translated_local(Vector3(0, 1.0, 0)).rotated_local(Vector3.UP, PI / 4.0), Vector3(0.16, 0.12, 0.16), brass)


## A stone trough with a shrub and flowers.
func _planter(xf: Transform3D, r: RandomNumberGenerator) -> void:
	var stone := Color(0.70, 0.66, 0.58) if district_id != "santa_teresa" else Color(0.66, 0.42, 0.30)
	_obox(xf, Vector3(1.1, 0.7, 2.2), stone)
	_obox(xf.translated_local(Vector3(0, 0.36, 0)), Vector3(1.22, 0.08, 2.32), stone.lightened(0.12))
	_obox(xf.translated_local(Vector3(0, 0.33, 0)), Vector3(0.95, 0.04, 2.05), Color(0.25, 0.17, 0.10))
	_foliage(xf.origin + xf.basis.y * 0.6, Vector3(0.95, 0.75, 1.9), r, 7, [Color(0.18, 0.40, 0.16), Color(0.26, 0.48, 0.18), Color(0.14, 0.32, 0.14)])
	var petals := [Color(0.92, 0.25, 0.35), Color(0.98, 0.78, 0.20), Color(0.95, 0.55, 0.75), Color(0.96, 0.96, 0.92)]
	var pc: Color = petals[r.randi() % petals.size()]
	for i in 9:
		var p := xf.origin + xf.basis * Vector3(r.randf_range(-0.4, 0.4), r.randf_range(0.8, 1.15), r.randf_range(-0.95, 0.95))
		_obox(Transform3D(Basis(Vector3.UP, r.randf() * TAU), p), Vector3(0.14, 0.1, 0.14), pc.lightened(r.randf() * 0.15))


## A clump of leaves: overlapping, turned boxes in a few greens, lighter on top.
func _foliage(c: Vector3, ext: Vector3, r: RandomNumberGenerator, count: int, greens: Array) -> void:
	for i in count:
		var off := Vector3(r.randf_range(-0.5, 0.5) * ext.x, r.randf_range(-0.3, 0.5) * ext.y, r.randf_range(-0.5, 0.5) * ext.z)
		var sz := Vector3(r.randf_range(0.45, 0.8) * ext.x, r.randf_range(0.4, 0.7) * ext.y, r.randf_range(0.35, 0.6) * ext.z)
		var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.3, 0.3))
		var col: Color = greens[r.randi() % greens.size()]
		_clump(c + off, sz * 0.5, b, col.lightened(0.1 * clampf(off.y / maxf(ext.y, 0.01) + 0.3, 0.0, 1.0)), r)


## A faceted leaf clump (2026-12-07, was a box: canopies read as stacked crates at native
## resolution): a jittered 7-sided, 4-ring ellipsoid, flat-shaded, lighter facets on top like the
## painted light on the cars, darker underneath.
func _clump(c: Vector3, rad: Vector3, b: Basis, col: Color, r: RandomNumberGenerator) -> void:
	var nu := 7
	var nv := 4
	var rings := []
	for j in range(1, nv):
		var th := PI * float(j) / float(nv)
		var row := []
		for i in nu:
			var ph := TAU * (float(i) + 0.5 * float(j % 2)) / float(nu)
			var k := r.randf_range(0.82, 1.12)
			row.append(c + b * Vector3(sin(th) * cos(ph) * rad.x * k, cos(th) * rad.y * k, sin(th) * sin(ph) * rad.z * k))
		rings.append(row)
	var top := c + b * Vector3(0, rad.y * r.randf_range(0.9, 1.1), 0)
	var bot := c + b * Vector3(0, -rad.y * 0.8, 0)
	for i in nu:
		var i2 := (i + 1) % nu
		var a: Vector3 = rings[0][i]
		var a2: Vector3 = rings[0][i2]
		_tri_out(top, a, a2, col.lightened(0.12), (top + a + a2) / 3.0 - c)
		for j in range(nv - 2):
			var p0: Vector3 = rings[j][i]
			var p1: Vector3 = rings[j][i2]
			var q0: Vector3 = rings[j + 1][i]
			var q1: Vector3 = rings[j + 1][i2]
			var shade := col.lightened(0.06) if j == 0 else col.darkened(0.08 * j)
			_tri_out(p0, q0, p1, shade, (p0 + q0 + p1) / 3.0 - c)
			_tri_out(p1, q0, q1, shade.darkened(0.03), (p1 + q0 + q1) / 3.0 - c)
		var z: Vector3 = rings[nv - 2][i]
		var z2: Vector3 = rings[nv - 2][i2]
		_tri_out(bot, z2, z, col.darkened(0.25), (bot + z + z2) / 3.0 - c)


## A shade tree: a leaning trunk that forks, and a broad canopy of overlapping clumps.
## Rio's street and park trees (cityscape build 2026-12-08). Each district has its own mix; the
## species is picked from the spot, so a tree never changes between runs.
const TREE_MIX := {
	"aterro": ["amendoeira", "flamboyant", "ipe_amarelo", "amendoeira", "generic"],
	"copacabana": ["amendoeira", "amendoeira", "flamboyant", "generic"],
	"lapa": ["amendoeira", "generic", "ipe_roxo", "generic"],
	"santa_teresa": ["flamboyant", "generic", "ipe_amarelo", "ipe_roxo", "generic"],
	"porto": ["amendoeira", "generic", "generic"],
	"niteroi": ["amendoeira", "flamboyant", "ipe_amarelo", "amendoeira"],
	"niemeyer": ["amendoeira", "ipe_amarelo", "generic"],
	"ponte": ["generic"],
}


func _tree(p: Vector3, h: float, r: RandomNumberGenerator) -> void:
	var mix: Array = TREE_MIX.get(district_id, ["generic"])
	var hh := absi(hash(Vector2i(roundi(p.x), roundi(p.z))))
	var pick: String = mix[hh % mix.size()]
	# Launch review Phase 1 (2026-12-18): kit trees (art/tree_kit.gd, leaf cards like the palms)
	# replace the faceted clump builders below, which stay for reference and for set pieces.
	var scale: float = {"amendoeira": 1.15, "flamboyant": 1.1, "ipe_amarelo": 1.2, "ipe_roxo": 1.1}.get(pick, 1.0) * h
	var yaw := float(hh % 360) * PI / 180.0
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale * r.randf_range(0.92, 1.08), scale))
	palms.add_tree(pick, (hh / 7) % 3, Transform3D(b, p))
	# Tree pit: a kerbed square of earth in the pavement.
	_obox(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.06), Vector3(1.2, 0.12, 1.2), Color(0.55, 0.52, 0.47))
	_obox(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.065), Vector3(0.95, 0.12, 0.95), Color(0.24, 0.19, 0.14))


func _trunk(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	_obox(Transform3D(Basis.looking_at(d.normalized(), Vector3.FORWARD if absf(d.normalized().y) > 0.99 else Vector3.UP), (a + b) * 0.5), Vector3(w, w, d.length()), col)


## Amendoeira (tropical almond): a straight trunk with horizontal tiers of branches, flat layered
## pads of big leaves, some of them turned red and orange.
func _amendoeira(p: Vector3, h: float, r: RandomNumberGenerator) -> void:
	var bark := Color(0.34, 0.30, 0.26)
	var top := p + Vector3.UP * h
	_trunk(p, top, 0.34, bark)
	var greens := [Color(0.16, 0.38, 0.14), Color(0.22, 0.44, 0.16), Color(0.14, 0.32, 0.12), Color(0.20, 0.40, 0.15)]
	var reds := [Color(0.72, 0.22, 0.10), Color(0.86, 0.46, 0.12)]
	var tiers := 4
	for t in tiers:
		var y := h * (0.42 + 0.17 * t)
		var spread := h * (0.55 - 0.09 * t)
		var arms := 4 if t < 2 else 3
		for k in arms:
			var a := TAU * k / arms + t * 0.7 + r.randf() * 0.5
			var dir := Vector3(cos(a), 0.12, sin(a))
			var tip := p + Vector3.UP * y + dir * spread
			_trunk(p + Vector3.UP * y, tip, 0.14, bark.lightened(0.05))
			var col: Color = reds[r.randi() % reds.size()] if r.randf() < 0.18 else greens[r.randi() % greens.size()]
			_clump(tip - dir * spread * 0.25 + Vector3.UP * 0.25, Vector3(spread * 0.55, h * 0.06, spread * 0.55), Basis(Vector3.UP, a), col, r)
	_clump(top, Vector3(h * 0.16, h * 0.07, h * 0.16), Basis(), greens[0], r)
	_obox(Transform3D(Basis(), p + Vector3.UP * 0.12), Vector3(1.2, 0.24, 1.2), Color(0.55, 0.52, 0.47))


## Flamboyant: a short trunk forking low into a wide flat umbrella, the crown splashed with
## scarlet flowers over feathery green.
func _flamboyant(p: Vector3, h: float, r: RandomNumberGenerator) -> void:
	var bark := Color(0.42, 0.38, 0.32)
	var fork := p + Vector3.UP * h * 0.38
	_trunk(p, fork, 0.42, bark)
	var reds := [Color(0.90, 0.20, 0.08), Color(0.96, 0.34, 0.10), Color(0.82, 0.14, 0.08)]
	var greens := [Color(0.24, 0.44, 0.16), Color(0.30, 0.50, 0.18)]
	for k in 4:
		var a := TAU * k / 4.0 + r.randf() * 0.6
		var tip := fork + Vector3(cos(a) * h * 0.45, h * 0.36, sin(a) * h * 0.45)
		_trunk(fork, tip, 0.22, bark)
	var crown := p + Vector3.UP * h * 0.82
	for i in 12:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * h * 0.62
		var c := crown + Vector3(cos(a) * d, r.randf_range(-0.05, 0.08) * h, sin(a) * d)
		var col: Color = reds[r.randi() % reds.size()] if r.randf() < 0.62 else greens[r.randi() % greens.size()]
		_clump(c, Vector3(h * 0.22, h * 0.07, h * 0.22), Basis(Vector3.UP, a), col, r)
	_obox(Transform3D(Basis(), p + Vector3.UP * 0.12), Vector3(1.2, 0.24, 1.2), Color(0.55, 0.52, 0.47))


## Ipê in bloom: a slender, crooked trunk and an open round crown that is all flowers, no leaves.
func _ipe(p: Vector3, h: float, r: RandomNumberGenerator, blooms: Array) -> void:
	var bark := Color(0.30, 0.26, 0.22)
	var mid := p + Vector3(r.randf_range(-0.6, 0.6), h * 0.45, r.randf_range(-0.6, 0.6))
	var top := p + Vector3(r.randf_range(-0.8, 0.8), h * 0.78, r.randf_range(-0.8, 0.8))
	_trunk(p, mid, 0.3, bark)
	_trunk(mid, top, 0.22, bark)
	for k in 3:
		var a := TAU * k / 3.0 + r.randf()
		_trunk(mid, top + Vector3(cos(a), 0.1, sin(a)) * h * 0.25, 0.12, bark)
	_foliage(top + Vector3.UP * h * 0.08, Vector3(h * 0.48, h * 0.32, h * 0.48), r, 9, blooms)
	_obox(Transform3D(Basis(), p + Vector3.UP * 0.12), Vector3(1.2, 0.24, 1.2), Color(0.55, 0.52, 0.47))


## Imperial palm: a smooth grey column 20 m and more, a green crownshaft, a small crown of
## arching fronds. Planted in rows, as on the old avenues of Flamengo and Botafogo.
func _imperial_palm(p: Vector3, h: float, r: RandomNumberGenerator) -> void:
	var grey := Color(0.68, 0.66, 0.62)
	_trunk(p, p + Vector3.UP * h * 0.86, 0.62, grey)
	_obox(Transform3D(Basis(), p + Vector3.UP * 0.6), Vector3(0.9, 1.2, 0.9), grey.darkened(0.08))     # swollen foot
	_static_box(Transform3D(Basis(), p + Vector3.UP * 1.5), Vector3(0.7, 3.0, 0.7))
	var shaft := p + Vector3.UP * h * 0.86
	_trunk(shaft, shaft + Vector3.UP * h * 0.08, 0.5, Color(0.36, 0.52, 0.26))
	var crown := shaft + Vector3.UP * h * 0.08
	var frond := Color(0.20, 0.40, 0.16)
	for k in 9:
		var a := TAU * k / 9.0 + r.randf() * 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var mid := crown + out * h * 0.13 + Vector3.UP * h * 0.06
		var tip := crown + out * h * 0.24 + Vector3.DOWN * h * 0.05
		for seg in [[crown, mid], [mid, tip]]:
			var d: Vector3 = seg[1] - seg[0]
			var b := Basis.looking_at(d.normalized(), Vector3.UP)
			_obox(Transform3D(b, (seg[0] + seg[1]) * 0.5), Vector3(h * 0.05, 0.06, d.length()), frond.lightened(0.06 * (k % 3)))


func _generic_tree(p: Vector3, h: float, r: RandomNumberGenerator) -> void:
	var bark := Color(0.36, 0.28, 0.20)
	var lean := Vector3(r.randf_range(-0.25, 0.25), 0, r.randf_range(-0.25, 0.25))
	var top := p + Vector3.UP * h * 0.62 + lean * h * 0.2
	var d := top - p
	_obox(Transform3D(Basis.looking_at(d.normalized(), Vector3.FORWARD), (p + top) * 0.5), Vector3(0.36, 0.36, d.length()), bark)
	for k in 3:
		var a := TAU * k / 3.0 + r.randf()
		var tip := top + Vector3(cos(a), 0.9, sin(a)) * h * 0.2
		var dd := tip - top
		_obox(Transform3D(Basis.looking_at(dd.normalized(), Vector3.FORWARD), (top + tip) * 0.5), Vector3(0.2, 0.2, dd.length()), bark.lightened(0.05))
	var canopy := top + Vector3.UP * h * 0.22
	_foliage(canopy, Vector3(h * 0.55, h * 0.32, h * 0.55), r, 11, [Color(0.17, 0.36, 0.15), Color(0.22, 0.42, 0.17), Color(0.28, 0.46, 0.18), Color(0.13, 0.30, 0.13)])
	_obox(Transform3D(Basis(), p + Vector3.UP * 0.12), Vector3(1.2, 0.24, 1.2), Color(0.55, 0.52, 0.47))


## A slatted park bench with cast-iron ends, facing the road.
func _bench(xf: Transform3D, side: float, r: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, PI * 0.5 * side) * xf.basis
	r.randf()                                 # the old wood shade: keeps this RNG's sequence
	_street_props().add("bench", Transform3D(Basis(-b.z, Vector3.UP, b.x), xf.origin))


## An island in the middle of the road for `len` metres: the inner lanes end, a block with a
## tram shelter, kiosks and trees sits between them, and you choose left or right of it.
## Art pass (2026-12-05): paved and kerbed like the pavements, a lawn strip with hedges, a
## textured two-storey block (shops below, colonial shutters above) with an awning each side,
## proper shade trees and a tram shelter with its bench and stop sign at each end.
func _branch(s_mid: float, len: float) -> void:
	var s0 := s_mid - len * 0.5
	var s1 := s_mid + len * 0.5
	branches.append([s0, s1])
	# Long lead-in: a car doing 170 km/h in a pega needs ~150 m to drift 3.5 m across at the AI's lateral rate.
	medians.append([s0 - 150.0, s1 + 8.0, 3.5])
	var r := RandomNumberGenerator.new()
	r.seed = int(s_mid) * 17 + hash(district_id)
	var half := 3.3
	_bevel_kerb(s0, s1, func(sx: float) -> float: return lerpf(0.6, half, clampf(minf(sx - s0, s1 - sx) / 40.0, 0.0, 1.0)), 0.2, 0.5)
	var s := s0
	while s < s1:
		var e := minf(s + 4.0, s1)
		var m := (s + e) * 0.5
		var u := minf(m - s0, s1 - m)
		var h := lerpf(0.6, half, clampf(u / 40.0, 0.0, 1.0))
		var hs := lerpf(0.6, half, clampf(minf(s - s0, s1 - s) / 40.0, 0.0, 1.0))
		var he := lerpf(0.6, half, clampf(minf(e - s0, s1 - e) / 40.0, 0.0, 1.0))
		# (hotfix 2026-12-07: collision is the bevelled strip built after this loop, not boxes)
		for side in [-1.0, 1.0]:
			_obox(frame_at(m, side * (h - 0.12), 0.1), Vector3(0.24, 0.2, e - s + 0.05), Color(0.70, 0.68, 0.63))
		kit.quad("paving", point_at(s, -hs + 0.2) + Vector3.UP * 0.2, point_at(e, -he + 0.2) + Vector3.UP * 0.2,
			point_at(e, he - 0.2) + Vector3.UP * 0.2, point_at(s, hs - 0.2) + Vector3.UP * 0.2)
		if h > 2.0 and (u < 40.0 or u > len * 0.5 - 2.0 or true):
			kit.quad("lawn", point_at(s, -hs + 0.9) + Vector3.UP * 0.21, point_at(e, -he + 0.9) + Vector3.UP * 0.21,
				point_at(e, he - 0.9) + Vector3.UP * 0.21, point_at(s, hs - 0.9) + Vector3.UP * 0.21)
		s = e
	# Nose of the island: yellow and black chevron board on a post, and a low hedge behind it.
	for end in [s0 + 2.0, s1 - 2.0]:
		var nx := frame_at(end, 0.0, 1.0)
		_obox(nx, Vector3(1.0, 1.2, 0.15), Color(0.95, 0.80, 0.10))
		for k in 3:
			_obox(nx.translated_local(Vector3(-0.3 + k * 0.3, 0, -0.09)).rotated_local(Vector3.BACK, 0.6), Vector3(0.12, 1.3, 0.02), Color(0.08, 0.08, 0.08))
		_obox(nx.translated_local(Vector3(0, -0.75, 0)), Vector3(0.12, 0.5, 0.12), Color(0.3, 0.3, 0.3))
		_static_box(nx, Vector3(1.0, 2.0, 0.3), "concrete")
	for k in 2:
		var hs_s := s0 + 22.0 if k == 0 else s1 - 22.0
		var hx := frame_at(hs_s, 0.0, 0.55)
		_foliage(hx.origin, Vector3(2.2, 0.7, 10.0), r, 8, [Color(0.16, 0.36, 0.14), Color(0.22, 0.42, 0.16)])
	# The block in the middle hides the other side: a long two-storey sobrado row.
	# Built in short pieces that each follow the road: one straight 70 m block (and trees/shelters
	# placed along its straight axis) drifted up to 2.8 m off the island on a curved branch, into
	# the outer lanes; rivals hit the tree posts at 150 km/h (loop_test aterro_pega 2026-12-08).
	var blen := len - 60.0
	var pal: Array = FACADES if district_id in ["aterro", "copacabana"] else FACADES_INNER
	var col: Color = pal[_deco.randi() % pal.size()]
	var wall_i := CityKit.wall_index(col)
	var aws: Array = AWNINGS
	var awn: Array = [aws[r.randi() % aws.size()], aws[r.randi() % aws.size()]]
	var pieces := maxi(1, int(ceil(blen / 14.0)))
	var plen := blen / pieces
	for p in pieces:
		var c := frame_at(s_mid - blen * 0.5 + (p + 0.5) * plen, 0.0, 0.0)
		_obox(c.translated_local(Vector3(0, 3.0, 0)), Vector3(4.2, 5.8, plen + 0.05), col)
		_obox(c.translated_local(Vector3(0, 6.05, 0)), Vector3(4.6, 0.3, plen + 0.1), col.darkened(0.35))
		_obox(c.translated_local(Vector3(0, 6.35, 0)), Vector3(3.6, 0.3, plen + 0.05), Color(0.62, 0.32, 0.22))   # tiled roof ridge
		_static_box(c.translated_local(Vector3(0, 2.0, 0)), Vector3(4.2, 3.8, plen))
		for si in 2:
			var side: float = -1.0 if si == 0 else 1.0
			var face: Vector3 = c.basis.x * side
			var front := c.origin + face * 2.13
			var across: Vector3 = Vector3.UP.cross(face).normalized() * -1.0
			var bays := maxi(1, roundi(plen / 3.2))
			kit.panel(kit.shops_key(), front, across, plen, 2.8, Vector2(r.randf(), 0), Vector2(r.randf() + bays / 8.0, 1))
			kit.panel(kit.colonial_key(wall_i), front + Vector3.UP * 2.9, across, plen, 2.9, Vector2(0, 0), Vector2(bays / 2.0, 0.5))
			var aw: Color = awn[si]
			var slats := int(plen / 0.9)
			var tilt := Basis(c.basis.z, -0.32 * side)
			for i in slats:
				var z := (i - (slats - 1) * 0.5) * 0.9
				_obox(Transform3D(tilt * c.basis, c.origin + face * 2.75 + c.basis.z * z + Vector3.UP * 2.55), Vector3(1.4, 0.06, 0.9),
					aw if i % 2 == 0 else Color(0.95, 0.93, 0.86))
			_obox(Transform3D(c.basis, front + face * 0.05 + Vector3.UP * 5.6), Vector3(0.25, 0.35, plen + 0.05), Color(0.96, 0.95, 0.90))
	for side in [-1.0, 1.0]:
		for k in 2:
			var tz := (k - 0.5) * (blen + 16.0)
			var tp: Vector3 = point_at(s_mid + tz, side * 1.2)
			_tree(tp, r.randf_range(6.5, 8.0), r)
			_static_box(Transform3D(Basis(), tp + Vector3.UP * 1.6), Vector3(0.4, 3.2, 0.4))
	# Tram shelters at both ends of the block, on the left side of the island.
	for k in 2:
		var tz2 := (k - 0.5) * (blen + 4.0)
		_shelter(frame_at(s_mid + tz2, -1.4, 0.0), r)


## A tram stop: two posts, a green roof with a yellow fascia, a bench and the stop plate.
func _shelter(xf: Transform3D, r: RandomNumberGenerator) -> void:
	var post := Color(0.14, 0.24, 0.17)
	for z in [-1.3, 1.3]:
		_obox(xf.translated_local(Vector3(0, 1.3, z)), Vector3(0.12, 2.6, 0.12), post)
	_obox(xf.translated_local(Vector3(-0.2, 2.65, 0)), Vector3(1.8, 0.12, 3.2), Color(0.18, 0.40, 0.26))
	_obox(xf.translated_local(Vector3(-1.1, 2.55, 0)), Vector3(0.06, 0.3, 3.2), Color(0.95, 0.78, 0.15))
	for k in 3:
		_obox(xf.translated_local(Vector3(0.2, 0.48, -0.9 + k * 0.9)), Vector3(0.5, 0.06, 0.8), Color(0.55, 0.36, 0.20))
	_obox(xf.translated_local(Vector3(-0.9, 2.1, 1.5)), Vector3(0.05, 0.5, 0.5), Color(0.95, 0.92, 0.85))
	_obox(xf.translated_local(Vector3(-0.92, 2.1, 1.5)), Vector3(0.04, 0.22, 0.38), Color(0.12, 0.30, 0.65))


func _median(s0: float, s1: float) -> void:
	var s := s0
	var i := 0
	while s < s1:
		var e := minf(s + STEP * 2.0, s1)
		var a := point_at(s)
		var b := point_at(e)
		var f := b - a
		# 2026-12-07: read as a flat green block with yellow/black slabs from the chase cam. Now a
		# pale concrete kerb with a worn, darker planted strip set into it; paint only on the kerb top edge.
		# Hotfix 2026-12-07: the kerb was 20 cm (taller than the cars' 19 cm body clearance) with a
		# box collider per segment, so a car touching it stopped dead. Now 14 cm, and the collision
		# is one continuous bevelled strip (_bevel_kerb) that you scrape along or ride over.
		var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + b) * 0.5 + Vector3.UP * 0.07)
		_obox(xf, Vector3(1.2, 0.14, f.length() + 0.1), Color(0.70, 0.68, 0.63))
		for side_x: float in [-0.56, 0.56]:
			_obox(xf.translated_local(Vector3(side_x, 0.071, 0.0)), Vector3(0.06, 0.004, f.length()), Color(0.86, 0.72, 0.16))
		_obox(xf.translated_local(Vector3(0, 0.065, 0)), Vector3(0.96, 0.02, f.length()), Color(0.24, 0.29, 0.17).lerp(Color(0.33, 0.30, 0.22), 0.35 + 0.25 * sin(float(i) * 1.7)))
		s = e
		i += 1
	_bevel_kerb(s0, s1, func(_s: float) -> float: return 0.6, 0.14, 0.7)


## One continuous trimesh along the path for a raised island centred on the road line: a flat
## top of half-width half_fn(s) at height `h`, slopes `ramp` metres wide down to the road each
## side, and sloped noses at both ends. No per-segment boxes, so no corners for a car to catch
## on; the slopes push a body up and sideways instead of stopping it.
func _bevel_kerb(s0: float, s1: float, half_fn: Callable, h: float, ramp: float, surface := "concrete") -> void:
	var nose := maxf(ramp * 2.0, 1.2)
	var stations: Array = []        # [s, top half-width, height]
	stations.append([maxf(s0 - nose, 0.0), half_fn.call(s0), 0.0])
	var s := s0
	while true:
		stations.append([s, half_fn.call(s), h])
		if s >= s1:
			break
		s = minf(s + 2.0, s1)
	stations.append([minf(s1 + nose, length), half_fn.call(s1), 0.0])
	var sink := Vector3.DOWN * 0.03     # bases sit a touch under the asphalt: no seam to hit
	var secs: Array = []
	for st in stations:
		var hw: float = st[1]
		var up := Vector3.UP * float(st[2])
		secs.append([
			_tl(point_at(st[0], -hw - ramp) + sink),
			_tl(point_at(st[0], -hw) + up),
			_tl(point_at(st[0], hw) + up),
			_tl(point_at(st[0], hw + ramp) + sink)])
	var faces := PackedVector3Array()
	for k in secs.size() - 1:
		var p: Array = secs[k]
		var q: Array = secs[k + 1]
		for j in 3:
			faces.append_array([p[j], q[j], q[j + 1], p[j], q[j + 1], p[j + 1]])
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	sb.add_child(cs)
	sb.set_meta("surface_name", surface)
	sb.set_meta("surface_grip", TrackKit.SURFACES.get(surface, 1.0))
	add_child(sb)


## Lane closure on `side`: 50 m taper of cones from the shoulder to the lane line, 90 m of
## barrels, 30 m taper out. Cones and barrels are light rigid bodies on layer 3: cars scatter
## them, wheels and mines ignore them.
func _roadworks(s0: float, side: float) -> void:
	closures.append([s0 - 25.0, s0 + 170.0, side])
	var lane_line := 3.6
	var edge := ROAD_HALF - 0.6
	var s := s0
	while s < s0 + 170.0:
		var u := s - s0
		var lat: float
		if u < 50.0:
			lat = lerpf(edge, lane_line, u / 50.0)
		elif u < 140.0:
			lat = lane_line
		else:
			lat = lerpf(lane_line, edge, (u - 140.0) / 30.0)
		_prop(point_at(s, side * lat), u >= 50.0 and u < 140.0 and int(u) % 12 < 4)
		s += 5.0 if u < 50.0 or u >= 140.0 else 4.0
	# Beside the closure on the sidewalk: a sand pile and a little works hut (static, out of
	# the traffic lanes so nobody hits a wall at 170 km/h; the lane itself holds only props).
	var mid := frame_at(s0 + 95.0, side * (ROAD_HALF + 1.6), 0.0)
	_obox(mid.translated_local(Vector3(0, 0.6, 0)), Vector3(2.2, 1.2, 5.0), Color(0.78, 0.66, 0.42))
	_static_box(mid.translated_local(Vector3(0, 0.6, 0)), Vector3(2.2, 1.2, 5.0), "dirt")
	# Inside the lane: a few loose barrels and a tipped wheelbarrow-sized crate, all knockable.
	for k in 6:
		_prop(point_at(s0 + 60.0 + k * 13.0, side * (5.0 + (k % 3) * 0.9)), true)
	var hut := frame_at(s0 + 118.0, side * (ROAD_HALF + 2.2), 0.0)
	_obox(hut.translated_local(Vector3(0, 1.2, 0)), Vector3(2.4, 2.4, 3.0), Color(0.90, 0.55, 0.12))
	_static_box(hut.translated_local(Vector3(0, 1.2, 0)), Vector3(2.4, 2.4, 3.0))


func _prop(p: Vector3, barrel: bool) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.mass = 18.0 if barrel else 4.0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32 if barrel else 0.22
	shape.height = 0.95 if barrel else 0.7
	cs.shape = shape
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.radial_segments = 8
	m.height = shape.height
	m.top_radius = shape.radius * (1.0 if barrel else 0.25)
	m.bottom_radius = shape.radius
	mi.mesh = m
	mi.material_override = RetroMaterials.solid(Color(0.95, 0.42, 0.06))
	rb.add_child(mi)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.radial_segments = 8
	bm.height = 0.12
	bm.top_radius = shape.radius * (1.02 if barrel else 0.55)
	bm.bottom_radius = shape.radius * (1.02 if barrel else 0.65)
	band.mesh = bm
	band.position.y = 0.15 if barrel else 0.05
	band.material_override = RetroMaterials.solid(Color(0.95, 0.95, 0.92))
	rb.add_child(band)
	rb.can_sleep = true
	rb.sleeping = true
	add_child(rb)
	rb.position = _tl(p + Vector3.UP * (shape.height * 0.5 + 0.01))


## Tunnel mouth into the hill at the end of the corridor, TUNNEL_DEPTH before the end wall.
func _tunnel() -> void:
	if district_id == "ponte":
		_toll_plaza(goal_s())
		return
	var s := length - TUNNEL_DEPTH
	var xf := frame_at(s)
	var rock := Color(0.30, 0.36, 0.24)
	var w := (ROAD_HALF + WALK) * 2.0 + 2.0
	_obox(xf.translated_local(Vector3(0, 6.6, 0)), Vector3(w + 6.0, 1.6, 2.5), Color(0.75, 0.72, 0.66))
	for side in [-1.0, 1.0]:
		_obox(xf.translated_local(Vector3(side * (w * 0.5 + 1.5), 3.5, 0)), Vector3(3.0, 7.0, 2.5), Color(0.75, 0.72, 0.66))
	# Dark bore, in sections that follow the road, and the hill climbing over it.
	var seg := 20.0
	var k := 0
	var a := s + 1.0
	while a < length:
		var b2 := minf(a + seg, length)
		var e := frame_at((a + b2) * 0.5)
		var ln := b2 - a + 0.6
		_obox(e.translated_local(Vector3(0, 3.5, 0)), Vector3(w, 7.0, ln), Color(0.04, 0.04, 0.05))
		_obox(e.translated_local(Vector3(0, 7.0, 0)), Vector3(w + 2, 0.4, ln), Color(0.05, 0.05, 0.05))
		if k % 2 == 0:
			var rise := minf(1.0, (a - s) / 40.0)
			_obox(e.translated_local(Vector3(0, 7.2 + 6.0 * rise, 0)).rotated_local(Vector3.UP, 0.15 * (k % 3 - 1)),
				Vector3(w + 30.0 + 20.0 * rise, 12.0 * rise + 1.0, seg * 2.2), rock.darkened(0.04 * (k % 3)))
		a = b2
		k += 1
	var hill := frame_at(length)
	for i in 4:
		_obox(hill.translated_local(Vector3(0, 12.0 + i * 9.0, 30.0 - i * 18.0)).rotated_local(Vector3.UP, 0.2 * i),
			Vector3(120.0 - i * 22.0, 18.0, 90.0 - i * 10.0), rock.darkened(0.05 * i))


## Distant hills: a sugarloaf-shaped dome on the bay and a peak with a statue silhouette.
func _skyline() -> void:
	var end := point_at(length)
	var cards := []
	if district_id in ["aterro", "copacabana"]:
		cards = [[end + Vector3(650, 0, -500), 90.0, 220.0, Color(0.36, 0.42, 0.32)],
			[end + Vector3(520, 0, -420), 55.0, 110.0, Color(0.38, 0.44, 0.34)],
			[end + Vector3(-900, 0, 300), 220.0, 380.0, Color(0.30, 0.38, 0.28)]]
	else:
		cards = [[end + Vector3(-700, 0, -200), 220.0, 380.0, Color(0.30, 0.38, 0.28)],
			[end + Vector3(400, 0, -700), 160.0, 240.0, Color(0.33, 0.40, 0.30)]]
	for c in cards:
		var p: Vector3 = c[0]
		var r: float = c[1]
		var h: float = c[2]
		var seg := 7
		var rings := [[0.0, 1.0], [0.55, 0.85], [0.85, 0.55], [1.0, 0.12]]
		for ri in rings.size() - 1:
			var y0: float = rings[ri][0] * h
			var y1: float = rings[ri + 1][0] * h
			var r0: float = rings[ri][1] * r
			var r1: float = rings[ri + 1][1] * r
			for i in seg:
				var a0 := TAU * i / seg
				var a1 := TAU * (i + 1) / seg
				var col: Color = c[3]
				_quad(p + Vector3(cos(a0) * r0, y0, sin(a0) * r0), p + Vector3(cos(a1) * r0, y0, sin(a1) * r0),
					p + Vector3(cos(a1) * r1, y1, sin(a1) * r1), p + Vector3(cos(a0) * r1, y1, sin(a0) * r1),
					col.lightened(0.04 * ((i + ri) % 2)))
		if h > 300.0:
			# Statue on the peak: a pale cross-shaped figure, readable only as a silhouette.
			var top := p + Vector3.UP * h
			_obox(Transform3D(Basis(), top + Vector3.UP * 14.0), Vector3(5, 28, 5), Color(0.85, 0.85, 0.8))
			_obox(Transform3D(Basis(), top + Vector3.UP * 22.0), Vector3(26, 4, 4), Color(0.85, 0.85, 0.8))


## Sodium lights for night runs: one real light for every other lamp, to stay cheap.
func set_night(on: bool) -> void:
	_night = on
	var beach := get_node_or_null("BeachLife")
	if beach:
		beach.get_node("Day").visible = not on
		beach.get_node("Night").visible = on
	var lt := lamp_tint()
	RenderingServer.global_shader_parameter_set("bb_lamp_tint", Vector3(lt.r, lt.g, lt.b))
	kit.set_glow(1.6 if on else 0.0)
	if _gmat:
		_gmat.set_shader_parameter("emission_strength", 1.5 if on else 0.0)
	for n in get_children():
		if n.name.begins_with("Lamp"):
			n.queue_free()
	if not on:
		return
	var i := 0
	if props:
		props.set_night(on)
	for p in lamp_spots:
		if i % 2 == 0 and not (props and props.dead_lamps.has(i)):
			var l := OmniLight3D.new()
			l.name = "Lamp%d" % i
			l.light_color = lamp_tint()
			l.light_energy = 2.6 if lamp_tint() != LAMP_MERCURY else 2.3
			l.omni_range = 24.0
			l.omni_attenuation = 1.2
			l.distance_fade_enabled = true     # far lamps cost nothing and do not pop
			l.distance_fade_begin = 130.0
			l.distance_fade_length = 40.0
			l.position = p
			add_child(l)
		i += 1
	for j in flood_spots.size():
		var f := OmniLight3D.new()
		f.name = "LampFlood%d" % j
		f.light_color = Color(1.0, 0.93, 0.80)
		f.light_energy = 4.0
		f.omni_range = 26.0
		f.omni_attenuation = 0.9
		f.distance_fade_enabled = true
		f.distance_fade_begin = 500.0
		f.distance_fade_length = 80.0
		f.position = flood_spots[j]
		add_child(f)


# ---------------------------------------------------------------- environment geometry pass (look-dev)

## Colonial sobrado windows as geometry, aligned to the painted 32 x 40 px bays of CityKit._colonial:
## a proud white surround and a hood over each opening, and on upper floors a slab balcony with a
## real iron rail. Ground-floor openings get a sill only.
func _colonial_detail(front: Vector3, b: Basis, face: Vector3, width: float, y0: float, floors: int, floor_h: float, bays: int, trim: Color) -> void:
	var bw := (width - 0.6) / bays
	var iron := Color(0.07, 0.07, 0.08)
	for f in floors:
		var ftop := y0 + (floors - f) * floor_h
		var yt := ftop - 7.0 / 40.0 * floor_h
		var yb := ftop - 35.0 / 40.0 * floor_h
		var hgt := yt - yb
		for i in bays:
			var cx := (i - (bays - 1) * 0.5) * bw
			var sx0 := cx + (7.0 / 32.0 - 0.5) * bw
			var sx1 := cx + (25.0 / 32.0 - 0.5) * bw
			var ox0 := cx + (9.0 / 32.0 - 0.5) * bw
			var ox1 := cx + (23.0 / 32.0 - 0.5) * bw
			var jw := ox0 - sx0
			for x: float in [(sx0 + ox0) * 0.5, (ox1 + sx1) * 0.5]:
				_obox(Transform3D(b, front + b.x * x + Vector3.UP * (yb + hgt * 0.5) + face * 0.08), Vector3(jw, hgt, 0.14), trim)
			# Hood: a flat cornice with a deeper cap, like the cars' chrome strips (one line of light).
			_obox(Transform3D(b, front + b.x * cx + Vector3.UP * (yt + 0.10) + face * 0.10), Vector3(sx1 - sx0 + 0.16, 0.16, 0.20), trim)
			_obox(Transform3D(b, front + b.x * cx + Vector3.UP * (yt + 0.22) + face * 0.14), Vector3(sx1 - sx0 + 0.30, 0.08, 0.28), trim.darkened(0.06))
			if yb < 1.6:
				_obox(Transform3D(b, front + b.x * cx + Vector3.UP * (yb - 0.05) + face * 0.10), Vector3(sx1 - sx0 + 0.1, 0.10, 0.22), trim)
				continue
			var bwid := sx1 - sx0 + 0.36
			var depth := 0.55
			_obox(Transform3D(b, front + b.x * cx + Vector3.UP * (yb - 0.06) + face * (depth * 0.5)), Vector3(bwid, 0.12, depth), Color(0.55, 0.55, 0.52))
			# Corbels under the slab.
			for e: float in [-0.5, 0.5]:
				_obox(Transform3D(b, front + b.x * (cx + e * (bwid - 0.2)) + Vector3.UP * (yb - 0.24) + face * 0.18), Vector3(0.10, 0.24, 0.32), trim.darkened(0.1))
			var rail_y := yb + 0.92
			_obox(Transform3D(b, front + b.x * cx + Vector3.UP * rail_y + face * (depth - 0.03)), Vector3(bwid, 0.05, 0.05), iron)
			_obox(Transform3D(b, front + b.x * cx + Vector3.UP * (yb + 0.12) + face * (depth - 0.03)), Vector3(bwid, 0.04, 0.04), iron)
			var nb := maxi(4, int(bwid / 0.16))
			for k in nb + 1:
				var x := cx - bwid * 0.5 + bwid * float(k) / nb
				_obox(Transform3D(b, front + b.x * x + Vector3.UP * (yb + 0.48) + face * (depth - 0.03)), Vector3(0.025, 0.86, 0.025), iron)
			for e: float in [-0.5, 0.5]:
				_obox(Transform3D(b, front + b.x * (cx + e * bwid) + Vector3.UP * rail_y + face * (depth * 0.5)), Vector3(0.04, 0.05, depth), iron)
				_obox(Transform3D(b, front + b.x * (cx + e * bwid) + Vector3.UP * (yb + 0.48) + face * (depth * 0.5)), Vector3(0.025, 0.86, 0.025), iron)
		# Floor band between storeys.
		if f > 0:
			_obox(Transform3D(b, front + Vector3.UP * ftop + face * 0.09), Vector3(width, 0.14, 0.18), trim)


## Modernist slab windows aligned to the 32 px bays of CityKit._modern: a concrete floor band
## at every storey, a sill and side fins per window, and the odd air-conditioner box.
func _modern_detail(front: Vector3, b: Basis, face: Vector3, width: float, y0: float, floors: int, floor_h: float, bays: int, col: Color) -> void:
	var bw := (width - 1.0) / bays
	var conc := col.lightened(0.22)
	var r := RandomNumberGenerator.new()
	r.seed = hash(front)
	for f in floors:
		var ftop := y0 + (floors - f) * floor_h
		_obox(Transform3D(b, front + Vector3.UP * (ftop - 0.06) + face * 0.12), Vector3(width - 0.9, 0.16, 0.24), conc)
		var yt := ftop - 6.0 / 32.0 * floor_h
		var yb := ftop - 26.0 / 32.0 * floor_h
		for i in bays:
			var cx := (i - (bays - 1) * 0.5) * bw
			var x0 := cx + (4.0 / 32.0 - 0.5) * bw
			var x1 := cx + (28.0 / 32.0 - 0.5) * bw
			_obox(Transform3D(b, front + b.x * cx + Vector3.UP * (yb - 0.04) + face * 0.11), Vector3(x1 - x0 + 0.12, 0.08, 0.22), conc)
			for x: float in [x0, x1]:
				_obox(Transform3D(b, front + b.x * x + Vector3.UP * ((yt + yb) * 0.5) + face * 0.10), Vector3(0.08, yt - yb, 0.20), conc.darkened(0.05))
			if r.randf() < 0.14:
				var ac := front + b.x * (cx + r.randf_range(-0.3, 0.3) * bw) + Vector3.UP * (yb - 0.32) + face * 0.30
				_obox(Transform3D(b, ac), Vector3(0.62, 0.42, 0.55), Color(0.80, 0.80, 0.76))
				_obox(Transform3D(b, ac + face * 0.28), Vector3(0.5, 0.30, 0.02), Color(0.35, 0.35, 0.34))


## Shop front extras: awning arms, and on some shops a lit blade sign standing out from the wall.
func _shop_detail(front: Vector3, b: Basis, face: Vector3, width: float, shop_h: float, aw: Color) -> void:
	var arm := Color(0.20, 0.20, 0.21)
	for e: float in [-0.5, 0.5]:
		var x := e * (width - 1.4)
		_obox(Transform3D(Basis(b.x, 0.55) * b, front + b.x * x + Vector3.UP * (shop_h - 1.55) + face * 0.62), Vector3(0.04, 0.04, 1.45), arm)
	var r := RandomNumberGenerator.new()
	r.seed = hash(front) + 3
	if r.randf() < 0.45:
		var cols := [Color(0.85, 0.20, 0.15), Color(0.95, 0.75, 0.15), Color(0.20, 0.35, 0.70), Color(0.15, 0.45, 0.30), Color(0.95, 0.95, 0.90)]
		var c: Color = cols[r.randi() % cols.size()]
		var x := (width * 0.5 - 0.9) * (1.0 if r.randf() < 0.5 else -1.0)
		var p := front + b.x * x + Vector3.UP * (shop_h + 1.1) + face * 0.65
		_obox(Transform3D(b, p), Vector3(0.12, 1.5, 1.0), c.darkened(0.35))
		_gbox(Transform3D(b, p), Vector3(0.16, 1.2, 0.8), c.lightened(0.25))
		_obox(Transform3D(b, front + b.x * x + Vector3.UP * (shop_h + 1.7) + face * 0.10), Vector3(0.05, 0.05, 0.3), arm)


## Granite kerb as a real step with a rounded top edge and a dark gutter in front.
func _kerb(side: float) -> void:
	var s := 0.0
	while s < length:
		var e := minf(s + STEP, length)
		var a := point_at(s, side * (ROAD_HALF + 0.11))
		var c := point_at(e, side * (ROAD_HALF + 0.11))
		var f := c - a
		var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + c) * 0.5 + Vector3.UP * 0.07)
		_obox(xf, Vector3(0.22, 0.14, f.length() + 0.02), Color(0.70, 0.68, 0.64))
		_obox(xf.translated(Vector3.UP * 0.075), Vector3(0.16, 0.02, f.length() + 0.02), Color(0.78, 0.76, 0.72))
		s = e
	_strip(minf(side * (ROAD_HALF - 0.35), side * ROAD_HALF), maxf(side * (ROAD_HALF - 0.35), side * ROAD_HALF), 0.03, Color(0.20, 0.19, 0.18))
