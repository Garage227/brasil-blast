extends CanvasLayer
## Loading screen (2026-12-09, Daniel: "loading screens with splash screens: characters, cars and locations").
## go_run() puts the card up over the old screen, loads the run scene on a thread while the card draws,
## then changes scene; the card stays over the run while it builds and fades once the run draws.
##
## The card: a full-bleed splash render from the game (art/splash/, made by tools/splash_shots) picked
## to match the job's district, light, car and people (data/splash.json), a Faixa band with the job,
## and a Dossiê file card with the caller's photo and a period fact or a tip (data/loading_tips.json).
## Faixa / Dossiê / both follow UIStyle like every other screen.
## No class_name (the .bat run has no editor scan): callers load it by path.

const UIDossieC := preload("res://ui/theme/dossie.gd")
const _BG := preload("res://core/bg_build.gd")
const RUN := "res://mission/run.tscn"
const MIN_SHOW := 1.8          ## seconds the art stays up even when the load is quick
const FADE := 0.35
## Who is on the phone: the name the caller gives in phone_text -> portrait / cast id.
const CALLERS := [["Marcão", "marcao"], ["Major", "major_sousa"], ["Seu Dito", "seu_dito"], ["Zezé", "zeze"],
	["Mestre Surdo", "mestre_surdo"], ["Zé Agulha", "ze_agulha"], ["Ademar", "ademar"], ["Bigode", "bigode"],
	["Tião", "tiao"], ["Sônia", "sonia"], ["Lia", "lia"]]
const TOD_WORDS := {"noon": "de dia", "dusk": "fim de tarde", "night": "madrugada"}

## Seamless start: a caller sets want_held before a cine cutscene; the cutscene's prebuild (behind
## its own card) calls build_held(), which builds the run under the cutscene, hidden and on hold;
## go_run() then swaps it in on the cut, with no card and no load.
static var want_held := ""
static var held: Node = null
static var _last_file := ""
static var _last_fact := -1

var _root: Control
var _bar: Control
var _status: Label
var _progress := 0.0


static func build_held(tree: SceneTree) -> void:
	if want_held == "" or (held and is_instance_valid(held)):
		return
	var path := want_held
	want_held = ""
	RunController.hold = true
	var g: Node = (load(path) as PackedScene).instantiate()
	if g is CanvasItem:
		(g as CanvasItem).visible = false
	g.process_mode = Node.PROCESS_MODE_DISABLED
	tree.root.add_child(g)
	RunController.hold = false
	# The HUD layers GameRoot lifted out of the world: hidden until the swap.
	for cl in g.find_children("*", "CanvasLayer", false, false):
		cl.set_meta("held_vis", cl.visible)
		cl.visible = false
	var vp = g.get("viewport")
	if vp is Viewport:
		(vp as Viewport).audio_listener_enable_3d = false      # no engines under the cutscene
	held = g


## Swaps the held run in as the current scene and starts it. False when there is none.
static func take_held(tree: SceneTree) -> bool:
	if held == null or not is_instance_valid(held):
		held = null
		return false
	var g := held
	held = null
	var old := tree.current_scene
	g.process_mode = Node.PROCESS_MODE_INHERIT
	if g is CanvasItem:
		(g as CanvasItem).visible = true
	for cl in g.find_children("*", "CanvasLayer", false, false):
		cl.visible = bool(cl.get_meta("held_vis", true))
	var vp = g.get("viewport")
	if vp is Viewport:
		(vp as Viewport).audio_listener_enable_3d = true
	tree.current_scene = g
	if old and old != g:
		old.queue_free()
	var w = g.get("world")
	if w and w.has_method("release"):
		w.release()
	return true


static func go_run(tree: SceneTree, path := RUN) -> void:
	# The opening's background builds (core/bg_build.gd). Played through: a slow worker is waited
	# for on the last frame of the opening, then what the cards had no room for runs (normally
	# nothing) and the held run swaps in. Skipped: the loading card goes up first and waits for the
	# worker to stop there (the main thread must not build a district while it runs: shared caches).
	if not _BG.is_idle() and not District.abort_detached:
		await _BG.idle(tree)
	if _BG.is_idle():
		_BG.flush_jobs()
	if path == RUN and take_held(tree):
		return
	want_held = ""       # a skipped opening never built it: load the normal way
	var card: CanvasLayer = load("res://ui/loading_card.gd").new()
	card.layer = 120
	tree.root.add_child(card)
	card._build()
	if not _BG.is_idle():
		await _BG.idle(tree)
	var t0 := Time.get_ticks_msec()
	await tree.process_frame
	await tree.process_frame
	# Threaded load: the card keeps drawing (and the bar moves) while the scene's resources load.
	var packed: PackedScene = null
	if ResourceLoader.load_threaded_request(path) == OK:
		while true:
			var prog := []
			var st := ResourceLoader.load_threaded_get_status(path, prog)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				packed = ResourceLoader.load_threaded_get(path)
				break
			if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				break
			if is_instance_valid(card):
				card.set_progress(0.6 * (float(prog[0]) if prog.size() > 0 else 0.0))
			await tree.process_frame
	while Time.get_ticks_msec() - t0 < MIN_SHOW * 1000.0:
		if is_instance_valid(card):
			card.set_progress(maxf(card._progress, 0.6 * (Time.get_ticks_msec() - t0) / (MIN_SHOW * 1000.0)))
		await tree.process_frame
	if is_instance_valid(card):
		card.set_progress(0.7, "MONTANDO A CIDADE…")
	await tree.process_frame
	await tree.process_frame
	if packed:
		tree.change_scene_to_packed(packed)
	else:
		tree.change_scene_to_file(path)
	# The run builds in its _ready (the frame stalls here, the card stays up), then draws.
	for i in 4:
		await tree.process_frame
	if not is_instance_valid(card):
		return
	card.set_progress(1.0, "PRONTO")
	var tw := card.create_tween()
	tw.tween_property(card._root, "modulate:a", 0.0, FADE)
	await tw.finished
	if is_instance_valid(card):
		card.queue_free()


func set_progress(k: float, status := "") -> void:
	_progress = clampf(k, 0.0, 1.0)
	if _bar:
		_bar.queue_redraw()
	if status != "" and _status:
		_status.text = status


# ---------------------------------------------------------------------------------------------- build

func _build() -> void:
	var info := _job_info()
	var paper := UIStyle.story_dossie()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.045, 0.04)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var sp := _pick_splash(info)
	if not sp.is_empty():
		var tex := _splash_tex(str(sp.file))
		if tex:
			var art := TextureRect.new()
			art.texture = tex
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_root.add_child(art)
	# Vignette: darker floor under the band and a soft left edge under the file card.
	var shade := Control.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(func():
		var s := shade.size
		var n := 24
		for i in n:
			var k := float(i) / n
			shade.draw_rect(Rect2(0, s.y * (0.55 + 0.45 * k), s.x, s.y * 0.45 / n + 1.0), Color(0, 0, 0, 0.42 * k * k))
			shade.draw_rect(Rect2(s.x * 0.30 * k, 0, s.x * 0.30 / n + 1.0, s.y), Color(0, 0, 0, 0.30 * (1.0 - k) * (1.0 - k))))
	_root.add_child(shade)
	if not sp.is_empty() and str(sp.get("caption", "")) != "":
		_root.add_child(_caption(str(sp.caption), paper))
	if info.chapter != "":
		_root.add_child(_chapter(info.chapter))
	_root.add_child(_band(info, paper))
	_root.add_child(_file_card(info, paper))


## What the card says about the job (or the joyride, or nothing for an unknown id).
func _job_info() -> Dictionary:
	var info := {"title": "", "type": "", "district": "", "tod": "", "chapter": "", "pay": 0, "caller": "", "cast": [], "people": []}
	var jr: Dictionary = Game.joyride if Game.get("joyride") is Dictionary else {}
	if not jr.is_empty():
		info.district = str(jr.get("district", ""))
		info.tod = str(jr.get("tod", ""))
		info.title = "Passeio livre"
		info.type = "Passeio"
		return info
	var id: String = Game.current_job
	if id == "" or not ResourceLoader.exists("res://data/missions/%s.tres" % id):
		return info
	var def: Resource = load("res://mission/mission_def.gd").load_id(id)
	if def == null:
		return info
	info.title = def.title
	info.type = str(load("res://mission/mission_def.gd").TYPE_NAMES.get(def.type, ""))
	info.district = def.district if def.district != "" else "aterro"
	info.tod = def.time_of_day if def.time_of_day != "" else str(load("res://mission/run_controller.gd").TIME_OF_DAY.get(id, "noon"))
	info.chapter = def.chapter
	info.pay = def.pay
	# The caller is the first name in the phone line ("Sônia Faísca. O Major..." is Sônia).
	var head: String = def.phone_text.substr(0, 48)
	var first := 999
	for c in CALLERS:
		var at := head.find(c[0])
		if at >= 0 and at < first:
			first = at
			info.caller = c[1]
	if id.begins_with("prologo"):
		info.caller = "chico" if id == "prologo_chico" else "seu_dito"
	var people := [info.caller] if info.caller != "" else []
	var rv: String = def.rival_name
	for c in CALLERS:
		if rv != "" and rv.contains(c[0]) and not c[1] in people:
			people.append(c[1])
	for cr in def.crew:
		var cid := str(cr.get("id", cr.get("who", ""))).to_lower()
		if cid != "" and not cid in people:
			people.append(cid)
	info.people = people
	return info


## The imported texture; a run from the .bat before the editor has imported new art reads the JPG itself.
func _splash_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img else null


## Score every splash against the job: place first, then light, the player's car, the people.
func _pick_splash(info: Dictionary) -> Dictionary:
	if not FileAccess.file_exists("res://data/splash.json"):
		return {}
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://data/splash.json"))
	var raw_ok := not OS.has_feature("template")
	if not rows is Array or rows.is_empty():
		return {}
	var best := -1.0
	var scored := []
	for r: Dictionary in rows:
		if not ResourceLoader.exists(str(r.file)) and not (raw_ok and FileAccess.file_exists(str(r.file))):
			continue
		var s := randf() * 0.5
		if info.district != "" and r.district == info.district:
			s += 4.0
		if info.tod != "" and r.time == info.tod:
			s += 3.0
		if r.car == Game.current_car:
			s += 1.5
		for p in r.cast:
			if p in info.people:
				s += 2.5 if p == info.caller else 1.5
		if r.file == _last_file:
			s -= 3.0
		scored.append([s, r])
		best = maxf(best, s)
	if scored.is_empty():
		return {}
	# Variety: anything within a point of the best can come up.
	var pool := scored.filter(func(e): return e[0] >= best - 0.75)
	var pick: Dictionary = pool[randi() % pool.size()][1]
	_last_file = str(pick.file)
	return pick


## A fact about where the job is (or Rio in general), or now and then a play tip.
func _line(info: Dictionary) -> Array:
	if not FileAccess.file_exists("res://data/loading_tips.json"):
		return ["", ""]
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/loading_tips.json"))
	if not d is Dictionary:
		return ["", ""]
	var facts: Array = d.get("fatos", [])
	var tips: Array = d.get("dicas", [])
	if randf() < 0.35 and not tips.is_empty():
		return ["DICA", str(tips[randi() % tips.size()])]
	# Mostly a fact about the place the job is in; Rio-wide ones fill in.
	var near := []
	var here := []
	for i in facts.size():
		if i == _last_fact:
			continue
		if facts[i].district == info.district and info.district != "":
			here.append(i)
		elif facts[i].district == "":
			near.append(i)
	if not here.is_empty() and (near.is_empty() or randf() < 0.7):
		near = here
	if near.is_empty():
		return ["DICA", str(tips[randi() % tips.size()])] if not tips.is_empty() else ["", ""]
	var k: int = near[randi() % near.size()]
	_last_fact = k
	return ["VOCÊ SABIA?", str(facts[k].text)]


# ---------------------------------------------------------------------------------------------- pieces

## Bottom band: stripes, job title, type · place · light, pay, and the load bar.
func _band(info: Dictionary, paper: bool) -> Control:
	var band := PanelContainer.new()
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.offset_top = -150.0
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UIStyle.P_PAPER, 0.96) if UIStyle.is_dossie() else Color(UIStyle.PANEL, 0.93)
	sb.content_margin_left = 56
	sb.content_margin_right = 56
	sb.content_margin_top = 18
	sb.content_margin_bottom = 22
	band.add_theme_stylebox_override("panel", sb)
	var ink := UIStyle.P_INK if UIStyle.is_dossie() else UIStyle.TEXT
	var dim := UIStyle.P_SOFT if UIStyle.is_dossie() else UIStyle.DIM
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	band.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	var kicker := []
	if info.type != "":
		kicker.append(str(info.type).to_upper())
	if info.district != "":
		kicker.append(str(load("res://world/district.gd").DISPLAY_NAMES.get(info.district, info.district)).to_upper())
	if TOD_WORDS.has(info.tod):
		kicker.append(str(TOD_WORDS[info.tod]).to_upper())
	var k := UIStyle.label("  ·  ".join(kicker), 17, UIStyle.P_STAMP if UIStyle.is_dossie() else UIStyle.YELLOW)
	k.add_theme_font_override("font", UIStyle.font("head"))
	left.add_child(k)
	var t := Label.new()
	t.text = info.title if info.title != "" else "Brasil Blast"
	t.add_theme_font_override("font", UIStyle.font("display"))
	t.add_theme_font_size_override("font_size", UIStyle.px(40))
	t.add_theme_color_override("font_color", ink)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	left.add_child(t)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = 360
	right.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(right)
	if int(info.pay) > 0:
		var p := UIStyle.label("PAGA  Cr$ %s" % _money(int(info.pay)), 18, ink)
		p.add_theme_font_override("font", UIStyle.font("head"))
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(p)
	_status = UIStyle.label("CARREGANDO…", 15, dim)
	_status.add_theme_font_override("font", UIStyle.font("head"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_status)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(360, 12)
	_bar.draw.connect(_draw_bar)
	right.add_child(_bar)
	# The triple stripe along the band's top edge (Faixa) or a typed double rule (Dossiê).
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := UIStyle.stripes(10, 12, 0.0)
	st.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	st.offset_top = -12.0
	st.offset_bottom = 0.0
	holder.add_child(st)
	var wrap := Control.new()
	wrap.anchor_left = 0.0
	wrap.anchor_right = 1.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.offset_top = -150.0
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(holder)
	return wrap


## Segmented bar in the stripe colours (Faixa) or typed blocks (Dossiê).
func _draw_bar() -> void:
	var s := _bar.size
	var n := 24
	var gap := 3.0
	var w := (s.x - gap * (n - 1)) / n
	var lit := int(round(_progress * n))
	for i in n:
		var on := i < lit
		var c: Color
		if UIStyle.is_dossie():
			c = UIStyle.P_INK if on else Color(UIStyle.P_INK, 0.15)
		else:
			c = UIStyle.STRIPE[mini(2, i * 3 / n)] if on else Color(UIStyle.LINE, 0.8)
		_bar.draw_rect(Rect2(i * (w + gap), 0, w, s.y), c)


## The caller's file: a clipped photo, the name typed, and the line under it (fact or tip).
func _file_card(info: Dictionary, paper: bool) -> Control:
	var line := _line(info)
	var who: String = info.caller
	var portrait: Texture2D = null
	if who != "" and ResourceLoader.exists("res://art/portraits/%s.png" % who):
		portrait = load("res://art/portraits/%s.png" % who)
	var card := Control.new()
	card.anchor_left = 0.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = 56.0
	card.offset_right = 56.0 + 430.0
	card.offset_bottom = -190.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body_f := UIStyle.font("type") if paper else UIStyle.font("body")
	var head_f := UIStyle.font("type_bold") if paper else UIStyle.font("head")
	var fs := UIStyle.px(17)
	var lh := fs * 1.25
	# Measure the line so the card grows to fit it.
	var text_w := 430.0 - 44.0
	var lines := _count_lines(body_f, line[1], text_w, fs)
	var photo_h := 200.0 if portrait else 0.0
	var h := 28.0 + photo_h + (54.0 if portrait else 0.0) + (34.0 + lines * lh if line[1] != "" else 0.0) + 22.0
	card.offset_top = card.offset_bottom - h
	if line[1] == "" and portrait == null:
		card.visible = false
	var fill := UIDossieC.MANILA if paper else Color(UIStyle.PANEL, 0.94)
	var ink := UIDossieC.INK if paper else UIStyle.TEXT
	var soft := UIDossieC.INK_SOFT if paper else UIStyle.DIM
	var name_txt := str(load("res://art/people/people_cast.gd").IDS.get(who, "")).to_upper() if who != "" else ""
	card.draw.connect(func():
		var s := card.size
		# Paper with a folder tab and a drop shadow; a dark plate with a stripe edge in Faixa.
		card.draw_rect(Rect2(Vector2(6, 8), s), Color(0, 0, 0, 0.35))
		if paper:
			card.draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(150, 0), Vector2(164, -18), Vector2(32, -18)]), fill.darkened(0.06))
		card.draw_rect(Rect2(Vector2.ZERO, s), fill)
		if not paper:
			for i in 3:
				card.draw_rect(Rect2(0, i * 4.0, s.x, 4.0), UIStyle.STRIPE[i])
		var y := 28.0
		if portrait:
			# Photo, a white border, clipped on at a slight angle.
			var pr := Rect2(22, y, 170, photo_h)
			card.draw_set_transform(pr.get_center(), deg_to_rad(-2.5))
			var local := Rect2(-pr.size * 0.5, pr.size)
			card.draw_rect(local.grow(7), Color(0.96, 0.94, 0.88))
			card.draw_texture_rect(portrait, local, false)
			card.draw_set_transform(Vector2.ZERO)
			# Paper clip.
			var cx := pr.position.x + 40.0
			card.draw_rect(Rect2(cx, y - 14, 12, 46), Color(0.55, 0.56, 0.58), false, 3.0)
			card.draw_rect(Rect2(cx + 3, y - 8, 6, 32), Color(0.55, 0.56, 0.58), false, 2.0)
			# The typed label beside the photo.
			var tx := 214.0
			card.draw_string(head_f, Vector2(tx, y + 24), "LIGAÇÃO DE", HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(13), soft)
			UIDossieC.para(card, head_f, name_txt, Vector2(tx, y + 52), s.x - tx - 18, UIStyle.px(20), ink, UIStyle.px(20) * 1.1)
			if paper:
				UIDossieC.stamp(card, Vector2(tx + 90, y + photo_h - 34), "CONFIDENCIAL", UIStyle.px(15), -7.0)
			y += photo_h + 54.0
		if line[1] != "":
			card.draw_string(head_f, Vector2(22, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(14), UIDossieC.STAMP if paper else UIStyle.YELLOW)
			card.draw_rect(Rect2(22, y + 8, s.x - 44, 2), Color(ink, 0.5))
			UIDossieC.para(card, body_f, line[1], Vector2(22, y + 34), s.x - 44, fs, ink, lh))
	return card


func _count_lines(f: Font, text: String, width: float, fs: int) -> int:
	var n := 0
	var line := ""
	for word in text.split(" ", false):
		var test := word if line == "" else line + " " + word
		if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
			n += 1
			line = word
		else:
			line = test
	return n + (1 if line != "" else 0)


## Photo caption, top right: where the picture is.
func _caption(text: String, paper: bool) -> Control:
	var l := UIStyle.label(text.to_upper(), 15, UIStyle.TEXT)
	l.add_theme_font_override("font", UIStyle.font("type_bold") if paper else UIStyle.font("head"))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -56.0
	l.offset_top = 40.0
	l.offset_left = -900.0
	l.offset_bottom = 70.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


## Chapter heading, top left, on a chapter's jobs.
func _chapter(text: String) -> Control:
	var t := UIStyle.title(text.to_upper(), 26, UIStyle.TEXT)
	t.position = Vector2(56, 40)
	return t


func _money(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
