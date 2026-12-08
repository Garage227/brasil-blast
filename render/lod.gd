extends Node
## Distance culling for the small stuff (perf pass 2026-12-08). Cars were ~70 draw calls each
## (wheels, underbody, driver, trim, mirrors, lamps), every one drawn at any distance and most
## cast into every shadow split; props on the road the same. This node, added by the run, gives
## each AI car's detail parts a visibility range and drops shadows from parts the body's own
## shadow already covers. The player's car is never touched (the cockpit and mirrors see it).
## Loaded by path (const _LOD := preload(...)): no class_name, so the .bat launch never needs an
## editor scan.

## Node name (or prefix) -> metres it stays drawn on an AI car. Beyond that the body, cabin,
## wheels and guns still draw, so the silhouette and the threat read the same.
const CAR_RANGES := {
	"GreenhouseMirror": 35.0,
	"Charm": 35.0,
	"Mascot": 45.0,
	"Driver": 55.0,
	"Gunner": 90.0,
	"Underbody": 60.0,
	"GreenhouseCowl": 60.0,
	"Reveal_": 70.0,
	"Ends": 120.0,
	"Trim": 120.0,
	"Front": 120.0,
	"Aero": 120.0,
}
## Parts whose shadow the body's shadow already covers.
const NO_SHADOW := ["GreenhouseMirror", "Charm", "Mascot", "Ends", "Trim", "Front", "Wheel", "Reveal_"]
const PROP_RANGE := 140.0          ## loose props on the road (cones, barrels, bancas)
const MARGIN := 6.0
const SCAN_S := 0.3

var _t := 0.0
var _props_done := 0


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = SCAN_S
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or Feel.is_player(car):
			continue
		var n := car.get_child_count()
		if int(car.get_meta("lod_kids", -1)) == n:
			continue                   # nothing new on it since the last pass
		car.set_meta("lod_kids", n)
		apply_car(car)
	# Props: once when the world is up, again a few seconds in (spawned set pieces).
	if _props_done < 2 and owner_world() != null:
		_props_done += 1
		apply_props(owner_world())


func owner_world() -> Node:
	return get_parent()


static func _range_for(n: String) -> float:
	for k in CAR_RANGES:
		if n.begins_with(k):
			return CAR_RANGES[k]
	return 0.0


static func apply_car(car: Node) -> void:
	# [node, range inherited from a named parent, no-shadow inherited]
	var stack: Array = []
	for c in car.get_children():
		stack.append([c, 0.0, false])
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		if n is RigidBody3D:
			continue                   # a panel that left the car
		var nm := String(n.name)
		var r := _range_for(nm)
		if r == 0.0:
			r = e[1]
		var no_sh: bool = e[2]
		for k in NO_SHADOW:
			if nm.begins_with(k):
				no_sh = true
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			if r > 0.0 and gi.visibility_range_end == 0.0:
				gi.visibility_range_end = r
				gi.visibility_range_end_margin = MARGIN
				gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if no_sh:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for c in n.get_children():
			stack.append([c, r, no_sh])


## Knockable props (RigidBody3D with a mesh, not cars or loose panels) stop drawing past PROP_RANGE.
static func apply_props(world: Node) -> void:
	for rb in world.find_children("*", "RigidBody3D", true, false):
		if rb is BBVehicle or String(rb.name).begins_with("Loose_"):
			continue
		for c in rb.get_children():
			if c is GeometryInstance3D and (c as GeometryInstance3D).visibility_range_end == 0.0:
				var g := c as GeometryInstance3D
				g.visibility_range_end = PROP_RANGE
				g.visibility_range_end_margin = MARGIN * 2.0
