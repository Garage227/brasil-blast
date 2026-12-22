class_name CutscenePlayer
extends Control
## Plays one story beat (core/story.gd) on top of anything: scenes, phone calls, newspaper
## inserts and freeze-frame cards. Steps run in order; lines wait for the player (or for their
## voice-over to end), directives run instantly unless they wait.
##
## Looks, picked by [shot: ...]:
##   black  the radio-drama card (dark screen, lines typed in the middle), the default
##   heads  talking heads: portraits left and right, subtitles in a box at the bottom
##   stage  an in-engine shot (ui/story_stage.gd) under letterbox bars, subtitles below
##   still  a picture: [shot: still img=res://art/story/x.png]
## Phone beats open with a ring and a handset card; news beats show a front page.
##
## Space, Enter, click or pad A: finish the line / next. Esc or Start: skip to the next choice
## (flags, cash and choices on the way still apply), or to the end.

signal finished

const CPS := 52.0
const LETTERBOX := 0.11

var beat: Dictionary = {}
var _pc := 0
var _mode := "black"
var _skipping := false
var _waiting := ""           # "", "line", "wait", "card", "news", "choice", "title", "ring"
var _wait_t := 0.0
var _chars := 0.0
var _cur: Label
var _vo: AudioStreamPlayer
var _prev_state := "hub"
var _vo_done := false
var _bg: ColorRect
var _stage: StoryStage
const _BG := preload("res://core/bg_build.gd")
const _GPU := preload("res://art/people/people_gpu.gd")
const _BOARD := preload("res://ui/panel_board.gd")
var _board: Control = null         ## the split screen of a beat with [panels: ...] (ui/panel_board.gd)
var _bg_live := false        ## this opening started background builds (core/bg_build.gd)
var _still: TextureRect
var _bars: Array[ColorRect] = []
var _drama: VBoxContainer          # black mode: lines stacked in the middle
var _sub: PanelContainer           # heads/stage mode: subtitle box
var _sub_who: Label
var _sub_text: Label
var _heads := {}                   # "left"/"right" -> PortraitCard
var _overlay: Control              # card / news / choice / phone overlays live here
var _music_tag: Label
var _hint: Control
var _speakers_seen: Array = []
var _caller := ""
var _fade: ColorRect               # a fade to black stays until the next shot lifts it
# Cine mode ([cine: bpm=120], opening v2): shots hold for bars of the music and cut on the bar,
# lines run as timed subtitles, freeze cards hold for their bars. Nothing waits for a key.
var _cine := false
var _bar := 2.0                    ## seconds per bar
var _clock0 := -1                  ## usec when the music (the edit's clock) started
var _seg_end := 0.0                ## when the current shot or card ends, on the music's clock
var _wait_until := 0.0
var _line_ready := 0.0
var _sub_until := 0.0
var _grain: ColorRect
var _logo_box: Control
var _logo_until := 0.0
var _auto_t := 0.0
var _end_dip := false
var _pieces := PackedStringArray()   ## the rest of a long stage line, shown piece by piece
var _pieces_who := ""
var _pieces_tw: Tween


## Cine mode: the pieces of a long line follow each other on the line's reading time.
func _cine_pieces() -> void:
	if _pieces_tw and _pieces_tw.is_valid():
		_pieces_tw.kill()
	_pieces_tw = create_tween()
	var first := maxf(1.6, float(_sub_text.text.length() if _sub_text.text != "" else 40) / 15.0)
	for p in _pieces:
		_pieces_tw.tween_interval(first)
		_pieces_tw.tween_callback(func():
			if _sub_text and is_instance_valid(_sub_text):
				_sub_text.text = p
				_sub_text.visible_characters = -1)
		first = maxf(1.6, float(p.length()) / 15.0)
	_pieces = PackedStringArray()


static func play(parent: Node, b: Dictionary, on_done: Callable = Callable()) -> CutscenePlayer:
	# On its own canvas layer, so menus rebuilding underneath (the hub) never cover or free it.
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.name = "Cutscene_" + str(b.get("id", ""))
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var p := CutscenePlayer.new()
	p.beat = b
	if on_done.is_valid():
		p.finished.connect(on_done)
	layer.add_child(p)
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIStyle.theme()
	_bg = ColorRect.new()
	_bg.color = Color(0.05, 0.045, 0.04, 1.0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_vo = AudioStreamPlayer.new()
	_vo.bus = "Voice"
	_vo.finished.connect(func(): _vo_done = true)
	add_child(_vo)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.z_index = 5
	add_child(_overlay)
	# Now-playing card: bottom-left, small, fades out after a few seconds.
	_music_tag = UIStyle.label("", 14, UIStyle.AMBER)
	_music_tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_music_tag.add_theme_constant_override("outline_size", 4)
	_music_tag.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_music_tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_music_tag.position = Vector2(28, -40)
	_music_tag.z_index = 6
	_music_tag.modulate.a = 0.0
	add_child(_music_tag)
	_hint = UIStyle.prompts([["ui_accept", "Continuar"], ["skip", "Pular"]], 13)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -24
	_hint.offset_bottom = -10
	_hint.modulate.a = 0.75
	_hint.z_index = 6
	add_child(_hint)
	CarRadio.suspend()
	_prev_state = Sfx.state
	Sfx.set_state("cutscene")
	match beat.get("kind", "scene"):
		"phone":
			_caller = str(beat.get("meta", {}).get("speaker", ""))
			if _caller == "":
				for st in beat.steps:
					if st.op == "line" and Story.speaker_id(st.who) != "juca":
						_caller = st.who
						break
			_set_mode("heads")
			_phone_card()
			Sfx.ui("phone_ring", -8.0)
			_waiting = "ring"
			_wait_t = 1.6
		_:
			_set_mode("black")
			if beat.steps.any(func(x): return x.op == "cine"):
				_cine_title(str(beat.get("title", "")))
			elif str(beat.get("title", "")) != "":
				_title_card(beat.title)
			else:
				_run.call_deferred()
	if beat.get("kind", "") != "phone":
		Sfx.ui("radio_squelch", -12.0)


# ---------------------------------------------------------------- the step machine

func _run() -> void:
	_waiting = ""
	while _pc < beat.steps.size():
		var st: Dictionary = beat.steps[_pc]
		_pc += 1
		if _exec(st):
			return
	if _cine and not _skipping and _clock0 >= 0 and _now() < _seg_end:
		_wait_until = _seg_end
		_waiting = "cine_end"
		return
	_finish()


## Review tools only (tools/cine_shots.gd --step=): the edit's clock counts frames, so a slow
## renderer still plays every frame of the cut. 0 = the real clock.
static var step_clock := 0.0
var _stepped := 0.0


func _now() -> float:
	if step_clock > 0.0:
		return _stepped if _clock0 >= 0 else 0.0
	return float(Time.get_ticks_usec() - _clock0) / 1e6 if _clock0 >= 0 else 0.0


## Cine mode: a cut (shot, freeze, card) waits for the bar the current one ends on.
func _gate() -> bool:
	if not _cine or _skipping or _clock0 < 0:
		return false
	if _now() + 0.004 < _seg_end:
		_pc -= 1
		_wait_until = _seg_end
		_waiting = "cine"
		return true
	return false


## Cine prebuild with no loading card (Daniel 2026-12-10: "We dont really need a loading screen
## before the opening cinematic"; the card came in 2026-12-09). Only the first stage (and its
## cockpit car) builds up front, on a beat of black before the music. The other districts, and the
## cold open's own when the caller wants the run held (new career), build on a worker thread while
## the opening plays (core/bg_build.gd). Work that must stay on the main thread (car paint
## templates, the held run) waits for the still frames of the cards (_bg_window).
func _prebuild_live(list: String) -> void:
	await get_tree().process_frame
	var items := list.split(",", false)
	var now := int(beat.steps.filter(func(x): return x.op == "cine")[0].kv.get("now", 1))
	if _board:
		if step_clock > 0.0:
			now = items.size()         # frame-by-frame review: nothing races the clock
		_board.build_hosts(items, now)
	elif is_instance_valid(_stage) and not items.is_empty():
		if step_clock > 0.0:
			now = items.size()
		_stage.prebuild(",".join(items.slice(0, now)))
	var q := []
	for i in range(now, items.size()):
		var did := items[i].get_slice(":", 0)
		q.append(["stage:" + did, did])
	var LC: GDScript = load("res://ui/loading_card.gd")
	if LC.want_held != "":
		var def := MissionDef.load_id(Game.current_job)
		var run_key := ""
		if def and def.layout == "":
			run_key = "run:" + def.district
			q.append([run_key, def.district])
		# First in line: it needs one long still (the Major's card), the paints fit in the short ones.
		var tree := get_tree()
		_BG.job(func(): LC.build_held(tree), 2.6, func(): return run_key == "" or not _BG.pending(run_key))
		if def:
			for j in RunController.paint_jobs(def):
				var model: String = j[0]
				var col: Color = j[2]
				_BG.job(func(): CarArt.build(model, col, 0.0, Vector3(1.8, 1.4, 4.6), Vector2(-1.3, 1.4)).free(), 0.22)
	_bg_live = true
	_BG.districts(q)
	if _board:
		_board.hosts.values()[0].prewarm_shots(beat.steps.slice(_pc))
	elif is_instance_valid(_stage):
		_stage.prewarm_shots(beat.steps.slice(_pc))
	if _waiting == "prebuild":
		_run()


## A card holds a still frame for its bars: once it has drawn, the main-thread jobs that fit run
## there, and a stall shows nothing (the music plays on in the audio thread, the edit keeps its clock).
func _bg_window(settle := 0.0) -> void:
	if not _bg_live or _BG.jobs_left() == 0:
		return
	if settle > 0.0:
		await get_tree().create_timer(settle).timeout     # the flash and the name land first
	await get_tree().process_frame
	await get_tree().process_frame
	if _waiting == "done" or _skipping:
		return
	var left := _seg_end - _now() - 0.3
	if left > 0.15:
		_BG.run_jobs(Time.get_ticks_msec() + int(left * 1000.0))


## A shot on a stage whose district is still on the worker waits for it (only on a slow PC).
func _bg_wait_stage(key: String) -> void:
	while _BG.pending(key) and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree() and _waiting == "bg":
		_run()


func _segment(bars: float) -> void:
	if _clock0 < 0:
		_clock0 = Time.get_ticks_usec()
		_seg_end = 0.0
	_seg_end += bars * _bar


## Runs one step; returns true when it blocks (waits for time or input).
func _exec(st: Dictionary) -> bool:
	if st.op in ["shot", "logo", "card", "freeze", "panels"] and not (_cine and _clock0 >= 0 and not _skipping and _now() < _seg_end):
		_kill_credit()                     # a credit belongs to its shot: the cut takes it away
	match st.op:
		"cine":
			_cine = true
			_bar = 240.0 / maxf(float(st.kv.get("bpm", 120.0)), 30.0)
			_hint.visible = false
			if not _skipping:
				_cine_grain()
			if not _skipping and _board == null and _BOARD.wanted(beat.steps):
				_board = _BOARD.new()
				_board.player = self
				add_child(_board)
				move_child(_board, _bg.get_index() + 1)
				_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				_board.compile(beat.steps.slice(_pc), _bar)
			if str(st.kv.get("prebuild", "")) != "" and not _skipping:
				if _board:
					_waiting = "prebuild"
					_prebuild_live(str(st.kv.prebuild))
					return true
				if _stage == null:
					_stage = StoryStage.new()
					add_child(_stage)
					move_child(_stage, _bg.get_index() + 1)
				_stage.visible = false
				_waiting = "prebuild"
				_prebuild_live(str(st.kv.prebuild))
				return true
		"panels":
			if _skipping or _board == null:
				return false
			if _gate():
				return true
			_kill_credit()
			_overlay_clear()
			_bg.color = Color.BLACK
			if _mode != "stage":
				_set_mode("stage")
			_segment(float(st.kv.get("bars", 2.0)))
			_board.start_segment(st, _now())
		"panel", "move", "close", "hold", "name":
			pass                         # the board read them all at the start and plays them on their beats
		"logo":
			if not _skipping:
				_logo(st)
		"credit":
			if not _skipping:
				if st.kv.has("t") and _cine:
					# Beats into the segment, on the music's clock.
					var cseg := _seg_end
					get_tree().create_timer(float(st.kv.t) * _bar / 4.0).timeout.connect(func():
						if not _skipping and _waiting != "done" and _seg_end == cseg:
							_credit(st))
				else:
					_credit(st)
		"line":
			if _skipping:
				return false
			if _cine:
				var now := _now()
				if now + 0.01 < _line_ready and now + 0.05 < _seg_end:
					_pc -= 1
					_wait_until = minf(_line_ready, _seg_end)
					_waiting = "cine"
					return true
				_show_line(st)
				_waiting = ""
				var read := maxf(2.2, float(str(st.text).length()) / 15.0)
				_line_ready = now + read
				_sub_until = now + read + 0.9
				return false
			_show_line(st)
			return true
		"wait":
			if _skipping:
				return false
			_waiting = "wait"
			_wait_t = float(st.t)
			return true
		"set":
			for f in st.flags:
				Story.set_flag(f)
		"clear":
			for f in st.flags:
				Story.set_flag(f, false)
		"cash":
			Game.cash = maxi(0, Game.cash + int(st.n))
			Game.changed.emit()
		"goto":
			_jump(st.label)
		"if":
			if Story.cond_ok(st.cond):
				_jump(st.label)
		"label":
			pass
		"end":
			_pc = beat.steps.size()
		"music", "tape":
			if not _skipping:
				if _cine and _clock0 < 0:
					_clock0 = Time.get_ticks_usec()       # the edit runs on the music's clock
					_seg_end = 0.0
				var lab := Story.play_music(st.cue)
				if _cine:
					lab = ""                    # the opening's own score: no now-playing card
				_music_tag.text = lab
				if st.op == "tape" and lab != "":
					_music_tag.text = "▶ fita  " + lab.trim_prefix("♪ ")
				_now_playing()
		"sfx":
			if not _skipping and not (_board and st.kv.has("t")):
				Sfx.ui(st.name, float(st.kv.get("db", -6.0)))
		"ring":
			if not _skipping:
				Sfx.ui("phone_ring", -8.0)
				_waiting = "wait"
				_wait_t = float(st.kv.get("t", 1.6))
				return true
		"hangup":
			if not _skipping:
				Sfx.ui("ui_click", -6.0)
		"shot":
			if not _skipping:
				if _cine:
					if _gate():
						return true
					var bg_key := "stage:" + str(st.kv.get("district", "aterro"))
					if _bg_live and _BG.pending(bg_key):
						_pc -= 1
						_waiting = "bg"
						_bg_wait_stage(bg_key)
						return true
					# The cast is built on this thread: never while the worker is building a crowd.
					if _bg_live and not _GPU.main_enter():
						_pc -= 1
						_wait_until = 0.0
						_waiting = "cine"
						return true
					var len_s := float(st.kv.get("bars", 2.0)) * _bar
					st.kv["dur"] = len_s
					_overlay_clear()
					_shot(st)
					if _bg_live:
						_GPU.main_leave()
					if _stage:
						_stage.visible = true
					_segment(float(st.kv.get("bars", 2.0)))
				else:
					_shot(st)
		"letterbox":
			_letterbox(st.args.is_empty() or st.args[0] != "off")
		"fade":
			if not _skipping:
				var t := float(st.kv.get("t", 0.6))
				var to_black: bool = st.args.is_empty() or st.args[0] != "in"
				if not to_black and _fade:
					_fade.queue_free()
					_fade = null
				var cr := ColorRect.new()
				cr.color = Color(0, 0, 0, 0.0 if to_black else 1.0)
				cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cr.z_index = 4
				add_child(cr)
				var tw := create_tween()
				tw.tween_property(cr, "color:a", 1.0 if to_black else 0.0, t)
				if not to_black:
					tw.tween_callback(cr.queue_free)
				else:
					if _fade:
						_fade.queue_free()
					_fade = cr
				_waiting = "wait"
				_wait_t = t
				return true
		"freeze":
			if _gate():
				return true
			if _stage:
				_stage.frozen = true
				_stage.freeze_people()
				if _stage.rig:
					_stage.rig.stop_audio()
			if not _skipping:
				_freeze_hit(not _cine)
		"card":
			if _skipping:
				return false
			if _cine:
				if _gate():
					return true
				_card(st)
				_waiting = ""
				_segment(float(st.kv.get("bars", 1.0)))
				_bg_window(0.25)         # the flash and the name land first
				return false
			_card(st)
			return true
		"news":
			if _skipping:
				return false
			_news(st.fields)
			return true
		"radio":
			pass
		"camera":
			if _stage and not _skipping:
				var kv: Dictionary = _stage.params.duplicate()
				kv.merge(st.kv, true)
				_stage._camera(kv)
		"choice":
			_skipping = false
			_choice(st)
			return true
	return false


func _now_playing() -> void:
	var tw := create_tween()
	if _music_tag.text == "":
		tw.tween_property(_music_tag, "modulate:a", 0.0, 0.3)
		return
	_music_tag.modulate.a = 0.0
	tw.tween_property(_music_tag, "modulate:a", 1.0, 0.6)
	tw.tween_interval(5.0)
	tw.tween_property(_music_tag, "modulate:a", 0.0, 1.2)


func _jump(label: String) -> void:
	var to: int = beat.labels.get(label, -1)
	if to < 0:
		push_warning("Story: %s has no label '%s'" % [beat.id, label])
		_pc = beat.steps.size()
	else:
		_pc = to + 1


func _process(delta: float) -> void:
	if step_clock > 0.0 and _clock0 >= 0:
		_stepped += step_clock
	if _cine:
		if _cur and _cur.visible_characters >= 0 and _cur.visible_characters < _cur.text.length():
			_chars += delta * 70.0
			_cur.visible_characters = int(_chars)
		if _sub_text and _sub_text.text != "" and _clock0 >= 0 and _now() > _sub_until:
			_sub_text.text = ""
		if _logo_box and is_instance_valid(_logo_box) and _now() > _logo_until:
			var lb := _logo_box
			_logo_box = null
			var tw := create_tween()
			tw.tween_property(lb, "modulate:a", 0.0, 0.25)
			tw.tween_callback(lb.queue_free)
		if _waiting == "cine_end" and not _end_dip and _now() >= _wait_until - 0.45:
			# The edit dips to black on its last half second, so the hand-off to the run is a cut
			# from black, not a jump from one moving picture to another (2026-12-09 playtest).
			_end_dip = true
			var dip := ColorRect.new()
			dip.color = Color(0, 0, 0, 0)
			dip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dip.z_index = 6
			add_child(dip)
			create_tween().tween_property(dip, "color:a", 1.0, 0.4)
		if _bg_live and _waiting == "cine" and _seg_end - _now() < 0.8 and _pc < beat.steps.size() and beat.steps[_pc].op == "shot" and not _BG.is_idle():
			_GPU.main_waits = true       # the worker finishes the person it is on, then lets the cut through
		if _waiting in ["cine", "cine_end"] and _now() >= _wait_until:
			if _waiting == "cine_end":
				_finish()
			else:
				_waiting = ""
				_run()
			return
	match _waiting:
		"line":
			if _cur and _cur.visible_characters >= 0 and _cur.visible_characters < _cur.text.length():
				_chars += delta * CPS
				_cur.visible_characters = int(_chars)
			elif _cur:
				_cur.visible_characters = -1
				if _mode == "stage" and _vo.stream == null and Game.settings.get("story_auto", true):
					# Timed lines (fix 12): a stage scene plays on like film; a press still skips ahead.
					_auto_t -= delta
					if _auto_t <= 0.0:
						_advance()
				elif _vo_done and _vo.stream != null:
					_wait_t -= delta
					if _wait_t <= 0.0:
						_advance()
		"wait", "ring", "title":
			_wait_t -= delta
			if _wait_t <= 0.0:
				if _waiting == "title":
					_overlay_clear()
				_run()


func _advance() -> void:
	match _waiting:
		"line":
			if _cur and _cur.visible_characters != -1 and _cur.visible_characters < _cur.text.length():
				_cur.visible_characters = -1
				return
			if not _cine and not _pieces.is_empty():
				# The next piece of a long line.
				_sub_text.text = _pieces_who + _pieces[0]
				_pieces = _pieces.slice(1)
				_sub_text.visible_characters = 0
				_chars = 0.0
				_auto_t = maxf(2.0, float(_sub_text.text.length()) / 15.0) + 0.5
				return
			_vo.stop()
			Sfx.ui("ui_click", -16.0)
			_run()
		"card", "news", "title":
			_overlay_clear()
			if _stage:
				_stage.frozen = false
			_run()
		"wait", "ring":
			_wait_t = 0.0


func _skip() -> void:
	if _waiting == "choice":
		return
	_GPU.main_waits = false
	_vo.stop()
	_overlay_clear()
	_skipping = true
	if _board:
		_board.stop_audio()
	if _bg_live:
		_BG.cancel()      # the run loads the normal way (go_run waits for the worker to stop)
	if _stage and is_instance_valid(_stage) and _stage.rig and is_instance_valid(_stage.rig):
		_stage.rig.stop_audio()
	_run()


func _finish() -> void:
	if not is_inside_tree() or _waiting == "done":
		return
	_waiting = "done"
	_GPU.main_waits = false
	if _board:
		_board.stop_audio()
	if _stage and is_instance_valid(_stage) and _stage.rig and is_instance_valid(_stage.rig):
		_stage.rig.stop_audio()
	_vo.stop()
	Sfx.set_state(_prev_state)
	if beat.get("kind", "") == "phone":
		Sfx.ui("ui_click", -6.0)
	CarRadio.resume()
	var layer := get_parent()
	finished.emit()
	if layer is CanvasLayer:
		layer.queue_free()
	else:
		queue_free()


func _input(event: InputEvent) -> void:
	if _waiting == "done":
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_skip()
	elif _cine and _waiting != "choice":
		# A press or a click moves the edit on one cut (Daniel 2026-12-08); Esc still skips it all.
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			var now := _now()
			_seg_end = minf(_seg_end, now)
			_line_ready = minf(_line_ready, now)
			_sub_until = minf(_sub_until, now)
			if _waiting in ["cine", "cine_end"]:
				_wait_until = now
		return
	elif _waiting != "choice" and (event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		get_viewport().set_input_as_handled()
		_advance()


# ---------------------------------------------------------------- looks

func _set_mode(m: String) -> void:
	_mode = m
	if _drama:
		_drama.get_parent().queue_free()
		_drama = null
	if _sub:
		_sub.queue_free()
		_sub = null
	for k in _heads:
		_heads[k].queue_free()
	_heads = {}
	if m == "black":
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		move_child(center, _overlay.get_index())
		_drama = VBoxContainer.new()
		_drama.custom_minimum_size = Vector2(760, 0)
		_drama.add_theme_constant_override("separation", 14)
		center.add_child(_drama)
		_letterbox(false)
		_rules(true)
		return
	_rules(false)
	_sub = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.035, 0.03, 0.82 if m != "stage" else 0.0)
	sb.set_content_margin_all(14)
	_sub.add_theme_stylebox_override("panel", sb)
	_sub.anchor_left = 0.14
	_sub.anchor_right = 0.86
	# Pinned to the bottom and growing upward, so two-line subtitles never fall off the frame.
	_sub.anchor_top = 0.955 if m == "heads" else 0.965
	_sub.anchor_bottom = _sub.anchor_top
	_sub.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if _cine and m == "stage":
		# Cinema subtitles: in the lower black bar, no box, no names.
		# Centred in the lower bar, so a long line never runs off the bottom of the screen.
		var hb := _cine_bar()
		_sub.anchor_top = 1.0 - hb * 0.5
		_sub.anchor_bottom = 1.0 - hb * 0.5
		_sub.grow_vertical = Control.GROW_DIRECTION_BOTH
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.z_index = 4            # over the letterbox bar: long lines run into the black
	add_child(_sub)
	move_child(_sub, _overlay.get_index())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_sub.add_child(vb)
	_sub_who = UIStyle.label("", 17, UIStyle.AMBER)
	_sub_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if m == "stage" else HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_sub_who)
	_sub_text = UIStyle.wrap("", 21, UIStyle.TEXT, 600)
	_sub_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if m == "stage" else HORIZONTAL_ALIGNMENT_LEFT
	if m == "stage":
		_sub_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_sub_text.add_theme_constant_override("outline_size", 6)
		_sub_who.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_sub_who.add_theme_constant_override("outline_size", 5)
	vb.add_child(_sub_text)
	if _cine and m == "stage":
		_sub_who.visible = false
		_fit_bar_subs()
		_sub_text.custom_minimum_size.x = 0
		_sub_text.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
	if m == "heads":
		for side in ["left", "right"]:
			var pc := PortraitCard.new()
			pc.anchor_left = 0.04 if side == "left" else 0.70
			pc.anchor_right = 0.30 if side == "left" else 0.96
			pc.anchor_top = 0.10
			pc.anchor_bottom = 0.70
			pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pc.flip = side == "right"
			add_child(pc)
			move_child(pc, _sub.get_index())
			_heads[side] = pc
	_letterbox(m == "stage" or m == "still")
	if m == "stage":
		_cine_grain()
	if _grain:
		_grain.visible = m == "stage" or _cine
	if m == "stage" and not _cine:
		# Subtitles sit in the lower bar, like the opening's; the speaker's name stays small above.
		var hb := _cine_bar()
		_sub.anchor_top = 1.0 - hb * 0.5
		_sub.anchor_bottom = _sub.anchor_top
		_sub.grow_vertical = Control.GROW_DIRECTION_BOTH
		_sub_who.visible = false            # the name goes in front of the line (one less row in the bar)
		_fit_bar_subs()
		_sub_text.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))


## Subtitles in the 2.39 bar (Daniel 2026-12-08 playtest: two lines ran off the bottom at 3440x1440):
## no box margins, a wide line, and a type size that fits two rows inside the bar's height.
func _fit_bar_subs() -> void:
	var sb := _sub.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.set_content_margin_all(0)
	_sub.anchor_left = 0.06
	_sub.anchor_right = 0.94
	_sub_text.custom_minimum_size.x = 0
	var bar_h := _cine_bar() * get_viewport_rect().size.y
	var fs := clampi(int(bar_h * 0.34), 14, UIStyle.px(30))
	_sub_text.add_theme_font_size_override("font_size", fs)
	_sub_text.add_theme_constant_override("line_spacing", -int(fs * 0.12))


## Long lines are cut into pieces at sentence or comma breaks, each shown on its own, so a
## subtitle is never more than about two rows in the bar.
const CHUNK := 86


static func chunks(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var rest := text.strip_edges()
	while rest.length() > CHUNK:
		var cut := -1
		for sep in [". ", "? ", "! ", "... ", ": ", "; ", ", "]:
			var i := rest.rfind(sep, CHUNK)
			if i >= 24:
				cut = i + sep.length()
				break
		if cut < 0:
			cut = rest.rfind(" ", CHUNK)
			if cut < 24:
				break
		out.append(rest.substr(0, cut).strip_edges())
		rest = rest.substr(cut).strip_edges()
	if rest != "":
		out.append(rest)
	return out


var _rule_nodes: Array = []


func _rules(on: bool) -> void:
	for r in _rule_nodes:
		r.queue_free()
	_rule_nodes.clear()
	if not on:
		return
	for y in [0.12, 0.88]:
		var r := ColorRect.new()
		r.color = Color(UIStyle.ORANGE, 0.6)
		r.anchor_left = 0.1
		r.anchor_right = 0.9
		r.anchor_top = y
		r.anchor_bottom = y
		r.offset_bottom = 2
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		_rule_nodes.append(r)


func _letterbox(on: bool) -> void:
	if _bars.is_empty():
		for i in 2:
			var b := ColorRect.new()
			b.color = Color.BLACK
			b.anchor_left = 0.0
			b.anchor_right = 1.0
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.z_index = 3
			add_child(b)
			_bars.append(b)
	# One film language (2026-12-08 review, fix 12): every in-engine scene is 2.39:1, like the opening.
	var h := (_cine_bar() if (_cine or _mode == "stage") else LETTERBOX) if on else 0.0
	_bars[0].anchor_top = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_bars[0], "anchor_bottom", h, 0.5)
	_bars[1].anchor_bottom = 1.0
	tw.tween_property(_bars[1], "anchor_top", 1.0 - h, 0.5)


func _shot(st: Dictionary) -> void:
	var mode: String = st.mode
	if _fade:
		# A new shot comes up out of the black.
		var f := _fade
		_fade = null
		var tw := create_tween()
		tw.tween_interval(0.15)
		tw.tween_property(f, "color:a", 0.0, 0.7)
		tw.tween_callback(f.queue_free)
	if mode == "keep":
		return
	if _still:
		_still.queue_free()
		_still = null
	if mode != "stage" and _stage:
		_stage.queue_free()
		_stage = null
	_bg.color = Color(0.05, 0.045, 0.04, 1.0) if mode in ["black", "heads"] else Color.BLACK
	match mode:
		"stage":
			if _stage == null:
				_stage = StoryStage.new()
				add_child(_stage)
				move_child(_stage, _bg.get_index() + 1)
			_stage.setup(st.kv)
		"still":
			var p := str(st.kv.get("img", ""))
			_still = TextureRect.new()
			_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if ResourceLoader.exists(p):
				_still.texture = load(p)
			add_child(_still)
			move_child(_still, _bg.get_index() + 1)
	if mode != _mode:
		_set_mode(mode)
	if mode == "heads":
		for side in ["left", "right"]:
			var who := str(st.kv.get(side, ""))
			_heads[side].set_who(who)
			_heads[side].visible = who != ""


func _show_line(st: Dictionary) -> void:
	_waiting = "line"
	var who: String = st.who
	if _stage and is_instance_valid(_stage):
		_stage.set_speaker(Story.speaker_id(who))
	var name := Story.display_name(who)
	var entry := Story.cast_entry(who)
	var style := str(entry.get("style", ""))
	var col := Story.speaker_colour(who)
	var text: String = st.text
	if style == "radio":
		text = "« %s »" % text
	if _mode == "black":
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_drama.add_child(row)
		if who != "Narrador":
			row.add_child(UIStyle.label(name, 15, col if not entry.is_empty() else UIStyle.AMBER))
		_cur = UIStyle.wrap(text, 19 if who != "Narrador" else 18, UIStyle.TEXT if who != "Narrador" else Color(0.75, 0.72, 0.66), 760)
		if who == "Narrador":
			_cur.add_theme_font_size_override("font_size", 18)
		row.add_child(_cur)
		var rows := _drama.get_children()
		while rows.size() > 4:
			rows[0].queue_free()
			rows.pop_front()
	else:
		_sub_who.text = "" if who == "Narrador" else name + ("  (%s)" % st.mood if st.mood != "" and Game.settings.get("story_moods", false) else "")
		_sub_who.add_theme_color_override("font_color", col)
		_pieces = PackedStringArray()
		if _mode == "stage":
			_pieces = chunks(text)
			_pieces_who = "" if (who == "Narrador" or _cine) else name + ": "
			text = _pieces_who + _pieces[0]
			_pieces = _pieces.slice(1)
		_sub_text.text = text
		if _mode == "stage" and _cine and not _pieces.is_empty():
			_cine_pieces()
		_sub_text.add_theme_color_override("font_color", Color(0.80, 0.77, 0.70) if who == "Narrador" else UIStyle.TEXT)
		_cur = _sub_text
		if _mode == "heads":
			_place_head(who, st.mood)
	_cur.visible_characters = 0
	_chars = 0.0
	_auto_t = maxf(2.4, float(text.length()) / 15.0) + 0.6
	# Voice-over slot: audio/vo/<line id>.ogg plays when it exists; the line then moves on by itself.
	_vo_done = false
	_vo.stream = null
	var vp := Story.vo_path(st)
	if vp != "":
		_vo.stream = load(vp)
		_vo.play()
		_wait_t = 0.6
		Sfx.duck_music(4.0)


## Talking heads: the speaker lights up on their side (Juca and the crew left, the caller or the
## other party right). A new speaker takes the side of whoever spoke longest ago.
func _place_head(who: String, mood: String) -> void:
	if who == "Narrador":
		for k in _heads:
			_heads[k].active = false
		return
	var side := ""
	var sid0 := Story.speaker_id(who)
	for k in _heads:
		var hw: String = _heads[k].who
		if hw == who or (sid0 != "" and Story.speaker_id(hw) == sid0):
			side = k
	if side == "":
		var sid := Story.speaker_id(who)
		var pref := "left" if sid == "juca" or (sid != "" and Story.cast[sid].get("side", "") == "left") else "right"
		if beat.get("kind", "") == "phone" and who == _caller:
			pref = "right"
		var other := "right" if pref == "left" else "left"
		var juca_side := ""
		for k in _heads:
			if Story.speaker_id(_heads[k].who) == "juca":
				juca_side = k
		if _heads[pref].who == "":
			side = pref
		elif _heads[other].who == "":
			side = other
		elif sid == "juca":
			side = "left"
		elif juca_side != "":
			side = "right" if juca_side == "left" else "left"     # Juca stays on screen
		else:
			side = "right" if _speakers_seen.find(_heads.right.who) < _speakers_seen.find(_heads.left.who) else "left"
	_heads[side].set_who(who, mood)
	_heads[side].visible = true
	for k in _heads:
		_heads[k].active = k == side
	_speakers_seen.erase(who)
	_speakers_seen.append(who)


func _overlay_clear() -> void:
	for c in _overlay.get_children():
		c.queue_free()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _title_card(t: String) -> void:
	# Dossiê intro card: a manila file slides in with the beat's title typed on its label.
	var card := FileCard.new()
	card.title = t
	card.faixa = not UIStyle.story_dossie()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -200
	card.offset_bottom = 200
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.rotation = 0.0 if card.faixa else deg_to_rad(-1.5)
	card.pivot_offset = Vector2(330, 200)
	_overlay.add_child(card)
	card.modulate.a = 0.0
	card.position.y += 40
	var tw := create_tween().set_parallel()
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.tween_property(card, "position:y", card.position.y - 40, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.ui("shift", -10.0)
	_waiting = "title"
	_wait_t = 2.8


## Freeze-frame card, Cidade de Deus style: the picture stops, a name slams in, one dry line.
func _card(st: Dictionary) -> void:
	_waiting = "card"
	if _stage:
		_stage.frozen = true
	Sfx.ui("shift", -4.0)
	var tint := ColorRect.new()
	tint.color = Color(0.95, 0.75, 0.2, 0.18)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(tint)
	var who := str(st.kv.get("who", ""))
	if who != "" and _stage == null:
		var pc := PortraitCard.new()
		pc.anchor_left = 0.08
		pc.anchor_right = 0.36
		pc.anchor_top = 0.16
		pc.anchor_bottom = 0.80
		pc.set_who(who)
		pc.active = true
		_overlay.add_child(pc)
	var vb := VBoxContainer.new()
	vb.anchor_left = 0.40 if who != "" and _stage == null else 0.08
	vb.anchor_right = 0.94
	vb.anchor_top = 0.55
	vb.anchor_bottom = 0.85
	vb.add_theme_constant_override("separation", 8)
	_overlay.add_child(vb)
	var t := UIStyle.label(st.title.to_upper(), 46, UIStyle.YELLOW)
	t.add_theme_font_override("font", UIStyle.font("display"))
	t.add_theme_color_override("font_outline_color", Color.BLACK)
	t.add_theme_constant_override("outline_size", 12)
	if str(st.kv.get("pos", "")).ends_with("r"):
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(t)
	if st.sub != "":
		# The dry line on a strip of typed paper, Dossiê style.
		var strip := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		var dz := UIStyle.story_dossie()
		sb.bg_color = UIDossie.PAPER if dz else Color(0.07, 0.07, 0.08, 0.88)
		if not dz:
			sb.border_width_bottom = 4
			sb.border_color = UIStyle.YELLOW
		sb.set_content_margin_all(10)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 6
		strip.add_theme_stylebox_override("panel", sb)
		strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		strip.rotation = deg_to_rad(-1.0) if dz else 0.0
		var s := UIStyle.wrap(st.sub, 18, UIDossie.INK if dz else UIStyle.TEXT, 560)
		s.add_theme_font_override("font", UIStyle.font("type") if dz else UIStyle.font("body"))
		strip.add_child(s)
		vb.add_child(strip)
	t.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(t, "scale", Vector2.ONE, 0.18)


## A newspaper front page: masthead, date, headline, sub, a photo box and a column of text.
## "foto: censura" prints the censor's hole; the recipe goes in texto.
func _news(f: Dictionary) -> void:
	_waiting = "news"
	Sfx.ui("tape_eject", -14.0)
	if not UIStyle.story_dossie():
		var np := NewsPlate.new()
		np.fields = f
		np.anchor_left = 0.20
		np.anchor_right = 0.80
		np.anchor_top = 0.30
		np.anchor_bottom = 0.55
		np.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(np)
		np.modulate.a = 0.0
		create_tween().tween_property(np, "modulate:a", 1.0, 0.25)
		return
	var page := DossieNews.new()
	page.fields = f
	page.anchor_left = 0.24
	page.anchor_right = 0.76
	page.anchor_top = 0.06
	page.anchor_bottom = 0.74
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.rotation = deg_to_rad(-1.6)
	_overlay.add_child(page)
	page.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(page, "modulate:a", 1.0, 0.35)


func _choice(st: Dictionary) -> void:
	_waiting = "choice"
	_overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.anchor_left = 0.30
	box.anchor_right = 0.70
	box.anchor_top = 0.40
	box.anchor_bottom = 0.70
	box.add_theme_constant_override("separation", 10)
	_overlay.add_child(box)
	var first: Button = null
	for opt in st.options:
		var ok: bool = opt.if.is_empty() or Story.cond_ok(opt.if)
		if not ok:
			continue
		var b := UIStyle.button(opt.text, _chose.bind(opt), true, 420)
		b.custom_minimum_size.y = 46
		b.add_theme_font_size_override("font_size", 19)
		box.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus.call_deferred()
	else:
		_overlay_clear()
		_run()


func _chose(opt: Dictionary) -> void:
	if _waiting != "choice":
		return
	Story.choose(beat.id, opt.key)
	_overlay_clear()
	if opt.label != "":
		_jump(opt.label)
	_run()


func _phone_card() -> void:
	var name := Story.display_name(_caller) if _caller != "" else "Desconhecido"
	var l := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = UIStyle.YELLOW
	psb.skew = Vector2(-0.18, 0)
	psb.set_content_margin_all(8)
	psb.content_margin_left = 18
	psb.content_margin_right = 22
	l.add_theme_stylebox_override("panel", psb)
	var pl := UIStyle.label("☎  LIGAÇÃO  ·  %s" % name.to_upper(), 22, UIStyle.INK)
	pl.add_theme_font_override("font", UIStyle.font("head"))
	l.add_child(pl)
	l.position = Vector2(28, 40)
	l.z_index = 6
	add_child(l)
	var t := create_tween().set_loops(3)
	t.tween_property(l, "modulate:a", 0.35, 0.25)
	t.tween_property(l, "modulate:a", 1.0, 0.25)
	if _heads.has("right"):
		_heads.right.set_who(_caller)
		_heads.right.phone = true


# ---------------------------------------------------------------- placeholder art

## A portrait slot. Draws art/portraits/<id>[_mood].png when it exists, otherwise a placeholder
## card: the cast colour, a silhouette, the name and the mood (until the character art is in).
class PortraitCard extends Control:
	var who := ""
	var mood := ""
	var active := false:
		set(v):
			active = v
			queue_redraw()
	var flip := false
	var phone := false
	var _tex: Texture2D

	func set_who(w: String, m := "") -> void:
		who = w
		mood = m
		_tex = Story.portrait(w, m) if w != "" else null
		queue_redraw()

	func _draw() -> void:
		if who == "":
			return
		var r := Rect2(Vector2.ZERO, size)
		var dim := 1.0 if active else 0.5
		var col := Story.speaker_colour(who)
		if _tex:
			draw_texture_rect(_tex, r, false, Color(dim, dim, dim), false)
		else:
			draw_rect(r, Color(0.10, 0.09, 0.08, 0.92))
			draw_rect(r.grow(-6), Color(col.darkened(0.55), 0.9 * dim))
			var c := Vector2(size.x * 0.5, size.y * 0.42)
			var hr := size.x * 0.17
			var sil := Color(col.lightened(0.1), dim)
			draw_circle(c, hr, sil)
			var sh := PackedVector2Array([c + Vector2(-hr * 2.3, hr * 3.4), c + Vector2(-hr * 1.1, hr * 1.2),
				c + Vector2(hr * 1.1, hr * 1.2), c + Vector2(hr * 2.3, hr * 3.4)])
			draw_colored_polygon(sh, sil)
			var f := UIStyle.font("head")
			var name := Story.display_name(who)
			draw_string(f, Vector2(10, size.y - 34), name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 20, Color(1, 0.92, 0.75, dim))
			draw_string(f, Vector2(10, size.y - 12), ("(%s)" % mood) if mood != "" else "retrato provisório", HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 13, Color(0.8, 0.75, 0.65, 0.8 * dim))
		draw_rect(r, UIStyle.YELLOW if active else UIStyle.LINE, false, 3.0 if active else 2.0)
		if active:
			for i in 3:
				draw_rect(Rect2(0, size.y + 2 + i * 4, size.x, 4), UIStyle.STRIPE[i])
		if phone:
			draw_string(UIStyle.font("head"), Vector2(12, 26), "☎", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.AMBER)


## Dossiê title card: a manila case file, typed label with the beat's title, a red stamp and a
## paper-clipped index card. Story beats with a title open on it.
class FileCard extends Control:
	var title := ""
	var faixa := false   ## UI style "faixa": a Faixa title plate instead of the manila file

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var k := h / 400.0
		if faixa:
			var pr := Rect2(Vector2(0, h * 0.30), Vector2(w, h * 0.40))
			var s := 22.0 * k
			draw_colored_polygon(PackedVector2Array([pr.position + Vector2(s, 0) + Vector2(8, 10) * k, Vector2(pr.end.x, pr.position.y) + Vector2(8, 10) * k,
				pr.end - Vector2(s, 0) + Vector2(8, 10) * k, Vector2(pr.position.x, pr.end.y) + Vector2(8, 10) * k]), Color(0, 0, 0, 0.45))
			draw_colored_polygon(PackedVector2Array([pr.position + Vector2(s, 0), Vector2(pr.end.x, pr.position.y),
				pr.end - Vector2(s, 0), Vector2(pr.position.x, pr.end.y)]), Color(0.07, 0.07, 0.08, 0.92))
			for i in 3:
				draw_rect(Rect2(Vector2(pr.position.x, pr.end.y + i * 5 * k), Vector2(w, 5 * k)), UIStyle.STRIPE[i])
			draw_string(UIStyle.font("head"), Vector2(0, pr.position.y + 36 * k), "RIO · 1974", HORIZONTAL_ALIGNMENT_CENTER, w, int(16 * k), UIStyle.YELLOW)
			UIDossie.para(self, UIStyle.font("display"), title.to_upper(), Vector2(w * 0.06, pr.position.y + 92 * k), w * 0.88, int(46 * k), UIStyle.TEXT, 50 * k, HORIZONTAL_ALIGNMENT_CENTER)
			return
		draw_rect(Rect2(Vector2(10, 12) * k, size), Color(0, 0, 0, 0.5))
		# Folder with its tab.
		draw_rect(Rect2(Vector2(0, 28 * k), Vector2(w, h - 28 * k)), UIDossie.MANILA)
		draw_colored_polygon(PackedVector2Array([Vector2(24 * k, 28 * k), Vector2(44 * k, 0), Vector2(220 * k, 0), Vector2(240 * k, 28 * k)]), UIDossie.MANILA)
		draw_string(UIStyle.font("type_bold"), Vector2(52 * k, 20 * k), "ARQUIVO · RIO 1974", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIDossie.INK_SOFT)
		draw_line(Vector2(0, 28 * k), Vector2(w, 28 * k), UIDossie.MANILA.darkened(0.2), 2.0)
		# Typed label.
		var lr := Rect2(Vector2(w * 0.1, h * 0.34), Vector2(w * 0.8, h * 0.34))
		draw_rect(lr, UIDossie.PAPER)
		draw_rect(lr, UIDossie.INK_SOFT, false, 1.0)
		for i in 3:
			draw_line(Vector2(lr.position.x + 10 * k, lr.position.y + lr.size.y * (0.35 + i * 0.22)), Vector2(lr.end.x - 10 * k, lr.position.y + lr.size.y * (0.35 + i * 0.22)), Color(0.55, 0.65, 0.8, 0.35), 1.0)
		var f := UIStyle.font("stamp")
		UIDossie.para(self, f, title.to_upper(), Vector2(lr.position.x + 18 * k, lr.position.y + 52 * k), lr.size.x - 36 * k, int(34 * k), UIDossie.INK, 40 * k, HORIZONTAL_ALIGNMENT_CENTER)
		UIDossie.stamp(self, Vector2(w * 0.74, h * 0.84), "CONFIDENCIAL", int(26 * k), -7.0)


# ---------------------------------------------------------------- cine mode looks

## An opening credit over the shot ([credit: ESTRELANDO | O gêmeo bonito | bars=2 pos=tl]): a small
## role over a big deadpan name, in a corner clear of faces and the car, gone before the next cut.
var _credit_box: Control


func _kill_credit() -> void:
	if _credit_box and is_instance_valid(_credit_box):
		_credit_box.queue_free()
	_credit_box = null


func _credit(st: Dictionary) -> void:
	if _credit_box and is_instance_valid(_credit_box):
		_credit_box.queue_free()
	var hold := maxf(float(st.kv.get("bars", 2.0)) * (_bar if _cine else 2.0) - 0.35, 1.2)
	var pos := str(st.kv.get("pos", "tl"))
	var hb := _cine_bar() if (_cine or _mode == "stage") else 0.0
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 5
	box.add_theme_constant_override("separation", 0)
	var right := pos.ends_with("r")
	var top := pos.begins_with("t")
	box.anchor_left = 0.55 if right else 0.045
	box.anchor_right = 0.955 if right else 0.45
	box.anchor_top = hb + 0.045 if top else 1.0 - hb - 0.20
	box.anchor_bottom = box.anchor_top + 0.155
	if st.kv.has("x"):
		# Split screen: a credit sits in a gap, x and y in % of the picture.
		var ph := 1.0 - 2.0 * hb
		box.anchor_left = float(st.kv.x) * 0.01
		box.anchor_right = box.anchor_left + 0.4
		box.anchor_top = hb + float(st.kv.get("y", 10.0)) * 0.01 * ph
		box.anchor_bottom = box.anchor_top + 0.155
	box.alignment = BoxContainer.ALIGNMENT_BEGIN if top else BoxContainer.ALIGNMENT_END
	add_child(box)
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var role := UIStyle.label(str(st.get("title", "")).to_upper(), 22, Color(0.97, 0.94, 0.86))
	role.add_theme_font_override("font", UIStyle.font("type"))
	role.add_theme_color_override("font_outline_color", Color.BLACK)
	role.add_theme_constant_override("outline_size", 7)
	role.horizontal_alignment = align
	box.add_child(role)
	var name := UIStyle.wrap(str(st.get("sub", "")), 40, UIStyle.YELLOW, 0)
	name.add_theme_font_override("font", UIStyle.font("display"))
	name.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.02))
	name.add_theme_constant_override("outline_size", 12)
	name.add_theme_color_override("font_shadow_color", Color(0.78, 0.16, 0.10, 1.0))
	name.add_theme_constant_override("shadow_offset_x", 4)
	name.add_theme_constant_override("shadow_offset_y", 3)
	name.horizontal_alignment = align
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(name)
	box.modulate.a = 0.0
	_credit_box = box
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.12)
	tw.tween_interval(hold)
	tw.tween_property(box, "modulate:a", 0.0, 0.2)
	tw.tween_callback(box.queue_free)


## The Cidade de Deus freeze: a two-frame flash and the shutter. Out of cine mode the music drops
## out under the card too (the stop-sound), and comes back when the card goes.
func _freeze_hit(stop_sound: bool) -> void:
	var f := ColorRect.new()
	f.color = Color(1.0, 0.97, 0.9, 0.8)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.z_index = 2
	add_child(f)
	var tw := create_tween()
	tw.tween_interval(0.066)
	tw.tween_property(f, "color:a", 0.0, 0.09)
	tw.tween_callback(f.queue_free)
	Sfx.ui("ui_click", -2.0)
	if stop_sound:
		Sfx.duck_music(2.5, -40.0)

## Bars for a 2.39:1 picture on this screen (at least a strip for the subtitles).
func _cine_bar() -> float:
	var sz := get_viewport_rect().size
	if sz.y <= 0.0:
		return 0.12
	return maxf(0.085, (1.0 - (sz.x / sz.y) / 2.39) * 0.5)


## The opening's first card: the place and year typed onto black, one key at a time.
func _cine_title(t: String) -> void:
	if t == "":
		_run.call_deferred()
		return
	var l := UIStyle.label("", 30, Color(0.95, 0.9, 0.8))
	l.add_theme_font_override("font", UIStyle.font("type"))
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	_overlay.add_child(l)
	var tw := create_tween()
	for i in t.length():
		tw.tween_callback(func():
			l.text = t.substr(0, i + 1).to_upper()
			if t[i] != " ":
				Sfx.ui("ui_click", -20.0))
		tw.tween_interval(0.055)
	_waiting = "wait"
	_wait_t = 0.06 * t.length() + 0.9


## Film grain, vignette and a slow gate weave over the picture (under the bars and subtitles).
func _cine_grain() -> void:
	if _grain:
		return
	_grain = ColorRect.new()
	_grain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grain.z_index = 2
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float grain = 0.05;
uniform float vignette = 0.42;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float t = floor(TIME * 24.0);
	float n = hash(uv * vec2(1920.0, 1080.0) + t * 17.0) - 0.5;
	vec2 c = uv - 0.5;
	c.x *= 1.6;
	float v = smoothstep(0.85, 0.25, length(c));
	float a_v = (1.0 - v) * vignette;
	float a_g = abs(n) * grain;
	vec3 g = n > 0.0 ? vec3(1.0, 0.97, 0.9) : vec3(0.0);
	COLOR = vec4(g * (a_g / max(a_g + a_v, 0.0001)), clamp(a_v + a_g, 0.0, 1.0));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_grain.material = mat
	add_child(_grain)
	move_child(_grain, _overlay.get_index())


## Main title: BRASIL BLAST slams in over the moving picture on the music's hit, with the
## Kodachrome stripes wiping under it, holds for its bars and goes.
func _logo(st: Dictionary) -> void:
	var hold := float(st.kv.get("bars", 2.0)) * _bar
	if _logo_box and is_instance_valid(_logo_box):
		_logo_box.queue_free()
	var box := Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 5
	add_child(box)
	var stripes: Array[ColorRect] = []
	var cols := [Color(0.93, 0.78, 0.18), UIStyle.ORANGE, Color(0.78, 0.16, 0.10)]
	for i in 3:
		var r := ColorRect.new()
		r.color = cols[i]
		r.anchor_left = 0.0
		r.anchor_right = 1.0
		r.anchor_top = 0.585 + 0.03 * i
		r.anchor_bottom = 0.585 + 0.03 * i + 0.022
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.scale = Vector2(0.0, 1.0)
		box.add_child(r)
		stripes.append(r)
	var t := UIStyle.label(str(st.get("title", "")).to_upper(), 120, UIStyle.YELLOW)
	t.add_theme_font_override("font", UIStyle.font("display"))
	t.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.02))
	t.add_theme_constant_override("outline_size", 22)
	t.add_theme_color_override("font_shadow_color", Color(0.78, 0.16, 0.10, 1.0))
	t.add_theme_constant_override("shadow_offset_x", 10)
	t.add_theme_constant_override("shadow_offset_y", 8)
	t.anchor_left = 0.0
	t.anchor_right = 1.0
	t.anchor_top = 0.36
	t.anchor_bottom = 0.58
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	var sub: Label = null
	if str(st.get("sub", "")) != "":
		sub = UIStyle.label(str(st.sub).to_upper(), 24, Color(0.97, 0.94, 0.86))
		sub.add_theme_font_override("font", UIStyle.font("type"))
		sub.add_theme_color_override("font_outline_color", Color.BLACK)
		sub.add_theme_constant_override("outline_size", 8)
		sub.anchor_left = 0.0
		sub.anchor_right = 1.0
		sub.anchor_top = 0.68
		sub.anchor_bottom = 0.74
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.modulate.a = 0.0
		box.add_child(sub)
	await get_tree().process_frame
	t.pivot_offset = t.size * Vector2(0.5, 0.8)
	t.scale = Vector2(1.7, 1.7)
	t.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	for i in stripes.size():
		tw.tween_property(stripes[i], "scale:x", 1.0, 0.22).set_delay(0.04 * i).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "modulate:a", 1.0, 0.08)
	if sub:
		tw.tween_property(sub, "modulate:a", 1.0, 0.4).set_delay(0.5)
	# It goes on the music's clock (see _process), not on a tween: a slow frame never holds it over.
	_logo_box = box
	_logo_until = minf(_now() + hold, _seg_end) - 0.3      # gone before the cut


## UI style "faixa": the news beat as a Faixa plate (paper name, headline, sub), no newsprint.
class NewsPlate extends Control:
	var fields := {}

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var k := h / 230.0
		draw_rect(Rect2(Vector2(8, 10) * k, size), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.07, 0.08, 0.92))
		for i in 3:
			draw_rect(Rect2(Vector2(0, i * 5 * k), Vector2(w, 5 * k)), UIStyle.STRIPE[i])
		var kick := "%s  ·  %s" % [str(fields.get("jornal", "A Notícia")).to_upper(), str(fields.get("data", "Rio de Janeiro, 1974")).to_upper()]
		draw_string(UIStyle.font("head"), Vector2(24 * k, 44 * k), kick, HORIZONTAL_ALIGNMENT_LEFT, w - 48 * k, int(15 * k), UIStyle.YELLOW)
		var y := UIDossie.para(self, UIStyle.font("display"), str(fields.get("manchete", "")).to_upper(), Vector2(24 * k, 96 * k), w - 48 * k, int(38 * k), UIStyle.TEXT, 42 * k, HORIZONTAL_ALIGNMENT_LEFT)
		if fields.has("sub"):
			UIDossie.para(self, UIStyle.font("body"), str(fields.sub), Vector2(24 * k, y + 8 * k), w - 48 * k, int(19 * k), UIStyle.DIM, 24 * k, HORIZONTAL_ALIGNMENT_LEFT)
