extends Node
## Registers the input map in code so it stays readable and diffable.
## Keyboard and gamepad both drive; the mouse is reserved for weapon aim and never steers.

const KEYS := {
	"accelerate": [KEY_W, KEY_UP],
	"brake": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"handbrake": [KEY_SPACE],
	"camera_toggle": [KEY_C],
	"reset_car": [KEY_R],
	"telemetry_toggle": [KEY_F3],
	"tuning_panel": [KEY_F4],
	"car_state_cycle": [KEY_F6],
	"wet_toggle": [KEY_F7],
	"shift_up": [KEY_E],
	"shift_down": [KEY_Q],
	"gearbox_mode": [KEY_G],
	"look_back": [KEY_B],
	"look_left": [KEY_1],          ## cockpit glance (feel pass): hold to look out of the side window
	"look_right": [KEY_3],
	"time_of_day": [KEY_F9],
	"pause": [KEY_ESCAPE, KEY_P],
	"fire_secondary": [KEY_X],
	"fire_heavy": [KEY_F],
	"cycle_rear": [KEY_Z],
	"cycle_heavy": [KEY_V],
	"fullscreen": [KEY_F11],
	"mirror_toggle": [KEY_M],
	"boost": [KEY_SHIFT],
	"radio_next": [KEY_N],         ## car radio: next on the dial (core/car_radio.gd)
	"radio_skip": [KEY_K],         ## tape deck: next song
	"ui_style_cycle": [KEY_F10],   ## playtest: Faixa + Dossiê -> Faixa -> Dossiê (UIStyle, 2026-12-08)
	"bug_report": [KEY_F2],        ## anywhere: screenshot + log + game state to user://relatorios/ (F8 would stop the editor's run)
}

## How each weapon is fired on keyboard+mouse, for the HUD and the garage. The pad text is built
## from the live pad bindings (pad_weapon_text), so it follows the layout and any remap.
const WEAPON_KEYS := {
	"mg": "botão esquerdo do mouse", "ponto50": "botão esquerdo do mouse", "turret": "botão esquerdo do mouse (mira 360°)",
	"estrepes": "botão dir. do mouse ou X (troca com Z)", "mines": "botão direito do mouse ou X",
	"oil": "botão dir. do mouse ou X (troca com Z)", "smoke": "botão dir. do mouse ou X (troca com Z)",
	"cannon": "F ou botão do meio (troca com V)", "rockets": "F ou botão do meio (troca com V)",
}
const WEAPON_KEYS_SHORT := {"mg": "Mouse Esq.", "ponto50": "Mouse Esq.", "estrepes": "Mouse Dir. / X", "turret": "Mouse Esq.", "mines": "Mouse Dir. / X",
	"oil": "Mouse Dir. / X", "smoke": "Mouse Dir. / X", "cannon": "F / Meio", "rockets": "F / Meio"}
const WEAPON_GROUP := {"mg": "fire_primary", "ponto50": "fire_primary", "turret": "fire_primary", "estrepes": "fire_secondary",
	"mines": "fire_secondary", "oil": "fire_secondary", "smoke": "fire_secondary", "cannon": "fire_heavy", "rockets": "fire_heavy"}

## True after the last input came from a gamepad, so hints show the right buttons.
var using_pad := false

## Pad layouts (settings.pad_layout). Moderno is the default (Daniel, 2026-12-07; aimed guns moved
## to the bumpers 2026-12-10): triggers drive, RB fires the front guns and LB the heavy weapon, so
## both aimed weapons fire while the left thumb steers and the right thumb aims. A handbrake, X rear
## item, Y swaps weapons, B radio, D-pad camera/mirror/glances, RS look back, LS nitro, View: hold
## rights the car, tap repeats the objective. Back paddles (Elite, DualSense Edge, Deck grips; SDL
## order: right 1, left 1, right 2, left 2) copy A, X, Y and B so the right thumb can stay on the
## aim stick. Clássico is the layout before 2026-12-07.
## The first button of each action is the one the player can rebind (settings.pad_binds).
const PAD_LAYOUTS := {
	"moderno": {
		"fire_primary": [JOY_BUTTON_RIGHT_SHOULDER],
		"fire_heavy": [JOY_BUTTON_LEFT_SHOULDER],
		"handbrake": [JOY_BUTTON_A, JOY_BUTTON_PADDLE1],
		"fire_secondary": [JOY_BUTTON_X, JOY_BUTTON_PADDLE2],
		"weapon_swap": [JOY_BUTTON_Y, JOY_BUTTON_PADDLE3],
		"pad_radio": [JOY_BUTTON_B, JOY_BUTTON_PADDLE4],
		"boost": [JOY_BUTTON_LEFT_STICK],
		"look_back": [JOY_BUTTON_RIGHT_STICK],
		"camera_toggle": [JOY_BUTTON_DPAD_UP],
		"mirror_toggle": [JOY_BUTTON_DPAD_DOWN],
		"look_left": [JOY_BUTTON_DPAD_LEFT],
		"look_right": [JOY_BUTTON_DPAD_RIGHT],
		"pad_view": [JOY_BUTTON_BACK],
		"pause": [JOY_BUTTON_START],
	},
	"classico": {
		"handbrake": [JOY_BUTTON_A],
		"camera_toggle": [JOY_BUTTON_Y],
		"radio_pad": [JOY_BUTTON_BACK],   ## tap: next on the radio dial; hold 0.6 s: right the car (RunController)
		"shift_up": [JOY_BUTTON_DPAD_UP],
		"shift_down": [JOY_BUTTON_DPAD_DOWN],
		"fire_primary": [JOY_BUTTON_RIGHT_SHOULDER],
		"fire_secondary": [JOY_BUTTON_LEFT_SHOULDER],
		"pause": [JOY_BUTTON_START],
		"look_back": [JOY_BUTTON_X],
		"mirror_toggle": [JOY_BUTTON_RIGHT_STICK],
		"fire_heavy": [JOY_BUTTON_B],
		"cycle_rear": [JOY_BUTTON_DPAD_LEFT],
		"cycle_heavy": [JOY_BUTTON_DPAD_RIGHT],
		"boost": [JOY_BUTTON_LEFT_STICK],
	},
}

## Pad actions the player can rebind, in the order the Options page lists them (PT-BR).
const PAD_REBINDABLE := {"fire_primary": "Armas da frente", "fire_heavy": "Arma pesada", "fire_secondary": "Equip. traseiro",
	"weapon_swap": "Troca de arma (toque: pesada · segure: traseira)", "cycle_heavy": "Troca pesada", "cycle_rear": "Troca traseiro",
	"handbrake": "Freio de mão", "boost": "Nitro", "camera_toggle": "Câmera", "mirror_toggle": "Retrovisor",
	"look_left": "Olhar à esquerda", "look_right": "Olhar à direita", "look_back": "Olhar pra trás",
	"pad_radio": "Rádio (toque: estação · segure: música da fita)", "radio_pad": "Rádio (toque) · desvirar (segure)",
	"pad_view": "Objetivo (toque) · desvirar (segure)", "shift_up": "Marcha acima", "shift_down": "Marcha abaixo"}

## Buttons the menus keep for themselves; a rebind never takes them from Start.
const PAD_LOCKED := [JOY_BUTTON_START]


func pad_layout() -> String:
	var l := str(Game.settings.get("pad_layout", "moderno"))
	return l if PAD_LAYOUTS.has(l) else "moderno"


## {action: [buttons]} for the current layout with the player's rebinds applied.
func pad_map() -> Dictionary:
	var base: Dictionary = PAD_LAYOUTS[pad_layout()]
	var out := {}
	for a in base:
		out[a] = (base[a] as Array).duplicate()
	var over: Dictionary = Game.settings.get("pad_binds", {}).get(pad_layout(), {})
	for a in over:
		if out.has(a):
			out[a][0] = int(over[a])
	return out


## The first pad button bound to an action, or -1.
func pad_button(action: String) -> int:
	var m := pad_map()
	return int(m[action][0]) if m.has(action) and not (m[action] as Array).is_empty() else -1


## Rebind a pad action's first button. Whatever action had that button gets this action's old one
## (a swap), so no action is ever left without a button.
func rebind_pad(action: String, button: int) -> void:
	var m := pad_map()
	if not m.has(action) or button in PAD_LOCKED:
		return
	var old := int(m[action][0])
	var all: Dictionary = Game.settings.get("pad_binds", {})
	var over: Dictionary = all.get(pad_layout(), {})
	for a in m:
		if a != action and int(m[a][0]) == button:
			over[a] = old
	over[action] = button
	all[pad_layout()] = over
	Game.settings["pad_binds"] = all
	apply_pad_bindings()


func reset_pad_binds() -> void:
	var all: Dictionary = Game.settings.get("pad_binds", {})
	all.erase(pad_layout())
	Game.settings["pad_binds"] = all
	apply_pad_bindings()


## Rebuilds every action's pad buttons from the layout + rebinds. Call after either changes.
var binds_rev := 0   ## bumps on every rebind so cached glyphs redraw

func apply_pad_bindings() -> void:
	binds_rev += 1
	var acts := {}
	for l in PAD_LAYOUTS:
		for a in PAD_LAYOUTS[l]:
			acts[a] = true
	for a in acts:
		_ensure(a)
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton:
				InputMap.action_erase_event(a, ev)
	var m := pad_map()
	for a in m:
		for b in m[a]:
			var ev := InputEventJoypadButton.new()
			ev.device = -1      # any pad (Steam Input and Bluetooth pads often sit past index 0)
			ev.button_index = b
			InputMap.action_add_event(a, ev)


## Gamepad axes read directly by PlayerDriver (analog, with deadzones).
const PAD_STEER_AXIS := JOY_AXIS_LEFT_X
const PAD_THROTTLE_AXIS := JOY_AXIS_TRIGGER_RIGHT
const PAD_BRAKE_AXIS := JOY_AXIS_TRIGGER_LEFT
const PAD_AIM_X := JOY_AXIS_RIGHT_X
const PAD_AIM_Y := JOY_AXIS_RIGHT_Y


func _ready() -> void:
	for action in KEYS:
		_ensure(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
			if action == "handbrake":
				# Belt and braces: also bind the logical key, for layouts where the physical code differs.
				var ev2 := InputEventKey.new()
				ev2.keycode = k
				InputMap.action_add_event(action, ev2)
	apply_pad_bindings()
	# Zone teleports 1..9 on the test track.
	for i in range(1, 10):
		var a := "zone_%d" % i
		_ensure(a)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_0 + i
		InputMap.action_add_event(a, ev)
	# Mouse: left fires the guns, right drops a mine. The mouse never steers.
	for pair in [["fire_primary", MOUSE_BUTTON_LEFT], ["fire_secondary", MOUSE_BUTTON_RIGHT], ["fire_heavy", MOUSE_BUTTON_MIDDLE]]:
		_ensure(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
	apply_bindings.call_deferred()


## Actions the player can rebind (first keyboard key only), with PT-BR names for the options page.
const REBINDABLE := {"accelerate": "Acelerar", "brake": "Frear / ré", "steer_left": "Esquerda", "steer_right": "Direita",
	"handbrake": "Freio de mão", "fire_secondary": "Equip. traseiro", "fire_heavy": "Arma pesada", "cycle_rear": "Troca traseiro",
	"cycle_heavy": "Troca pesada", "camera_toggle": "Câmera", "look_back": "Olhar pra trás", "look_left": "Olhar à esquerda", "look_right": "Olhar à direita", "reset_car": "Desvirar", "mirror_toggle": "Retrovisor", "boost": "Nitro", "radio_next": "Rádio: próxima", "radio_skip": "Fita: próxima música"}


## Applies settings.keys {action: physical keycode} over the defaults; call after settings load or change.
func apply_bindings() -> void:
	binds_rev += 1
	var over: Dictionary = Game.settings.get("keys", {})
	for action in REBINDABLE:
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		var keys: Array = KEYS.get(action, []).duplicate()
		if over.has(action):
			keys[0] = int(over[action])
		for k in keys:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)


func key_name(action: String) -> String:
	var over: Dictionary = Game.settings.get("keys", {})
	var k: int = int(over.get(action, KEYS.get(action, [0])[0]))
	return OS.get_keycode_string(k)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		if not using_pad or pad_style == "":
			pad_style = _detect_style(event.device)
		using_pad = true
		# Menus answer the pad straight away: if nothing has focus, the first button takes it.
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_viewport().gui_get_focus_owner() == null:
			var b := _first_button(get_tree().root)
			if b:
				b.grab_focus()
				get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false


## "xbox", "playstation" or "nintendo", from the pad's name; Xbox names are the default.
var pad_style := ""


func _detect_style(device: int) -> String:
	var forced := str(Game.settings.get("pad_glyphs", "auto"))
	if forced != "auto":
		return forced
	# USB vendor first (SDL 3 reports it on desktop), then the pad's name. Valve (Steam Deck,
	# Steam Controller) and Microsoft use the Xbox layout. Under Steam Input the pad shows up as an
	# emulated Xbox pad; the real type needs the Steam API (plan Phase 3).
	var vid := int(Input.get_joy_info(device).get("vendor_id", 0)) if device in Input.get_connected_joypads() else 0
	if vid == 0x054C:
		return "playstation"
	if vid == 0x057E:
		return "nintendo"
	if vid in [0x045E, 0x28DE]:
		return "xbox"
	var n := Input.get_joy_name(device).to_lower()
	for k in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if k in n:
			return "playstation"
	for k in ["nintendo", "switch", "joy-con", "pro controller"]:
		if k in n:
			return "nintendo"
	return "xbox"


## Xbox button names translated to the pad in the player's hands.
const GLYPHS := {
	"playstation": {"RB": "R1", "LB": "L1", "RT": "R2", "LT": "L2", "A": "X", "B": "Bola", "X": "Quadrado", "Y": "Triângulo", "Start": "Options", "Back": "Share", "LS": "L3", "RS": "R3"},
	"nintendo": {"RB": "R", "LB": "L", "RT": "ZR", "LT": "ZL", "A": "B", "B": "A", "X": "Y", "Y": "X", "Start": "+", "Back": "−"},
}


func _style() -> String:
	var forced := str(Game.settings.get("pad_glyphs", "auto"))
	return pad_style if forced == "auto" else forced


func pad(xbox_name: String) -> String:
	return GLYPHS.get(_style(), {}).get(xbox_name, xbox_name)


## Every Xbox button name in a hint (whole words only) swapped for the player's pad.
func pad_text(t: String) -> String:
	var g: Dictionary = GLYPHS.get(_style(), {})
	if g.is_empty():
		return t
	var rx := RegEx.create_from_string("\\b(RB|LB|RT|LT|LS|RS|A|B|X|Y|Start|Back)\\b")
	var out := ""
	var last := 0
	for m in rx.search_all(t):
		out += t.substr(last, m.get_start() - last) + str(g.get(m.get_string(), m.get_string()))
		last = m.get_end()
	return out + t.substr(last)


func _first_button(n: Node) -> Control:
	var queue: Array[Node] = [n]
	while not queue.is_empty():
		var c: Node = queue.pop_front()
		if c is BaseButton and c.is_visible_in_tree() and not c.disabled and c.focus_mode != Control.FOCUS_NONE:
			return c
		if c is CanvasItem and not c.is_visible_in_tree():
			continue
		queue.append_array(c.get_children())
	return null


## How to fire a weapon, for whatever device the player used last.
func weapon_key(id: String, short := true) -> String:
	if using_pad:
		return pad_weapon_text(id, short)
	return str((WEAPON_KEYS_SHORT if short else WEAPON_KEYS).get(id, ""))


## Xbox names of the pad buttons that fire a weapon (and swap it, in the long form), from the
## live bindings, translated to the player's pad.
func pad_weapon_text(id: String, short := true) -> String:
	var group := str(WEAPON_GROUP.get(id, ""))
	if group == "":
		return ""
	var t := button_name(pad_button(group))
	if not short and group != "fire_primary":
		var swap := "weapon_swap" if pad_map().has("weapon_swap") else ("cycle_heavy" if group == "fire_heavy" else "cycle_rear")
		var how := ""
		if swap == "weapon_swap":
			how = "toque %s" if group == "fire_heavy" else "segure %s"
		else:
			how = "%s"
		t += " (troca: " + how % button_name(pad_button(swap)) + ")"
	return pad_text(t)


## Xbox-style name of a pad button ("A", "RB", "Cima", "P1"...), as hints print them.
const BUTTON_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_START: "Start", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_DPAD_UP: "direcional ↑", JOY_BUTTON_DPAD_DOWN: "direcional ↓",
	JOY_BUTTON_DPAD_LEFT: "direcional ←", JOY_BUTTON_DPAD_RIGHT: "direcional →", JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4",
	JOY_BUTTON_TOUCHPAD: "Touchpad", JOY_BUTTON_MISC1: "Share"}

func button_name(b: int) -> String:
	return str(BUTTON_NAMES.get(b, "?" if b < 0 else "Botão %d" % b))


## F11 anywhere: windowed ⇄ borderless fullscreen (the choice is saved). F2 anywhere: bug report.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bug_report"):
		var path := save_bug_report()
		_report_toast("Relatório salvo: " + path.get_file() if path != "" else "Não deu pra salvar o relatório")
		return
	if event.is_action_pressed("ui_style_cycle"):
		var s := UIStyle.cycle_style()
		UIStyle.restyle_screens()
		_report_toast("Estilo da interface: " + str(UIStyle.STYLE_NAMES[s]))
		return
	if event.is_action_pressed("fullscreen"):
		Game.settings.window_mode = "windowed" if Game.settings.get("window_mode", "borderless") != "windowed" else "borderless"
		Game.apply_display()
		Game.save_settings()


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)


# ---------------------------------------------------------------- bug report (F2)

## One keypress for testers: a screenshot, the tail of the engine log and the game state in
## user://relatorios/<stamp>.{png,txt}. Returns the .txt path ("" on failure). 2026-12-08.
func save_bug_report(note := "") -> String:
	var dir := "user://relatorios"
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var base := "%s/%s" % [dir, stamp]
	var img: Image = null
	if DisplayServer.get_name() != "headless" and get_viewport() and get_viewport().get_texture():
		img = get_viewport().get_texture().get_image()
	if img:
		img.save_png(base + ".png")
	var lines: Array[String] = []
	lines.append("Brasil Blast bug report %s" % Time.get_datetime_string_from_system())
	if note != "":
		lines.append("Note: " + note)
	lines.append("Godot %s · %s · %s" % [Engine.get_version_info().string, OS.get_name(), RenderingServer.get_video_adapter_name()])
	lines.append("Window %s mode %s · fps %d" % [DisplayServer.window_get_size(), Game.settings.get("window_mode", "?"), Engine.get_frames_per_second()])
	lines.append("Scene: %s" % (get_tree().current_scene.scene_file_path if get_tree().current_scene else "?"))
	lines.append("Job: %s · tier %d · car %s · cash %d · day %d" % [Game.current_job, Game.tier, Game.current_car, Game.cash, Game.day])
	lines.append("Condition: %s" % JSON.stringify(Game.condition))
	lines.append("Settings: %s" % JSON.stringify(Game.settings))
	lines.append("Campaign: %s" % JSON.stringify(Game.campaign))
	lines.append("")
	lines.append("---- log tail ----")
	var logp := str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	var f := FileAccess.open(logp, FileAccess.READ)
	if f:
		var txt := f.get_as_text()
		lines.append(txt.substr(maxi(0, txt.length() - 12000)))
	var out := FileAccess.open(base + ".txt", FileAccess.WRITE)
	if out == null:
		return ""
	out.store_string("\n".join(lines))
	out.close()
	return base + ".txt"


func _report_toast(text: String) -> void:
	for n in get_tree().get_nodes_in_group("run_hud"):
		if n.has_method("toast"):
			n.toast(text)
			return
	print(text)
