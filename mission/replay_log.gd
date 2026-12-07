class_name ReplayLog
extends Node
## Records a run for the film-director replay: every car's transform at 30 Hz (last 120 s),
## a visual template of each car the first time it is seen, wrecks and explosions.
## The run adds one; the result lives in ReplayLog.last until the next run.

const HZ := 30.0
const KEEP := 120.0

static var last: Dictionary = {}          ## {district, tod, frames, templates, events, player}
static var _live: ReplayLog = null

var run: Node
var frames: Array = []                    ## [{t, cars: {id: Transform3D}}]
var templates := {}                       ## id -> Node3D (visual copy, not in tree)
var wrecked := {}                         ## id -> t
var events: Array = []                    ## [{t, kind, pos}]
var _t := 0.0
var _acc := 0.0


func _ready() -> void:
	_live = self


func _exit_tree() -> void:
	if _live == self:
		_live = null


static func explosion(pos: Vector3, scale: float) -> void:
	if _live:
		_live.events.append({"t": _live._t, "kind": "explosion", "pos": pos, "scale": scale})


func _physics_process(delta: float) -> void:
	_t += delta
	_acc += delta
	if _acc < 1.0 / HZ:
		return
	_acc = 0.0
	var cars := {}
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as BBVehicle
		if v == null or not v.is_inside_tree():
			continue
		var id := v.get_instance_id()
		if not templates.has(id):
			templates[id] = _template(v)
		if v.is_wrecked and not wrecked.has(id):
			wrecked[id] = _t
		cars[id] = v.global_transform
	frames.append({"t": _t, "cars": cars})
	while frames.size() > 0 and _t - frames[0].t > KEEP:
		frames.pop_front()


## A copy of the car's look: body model and the four wheels where they sit now.
func _template(v: BBVehicle) -> Node3D:
	var root := Node3D.new()
	var model := v.get_node_or_null("Model")
	if model:
		var m := model.duplicate()
		root.add_child(m)
	for w in v.wheels:
		if w.visual:
			var wm := w.visual.duplicate() as Node3D
			wm.transform = w.visual.transform
			root.add_child(wm)
	return root


## Called by the run when it ends: freeze what we have for the replay screen.
func publish(district_id: String, tod: String, player: Node) -> void:
	last = {"district": district_id, "tod": tod, "frames": frames, "templates": templates,
		"wrecked": wrecked, "events": events, "player": player.get_instance_id() if player else 0}
