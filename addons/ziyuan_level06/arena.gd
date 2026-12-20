extends Node3D
const Art = preload("art.gd")
var _art := Art.new()
var camera := Camera3D.new()
var focus_height := 0.9
var showcase := false

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("150f19")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("cdc1d6")
	env.environment.ambient_light_energy = 0.49
	add_child(env)
	for key in [true, false]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-48, -32, 0) if key else Vector3(-33, 143, 0)
		sun.light_color = Color("ffe0ba") if key else Color("a7c5ff")
		sun.light_energy = 1.17 if key else 0.67
		sun.shadow_enabled = key
		add_child(sun)
	var floor_mat := Art.material(Color("25222b"))
	var channel := Art.material(Color("76200e"), false, true)
	channel.emission_energy_multiplier = 0.72
	_solid(Vector3(0, -0.3, 0), Vector3(20, 0.6, 18), _art.soot)
	for x in 10:
		for z in 9:
			var p := Vector3(x * 2 - 9, 0.005, z * 2 - 8)
			Art.box(self, p, Vector3(1.96, 0.028, 1.96), floor_mat)
	for side: float in [-1, 1]:
		_solid(Vector3(side * 10.25, 0.56, 0), Vector3(0.5, 1.12, 19), _art.iron)
		_solid(Vector3(0, 0.48, side * 9.25), Vector3(20, 0.96, 0.5), _art.iron)
		for z: float in [-2.5, 3]:
			if showcase: continue
			var p := Vector3(side * 4.3, 0, z)
			_solid(p + Vector3.UP * 0.91, Vector3(1.2, 1.82, 1.2), _art.iron)
			for y: float in [0.14, 1.52, 1.81]:
				Art.box(self, p + Vector3.UP * y, Vector3(1.34, 0.12, 1.34), _art.brass)
			for i in 3:
				Art.box(self, p + Vector3((i - 1) * 0.27, 1.88, 0), Vector3(0.11, 0.02, 0.77), channel)
		for x: float in [7.0, 9.5]:
			Art.box(self, Vector3(side * x, 0.022, 0), Vector3(0.54, 0.017, 18), channel)
			for i in 36:
				Art.box(self, Vector3(side * x, 0.04, i * 0.5 - 8.75), Vector3(0.7, 0.052, 0.21), _art.iron)
		for x: float in [1.95, 2.04]:
			Art.box(self, Vector3(side * x, 0.023, 0), Vector3(0.043, 0.016, 17.9), _art.brass)
		if showcase: continue
		for i in 4:
			var p := Vector3(side * (2.6 + 1.87 * i), 0, -9.56)
			Art.rod(self, p, p + Vector3.UP * 6, 0.68, _art.iron)
			for j in 4:
				Art.ring(self, p + Vector3.UP * (j * 1.25 + 0.75), 0.69, 0.08, _art.brass)
			Art.box(self, p + Vector3(0, 2.2, 0.68), Vector3(0.18, 2.2, 0.06), channel)
	add_child(camera)
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees.x = -45

func follow(a: Vector3, b: Vector3) -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1, size.y)
	var gap := (a - b).abs()
	camera.size = maxf(14.0, maxf(gap.z * 1.16 + 7.4, (gap.x + 6.0) / aspect))
	camera.position = (a + b) * 0.5 + Vector3(0, 18 + focus_height, 18)

func _solid(at: Vector3, size: Vector3, mat: Material) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	add_child(wall)
	wall.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	wall.add_child(collider)
	Art.box(wall, Vector3.ZERO, size, mat)
