extends Control
## Roteiro preview: browse every beat, check its conditions against a scratch career, play it,
## edit the .story file in any editor and press F5 to reload without restarting the game.
## Opens from the hub's Opções in the playtest career, or:
##   godot res://tools/story_preview.tscn [-- --beat=id]
##   xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/story_preview.tscn -- --shots=DIR --beats=a,b
## (shots mode plays the beats, screenshots every step and quits; used for cloud checks.)
## Uses its own save (user://save_story_preview.json), so careers are never touched.

var _list: ItemList
var _filter: LineEdit
var _detail: RichTextLabel
var _flags_box: VBoxContainer
var _status: Label
var _ids: Array = []
var _sel := ""
var _shots_dir := ""
var _shot_n := 0
var _back_scene := "res://ui/hub.tscn"
var _checker: Node


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.save_path = "user://save_story_preview.json"
	Game.quick_mode = false
	Game.playtest = false
	Game.reset_new_game()
	Game.tier = 1
	Story.repeat_seen = true
	_checker = load("res://tools/story_check.gd").new()
	add_child(_checker)
	_build()
	_refresh()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shots="):
			_shots_dir = a.substr(8)
	for a in args:
		if a.begins_with("--beat="):
			_play(a.substr(7))
		if a.begins_with("--beats=") and _shots_dir != "":
			_shoot_all.call_deferred(a.substr(8).split(",", false))


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 16)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	m.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	head.add_child(UIStyle.label("ROTEIRO", 28, UIStyle.ORANGE))
	_status = UIStyle.label("", 15, UIStyle.AMBER)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_status)
	head.add_child(UIStyle.button("Recarregar (F5)", _refresh, true, 160))
	head.add_child(UIStyle.button("Validar", _validate, true, 100))
	head.add_child(UIStyle.button("Voltar (Esc)", _back, true, 130))
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 430
	row.add_child(left)
	_filter = LineEdit.new()
	_filter.placeholder_text = "filtrar: id, gatilho, falante, texto..."
	_filter.text_changed.connect(func(_t): _fill_list())
	left.add_child(_filter)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i): _select(_ids[i]))
	_list.item_activated.connect(func(i): _play(_ids[i]))
	left.add_child(_list)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	mid.add_child(btns)
	btns.add_child(UIStyle.button("▶ Tocar beat (Enter)", func(): _play(_sel), true, 200))
	btns.add_child(UIStyle.button("▶ Tocar o gatilho inteiro", _play_trigger, true, 230))
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", 15)
	_detail.selection_enabled = true
	mid.add_child(_detail)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 280
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	right.add_child(UIStyle.label("Carreira de teste", 17, UIStyle.AMBER))
	var tiers := HBoxContainer.new()
	right.add_child(tiers)
	tiers.add_child(UIStyle.label("Faixa ", 15))
	for t in range(1, 5):
		tiers.add_child(UIStyle.button(str(t), func(): Game.tier = t; _refresh_state(), true, 40))
	right.add_child(UIStyle.button("Marcar trampos até o selecionado", _done_until, true))
	right.add_child(UIStyle.button("Zerar estado do roteiro", func(): Game.story = {"flags": {}, "seen": {}, "choices": {}}; Game.completed_jobs = []; _refresh_state(), true))
	var rep := CheckBox.new()
	rep.text = "Repetir beats já vistos"
	rep.button_pressed = Story.repeat_seen
	rep.toggled.connect(func(on): Story.repeat_seen = on; _refresh_state())
	right.add_child(rep)
	right.add_child(UIStyle.label("Flags (clique liga/desliga)", 15, UIStyle.AMBER))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sc)
	_flags_box = VBoxContainer.new()
	_flags_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_flags_box)


func _refresh() -> void:
	Story.reload()
	_fill_list()
	_refresh_state()
	_status.text = "%d beats · %d arquivos · %s" % [Story.beats.size(), Story.files.size(),
		("%d erro(s), aperte Validar" % Story.errors.size()) if not Story.errors.is_empty() else "sem erros de sintaxe"]


func _fill_list() -> void:
	_list.clear()
	_ids.clear()
	var q := _filter.text.to_lower() if _filter else ""
	var all := Story.beats.keys()
	all.sort_custom(func(a, b): return Story.beats[a].file + "%06d" % Story.beats[a].line < Story.beats[b].file + "%06d" % Story.beats[b].line)
	for id in all:
		var b: Dictionary = Story.beats[id]
		if q != "" and not (id + " " + b.on + " " + b.kind + " " + JSON.stringify(b.steps)).to_lower().contains(q):
			continue
		var ok := Story.cond_ok(b["if"])
		var tag := "  ✗ substituído" if b.has("replaced_by") else ("" if ok else "  · condição falha")
		_list.add_item("%s  [%s]  %s%s" % [id, b.kind, b.on, tag])
		_list.set_item_custom_fg_color(_list.item_count - 1, UIStyle.DIM if b.has("replaced_by") or not ok else (UIStyle.AMBER if b.file.begins_with("arco") else UIStyle.TEXT))
		_ids.append(id)
	if _sel != "" and _sel in _ids:
		_list.select(_ids.find(_sel))


func _refresh_state() -> void:
	for c in _flags_box.get_children():
		c.queue_free()
	var names := {}
	for id in Story.beats:
		for st in Story.beats[id].steps:
			if st.op in ["set", "clear"]:
				for f in st.flags:
					names[f] = true
			if st.op == "choice":
				for o in st.options:
					names[id + "." + o.key] = true
		for t in Story.beats[id]["if"]:
			var tt := str(t).trim_prefix("!")
			if not ":" in tt and not "=" in tt and not ">" in tt and not "<" in tt:
				names[tt] = true
	var keys := names.keys()
	keys.sort()
	for f in keys:
		var cb := CheckBox.new()
		cb.text = f
		cb.button_pressed = Story.flag(f)
		cb.toggled.connect(func(on): Story.set_flag(f, on); _fill_list(); _select(_sel))
		_flags_box.add_child(cb)
	_fill_list()
	if _sel != "":
		_select(_sel)


func _select(id: String) -> void:
	_sel = id
	var b: Dictionary = Story.beats.get(id, {})
	if b.is_empty():
		_detail.text = ""
		return
	var t := "[color=#ffb32e][b]%s[/b][/color]   %s   [color=#999080]%s:%d[/color]\n" % [id, b.kind, b.file, b.line]
	t += "gatilho [b]%s[/b]   prioridade %d   %s\n" % [b.on, b.priority, "uma vez" if b.once else "sempre"]
	if b.has("replaced_by"):
		t += "[color=#f05030]substituído por %s[/color]\n" % b.replaced_by
	for c in b["if"]:
		t += "  se %s  %s\n" % [c, "[color=#70d050]✓[/color]" if Story.cond_ok([c]) else "[color=#f05030]✗[/color]"]
	t += "\n"
	for st in b.steps:
		match st.op:
			"line":
				var vo := Story.vo_path(st)
				t += "[color=#%s]%s[/color]%s: %s  [color=#706858]%s%s[/color]\n" % [Story.speaker_colour(st.who).to_html(false), Story.display_name(st.who),
					(" (%s)" % st.mood) if st.mood != "" else "", st.text, st.id, " ♪VO" if vo != "" else ""]
			"choice":
				for o in st.options:
					t += "  [color=#ffb32e]?[/color] %s -> %s\n" % [o.text, o.label if o.label != "" else "(segue)"]
			_:
				t += "[color=#80a0c0][%s%s][/color]\n" % [st.op, (": " + " ".join(st.args) + " " + " ".join(st.kv.keys().map(func(k): return "%s=%s" % [k, st.kv[k]]))) if not st.args.is_empty() or not st.kv.is_empty() else ""]
	_detail.text = t


func _play(id: String) -> void:
	var b: Dictionary = Story.beats.get(id, {})
	if b.is_empty():
		return
	match b.kind:
		"radio":
			_radio_preview(b)
		"dj":
			Story.on_air.clear()
			Story.queue_dj(id)
			CarRadio.resume()
			CarRadio.story_break(Story.take_on_air())
			if not CarRadio.story_line.is_connected(_on_dj):
				CarRadio.story_line.connect(_on_dj)
			_status.text = "No ar: %s (ouça no rádio; as falas aparecem aqui)" % id
		_:
			Story.play_beat(id, self, func(): _refresh_state(); _status.text = "Fim de %s" % id)


func _on_dj(who: String, text: String) -> void:
	_status.text = "%s: %s" % [who, text]


func _radio_preview(b: Dictionary) -> void:
	var p := Story.radio_lines(b.on.split(":")[1], "start" if b.on.begins_with("job_start") else b.on.split(":")[-1])
	if p.is_empty():
		_status.text = "Esse rádio não toca agora (condição falhou)."
		return
	var t := 0.0
	for l in p:
		t += float(l.wait)
		get_tree().create_timer(maxf(t, 0.01)).timeout.connect(func(): _status.text = "📻 %s: %s" % [l.who, l.text]; Sfx.ui("radio_squelch", -8.0))
		t += clampf(str(l.text).length() * 0.045, 2.0, 4.5)


func _play_trigger() -> void:
	var b: Dictionary = Story.beats.get(_sel, {})
	if b.is_empty():
		return
	Story.play(b.on, self, func(): _refresh_state())


func _done_until() -> void:
	# Mark every story job before the selected beat's job as done (handy for "if: done:x").
	var b: Dictionary = Story.beats.get(_sel, {})
	var p: PackedStringArray = str(b.get("on", "")).split(":")
	if p.size() < 2:
		return
	Game.completed_jobs = []
	for id in MissionDef.IDS:
		if id == p[1]:
			break
		Game.completed_jobs.append(id)
	Game.tier = MissionDef.load_id(p[1]).tier if MissionDef.IDS.has(p[1]) else Game.tier
	_refresh_state()


func _validate() -> void:
	var r: Dictionary = _checker.check()
	var t := "[b]Validação[/b]: %d erro(s), %d aviso(s)\n\n" % [r.errors.size(), r.warnings.size()]
	for e in r.errors:
		t += "[color=#f05030]ERRO[/color] %s\n" % e
	for w in r.warnings:
		t += "[color=#ffb32e]aviso[/color] %s\n" % w
	for i in r.info:
		t += "[color=#999080]%s[/color]\n" % i
	_detail.text = t
	_fill_list()


func _back() -> void:
	Story.repeat_seen = false
	Game.use_playtest()
	get_tree().change_scene_to_file(_back_scene)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5:
			_refresh()
		elif event.keycode == KEY_ESCAPE and not _has_player():
			_back()


func _has_player() -> bool:
	for c in get_children():
		if c is CanvasLayer:
			return true
	return false


# ---------------------------------------------------------------- shots mode (cloud checks)

func _shoot_all(ids: Array) -> void:
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	for id in ids:
		Game.reset_new_game()
		Game.tier = 4
		var b: Dictionary = Story.beats.get(id, {})
		if b.is_empty():
			print("no beat ", id)
			continue
		var done := [false]
		var p := Story.play_beat(id, self, func(): done[0] = true)
		if p == null:
			continue
		var step := 0
		while not done[0] and step < 40:
			await get_tree().create_timer(2.2 if step == 0 else 1.3).timeout
			if done[0]:
				break
			if is_instance_valid(p) and p._cur:
				p._cur.visible_characters = -1
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(_shots_dir.path_join("%s_%02d.png" % [id, step]))
			step += 1
			if p._waiting == "choice":
				p._chose(p.beat.steps[p._pc - 1].options[0])
			elif p._waiting in ["line", "card", "news", "title"]:
				if p._cur:
					p._cur.visible_characters = -1
				p._advance()
		print("shot %s: %d frames" % [id, step])
	get_tree().quit()
