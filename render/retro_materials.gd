class_name RetroMaterials
extends RefCounted
## One shared look for every greybox surface: flat shading, vertex colour, PS1 dial.
## Cached per colour so the whole track batches into a handful of materials.

static var _shader: Shader
static var _cache := {}


static func shader() -> Shader:
	if _shader == null:
		_shader = load("res://render/retro.gdshader")
	return _shader


static func solid(col: Color, emission := 0.0) -> ShaderMaterial:
	var key := "s" + col.to_html() + str(emission)
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = shader()
		m.set_shader_parameter("albedo", col)
		m.set_shader_parameter("emission_strength", emission)
		_cache[key] = m
	return _cache[key]


static func vertex_colour() -> ShaderMaterial:
	if not _cache.has("vc"):
		var m := ShaderMaterial.new()
		m.shader = shader()
		m.set_shader_parameter("use_vertex_color", true)
		m.set_shader_parameter("roughness", 0.75)
		_cache["vc"] = m
	return _cache["vc"]
