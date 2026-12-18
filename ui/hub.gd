class_name Hub
extends Control
## The hub between runs, all menus: the phone (job board and route map), the garage
## (repair, upgrades, weapons), the ferro-velho (salvage) and options. In-game text is PT-BR,
## money in cruzeiros.


var tabs: TabContainer
var top: Label
var selected_job := ""
var _tab_index := 0
var _backdrop: Control
var _backdrop_key := ""

## Content never runs wider than this (1280x720 canvas units): on 21:9 the live oficina shows at the sides.
const MAX_W := 1240.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	add_to_group("restyle")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	Game.changed.connect(_rebuild)
	resized.connect(_fit)
	_rebuild()
	Sfx.set_state("hub")
	Sfx.music("music_oficina", -8.0)
	Sfx.ui("radio_tune", -16.0)
	CarRadio.resume()       # the workshop plays whatever the car radio is on
	if selected_job != "" and not selected_job in Game.completed_jobs:
		Sfx.ui("phone_ring", -10.0)
	_play_pending()


## Options (text size): rebuild with the new sizes, same tab.
func restyle() -> void:
	UIStyle.reopen_page = ""
	theme = UIStyle.theme()
	_rebuild()


## LB / RB (Q / E on the keyboard) flip through the tabs.
func _unhandled_input(event: InputEvent) -> void:
	if tabs == null:
		return
	# Esc / Start: back to the main menu, after a confirm (the career is saved at the hub).
	if event.is_action_pressed("pause") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE):
		if _menu_ask and is_instance_valid(_menu_ask):
			_menu_ask.queue_free()
			_menu_ask = null
		elif not _story_busy():
			_ask_main_menu()
		get_viewport().set_input_as_handled()
		return
	var step := 0
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q:
			step = -1
		elif event.physical_keycode == KEY_E:
			step = 1
	if step != 0:
		tabs.current_tab = wrapi(tabs.current_tab + step, 0, tabs.get_tab_count())
		Sfx.ui("ui_click", -12.0)
		var b := GameInput._first_button(tabs.get_current_tab_control())
		if b and GameInput.using_pad:
			b.grab_focus()
		get_viewport().set_input_as_handled()


var _menu_ask: Control


func _story_busy() -> bool:
	for c in get_children():
		if c is StoryScene or c is CutscenePlayer or c is CanvasLayer:
			return true
	return false


func _ask_main_menu() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_menu_ask = dim
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle._box(UIStyle.PANEL, UIStyle.YELLOW, 3, 22, -0.04))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	dim.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(UIStyle.heading("Voltar ao menu principal?", 24))
	v.add_child(UIStyle.label("A carreira fica salva como está.", 16, UIStyle.DIM))
	var yes := UIStyle.button("Sim, menu principal", func():
		Game.save_game()
		get_tree().change_scene_to_file("res://ui/main_menu.tscn"), true, 420.0)
	var no := UIStyle.button("Não, ficar na oficina", func():
		dim.queue_free()
		_menu_ask = null, true, 420.0)
	v.add_child(no)
	v.add_child(yes)
	no.grab_focus()


## A story beat waiting from the last job or a payment (Seu Dito's calls, the paid-off tab).
## Then the roteiro's beats: queued triggers (tier-ups, payments, the new career) and "hub".
func _play_pending() -> void:
	if not Game.pending_story.is_empty():
		var st: Dictionary = Game.pending_story
		Game.pending_story = {}
		StoryScene.play(self, st.title, st.lines, func(): Story.play_hub(self))
	else:
		Story.play_hub(self)


## The live shed behind the menus: the car on the ramp and whoever hangs around by now.
## Built only when the car or the crew changes (it is a whole 3D scene).
func _ensure_backdrop() -> void:
	var key := "%s|%s" % [Game.current_car, ",".join(OficinaCrew.crew())]
	if _backdrop and is_instance_valid(_backdrop) and key == _backdrop_key:
		return
	if _backdrop and is_instance_valid(_backdrop):
		_backdrop.queue_free()
	_backdrop_key = key
	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop = bg
	if DisplayServer.get_name() != "headless":
		var st: Control = OficinaCrew.backdrop("dusk", "wide")
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(st)
	add_child(bg)
	move_child(bg, 0)


func _rebuild() -> void:
	if tabs:
		_tab_index = tabs.current_tab
	_ensure_backdrop()
	for c in get_children():
		if c is CanvasLayer or c == _backdrop:
			continue        # a cutscene playing on top (ui/cutscene_player.gd), or the live shed
		c.queue_free()
	# Shade over the shed: darker at the top (status line) and behind the content column.
	var shade := Control.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(func():
		var sz := shade.size
		var cw := minf(sz.x, _col_w + 48.0)
		var x0 := (sz.x - cw) * 0.5
		shade.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.25))
		shade.draw_rect(Rect2(Vector2(x0, 0), Vector2(cw, sz.y)), Color(UIStyle.BG, 0.72))
		var top_h := 120.0
		shade.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), Vector2(sz.x, top_h), Vector2(0, top_h)]),
			PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])))
	shade.resized.connect(shade.queue_redraw)
	_shade = shade
	add_child(shade)
	var margin := MarginContainer.new()
	_content = margin
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)
	vb.minimum_size_changed.connect(_fit)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 26)
	vb.add_child(head)
	head.add_child(UIStyle.title("BRASIL BLAST", 30))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	# Status line (Letreiro): a tear-off calendar leaf, the cash on a banknote plate, Seu Dito's
	# nota promissória, reputation on a tin plate and the tier on an enamel badge.
	head.add_child(_status_objects())
	top = UIStyle.label("", 1)   # kept for older callers; the status line above replaces it
	top.visible = false
	vb.add_child(top)
	if Game.playtest:
		# Playtest bar: pick the tier (shop stock and difficulty) and top the money up.
		var pt := HBoxContainer.new()
		pt.add_theme_constant_override("separation", 8)
		vb.add_child(pt)
		pt.add_child(UIStyle.label("Playtest, tudo liberado.  Faixa:", 16, UIStyle.ORANGE))
		for t in range(1, 5):
			pt.add_child(UIStyle.button(("[%d]" if t == Game.tier else "%d") % t, func(): Game.playtest_set_tier(t), true, 56))
		pt.add_child(UIStyle.button("Encher o caixa", func(): Game.playtest_refill(), true, 170))
		if ResourceLoader.exists("res://tools/story_preview.tscn"):
			pt.add_child(UIStyle.button("Roteiro (preview)", func(): get_tree().change_scene_to_file("res://tools/story_preview.tscn"), true, 190))
	var radio := HBoxContainer.new()
	radio.add_theme_constant_override("separation", 10)
	vb.add_child(radio)
	var tag := Control.new()
	tag.custom_minimum_size = Vector2(Letreiro.width_of("RÁDIO DA OFICINA", UIStyle.px(12), "semi") * 1.1 + 30, UIStyle.px(12) * 1.5)
	tag.draw.connect(func(): Letreiro.dymo(tag, Vector2(0, 2), "Rádio da oficina", UIStyle.px(12), 1.0, Letreiro.LARANJA.darkened(0.35)))
	radio.add_child(tag)
	radio.add_child(UIStyle.label(_radio_line(), 15, UIStyle.TEXT))
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs)
	_phone_tab()
	_map_tab()
	_garage_tab()
	_visual_tab()
	_junkyard_tab()
	_radio_tab()
	_extras_tab()
	_options_tab()
	tabs.current_tab = clampi(_tab_index, 0, tabs.get_tab_count() - 1)
	var foot := HBoxContainer.new()
	vb.add_child(foot)
	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fsp)
	var back := UIStyle.button("◂ Menu principal", _ask_main_menu, true, 220.0)
	back.add_theme_font_size_override("font_size", UIStyle.px(15))
	foot.move_child(fsp, 0)
	foot.add_child(back)
	foot.move_child(back, 0)
	foot.add_child(UIStyle.prompts([["pause", "Menu principal"], ["tab_prev", "Aba anterior"], ["tab_next", "Próxima aba"], ["ui_accept", "Escolher"]], 14))
	_fit()
	_fit.call_deferred()                                  # again once the tab's fonts and wraps have sized
	tabs.tab_changed.connect(func(_i): _fit.call_deferred())   # the garage needs a wider column than the phone


## Keep the content column readable on wide screens; the shed fills the sides.
var _content: MarginContainer
var _shade: Control
var _col_w := MAX_W


func _fit() -> void:
	var m := _content
	if m == null or not is_instance_valid(m):
		return
	# The column is MAX_W wide unless a tab needs more (the garage's three panels):
	# then it widens to fit instead of running off the right edge.
	var need := MAX_W
	if m.get_child_count() > 0 and m.get_child(0) is Control:
		need = maxf(MAX_W, (m.get_child(0) as Control).get_combined_minimum_size().x)
	var side := maxf(24.0, (size.x - need) * 0.5)
	_col_w = size.x - side * 2.0
	if _shade and is_instance_valid(_shade):
		_shade.queue_redraw()
	m.add_theme_constant_override("margin_left", int(side))
	m.add_theme_constant_override("margin_right", int(side))
	m.add_theme_constant_override("margin_top", 18)
	m.add_theme_constant_override("margin_bottom", 14)


## What the workshop radio is saying today: news that follows the career, plus filler.
const RADIO := {
	1: ["Rádio Tagarela: trânsito parado na Avenida Brasil, caminhão tombado perto do Caju.",
		"Locutor: \"Calor de quarenta graus e a cidade fervendo, meu povo!\"",
		"Notícia: polícia procura fastback laranja visto em alta velocidade no Centro."],
	2: ["Rádio Tagarela: comerciantes da Lapa reclamam de corridas de madrugada.",
		"Notícia: o Marcão do Furacão diz que ninguém pega ele no Aterro.",
		"Locutor: \"Bonde de Santa Teresa volta a circular depois do susto de ontem.\""],
	3: ["Rádio Tagarela: blindados sem placa vistos no Porto. A capitania não comenta.",
		"Notícia: o nome do Major aparece outra vez nos jornais de domingo.",
		"Locutor: \"Se você viu um carro laranja cheio de furo, não viu nada.\""],
	4: ["Rádio Tagarela: o Aterro do Flamengo amanhece fechado, ninguém sabe por ordem de quem.",
		"Notícia: dizem que o Major tem um fastback preto que não amassa.",
		"Locutor: \"A cidade inteira tá de olho na oficina do ferro-velho.\""],
}


func _radio_line() -> String:
	var dj := Story.last_on_air_text()
	if dj != "" and Game.day % 2 == 0:
		return dj
	if Game.career_done:
		return "Edição extra: o Major caiu! O Rio comemora na praia."
	var lines: Array = RADIO.get(clampi(Game.tier, 1, 4), RADIO[1])
	return lines[Game.day % lines.size()]


func _scroll(name: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	tabs.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	return vb


# ---------------------------------------------------------------- phone

func _phone_tab() -> void:
	var root := HBoxContainer.new()
	root.name = "Telefone"
	root.add_theme_constant_override("separation", 16)
	tabs.add_child(root)
	var lsc := ScrollContainer.new()
	lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lsc.custom_minimum_size.x = 420
	lsc.follow_focus = true
	lsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(lsc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	lsc.add_child(list)
	if Game.debt > 0:
		# Seu Dito's tab: owed, next instalment and its day, pay buttons.
		var late := Game.day >= Game.debt_due
		var dbox := PanelContainer.new()
		var dsb := UIStyle._box(Color(UIStyle.RED, 0.18), UIStyle.RED, 2, 10)
		dbox.add_theme_stylebox_override("panel", dsb)
		list.add_child(dbox)
		var dv0 := VBoxContainer.new()
		dbox.add_child(dv0)
		dv0.add_child(UIStyle.label("Conta do Seu Dito: %s" % Game.money(Game.debt), 18, UIStyle.TEXT))
		dv0.add_child(UIStyle.label(("Parcela de %s vence HOJE" if late else "Parcela de %s até o dia %d") % ([Game.money(mini(Game.INSTALMENT, Game.debt))] + ([] if late else [Game.debt_due])),
			14, UIStyle.BAD if late else UIStyle.DIM))
		var pay := HBoxContainer.new()
		pay.add_theme_constant_override("separation", 8)
		dv0.add_child(pay)
		pay.add_child(UIStyle.button("Pagar parcela", func(): Game.pay_instalment(); _play_pending.call_deferred(), Game.cash >= mini(Game.INSTALMENT, Game.debt)))
		pay.add_child(UIStyle.button("Quitar tudo", func(): Game.pay_instalment(true); _play_pending.call_deferred(), Game.cash >= Game.debt))
	list.add_child(UIStyle.heading("O telefone tocou", 18))
	var shown := 0
	var last_tier := 0
	var jobs: Array = MissionDef.all() + MissionDef.landmarks()
	if Game.playtest:
		jobs.sort_custom(func(x, y): return x.tier < y.tier)
	for d: MissionDef in jobs:
		var unlocked := Game.job_unlocked(d)
		var done := d.id in Game.completed_jobs
		if Game.playtest:
			# Every job of every tier, grouped by tier.
			if d.tier != last_tier:
				last_tier = d.tier
				list.add_child(UIStyle.label("Faixa %d" % d.tier, 16, UIStyle.ORANGE))
		elif d.tier != Game.tier:
			continue
		shown += 1
		var kind: String = MissionDef.TYPE_NAMES.get(d.type, d.type)
		var sub := "%s · %s" % [kind, District.DISPLAY_NAMES.get(d.district, d.district.capitalize())]
		var wk := Weather.for_job(d)
		if wk != "clear":
			sub += " · " + Weather.label(wk).to_lower()
		var note := "feito" if done else ""
		if not unlocked:
			note = "mais adiante na história" if d.id in MissionDef.LANDMARK_IDS else _needs(d)
		list.add_child(_job_card(d.title, Game.money(Game.job_pay(d)), sub, note, _select_job.bind(d.id), unlocked, d.id == selected_job))
		if selected_job == "" and unlocked and not done:
			selected_job = d.id
	# Bicos: repeatable side jobs from their tier on (takedown cash and a small fee).
	var sides := MissionDef.sides().filter(func(d): return Game.playtest or d.tier <= Game.tier)
	if not sides.is_empty():
		list.add_child(UIStyle.heading("Bicos, dá pra repetir", 16))
		for d in sides:
			shown += 1
			var kind: String = MissionDef.TYPE_NAMES.get(d.type, d.type)
			list.add_child(_job_card(d.title, Game.money(Game.job_pay(d)) + " +", "%s · %s" % [kind, District.DISPLAY_NAMES.get(d.district, d.district.capitalize())],
				"", _select_job.bind(d.id), true, d.id == selected_job))
	if shown == 0:
		list.add_child(UIStyle.wrap("O telefone está mudo hoje. Volte amanhã.", 16, UIStyle.TEXT, 340))
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(detail)
	# The job's details scroll; the accept button stays pinned under them, always on screen
	# (playtest 2026-12-06: below the fold it read as "can't choose the next mission").
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 10)
	detail.add_child(dcol)
	var dsc := ScrollContainer.new()
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dsc.follow_focus = true
	dsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dcol.add_child(dsc)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 12)
	dsc.add_child(dv)
	if selected_job == "":
		for d in MissionDef.all():
			if Game.job_unlocked(d):
				selected_job = d.id
				break
	var def: MissionDef = MissionDef.load_id(selected_job) if selected_job != "" else null
	if def == null or not Game.job_unlocked(def):
		dv.add_child(UIStyle.label("Nenhum trampo selecionado.", 18, UIStyle.DIM))
		return
	# Who called: portrait, name and the line, with one set of quotes.
	var who := _caller(def.phone_text)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	dv.add_child(top_row)
	var tex := Story.portrait(who[0]) if who[0] != "" else null
	if tex:
		var pc := VBoxContainer.new()
		pc.add_theme_constant_override("separation", 4)
		top_row.add_child(pc)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UIStyle._box(UIStyle.YELLOW, Color(0, 0, 0, 0), 0, 3, -0.06))
		pc.add_child(frame)
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(132, 150)
		frame.add_child(tr)
		var nl := UIStyle.label(who[0].to_upper(), 15, UIStyle.TEXT)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pc.add_child(nl)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 8)
	top_row.add_child(tv)
	tv.add_child(UIStyle.heading(def.title, 24))
	if who[0] != "" and tex == null:
		tv.add_child(UIStyle.label(who[0], 15, UIStyle.YELLOW))
	tv.add_child(UIStyle.wrap("“%s”" % who[1], 17, UIStyle.TEXT, 420))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	dv.add_child(hb)
	var map := RouteMap.new()
	map.district_id = def.district
	map.custom_minimum_size = Vector2(230, 200)
	hb.add_child(map)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	hb.add_child(info)
	info.add_child(UIStyle.label("OBJETIVO", 14, UIStyle.YELLOW))
	info.add_child(UIStyle.wrap(def.brief, 15, UIStyle.TEXT, 300))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	info.add_child(grid)
	var wk := Weather.for_job(def)
	var wline := Weather.label(wk)
	if Weather.pay_bonus(wk) > 0.0:
		wline += "  ·  adicional de chuva +%d%%, pista molhada" % int(Weather.pay_bonus(wk) * 100.0)
	var rows := [["PAGAMENTO", Game.money(Game.job_pay(def)), UIStyle.YELLOW], ["REPUTAÇÃO", "+%d" % def.reputation, UIStyle.TEXT],
		["TEMPO", wline, UIStyle.ORANGE if Weather.is_wet(wk) else UIStyle.TEXT], ["ARMAS", "liberadas" if def.weapons_allowed else "proibidas", UIStyle.TEXT]]
	if def.pink_slip != "":
		rows.append(["PRÊMIO", "o documento do carro do rival", UIStyle.YELLOW])
	if def.type == "pancadaria":
		var m := def.medal_marks()
		rows.append(["META", "%d dançaram · prata %d · ouro %d" % [m[0], m[1], m[2]], UIStyle.YELLOW])
	for r in rows:
		grid.add_child(UIStyle.label(r[0], 13, UIStyle.DIM))
		var v := UIStyle.label(r[1], 16, r[2])
		v.add_theme_font_override("font", UIStyle.font("semi"))
		grid.add_child(v)
	var cond := _avg_condition()
	if cond < 70.0:
		info.add_child(UIStyle.label("Atenção: o carro está a %d%%. Vale passar na garagem." % int(cond), 14, UIStyle.BAD))
	var go_row := HBoxContainer.new()
	dcol.add_child(go_row)
	var gsp := Control.new()
	gsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_row.add_child(gsp)
	var go := UIStyle.button("ACEITAR E PARTIR", _start_job.bind(def.id), true, 340)
	go.custom_minimum_size.y = 54
	go.add_theme_font_size_override("font_size", UIStyle.px(22))
	go.add_theme_stylebox_override("normal", UIStyle._box(UIStyle.YELLOW, Color(0, 0, 0, 0), 0, 8, -0.18))
	go.add_theme_color_override("font_color", UIStyle.INK)
	go_row.add_child(go)


## Locked job: which job opens it ("depois de A primeira entrega").
static func _needs(d: MissionDef) -> String:
	for req in d.requires:
		if not req in Game.completed_jobs:
			var r := MissionDef.load_id(req)
			return "depois de %s" % (r.title if r else req)
	return "mais adiante"


## "Seu Dito: \"...\"" or "Dona Zezé. ..." -> [speaker, line without its own quotes].
static func _caller(t: String) -> Array:
	var rx := RegEx.create_from_string("^\\s*([^:.\"“]{2,40})[:.]\\s*(.*)$")
	var m := rx.search(t)
	if m == null:
		return ["", t.strip_edges().trim_prefix("“").trim_suffix("”").trim_prefix("\"").trim_suffix("\"")]
	var line := m.get_string(2).strip_edges()
	for q in [["\"", "\""], ["“", "”"]]:
		if line.begins_with(q[0]) and line.ends_with(q[1]) and line.length() > 1:
			line = line.substr(1, line.length() - 2)
	return [m.get_string(1).strip_edges(), line]


## A job on the phone list: title and pay on top, kind and district below, a note on the right.
## A job is an Ordem de Serviço slip pinned to the board (Letreiro): cream paper, typed title,
## the pay in red, a stamp for done or locked. Focus / hover pins an orange tab on its left edge.
func _job_card(title: String, price: String, sub: String, note: String, cb: Callable, enabled: bool, current: bool) -> Button:
	var b := UIStyle.button("", cb, enabled)
	b.custom_minimum_size.y = 68
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slip := func(edge: Color, ew: int, a := 1.0) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(Letreiro.PAPEL, a)
		sb.border_color = edge
		sb.border_width_left = ew
		sb.border_width_bottom = 2
		sb.set_corner_radius_all(2)
		sb.shadow_color = Color(0, 0, 0, 0.4 * a)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(2, 3)
		sb.anti_aliasing = true
		sb.set_content_margin_all(8)
		return sb
	b.add_theme_stylebox_override("normal", slip.call(UIStyle.YELLOW if current else Letreiro.PAPEL_SOMBRA, 8 if current else 2))
	b.add_theme_stylebox_override("hover", slip.call(Letreiro.LARANJA, 10))
	b.add_theme_stylebox_override("focus", slip.call(Letreiro.LARANJA, 10))
	b.add_theme_stylebox_override("pressed", slip.call(Letreiro.VERMELHO, 10))
	b.add_theme_stylebox_override("disabled", slip.call(Letreiro.PAPEL_SOMBRA, 2, 0.55))
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 6)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -2)
	m.add_child(v)
	var r1 := HBoxContainer.new()
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r1)
	var fade := 1.0 if enabled else 0.6
	var tl := UIStyle.label(title, 18, Color(Letreiro.TINTA, fade))
	tl.add_theme_font_override("font", UIStyle.font("type_bold"))
	tl.add_theme_font_size_override("font_size", UIStyle.px(16))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	r1.add_child(tl)
	var pl := UIStyle.label(price, 18, Color(Letreiro.VERMELHO, fade))
	pl.add_theme_font_override("font", UIStyle.font("head"))
	r1.add_child(pl)
	var r2 := HBoxContainer.new()
	r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r2)
	var sl := UIStyle.label(sub, 13, Color(Letreiro.TINTA.lightened(0.3), fade))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.clip_text = true
	r2.add_child(sl)
	if note != "":
		var nl := UIStyle.label(("FEITO" if note == "feito" else note.to_upper()), 12, Color(Letreiro.VERMELHO, 0.85) if note == "feito" else Color(0.30, 0.26, 0.22))
		nl.add_theme_font_override("font", UIStyle.font("stamp"))
		r2.add_child(nl)
	return b


## The hub's status objects: calendar leaf, banknote cash, nota promissória, reputation tin, tier badge.
func _status_objects() -> Control:
	var c := Control.new()
	var fs := UIStyle.px(14)
	var debt := Game.debt > 0
	var w_cash := maxf(150.0, Letreiro.width_of(Game.money(Game.cash), UIStyle.px(22), "head") + 40)
	var w_debt := 190.0 if debt else 0.0
	c.custom_minimum_size = Vector2(70 + 14 + w_cash + 14 + w_debt + (14 if debt else 0) + 120 + 14 + 78, 78)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var x := 0.0
		var h := c.size.y
		# calendar leaf: red band, big day number, torn at the bottom
		var cal := Rect2(x, 2, 70, h - 6)
		Letreiro.paper(c, cal, Letreiro.CREME, 1.0, true, Game.day)
		c.draw_rect(Rect2(cal.position, Vector2(cal.size.x - 4, 18)), Letreiro.VERMELHO)
		c.draw_string(UIStyle.font("head"), cal.position + Vector2(0, 14), ("PLAYTEST" if Game.playtest else "CARREIRA %d" % Game.slot), HORIZONTAL_ALIGNMENT_CENTER, cal.size.x - 4, UIStyle.px(10), Letreiro.CREME)
		c.draw_string(UIStyle.font("slab"), cal.position + Vector2(0, 50), str(Game.day), HORIZONTAL_ALIGNMENT_CENTER, cal.size.x - 4, UIStyle.px(26), Letreiro.TINTA)
		c.draw_string(UIStyle.font("head"), cal.position + Vector2(0, h - 12), "DIA", HORIZONTAL_ALIGNMENT_CENTER, cal.size.x - 4, UIStyle.px(10), Letreiro.TINTA)
		x += 84
		# cash on a banknote plate
		var cash := Rect2(x, 8, w_cash, h - 16)
		Letreiro.moire(c, cash, Color(0.28, 0.42, 0.30))
		c.draw_string(UIStyle.font("head"), cash.position + Vector2(10, 16), "CAIXA", HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(10), Color(0.14, 0.22, 0.15))
		c.draw_string(UIStyle.font("head"), cash.position + Vector2(0, cash.size.y - 10), Game.money(Game.cash), HORIZONTAL_ALIGNMENT_CENTER, cash.size.x, UIStyle.px(22), Letreiro.TINTA)
		x += w_cash + 14
		# Seu Dito's nota promissória
		if debt:
			var np := Rect2(x, 4, w_debt, h - 10)
			Letreiro.paper(c, np, Color(0.95, 0.91, 0.80), 1.0, false, 3)
			c.draw_rect(np.grow(-3), Color(0.45, 0.25, 0.2, 0.6), false, 1.0)
			c.draw_string(UIStyle.font("type_bold"), np.position + Vector2(8, 16), "NOTA PROMISSÓRIA", HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(10), Letreiro.TINTA)
			c.draw_string(UIStyle.font("type"), np.position + Vector2(8, 30), "a Seu Dito", HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(10), Color(0.3, 0.26, 0.22))
			c.draw_string(UIStyle.font("head"), np.position + Vector2(8, np.size.y - 8), Game.money(Game.debt), HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(18), Letreiro.VERMELHO)
			var due := Game.debt_due - Game.day
			var stamp := "VENCE HOJE" if due <= 0 else ("VENCE AMANHÃ" if due == 1 else "VENCE EM %d DIAS" % due)
			var sf := UIStyle.font("stamp")
			c.draw_set_transform(np.position + Vector2(np.size.x - 52, np.size.y * 0.56), deg_to_rad(-8), Vector2.ONE)
			var sw := sf.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(10)).x
			c.draw_rect(Rect2(-sw * 0.5 - 4, -12, sw + 8, 17), Color(Letreiro.VERMELHO, 0.85), false, 1.5)
			c.draw_string(sf, Vector2(-sw * 0.5, 1), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(10), Color(Letreiro.VERMELHO, 0.9))
			c.draw_set_transform(Vector2.ZERO)
			x += w_debt + 14
		# reputation on a tin plate
		var rp := Rect2(x, 12, 120, h - 24)
		Letreiro.tin(c, rp, Letreiro.MARTELADO, 1.0, true)
		c.draw_string(UIStyle.font("head"), rp.position + Vector2(0, 17), "REPUTAÇÃO", HORIZONTAL_ALIGNMENT_CENTER, rp.size.x, UIStyle.px(10), Letreiro.CROMO)
		c.draw_string(UIStyle.font("head"), rp.position + Vector2(0, rp.size.y - 8), str(Game.reputation), HORIZONTAL_ALIGNMENT_CENTER, rp.size.x, UIStyle.px(20), UIStyle.YELLOW)
		x += 134
		# tier: an enamel badge
		var bc := Vector2(x + 39, h * 0.5)
		c.draw_circle(bc + Vector2(2, 3), 37, Color(0, 0, 0, 0.4))
		c.draw_circle(bc, 37, Letreiro.CROMO)
		c.draw_circle(bc, 33, Letreiro.AZUL_ESMALTE)
		c.draw_arc(bc, 29, 0, TAU, 40, Letreiro.CREME, 1.5, true)
		c.draw_string(UIStyle.font("head"), bc + Vector2(-37, -9), "FAIXA", HORIZONTAL_ALIGNMENT_CENTER, 74, UIStyle.px(10), Letreiro.CREME)
		c.draw_string(UIStyle.font("slab"), bc + Vector2(-37, 17), "%d/4" % Game.tier, HORIZONTAL_ALIGNMENT_CENTER, 74, UIStyle.px(20), Letreiro.CREME))
	return c


# ---------------------------------------------------------------- map

## A stylised Rio: the bay, the ocean, the hills and each corridor district as a road,
## lit when it has work for you. Pick a district to jump to its job on the phone.
func _map_tab() -> void:
	var root := HBoxContainer.new()
	root.name = "Mapa"
	root.add_theme_constant_override("separation", 16)
	tabs.add_child(root)
	var counts := {}
	var first := {}
	for d: MissionDef in MissionDef.all() + MissionDef.landmarks():
		if (Game.playtest or d.tier == Game.tier) and Game.job_unlocked(d) and not d.id in Game.completed_jobs:
			counts[d.district] = int(counts.get(d.district, 0)) + 1
			if not first.has(d.district):
				first[d.district] = d.id
	var sel_d := ""
	var sd := MissionDef.load_id(selected_job) if selected_job != "" else null
	if sd:
		sel_d = sd.district
	var map := CityMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.counts = counts
	map.selected = sel_d
	root.add_child(map)
	var side := PanelContainer.new()
	side.custom_minimum_size.x = 300
	root.add_child(side)
	var ssc := ScrollContainer.new()
	ssc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ssc.follow_focus = true
	side.add_child(ssc)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 8)
	ssc.add_child(sv)
	sv.add_child(UIStyle.heading("Distritos", 18))
	for id in District.DISPLAY_NAMES:
		var n := int(counts.get(id, 0))
		var label := "%s\n%s" % [District.DISPLAY_NAMES[id], ("%d trampo%s" % [n, "" if n == 1 else "s"]) if n > 0 else "nada por agora"]
		var b := UIStyle.button(label, func():
			if first.has(id):
				selected_job = first[id]
				_tab_index = 0
				_rebuild(), n > 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 50
		sv.add_child(b)


func _select_job(id: String) -> void:
	if id == selected_job and Game.job_unlocked(MissionDef.load_id(id)):
		_start_job(id)          # pick the card you're on again = accept
		return
	selected_job = id
	_rebuild()


func _start_job(id: String) -> void:
	Game.current_job = id
	var def := MissionDef.load_id(id)
	var go := func(): load("res://ui/loading_card.gd").go_run(get_tree())
	# Story beat first: the chapter card on a chapter's first job, then the job's own scene.
	# Replays of a finished job skip it.
	if id in Game.completed_jobs:
		go.call()
		return
	var first_of_chapter := def.chapter != "" and not Game.completed_jobs.any(func(j): return MissionDef.load_id(j).chapter == def.chapter)
	# The roteiro (data/story): the chapter's card on its first job, then the job's own beats.
	var triggers := ["job_accept:" + id]
	if first_of_chapter:
		triggers.push_front("chapter:%d" % def.tier)
	if Story.has(triggers[-1], Story.SCREEN_KINDS) or (first_of_chapter and Story.has(triggers[0], Story.SCREEN_KINDS)):
		Story.play_many(triggers, self, go)
		return
	if def.intro_scene.is_empty() and def.chapter == "":
		go.call()
		return
	StoryScene.play(self, def.chapter if first_of_chapter else def.title, def.intro_scene, go)


func _avg_condition() -> float:
	var s := 0.0
	for k in Game.condition:
		s += Game.condition[k]
	return s / maxf(1.0, Game.condition.size())


# ---------------------------------------------------------------- garage

## The garage is the loadout screen (named-part garage, 2026-12-10): ui/loadout_panel.gd.
func _garage_tab() -> void:
	tabs.add_child(preload("res://ui/loadout_panel.gd").build())


## Plates, charms, mascots, decals and aero: cosmetic only, never stats.
func _visual_tab() -> void:
	var col := VanityPanel.column()
	col.name = "Visual"
	tabs.add_child(col)


# ---------------------------------------------------------------- junkyard

func _junkyard_tab() -> void:
	var vb := _scroll("Ferro-velho")
	# Named parts (2026-12-10): what's in the pátio, to sell. Fitting happens in the garage.
	var P := preload("res://core/parts.gd")
	vb.add_child(UIStyle.label("Seu pátio: peças guardadas", 20, UIStyle.AMBER))
	vb.add_child(UIStyle.wrap("Peça tirada de destroço e peça trocada esperam aqui. Monte na Garagem, ou venda pro ferro-velho.", 13, UIStyle.DIM, 520))
	if Game.stash.is_empty():
		vb.add_child(UIStyle.label("Nada no pátio. Destrua carros e passe por cima das caixas.", 15, UIStyle.DIM))
	for i in Game.stash.size():
		var e: Dictionary = Game.stash[i]
		var id := str(e.id)
		var d := P.def(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var sw := ColorRect.new()
		sw.color = P.brand_colour(id)
		sw.custom_minimum_size = Vector2(8, 22)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		var l := UIStyle.label("%s  ·  %s  ·  %s  ·  %d%%%s" % [P.SLOT_NAMES.get(str(d.slot), ""), P.name_of(id), P.grade_name(id), int(e.cond), "  ·  remendo" if e.get("r", false) else ""], 15)
		l.custom_minimum_size.x = 520
		row.add_child(l)
		var sig: bool = d.brand == "assinatura"
		var sb := UIStyle.button("Vender %s" % Game.money(P.sell_price(id, float(e.cond), bool(e.get("r", false)))), func(): Game.sell_stash(i), not sig)
		if sig:
			sb.tooltip_text = "Peça de assinatura não se vende."
		row.add_child(sb)
	if not Game.weapon_salvage.is_empty():
		vb.add_child(HSeparator.new())
		vb.add_child(UIStyle.label("Armas de destroço no pátio", 18, UIStyle.ORANGE))
		vb.add_child(UIStyle.wrap("Arma igual à sua tirada de um destroço: %d%% de desconto no próximo Mk, ou venda." % roundi(Game.SALVAGE_DISCOUNT * 100.0), 12, UIStyle.DIM, 520))
		for w in Game.weapon_salvage:
			var wrow := HBoxContainer.new()
			wrow.add_theme_constant_override("separation", 10)
			vb.add_child(wrow)
			var wl := UIStyle.label("%s × %d" % [ArsenalPanel._name(w), int(Game.weapon_salvage[w])], 15)
			wl.custom_minimum_size.x = 300
			wrow.add_child(wl)
			wrow.add_child(UIStyle.button("Vender %s" % Game.money(Game.weapon_salvage_value(w)), func(): Game.sell_weapon_salvage(w)))
	vb.add_child(HSeparator.new())
	vb.add_child(UIStyle.label("Carros na garagem", 20, UIStyle.AMBER))
	vb.add_child(UIStyle.wrap("Cada carro guarda o próprio estado e as próprias peças. Armas montadas passam pro carro que sair.", 13, UIStyle.DIM, 520))
	for c in Game.cars_owned:
		var info: Dictionary = Game.CARS.get(c, {})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var swatch := ColorRect.new()
		swatch.color = info.get("colour", Color.GRAY)
		swatch.custom_minimum_size = Vector2(22, 22)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 380
		row.add_child(col)
		col.add_child(UIStyle.label(Game.car_name(c), 17, UIStyle.GOOD if c == Game.current_car else UIStyle.TEXT))
		col.add_child(UIStyle.wrap(info.get("desc", ""), 13, UIStyle.DIM, 380))
		col.add_child(UIStyle.wrap(info.get("layout", ""), 12, UIStyle.AMBER, 380))
		if c == Game.current_car:
			row.add_child(UIStyle.label("na rua", 15, UIStyle.GOOD))
		else:
			row.add_child(UIStyle.button("Usar este", func(): Game.switch_car(c)))
	var sale := Game.cars_for_sale()
	if not sale.is_empty():
		vb.add_child(HSeparator.new())
		vb.add_child(UIStyle.label("À venda no pátio", 20, UIStyle.AMBER))
	for c in sale:
		var info: Dictionary = Game.CARS[c]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var swatch := ColorRect.new()
		swatch.color = info.colour
		swatch.custom_minimum_size = Vector2(22, 22)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 380
		row.add_child(col)
		col.add_child(UIStyle.label(info.name, 17))
		col.add_child(UIStyle.wrap(info.desc, 13, UIStyle.DIM, 380))
		col.add_child(UIStyle.wrap(info.get("layout", ""), 12, UIStyle.AMBER, 380))
		var need := int(info.get("tier", 1))
		if Game.tier < need:
			row.add_child(UIStyle.label("faixa %d" % need, 14, UIStyle.DIM))
		else:
			row.add_child(UIStyle.button("Comprar %s" % Game.money(Game.car_price(c)), func(): Game.buy_car(c), Game.cash >= Game.car_price(c)))


# ---------------------------------------------------------------- options

# ---------------------------------------------------------------- toca-fitas

## The car radio and the tape box: pick what plays (in the workshop too), put a tape in the
## deck, and buy tapes at the Discos do Largo stall next to the boteco.
func _extras_tab() -> void:
	var sc := _scroll("Passeios e extras")
	var p := ExtrasPanel.new()
	p.from_hub = true
	sc.add_child(p)


func _radio_tab() -> void:
	var vb := _scroll("Toca-fitas")
	vb.add_child(UIStyle.label("Rádio e toca-fitas", 24, UIStyle.ORANGE))
	var on := CarRadio.info()
	vb.add_child(UIStyle.label("Tocando agora: %s   %s" % [on.get("line1", "Trilha"), on.get("line2", "")], 16, UIStyle.AMBER))
	vb.add_child(UIStyle.wrap("No carro: %s passa pelo dial (Trilha, quatro estações, a fita, desligado) e %s pula a música da fita. No controle: %s." % [GameInput.key_name("radio_next"), GameInput.key_name("radio_skip"), ("toque em %s (segurar pula a música da fita)" % GameInput.pad_text(GameInput.button_name(GameInput.pad_button("pad_radio")))) if GameInput.pad_layout() == "moderno" else ("toque em %s (segurar desvira o carro)" % GameInput.pad_text(GameInput.button_name(GameInput.pad_button("radio_pad"))))], 14, UIStyle.DIM, 900))
	var dial := HFlowContainer.new()
	dial.add_theme_constant_override("h_separation", 8)
	vb.add_child(dial)
	for src in CarRadio.DIAL:
		var name: String = CarRadio.SOURCE_NAMES.get(src, "")
		if CarRadio.stations.has(src):
			var st: Dictionary = CarRadio.stations[src]
			name = "%s %s" % [st.name, st.freq]
		var b := UIStyle.button(("▶ " if CarRadio.source == src else "") + name, func(): CarRadio.set_source(src); _rebuild.call_deferred())
		dial.add_child(b)
	vb.add_child(HSeparator.new())
	vb.add_child(UIStyle.label("Suas fitas (%d)" % Game.tapes.size(), 18, UIStyle.AMBER))
	for tid in Game.tapes:
		var t: Dictionary = CarRadio.tapes.get(tid, {})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var in_deck: bool = CarRadio.current_tape() == tid
		row.add_child(UIStyle.label(("▶ " if in_deck else "   ") + "%s — %s (%d)" % [t.get("title", tid), t.get("artist", ""), int(t.get("year", 1974))], 16, UIStyle.TEXT))
		row.add_child(UIStyle.button("No toca-fitas" if in_deck else "Pôr no toca-fitas", func():
			CarRadio.put_tape(tid)
			CarRadio.set_source("fita")
			_rebuild.call_deferred(), not in_deck or CarRadio.source != "fita"))
		var songs := []
		for sid in t.get("songs", []):
			songs.append(CarRadio.man.get("meta", {}).get(sid, {}).get("title", sid))
		vb.add_child(UIStyle.label("      " + "  ·  ".join(songs), 13, UIStyle.DIM))
	vb.add_child(HSeparator.new())
	vb.add_child(UIStyle.label("Discos do Largo (a banca do lado do boteco)", 18, UIStyle.AMBER))
	var stock := CarRadio.shop_stock()
	if stock.is_empty():
		vb.add_child(UIStyle.wrap("“Por enquanto é só isso, Juca. Chega coisa nova quando o teu nome correr mais.” Tem fita que só aparece em porta-luvas de carro batido.", 15, UIStyle.TEXT, 800))
	for tid in stock:
		var t: Dictionary = CarRadio.tapes[tid]
		var price := int(t.get("price", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		row.add_child(UIStyle.label("%s — %s (%d)   %s" % [t.get("title", tid), t.get("artist", ""), int(t.get("year", 1974)), Game.money(price)], 16, UIStyle.TEXT))
		row.add_child(UIStyle.button("Comprar", func():
			if CarRadio.buy(tid):
				Sfx.ui("pickup", -6.0)
				CarRadio.put_tape(tid)
			_rebuild.call_deferred(), Game.cash >= price))
	vb.add_child(UIStyle.wrap("Músicas, bandas, estações e anúncios são todos inventados. As vozes dos locutores são provisórias.", 12, UIStyle.DIM, 900))


func _options_tab() -> void:
	var vb := _scroll("Opções")
	vb.add_child(preload("res://ui/campaign_panel.gd").new())
	vb.add_child(HSeparator.new())
	var op := OptionsPanel.new()
	op.career = true
	op.inner = true          # the hub's own tabs keep Q / E and LB / RB; Options tabs use Z / C, LT / RT
	vb.add_child(op)
	vb.add_child(HSeparator.new())
	vb.add_child(UIStyle.button("Pista de testes (física, Esc volta)", func(): get_tree().change_scene_to_file("res://render/game_root.tscn")))
	vb.add_child(UIStyle.button("Menu principal", func(): get_tree().change_scene_to_file("res://ui/main_menu.tscn")))
	vb.add_child(UIStyle.button("Sair do jogo", func(): get_tree().quit()))
