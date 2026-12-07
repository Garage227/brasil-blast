class_name StoryScene
extends Control
## A story beat between jobs, the way a 70s radio drama would play it: a dark screen,
## an optional chapter title, and lines that type out one by one, each with its speaker.
## Space, Enter, click or pad A shows the whole line / goes on; Esc or Start skips the scene.
## StoryScene.play(parent, title, lines, on_done) adds it on top of anything.

signal finished

var title := ""
var lines: Array = []          ## [{who, text}]
var _i := 0
var _chars := 0.0
var _box: VBoxContainer
var _cur: Label
var _hint: Control
const CPS := 55.0              ## characters per second

const WHO_COL := {"": Color(0.93, 0.89, 0.80), "Narrador": Color(0.75, 0.72, 0.66)}


static func play(parent: Node, t: String, l: Array, on_done: Callable) -> StoryScene:
	var s := StoryScene.new()
	s.title = t
	s.lines = l
	s.finished.connect(on_done)
	parent.add_child(s)
	return s


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIStyle.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.045, 0.04, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Thin amber rules top and bottom, like a 70s title card.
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
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(760, 0)
	_box.add_theme_constant_override("separation", 14)
	center.add_child(_box)
	if title != "":
		var tl := UIStyle.label(title.to_upper(), 30, UIStyle.YELLOW)
		tl.add_theme_font_override("font", UIStyle.font("display"))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(tl)
		_box.add_child(HSeparator.new())
	_hint = UIStyle.prompts([["ui_accept", "Continuar"], ["skip", "Pular"]], 13)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -24
	_hint.modulate.a = 0.75
	add_child(_hint)
	Sfx.ui("radio_squelch", -12.0)
	if lines.is_empty():
		_finish.call_deferred()
		return
	_next_line()


func _next_line() -> void:
	var l: Dictionary = lines[_i]
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_box.add_child(row)
	var who: String = l.get("who", "")
	if who != "" and who != "Narrador":
		row.add_child(UIStyle.label(who, 15, UIStyle.AMBER))
	_cur = UIStyle.wrap(l.get("text", ""), 19 if who != "Narrador" else 18, WHO_COL.get(who, UIStyle.TEXT), 760)
	if who == "Narrador":
		_cur.add_theme_color_override("font_color", WHO_COL.Narrador)
	_cur.visible_characters = 0
	row.add_child(_cur)
	_chars = 0.0
	# Keep the last four lines on screen.
	var rows := _box.get_children().filter(func(c): return c is VBoxContainer)
	while rows.size() > 4:
		rows[0].queue_free()
		rows.pop_front()


func _process(delta: float) -> void:
	if _cur == null:
		return
	if _cur.visible_characters >= 0 and _cur.visible_characters < _cur.text.length():
		_chars += delta * CPS
		_cur.visible_characters = int(_chars)
	else:
		_cur.visible_characters = -1


func _advance() -> void:
	if _cur and _cur.visible_characters != -1 and _cur.visible_characters < _cur.text.length():
		_cur.visible_characters = -1
		return
	_i += 1
	if _i >= lines.size():
		_finish()
	else:
		Sfx.ui("ui_click", -14.0)
		_next_line()


func _finish() -> void:
	if not is_inside_tree():
		return
	finished.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_finish()
	elif event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_advance()
