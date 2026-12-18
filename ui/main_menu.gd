class_name MainMenu
extends Control
## Title screen: Continuar, Carreira (three save slots), Trampo avulso (any job, loaner build,
## nothing saved), Opções, Créditos, Sair. 70s Rio look: tobacco panels, amber type, a sunset
## band behind the logo.

var _page: VBoxContainer
var _title_t := 0.0


const TITLE_BG := "res://art/ui/title_bg.jpg"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	Game.quick_mode = false
	Game.playtest = false
	Sfx.end_scope()
	Sfx.set_state("menu")
	Story.play_music("menu", -12.0)    # -12 with the Music bus trim of +4 (mix 2026-12-09)
	CarRadio.suspend()       # the title plays its own theme; the hub and the car resume the radio
	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Night on the avenue behind the logo (a game frame rendered at 3440x1440, cover-fit).
	if ResourceLoader.exists(TITLE_BG):
		var tr := TextureRect.new()
		tr.texture = load(TITLE_BG)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
	var shade := _Shade.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)
	outer.add_child(_Logo.new())
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 40)
	outer.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	left.alignment = BoxContainer.ALIGNMENT_END
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	# Letreiro: the menu is a post of enamel direction signs; the post stands behind them.
	left.draw.connect(func():
		var px := 30.0
		left.draw_rect(Rect2(px - 7, 0, 14, left.size.y + 40), Letreiro.CROMO.darkened(0.45))
		left.draw_rect(Rect2(px - 7, 0, 5, left.size.y + 40), Letreiro.CROMO.darkened(0.1))
		for c in left.get_children():
			if c is Control:
				var cy: float = (c as Control).position.y + (c as Control).size.y * 0.5
				left.draw_rect(Rect2(px - 10, cy - 4, 20, 8), Letreiro.CROMO.darkened(0.3)))
	var last := int(Game.settings.get("last_slot", 0))
	var cont: bool = last > 0 and Game.slot_summary(last).get("exists", false)
	var bc := _menu_button("Continuar" + ((" · carreira %d" % last) if cont else ""), func(): _open_slot(last, false), cont)
	left.add_child(bc)
	var bcar := _menu_button("Carreira", _slots_page)
	left.add_child(bcar)
	left.add_child(_menu_button("Trampo avulso", _quick_page))
	left.add_child(_menu_button("Passeios e extras", _extras_page))
	left.add_child(_menu_button("Opções", _options_page))
	left.add_child(_menu_button("Créditos", _credits_page))
	left.add_child(_menu_button("Sair", func(): get_tree().quit()))
	# The page on the right: a Faixa panel with the intro, or the page a menu item opened.
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIStyle.panel_box(22))
	_panel.custom_minimum_size.x = 820      # capped: on ultrawide the street shows on the right
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	_panel.add_child(sc)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 10)
	sc.add_child(_page)
	var foot := HBoxContainer.new()
	outer.add_child(foot)
	foot.add_child(UIStyle.label("v0.9 dev · build pessoal", 12, UIStyle.DIM))
	if Game.is_embedded():
		# The editor's Game tab owns this window: resolution, fullscreen and the window size
		# can't be set from here. Say so plainly instead of letting the options look broken.
		var em := UIStyle.label("   ·   Rodando DENTRO do editor: tela e resolução são do editor. Para 3440×1440 de verdade: aba Game, menu ⋮, desmarque \"Embed Game on Next Play\" (ou rode o .exe).", 13, UIStyle.ORANGE)
		foot.add_child(em)
	# CrashGuard: one plain line after a crash, with where the report is (launch review Phase 0).
	var crash_note: String = CrashGuard.pending_notice()
	if crash_note != "":
		var cn := UIStyle.label("   ·   " + crash_note, 13, UIStyle.ORANGE)
		cn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(cn)
	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fsp)
	foot.add_child(UIStyle.prompts([["ui_accept", "Confirmar"], ["ui_cancel", "Voltar"]], 14))
	if cont:
		bc.grab_focus.call_deferred()
	else:
		bcar.grab_focus.call_deferred()
	_intro_page()
	# Back from a UI style switch made on the Options page: land on Options again.
	if UIStyle.reopen_page == "options":
		UIStyle.reopen_page = ""
		_options_page()


var _panel: PanelContainer


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _panel and _page.get_child_count() > 0 and not _on_intro:
		_intro_page()
		get_viewport().set_input_as_handled()


var _on_intro := false


## A menu item is an enamel direction sign (Letreiro): blue enamel, cream border and letters,
## pointing right; the one under the cursor or pad turns Amarelo Placa with ink letters.
func _menu_button(text: String, cb: Callable, enabled := true) -> Button:
	var b := UIStyle.button(text.to_upper(), cb, enabled, 300)
	b.custom_minimum_size.y = 44
	b.add_theme_font_override("font", UIStyle.font("head"))
	b.add_theme_font_size_override("font_size", UIStyle.px(19))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 26
		e.content_margin_right = 30
		b.add_theme_stylebox_override(st, e)
	b.add_theme_color_override("font_color", Letreiro.CREME)
	b.add_theme_color_override("font_disabled_color", Color(Letreiro.CREME, 0.4))
	for st in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, Letreiro.TINTA)
	var sign := Control.new()
	sign.set_anchors_preset(Control.PRESET_FULL_RECT)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.show_behind_parent = true
	sign.draw.connect(func():
		var w := sign.size.x
		var h := sign.size.y
		var hot := enabled and (b.has_focus() or b.is_hovered())
		var col := UIStyle.YELLOW if hot else (Letreiro.AZUL_ESMALTE if enabled else Letreiro.AZUL_ESMALTE.darkened(0.5))
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w - h * 0.5, 0), Vector2(w, h * 0.5), Vector2(w - h * 0.5, h), Vector2(0, h)])
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(3, 4))
		sign.draw_colored_polygon(sh, Color(0, 0, 0, 0.45))
		sign.draw_colored_polygon(pts, col)
		var inset := PackedVector2Array([Vector2(4, 4), Vector2(w - h * 0.5 - 2, 4), Vector2(w - 6, h * 0.5), Vector2(w - h * 0.5 - 2, h - 4), Vector2(4, h - 4), Vector2(4, 4)])
		sign.draw_polyline(inset, Letreiro.TINTA if hot else Letreiro.CREME, 2.0, true)
		Letreiro.rivet(sign, Vector2(12, h * 0.5), 2.6, col))
	b.add_child(sign)
	for sig in [b.focus_entered, b.focus_exited, b.mouse_entered, b.mouse_exited]:
		sig.connect(sign.queue_redraw)
	return b


func _clear() -> void:
	_on_intro = false
	for c in _page.get_children():
		c.queue_free()


func _intro_page() -> void:
	_clear()
	_on_intro = true
	# Letreiro: the welcome is a poster pasted on the board (Abril Fatface headline in red).
	var poster := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Letreiro.PAPEL
	psb.set_content_margin_all(26)
	psb.shadow_color = Color(0, 0, 0, 0.45)
	psb.shadow_size = 6
	psb.shadow_offset = Vector2(3, 5)
	poster.add_theme_stylebox_override("panel", psb)
	poster.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_page.add_child(poster)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	poster.add_child(pv)
	var hl := UIStyle.label("Bem-vindo à oficina", 34, Letreiro.VERMELHO)
	hl.add_theme_font_override("font", UIStyle.font("paper"))
	pv.add_child(hl)
	pv.add_child(UIStyle.wrap("Você tem um fastback laranja, uma metralhadora no capô e um telefone na parede. " +
		"Cada trampo paga em cruzeiros e em peças. Cada faixa fecha com um pega valendo o documento do carro. " +
		"No fim da quarta faixa, o Major espera no Aterro.", 17, Letreiro.TINTA, 560))
	pv.add_child(UIStyle.wrap("Comece uma carreira em \"Carreira\", ou jogue qualquer trampo já liberado em \"Trampo avulso\".", 15, Color(0.32, 0.27, 0.22), 560))


# ---------------------------------------------------------------- career slots

func _slots_page() -> void:
	_clear()
	_page.add_child(UIStyle.heading("Carreira", 22))
	for n in range(1, Game.SLOT_COUNT + 1):
		var info := Game.slot_summary(n)
		var box := PanelContainer.new()
		_page.add_child(box)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		box.add_child(hb)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		vb.add_child(UIStyle.label("Carreira %d" % n, 20, UIStyle.YELLOW))
		if info.exists:
			var status := "Major derrotado!" if info.done else "Faixa %d de 4" % info.tier
			vb.add_child(UIStyle.label("%s  ·  Dia %d  ·  %s" % [status, info.day, Game.money(info.cash)], 16))
			vb.add_child(UIStyle.label("%s  ·  %d trampos feitos" % [Game.car_name(info.car), info.jobs], 14, UIStyle.DIM))
			hb.add_child(UIStyle.button("Jogar", func(): _open_slot(n, false), true, 110))
			hb.add_child(UIStyle.button("Apagar", func(): _confirm_delete(n), true, 110))
		else:
			vb.add_child(UIStyle.label("Vazia", 16, UIStyle.DIM))
			hb.add_child(UIStyle.button("Nova carreira", func(): _open_slot(n, true), true, 160))
	# Playtest: its own save, everything open in any order, money for every upgrade.
	var pbox := PanelContainer.new()
	_page.add_child(pbox)
	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 14)
	pbox.add_child(phb)
	var pvb := VBoxContainer.new()
	pvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phb.add_child(pvb)
	pvb.add_child(UIStyle.label("Playtest (tudo liberado)", 20, UIStyle.ORANGE))
	pvb.add_child(UIStyle.wrap("Todos os trampos, pegas, o helicóptero e o final, em qualquer ordem. Todos os carros, armas e fitas, e dinheiro pra comprar tudo. Save separado: não mexe nas carreiras.", 14, UIStyle.DIM, 420))
	if Game.playtest_exists():
		phb.add_child(UIStyle.button("Jogar", func(): _open_playtest(false), true, 110))
		phb.add_child(UIStyle.button("Recomeçar", func(): _open_playtest(true), true, 130))
	else:
		phb.add_child(UIStyle.button("Começar", func(): _open_playtest(true), true, 130))


func _open_playtest(fresh: bool) -> void:
	Game.use_playtest(fresh)
	get_tree().change_scene_to_file("res://ui/hub.tscn")


func _open_slot(n: int, fresh: bool) -> void:
	Game.use_slot(n, fresh)
	var go := func(): get_tree().change_scene_to_file("res://ui/hub.tscn")
	if fresh:
		_campaign_page(n)
	else:
		go.call()


const _CampaignPanel := preload("res://ui/campaign_panel.gd")


## A new career: pick the campaign options first (Normal is chosen), then the cold open.
func _campaign_page(n: int) -> void:
	_clear()
	_page.add_child(UIStyle.heading("Carreira %d" % n, 22))
	var cp: _CampaignPanel = _CampaignPanel.new()   # by path: see game_state econ
	cp.start_button = "Começar a carreira"
	_page.add_child(cp)
	cp.done.connect(_begin_career)


func _begin_career() -> void:
	Game.save_game()
	# Cold open: straight into Chico's last night, in his built car. The career proper
	# (and the junkyard, broke, in the stripped car) starts when it ends.
	var start := func():
		Game.start_prologue()
		load("res://ui/loading_card.gd").go_run(get_tree())
	if Story.has("prologue", Story.SCREEN_KINDS):
		# Seamless: the cold open builds under the opening (behind its loading card) and the
		# last cut goes straight to the cockpit (Daniel 2026-12-09).
		Game.start_prologue()
		load("res://ui/loading_card.gd").want_held = "res://mission/run.tscn"
		Story.play("prologue", self, start)
	else:
		StoryScene.play(self, "Aterro do Flamengo, 1974", MissionDef.COLD_OPEN, start)


func _confirm_delete(n: int) -> void:
	var d := ConfirmationDialog.new()
	d.dialog_text = "Apagar a carreira %d? Não tem volta." % n
	d.ok_button_text = "Apagar"
	d.cancel_button_text = "Cancelar"
	d.confirmed.connect(func():
		Game.delete_slot(n)
		if int(Game.settings.get("last_slot", 0)) == n:
			Game.settings["last_slot"] = 0
			Game.save_settings()
		_slots_page())
	add_child(d)
	d.popup_centered()


# ---------------------------------------------------------------- quick job

## Any job whose tier some career has reached; the first tier is always open.
func _quick_page() -> void:
	_clear()
	_page.add_child(UIStyle.heading("Trampo avulso", 22))
	_page.add_child(UIStyle.wrap("Qualquer trampo, com o carro montado para a faixa dele. Nada é salvo: é só pra se divertir ou treinar.", 15, UIStyle.DIM, 560))
	var best := 1
	for n in range(1, Game.SLOT_COUNT + 1):
		var info := Game.slot_summary(n)
		if info.exists:
			best = maxi(best, 4 if info.done else int(info.tier))
	if Game.playtest_exists():
		best = 4
	var cur_tier := 0
	for d in MissionDef.all_with_extras():
		var extra := d.id in MissionDef.EXTRA_IDS
		var group := 99 if extra else d.tier
		if group != cur_tier:
			cur_tier = group
			if extra:
				_page.add_child(UIStyle.label("Trampos extras (fora da história)", 18, UIStyle.ORANGE))
			else:
				_page.add_child(UIStyle.label("Faixa %d%s" % [d.tier, "" if d.tier <= best else "  (chegue lá na carreira)"], 18, UIStyle.ORANGE if d.tier <= best else UIStyle.DIM))
		var kind: String = MissionDef.TYPE_NAMES.get(d.type, d.type)
		var b := UIStyle.button("%s  ·  %s" % [d.title, kind], func(): _start_quick(d.id), d.tier <= best, 520)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_page.add_child(b)


func _start_quick(id: String) -> void:
	Game.start_quick(id)
	load("res://ui/loading_card.gd").go_run(get_tree())


# ---------------------------------------------------------------- options, credits

func _extras_page() -> void:
	_clear()
	_page.add_child(ExtrasPanel.new())


func _options_page() -> void:
	_clear()
	_page.add_child(UIStyle.heading("Opções", 22))
	_page.add_child(OptionsPanel.new())


func _credits_page() -> void:
	_clear()
	_page.add_child(UIStyle.heading("Créditos", 22))
	# A 70s Brazilian film's credit roll (Daniel 2026-12-09: real film credits, not the joke ones),
	# then the third-party notices a Steam release has to carry (docs/COMPLIANCE.md, 2026-12-08).
	# The cast is invented: actor names for the characters, like a film's elenco.
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(600, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page.add_child(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	col.add_child(_credit_center("um filme de", 14, UIStyle.DIM))
	col.add_child(_credit_center("DANIEL MONASTERO", 22, UIStyle.TEXT))
	col.add_child(_credit_gap(14))
	col.add_child(_credit_center("BRASIL BLAST", 34, UIStyle.YELLOW, "display"))
	col.add_child(_credit_center("Rio de Janeiro, 1974", 15, UIStyle.DIM))
	col.add_child(_credit_gap(18))
	col.add_child(_credit_center("ELENCO", 16, UIStyle.DIM))
	var cast := [
		["Celso Varanda", "Chico e Juca Ventania"],
		["Dalva Moreno", "Lia Chave-de-Boca"],
		["Otávio Trindade", "Seu Dito"],
		["Teresa Amaral", "Sônia Faísca"],
		["Iolanda Prates", "Dona Zezé"],
		["Nelson Bastos", "Ademar do Caju"],
		["Ricardo Alencar", "Tião Cromado"],
		["Didi Ramalho", "Zé Agulha"],
		["Waldir Fontes", "Marcão Turbo"],
		["Wilson Grilo", "o Bigode"],
		["Edson Batuque", "Mestre Surdo"],
		["Almir Tavares", "Sargento Brasa"],
		["Rosa Viana", "Estela"],
		["Moacyr Brito", "Tonhão"],
		["Paulinho Sereno", "o jornaleiro"],
		["Cid Moraes", "a voz da Rádio PX"],
	]
	for c in cast:
		col.add_child(_cast_row(c[0], c[1]))
	col.add_child(_credit_gap(8))
	col.add_child(_credit_center("e", 14, UIStyle.DIM))
	col.add_child(_cast_row("Hugo Monteverde", "Major Sousa"))
	col.add_child(_credit_gap(18))
	col.add_child(_credit_center("escrito e dirigido por", 14, UIStyle.DIM))
	col.add_child(_credit_center("DANIEL MONASTERO", 24, UIStyle.TEXT))
	col.add_child(_credit_gap(10))
	col.add_child(_credit_center("Todos os personagens, carros e facções são inventados. A cidade é de verdade.", 13, UIStyle.DIM))
	col.add_child(_credit_gap(22))
	col.add_child(UIStyle.label("Sons, música e software de terceiros", 14, UIStyle.DIM))
	var pairs := [
		["Sons gravados", "Sonniss #GameAudioGDC Bundle (royalty-free)"],
		["Rotor do helicóptero", "Freesound #156906, Rmutt (CC0)"],
		["Instrumentos da trilha", "GeneralUser GS, de S. Christian Collins"],
		["Vozes do rádio (temporárias)", "Piper TTS, voz pt-BR \"edresson\" (CC BY 4.0)"],
		["Palmeiras", "Tropical Jungle Pack (Fab)"],
		["Fontes", "Racing Sans One, Saira Condensed, Courier Prime, Abril Fatface (SIL Open Font License 1.1) · Special Elite (Apache 2.0)"],
		["Motor", "Godot Engine 4 (MIT) · física Jolt (MIT)"],
	]
	for l in pairs:
		col.add_child(UIStyle.label(l[0], 14, UIStyle.DIM))
		col.add_child(UIStyle.wrap(l[1], 18, UIStyle.TEXT, 560))
	col.add_child(UIStyle.label("Licença do Godot Engine", 14, UIStyle.DIM))
	col.add_child(UIStyle.wrap(Engine.get_license_text(), 11, UIStyle.DIM, 560))
	col.add_child(UIStyle.wrap("As licenças completas das fontes estão em art/fonts/ dentro do jogo.", 11, UIStyle.DIM, 560))


func _credit_center(text: String, size: int, c: Color, face := "") -> Label:
	var l := UIStyle.wrap(text, size, c, 560)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if face != "":
		l.add_theme_font_override("font", UIStyle.font(face))
	return l


func _credit_gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	return g


## One elenco line, as on a 70s title card: actor right-aligned, dotted gap, character left-aligned.
func _cast_row(actor: String, role: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var a := UIStyle.label(actor.to_upper(), 17, UIStyle.TEXT)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_stretch_ratio = 1.0
	h.add_child(a)
	var r := UIStyle.label(role, 16, UIStyle.DIM)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_stretch_ratio = 1.0
	h.add_child(r)
	return h


## Darkens the left side under the menu so it reads over the street.
class _Shade extends Control:
	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.30))
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.55, 0), Vector2(w * 0.55, size.y), Vector2(0, size.y)]),
			PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.55)]))


## The logo: italic display type over the hero's triple stripe, with the place and year under it.
class _Logo extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(640, 128)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var f := UIStyle.font("logo")
		var fs := 84
		var tw := f.get_string_size("BRASIL BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := Vector2(40, 76)
		draw_string(f, base + Vector2(5, 5), "BRASIL BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.8))
		draw_string(f, base, "BRASIL BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.TEXT)
		var y := base.y + 14
		var x0 := 0.0
		var x1 := base.x + tw + 70
		for i in 3:
			var h := 7.0
			var yy := y + i * (h + 1)
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + 8, yy), Vector2(x1, yy), Vector2(x1 - 8, yy + h), Vector2(x0, yy + h)]), UIStyle.STRIPE[i])
		var sub := "RIO DE JANEIRO · 1974"
		var hf := UIStyle.font("head")
		var sw := hf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(hf, Vector2(base.x + tw * 0.5 - sw * 0.5, y + 46), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UIStyle.YELLOW)
