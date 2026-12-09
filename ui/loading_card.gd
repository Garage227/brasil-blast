extends CanvasLayer
## Perf 2026-12-09 (freeze frames): building a job takes one to several seconds, and the screen sat
## frozen on the hub while it did. go_run() puts this card up, lets it draw, then changes scene;
## the card stays over the old frame while the run builds and goes once the run draws.
## No class_name (the .bat run has no editor scan): callers preload it.


static func go_run(tree: SceneTree, path := "res://mission/run.tscn") -> void:
	var card: CanvasLayer = load("res://ui/loading_card.gd").new()
	card.layer = 120
	tree.root.add_child(card)
	card._build()
	await tree.process_frame
	await tree.process_frame
	tree.change_scene_to_file(path)
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(card):
		card.queue_free()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.045, 0.04, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	var l := UIStyle.label("CARREGANDO…", 40, UIStyle.YELLOW)
	l.add_theme_font_override("font", UIStyle.font("display"))
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	bg.add_child(l)
