class_name ZoneRoute
extends District
## One car's way through a zone: a curve stitched from street-graph edges (Zone.route), with
## rounded corners at each intersection. It answers the same calls as a district corridor, so
## AIDriver's pursuit, cornering, lanes and traffic dodging run on it unchanged. Builds nothing.

var zone: Zone
var marks := PackedFloat32Array()     ## s where each span starts
var halves := PackedFloat32Array()    ## road half-width of each span
var dest := Vector3.ZERO


func _ready() -> void:
	pass                                # no scenery: a route is only a path


func setup(c: Curve3D, span_s: PackedFloat32Array, span_half: PackedFloat32Array) -> void:
	curve = c
	length = maxf(c.get_baked_length(), 0.1)
	route_length = length
	marks = span_s
	halves = span_half


func goal_s() -> float:
	return length


func half_at(s: float) -> float:
	var h := 6.0
	for i in marks.size():
		if s >= marks[i]:
			h = halves[i]
		else:
			break
	return h


## Stay on the tarmac of whatever street the route is on at `s`.
func steer_clear(s: float, lat: float) -> float:
	var h := half_at(s) - 1.3
	return clampf(lat, -h, h)


func special_at(_s: float, _margin := 40.0) -> bool:
	return false


func narrow_at(_s: float, _margin := 0.0) -> bool:
	return false


## Civilians in the way, measured on this route: a car on a crossing street sitting in the
## junction ahead counts too, so the AI yields instead of driving through it.
func _blocker(me: Node, s: float, lat: float, reach: float) -> Array:
	var best := []
	var bd := reach
	var here := point_at(s)
	# Civilians yield to every car at a junction; everyone else only dodges civilians.
	var civ: bool = me is BBVehicle and (me as BBVehicle).team == 4
	for i in traffic_info:
		if not is_instance_valid(i[0]):
			continue
		var car: Node3D = i[0]
		var mate: bool = me is BBVehicle and i[4] == (me as BBVehicle).team     # own side counts too (2026-12-10)
		if car == me or (i[4] != 4 and not civ and not mate):
			continue
		# A civilian only waits for a car that is going somewhere: two cars politely waiting on
		# each other at a junction would wait forever.
		if civ and i[4] != 4 and absf(float(i[3])) < 2.0:
			continue
		if car.global_position.distance_to(here) > reach + 20.0:
			continue
		var cs := offset_of(car.global_position)
		var ds: float = cs - s
		if ds > -4.0 and ds < bd:
			var cl := lateral_of(car.global_position, cs)
			if absf(cl - lat) < 2.3 and absf(cl) < half_at(cs) + 2.0:
				bd = ds
				best = [car, cs, cl, i[3], i[4]]
	return best
