extends RefCounted
## 用同一组地面边界生成墙，避免拐角出现地面和碰撞不一致。

const FLOOR := Color("#52483b")
const WALL := Color("#756451")
const BRASS := Color("#b88c50")
const ROOMS := {
	&"A": Rect2i(-6, 19, 12, 9),
	&"B": Rect2i(-8, 9, 16, 10),
	&"C": Rect2i(-26, -1, 14, 19),
	&"D": Rect2i(-9, -24, 17, 12),
	&"E": Rect2i(12, -18, 11, 36),
	&"F": Rect2i(23, -1, 7, 8),
	&"G": Rect2i(-13, -64, 26, 16),
	&"H": Rect2i(-5, -77, 10, 8),
	&"I": Rect2i(-25, -15, 13, 10),
	&"J": Rect2i(-33, -12, 6, 8),
	&"K": Rect2i(-9, -42, 17, 13),
	&"L": Rect2i(11, -40, 8, 9),
}
const NAMES := {
	&"A": "搜救旧线", &"B": "沉城前庭", &"C": "翻覆宴厅", &"D": "配灯司",
	&"E": "东侍从廊", &"F": "救援龛", &"G": "王座厅", &"H": "夜炉地缝",
	&"I": "王令廊", &"J": "藏品室", &"K": "祭灯所", &"L": "储烬间",
}
const OPTIONAL := [&"F", &"J", &"L"]
const PASSAGES := {
	&"BC": Rect2i(-12, 11, 4, 5), &"BE": Rect2i(8, 11, 4, 5),
	&"CI": Rect2i(-23, -5, 4, 4), &"ID": Rect2i(-12, -15, 3, 3),
	&"DE": Rect2i(8, -17, 4, 4), &"IJ": Rect2i(-27, -10, 2, 3),
	&"DK": Rect2i(-5, -29, 9, 5), &"KG": Rect2i(-5, -48, 9, 6),
	&"KL": Rect2i(8, -37, 3, 4), &"GH": Rect2i(-4, -69, 8, 5),
}
## 门数据依次是中心、净宽、是否横向旋转、初始开关和持久锁原因。
const GATES := {
	&"AB": [Vector2(0, 19), 12.0, false, true, "前庭交战"],
	&"BC": [Vector2(-8, 13.5), 5.0, true, false, "前庭清场并点灯"],
	&"BE": [Vector2(8, 13.5), 5.0, true, false, "前庭清场并点灯"],
	&"CI": [Vector2(-21, -1), 4.0, false, false, "宴厅守卫尚在"],
	&"DK": [Vector2(-0.5, -24), 9.0, false, false, "配灯盘尚未定线"],
	&"KG": [Vector2(-0.5, -42), 9.0, false, false, "祭灯所交战"],
	&"KL": [Vector2(8, -35), 4.0, true, false, "分压井未供光或守卫尚在"],
	&"GH": [Vector2(0, -64), 8.0, false, false, "调查破碎的日蚀冠"],
}

static func room_at(point: Vector2) -> StringName:
	for id: StringName in ROOMS:
		if Rect2(ROOMS[id]).has_point(point): return id
	return &""

static func build(parent: Node3D) -> void:
	var cells := {}
	var footprints: Array = ROOMS.values() + PASSAGES.values()
	for rect: Rect2i in footprints:
		var tint := FLOOR
		if rect == ROOMS[&"A"]: tint = Color("#56504a")
		if rect == ROOMS[&"C"]: tint = Color("#644933")
		if rect == ROOMS[&"E"]: tint = Color("#3c4445")
		if rect == ROOMS[&"K"]: tint = Color("#51423e")
		if rect == ROOMS[&"G"]: tint = Color("#48352f")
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
	var body := solid(parent, point, size, WALL)
	block(body, Vector3(0, 0.53, 0), Vector3(size.x, 0.08, size.z), WALL.lightened(0.12))

## 日常杂物与战斗掩体都有实体底座，装饰不在行走平面创建额外碰撞。
static func furnish(parent: Node3D) -> void:
	var crates := [
		[Vector3(-3.75, 0, 24), Vector3(1.4, 1.23, 1.1)], [Vector3(4.4, 0, 25.5), Vector3(1.0, 0.75, 1.0)],
		[Vector3(-5.4, 0, 11.7), Vector3(2.25, 1.35, 0.94)], [Vector3(5.5, 0, 11.3), Vector3(2.2, 1.36, 1.1)],
		[Vector3(-24.25, 0, 12), Vector3(1.4, 1.28, 2.3)], [Vector3(-21.6, 0, 7.4), Vector3(2.6, 1.35, 1.28)],
		[Vector3(-14.2, 0, 5.2), Vector3(1.65, 1.38, 3.0)], [Vector3(-23.7, 0, 1.3), Vector3(1.6, 1.32, 1.8)],
		[Vector3(28.7, 0, 5.6), Vector3(1.5, 1.0, 1.1)], [Vector3(-31.8, 0, -5.0), Vector3(1.2, 1.1, 1.4)],
		[Vector3(-31.8, 0, -11.0), Vector3(1.4, 1.2, 1.1)], [Vector3(-4.2, 0, -39.8), Vector3(2.35, 1.35, 1.1)],
		[Vector3(3.5, 0, -36.6), Vector3(2.3, 1.38, 1.2)], [Vector3(16.8, 0, -32.3), Vector3(1.8, 1.1, 1.3)],
		[Vector3(18.0, 0, -36.5), Vector3(1.2, 1.22, 1.3)],
	]
	for entry in crates: crate(parent, entry[0], entry[1])
	for entry in [
		[Vector3(14.5, 0.67, 7.5), Vector3(3.3, 1.34, 1.35)],
		[Vector3(20.2, 0.67, -7.3), Vector3(3.1, 1.34, 1.45)],
		[Vector3(-18.15, 0.77, -8.1), Vector3(1.35, 1.54, 2.8)],
		[Vector3(-7.6, 0.65, -20.2), Vector3(1.1, 1.3, 3.0)],
		[Vector3(-6.1, 0.78, -34.7), Vector3(1.45, 1.56, 2.0)],
	]:
		solid(parent, entry[0], entry[1], WALL.darkened(0.09))
	for at in [Vector3(-5.2, 0, -56.1), Vector3(6.3, 0, -56.1), Vector3(-8.6, 0, -60.0), Vector3(9.3, 0, -60.0)]:
		var pillar := solid(parent, at + Vector3.UP * 1.5, Vector3(1.55, 3.0, 1.55), WALL)
		pillar.add_to_group("camera_occluders")
		pillar.set_meta("camera_fade_limit", 0.34)
		for y in [-1.35, 1.35]:
			block(pillar, Vector3(0, y, 0), Vector3(1.58, 0.13, 1.58), BRASS.darkened(0.28))
	block(parent, Vector3(0, 0.018, -58.0), Vector3(4.6, 0.027, 11.2), Color("#713b31"))
	block(parent, Vector3(-2.3, 0.03, -70.8), Vector3(0.23, 0.051, 10.9), BRASS, true)
	block(parent, Vector3(0, 0.023, 22.0), Vector3(2.15, 0.035, 10.1), Color("#78715b"))

static func crate(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var box := solid(parent, at + Vector3.UP * size.y * 0.5, size, Color("#725039"))
	for x in [-size.x * 0.30, size.x * 0.30]:
		block(box, Vector3(x, 0, size.z * 0.505), Vector3(0.09, size.y, 0.018), BRASS.darkened(0.28))
	block(box, Vector3(0, size.y * 0.48, 0), Vector3(size.x, 0.046, size.z), Color("#a0774c"))

static func solid(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_mask = 0
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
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
