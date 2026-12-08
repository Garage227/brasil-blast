extends Node
## Review frames: plays story beats with auto-advance on frame time and grabs a picture of each
## new shot, card, news page and the first line on it.
##   xvfb-run godot --fixed-fps 30 --resolution 1720x720 res://tools/review_shots.tscn -- --beats=a,b --out=/tmp/rev
var beats: PackedStringArray = []
var out := "/tmp/rev"
var settle := 1.2

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--beats="):
			beats = a.substr(8).split(",", false)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--settle="):
			settle = float(a.substr(9))
	Game.save_path = "user://save_review_shots.json"
	Game.reset_new_game()
	Story.repeat_seen = true
	DirAccess.make_dir_recursive_absolute(out)
	for id in beats:
		await _beat(id)
	print("REVIEW done")
	get_tree().quit()

func _grab(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("grab ", name)

func _beat(id: String) -> void:
	var done := [false]
	var p: CutscenePlayer = Story.play_beat(id, self, func(): done[0] = true)
	if p == null:
		print("no beat ", id); return
	var n := 0
	var t := 0.0
	var last_pc := -1
	var new_shot := true
	var shot_t := 0.0
	var lines_in_shot := 0
	var last_cf := Transform3D()
	var guard := 0.0
	while not done[0] and is_instance_valid(p):
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt; shot_t += dt; guard += dt
		if guard > 120.0:
			break
		if p._pc != last_pc:
			last_pc = p._pc
			var st: Dictionary = p.beat.steps[p._pc - 1] if p._pc > 0 and p._pc <= p.beat.steps.size() else {}
			if st.get("op", "") in ["shot", "camera"]:
				new_shot = true
				shot_t = 0.0
				lines_in_shot = 0
		# A coverage cut (master to a single, an insert) is a new shot too.
		if p._stage and is_instance_valid(p._stage) and p._stage.rig == null:
			var cf: Transform3D = p._stage._cam_from
			if not cf.is_equal_approx(last_cf):
				last_cf = cf
				if not new_shot:
					new_shot = true
					shot_t = 0.0
					lines_in_shot = 0
		var w: String = p._waiting
		if w in ["line", "card", "news", "choice"]:
			if shot_t < settle:
				continue
			lines_in_shot += 1
			if new_shot or w in ["card", "news", "choice"] or lines_in_shot % 4 == 0:
				if w == "line" and p._cur:
					p._cur.visible_characters = -1
				n += 1
				await _grab("%s_%02d_%s" % [id, n, w])
				new_shot = false
			if w == "choice":
				var c: Dictionary = p.beat.steps[p._pc - 1]
				p._chose(c.options[0]) if c.has("options") else p._skip()
			else:
				if w == "line" and p._cur:
					p._cur.visible_characters = -1
				p._advance()
			shot_t = settle * 0.5
