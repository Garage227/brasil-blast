class_name CampaignPanel
extends VBoxContainer
## Campaign options (Daniel 2026-12-07): damage taken and dealt, street money, repair prices and the
## enemies, each from easier to harder, with three presets. Shown when a career starts (main menu)
## and in the hub's Opções tab, where it can be changed at any time. Values live in Game.campaign.

signal done

const CAPTION_W := 240.0        ## caption column of the one-line option rows
var start_button := ""          ## non-empty: a "start" button at the bottom (the new-career page)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	add_child(UIStyle.heading("Ajustes da campanha", 20))
	add_child(UIStyle.wrap("Do mais fácil ao mais difícil. Dá pra mudar a qualquer hora na aba Opções da oficina; vale só pra esta carreira.", 14, UIStyle.DIM, 640))
	var pr := HFlowContainer.new()
	pr.add_theme_constant_override("h_separation", 8)
	add_child(pr)
	var cur := Game.campaign_preset()
	for p in Game.CAMPAIGN_PRESETS:
		var b := UIStyle.button(Game.CAMPAIGN_PRESET_NAMES[p], func():
			Game.set_campaign_preset(p)
			_build.call_deferred())
		if p == cur:
			UIStyle.mark_chosen(b)
		pr.add_child(b)
	if cur == "":
		pr.add_child(UIStyle.label("Personalizado", 15, UIStyle.ORANGE))
	# One line per option (UI scale pass 2026-12-09): caption + hint on the left, the steps on the
	# right, so the whole page fits the screen without scrolling.
	for key in Game.CAMPAIGN_OPTIONS:
		var o: Array = Game.CAMPAIGN_OPTIONS[key]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		add_child(line)
		var cap := VBoxContainer.new()
		cap.add_theme_constant_override("separation", 0)
		cap.custom_minimum_size.x = CAPTION_W
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(cap)
		var l := UIStyle.label(o[0], 16, UIStyle.YELLOW)
		l.add_theme_font_override("font", UIStyle.font("semi"))
		cap.add_child(l)
		cap.add_child(UIStyle.wrap(o[1], 12, UIStyle.DIM, CAPTION_W))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(row)
		var now: Variant = Game.campaign.get(key, Game.CAMPAIGN_PRESETS.normal[key])
		for step in o[2]:
			var b := UIStyle.button(step[1], func():
				Game.set_campaign(key, step[0])
				_build.call_deferred())
			if str(step[0]) == str(now):
				UIStyle.mark_chosen(b)
			row.add_child(b)
	if start_button != "":
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		add_child(gap)
		var go := UIStyle.button(start_button, func(): done.emit(), true, 320.0)
		add_child(go)
		go.grab_focus.call_deferred()
