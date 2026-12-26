extends RefCounted
## 用同一组地面边界生成墙，避免拐角出现地面和碰撞不一致。

const FLOOR := Color("#363238")
const WALL := Color("#302c32")
const BRASS := Color("#96713c")
const MASONRY := preload("res://scenes/dungeon/level05/palace_stone.gdshader")
const ROOMS := {
	&"A": Rect2i(-6, 19, 12, 9),
	&"B": Rect2i(-8, 4, 16, 15),
	&"C": Rect2i(-29, -1, 17, 20),
	&"D": Rect2i(-9, -24, 17, 12),
	&"E": Rect2i(12, -18, 11, 36),
	&"F": Rect2i(23, -1, 7, 8),
	&"G": Rect2i(-16, -101, 32, 18),
	&"H": Rect2i(-5, -112, 10, 8),
	&"I": Rect2i(-25, -15, 13, 10),
	&"J": Rect2i(-33, -12, 6, 8),
	&"K": Rect2i(-12, -60, 20, 16),
	&"L": Rect2i(-24, -55, 9, 10),
	&"N": Rect2i(-9,-80,18,17),
	&"O": Rect2i(11,-58,15,16),
	&"M": Rect2i(-10, -44, 20, 20),
}
const NAMES := {
	&"A": "搜救旧线", &"B": "沉城前庭", &"C": "翻覆宴厅", &"D": "传灯前室",
	&"E": "东侍从廊", &"F": "救援龛", &"G": "王座厅", &"H": "夜炉地缝",
	&"I": "王令廊", &"J": "藏品室", &"K": "祭灯所", &"L": "储烬间", &"M": "回声礼厅", &"N": "寝殿", &"O": "冠影巢",
}
const OPTIONAL := [&"C", &"I", &"J", &"L", &"O"]
## 正式房间名下的真实足迹。边墙、区域识别和地图共同使用这些数据。
const FOOTPRINTS := {
	&"C": [Rect2i(-27, -1, 14, 6), Rect2i(-29, 5, 17, 11), Rect2i(-27, 16, 14, 3)],
	&"G": [Rect2i(-13, -101, 26, 5), Rect2i(-16, -96, 32, 9), Rect2i(-11, -87, 22, 4)],
	&"K": [Rect2i(-9, -60, 16, 8), Rect2i(-12, -52, 20, 8)],
	&"M": [Rect2i(-3, -32, 6, 8), Rect2i(-10, -40, 5, 12), Rect2i(5, -40, 5, 12),
		Rect2i(-3, -44, 6, 6), Rect2i(-5, -32, 2, 3), Rect2i(3, -32, 2, 3),
		Rect2i(-5, -40, 2, 2), Rect2i(3, -40, 2, 2), Rect2i(-5, -36, 10, 2)],
}
const PASSAGES := {
	&"BC": Rect2i(-12, 11, 4, 5), &"BE": Rect2i(8, 11, 4, 5),
	&"CI": Rect2i(-23, -5, 4, 4), &"ID": Rect2i(-12, -15, 3, 3),
	&"DE": Rect2i(8, -17, 4, 4), &"IJ": Rect2i(-27, -10, 2, 3),
	&"KN": Rect2i(-5,-63,9,3), &"NG": Rect2i(-5,-83,9,3),
	&"KL": Rect2i(-15,-52,3,4), &"KO": Rect2i(8, -52, 3, 4), &"GH": Rect2i(-4, -104, 8, 3),
}
## 门数据依次是中心、净宽、是否横向旋转、初始开关和持久锁原因。
const GATES := {
	&"AB": [Vector2(0, 19), 12.0, false, true, "前庭交战"],
	&"BC": [Vector2(-8, 13.5), 5.0, true, false, "前庭清场并点灯"],
	&"BE": [Vector2(8, 13.5), 5.0, true, false, "前庭清场并点灯"],
	&"CI": [Vector2(-21, -1), 4.0, false, false, "宴厅守卫尚在"],
	&"DM": [Vector2(0, -24), 6.0, false, false, "完成三拍传烛，并在东路救援龛取得寝殿灯谱"],
	&"MK": [Vector2(0, -44), 6.0, false, false, "开宴后送火过桥，王阶不能空"],
	&"NG": [Vector2(-0.5,-80),9.0,false,false,"按灯谱完成寝殿灯阵"],
	&"KO": [Vector2(8,-50),4.0,true,false,"驱散祭灯所的冠影"],
	&"KN": [Vector2(-0.5, -60), 9.0, false, false, "祭灯所交战"],
	&"KL": [Vector2(-12, -50), 4.0, true, false, "本轮第一次送火即成功，再清除祭灯所守卫"],
	&"GH": [Vector2(0, -101), 8.0, false, false, "调查破碎的日蚀冠"],
}

static func room_at(point: Vector2) -> StringName:
	for id: StringName in ROOMS:
		if not Rect2(ROOMS[id]).has_point(point): continue
		for rect: Rect2i in FOOTPRINTS.get(id, [ROOMS[id]]):
			if Rect2(rect).has_point(point): return id
	return &""

static func build(parent: Node3D) -> void:
	var cells := {}
	var colors := {&"C": Color("#3d3238"), &"D": Color("#343b38"), &"E": Color("#303438"),
		&"G": Color("#29232c"), &"K": Color("#35303a"), &"M": Color("#303a3c")}
	for id: StringName in ROOMS:
		for rect: Rect2i in FOOTPRINTS.get(id, [ROOMS[id]]):
			_floor(parent, cells, rect, colors.get(id, FLOOR))
	for rect: Rect2i in PASSAGES.values():
		_floor(parent, cells, rect, FLOOR)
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

static func _floor(parent: Node3D, cells: Dictionary, rect: Rect2i, tint: Color) -> void:
	var center := Rect2(rect).get_center()
	solid(parent, Vector3(center.x, -0.22, center.y), Vector3(rect.size.x, 0.44, rect.size.y), tint, true)
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			cells[Vector2i(x, z)] = true

static func _wall(parent: Node3D, line: Vector2i, start: int, stop: int) -> void:
	var mid := (start + stop) * 0.5
	var length := stop - start + 0.12
	var point := Vector3(line.y, 0.55, mid) if line.x == 0 else Vector3(mid, 0.55, line.y)
	var size := Vector3(0.25, 1.1, length) if line.x == 0 else Vector3(length, 1.1, 0.25)
	var body := solid(parent, point, size, WALL, true)
	block(body, Vector3(0, 0.49, 0), Vector3(size.x * 1.05, 0.11, size.z * 1.05), Color("#81746c"))
	block(body, Vector3(0, -0.10, 0), Vector3(size.x * 1.08, 0.055, size.z * 1.08), Color("#95734c"))

static func solid(parent: Node3D, at: Vector3, size: Vector3, color: Color, stone := false) -> StaticBody3D:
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
	var mesh := block(body, Vector3.ZERO, size, color)
	if stone:
		var masonry := ShaderMaterial.new()
		masonry.shader = MASONRY
		masonry.set_shader_parameter("stone", color)
		mesh.material_override = masonry
	return body

static func block(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	material.metallic = 0.68 if color == BRASS else 0.0
	material.roughness = 0.55 if color == BRASS else 0.88
	material.emission_enabled = glow
	material.emission = color
	material.emission_energy_multiplier = 0.55
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh
