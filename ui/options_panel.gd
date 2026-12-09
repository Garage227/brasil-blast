class_name OptionsPanel
extends VBoxContainer
## Camera, volumes, mouse, display: shared by the main menu and the hub. Saves on change.


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build()



var career := false            ## shown under the campaign options (hub, pause in a career): no global difficulty row
var _listening := ""


func _listen(action: String) -> void:
	_listening = action
	for c in get_children():
		if c is GridContainer:
			for b in c.get_children():
				if b is Button and b.text == GameInput.key_name(action):
					b.text = "..."


var _listening_pad := ""


func _input(event: InputEvent) -> void:
	if _listening_pad != "":
		# Waiting for a pad button: Esc (keyboard) or Start cancels.
		if event is InputEventJoypadButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index != JOY_BUTTON_START:
				GameInput.rebind_pad(_listening_pad, event.button_index)
				Game.save_settings()
			_listening_pad = ""
			_build.call_deferred()
		elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_listening_pad = ""
			_build.call_deferred()
		elif event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	if _listening == "" or not (event is InputEventKey and event.pressed):
		return
	get_viewport().set_input_as_handled()
	if event.physical_keycode != KEY_ESCAPE:
		var keys: Dictionary = Game.settings.get("keys", {})
		keys[_listening] = int(event.physical_keycode)
		Game.settings["keys"] = keys
		GameInput.apply_bindings()
		Game.save_settings()
	_listening = ""
	_build.call_deferred()


## A row of buttons that sets one display setting, applies it and saves.
func _choice_row(parent: Control, key: String, options: Array, default: Variant = null) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	parent.add_child(row)
	for o in options:
		var cur: Variant = Game.settings.get(key, default)
		var on: bool
		if cur is Array and o[0] is Array:
			on = int(cur[0]) == int(o[0][0]) and int(cur[1]) == int(o[0][1])
		elif typeof(o[0]) == TYPE_INT:
			on = int(cur) == o[0]
		else:
			on = str(cur) == str(o[0])
		var b := UIStyle.button(o[1], func():
			Game.settings[key] = o[0]
			Game.apply_display()
			Game.save_settings()
			if key == "text_scale":
				_retheme()
			if key == "ui_style":
				UIStyle.apply_style()
				UIStyle.reopen_page = "options"
				_retheme()
				UIStyle.restyle_screens()
			_build.call_deferred())
		if on:
			UIStyle.mark_chosen(b)
		row.add_child(b)


## Screen resolution list, always shown: the monitor's own size first, then the
## common sizes (3440×1440 always listed). Full screen always runs at the
## monitor's size, so picking another size switches to a window of that size.
## Saved even inside the editor, where it applies on the next standalone launch.
func _resolution_row(parent: Control, screen: Vector2i, mode: String) -> void:
	var cur: Array = [screen.x, screen.y]
	if mode == "windowed":
		var ws: Variant = Game.settings.get("window_size", cur)
		if ws is Array and ws.size() == 2:
			cur = [int(ws[0]), int(ws[1])]
	var sizes: Array = [[screen.x, screen.y]]
	for s in Game.WINDOW_SIZES:
		var fits: bool = s[0] <= screen.x and s[1] <= screen.y
		if (s[0] != screen.x or s[1] != screen.y) and (fits or (s[0] == 3440 and s[1] == 1440)):
			sizes.append([s[0], s[1]])
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	parent.add_child(row)
	for s in sizes:
		var native: bool = s[0] == screen.x and s[1] == screen.y
		var text := "%d×%d" % [s[0], s[1]]
		if native:
			text += " (nativa)"
		var b := UIStyle.button(text, func():
			Game.settings["window_size"] = [s[0], s[1]]
			if not native:
				Game.settings["window_mode"] = "windowed"
			Game.apply_display()
			Game.save_settings()
			_build.call_deferred())
		if int(cur[0]) == s[0] and int(cur[1]) == s[1]:
			UIStyle.mark_chosen(b)
		row.add_child(b)


## A setting's caption inside a section.
func _sub(text: String) -> Label:
	var l := UIStyle.label(text, 16, UIStyle.YELLOW)
	l.add_theme_font_override("font", UIStyle.font("semi"))
	return l


func _section(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	add_child(gap)
	add_child(UIStyle.heading(text, 20))


## Text size changed: every open screen rebuilds its theme from UIStyle.
func _retheme() -> void:
	var n: Node = self
	while n:
		if n is Control and (n as Control).theme != null:
			(n as Control).theme = UIStyle.theme()
		n = n.get_parent()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var vb := self
	_section("Tela e resolução")
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var mode := str(Game.settings.get("window_mode", "borderless"))
	if Game.is_embedded():
		vb.add_child(UIStyle.wrap("Rodando dentro do editor (aba Game): o editor controla a janela. O que você escolher aqui fica salvo e vale quando o jogo roda solto: use \"Jogar Brasil Blast.bat\" na pasta do projeto, ou no menu ⋮ da aba Game desmarque \"Embed Game on Next Play\".", 14, UIStyle.ORANGE, 640))
	vb.add_child(_sub("Resolução da tela"))
	_resolution_row(vb, screen, mode)
	vb.add_child(UIStyle.label("Monitor: %d×%d. A imagem preenche qualquer formato (16:9, 21:9, 32:9); arraste a borda da janela para qualquer tamanho." % [screen.x, screen.y], 13, UIStyle.DIM))
	vb.add_child(_sub("Modo da janela"))
	_choice_row(vb, "window_mode", [["borderless", "Tela cheia sem borda"], ["fullscreen", "Tela cheia exclusiva"], ["windowed", "Janela"]], "borderless")
	vb.add_child(UIStyle.label("F11 alterna janela e tela cheia.", 13, UIStyle.DIM))
	vb.add_child(_sub("Escala da interface (menus, oficina e HUD; 100% se ajusta sozinha ao tamanho da janela)"))
	var ui_opts: Array = []
	for f in Game.UI_SCALES:
		ui_opts.append([f, "100% (auto)" if is_equal_approx(f, 1.0) else "%d%%" % roundi(f * 100.0)])
	_choice_row(vb, "ui_scale", ui_opts, 1.0)
	_section("Imagem e desempenho")
	vb.add_child(_sub("Escala 3D (abaixo de 100%, o mundo é desenhado menor e ampliado com FSR; para PCs mais lentos)"))
	_choice_row(vb, "render_scale", [[1.0, "100% (nativa)"], [0.85, "85%"], [0.7, "70%"], [0.5, "50%"]], 1.0)
	vb.add_child(_sub("Resolução dinâmica (segura 60 quadros por segundo: reduz a escala 3D só quando a placa de vídeo não dá conta)"))
	_choice_row(vb, "auto_res", [[true, "Ligada"], [false, "Desligada"]], true)
	vb.add_child(_sub("Pontilhado (textura de cor dos anos 90 sobre a imagem)"))
	_choice_row(vb, "dither_on", [[false, "Desligado"], [true, "Ligado"]], false)
	vb.add_child(_sub("Sincronia vertical (VSync)"))
	_choice_row(vb, "vsync", [[true, "Ligada (sem cortes na imagem)"], [false, "Desligada (menos atraso)"]], true)
	vb.add_child(_sub("Limite de quadros por segundo"))
	_choice_row(vb, "fps_cap", [[0, "Sem limite"], [30, "30"], [60, "60"], [120, "120"], [144, "144"]], 0)
	_section("Câmera")
	vb.add_child(_sub("Câmera padrão nos trampos (%s troca só durante o trampo)" % GameInput.key_name("camera_toggle")))
	var cam_row := HBoxContainer.new()
	vb.add_child(cam_row)
	var cur := 0 if Game.settings.camera == "cockpit" else 1 + int(Game.settings.get("chase_zoom", 0))
	for m in [[0, "Primeira pessoa"], [1, "Atrás, perto"], [2, "Atrás, médio"], [3, "Atrás, longe"]]:
		var b := UIStyle.button(m[1], func():
			Game.settings.camera = "cockpit" if m[0] == 0 else "chase"
			if m[0] > 0:
				Game.settings["chase_zoom"] = m[0] - 1
			Game.save_settings()
			_build.call_deferred())
		if cur == m[0]:
			UIStyle.mark_chosen(b)
		cam_row.add_child(b)
	vb.add_child(_sub("Câmera de trás"))
	_choice_row(vb, "cam_orbit", [[true, "Segue a mira"], [false, "Fixa atrás do carro"]])
	_section("Jogo")
	vb.add_child(_sub("Idioma"))
	_choice_row(vb, "language", [["pt_BR", "Português (BR)"], ["en", "English"], ["es", "Español"]])
	if not career:
		# In a career the campaign options above this panel decide (hub Opções, pause).
		vb.add_child(_sub("Dificuldade do trampo avulso e do passeio (mira e dano dos inimigos, ritmo dos rivais)"))
		_choice_row(vb, "difficulty", [["easy", "Fácil"], ["normal", "Normal"], ["hard", "Difícil"]])
	vb.add_child(_sub("Ajudas de direção (contra-esterço, tração na saída de curva)"))
	_choice_row(vb, "assists", [["easy", "Muitas"], ["standard", "Padrão"], ["pro", "Nenhuma"]])
	vb.add_child(_sub("Câmbio (%s alterna durante o trampo; marchas no %s / %s)" % [GameInput.key_name("gearbox_mode"), GameInput.key_name("shift_up"), GameInput.key_name("shift_down")]))
	_choice_row(vb, "gearbox", [["auto", "Automático"], ["manual", "Manual"]], "auto")
	vb.add_child(_sub("Sensação de impacto"))
	_choice_row(vb, "shake", [[0.0, "Câmera parada"], [0.5, "Tremor leve"], [1.0, "Tremor cheio"]])
	_choice_row(vb, "hitstop", [[true, "Pausa de impacto"], [false, "Sem pausa de impacto"]])
	_choice_row(vb, "cinema", [[true, "Câmera lenta nas batidas"], [false, "Sem câmera lenta"]])
	vb.add_child(_sub("Tempo nos trampos (chuva deixa a pista lisa e paga adicional)"))
	_choice_row(vb, "weather", [[true, "Clima variável: sol, nublado, chuva, temporal"], [false, "Sempre céu limpo"]])
	_section("Interface")
	vb.add_child(_sub("Estilo da interface (playtest: F10 troca em qualquer tela)"))
	_choice_row(vb, "ui_style", [["faixa_dossie", "Faixa + Dossiê"], ["faixa", "Faixa"], ["dossie", "Dossiê"]], "faixa_dossie")
	vb.add_child(_sub("Largura do HUD (em telas ultrawide)"))
	_choice_row(vb, "hud_width", [["16:9", "16:9 no centro"], ["21:9", "21:9"], ["full", "Tela inteira"]], "16:9")
	vb.add_child(_sub("Tamanho do texto"))
	_choice_row(vb, "text_scale", [[1.0, "Normal"], [1.15, "Grande"]], 1.0)
	vb.add_child(_sub("Desempenho na tela nos trampos (F3)"))
	_choice_row(vb, "show_perf", [[false, "Escondido"], [true, "Mostrar FPS e resolução"]], false)
	vb.add_child(_sub("Botões na tela"))
	_choice_row(vb, "pad_glyphs", [["auto", "Detectar controle"], ["xbox", "Xbox"], ["playstation", "PlayStation"], ["nintendo", "Nintendo"]])
	_section("Som")
	for vol in [["master_volume", "Volume geral", 1.0], ["music_volume", "Volume da música", 0.7], ["sfx_volume", "Volume dos efeitos", 0.9]]:
		vb.add_child(UIStyle.label("%s: %d%%" % [vol[1], roundi(float(Game.settings.get(vol[0], vol[2])) * 100)], 18, UIStyle.AMBER))
		var vs := HSlider.new()
		vs.min_value = 0.0
		vs.max_value = 1.0
		vs.step = 0.05
		vs.value = Game.settings.get(vol[0], vol[2])
		vs.custom_minimum_size.x = 300
		vs.value_changed.connect(func(v): Game.settings[vol[0]] = v; Sfx.apply_volumes())
		vs.drag_ended.connect(func(_c): Game.save_settings(); _build.call_deferred())
		vb.add_child(vs)
	_section("Controles")
	vb.add_child(_sub("Sensibilidade do mouse: %.2f" % Game.settings.mouse_sensitivity))
	var sl := HSlider.new()
	sl.min_value = 0.03
	sl.max_value = 0.4
	sl.step = 0.01
	sl.value = Game.settings.mouse_sensitivity
	sl.custom_minimum_size.x = 300
	sl.value_changed.connect(func(v): Game.settings.mouse_sensitivity = v)
	sl.drag_ended.connect(func(_c): Game.save_settings(); _build.call_deferred())
	vb.add_child(sl)
	vb.add_child(_sub("Teclas (clique e aperte a nova tecla; Esc cancela)"))
	var kg := GridContainer.new()
	kg.columns = 4
	kg.add_theme_constant_override("h_separation", 10)
	vb.add_child(kg)
	for a in GameInput.REBINDABLE:
		kg.add_child(UIStyle.label(GameInput.REBINDABLE[a], 14))
		var kb := UIStyle.button(GameInput.key_name(a), func(): _listen(a), true, 130)
		kg.add_child(kb)
	vb.add_child(UIStyle.button("Restaurar teclas padrão", func():
		Game.settings.erase("keys")
		GameInput.apply_bindings()
		Game.save_settings()
		_build.call_deferred()))
	_pad_section(vb)
	vb.add_child(_sub("Comandos (mostra o teclado ou o controle em uso)"))
	var ctl := GridContainer.new()
	ctl.columns = 3
	ctl.add_theme_constant_override("h_separation", 28)
	ctl.add_theme_constant_override("v_separation", 6)
	vb.add_child(ctl)
	for it in [["accelerate", "Acelera"], ["brake", "Freia / ré"], ["steer", "Esterça"], ["handbrake", "Freio de mão"],
			["aim", "Mira"], ["fire_primary", "Atira"], ["fire_secondary", "Traseira"], ["fire_heavy", "Pesada"],
			["weapon_swap", "Troca de arma"], ["boost", "Nitro"], ["camera_toggle", "Câmera"], ["mirror_toggle", "Retrovisor"],
			["look_left", "Olha à esquerda"], ["look_right", "Olha à direita"], ["look_back", "Olha pra trás"], ["pause", "Pausa"]]:
		ctl.add_child(UIStyle.prompts([it], 14))
	vb.add_child(UIStyle.label("R desvira o carro · F11 tela cheia · F3 desempenho", 14, UIStyle.DIM))


## Controller: layout preset, every pad action rebindable (press a button), rumble, invert aim.
func _pad_section(vb: Control) -> void:
	vb.add_child(_sub("Controle: esquema de botões"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	vb.add_child(row)
	for o in [["moderno", "Moderno (gatilhos dirigem, A/B/X atiram)"], ["classico", "Clássico (RB/LB atiram, A freio de mão)"]]:
		var b := UIStyle.button(o[1], func():
			Game.settings["pad_layout"] = o[0]
			GameInput.apply_pad_bindings()
			Game.save_settings()
			_build.call_deferred())
		if GameInput.pad_layout() == o[0]:
			UIStyle.mark_chosen(b)
		row.add_child(b)
	vb.add_child(_sub("Botões do controle (escolha e aperte o novo botão; Start ou Esc cancela)"))
	var pg := GridContainer.new()
	pg.columns = 4
	pg.add_theme_constant_override("h_separation", 10)
	vb.add_child(pg)
	var m := GameInput.pad_map()
	for a in GameInput.PAD_REBINDABLE:
		if not m.has(a):
			continue
		pg.add_child(UIStyle.label(GameInput.PAD_REBINDABLE[a], 14))
		var t := "aperte..." if _listening_pad == a else GameInput.pad_text(GameInput.button_name(int(m[a][0])))
		pg.add_child(UIStyle.button(t, func():
			_listening_pad = a
			_build.call_deferred(), true, 150))
	vb.add_child(UIStyle.wrap("Trocar um botão já usado troca os dois de lugar. Gatilhos: RT acelera, LT freia e dá ré; analógico esquerdo esterça, direito mira. Paletas traseiras (Elite, DualSense Edge, Steam Deck) repetem A, X, B e RB quando o controle as informa.", 13, UIStyle.DIM, 1100))
	vb.add_child(UIStyle.button("Restaurar botões do esquema", func():
		GameInput.reset_pad_binds()
		Game.save_settings()
		_build.call_deferred()))
	vb.add_child(_sub("Vibração do controle"))
	var cur := float(Game.settings.get("rumble_strength", 1.0)) if Game.settings.get("rumble", true) else 0.0
	var rr := HFlowContainer.new()
	rr.add_theme_constant_override("h_separation", 8)
	vb.add_child(rr)
	for o in [[0.0, "Sem vibração"], [0.35, "Fraca"], [0.7, "Média"], [1.0, "Forte"]]:
		var b := UIStyle.button(o[1], func():
			Game.settings["rumble"] = o[0] > 0.0
			Game.settings["rumble_strength"] = o[0] if o[0] > 0.0 else 1.0
			Game.save_settings()
			if o[0] > 0.0:
				Feel.rumble(0.3, 0.6, 0.25)
			_build.call_deferred())
		if absf(cur - o[0]) < 0.01:
			UIStyle.mark_chosen(b)
		rr.add_child(b)
	vb.add_child(_sub("Mira no analógico direito"))
	_choice_row(vb, "invert_aim", [[false, "Normal"], [true, "Invertida (cima = mira desce)"]], false)
