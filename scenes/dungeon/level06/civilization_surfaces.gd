extends RefCounted
## Maintained bronze and limestone; localized wound materials are separate.
const SHADER = preload("res://scenes/dungeon/level06/civilization_surface.gdshader")
static var _cache: Dictionary={}
static func make(color: Color,kind:=0.0) -> ShaderMaterial:
	var key:=color.to_html()+str(kind)
	if _cache.has(key): return _cache[key]
	var mat:=ShaderMaterial.new()
	mat.shader=SHADER
	mat.set_shader_parameter("tint",color)
	mat.set_shader_parameter("kind",kind)
	_cache[key]=mat
	return mat
