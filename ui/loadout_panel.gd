extends RefCounted
## The garage as a loadout screen (Named-Part Garage Plan v1, approved by Daniel 2026-12-10:
## https://claude.ai/artifact/51S73jv2w7iZjUH7ySWfdp). The real car on the ramp in the middle,
## the nine part slots down the left, the four hardpoints down the right, and under the car the
## parts you can put in the picked slot, a card for the one under the cursor and eight stat bars
## with a ghost of the change before you commit. Fitting is free; buying fits in the same press.
##
## Canon: pillar 3 / feel review D6 (every card shows a strength and a cost, the bars show the cost
## before you commit), Gun Art Bible (hardpoints, classes, Mk ladder unchanged; makes on top),
## Faixa UI kit (UIStyle), every list scrolls, pad and keyboard reach every button.
## The hub rebuilds on Game.changed; `sel` survives the rebuild.

const Parts := preload("res://core/parts.gd")
const StatBars := preload("res://ui/stat_bars.gd")
const CarPreview := preload("res://ui/car_preview.gd")

static var sel := "engine"           ## a Parts slot, "hp:<mount>", or "conserto"
static var _bars: Control
static var _card: VBoxContainer
static var _base := {}
static var _focus_key := ""

const PART_NAMES := {
	"engine": "Motor", "brakes": "Freios", "chassis": "Chassi",
	"tyre_fl": "Pneu diant. esq.", "tyre_fr": "Pneu diant. dir.", "tyre_rl": "Pneu tras. esq.", "tyre_rr": "Pneu tras. dir.",
	"susp_fl": "Suspensão diant. esq.", "susp_fr": "Suspensão diant. dir.", "susp_rl": "Suspensão tras. esq.", "susp_rr": "Suspensão tras. dir.",
	"armour_front": "Chapa frente", "armour_rear": "Chapa traseira", "armour_left": "Chapa esquerda",
	"armour_right": "Chapa direita", "armour_top": "Chapa teto",
}


static func build() -> Control:
	var root := HBoxContainer.new()
	root.name = "Garagem"
	root.add_theme_constant_override("separation", 14)
	root.add_child(_left())
	# Wide canvases (21:9 at 100% UI scale, or a smaller UI scale) give the part list its own column, so the
	# car, the bars and the list are all on screen with no scrolling (Daniel 2026-12-09: less scroll).
	var wide := _canvas_w() >= 1900.0
	root.add_child(_centre(wide))
	if wide:
		var c := _column(400.0)
		root.add_child(c[0])
		_browser(c[1])
	root.add_child(_right())
	return root


static func _canvas_w() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_visible_rect().size.x if tree and tree.root else 1280.0


static func _browser(vb: VBoxContainer) -> void:
	if sel in Parts.SLOTS:
		_part_browser(vb, sel)
	elif sel.begins_with("hp:"):
		_gun_browser(vb, sel.trim_prefix("hp:"))
	else:
		_repair(vb)


static func _column(w: float, expand := false) -> Array:
	var pc := PanelContainer.new()
	pc.custom_minimum_size.x = w
	if expand:
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	sc.add_child(vb)
	return [pc, vb]


static func _pick(key: String) -> void:
	sel = key
	Game.changed.emit()


## A slot or hardpoint row: a stripe in the fitted brand's colour and a two-line button.
static func _slot_row(vb: VBoxContainer, key: String, title: String, line: String, colour: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	var stripe := ColorRect.new()
	stripe.color = colour
	stripe.custom_minimum_size = Vector2(6, 46)
	row.add_child(stripe)
	var b := UIStyle.button("%s\n%s" % [title, line], func(): _pick(key))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", UIStyle.px(14))
	if sel == key:
		UIStyle.mark_chosen(b)
		b.call_deferred("grab_focus")
	row.add_child(b)


# ---------------------------------------------------------------- left: part slots

static func _left() -> Control:
	var c := _column(300.0)
	var vb: VBoxContainer = c[1]
	vb.add_child(UIStyle.label("Peças", 22, UIStyle.AMBER))
	for g in Parts.GROUPS:
		vb.add_child(UIStyle.label(str(g[0]).to_upper(), 12, UIStyle.DIM))
		for slot in g[1]:
			var id := Game.fitted_id(slot)
			var r: bool = Game.parts.get(slot, {}).get("r", false)
			_slot_row(vb, slot, Parts.SLOT_NAMES[slot], Parts.name_of(id) + (" (remendo)" if r else ""), Parts.brand_colour(id))
	vb.add_child(HSeparator.new())
	var cost := Game.repair_all_cost()
	_slot_row(vb, "conserto", "Conserto", "tudo em ordem" if cost <= 0 else "falta %s" % Game.money(cost), UIStyle.GOOD if cost <= 0 else UIStyle.ORANGE)
	return c[0]


# ---------------------------------------------------------------- centre: car, browser, card, bars

static func _centre(wide := false) -> Control:
	var c := _column(560.0, true)
	var vb: VBoxContainer = c[1]
	var info: Dictionary = Game.CARS.get(Game.current_car, {})
	vb.add_child(UIStyle.label("Na rampa: %s" % Game.car_name(), 22, UIStyle.GOOD))
	vb.add_child(UIStyle.wrap(str(info.get("layout", "")), 12, UIStyle.DIM, 520))
	if DisplayServer.get_name() != "headless":
		var pv: Control = CarPreview.new()
		pv.focus = sel if (sel in Parts.SLOTS or sel.begins_with("hp:")) else ""
		pv.custom_minimum_size = Vector2(520, 250)
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(pv)
	_bars = StatBars.new()
	_bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base = Game.loadout_stats()
	_bars.set_values(_base)
	vb.add_child(UIStyle.label("O QUE MUDA NO CARRO  ·  verde ganha, vermelho perde, antes de montar", 12, UIStyle.DIM))
	vb.add_child(_bars)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 2)
	vb.add_child(HSeparator.new())
	vb.add_child(_card)
	vb.add_child(HSeparator.new())
	if sel in Parts.SLOTS:
		_show_card(Game.fitted_id(sel), "montada")
	if not wide:
		_browser(vb)
	return c[0]


## Hover/focus preview: the card and the ghost bars for `over` (see Game.build_tuning).
static func _hover(b: Control, id: String, over: Dictionary, note: String) -> void:
	var show := func():
		if not is_instance_valid(_bars):
			return
		_focus_key = id
		_show_card(id, note)
		_bars.set_values(_base, Game.loadout_stats(over))
	var hide := func():
		if not is_instance_valid(_bars) or _focus_key != id:
			return
		_bars.set_values(_base)
	b.mouse_entered.connect(show)
	b.focus_entered.connect(show)
	b.mouse_exited.connect(hide)
	b.focus_exited.connect(hide)


static func _show_card(id: String, note := "") -> void:
	if not is_instance_valid(_card):
		return
	for ch in _card.get_children():
		ch.queue_free()
	var d := Parts.def(id)
	if d == null:
		return
	var br := Parts.brand(id)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_card.add_child(head)
	var sw := ColorRect.new()
	sw.color = br.colour
	sw.custom_minimum_size = Vector2(12, 22)
	head.add_child(sw)
	head.add_child(UIStyle.label("%s  ·  %s" % [d.name, Parts.grade_name(id)], 18, UIStyle.TEXT))
	if note != "":
		head.add_child(UIStyle.label(note, 13, UIStyle.DIM))
	_card.add_child(UIStyle.label("+ " + str(d.plus), 14, UIStyle.GOOD))
	_card.add_child(UIStyle.label("− " + str(d.minus), 14, UIStyle.BAD))
	var facts: Array = []
	if d.kg != 0.0:
		facts.append("%+d kg" % int(d.kg))
	if d.wear != 1.0 and d.kind == "car":
		facts.append("desgaste ×%.1f" % d.wear)
	facts.append(str(br.name))
	_card.add_child(UIStyle.label("  ·  ".join(facts), 12, UIStyle.DIM))
	if str(d.desc) != "":
		_card.add_child(UIStyle.wrap(str(d.desc), 12, UIStyle.DIM, 520))


static func _list_button(vb: VBoxContainer, text: String, cb: Callable, enabled: bool, id: String, over: Dictionary, note: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	var sw := ColorRect.new()
	sw.color = Parts.brand_colour(id)
	sw.custom_minimum_size = Vector2(5, 34)
	row.add_child(sw)
	var b := UIStyle.button(text, cb, enabled)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", UIStyle.px(14))
	if not enabled:
		b.focus_mode = Control.FOCUS_ALL          # a locked row still shows its card
	row.add_child(b)
	_hover(b, id, over, note)


static func _part_browser(vb: VBoxContainer, slot: String) -> void:
	vb.add_child(UIStyle.label("%s: escolha a peça" % Parts.SLOT_NAMES[slot], 18, UIStyle.AMBER))
	var any := false
	# Owned: in the pátio, free to fit.
	var owned: Array = []
	for i in Game.stash.size():
		var d := Parts.def(str(Game.stash[i].id))
		if d and d.kind == "car" and d.slot == slot:
			owned.append(i)
	if not owned.is_empty():
		any = true
		vb.add_child(UIStyle.label("NO SEU PÁTIO  ·  montar é grátis", 12, UIStyle.DIM))
		for i in owned:
			var e: Dictionary = Game.stash[i]
			var id := str(e.id)
			_list_button(vb, "%s  ·  %s  ·  %d%%%s" % [Parts.name_of(id), Parts.grade_name(id), int(e.cond), "  ·  remendo" if e.get("r", false) else ""],
				func(): Game.fit_from_stash(i), true, id, {slot: id}, "no pátio")
	# New, in the shop.
	var shop := Game.shop_parts(slot)
	if not shop.is_empty():
		any = true
		vb.add_child(UIStyle.label("LOJA DO FERRO-VELHO  ·  nova, monta na hora", 12, UIStyle.DIM))
		for id in shop:
			if id == Game.fitted_id(slot):
				continue
			var p := Game.part_price(id)
			var d := Parts.def(id)
			_list_button(vb, "%s  ·  %s  ·  %s%s" % [d.name, Parts.grade_name(id), Game.money(p), "  ·  muamba" if not d.shop else ""],
				func(): Game.buy_part(id), p <= Game.cash, id, {slot: id}, "nova")
	# Used stock.
	var used: Array = []
	for i in Game.yard.size():
		var d := Parts.def(str(Game.yard[i].id))
		if d and d.slot == slot:
			used.append(i)
	if not used.is_empty():
		any = true
		vb.add_child(UIStyle.label("USADAS NO FERRO-VELHO  ·  mudam depois de cada trampo", 12, UIStyle.DIM))
		for i in used:
			var e: Dictionary = Game.yard[i]
			var id := str(e.id)
			_list_button(vb, "%s  ·  %s  ·  %d%%  ·  %s%s" % [Parts.name_of(id), Parts.grade_name(id), int(e.cond), Game.money(int(e.price)), "  ·  remendo" if e.get("r", false) else ""],
				func(): Game.buy_yard(i), int(e.price) <= Game.cash, id, {slot: id}, "usada")
	# What else exists for this slot, and where it comes from.
	var later: Array = []
	for id in Parts.for_slot(slot):
		if id in shop or id == Game.fitted_id(slot) or Game.stash.any(func(e): return str(e.id) == id) or str(id).begins_with("fabrica_"):
			continue
		later.append(id)
	if not later.is_empty():
		vb.add_child(UIStyle.label("AINDA NÃO  ·  de onde vem", 12, UIStyle.DIM))
		for id in later:
			var d := Parts.def(id)
			var where := "pega ou chefão" if d.brand == "assinatura" else ("destroço de viatura" if d.brand == "intendencia" else
				("pátio e destroço" if int(d.grade) >= 4 else "na faixa %d" % int(d.faixa)))
			_list_button(vb, "%s  ·  %s  ·  %s" % [d.name, Parts.grade_name(id), where], func(): pass, false, id, {slot: id}, where)
	if not any:
		vb.add_child(UIStyle.wrap("Nada pra esta vaga ainda. Destrua carros e passe por cima das caixas.", 13, UIStyle.DIM, 370))


# ---------------------------------------------------------------- guns on a hardpoint

static func _gun_browser(vb: VBoxContainer, mount: String) -> void:
	var car := Game.current_car
	var cap := Arsenal.capacity(car, mount)
	var on := Arsenal.on_mount(Game.weapons_fitted, mount)
	vb.add_child(UIStyle.label("%s  ·  %d/%d  ·  até %s" % [Arsenal.MOUNT_NAMES[mount], on.size(), cap, Arsenal.CLASS_NAMES.get(Arsenal.max_class(car, mount), "")] if cap > 0
		else "%s  ·  este carro não leva" % Arsenal.MOUNT_NAMES[mount], 18, UIStyle.AMBER))
	for id in Arsenal.WEAPONS:
		if Arsenal.mount_of(id) != mount:
			continue
		ArsenalPanel._row(vb, id, cap)
		if not id in Game.weapons_owned:
			continue
		# Makes: the factory gun and two brand makes, each with a strength and a cost.
		var cur := Game.weapon_make(id)
		var mk_row := HFlowContainer.new()
		mk_row.add_theme_constant_override("h_separation", 6)
		vb.add_child(mk_row)
		mk_row.add_child(UIStyle.label("Marca:", 13, UIStyle.DIM))
		var fb := UIStyle.button("Fábrica" + ("  ✓" if cur == "" else ""), func(): Game.fit_make(id, ""), cur != "")
		mk_row.add_child(fb)
		for m in Parts.makes_for(id):
			var d := Parts.def(m)
			var txt: String
			var cb: Callable
			var ok := true
			if m in Game.makes_owned:
				txt = "%s%s" % [d.name, "  ✓" if cur == m else ""]
				cb = func(): Game.fit_make(id, m)
				ok = cur != m
			elif Game.make_on_sale(m):
				txt = "%s  ·  %s" % [d.name, Game.money(Game.make_price(m))]
				cb = func(): Game.buy_make(m)
				ok = Game.make_price(m) <= Game.cash
			else:
				txt = "%s  ·  %s" % [d.name, "destroço de viatura" if d.brand == "intendencia" else "faixa %d" % int(d.faixa)]
				cb = func(): pass
				ok = false
			var b := UIStyle.button(txt, cb, ok)
			b.focus_mode = Control.FOCUS_ALL
			b.add_theme_color_override("font_color", Parts.brand_colour(m).lightened(0.25))
			mk_row.add_child(b)
			_hover(b, m, {"make:" + id: m}, "marca")
		vb.add_child(HSeparator.new())
	if mount == "rear" and not Game.weapon_salvage.is_empty():
		vb.add_child(UIStyle.wrap("Armas de destroço no pátio: veja o Ferro-velho.", 12, UIStyle.DIM, 370))


# ---------------------------------------------------------------- repairs

static func _repair(vb: VBoxContainer) -> void:
	vb.add_child(UIStyle.label("Conserto", 20, UIStyle.AMBER))
	vb.add_child(UIStyle.wrap("A gambiarra depois de cada trampo deixa tudo em %d%%. O resto é Cr$ %s por ponto. Peça de corrida gasta mais rápido; peça Ferrabrás, mais devagar." % [int(Game.GAMBIARRA_FLOOR), str(snappedf(Game.REPAIR_PER_POINT * float(Game.campaign_value("conserto")), 0.5)).trim_suffix(".0")], 13, UIStyle.DIM, 370))
	var all_cost := Game.repair_all_cost()
	vb.add_child(UIStyle.button("Consertar tudo  (%s)" % Game.money(all_cost), func(): Game.repair_all(), all_cost > 0 and Game.cash > 0))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	vb.add_child(grid)
	for k in PART_NAMES:
		if not Game.condition.has(k):
			continue
		grid.add_child(UIStyle.label(PART_NAMES[k], 14))
		grid.add_child(UIStyle.bar(Game.condition[k], 160))
		var c := Game.repair_cost(k)
		var b := UIStyle.button(Game.money(c) if c > 0 else "ok", func(): Game.repair(k), c > 0 and c <= Game.cash)
		b.add_theme_font_size_override("font_size", 13)
		grid.add_child(b)


# ---------------------------------------------------------------- right: guns, payload, loadouts

static func _right() -> Control:
	var c := _column(320.0)
	var vb: VBoxContainer = c[1]
	var car := Game.current_car
	vb.add_child(UIStyle.label("Pontos de arma", 22, UIStyle.AMBER))
	var r := Arsenal.role(car)
	vb.add_child(UIStyle.label("Chassi: %s" % r, 14, UIStyle.YELLOW))
	vb.add_child(UIStyle.wrap(str(Arsenal.ROLE_LINES.get(r, "")), 12, UIStyle.DIM, 290))
	for mount in Arsenal.MOUNTS:
		var cap := Arsenal.capacity(car, mount)
		var on := Arsenal.on_mount(Game.weapons_fitted, mount)
		var names: Array = on.map(func(w):
			var mk := Game.weapon_make(str(w))
			return "%s %s" % [Parts.name_of(mk) if mk != "" else ArsenalPanel._name(str(w)), Arsenal.mk_label(Game.weapon_level(str(w)))])
		var line := "não leva" if cap <= 0 else ("vazio" if names.is_empty() else " · ".join(names))
		var mk0 := Game.weapon_make(str(on[0])) if not on.is_empty() else ""
		_slot_row(vb, "hp:" + mount, Arsenal.MOUNT_NAMES[mount], line, Parts.brand_colour(mk0) if mk0 != "" else (UIStyle.DIM if on.is_empty() else UIStyle.YELLOW))
	var kg := Arsenal.load_kg(Game.weapons_fitted)
	var cap_kg := Arsenal.payload(car)
	vb.add_child(UIStyle.label("Carga das armas: %d / %d kg" % [int(kg), int(cap_kg)], 13, UIStyle.DIM))
	vb.add_child(UIStyle.bar(100.0 * kg / maxf(1.0, cap_kg), 290))
	var st := Game.reinforce_step()
	if not st.is_empty():
		if Game.playtest or Game.tier >= int(st[0]):
			var rp := Game.reinforce_price()
			var b := UIStyle.button("Reforço de chassi: %s" % Game.money(rp), func(): Game.buy_reinforce(), rp <= Game.cash)
			b.tooltip_text = "+%d kg de carga, +%d kg no carro" % [int(st[2]), int(st[4])]
			vb.add_child(b)
		else:
			vb.add_child(UIStyle.label("Reforço de chassi na faixa %d" % int(st[0]), 12, UIStyle.DIM))
	vb.add_child(HSeparator.new())
	vb.add_child(UIStyle.label("Acertos salvos", 18, UIStyle.AMBER))
	vb.add_child(UIStyle.wrap("Dois acertos por carro: peças, armas e marcas. Usar puxa as peças do pátio.", 12, UIStyle.DIM, 290))
	for i in 2:
		var lo := Game.loadout(i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vb.add_child(row)
		var nm := str(lo.get("name", ["Briga", "Corrida"][i]))
		var use := UIStyle.button("Usar %s" % nm, func(): Game.apply_loadout(i), not lo.is_empty())
		use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(use)
		row.add_child(UIStyle.button("Salvar", func(): Game.save_loadout(i, ["Briga", "Corrida"][i])))
	return c[0]
