extends RefCounted

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const CORE := preload("res://scenes/cinematics/night_lantern_core.gdshader")

var _parts := MESHES.new()
var _weathered := false


func _init() -> void:
	_parts.stone(&"ashlar", Color("635b4e"))
	_parts.stone(&"cut_stone", Color("82755f"))
	_parts.stone(&"foundation", Color("474943"))
	_parts.stone(&"house_stone", Color("8e775c"))
	_parts.stone(&"house_plaster", Color("a18a70"))
	_parts.stone(&"slate", Color("3d484d"), 0.61)
	_parts.stone(&"tile", Color("64564c"), 0.61)
	_parts.solid(&"iron", Color("302e2a"), 0.45)
	_parts.solid(&"brass", Color("b28a45"), 0.69)
	_parts.solid(&"dark_glass", Color("393027"))
	_parts.solid(&"windows", Color("ffae59"), 0.0, 1.20)
	_parts.solid(&"bright_windows", Color("ffc270"), 0.0, 2.1)
	_parts.solid(&"pine", Color("353d31"))
	_parts.solid(&"pine_shade", Color("272e27"))


func age_stonework() -> void:
	_weathered = true
	_parts.weathered(&"ashlar", Color("474744"), 0.60, 0.72)
	_parts.weathered(&"cut_stone", Color("57534a"), 0.0, 0.46)
	_parts.weathered(&"foundation", Color("333831"), 0.81, 0.91)
	_parts.weathered(&"house_stone", Color("494743"), 0.43, 0.67)
	_parts.weathered(&"house_plaster", Color("535046"), 0.48, 0.76)
	_parts.weathered(&"house_basalt", Color("373d3f"), 0.39, 0.55)
	_parts.weathered(&"slate", Color("303941"), 0.0, 0.47)
	_parts.weathered(&"tile", Color("51413b"), 0.0, 0.49)
	_parts.weathered(&"brass", Color("80643c"), 0.0, 0.77, 0.64)
	_parts.solid(&"windows", Color("1f2425"))
	_parts.solid(&"bright_windows", Color("292c2b"))
	_parts.solid(&"glass_shard", Color("48524e"), 0.28)


func summit(parent: Node3D, foot: Vector3, lit := true) -> ShaderMaterial:
	var radius := 12.0
	var floor_y := 2.8
	# The crown overhangs the mountain. Continue its masonry to the rock below.
	_parts.cone(foot-Vector3.UP*22.,13.5,11.7,19.,&"foundation",16)
	for tier in 3:
		var course:=foot-Vector3.UP*(4.1+tier*3.3)
		_parts.cone(course,13.1+tier*.24,13.1+tier*.24,.44,&"cut_stone",16)
	for i in 16:
		var angle:=(i+.5)*TAU/16.
		var axis:=Vector3(cos(angle),0,sin(angle))
		_parts.box(foot+axis*12.55-Vector3.UP*10.,Vector3(1.73,14.,1.86),&"ashlar",Vector3(0,-angle,0))
		_parts.box(foot+axis*14.6-Vector3.UP*4.94,Vector3(2.44,.55,2.56),&"cut_stone",Vector3(0,-angle,0))
	_parts.cone(foot - Vector3.UP * 3.5, 15.5, 15.0, 5.0, &"foundation", 16)
	_parts.cone(foot + Vector3.UP * 1.45, 14.9, 14.6, 0.62, &"cut_stone", 16)
	_parts.cone(foot + Vector3.UP * 2.05, 14.5, 14.3, 0.74, &"ashlar", 16)
	for index in 16:
		var angle := TAU * index / 16.0 + PI / 16.0
		var edge := Vector3(cos(angle), 0, sin(angle))
		_parts.box(foot + edge * 14.6 - Vector3.UP * 1.82, Vector3(2.19, 7.24, 2.23),
			&"ashlar", Vector3(0.09, -angle, 0))
	for index in 10:
		var theta := TAU * index / 10.0
		var next := TAU * (index + 1) / 10.0
		var axis := Vector3(cos(theta), 0, sin(theta))
		var neighbor := Vector3(cos(next), 0, sin(next))
		var base := foot + axis * radius + Vector3.UP * floor_y
		_pier(base, 14.0, 1.2)
		_spire(base + Vector3.UP * 14.8, 0.55, 2.9)
		for tier: float in [12.4, 14.7]:
			_parts.rod(foot + axis * radius + Vector3.UP * (floor_y + tier),
				foot + neighbor * radius + Vector3.UP * (floor_y + tier), 0.27, &"cut_stone")
		for segment in 8:
			var t := segment / 8.0
			var u := (segment + 1) / 8.0
			var a := axis.lerp(neighbor, t) * radius + Vector3.UP * (floor_y + 8.2 + 5.7 * sin(PI * t))
			var b := axis.lerp(neighbor, u) * radius + Vector3.UP * (floor_y + 8.2 + 5.7 * sin(PI * u))
			_parts.rod(foot + a, foot + b, 0.35, &"ashlar")
			_parts.rod(foot + a + axis * 0.27, foot + b + axis * 0.27, 0.048, &"brass")
		_parts.rod(base + Vector3.UP * 15.0, foot + axis * 5.2 + Vector3.UP * 20.5, 0.12, &"brass")
		for tooth in 3:
			var at := axis.lerp(neighbor, (tooth + 0.5) / 3.0) * 14.3
			_parts.box(foot + at + Vector3.UP * 3.24, Vector3(0.49, 0.64, 0.57), &"cut_stone")
	for tier: float in [16.95, 17.34, 18.02]:
		for index in 40:
			var a := TAU * index / 40.0
			var b := TAU * (index + 1) / 40.0
			var ring_a := Vector3(cos(a) * 12.12, tier, sin(a) * 12.12)
			var ring_b := Vector3(cos(b) * 12.12, tier, sin(b) * 12.12)
			_parts.rod(foot + ring_a, foot + ring_b, 0.13, &"brass" if tier == 17.34 else &"ashlar")
			if index % 2 == 0:
				_parts.rod(foot + ring_a + Vector3.DOWN * 0.96, foot + ring_b, 0.055, &"cut_stone")
	var center := foot + Vector3.UP * 11.0
	_parts.cone(foot + Vector3.UP * 2.8, 4.55, 4.12, 0.72, &"cut_stone", 16)
	_parts.cone(foot + Vector3.UP * 3.50, 3.62, 2.9, 1.05, &"brass", 16)
	_parts.cone(center - Vector3.UP * 4.1, 2.85, 2.8, 0.24, &"brass", 16)
	_parts.cone(center + Vector3.UP * 4.0, 1.37, 0.86, 0.36, &"brass", 12)
	_spire(center + Vector3.UP * 4.21, 0.75, 1.44)
	for index in 10:
		var angle := TAU * index / 10.0
		var axis := Vector3(cos(angle), 0, sin(angle))
		var last := center + axis * 2.8 - Vector3.UP * 4.04
		for segment in range(1, 13):
			var phase := segment / 12.0
			var girth := lerpf(2.8, 1.0, phase) + sin(phase * PI) * 1.50
			var point := center + axis * girth + Vector3.UP * lerpf(-4.04, 4.0, phase)
			_parts.rod(last, point, 0.075, &"brass")
			last = point
	for roll in [-0.41, 0.34]:
		for i in 32:
			var first := TAU * i / 32.0
			var second := TAU * (i + 1) / 32.0
			var basis := Basis(Vector3.BACK, roll)
			var a := basis * Vector3(cos(first) * 4.4, 0, sin(first) * 4.4)
			var b := basis * Vector3(cos(second) * 4.4, 0, sin(second) * 4.4)
			_parts.rod(center + a, center + b, 0.075, &"brass")
	_parts.mount(parent)
	if not lit:
		return null
	var sphere := SphereMesh.new()
	sphere.radius = 1.48
	sphere.height = 3.55
	var flame := MeshInstance3D.new()
	flame.name = "SacredLanternFlame"
	flame.mesh = sphere
	flame.position = center
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fire := ShaderMaterial.new()
	fire.shader = CORE
	fire.set_shader_parameter("power", 1.36)
	flame.material_override = fire
	parent.add_child(flame)
	return fire


func _pier(foot: Vector3, height: float, width: float) -> void:
	_parts.box(foot + Vector3.UP * 0.34, Vector3(width * 1.62, 0.68, width * 1.62), &"foundation")
	_parts.cone(foot + Vector3.UP * 0.61, width * 0.67, width * 0.46, height - 1.04, &"ashlar", 8)
	_parts.box(foot + Vector3.UP * (height - 0.28), Vector3(width * 1.50, 0.46, width * 1.50), &"cut_stone")
	_parts.cone(foot + Vector3.UP * (height - 0.62), width * 0.66, width * 0.72, 0.17, &"brass")
	for corner in 4:
		var angle := PI * 0.25 + corner * PI * 0.5
		var off := Vector3(cos(angle), 0, sin(angle)) * width * 0.45
		_parts.rod(foot + off + Vector3.UP * 0.56, foot + off + Vector3.UP * (height - 0.35), width * 0.092, &"cut_stone")


func _spire(foot: Vector3, radius: float, height: float) -> void:
	_parts.cone(foot, radius, radius * 0.72, height * 0.24, &"slate")
	_parts.cone(foot + Vector3.UP * height * 0.24, radius * 0.72, 0.04, height * 0.76, &"slate")
	_parts.cone(foot - Vector3.UP * 0.13, radius * 1.04, radius * 1.04, 0.16, &"brass")
	_parts.rod(foot + Vector3.UP * (height - 0.13), foot + Vector3.UP * (height + 0.65), 0.036, &"brass")


func palace(parent: Node3D, foot: Vector3, damaged := false) -> void:
	_parts.box(foot + Vector3(0, -2.06, 1), Vector3(42, 7.1, 24), &"foundation")
	_parts.box(foot + Vector3(0, -1.48, 13.35), Vector3(35, 1.9, 1.1), &"ashlar")
	for i in 9:
		var x := -19.0 + i * 4.75
		_parts.box(foot + Vector3(x, -1.70, 13.24), Vector3(0.81, 5.2, 1.25), &"ashlar")
		_parts.box(foot + Vector3(x, 0.5, 13.96), Vector3(1.36, 0.44, 0.63), &"cut_stone")
	_parts.box(foot + Vector3(0, 1.6, 0.2), Vector3(40, 0.65, 23.8), &"cut_stone")
	_parts.box(foot + Vector3(-2, 7.45, -3.9), Vector3(19, 11.6, 15.5), &"ashlar")
	_parts.gable(foot + Vector3(-2, 13.2, -3.9), Vector3(19.7, 6.1, 16), &"ashlar", &"slate", &"iron")
	for x: float in [-18.3, -13.5, 8.45, 13.0, 18.4]:
		var height := 9.5 + 4.2 * cos(x * 0.39) + (6.9 if absf(x) < 15.1 else 4.1)
		var tower := foot + Vector3(x, 1.65, 3.2 + sin(x) * 3.2)
		if damaged and x > 17.0:
			_parts.cone(tower, 1.7, 1.43, height * 0.50, &"foundation")
			for index in 5:
				var offset := Vector3(cos(index * 0.82), 0.0, sin(index * 0.82)) * 1.24
				_parts.box(tower + offset + Vector3.UP * (height * 0.48 + sin(index * 2.1) * 0.7),
					Vector3(0.65, 2.1, 0.63), &"ashlar", Vector3(0.14, index * 0.82, 0.16))
		else:
			_tower(tower, 1.67 if absf(x) < 15 else 1.5, height)
	for index in 3:
		var x := -7.65 + index * 5.6
		_lancet(foot + Vector3(x, 2.52, 4.0), 1.29 if index == 1 else 1.10, 6.9, 2.85, true)
		_pier(foot + Vector3(x - 2.75, 1.94, 4.2), 9.7, 0.61)
		_spire(foot + Vector3(x - 2.75, 11.4, 4.2), 0.47, 3.15)
		_parts.box(foot + Vector3(x - 2.75, 2.8, 6.9), Vector3(0.95, 2.30, 4.45), &"foundation")
		_parts.rod(foot + Vector3(x - 2.75, 8.9, 4.2), foot + Vector3(x - 2.75, 4.22, 8.4), 0.22, &"cut_stone")
		var roof_y := 14.2 + (1.9 if index == 1 else 0.0)
		var crown := foot + Vector3(x, 0, 4.11)
		_parts.gable(crown + Vector3.UP * roof_y, Vector3(4.2, 2.46, 2.56), &"ashlar", &"slate", &"brass")
		_parts.rod(crown + Vector3.UP * roof_y, crown + Vector3.UP * (roof_y + 3.18), 0.072, &"brass")
	_tower(foot + Vector3(-1.3, 6.1, -5.2), 2.37, 19.8)
	for side: float in [-1.0, 1.0]:
		_spire(foot + Vector3(-1.3 + side * 1.62, 25.9, -4.05), 0.39, 3.9)
	_spire(foot + Vector3(2.9, 15.44, -3), 0.76, 5.2)
	_spire(foot + Vector3(-6.4, 15.44, -3), 0.76, 5.2)
	for side: float in [-1.0, 1.0]:
		_parts.box(foot + Vector3(side * 15.78, 4.35, -2.7), Vector3(9.3, 5.47, 12.5), &"ashlar")
		_parts.gable(foot + Vector3(side * 15.78, 7.085, -2.7), Vector3(9.56, 2.78, 12.8), &"ashlar", &"slate", &"iron")
		for i in 3:
			_lancet(foot + Vector3(side * 15.78 - 2.9 + 2.9 * i, 2.5, 3.64), 0.49, 2.48, 1.0, false)
		for i in 9:
			_parts.box(foot + Vector3(side * (3.25 + i * 1.90), 2.2, 11.76), Vector3(0.84, 1.26, 0.99), &"ashlar")
	_parts.mount(parent)


func _tower(foot: Vector3, radius: float, height: float) -> void:
	_parts.cone(foot, radius * 1.23, radius, 1.26, &"foundation")
	_parts.cone(foot + Vector3.UP * 1.23, radius, radius * 0.92, height, &"ashlar")
	for tier: float in [0.19, 0.51, 0.93]:
		_parts.cone(foot + Vector3.UP * (height * tier + 1.26), radius * 1.04, radius * 1.04, 0.16, &"cut_stone")
	_spire(foot + Vector3.UP * (height + 1.2), radius * 1.07, radius * 3.65)
	for level: float in [0.40, 0.70]:
		_lancet(foot + Vector3(0, height * level, radius * 0.90), radius * 0.23, 1.22, 0.62, false)


func _lancet(foot: Vector3, span: float, jamb: float, rise: float, bright: bool) -> void:
	_parts.box(foot + Vector3(0, jamb * 0.5, 0.03), Vector3(span * 1.96, jamb, 0.12), &"dark_glass")
	_parts.arch(foot + Vector3(0, 0, 0.17), span, jamb, rise, 0.17, 0.28, &"cut_stone", true)
	for pane in 3:
		var x := (pane - 1) * span * 0.54
		_parts.box(foot + Vector3(x, jamb * 0.49, 0.13), Vector3(span * 0.37, jamb * 0.90, 0.10),
			&"bright_windows" if bright else &"windows")
	_parts.box(foot + Vector3(0, jamb, 0.23), Vector3(span * 2.09, 0.11, 0.15), &"brass")
	_parts.rod(foot + Vector3(0, jamb - 0.06, 0.18), foot + Vector3(0, jamb + rise * 0.88, 0.18), 0.05, &"brass")


func house(foot: Vector3, width: float, depth: float, height: float, style: int, damage := 0) -> void:
	var wall := &"house_plaster" if style % 3 == 0 else &"house_stone"
	if _weathered and style % 5 == 1:
		wall = &"house_basalt"
	var roof := &"slate" if style % 5 < 3 else &"tile"
	var rise := width * (0.35 + (style % 4) * 0.043)
	_parts.box(foot + Vector3.UP * (height * 0.5 - 0.40), Vector3(width, height + 0.8, depth), wall)
	_parts.box(foot + Vector3.UP * height * 0.42, Vector3(width + 0.08, 0.12, depth + 0.08), &"ashlar")
	var roof_at := foot + Vector3.UP * height
	var roof_size := Vector3(width, rise, depth)
	if damage == 2:
		_parts.broken_gable(roof_at, roof_size, wall, roof, &"iron", -1.0 if style % 2 == 0 else 1.0)
	else:
		_parts.gable(roof_at, roof_size, wall, roof, &"iron")
	for side: float in [-1.0, 1.0]:
		for tier: float in [0.29, 0.68]:
			var window := foot + Vector3(side * width * 0.261, height * tier, depth * 0.5 + 0.04)
			_parts.box(window, Vector3(0.31, 0.50, 0.10), &"dark_glass")
			if damage > 0 and (tier > 0.5 or side > 0):
				_parts.wedge(window + Vector3(-0.052, -0.07, 0.062), Vector3(0.13, 0.27, 0.044), &"glass_shard",
					Vector3(0, 0, side * 0.42))
				_parts.rod(window + Vector3(0.078, -0.18, 0.079), window + Vector3(0.09, 0.042, 0.079), 0.021, &"iron")
			else:
				_parts.box(window + Vector3.BACK * 0.06, Vector3(0.19, 0.35, 0.067), &"windows")
			_parts.box(window + Vector3(0, -0.26, 0.04), Vector3(0.38, 0.076, 0.15), &"cut_stone")
		_parts.box(foot + Vector3(side * (width * 0.5 + 0.022), height * 0.60, depth * 0.22), Vector3(0.09, 0.44, 0.23), &"windows")
	if style % 3 != 1:
		_parts.box(foot + Vector3(width * 0.225, height + rise * 0.61, -depth * 0.22), Vector3(0.4, 1.32, 0.48), &"ashlar")
	if style % 7 == 0 and damage != 2:
		_parts.gable(foot + Vector3(0, height + rise * 0.23, depth * 0.26), Vector3(width * 0.30, 0.61, 0.94), wall, roof, &"iron")


func curtain(foot: Vector3, width: float, height: float, yaw := 0.0) -> void:
	var rotation := Vector3(0, yaw, 0)
	_parts.box(foot + Vector3.UP * height * 0.39, Vector3(width, height * 1.23, 1.80), &"ashlar", rotation)
	_parts.box(foot + Vector3.UP * height, Vector3(width + 0.12, 0.26, 2.0), &"cut_stone", rotation)
	for i in range(maxi(1, int(width / 1.27))):
		var x := -width * 0.5 + (i + 0.5) * width / maxi(1, int(width / 1.27))
		var tooth := Vector3(x, height + 0.36, 0.73).rotated(Vector3.UP, yaw)
		_parts.box(foot + tooth, Vector3(0.61, 0.76, 0.43), &"ashlar", rotation)


func gate_tower(foot: Vector3, height: float) -> void:
	_tower(foot, 1.42, height)


func bridge(foot: Vector3, bays: int, span: float, jamb: float, rise: float, thickness: float) -> void:
	var top := foot + Vector3.UP * (jamb + rise + 0.67)
	_parts.box(top, Vector3(bays * span, 0.65, thickness), &"ashlar")
	for side: float in [-1.0, 1.0]:
		_parts.box(top + Vector3(0, 0.53, side * thickness * 0.46), Vector3(bays * span, 0.54, 0.26), &"cut_stone")
	for i in bays:
		var x := (i + 0.5 - bays * 0.5) * span
		_parts.arch(foot + Vector3.RIGHT * x, span * 0.43, jamb, rise, 0.63, thickness * 0.84, &"ashlar", false)
	for i in bays + 1:
		var x := (i - bays * 0.5) * span
		_parts.box(foot + Vector3(x, jamb * 0.5 - 1.1, 0), Vector3(span * 0.15, jamb + 2.3, thickness * 1.05), &"foundation")


func pine(foot: Vector3, height: float, variant: int) -> void:
	_parts.cone(foot, height * 0.032, height * 0.019, height * 0.58, &"iron", 5)
	for tier in 3:
		var width := height * (0.18 - tier * 0.036)
		_parts.cone(foot + Vector3.UP * height * (0.14 + tier * 0.18), width, 0.026, height * 0.55,
			&"pine" if variant % 3 == 0 else &"pine_shade", 6)


func foreground_ruins(origin: Vector3) -> void:
	_parts.arch(origin, 3.08, 7.70, 4.36, 0.72, 1.9, &"foundation", true)
	_pier(origin + Vector3(-4.2, 0, -0.3), 13.7, 1.76)
	_pier(origin + Vector3(3.9, 0, 0), 8.80, 1.5)
	_parts.box(origin + Vector3(-4.65, 12.8, 0.63), Vector3(2.1, 0.80, 2.45), &"ashlar")
	_parts.arch(origin + Vector3(7.3, -1.84, -1.3), 2.08, 4.15, 2.76, 0.57, 1.35, &"foundation", true)


func mount(parent: Node3D) -> void:
	_parts.mount(parent)
