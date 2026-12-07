extends RefCounted
## 用同一组地面边界生成墙，避免拐角出现地面和碰撞不一致。

const FLOOR := Color("#354e5a")
const WALL := Color("#58717a")
const ROOMS := {
	&"A": Rect2i(-5, 12, 10, 8),    # 搜救碑
	&"B": Rect2i(-7, 5, 14, 7),     # 引灯庭
	&"C": Rect2i(-20, -7, 9, 19),   # 西仪仗厅
	&"D": Rect2i(-16, -17, 20, 7),  # 合流厅
	&"E": Rect2i(11, -10, 8, 22),   # 东抽光廊
	&"F": Rect2i(19, 0, 5, 5),      # 救援龛
	&"G": Rect2i(-10, -34, 16, 13), # 王座厅
	&"H": Rect2i(-5, -40, 5, 6),    # 夜炉入口
}
const PASSAGES := [
	Rect2i(-11, 7, 4, 3), Rect2i(7, 7, 4, 3), Rect2i(-16, -10, 4, 3),
	Rect2i(4, -14, 11, 4), Rect2i(-5, -21, 5, 4),
]

static func build(parent: Node3D) -> void:
	var cells := {}
	var footprints: Array = ROOMS.values() + PASSAGES
	for rect: Rect2i in footprints:
		var tint := FLOOR
		if rect == ROOMS[&"C"]: tint = Color("#605049")
		if rect == ROOMS[&"E"]: tint = Color("#344568")
		if rect == ROOMS[&"G"]: tint = Color("#554362")
		var center := Vector2(rect.position) + Vector2(rect.size) * 0.5
		solid(parent, Vector3(center.x, -0.22, center.y), Vector3(rect.size.x, 0.44, rect.size.y), tint)
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				cells[Vector2i(x, z)] = true
	# 按直线合并墙段，通路端头共享的边整段留空。
	var lines := {}
	for cell: Vector2i in cells:
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if cells.has(cell + step):
				continue
			var key := Vector2i(0, cell.x + maxi(0, step.x)) if step.x else Vector2i(1, cell.y + maxi(0, step.y))
			if not lines.has(key): lines[key] = []
			lines[key].append(cell.y if step.x else cell.x)
	for key: Vector2i in lines:
		var offsets: Array = lines[key]
		offsets.sort()
		var start: int = offsets[0]
		var stop := start + 1
		for offset: int in offsets.slice(1):
			if offset != stop:
				_wall(parent, key, start, stop)
				start = offset
			stop = offset + 1
		_wall(parent, key, start, stop)

static func _wall(parent: Node3D, line: Vector2i, start: int, stop: int) -> void:
	var mid := (start + stop) * 0.5
	var length := stop - start + 0.12
	var point := Vector3(line.y, 0.55, mid) if line.x == 0 else Vector3(mid, 0.55, line.y)
	var size := Vector3(0.25, 1.1, length) if line.x == 0 else Vector3(length, 1.1, 0.25)
	solid(parent, point, size, WALL)

static func solid(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	block(body, Vector3.ZERO, size, color)
	return body

static func block(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	material.emission_enabled = glow
	material.emission = color
	material.emission_energy_multiplier = 0.55
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh
