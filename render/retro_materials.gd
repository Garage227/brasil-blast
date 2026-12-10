class_name RetroMaterials
extends RefCounted
## One shared look for every greybox surface: flat shading, vertex colour, PS1 dial.
## Cached per colour so the whole track batches into a handful of materials.
## Thread-safe: districts are built on a worker thread while the opening plays (BgBuild).

static var _shader: Shader
static var _cache := {}
static var _lock := Mutex.new()


static func shader() -> Shader:
	_lock.lock()
	if _shader == null:
		_shader = load("res://render/retro.gdshader")
	var s := _shader
	_lock.unlock()
	return s


static func solid(col: Color, emission := 0.0) -> ShaderMaterial:
	var key := "s" + col.to_html() + str(emission)
	var sh := shader()
	_lock.lock()
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("albedo", col)
		m.set_shader_parameter("emission_strength", emission)
		_cache[key] = m
	var out: ShaderMaterial = _cache[key]
	_lock.unlock()
	return out


static func vertex_colour() -> ShaderMaterial:
	var sh := shader()
	_lock.lock()
	if not _cache.has("vc"):
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("use_vertex_color", true)
		m.set_shader_parameter("roughness", 0.75)
		_cache["vc"] = m
	var out: ShaderMaterial = _cache["vc"]
	_lock.unlock()
	return out
