class_name VanityPanel
extends RefCounted
## Garage "Visual" column (Gun Art Bible v1, 2026-12-06): plates, mirror charms, hood mascots,
## decals and aero for the car on the ramp. Locked items show what earns them. Looks only.


static func column() -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	fill(vb)
	return pc


static func fill(vb: VBoxContainer) -> void:
	var prog := Vanity.progress()
	vb.add_child(UIStyle.label("Visual", 20, UIStyle.AMBER))
	vb.add_child(UIStyle.wrap("Só aparência: não pesa nem muda a pilotagem. O que você conquista fica liberado em todas as carreiras; cada carro guarda o seu.", 12, UIStyle.DIM, 280))
	for kind in Vanity.KINDS:
		if kind in Vanity.HERO_ONLY and Game.current_car != "hero_coupe":
			continue
		var cur := Vanity.choice(kind)
		vb.add_child(UIStyle.label(Vanity.KIND_NAMES[kind], 16, UIStyle.YELLOW))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		vb.add_child(flow)
		for id in Vanity.items_of(kind):
			var open := Vanity.unlocked(id, prog)
			var b := UIStyle.button(str(Vanity.ITEMS[id].name) if open else "▪ " + str(Vanity.ITEMS[id].name), func(): Vanity.choose(kind, id), open)
			b.add_theme_font_size_override("font_size", 13)
			b.tooltip_text = Vanity.condition_text(id, prog)
			if id == cur:
				UIStyle.mark_chosen(b)
			flow.add_child(b)
		var locked := Vanity.items_of(kind).filter(func(i): return not Vanity.unlocked(i, prog))
		for id in locked.slice(0, 3):
			vb.add_child(UIStyle.label("▪ %s: %s" % [Vanity.ITEMS[id].name, Vanity.condition_text(id, prog)], 11, UIStyle.DIM))
		if locked.size() > 3:
			vb.add_child(UIStyle.label("… e mais %d" % (locked.size() - 3), 11, UIStyle.DIM))
		if kind == "plate" and Vanity.unlocked("plate_custom", prog):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			vb.add_child(row)
			var le := LineEdit.new()
			le.max_length = 7
			le.placeholder_text = "AB-1234"
			le.custom_minimum_size.x = 120
			var d: Dictionary = Game.vanity.get(Game.current_car, {})
			le.text = str(d.get("plate_text", ""))
			row.add_child(le)
			row.add_child(UIStyle.button("Emplacar", func(): Vanity.set_custom_plate(le.text)))
			row.add_child(UIStyle.label("duas letras e quatro números", 11, UIStyle.DIM))
