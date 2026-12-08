class_name ArsenalPanel
extends RefCounted
## Garage "Armas" block (Gun Art Bible v1, 2026-12-06): weapons grouped by hardpoint, with the
## shop tier, mount/store, the Mk II / Mk III step and stripped guns in the yard. The hub's
## garage tab calls ArsenalPanel.fill(vbox); Game.changed rebuilds the hub as before.


static func fill(uv: VBoxContainer) -> void:
	uv.add_child(UIStyle.label("Armas", 20, UIStyle.AMBER))
	var car := Game.current_car
	var r := Arsenal.role(car)
	uv.add_child(UIStyle.label("Chassi: %s" % r, 16, UIStyle.YELLOW))
	uv.add_child(UIStyle.wrap(str(Arsenal.ROLE_LINES.get(r, "")), 12, UIStyle.DIM, 300))
	var kg := Arsenal.load_kg(Game.weapons_fitted)
	var cap_kg := Arsenal.payload(car)
	var bar := ProgressBar.new()
	bar.max_value = cap_kg
	bar.value = kg
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(300, 10)
	uv.add_child(UIStyle.label("Carga: %d / %d kg  ·  cada 100 kg custa arrancada e curva" % [int(kg), int(cap_kg)], 13, UIStyle.DIM))
	uv.add_child(bar)
	# Chassis reinforcement: more payload (and at the second step one more rear slot), more weight.
	var st := Game.reinforce_step()
	var lv := int(Game.reinforce.get(car, 0))
	if st.is_empty():
		uv.add_child(UIStyle.label("Reforço de chassi: completo (%d/%d)" % [lv, Arsenal.REINFORCE.size()], 12, UIStyle.DIM))
	elif Game.playtest or Game.tier >= int(st[0]):
		var line := "+%d kg de carga%s, +%d kg no carro" % [int(st[2]), ", +1 vaga atrás" if int(st[3]) > 0 and Arsenal.capacity(car, "rear") > 0 else "", int(st[4])]
		var rp := Game.reinforce_price()
		var b := UIStyle.button("Reforço de chassi %d: %s" % [lv + 1, Game.money(rp)], func(): Game.buy_reinforce(), rp <= Game.cash)
		b.tooltip_text = line
		uv.add_child(b)
		uv.add_child(UIStyle.label(line, 11, UIStyle.DIM))
	else:
		uv.add_child(UIStyle.label("Reforço de chassi %d libera na faixa %d" % [lv + 1, int(st[0])], 12, UIStyle.DIM))
	uv.add_child(UIStyle.wrap("Cada ponto de fixação tem vagas e um tamanho máximo de arma (leve, média, pesada). Vaga cheia guarda a mais antiga; carga estourada também. Munição repõe de graça entre trampos.", 12, UIStyle.DIM, 300))
	for mount in Arsenal.MOUNTS:
		var cap := Arsenal.capacity(car, mount)
		var on := Arsenal.on_mount(Game.weapons_fitted, mount)
		var head := "%s  ·  %d/%d  ·  até %s" % [Arsenal.MOUNT_NAMES[mount], on.size(), cap, Arsenal.CLASS_NAMES.get(Arsenal.max_class(car, mount), "")] if cap > 0 else "%s  ·  este carro não leva" % Arsenal.MOUNT_NAMES[mount]
		uv.add_child(UIStyle.label(head, 17, UIStyle.YELLOW if cap > 0 else UIStyle.DIM))
		for id in Arsenal.WEAPONS:
			if Arsenal.mount_of(id) == mount:
				_row(uv, id, cap)
	# Stripped guns of kinds you already own.
	if not Game.weapon_salvage.is_empty():
		uv.add_child(UIStyle.label("Armas de destroço no pátio", 15, UIStyle.ORANGE))
		uv.add_child(UIStyle.wrap("Arma igual à sua tirada de um destroço: %d%% de desconto no próximo Mk, ou venda." % roundi(Game.SALVAGE_DISCOUNT * 100.0), 12, UIStyle.DIM, 300))
		for id in Game.weapon_salvage:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			uv.add_child(row)
			var l := UIStyle.label("%s × %d" % [_name(id), int(Game.weapon_salvage[id])], 14)
			l.custom_minimum_size.x = 260
			row.add_child(l)
			row.add_child(UIStyle.button("Vender %s" % Game.money(Game.weapon_salvage_value(id)), func(): Game.sell_weapon_salvage(id)))


static func _name(id: String) -> String:
	return str(Arsenal.NAMES.get(id, WeaponSystem.SPECS.get(id, {}).get("name", id)))


static func _row(uv: VBoxContainer, id: String, cap: int) -> void:
	var info: Dictionary = Arsenal.WEAPONS[id]
	var owned: bool = id in Game.weapons_owned
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	uv.add_child(row)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 220
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var lv := Game.weapon_level(id)
	var cls: String = Arsenal.CLASS_NAMES.get(Arsenal.weapon_class(id), "")
	var title := "%s  ·  %s  ·  %s  ·  %d kg" % [_name(id), Arsenal.mk_label(lv), cls, int(Game.WEAPON_MASS.get(id, 0.0))] if owned else "%s  ·  %s  ·  %d kg" % [_name(id), cls, int(Game.WEAPON_MASS.get(id, 0.0))]
	col.add_child(UIStyle.wrap(title, 15, UIStyle.TEXT, 220))
	col.add_child(UIStyle.wrap(str(info.desc), 12, UIStyle.DIM, 220))
	col.add_child(UIStyle.wrap("Teclado: %s · Controle: %s" % [GameInput.WEAPON_KEYS.get(id, ""), GameInput.pad_weapon_text(id, false)], 11, UIStyle.DIM, 220))
	var btns := VBoxContainer.new()
	row.add_child(btns)
	if owned:
		var why := Arsenal.refusal(Game.current_car, Game.weapons_fitted, id)
		if id in Game.weapons_fitted:
			btns.add_child(UIStyle.button("Montada", func(): Game.toggle_weapon(id)))
		elif why == "":
			btns.add_child(UIStyle.button("Montar", func(): Game.toggle_weapon(id)))
		elif cap > 0:
			btns.add_child(UIStyle.wrap(why, 12, UIStyle.DIM, 170))
		var step := Arsenal.mk_step(id, lv + 1)
		if step.is_empty():
			btns.add_child(UIStyle.label("Mk III: no máximo", 12, UIStyle.DIM))
		elif Game.mk_available(id):
			var p := Game.mk_price(id)
			var note := " (sucata)" if int(Game.weapon_salvage.get(id, 0)) > 0 else ""
			var b := UIStyle.button("%s %s%s" % [Arsenal.mk_label(lv + 1), Game.money(p), note], func(): Game.buy_mk(id), p <= Game.cash)
			b.tooltip_text = str(step[3])
			btns.add_child(b)
			btns.add_child(UIStyle.wrap(str(step[3]), 11, UIStyle.DIM, 170))
		else:
			btns.add_child(UIStyle.label("%s na faixa %d" % [Arsenal.mk_label(lv + 1), int(step[0])], 12, UIStyle.DIM))
	elif not Game.weapon_available(id):
		btns.add_child(UIStyle.label("libera na faixa %d" % int(info.tier), 13, UIStyle.DIM))
	else:
		btns.add_child(UIStyle.button("Comprar %s" % Game.money(Game.weapon_price(id)), func(): Game.buy_weapon(id), Game.weapon_price(id) <= Game.cash))
