@tool
class_name ZoneDef
extends Resource
## A mission zone (Mission Types and Level Layouts v1, approved 2026-12-07): a small bounded
## street graph (Grade / Circuito) and/or a yard (Pátio), built by world/zone.gd. Authored as
## data so it can be reshaped without code: drag the intersections in tools/zone_preview.tscn.
##
## nodes   — intersections (x, height, z), metres. Index = node id.
## edges   — streets between two nodes: {a, b, profile, dress, dress_l, dress_r, one_way}
##           profile: avenue (4 lanes), street (2), alley (1, one way by default), gate (into a
##           yard, no walls), aisle (inside a yard: painted, no walls, AI lane only).
##           dress (per side, overrides dress): colonial, warehouse, modern, mixed, open (no
##           buildings and no wall: a yard or the quay lies there), wall (a plain boundary wall).
## markers — named spots: start, pickups, drops, spawns, exits, hideouts.
## marker_dir — optional: marker -> Vector3 the car faces (start, parked cars).
## yards   — {rect: Rect2 (x, z), stacks: [Rect2...], gates: [Vector2...]}: concrete, a boundary
##           wall with a gap at each gate, container stacks with collision.
## fillers — block interiors (Rect2 x/z): one low roof mass so corners never show daylight.
## spine   — node ids of a loop: the path the corridor API (offset_of, point_at, HUD, traffic
##           windows) falls back on in a zone.
## exits   — dead-end nodes where the zone ends: police barricade across the street.

const DIR := "res://data/zones/"
const PROFILES := {
	"avenue": {"half": 8.0, "walk": 4.0, "lane": 1.75, "lanes": 4, "surface": "asphalt"},
	"street": {"half": 5.0, "walk": 3.0, "lane": 2.4, "lanes": 2, "surface": "asphalt"},
	"alley": {"half": 3.4, "walk": 1.2, "lane": 0.0, "lanes": 1, "surface": "cobble"},
	"gate": {"half": 6.0, "walk": 0.0, "lane": 2.4, "lanes": 2, "surface": "concrete"},
	"aisle": {"half": 6.0, "walk": 0.0, "lane": 2.4, "lanes": 2, "surface": "concrete"},
}

@export var id := ""
@export var district := "porto"            ## palette, ambience and skyline come from this district
@export var title := ""
@export var nodes: PackedVector3Array = PackedVector3Array()
@export var edges: Array[Dictionary] = []
@export var markers: Dictionary = {}
@export var marker_dir: Dictionary = {}
@export var yards: Array[Dictionary] = []
## Set pieces: {"kind": "arcos", "edge": e, "t": 0..1} (the Arcos da Lapa across that street) and
## {"kind": "garagem", "at": Vector3 (building line), "face": Vector3 (towards the street)}.
@export var props: Array[Dictionary] = []
## Outer city: blocks of buildings round the zone so its streets end on facades, not on open ground.
@export var ring: Array[Rect2] = []
@export var fillers: Array[Rect2] = []
@export var spine: PackedInt32Array = PackedInt32Array()
@export var exits: PackedInt32Array = PackedInt32Array()


static func load_id(zid: String) -> ZoneDef:
	return load(DIR + zid + ".tres") as ZoneDef


static func profile(name: String) -> Dictionary:
	return PROFILES.get(name, PROFILES.street)


func marker(name: String) -> Vector3:
	return markers.get(name, Vector3.INF)


## Markers whose name starts with `prefix` (p1, p2, ... -> "p"), in name order.
func markers_with(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for k in markers.keys():
		if String(k).begins_with(prefix):
			out.append(String(k))
	out.sort()
	return out


## Bounds of everything (x, z), for maps.
func bounds() -> Rect2:
	var r := Rect2(Vector2(nodes[0].x, nodes[0].z), Vector2.ZERO)
	for n in nodes:
		r = r.expand(Vector2(n.x, n.z))
	for y in yards:
		r = r.merge(y.rect)
	return r
