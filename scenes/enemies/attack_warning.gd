extends RefCounted
## 地面预警复用一个节点。传入的圆心与方向均为世界坐标，角度以正前方为中心。
static func make(actor: Node3D) -> MeshInstance3D:
	var zone := MeshInstance3D.new()
	zone.name = "AttackWarning"
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.07, 0.025, 0.49)
	zone.material_override = material
	zone.hide()
	actor.add_child(zone)
	zone.top_level = true
	return zone

static func _place(zone: MeshInstance3D, point: Vector3, direction: Vector3) -> void:
	zone.global_transform = Transform3D(Basis(Vector3.UP, atan2(-direction.x, -direction.z)), point + Vector3.UP * 0.11)
	zone.show()

static func show_sector(zone: MeshInstance3D, origin: Vector3, direction: Vector3, radius: float, degrees := 360.0) -> void:
	if not zone.mesh is ImmediateMesh or zone.get_meta("angle", 0.0) != degrees:
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var angle := deg_to_rad(degrees)
		for i in 48:
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_add_vertex(Vector3.FORWARD.rotated(Vector3.UP, angle * (i / 48.0 - 0.5)))
			mesh.surface_add_vertex(Vector3.FORWARD.rotated(Vector3.UP, angle * ((i + 1) / 48.0 - 0.5)))
		mesh.surface_end()
		zone.mesh = mesh
		zone.set_meta("angle", degrees)
	_place(zone, origin, direction)
	zone.scale = Vector3(radius, 1, radius)

static func show_lane(zone: MeshInstance3D, origin: Vector3, direction: Vector3, length: float, width: float) -> void:
	if not zone.mesh is BoxMesh:
		zone.mesh = BoxMesh.new()
	var flat := Vector3(direction.x, 0, direction.z).normalized()
	_place(zone, origin + flat * length * 0.5, flat)
	zone.scale = Vector3(width, 0.025, maxf(0.001, length))
