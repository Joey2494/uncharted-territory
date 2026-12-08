extends RefCounted
## Builds closed architectural parts and batches the distant geometry by material.

const GRAIN := preload("res://scenes/dungeon/castle_stone_grain.tres")
const WEATHERED := preload("res://scenes/cinematics/weathered_kingdom_surface.gdshader")

var _materials: Dictionary[StringName, Material] = {}
var _indexed: Dictionary[StringName, SurfaceTool] = {}
var _triangles: Dictionary[StringName, SurfaceTool] = {}
var _indexed_sources: Dictionary[StringName, bool] = {}
var _unit_box := BoxMesh.new()


func stone(key: StringName, ink: Color, grain_scale: float = 0.40) -> void:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = ink
	surface.albedo_texture = GRAIN
	surface.uv1_triplanar = true
	surface.uv1_world_triplanar = true
	surface.uv1_scale = Vector3.ONE * grain_scale
	surface.roughness = 0.88
	_materials[key] = surface


func solid(key: StringName, ink: Color, metallic: float = 0.0, glow: float = 0.0) -> void:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = ink
	surface.metallic = metallic
	surface.roughness = 0.47 if metallic > 0 else 0.86
	surface.emission_enabled = glow > 0
	surface.emission = ink
	surface.emission_energy_multiplier = glow
	_materials[key] = surface


func weathered(key: StringName, color: Color, course: float, weathering: float, metal := 0.0) -> void:
	_materials[key] = weathered_surface(color, course, weathering, metal)


static func weathered_surface(color: Color, course: float, weathering: float, metal := 0.0) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = WEATHERED
	surface.set_shader_parameter("stone_color", color)
	surface.set_shader_parameter("course_height", course)
	surface.set_shader_parameter("weathering", weathering)
	surface.set_shader_parameter("metal_content", metal)
	return surface


func vegetation(key: StringName, color: Color) -> void:
	solid(key, color)
	var surface := _materials[key] as StandardMaterial3D
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED


func blade(start: Vector3, tip: Vector3, facing: Vector3, width: float, key: StringName) -> void:
	var rib := start.lerp(tip, 0.39)
	var spread := (tip - start).cross(facing).normalized() * width
	_quad(start, rib + spread, tip, rib - spread, facing, key)


func box(at: Vector3, size: Vector3, key: StringName, rotation := Vector3.ZERO) -> void:
	var pose := Transform3D(Basis.from_euler(rotation).scaled_local(size), at)
	_part(_unit_box, pose, key)


func wedge(at: Vector3, size: Vector3, key: StringName, rotation: Vector3) -> void:
	var shape := PrismMesh.new()
	shape.size = size
	_part(shape, Transform3D(Basis.from_euler(rotation), at), key)


func rod(start: Vector3, end: Vector3, width: float, key: StringName, sides := 6) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = width
	shape.bottom_radius = width
	shape.height = start.distance_to(end)
	shape.radial_segments = sides
	shape.rings = 0
	var axis := (end - start).normalized()
	var pose := Transform3D(Basis(Quaternion(Vector3.UP, axis)), (start + end) * 0.5)
	_part(shape, pose, key)


func cone(base: Vector3, lower: float, upper: float, height: float, key: StringName, sides := 8) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = lower
	shape.top_radius = upper
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	_part(shape, Transform3D(Basis(Vector3.UP, PI / sides), base + Vector3.UP * height * 0.5), key)


func gable(at: Vector3, size: Vector3, wall: StringName, roof: StringName, ridge: StringName) -> void:
	var trim := 0.16
	var pitch := atan2(size.y, size.x * 0.5)
	var rafter := Vector2(size.x * 0.5, size.y).length()
	for side: float in [-1.0, 1.0]:
		box(at + Vector3(side * size.x * 0.25, size.y * 0.5, 0),
			Vector3(rafter + trim, 0.11, size.z + 0.28), roof, Vector3(0, 0, -side * pitch))
		for fraction: float in [0.2, 0.49, 0.77]:
			var strip := at + Vector3(side * size.x * 0.5 * (1.0 - fraction), size.y * fraction, 0)
			box(strip + Vector3.UP * 0.068, Vector3(0.045, 0.045, size.z + 0.29), ridge)
		var front := at + Vector3(side * size.x * 0.53, 0.02, size.z * 0.5 + 0.10)
		var peak := Vector3(at.x, at.y + size.y + 0.04, front.z)
		rod(front, peak, 0.049, ridge)
	var shape := PrismMesh.new()
	shape.size = size
	_part(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * size.y * 0.50), wall)


func broken_gable(at: Vector3, size: Vector3, wall: StringName, roof: StringName, ridge: StringName, missing: float) -> void:
	var pitch := atan2(size.y, size.x * 0.5)
	var span := Vector2(size.x * 0.5, size.y).length()
	for side: float in [-1.0, 1.0]:
		var slope := at + Vector3(side * size.x * 0.25, size.y * 0.50, 0)
		var rotation := Vector3(0, 0, -side * pitch)
		if side != missing:
			box(slope, Vector3(span + 0.14, 0.14, size.z + 0.20), roof, rotation)
		else:
			box(slope + Vector3.BACK * size.z * 0.35, Vector3(span + 0.13, 0.14, size.z * 0.33), roof, rotation)
			box(slope - Vector3.BACK * size.z * 0.40,
				Vector3(span * 0.91, 0.14, size.z * 0.23), roof, rotation + Vector3(0.14, 0.08, 0))
			for index in 4:
				var frame := at + Vector3.BACK * size.z * (-0.36 + index * 0.21)
				rod(frame + Vector3(side * size.x * (0.48 - index * 0.04), -0.04, 0),
					frame + Vector3(0, size.y - index * 0.045, 0), 0.055, ridge, 4)
		wedge(at + Vector3(0, size.y * 0.50, side * (size.z * 0.5 - 0.14)),
			Vector3(size.x, size.y, 0.22), wall, Vector3.ZERO)


func arch(origin: Vector3, half_span: float, jamb: float, rise: float, trim: float,
	depth: float, key: StringName, pointed: bool) -> void:
	# Extrusion includes front, soffit and rear faces so it holds in oblique views.
	for side: float in [-1.0, 1.0]:
		box(origin + Vector3(side * (half_span + trim * 0.5), jamb * 0.5, 0),
			Vector3(trim, jamb, depth), key)
		for index in 10:
			var inner_a := _arch_point(origin, side, half_span, jamb, rise, index / 10.0, pointed)
			var inner_b := _arch_point(origin, side, half_span, jamb, rise, (index + 1) / 10.0, pointed)
			var outer_a := _arch_point(origin, side, half_span + trim, jamb, rise + trim, index / 10.0, pointed)
			var outer_b := _arch_point(origin, side, half_span + trim, jamb, rise + trim, (index + 1) / 10.0, pointed)
			var forward := Vector3.BACK * depth * 0.5
			_quad(inner_a + forward, inner_b + forward, outer_b + forward, outer_a + forward, Vector3.BACK, key)
			_quad(inner_b - forward, inner_a - forward, outer_a - forward, outer_b - forward, Vector3.FORWARD, key)
			var inside := Vector3(-side * (1.0 - index / 10.0), -index / 10.0, 0).normalized()
			_quad(inner_a - forward, inner_b - forward, inner_b + forward, inner_a + forward, inside, key)
			_quad(outer_a + forward, outer_b + forward, outer_b - forward, outer_a - forward, -inside, key)


func _arch_point(origin: Vector3, side: float, span: float, jamb: float, rise: float, t: float, pointed: bool) -> Vector3:
	var angle := lerpf(0.0, PI / 3.0 if pointed else PI * 0.5, t)
	var x := 2.0 * cos(angle) - 1.0 if pointed else cos(angle)
	return origin + Vector3(side * span * x, jamb + rise * sin(angle) / (0.8660254 if pointed else 1.0), 0)


func _part(mesh: Mesh, pose: Transform3D, key: StringName) -> void:
	var shape := mesh.get_class()
	if not _indexed_sources.has(shape):
		var indices: Variant = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		_indexed_sources[shape] = indices != null and not indices.is_empty()
	_batch(_indexed if _indexed_sources[shape] else _triangles, key).append_from(mesh, 0, pose)


func _batch(batches: Dictionary[StringName, SurfaceTool], key: StringName) -> SurfaceTool:
	if not batches.has(key):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = batch
	return batches[key]


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, key: StringName) -> void:
	var batch := _batch(_triangles, key)
	var vertices := [a, b, c, a, c, d]
	if (b - a).cross(c - a).dot(normal) > 0:
		vertices = [a, c, b, a, d, c]
	for point: Vector3 in vertices:
		batch.set_normal(normal)
		batch.set_uv(Vector2(point.x + point.z, point.y) * 0.25)
		batch.add_vertex(point)


func mount(parent: Node3D) -> void:
	_mount_batches(parent, _indexed, "")
	_mount_batches(parent, _triangles, "Details")


func _mount_batches(parent: Node3D, batches: Dictionary[StringName, SurfaceTool], suffix: String) -> void:
	for key in batches:
		var mesh := MeshInstance3D.new()
		mesh.name = String(key).to_pascal_case() + suffix
		mesh.mesh = batches[key].commit()
		mesh.material_override = _materials[key]
		var material := mesh.material_override as StandardMaterial3D
		if material != null and material.emission_enabled:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mesh)
	batches.clear()
