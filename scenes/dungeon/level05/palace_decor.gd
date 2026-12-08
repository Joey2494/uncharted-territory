extends RefCounted
## 按房间用途摆放遗存。命中障碍的形状与看见的台身、屏风和断柱一致。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const Art = preload("res://addons/ziyuan_level05/art.gd")
const STONE := Color("#6e6970")
const BONE := Color("#b6aca0")
const GOLD := Color("#c39863")
const WOOD := Color("#5d3836")
const BROCADE := Color("#672e3c")
const COPPER := Color("#47645e")

static func build(parent: Node3D) -> void:
	# 搜救线上的倒伏碑座。前庭屏风留出正面开灯路和两个侧翼。
	_slab(parent, "SalvageStone", Vector3(-3.8, 0, 24.2), Vector3(2.2, 0.88, 0.93), -0.35)
	_screen(parent, Vector3(-5.05, 0, 11.9), 2.9, -0.15)
	_screen(parent, Vector3(5.05, 0, 11.65), 2.75, 0.34)
	_carpet(parent, Vector3(0, 0.022, 21.8), Vector2(2.4, 9.0), Color("#464f51"))

	# 宴厅的两张翻桌错开，守卫可从两侧绕行。正中的红毡保留通路。
	banquet_table(parent, Vector3(-22.5, 0, 12.45), 3.85, -0.20)
	banquet_table(parent, Vector3(-21.95, 0, 7.35), 3.15, 0.19)
	_pedestal(parent, "OverturnedWineJar", Vector3(-14.75, 0, 8.1), 0.56, 1.04, WOOD)
	_carpet(parent, Vector3(-17.8, 0.023, 7.85), Vector2(2.2, 13.5), BROCADE)
	_slab(parent, "RoyalInscriptionFragment", Vector3(-18.1, 0, -8.0), Vector3(1.38, 1.50, 2.45), 0.16)
	_candle(parent, Vector3(-16.3, 0.05, 2.25))
	_candle(parent, Vector3(-23.65, 0.05, 15.4))

	# 东廊有帷架、贮水陶罐和局部缺口。大小与位置一起给避光路线让路。
	_screen(parent, Vector3(14.1, 0, 7.55), 2.85, 0.05)
	_pedestal(parent, "ServantWaterUrn", Vector3(20.25, 0, -7.35), 0.96, 1.24, COPPER)
	_pedestal(parent, "RescueWaterUrn", Vector3(28.7, 0, 5.6), 0.62, 0.97, COPPER)

	# 传灯前室留出地印连线。礼厅被断桥、两段洼水和北边的王席分成几个明确站区。
	_slab(parent, "LamplighterBench", Vector3(-7.35, 0, -20.2), Vector3(1.15, 1.18, 2.65), 0)
	for z in [-37.0, -33.0]:
		Layout.block(parent, Vector3(0, -0.37, z), Vector3(9.7, 0.07, 1.84), Color("#254a53"))
	for x in [-2.28, 2.28]:
		_candle(parent, Vector3(x, 0, -43.0))
	for at: Vector3 in [Vector3(-8.8, 0, -33.7), Vector3(8.75, 0, -33.4)]:
		_pedestal(parent, "CourtStandingLampBase", at, 0.5, 0.92, STONE)
		_candle(parent, at + Vector3.UP * 0.92)

	# 石祭案和香炉隔开两名守卫。北侧缩窄的门道把玩家引回中间。
	altar(parent, Vector3(-4.05, 0, -54.25), 2.65)
	altar(parent, Vector3(3.7, 0, -51.5), 2.82)
	_pedestal(parent, "VotiveBasin", Vector3(-6.7, 0, -49.3), 0.72, 1.03, STONE)
	_candle(parent, Vector3(-1.7, 0, -53.85))
	_candle(parent, Vector3(5.65, 0, -49.4))

	# 王座厅前窄后阔，屏风遮住一侧来弹，断柱之间留下可绕行的侧翼。
	_carpet(parent, Vector3(0, 0.022, -73.0), Vector2(4.4, 11.4), Color("#713944"))
	_screen(parent, Vector3(-7.35, 0, -69.8), 3.38, -0.24)
	_screen(parent, Vector3(8.35, 0, -71.8), 3.18, 0.42)
	_pillar(parent, Vector3(-5.5, 0, -73.05), 2.18)
	_pillar(parent, Vector3(6.8, 0, -74.3), 2.76)
	_pillar(parent, Vector3(-8.25, 0, -76.95), 1.37)
	_slab(parent, "BrokenSeatDais", Vector3(-5.0, 0, -77.5), Vector3(2.65, 0.88, 1.3), -0.22)
	Layout.block(parent, Vector3(-2.3, 0.03, -85.8), Vector3(0.23, 0.051, 10.9), Layout.BRASS, true)

static func banquet_table(parent: Node3D, at: Vector3, width: float, yaw := 0.0) -> StaticBody3D:
	var hitbox := Vector3(width, 1.16, 0.99)
	var fixture := _cover(parent, "FallenBanquetTable", at, hitbox, WOOD)
	fixture.rotation.y = yaw
	for x in [-width * 0.39, width * 0.39]:
		Layout.block(fixture, Vector3(x, 0, -0.59), Vector3(0.18, 1.16, 0.28), WOOD.lightened(0.16))
	for y in [-0.43, 0.36]:
		Layout.block(fixture, Vector3(0, y, 0.503), Vector3(width * 0.97, 0.09, 0.04), GOLD)
	Layout.block(fixture, Vector3(width * 0.11, 0.53, 0.13), Vector3(width * 0.52, 0.11, 0.76), BROCADE)
	var pewter := Art.material(Color("#94918e"), true)
	Art.rod(fixture, Vector3(-width * 0.22, 0.59, 0.18), Vector3(-width * 0.22, 0.64, 0.18), 0.27, pewter)
	var goblet := Art.rod(fixture, Vector3(width * 0.32, 0.6, 0.12), Vector3(width * 0.32, 0.82, 0.12), 0.07, pewter, 1.7)
	goblet.rotation.z = 0.26
	return fixture

static func altar(parent: Node3D, at: Vector3, width: float) -> StaticBody3D:
	var body := _cover(parent, "StoneVotiveAltar", at, Vector3(width, 0.93, 1.27), STONE, true)
	Layout.block(body, Vector3(0, 0.425, 0), Vector3(width * 1.05, 0.11, 1.34), BONE)
	for x in [-width * 0.37, 0.0, width * 0.37]:
		Layout.block(body, Vector3(x, 0.01, 0.65), Vector3(0.10, 0.69, 0.048), GOLD)
	_candle(body, Vector3(-width * 0.3, 0.485, 0))
	_candle(body, Vector3(width * 0.3, 0.485, 0))
	return body

static func _screen(parent: Node3D, at: Vector3, width: float, yaw: float) -> void:
	var screen := _cover(parent, "CeremonialScreen", at, Vector3(width, 1.47, 0.33), BROCADE)
	screen.rotation.y = yaw
	var gold := Art.material(GOLD, true)
	for x in [-0.46, -0.16, 0.16, 0.46]:
		Layout.block(screen, Vector3(width * x, 0.016, 0), Vector3(0.11, 1.6, 0.42), WOOD.lightened(0.14))
	Art.ring(screen, Vector3(0, 0.13, 0.185), 0.32, 0.036, gold).rotation.x = PI / 2
	Layout.block(screen, Vector3(0, 0.64, 0), Vector3(width, 0.103, 0.39), GOLD)
	screen.add_to_group("camera_occluders")
	screen.set_meta("camera_fade_limit", 0.45)

static func _slab(parent: Node3D, title: String, at: Vector3, size: Vector3, yaw: float) -> void:
	var body := _cover(parent, title, at, size, STONE, true)
	body.rotation.y = yaw
	Layout.block(body, Vector3(0, size.y * 0.49, 0), Vector3(size.x, 0.09, size.z), BONE.darkened(0.12))
	for i in 3:
		var line := Layout.block(body, Vector3((i - 1) * size.x * 0.18, 0.085, size.z * 0.505),
			Vector3(size.x * 0.08, size.y * 0.47, 0.03), GOLD)
		line.rotation.z = 0.29 * (i - 1)

static func _pillar(parent: Node3D, at: Vector3, height: float) -> void:
	var root := _pedestal(parent, "BrokenThroneColumn", at, 0.71, height, STONE)
	Layout.block(root, Vector3(0, 0.12, 0), Vector3(1.58, 0.22, 1.58), BONE)
	var metal := Art.material(GOLD, true)
	Art.ring(root, Vector3.UP * 0.26, 0.71, 0.043, metal)
	for i in 8:
		var angle := i * TAU / 8
		var outset := Vector3(cos(angle), 0, sin(angle)) * 0.66
		Art.rod(root, outset + Vector3.UP * 0.27, outset + Vector3.UP * (height - 0.04), 0.065, Art.material(BONE.darkened(0.2)))
	root.add_to_group("camera_occluders")
	root.set_meta("camera_fade_limit", 0.38)

static func _cover(parent: Node3D, name: String, at: Vector3, size: Vector3, color: Color, stone := false) -> StaticBody3D:
	var body := Layout.solid(parent, at + Vector3.UP * size.y * 0.5, size, color, stone)
	body.name = name
	body.add_to_group("palace_cover")
	return body

static func _pedestal(parent: Node3D, name: String, at: Vector3, radius: float, height: float, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.position = at
	body.collision_mask = 0
	parent.add_child(body)
	body.add_to_group("palace_cover")
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = height * 0.5
	body.add_child(collider)
	Art.rod(body, Vector3.ZERO, Vector3.UP * height, radius, Art.material(color))
	Art.ring(body, Vector3.UP * (height - 0.075), radius * 0.94, 0.042, Art.material(GOLD, true))
	return body

static func _carpet(parent: Node3D, at: Vector3, size: Vector2, dye: Color) -> void:
	Layout.block(parent, at, Vector3(size.x, 0.02, size.y), dye)
	for side in [-1, 1]:
		Layout.block(parent, at + Vector3(side * (size.x * 0.5 - 0.075), 0.015, 0),
			Vector3(0.065, 0.017, size.y), GOLD.darkened(0.22))

static func _candle(parent: Node3D, at: Vector3) -> void:
	var wax := Art.material(Color("#f6d4a1"))
	Art.rod(parent, at, at + Vector3.UP * 0.33, 0.075, wax, 0.8)
	Art.ellipsoid(parent, at + Vector3.UP * 0.41, Vector3(0.12, 0.24, 0.12), Art.material(Color("#ffd39a"), false, true))
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 0.52
	light.light_color = Color("#ffc890")
	light.light_energy = 0.53
	light.omni_range = 4.5
	parent.add_child(light)
