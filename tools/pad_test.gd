extends Node
## godot --headless --path . res://tools/pad_test.tscn
## Pad layouts (Moderno / Clássico), rebind swaps, hint texts and the Options page build.

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + what)
	if not cond:
		fails += 1


func _press(b: int, on: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = b
	ev.pressed = on
	Input.parse_input_event(ev)


func _ready() -> void:
	var saved: Dictionary = Game.settings.duplicate(true)
	Game.settings.erase("pad_binds")
	Game.settings["pad_layout"] = "moderno"
	GameInput.apply_pad_bindings()
	await get_tree().process_frame
	# 2026-12-10: the aimed weapons (front guns, heavy) sit on the bumpers so they fire while the
	# right thumb aims; handbrake, rear item, swap and radio go to the face buttons.
	var want := {JOY_BUTTON_RIGHT_SHOULDER: "fire_primary", JOY_BUTTON_LEFT_SHOULDER: "fire_heavy", JOY_BUTTON_X: "fire_secondary",
		JOY_BUTTON_Y: "weapon_swap", JOY_BUTTON_A: "handbrake", JOY_BUTTON_B: "pad_radio", JOY_BUTTON_LEFT_STICK: "boost",
		JOY_BUTTON_RIGHT_STICK: "look_back", JOY_BUTTON_DPAD_UP: "camera_toggle", JOY_BUTTON_DPAD_DOWN: "mirror_toggle",
		JOY_BUTTON_DPAD_LEFT: "look_left", JOY_BUTTON_DPAD_RIGHT: "look_right", JOY_BUTTON_BACK: "pad_view", JOY_BUTTON_START: "pause",
		JOY_BUTTON_PADDLE1: "handbrake", JOY_BUTTON_PADDLE2: "fire_secondary", JOY_BUTTON_PADDLE3: "weapon_swap", JOY_BUTTON_PADDLE4: "pad_radio"}
	print("Moderno:")
	for b in want:
		_press(b, true)
		await get_tree().process_frame
		_ok(Input.is_action_pressed(want[b]), "%s -> %s" % [GameInput.button_name(b), want[b]])
		_press(b, false)
		await get_tree().process_frame
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		_press(b, true)
		await get_tree().process_frame
		_ok(not Input.is_action_pressed("fire_primary") and not Input.is_action_pressed("fire_heavy"), "%s fires no aimed gun" % GameInput.button_name(b))
		_press(b, false)
		await get_tree().process_frame
	_ok(not InputMap.action_has_event("shift_up", _ev(JOY_BUTTON_DPAD_UP)), "D-pad up no longer shifts")
	GameInput.using_pad = true
	GameInput.pad_style = "xbox"
	print("  hint mg: ", GameInput.weapon_key("mg", false), " | rockets: ", GameInput.weapon_key("rockets", false), " | mines: ", GameInput.weapon_key("mines", false))
	_ok(GameInput.weapon_key("mg") == "RB" and GameInput.weapon_key("turret") == "RB", "mg/turret hint is RB")
	_ok(GameInput.weapon_key("rockets", false) == "LB (troca: toque Y)", "rockets long hint: " + GameInput.weapon_key("rockets", false))
	Game.settings["pad_glyphs"] = "playstation"
	_ok(GameInput.weapon_key("cannon") == "L1", "PS cannon hint is L1")
	_ok(GameInput.weapon_key("mines", false) == "Quadrado (troca: segure Triângulo)", "PS mines hint: " + GameInput.weapon_key("mines", false))
	Game.settings["pad_glyphs"] = "auto"
	print("Rebind:")
	GameInput.rebind_pad("fire_primary", JOY_BUTTON_A)
	_ok(GameInput.pad_button("fire_primary") == JOY_BUTTON_A and GameInput.pad_button("handbrake") == JOY_BUTTON_RIGHT_SHOULDER, "guns->A swaps handbrake to RB")
	_ok(InputMap.action_has_event("handbrake", _ev(JOY_BUTTON_RIGHT_SHOULDER)), "input map follows the swap")
	GameInput.rebind_pad("boost", JOY_BUTTON_START)
	_ok(GameInput.pad_button("boost") == JOY_BUTTON_LEFT_STICK, "Start stays locked")
	GameInput.reset_pad_binds()
	_ok(GameInput.pad_button("fire_primary") == JOY_BUTTON_RIGHT_SHOULDER and GameInput.pad_button("handbrake") == JOY_BUTTON_A, "reset restores Moderno")
	print("Clássico:")
	Game.settings["pad_layout"] = "classico"
	GameInput.apply_pad_bindings()
	_ok(InputMap.action_has_event("handbrake", _ev(JOY_BUTTON_A)), "A handbrake")
	_ok(InputMap.action_has_event("fire_primary", _ev(JOY_BUTTON_RIGHT_SHOULDER)), "RB guns")
	_ok(InputMap.action_has_event("shift_up", _ev(JOY_BUTTON_DPAD_UP)), "D-pad up shifts")
	_ok(not InputMap.action_has_event("weapon_swap", _ev(JOY_BUTTON_Y)), "no weapon_swap")
	_ok(GameInput.weapon_key("rockets", false) == "B (troca: direcional →)", "classic rockets hint: " + GameInput.weapon_key("rockets", false))
	Game.settings["pad_layout"] = "moderno"
	GameInput.apply_pad_bindings()
	print("Options page:")
	var op := OptionsPanel.new()
	add_child(op)
	await get_tree().process_frame
	await get_tree().process_frame
	var n := _count(op)
	_ok(n > 50, "options built (%d nodes)" % n)
	op.queue_free()
	Game.settings = saved
	GameInput.apply_pad_bindings()
	print("PAD_TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(1 if fails else 0)


func _ev(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.device = -1
	return e


func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c
