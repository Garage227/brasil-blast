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
var _vo_done := false
var _bg: ColorRect
var _stage: StoryStage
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
	_vo.bus = "SFX"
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
			if str(beat.get("title", "")) != "":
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
	_finish()


## Runs one step; returns true when it blocks (waits for time or input).
func _exec(st: Dictionary) -> bool:
	match st.op:
		"line":
			if _skipping:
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
				var lab := Story.play_music(st.cue)
				_music_tag.text = lab
				if st.op == "tape" and lab != "":
					_music_tag.text = "▶ fita  " + lab.trim_prefix("♪ ")
				_now_playing()
		"sfx":
			if not _skipping:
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
			if _stage:
				_stage.frozen = true
		"card":
			if _skipping:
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
	match _waiting:
		"line":
			if _cur and _cur.visible_characters >= 0 and _cur.visible_characters < _cur.text.length():
				_chars += delta * CPS
				_cur.visible_characters = int(_chars)
			elif _cur:
				_cur.visible_characters = -1
				if _vo_done and _vo.stream != null:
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
	_vo.stop()
	_overlay_clear()
	_skipping = true
	_run()


func _finish() -> void:
	if not is_inside_tree() or _waiting == "done":
		return
	_waiting = "done"
	_vo.stop()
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
	var h := LETTERBOX if on else 0.0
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
		_sub_text.text = text
		_sub_text.add_theme_color_override("font_color", Color(0.80, 0.77, 0.70) if who == "Narrador" else UIStyle.TEXT)
		_cur = _sub_text
		if _mode == "heads":
			_place_head(who, st.mood)
	_cur.visible_characters = 0
	_chars = 0.0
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
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -200
	card.offset_bottom = 200
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.rotation = deg_to_rad(-1.5)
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
	vb.add_child(t)
	if st.sub != "":
		# The dry line on a strip of typed paper, Dossiê style.
		var strip := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = UIDossie.PAPER
		sb.set_content_margin_all(10)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 6
		strip.add_theme_stylebox_override("panel", sb)
		strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		strip.rotation = deg_to_rad(-1.0)
		var s := UIStyle.wrap(st.sub, 18, UIDossie.INK, 560)
		s.add_theme_font_override("font", UIStyle.font("type"))
		strip.add_child(s)
		vb.add_child(strip)
	t.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(t, "scale", Vector2.ONE, 0.18)


## A newspaper front page: masthead, date, headline, sub, a photo box and a column of text.
## "foto: censura" prints the censor's hole; the recipe goes in texto.
func _news(f: Dictionary) -> void:
	_waiting = "news"
	Sfx.ui("tape_eject", -14.0)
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

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var k := h / 400.0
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
