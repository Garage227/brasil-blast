class_name ExtrasPanel
extends VBoxContainer
## Extras: joy rides (passeios) and the gallery (fotos, filmes, fatos, jornal). Used by the title
## menu ("Extras") and the hub ("Passeios" tab). from_hub: joy rides use the career's own car.

var from_hub := false
var _tod := "dusk"
var _wx := "clear"
var _detail: VBoxContainer
var _video: VideoStreamPlayer

const TODS := [["noon", "Dia"], ["dusk", "Pôr do sol"], ["night", "Noite"]]
const WXS := [["clear", "Céu limpo"], ["overcast", "Nublado"], ["rain", "Chuva"], ["storm", "Temporal"]]


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var prog := Extras.progress()
	add_child(UIStyle.heading("Passeios", 22))
	add_child(UIStyle.wrap("Dirija à vontade num bairro já limpo: só o trânsito, sem trampo, nada é salvo." + (" Vai com o teu carro do jeito que está." if from_hub else " Carro emprestado, montado na faixa 4."), 14, UIStyle.DIM, 520))
	add_child(_choice("Hora:", TODS, _tod, func(v): _tod = v; _build()))
	add_child(_choice("Tempo:", WXS, _wx, func(v): _wx = v; _build()))
	var rides := HFlowContainer.new()
	rides.add_theme_constant_override("h_separation", 8)
	rides.add_theme_constant_override("v_separation", 8)
	add_child(rides)
	for dist in Extras.RIDES:
		var open := Extras.ride_open(dist, prog)
		var name: String = District.DISPLAY_NAMES.get(dist, dist)
		rides.add_child(UIStyle.button(name if open else name + " (trancado)", _ride.bind(dist), open, 190))
	add_child(HSeparator.new())
	add_child(UIStyle.heading("Galeria · dossiês", 22))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 250
	row.add_child(list)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 8)
	row.add_child(_detail)
	var all := Extras.items()
	var got := 0
	for kind in Extras.KIND_NAMES:
		var of_kind := all.filter(func(i): return i.kind == kind)
		if of_kind.is_empty():
			continue
		list.add_child(UIStyle.label(Extras.KIND_NAMES[kind], 17, UIStyle.YELLOW))
		for it in of_kind:
			var open := Extras.unlocked(it, prog)
			got += 1 if open else 0
			var b := UIStyle.button(it.title if open else "???", _show.bind(it), open, 240)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			list.add_child(b)
	_detail.add_child(UIStyle.label("%d de %d liberados" % [got, all.size()], 16, UIStyle.DIM))
	_detail.add_child(UIStyle.wrap("Termine trampos, limpe bairros e suba de faixa para abrir mais.", 14, UIStyle.DIM, 420))


func _choice(title: String, opts: Array, cur: String, cb: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.add_child(UIStyle.label(title, 16))
	for o in opts:
		var b := UIStyle.button(o[1], cb.bind(o[0]), true, 0)
		if o[0] == cur:
			UIStyle.mark_chosen(b)
		hb.add_child(b)
	return hb


func _ride(dist: String) -> void:
	Game.start_joyride(dist, _tod, _wx, from_hub)
	load("res://ui/loading_card.gd").go_run(get_tree())


func _show(it: Dictionary) -> void:
	for c in _detail.get_children():
		c.queue_free()
	_video = null
	# Dossiê: every item is a manila file with a typed label, the print or clipping inside, and
	# the typed note under it.
	var file_box := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = UIDossie.MANILA if UIStyle.story_dossie() else UIStyle.PANEL_HI
	fsb.set_content_margin_all(18)
	fsb.shadow_color = Color(0, 0, 0, 0.45)
	fsb.shadow_size = 8
	fsb.shadow_offset = Vector2(4, 5)
	file_box.add_theme_stylebox_override("panel", fsb)
	_detail.add_child(file_box)
	var doc := VBoxContainer.new()
	doc.add_theme_constant_override("separation", 8)
	file_box.add_child(doc)
	var head := HBoxContainer.new()
	doc.add_child(head)
	var tl := UIStyle.label(str(it.title).to_upper(), 22, _ink())
	tl.add_theme_font_override("font", UIStyle.font("stamp"))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(tl)
	var kind_l := UIStyle.label("FICÇÃO" if it.get("fiction", false) else "HISTÓRIA REAL", 14, _stamp_c())
	kind_l.add_theme_font_override("font", UIStyle.font("stamp"))
	head.add_child(kind_l)
	var ln := ColorRect.new()
	ln.color = _ink_soft()
	ln.custom_minimum_size.y = 2
	doc.add_child(ln)
	var outer := _detail
	_detail = doc
	_show_body(it)
	_detail = outer


func _show_body(it: Dictionary) -> void:
	var file := str(it.get("file", ""))
	var has_file := file != "" and ResourceLoader.exists(file)
	match str(it.kind):
		"photo":
			if has_file:
				var tr := TextureRect.new()
				tr.texture = load(file)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.custom_minimum_size = Vector2(440, 300)
				_detail.add_child(tr)
			else:
				_detail.add_child(_placeholder("Foto em breve"))
		"video":
			if has_file:
				_video = VideoStreamPlayer.new()
				_video.stream = load(file)
				_video.expand = true
				_video.custom_minimum_size = Vector2(440, 248)
				_video.bus = "Voice"   # film/news clips: dialogue level, Efeitos slider
				_detail.add_child(_video)
				_video.play()
				_detail.add_child(UIStyle.button("Ver de novo", func(): _video.play(), true, 160))
			else:
				_detail.add_child(_placeholder("Filme em breve"))
		"radio":
			if has_file:
				var ap := AudioStreamPlayer.new()
				ap.stream = load(file)
				ap.bus = "Radio"
				_detail.add_child(ap)
				ap.play()
				_detail.add_child(UIStyle.button("Ouvir de novo", func(): ap.play(), true, 160))
			else:
				_detail.add_child(UIStyle.label("Gravação em breve", 14, _ink_soft()))
		"news", "ad":
			if has_file:
				var tr2 := TextureRect.new()
				tr2.texture = load(file)
				tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr2.custom_minimum_size = Vector2(440, 300)
				_detail.add_child(tr2)
				return
			var p := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.86, 0.82, 0.70)
			sb.set_content_margin_all(18)
			p.add_theme_stylebox_override("panel", sb)
			sb.bg_color = UIDossie.PAPER if UIStyle.story_dossie() else UIStyle.PANEL
			var l := UIStyle.wrap(str(it.text), 18, _ink(), 400)
			l.add_theme_font_override("font", UIStyle.font("type"))
			p.add_child(l)
			_detail.add_child(p)
			return
	var body := UIStyle.wrap(str(it.get("text", "")), 16, _ink(), 440)
	body.add_theme_font_override("font", UIStyle.font("type"))
	_detail.add_child(body)
	if str(it.get("source", "")) != "":
		var src := UIStyle.label("Fonte: " + str(it.source), 13, _ink_soft())
		src.add_theme_font_override("font", UIStyle.font("type"))
		_detail.add_child(src)


func _placeholder(text: String) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(440, 260)
	var cc := CenterContainer.new()
	p.add_child(cc)
	cc.add_child(UIStyle.label(text, 18, UIStyle.DIM))
	return p


## UI style picker: the archive files are manila in the Dossiê styles, Faixa plates in Faixa.
func _ink() -> Color:
	return UIDossie.INK if UIStyle.story_dossie() else UIStyle.TEXT


func _ink_soft() -> Color:
	return UIDossie.INK_SOFT if UIStyle.story_dossie() else UIStyle.DIM


func _stamp_c() -> Color:
	return UIDossie.STAMP if UIStyle.story_dossie() else UIStyle.YELLOW
