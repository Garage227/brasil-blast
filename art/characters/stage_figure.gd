class_name StageFigure
extends Node3D
## A story cast member built from the character bible (PeopleKit, Bloco+ at final detail).
## art/characters/<id>.tscn holds one of these with cast_id set; ui/story_stage.gd loads it.
## Feet at the origin, facing -Z.

@export var cast_id := ""
@export var pose := "stand"


func _ready() -> void:
	var spec := PeopleCast.by_id(cast_id)
	if spec.is_empty():
		push_warning("StageFigure: no body for cast id '%s'" % cast_id)
		return
	var body := PeopleKit.build(spec, "D", str(spec.get("pose", pose)) if pose == "stand" else pose)
	add_child(body)
