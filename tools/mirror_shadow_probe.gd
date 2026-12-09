extends Node
## Mirror cost check: draw calls per mirror viewport (the mirrors see the shadowless MirrorSun), plus
## /tmp/mirror_*.png to see they are still sunlit. xvfb-run godot --resolution 1720x720 res://tools/mirror_shadow_probe.tscn
const BIT := 1 << 19
func _ready() -> void:
	await get_tree().process_frame
	Game.save_path = "user://save_probe.json"
	Game.reset_new_game()
	Game.current_job = "prologo_entrega"
	RunController.force_autoplay = true
	var g: Node = load("res://mission/run.tscn").instantiate()
	add_child(g)
	var run: RunController = g.world
	for i in 40:
		await get_tree().process_frame
	_report("before", run)
	run.cams.mirror_vp.get_texture().get_image().save_png("/tmp/mirror_center.png")
	run.cams.side_vps.left.get_texture().get_image().save_png("/tmp/mirror_left.png")
	_report("after", run)
	get_tree().quit()

func _report(tag: String, run: RunController) -> void:
	var out := []
	for vp in [run.cams.mirror_vp, run.cams.side_vps.left, run.cams.side_vps.right, run.cams.get_viewport()]:
		var rid: RID = vp.get_viewport_rid()
		out.append("%s shadow=%d draws=%d" % [vp.name, RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	print("PROBE %s: %s" % [tag, " | ".join(out)])
