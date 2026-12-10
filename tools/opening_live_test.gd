extends Node
## No loading card before the opening (2026-12-10): plays the new-career opening as the main menu
## does and reports the black lead-in, the worst main-thread frames while it plays (and whether a
## card was up then), when the held cold open got built, and the swap into it.
## godot --headless res://tools/opening_live_test.tscn  [-- --skip=20]
const _BG := preload("res://core/bg_build.gd")
var t0 := 0
var slow: Array = []
var held_at := -1.0
var first_shot := -1.0
var done := false
var skip_at := -1.0
var cp: CutscenePlayer


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skip="):
			skip_at = float(a.substr(7))
	await get_tree().process_frame
	Game.save_path = "user://save_opening_test.json"
	Game.reset_new_game()
	Game.start_prologue()
	var LC: GDScript = load("res://ui/loading_card.gd")
	LC.want_held = "res://mission/run.tscn"
	var holder := Control.new()
	add_child(holder)
	t0 = Time.get_ticks_msec()
	Story.play("prologue", holder, func():
		print("OPENING over at %.1f s, worker idle=%s jobs_left=%d held=%s" % [_s(), _BG.is_idle(), _BG.jobs_left(), LC.held != null])
		var d := Node.new()
		get_tree().root.add_child(d)
		get_tree().current_scene = d
		var tg := Time.get_ticks_msec()
		await LC.go_run(get_tree())
		var run = get_tree().current_scene.get("world")
		print("SWAP %d ms, run=%s, speed=%d km/h" % [Time.get_ticks_msec() - tg, run != null, int(run.player.linear_velocity.length() * 3.6) if run else -1])
		done = true)
	print("STORY.PLAY returned at %.2f s" % _s())
	var last := Time.get_ticks_msec()
	while not done:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		if cp == null:
			var f := get_tree().root.find_children("*", "CutscenePlayer", true, false)
			if not f.is_empty():
				cp = f[0]
		if first_shot < 0 and cp and is_instance_valid(cp) and cp._clock0 >= 0:
			first_shot = _s()
			print("FIRST SHOT at %.2f s (black lead-in)" % first_shot)
		if held_at < 0 and LC.held != null:
			held_at = _s()
			print("HELD built by %.1f s" % held_at)
		if now - last > 40 and first_shot >= 0:
			var w: String = str(cp._waiting) if cp and is_instance_valid(cp) else "-"
			var card := cp and is_instance_valid(cp) and cp._overlay.get_child_count() > 0
			slow.append("%.1fs:%dms(%s%s)" % [_s(), now - last, w, ",card" if card else ""])
		last = now
		if skip_at > 0 and _s() > skip_at and cp and is_instance_valid(cp):
			skip_at = -1.0
			print("SKIP at %.1f s" % _s())
			cp._skip()
		if _s() > 140.0:
			print("TIMEOUT")
			break
	print("SLOW FRAMES (>40 ms after the first shot): ", slow)
	get_tree().quit()


func _s() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0
