class_name Debrief
extends Control
## After a run: what happened, what it paid, what was salvaged, what it cost.
## Settles the run into the campaign once (pay, reputation, salvage, tow, gambiarra, tier).

var _settled := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	var r: Dictionary = Game.last_result
	# Back at the oficina: the job is over. Only the score plays here; the car radio waits for the
	# hub (playtest 2026-12-10: "audio that stays playing after a mission is done").
	Sfx.end_scope()
	Sfx.set_state("debrief")
	CarRadio.suspend()
	Sfx.music("music_oficina", -8.0)
	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Back at the oficina: the shed with the car as it came home, a dark wash on the right for the sheet.
	if DisplayServer.get_name() != "headless" and not Game.quick_mode:
		var st: Control = OficinaCrew.backdrop("dusk", "low")
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(st)
	var wash := Control.new()
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.draw.connect(func():
		var sz := wash.size
		wash.draw_polygon(PackedVector2Array([Vector2(sz.x * 0.35, 0), sz * Vector2(1, 0), sz, Vector2(sz.x * 0.35, sz.y)]),
			PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0)])))
	wash.resized.connect(wash.queue_redraw)
	add_child(wash)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_theme_constant_override("margin_right", 48)
	add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	margin.add_child(outer)
	var row0 := HBoxContainer.new()
	row0.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(row0)
	var sp0 := Control.new()
	sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row0.add_child(sp0)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.panel_box(24))
	panel.custom_minimum_size = Vector2(600, 0)
	row0.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	panel.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	if r.is_empty():
		vb.add_child(UIStyle.label("Nenhum trampo pra acertar.", 20))
		var bb := UIStyle.button("Voltar pra oficina", _back)
		vb.add_child(bb)
		bb.grab_focus.call_deferred()
		return
	var def := MissionDef.load_id(r.job)
	var cash0 := Game.cash
	var tier0 := Game.tier
	var rep0 := Game.reputation
	var cond_before := _avg()
	var extras_before := Extras.unlocked_ids()
	var rides_before := Extras.RIDES.filter(func(d): return Extras.ride_open(d))
	Game.settle_run(r)
	var extras_new := Extras.unlocked_ids().filter(func(i): return not i in extras_before)
	var rides_new := Extras.RIDES.filter(func(d): return Extras.ride_open(d) and not d in rides_before)
	_settled = true
	Game.last_result = {}
	# Verdict: big italic decal, the job and what happened under it.
	var verdict: String = ({"timed": "ENTREGUE", "escort": "ENTREGUE", "pega": "VENCEU", "getaway": "ESCAPOU"}.get(def.type, "TRAMPO FEITO")) if r.success else "DEU RUIM"
	vb.add_child(UIStyle.title(verdict, 46, UIStyle.YELLOW if r.success else UIStyle.BAD))
	vb.add_child(UIStyle.label(def.title, 18, UIStyle.TEXT))
	vb.add_child(UIStyle.wrap(r.reason, 16, UIStyle.DIM, 540))
	# Money, line by line; costs in red. TOTAL is what the cash actually moved.
	var lines := []
	if r.success:
		lines.append(["Pagamento", Game.money(Game.job_pay(def)), true])
		var wb := int(r.get("weather_bonus", 0))
		var other := int(r.bonus) - wb
		if other > 0:
			lines.append(["Bônus (escoltas, tempo)", Game.money(other), true])
		if wb > 0:
			lines.append(["Adicional de %s" % Weather.label(r.get("weather", "rain")).to_lower(), Game.money(wb), true])
	if r.scrap_cash > 0:
		lines.append(["Sucata vendida na hora", Game.money(r.scrap_cash), true])
	if int(r.get("takedown_cash", 0)) > 0:
		lines.append(["Dançaram ×%d" % int(r.get("takedowns", 0)), Game.money(int(r.takedown_cash)), true])
	if r.totalled:
		lines.append(["Guincho", "- " + Game.money(Game.tow_fee()), false])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(_gap(6))
	vb.add_child(grid)
	for l in lines:
		var ll := UIStyle.label(l[0], 17, UIStyle.TEXT)
		ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(ll)
		var lv := UIStyle.label(l[1], 18, UIStyle.TEXT if l[2] else UIStyle.BAD)
		lv.add_theme_font_override("font", UIStyle.font("head"))
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(lv)
	var st2 := UIStyle.stripes(10, 6)
	st2.size_flags_horizontal = Control.SIZE_FILL
	vb.add_child(st2)
	var tot := HBoxContainer.new()
	vb.add_child(tot)
	var tl := UIStyle.label("TOTAL", 22, UIStyle.TEXT)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(tl)
	var delta := Game.cash - cash0
	var tv := Label.new()
	tv.text = ("- " if delta < 0 else "") + Game.money(absi(delta))
	tv.add_theme_font_override("font", UIStyle.font("display"))
	tv.add_theme_font_size_override("font_size", UIStyle.px(34))
	tv.add_theme_color_override("font_color", UIStyle.YELLOW if delta >= 0 else UIStyle.BAD)
	tot.add_child(tv)
	vb.add_child(UIStyle.label("Caixa agora: %s" % Game.money(Game.cash), 14, UIStyle.DIM))
	# What came home: parts, weapons, reputation, unlocks.
	var got := GridContainer.new()
	got.columns = 2
	got.add_theme_constant_override("h_separation", 40)
	got.add_theme_constant_override("v_separation", 8)
	vb.add_child(_gap(4))
	vb.add_child(got)
	for s2 in r.salvage:
		# Named parts (2026-12-10): each one in its brand's colour, with the shape it came off in.
		var e := Game.salvage_entry(s2)
		var sig: bool = Game.Parts.def(str(e.id)) != null and Game.Parts.def(str(e.id)).brand == "assinatura"
		_stat(got, "PEÇA DE ASSINATURA" if sig else "PEÇA DA SUCATA", "%s · %s%s · %d%%" % [Game.Parts.name_of(str(e.id)),
			Game.Parts.grade_name(str(e.id)), " · remendo" if e.r else "", int(e.cond)], Game.Parts.brand_colour(str(e.id)))
	for w in r.get("salvage_weapons", []):
		if Game.Parts.has(str(w)):
			_stat(got, "MARCA DE ARMA", Game.Parts.name_of(str(w)), Game.Parts.brand_colour(str(w)))
		else:
			_stat(got, "ARMA DO DESTROÇO", WeaponSystem.SPECS[w].name, UIStyle.YELLOW)
	if r.success and def.type == "pega" and Game.Parts.SIGNATURE_BY_CAR.has(def.pink_slip):
		var sid: String = Game.Parts.SIGNATURE_BY_CAR[def.pink_slip]
		_stat(got, "PEÇA DE ASSINATURA", Game.Parts.name_of(sid), Game.Parts.brand_colour(sid))
	if r.success and def.reputation > 0:
		_stat(got, "REPUTAÇÃO", "+%d  →  %d" % [Game.reputation - rep0, Game.reputation], UIStyle.TEXT)
	for d in rides_new:
		_stat(got, "PASSEIO LIBERADO", District.DISPLAY_NAMES.get(d, d), UIStyle.GOOD)
	for id in extras_new:
		_stat(got, "EXTRA LIBERADO", Extras.item(id).get("title", id), UIStyle.GOOD)
	# The run in numbers.
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 34)
	vb.add_child(_gap(4))
	vb.add_child(stats)
	_stat(stats, "TEMPO", "%d:%02d" % [int(r.time) / 60, int(r.time) % 60])
	if r.get("accuracy", 0.0) > 0.0:
		_stat(stats, "PONTARIA", "%d%%" % int(r.accuracy * 100.0))
	_stat(stats, "ABATES", str(r.kills))
	if int(r.get("crits", 0)) > 0:
		_stat(stats, "CRÍTICOS", str(int(r.crits)))
	if int(r.get("near_misses", 0)) > 0:
		_stat(stats, "RASPÕES", str(int(r.near_misses)))
	if int(r.get("best_chain", 0)) > 1:
		_stat(stats, "SEQUÊNCIA", "×%d" % int(r.best_chain))
	_stat(stats, "CARRO", "%d%%" % int(_avg()))
	vb.add_child(UIStyle.label("A gambiarra grátis deixou tudo em pelo menos %d%%." % int(Game.GAMBIARRA_FLOOR), 14, UIStyle.DIM))
	if cond_before < Game.GAMBIARRA_FLOOR and r.totalled:
		vb.add_child(UIStyle.label("O carro voltou no guincho.", 15, UIStyle.BAD))
	if Game.tier > tier0:
		vb.add_child(_note("SUBIU DE FAIXA: agora é a faixa %d. O ferro-velho tem peças melhores." % Game.tier))
	if def.pink_slip != "" and r.success:
		vb.add_child(_note("O documento do %s é seu. Troque de carro no ferro-velho." % Game.car_name(def.pink_slip)))
	if Game.quick_mode:
		vb.add_child(UIStyle.label("Trampo avulso: nada foi salvo.", 15, UIStyle.DIM))
	elif def.final and r.success:
		vb.add_child(UIStyle.heading("O Major caiu", 26, UIStyle.YELLOW))
		vb.add_child(UIStyle.wrap("Os documentos saíram no jornal, o cofre virou sucata e o fastback preto está no seu ferro-velho. " +
			"O Rio de 1974 tem um novo nome no asfalto. A oficina continua aberta: os trampos seguem no telefone.", 16, UIStyle.TEXT, 540))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(_gap(6))
	vb.add_child(row)
	var b := UIStyle.button("Voltar pro menu" if Game.quick_mode else "Pra oficina", _back, true, 200)
	b.custom_minimum_size.y = 44
	row.add_child(b)
	# Retry straight away (a failed job, or a pega you want to win cleaner). Career replays of a
	# finished job pay again only if it isn't done yet; the story scene is skipped.
	var job_id: String = r.job
	var retry := UIStyle.button("Tentar de novo", func(): _retry(job_id), not (def.type == "pega" and r.success and not Game.quick_mode), 170)
	retry.custom_minimum_size.y = 44
	row.add_child(retry)
	var rp := UIStyle.button("Ver replay", func(): get_tree().change_scene_to_file("res://mission/replay.tscn"), not ReplayLog.last.is_empty(), 150)
	rp.custom_minimum_size.y = 44
	row.add_child(rp)
	var foot := HBoxContainer.new()
	outer.add_child(foot)
	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fsp)
	foot.add_child(UIStyle.prompts([["move", "Navegar"], ["ui_accept", "Escolher"]], 14))
	b.grab_focus()
	# The story's answer to the job, before the numbers: the roteiro (data/story) first, the
	# MissionDef's own outro when it has nothing. Landmark jobs, pegas and the finale also make
	# the paper (the Dossiê layer): "A Notícia" with the receipt clipped to it.
	if not Game.quick_mode:
		var trig := ("job_won:" if r.success else "job_lost:") + str(r.job)
		var paper := func():
			if r.success and UIStyle.story_dossie() and (def.landmark != "" or def.pink_slip != "" or def.final):
				Newspaper.show_over(self, def, r, lines, delta, func(): b.grab_focus())
			else:
				b.grab_focus()
		if Story.has(trig, Story.SCREEN_KINDS):
			Story.play(trig, self, paper)
		elif r.success and not def.outro_scene.is_empty():
			StoryScene.play(self, "", def.outro_scene, paper)
		else:
			paper.call()


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


## A caption over a value (the debrief's small facts).
func _stat(parent: Control, cap: String, val: String, col := UIStyle.TEXT) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.add_child(UIStyle.label(cap, 13, UIStyle.DIM))
	var l := UIStyle.label(val, 20, col)
	l.add_theme_font_override("font", UIStyle.font("head"))
	v.add_child(l)
	parent.add_child(v)


func _note(text: String) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UIStyle.YELLOW, 0.12)
	sb.border_color = UIStyle.YELLOW
	sb.border_width_left = 4
	sb.set_content_margin_all(8)
	sb.content_margin_left = 14
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(UIStyle.wrap(text, 16, UIStyle.TEXT, 520))
	return p


func _avg() -> float:
	var s := 0.0
	for k in Game.condition:
		s += Game.condition[k]
	return s / maxf(1.0, Game.condition.size())


func _retry(job_id: String) -> void:
	if Game.quick_mode:
		Game.start_quick(job_id)
	else:
		Game.current_job = job_id
	load("res://ui/loading_card.gd").go_run(get_tree())


func _back() -> void:
	if Game.quick_mode:
		Game.quick_mode = false
		Game.save_path = Game.slot_path(Game.slot)
		Game.reset_new_game()
		Game.load_game()
		get_tree().change_scene_to_file("res://ui/main_menu.tscn")
		return
	get_tree().change_scene_to_file("res://ui/hub.tscn")
