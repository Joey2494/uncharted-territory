extends RefCounted
## 第四关原型共用特效：材质、连线、扇形/圆盘预警与爆发粒子。
static func mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.72
	if color.a < 1: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = color * 0.3
	return m
static func line(parent: Node3D, a: Vector3, b: Vector3, material: Material, width := 0.035) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.height = 1
	mesh.top_radius = width
	mesh.bottom_radius = width
	mesh.radial_segments = 6
	mesh.material = material
	n.mesh = mesh
	parent.add_child(n)
	set_line(n, a, b)
	return n
static func lines(parent: Node3D, segments: PackedVector3Array, material: Material, width: float) -> void:
	# 静态线段以关节为单位合批。动画只改变父节点变换，不逐帧重建材质或顶点。
	var shape := CylinderMesh.new()
	shape.height = 1
	shape.top_radius = width
	shape.bottom_radius = width
	shape.radial_segments = 6
	shape.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = shape
	batch.instance_count = segments.size()/2
	for i in batch.instance_count:
		batch.set_instance_transform(i,line_transform(segments[2*i],segments[2*i+1]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func set_line(n: Node3D, a: Vector3, b: Vector3) -> void:
	n.transform = line_transform(a,b)

static func line_transform(a: Vector3, b: Vector3) -> Transform3D:
	var up := (b - a).normalized()
	if up.length() < 0.01: up = Vector3.UP
	var right := up.cross(Vector3.FORWARD).normalized()
	if right.length() < 0.01: right = Vector3.RIGHT
	# 只缩放局部 Y 轴列；Basis.scaled 会按世界轴缩放，斜线会变成横向毛刺。
	return Transform3D(Basis(right, up * maxf(0.001, a.distance_to(b)), right.cross(up)), (a + b) * 0.5)
static func sector(radius: float, degrees: float, inner := 0.0) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat(Color(0.95, 0.24, 0.1, 0.35), true))
	for i in 40:
		var a := deg_to_rad(-degrees / 2 + degrees * i / 40.0)
		var b := deg_to_rad(-degrees / 2 + degrees * (i + 1) / 40.0)
		var x := Vector3(sin(a), 0, -cos(a))
		var y := Vector3(sin(b), 0, -cos(b))
		for point in [x * inner, y * radius, x * radius, x * inner, y * inner, y * radius]: mesh.surface_add_vertex(point)
	mesh.surface_end()
	return mesh
static func disc_mesh(radius: float, material: Material, height := 0.04) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 36
	m.material = material
	return m
static func burst(parent: Node3D, point: Vector3, color: Color, radius := 0.8) -> void:
	var root := Node3D.new()
	root.add_to_group("l4_transient")
	parent.add_child(root)
	root.global_position = point
	var rays := PackedVector3Array()
	for i in 8:
		var d := Vector3(cos(i * TAU / 8), 0.25, sin(i * TAU / 8))
		rays.append(d*0.1)
		rays.append(d*radius)
	lines(root,rays,mat(color,true),0.022)
	var t := root.create_tween()
	t.tween_property(root, "scale", Vector3.ONE * 1.6, 0.12)
	t.tween_property(root, "scale", Vector3.ONE * 0.01, 0.18)
	t.tween_callback(root.queue_free)
