class_name CarGlass
extends RefCounted
## Real tinted glass for a car that carries people: the body material cuts its glass texels out
## (car_paint glass_cut) and a transparent car_glass pass draws them back as dark tinted glass,
## so the seated driver and the cabin lining read through it without the screen-door holes.

const SHADER := preload("res://art/car_glass.gdshader")
const SHARED := ["side_tex", "side_r_tex", "top_tex", "front_tex", "back_tex", "z_range", "y_range", "half_w", "top_sdf", "side_sdf", "use_sdf", "vpage"]


static func see_through(m: ShaderMaterial) -> void:
	if m.next_pass != null:
		return
	var g := ShaderMaterial.new()
	g.shader = SHADER
	for k in SHARED:
		g.set_shader_parameter(k, m.get_shader_parameter(k))
	m.set_shader_parameter("glass_cut", 1.0)
	m.next_pass = g


static func burn(m: ShaderMaterial) -> void:
	if m.next_pass is ShaderMaterial:
		(m.next_pass as ShaderMaterial).set_shader_parameter("burnt", 1.0)
