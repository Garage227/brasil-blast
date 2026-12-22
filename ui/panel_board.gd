extends Control
## The split-screen board for cine cutscenes (Daniel 2026-12-21: the opening cut like The Invite,
## "the squares rectangles come on"). Panels open, move, hold and close on the beat over black; each
## one is a StoryStage shot with its own lens. Plan: "Brasil Blast: split-screen opening plan".
##
##   [panels: bars=4 mus=fita]                      a segment of the edit; the panels below belong to it
##   [panel: placa t=2 r=25,0,33,50 open=v district=oficina ... cam=insert on=plate]
##   [move: placa t=6 r=0,0,100,100 d=1]            a new rectangle, d beats long
##   [hold: placa t=8]                              the picture stops, the rest plays on
##   [name: Chico Ventania. | in=placa t=8 d=4]     a name on a panel (style=card or tag)
##   [close: placa t=12]   [close: all t=12]
##
## t = beats from the start of the segment; r = left,top,width,height in % of the picture; open = h
## (wipes sideways), v (down) or none (a cut). with=<panel> films that panel's cast and cars through
## another lens: one moment, several cameras. main=1 marks the panel drawn at full rate.
##
## Cost: every place is built once (a hidden host stage) and the panels are guests in its world. One
## panel draws every frame; the others take turns at 24 a second, at most two a frame, each at its own
## size, so a full split costs about what a full frame does. The dynamic resolution (render/
## res_governor.gd) reads them all. Loaded by path (no class_name).

const _BG := preload("res://core/bg_build.gd")
const _GPU := preload("res://art/people/people_gpu.gd")
const _GOV := preload("res://render/res_governor.gd")
const GUTTER := 10.0          ## black between panels, in 720ths of the picture's height
const OPEN_T := 0.22          ## s a panel takes to wipe open
const FILM := 1.0 / 24.0      ## s between frames of a panel that is not the main one
const PER_FRAME := 2          ## other panels drawn in one frame, at most
const PREP := 2.4             ## s ahead of its beat that a shot is staged

var player: Node              ## CutscenePlayer: the music's clock (_now)
var beat_s := 0.5
var picture := Rect2()        ## the picture between the bars, in this control's units
var panels := {}              ## id -> panel dictionary
var order: Array = []         ## panel ids as they open
var hosts := {}               ## "district|tod|weather" -> StoryStage
var _events: Array = []       ## {seg, t, op, st, done}
var _seg := -1
var _seg_at := PackedFloat32Array()      ## nominal start of each segment (s)
var _seg_real := {}           ## segment -> when it really started
var _main := ""
var _gov: Node = null
var _pend_hosts: Array = []
var _hub_paused := false
var _k := 1.0                 ## screen pixels per control unit


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


static func wanted(steps: Array) -> bool:
	return steps.any(func(s): return s.op == "panels")


## Read the whole edit once: what opens when, so every shot can be staged ahead of its beat.
func compile(steps: Array, bar: float) -> void:
	beat_s = bar / 4.0
	var at := 0.0
	var seg := -1
	for st in steps:
		match st.op:
			"panels":
				seg += 1
				st["seg"] = seg
				_seg_at.append(at)
				at += float(st.kv.get("bars", 2.0)) * bar
			"panel", "move", "close", "hold", "name":
				if seg < 0:
					push_warning("[%s] antes do primeiro [panels]" % st.op)
					continue
				var t := float(st.kv.get("t", 0.0)) * beat_s
				_events.append({"seg": seg, "t": t, "abs": _seg_at[seg] + t, "op": st.op, "st": st, "done": false})
				if st.op == "panel":
					var id: String = st.args[0]
					panels[id] = {"id": id, "kv": st.kv.duplicate(), "abs": _seg_at[seg] + t, "stage": null, "state": "wait",
						"with": str(st.kv.get("with", "")), "last": -1.0, "held": false}
			"sfx":
				if seg >= 0 and st.kv.has("t"):
					var t := float(st.kv.t) * beat_s
					_events.append({"seg": seg, "t": t, "abs": _seg_at[seg] + t, "op": "sfx", "st": st, "done": false})
	# How long each panel is on screen, for the shots that pace themselves by it.
	for id in panels:
		var p: Dictionary = panels[id]
		var end: float = at
		for e in _events:
			if e.op == "close" and (e.st.args[0] == id or e.st.args[0] == "all") and e.abs > p.abs:
				end = minf(end, e.abs)
		p["end"] = end
		p.kv["dur"] = str(maxf(end - p.abs, 1.0))
		p.kv["bpm"] = str(60.0 / beat_s)
		if p.with != "":
			var o: Dictionary = panels.get(p.with, {})
			if o.is_empty():
				push_warning("panel %s: with=%s não existe" % [id, p.with])
				p.with = ""
			else:
				for k in ["district", "tod", "weather", "at"]:
					if o.kv.has(k) and not p.kv.has(k):
						p.kv[k] = o.kv[k]
	order = panels.keys()


func _key(kv: Dictionary) -> String:
	return "%s|%s|%s" % [kv.get("district", "aterro"), kv.get("tod", "night"), kv.get("weather", "clear")]


## Build the first `now` places of the prebuild list here (on black, before the music); the rest are
## on the worker and join as they are ready. A cabin car named on any of them is built now too, in the
## first place, and moves house later: it is the one thing too slow to build under a moving picture.
func build_hosts(items: PackedStringArray, now: int) -> void:
	var cabins: Array = []
	for i in items.size():
		var parts := items[i].split(":")
		var kv := {"district": parts[0], "tod": parts[1] if parts.size() > 1 else "night", "weather": parts[2] if parts.size() > 2 else "clear"}
		if parts.size() > 3 and Game.CARS.has(parts[3]):
			cabins.append([_key(kv), parts[3]])
		if i < now:
			_host(kv)
		else:
			_pend_hosts.append(kv)
	if hosts.is_empty():
		return
	var first: StoryStage = hosts.values()[0]
	if first.district:
		for c in cabins:
			if hosts.has(c[0]):
				hosts[c[0]]._cockpit_car(Game.CARS[c[1]].model, Game.CARS[c[1]].colour, hosts[c[0]].district.frame_at(50.0, 3.6, 0.0))
				hosts[c[0]]._park_cockpits()
			else:
				first._cockpit_car(Game.CARS[c[1]].model, Game.CARS[c[1]].colour, first.district.frame_at(50.0, 3.6, 0.0))
				first._park_cockpits()
				first.set_meta("cabin_for", c[0])
	for h in hosts.values():
		h.warm_draw()


func _host(kv: Dictionary) -> StoryStage:
	var key := _key(kv)
	if hosts.has(key):
		return hosts[key]
	var h := StoryStage.new()
	h.board = true
	h.visible = false
	h.stretch = false
	add_child(h)
	h.viewport.size = Vector2i(64, 64)
	h.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var tod := str(kv.get("tod", "night"))
	tod = StoryStage.TOD_ALIAS.get(tod, tod)
	h._use("%s|" % key, str(kv.district), tod, str(kv.get("weather", "clear")), "")
	h._tod = tod
	hosts[key] = h
	# The cabin car built early moves to the place that films it.
	for o in hosts.values():
		if o != h and str(o.get_meta("cabin_for", "")) == key:
			o.remove_meta("cabin_for")
			for k in o.root.get_meta_list():
				if str(k).begins_with("cockpit_") and is_instance_valid(o.root.get_meta(k)):
					var car: Node3D = o.root.get_meta(k)
					o.root.remove_meta(k)
					car.reparent(h.root, false)
					h.root.set_meta(k, car)
	return h


func _ready_host(kv: Dictionary) -> StoryStage:
	var key := _key(kv)
	if hosts.has(key):
		return hosts[key]
	if _BG.pending("stage:" + str(kv.get("district", "aterro"))):
		return null                    # still on the worker: the panel waits, black
	return _host(kv)


## Places off the worker join one at a time, well before their first panel.
func _join_hosts() -> void:
	for i in _pend_hosts.size():
		var kv: Dictionary = _pend_hosts[i]
		if _BG.has("stage:" + str(kv.district)):
			_pend_hosts.remove_at(i)
			_host(kv)
			return


## Stage a panel's shot, hidden, before its beat.
func _prep(id: String) -> bool:
	var p: Dictionary = panels[id]
	if p.stage != null:
		return true
	var mate: StoryStage = null
	if p.with != "":
		if not _prep(p.with):
			return false
		mate = panels[p.with].stage
		if not is_instance_valid(mate):
			return false
	var h := _ready_host(p.kv)
	if h == null or not _GPU.main_enter():
		return false                   # its place, or a crowd being built, is still on the worker
	var s := StoryStage.new()
	s.board = true
	s.visible = false
	s.stretch = false
	s.host = h
	s.mate = mate
	s.viewport.own_world_3d = false
	s.viewport.world_3d = h.viewport.find_world_3d()
	add_child(s)
	s.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.viewport.size = _px(_rect(str(p.kv.get("r", "0,0,100,100"))).size)
	s.setup(p.kv)
	_GPU.main_leave()
	s.root.visible = false
	if _gov:
		_scale_vp(s.viewport, _gov.scale)
	else:
		_scale_vp(s.viewport, _GOV.cap())
	RenderingServer.viewport_set_measure_render_time(s.viewport.get_viewport_rid(), true)
	# The window it shows through: a clipped rectangle with the picture inside, never squeezed.
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.visible = false
	add_child(clip)
	var tex := TextureRect.new()
	tex.texture = s.viewport.get_texture()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.material = s.material
	clip.add_child(tex)
	p.stage = s
	p["clip"] = clip
	p["tex"] = tex
	return true


# ---------------------------------------------------------------- the edit

var _was_still := false


func start_segment(st: Dictionary, now: float) -> void:
	_fire_until(int(st.seg) - 1, 1e9, now)          # anything the last segment still owed
	_seg = int(st.seg)
	_seg_real[_seg] = now
	_layout()
	_fire_until(_seg, 0.0, now)
	_compose(now)


func _fire_until(seg: int, off: float, now: float) -> void:
	for e in _events:
		if e.done or e.seg > seg or (e.seg == seg and e.t > off + 0.001):
			continue
		if e.op == "panel" and not _open(e, now):
			continue                   # its place is still on the worker: try again next frame
		e.done = true
		match e.op:
			"move":
				_move(e.st, now)
			"close":
				_close(e.st.args[0])
			"hold":
				_hold(e.st.args[0], now)
			"name":
				_name(e.st, now)
			"sfx":
				Sfx.ui(e.st.name, float(e.st.kv.get("db", -6.0)))
	# Only held pictures left on the board: the main thread's waiting work runs under them.
	var is_still := still()
	if is_still and not _was_still:
		player._bg_window(0.25)
	_was_still = is_still


func _process(_delta: float) -> void:
	if player == null or int(player._clock0) < 0 or _seg < 0:
		return
	var now: float = player._now()
	_join_hosts()
	# One shot staged per frame, the owner of a shared cast before the lenses on it.
	for id in order:
		var p: Dictionary = panels[id]
		if p.state == "wait" and p.stage == null and p.abs - now < PREP:
			if _prep(id):
				break
	_fire_until(_seg, now - float(_seg_real[_seg]), now)
	_compose(now)
	_schedule(now)


func _open(e: Dictionary, now: float) -> bool:
	var id: String = e.st.args[0]
	var p: Dictionary = panels[id]
	if not _prep(id):
		return false
	var s: StoryStage = p.stage
	s.board_show()
	if s.mate:
		s.mate.board_show()
	if s.oficina:
		s.host.root.visible = true
	var r := _rect(str(p.kv.get("r", "0,0,100,100")))
	p["from"] = r
	p["to"] = r
	p["mt0"] = now
	p["mt"] = 0.0
	p["open_t"] = now
	p["how"] = str(p.kv.get("open", "h"))
	p.state = "open"
	(p.clip as Control).visible = true
	move_child(p.clip, -1)
	s.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	p.last = now
	_pick_main()
	return true


func _move(st: Dictionary, now: float) -> void:
	var p: Dictionary = panels.get(st.args[0], {})
	if p.is_empty() or p.state != "open":
		return
	p.from = _rect_now(p, now)
	p.to = _rect(str(st.kv.get("r", "0,0,100,100")))
	p.mt0 = now
	p.mt = maxf(float(st.kv.get("d", 1.0)) * beat_s, 0.001)
	# While it moves the picture is drawn for the wider and the taller of the two rectangles, then
	# trimmed: the lens keeps its height, so the trim shows no jump.
	var a: Rect2 = p.from
	var b: Rect2 = p.to
	var h := maxf(a.size.y, b.size.y)
	var asp := maxf(a.size.x / a.size.y, b.size.x / b.size.y)
	_size(p, Vector2(h * asp, h))
	p["trim"] = true
	move_child(p.clip, -1)
	_pick_main()


func _close(id: String) -> void:
	var ids := order.duplicate() if id == "all" else [id]
	for i in ids:
		var p: Dictionary = panels.get(i, {})
		if p.is_empty() or p.state != "open":
			continue
		p.state = "closed"
		(p.clip as Control).visible = false
		(p.stage as StoryStage).viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if p.has("label") and is_instance_valid(p.label):
			p.label.queue_free()
	_sweep()
	_pick_main()


## Free what no panel films any more (a cast shared by an open or a coming panel stays).
func _sweep() -> void:
	for i in order:
		var p: Dictionary = panels[i]
		if p.state != "closed" or p.stage == null:
			continue
		var needed := false
		for j in order:
			if panels[j].with == i and panels[j].state in ["wait", "open"]:
				needed = true
		if needed:
			continue
		var s: StoryStage = p.stage
		if s.rig and is_instance_valid(s.rig):
			s.rig.stop_audio()
		if s._cockpit and is_instance_valid(s._cockpit) and s.mate == null:
			s._cockpit.visible = false
			s._cockpit.global_position = Vector3(0, -500, 0)
		p.clip.queue_free()
		# A breath for the engines to fade, then the stage and everything it placed.
		s.visible_in_board = false
		if s.root and is_instance_valid(s.root):
			s.root.visible = false
		get_tree().create_timer(0.2).timeout.connect(s.queue_free)
		p.stage = null
		p.state = "gone"


func _hold(id: String, now: float) -> void:
	var p: Dictionary = panels.get(id, {})
	if p.is_empty() or p.state != "open":
		return
	p.held = true
	var s: StoryStage = p.stage
	s.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE      # the exact frame, then no more
	if s.mate == null and not order.any(func(j): return panels[j].with == id and panels[j].state == "open"):
		s.frozen = true
		if s.rig:
			s.rig.frozen = true
			s.rig.stop_audio()
	var f := ColorRect.new()
	f.color = Color(1.0, 0.97, 0.9, 0.8)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(p.clip as Control).add_child(f)
	p["flash"] = f
	p["flash_t"] = now
	Sfx.ui("ui_click", -2.0)
	_pick_main()


## A name on a panel. style=tag: a small painted label in the corner; style=card: the freeze card.
func _name(st: Dictionary, now: float) -> void:
	var p: Dictionary = panels.get(str(st.kv.get("in", "")), {})
	if p.is_empty() or p.state != "open":
		return
	if p.has("label") and is_instance_valid(p.label):
		p.label.queue_free()
	var card := str(st.kv.get("style", "card")) == "card"
	var r := _rect_now(p, now)
	var u := picture.size.y / 720.0
	var big := r.size.x > picture.size.x * 0.8 and r.size.y > picture.size.y * 0.8
	var fs := (72.0 if big else 40.0) if card else 25.0
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_END
	var right := str(st.kv.get("pos", "bl")).ends_with("r")
	var l := UIStyle.label(str(st.title).to_upper(), 20, UIStyle.YELLOW if card else Color(0.97, 0.94, 0.86))
	l.add_theme_font_override("font", UIStyle.font("display"))
	l.add_theme_font_size_override("font_size", int(fs * u))
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.02))
	l.add_theme_constant_override("outline_size", int(fs * u * 0.24))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(l)
	if str(st.get("sub", "")) != "":
		var s := UIStyle.wrap(str(st.sub), 18, Color(0.97, 0.94, 0.86), 0)
		s.add_theme_font_size_override("font_size", int(23.0 * u))
		s.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		s.add_theme_constant_override("outline_size", int(7 * u))
		s.horizontal_alignment = l.horizontal_alignment
		box.add_child(s)
	add_child(box)
	p["label"] = box
	p["label_until"] = now + float(st.kv.get("d", 4.0)) * beat_s
	p["label_right"] = right
	p["label_pad"] = (46.0 if big else 16.0) * u
	if card:
		Sfx.ui("shift", -4.0)
		l.pivot_offset = Vector2(0, fs * u)
		l.scale = Vector2(1.25, 1.25)
		create_tween().tween_property(l, "scale", Vector2.ONE, 0.18)


# ---------------------------------------------------------------- picture

## The picture is what is left between the cinema bars; panels are laid out on it in per cent.
func _layout() -> void:
	var hb: float = player._cine_bar()
	picture = Rect2(0.0, size.y * hb, size.x, size.y * (1.0 - 2.0 * hb))
	var vis := get_viewport_rect().size.y
	_k = 1.0 if vis <= 0.0 else float(get_tree().root.size.y) / vis


## "x,y,w,h" in % of the picture -> a rectangle with half a gutter off each inner edge. A panel that
## covers everything has no gutter: the full frame is the picture.
func _rect(r: String) -> Rect2:
	if picture.size.y <= 0.0:
		_layout()
	var a := r.split_floats(",")
	if a.size() < 4:
		a = PackedFloat64Array([0, 0, 100, 100])
	if a[2] >= 99.9 and a[3] >= 99.9:
		return picture
	var g := GUTTER * picture.size.y / 720.0
	var q := Rect2(picture.position + Vector2(a[0], a[1]) * 0.01 * picture.size, Vector2(a[2], a[3]) * 0.01 * picture.size)
	return q.grow(-g * 0.5)


func _rect_now(p: Dictionary, now: float) -> Rect2:
	var u := 1.0 if p.mt <= 0.0 else clampf((now - p.mt0) / p.mt, 0.0, 1.0)
	u = 1.0 - pow(1.0 - u, 3.0)
	var a: Rect2 = p.from
	var b: Rect2 = p.to
	return Rect2(a.position.lerp(b.position, u), a.size.lerp(b.size, u))


func _px(s: Vector2) -> Vector2i:
	return Vector2i(maxi(2, int(ceilf(s.x * _k))), maxi(2, int(ceilf(s.y * _k))))


func _size(p: Dictionary, s: Vector2) -> void:
	var want := _px(s)
	var vp: SubViewport = p.stage.viewport
	if vp.size != want:
		vp.size = want
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _compose(now: float) -> void:
	for id in order:
		var p: Dictionary = panels[id]
		if p.state != "open":
			continue
		var s: StoryStage = p.stage
		s.beat = now / beat_s
		if s.mate:
			s.mate.beat = s.beat
		if p.get("trim", false) and now >= p.mt0 + p.mt and not p.held:
			p["trim"] = false
			_size(p, (p.to as Rect2).size)
		var r := _rect_now(p, now)
		var show := r
		var o := clampf((now - p.open_t) / OPEN_T, 0.0, 1.0)
		o = 1.0 - pow(1.0 - o, 3.0)
		match p.how:
			"h":
				show.size.x = maxf(r.size.x * o, 1.0)
			"v":
				show.size.y = maxf(r.size.y * o, 1.0)
		var clip: Control = p.clip
		clip.position = show.position
		clip.size = show.size
		# The picture at the panel's height, trimmed left and right about its centre.
		var tex: TextureRect = p.tex
		var asp := float(s.viewport.size.x) / float(s.viewport.size.y)
		var ts := Vector2(r.size.y * asp, r.size.y)
		if ts.x < r.size.x - 0.5:
			ts = Vector2(r.size.x, r.size.x / asp)
		tex.size = ts
		tex.position = (r.size - ts) * 0.5
		if p.has("flash") and is_instance_valid(p.flash):
			var fu: float = (now - p.flash_t - 0.066) / 0.09
			p.flash.color.a = 0.8 * (1.0 - clampf(fu, 0.0, 1.0))
			if fu >= 1.0:
				p.flash.queue_free()
				p.erase("flash")
		if p.has("label") and is_instance_valid(p.label):
			var l: Control = p.label
			if now >= p.label_until:
				l.queue_free()
				p.erase("label")
			else:
				move_child(l, -1)
				var ms := l.get_combined_minimum_size()
				var pad: float = p.label_pad
				var w := maxf(r.size.x - pad * 2.0, 10.0)
				l.size = Vector2(w, ms.y)
				l.position = Vector2(r.position.x + pad, r.end.y - ms.y - pad)


func _pick_main() -> void:
	var best := ""
	var area := 0.0
	for id in order:
		var p: Dictionary = panels[id]
		if p.state != "open" or p.held:
			continue
		var a: float = (p.to as Rect2).get_area() * (100.0 if str(p.kv.get("main", "")) == "1" else 1.0)
		if a > area:
			area = a
			best = id
	if best == _main:
		return
	_main = best
	if best == "":
		return
	var s: StoryStage = panels[best].stage
	var d := str(panels[best].kv.get("district", "aterro"))
	if hosts.has(_key(panels[best].kv)):
		_beds(d, s._tod, str(panels[best].kv.get("weather", "clear")))
	if _gov == null:
		_gov = _GOV.attach(s.viewport)
	elif _gov.vp != s.viewport:
		_gov.reparent(self)            # it only reads and scales; the board owns it from here
		_gov.vp = s.viewport
		_gov._rescan()


## The street under the picture: the main panel's place, crossfaded.
func _beds(d: String, tod: String, wx: String) -> void:
	var h: StoryStage = hosts.values()[0]
	h._set_beds(d, tod, wx)


func _scale_vp(vp: SubViewport, sc: float) -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if sc >= 0.999 else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = sc


## Who draws this frame: the main panel always, the rest in turn, the longest-waiting first.
func _schedule(now: float) -> void:
	var due: Array = []
	var others: Array = []
	for id in order:
		var p: Dictionary = panels[id]
		if p.state != "open" or p.held:
			continue
		var vp: SubViewport = p.stage.viewport
		if id == _main:
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			p.last = now
			continue
		others.append(vp)
		if vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if now - p.last >= FILM - 0.004:
			due.append(p)
	due.sort_custom(func(a, b): return a.last < b.last)
	for i in mini(due.size(), PER_FRAME):
		(due[i].stage as StoryStage).viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		due[i].last = now
	if _gov:
		_gov.extra = others
		for vp in others:
			if absf(vp.scaling_3d_scale - _gov.scale) > 0.001:
				_scale_vp(vp, _gov.scale)


## True when every open panel is a held picture: the main thread can stall unseen.
func still() -> bool:
	var any := false
	for id in order:
		if panels[id].state == "open":
			any = true
			if not panels[id].held:
				return false
	return any


func stop_audio() -> void:
	_GPU.main_waits = false
	for id in order:
		var s = panels[id].stage
		if s != null and is_instance_valid(s) and s.rig and is_instance_valid(s.rig):
			s.rig.stop_audio()
