extends RefCounted
## Object-space physical detail stays attached to the existing animated meshes.
const SHADER = preload("res://addons/ziyuan_level05/royal_surface.gdshader")
static var _cache: Dictionary = {}
static func make(color: Color, kind := 0.0) -> ShaderMaterial:
	var key := color.to_html()+str(kind)
	if _cache.has(key): return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("tint",color)
	material.set_shader_parameter("kind",kind)
	_cache[key] = material
	return material
