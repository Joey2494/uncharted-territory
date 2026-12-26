extends RefCounted
const OPACITY := 0.10
const ELITES := ["chain_jailer", "iron_thistle", "raven_roost", "charred_knight", "shadow_elder", "crown_shadow"]

static func enabled_for(actor: Node) -> bool:
	var unit := actor
	while unit != null:
		if unit.is_in_group("bosses"): return true
		if unit.has_method("is_boss") and unit.is_boss(): return true
		if "enemy_id" in unit and unit.enemy_id in ELITES: return true
		unit = unit.get_parent()
	return false

static func faint_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.85, 0.35, 0.25, OPACITY)
	return material

static func soften(node: Node) -> void:
	if node is MeshInstance3D: node.material_override = faint_material()
	for child in node.get_children(): soften(child)
## 地面预警复用一个节点。传入的圆心与方向均为世界坐标，角度以正前方为中心。
static func make(actor: Node3D) -> MeshInstance3D:
	var zone := MeshInstance3D.new()
	zone.name = "AttackWarning"
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.material_override = faint_material()
	zone.hide()
	actor.add_child(zone)
	zone.top_level = true
	return zone

static func _place(zone: MeshInstance3D, point: Vector3, direction: Vector3) -> void:
	zone.global_transform = Transform3D(Basis(Vector3.UP, atan2(-direction.x, -direction.z)), point + Vector3.UP * 0.11)
	zone.visible = enabled_for(zone)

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
