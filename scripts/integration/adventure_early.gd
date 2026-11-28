extends RefCounted
## 城堡与洞窟的现场物证。主路发现跟随实物机关，支线拓印由玩家亲自在密室取得。

const BOARD_TEXT := "过我的箭头，三天见海。找到泊星针的人，再也不用问归路。——半尺\n下面有人补了一行：回来再补上日期。\n我把门缝里的湿贝壳压在地图背面，一道海岸线慢慢透了出来。这里离海明明有半年路程。"
const SIGN_OFF := "矿工在正面钉了两枚铜箭：东去送电，北去前厅。西箭头旁刻了一盏熄灭的取样灯。翻到背面，蝎群的足迹爬向高地。\n半尺用虚线把西洞圈成了海湾。矿工在圈里补写：断芯留在取样台。等灯亮了，再给岩芯归档。"
const SIGN_ON := "矿工牌上的两盏灯都亮了。北边前厅通往巨蝎的巢，西边勘验室的取样灯照着三段碎芯。\n半尺把一条海岸画进了矿里。我想去西边拼一拼那些断口，看样本库里有没有他说的海砂。赶路的人可以从前厅继续。"
const ROLE_NOTES := {
	"knight": "这张图还没有署名。等走过这道门，我想把自己的名字写在第一段实线旁。",
	"iron": "我守过城门。闩槽里最新的磨痕朝外，有人从里面一次次推过这扇门。",
	"lan": "路标的箭头刻得深，日期却没刻。我想给后来的人留一条亲脚量过的路。",
	"astra": "湿痕在图背上留下了轮廓。如果泊星针真能指路，下一滴水也该落在这条岸线上。"
}

var story: Node
var world: Node3D
var salt: Node3D
var cliff: Node3D
var downstream: Node3D
var cable: Node3D
var sample: Node3D
var gauge: Node3D
var lamps: Array[MeshInstance3D] = []
var exit_shells: Node3D

func setup(controller: Node) -> void:
	story = controller
	world = story.world
	if story.host.level_id == 1:
		_castle()
	else:
		_cave()

func begin() -> void:
	var character := String(world.get_node("Player").character_id)
	if story.host.level_id == 1:
		story.update_record("castle_board", BOARD_TEXT + "\n\n" + ROLE_NOTES.get(character, ""))
	elif character == "lan":
		story.update_record("cave_sign", _miner_sign(SIGN_OFF))

func _castle() -> void:
	var board: Node3D = story.add_record("castle_board", world, Vector3(1.7, 0, 2.45), "wood", "半尺的冒险板", BOARD_TEXT)
	for i in 3:
		var slip := _box(board, Vector3(0.04 * (i - 1), 0.78 + 0.115 * i, 0.11 + 0.018 * i),
			Vector3(0.58 - 0.055 * i, 0.14, 0.025), [Color("a78856"), Color("c5b17c"), Color("ddc992")][i])
		slip.rotation.z = (i - 1) * 0.13
		_box(slip, Vector3(-0.20, 0.025, 0.019), Vector3(0.032, 0.032, 0.022), Color("574b3c"))
		_box(slip, Vector3(0.04, 0.0, 0.019), Vector3(0.24, 0.016, 0.008), Color("655437"))
	_shell(board, Vector3(-0.48, 0.065, 0.28), 0.38)
	_shore_sound(board)
	salt = story.add_record("courtyard", world, Vector3(8.0, 0, -21.15), "stone", "闸底的盐痕", "闸门升起来，一排贝壳还牢牢长在石头上。最外圈缺的那一瓣，正好贴上我带来的湿壳。\n门外那枚贝壳，和这里的长在同一块岩上。朝着水磨亮的石阶，画下第一段实线。")
	for i in 5:
		var t := float(i)
		_shell(salt, Vector3(0.22 + t * 0.07, 0.065, 0.35 - t * 0.54), 0.23 + (i % 2) * 0.05)
	_box(salt, Vector3(0.38, 0.045, -0.62), Vector3(0.13, 0.025, 2.7), Color("bed9cb"))
	salt.set_available(false)
	cliff = story.add_record("castle_cliff", world.get_node("Regions/HiddenRewardRoom"), Vector3(2.75, 0, 0.8), "stone", "缺角海崖拓片", "我把纸按在盐线下面，用炭条侧锋擦过。纸上露出一座三角海崖，右边少了一角。\n城堡的石匠把崖下的小屋也刻了进去。那里曾经住过人。")
	for stroke in [[-0.12, 0.90, 0.60, 0.33], [0.09, 0.94, -0.56, 0.19], [0.20, 0.89, 0.13, 0.10], [0.25, 0.84, -1.04, 0.12]]:
		var groove := _box(cliff, Vector3(stroke[0], stroke[1], 0.15), Vector3(stroke[3], 0.025, 0.014), Color("e4cfa9"))
		groove.rotation.z = stroke[2]
	cliff.set_available(false)
	world.get_node("RunePuzzle").solved.connect(cliff.set_available.bind(true))
	downstream = story.add_record("castle_exit", world, Vector3(31.65, 0, -38.5), "stone", "通往地下的潮阶", "守门者身后的石阶往地下走。壳的尖端一律朝下，小水沟还在往洞里带沙。\n我把半尺写的“三天”划掉，沿水迹往下画。海还活着。")
	exit_shells = Node3D.new()
	downstream.add_child(exit_shells)
	for i in 4:
		_shell(exit_shells, Vector3(-0.47 - i * 0.09, 0.06, 0.58 - i * 0.54), 0.23)
	downstream.set_available(false)
	world.room_completed.connect(_castle_completed)
	world.exit_unlocked.connect(_castle_exit_open)

func _castle_completed(id: StringName) -> void:
	if id == &"l1_crossroads":
		salt.set_available(true)
		story.discover("courtyard")

func _castle_exit_open() -> void:
	downstream.set_available(true)
	exit_shells.create_tween().set_trans(Tween.TRANS_SINE).tween_property(exit_shells, "position:z", -0.7, 2.0)
	story.discover("castle_exit")

func _cave() -> void:
	var signpost: Node3D = story.add_record("cave_sign", world, Vector3(-7.4, 0, -30.65), "wood", "矿工的双面路牌", SIGN_OFF)
	for x: float in [-0.28, 0.28]:
		lamps.append(_box(signpost, Vector3(x, 1.25, 0.2), Vector3(0.13, 0.14, 0.09), Color("504832")))
	for path in ["Gates/AntechamberSouth", "Gates/Vault"]:
		var housing := _box(world.get_node(path), Vector3(-2.05, 1.6, 0.18), Vector3(0.38, 0.47, 0.3), Color("514839"))
		lamps.append(_box(housing, Vector3(0, 0, 0.17), Vector3(0.24, 0.31, 0.08), Color("504832")))
	cable = story.add_record("relay", world, Vector3(30.2, 0, -32.0), "metal", "岩顶的系船环", "通电后，前厅的闸灯和勘验室的取样灯一齐亮起。头顶岩缝里，三只铜环穿着同一根涨满盐花的缆绳。\n河水可以漫进山洞，可谁会把船拴在矿井的天花板上？")
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.21
		ring.outer_radius = 0.31
		ring.rings = 16
		ring.ring_segments = 8
		var eye := _piece(cable, ring, Vector3((i - 1) * 0.62, 1.65, -0.18), Color("b17950"))
		eye.rotation.x = PI * 0.5
	_box(cable, Vector3(0, 1.62, -0.19), Vector3(1.86, 0.065, 0.085), Color("c8b998"))
	cable.set_available(false)
	sample = story.add_record("cave_sample", world.get_node("Regions/Vault"), Vector3(2.85, 0, 0.65), "stone", "样本库的矿层切片", "黑色矿脉在一条细线上齐齐截断。另一面是海滩才有的白砂，里面夹着一片贝壳。两面严丝合缝。\n我把它们拓在同一张纸上：这条岸不是被冲进洞里的，是被接到了这里。")
	for i in 3:
		_box(sample, Vector3(0.02, 0.44 + i * 0.08, 0.23), Vector3(0.62, 0.06, 0.10), [Color("3f4745"), Color("e0ceb0"), Color("66675c")][i])
	sample.set_available(false)
	world.get_node("Gates/Vault").opened.connect(func(_id: StringName) -> void: sample.set_available(true))
	var nest: Node3D = story.add_record("cave_nest", world, Vector3(16.0, 0, -55.0), "stone", "被截断的蝎巢", "结壳的巢床从中央断开，里面那半截贴着海砂。断面连一根被拉长的蛛丝也没有。\n巨蝎把幼壳全拢在剩下的半边。它守的是家。是什么把另一半的土地搬走了？")
	# 地面两段同心的巢丝止于切面，两种底色把断层显出来。
	for side: float in [-1.0, 1.0]:
		var bed := _box(nest, Vector3(side * 0.32, 0.045, 0.66), Vector3(0.52, 0.05, 0.65), Color("857661") if side < 0 else Color("d1bf99"))
		for i in 3:
			var strand := _box(bed, Vector3(0, 0.035, (i - 1) * 0.16), Vector3(0.42, 0.022, 0.026), Color("dfd7ac"))
			strand.rotation.y = side * 0.22
	gauge = story.add_record("cave_gauge", world, Vector3(15.8, 0, -83.55), "stone", "水道尽头的陵墓刻度", "巨蝎身后的暗河碰到了一扇陵墓石门。门边刻着一列水尺，最高的刻痕朝向上游，水下传来了三记敲击。\n如果上游还有人能改动水位，那里一定也留着土地为什么移动的线索。")
	for i in 5:
		_box(gauge, Vector3(-0.15, 0.35 + i * 0.13, 0.24), Vector3(0.23 if i % 2 == 0 else 0.12, 0.025, 0.035), Color("c2ab78"))
	gauge.set_available(false)
	world.relay_powered.connect(_power_cave)
	world.exit_unlocked.connect(_cave_exit_open)

func _power_cave() -> void:
	story.update_record("cave_sign", _miner_sign(SIGN_ON))
	if story.has_evidence("cave_sign"):
		story.discover("cave_sign")
	for lamp in lamps:
		var material := lamp.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color("ffc576")
		material.albedo_color = material.emission
	cable.set_available(true)
	story.discover("relay")

func _miner_sign(body: String) -> String:
	if world.get_node("Player").character_id == "lan":
		return body + "\n\n这些足印是往上爬的。要是前面真有海，蝎群倒先知道了。"
	return body

func _cave_exit_open() -> void:
	gauge.set_available(true)
	story.discover("cave_nest")
	story.discover("cave_gauge")

func _piece(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	parent.add_child(piece)
	piece.position = at
	return piece

func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _piece(parent, box, at, tint)

## 壳面用扇骨围成低拱，同一个轮廓可以从门槛一直认到洞窟入口。
func _shell(parent: Node3D, at: Vector3, radius: float) -> void:
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		fan.add_vertex(Vector3(0, radius * 0.08, 0))
		for k in [i, i + 1]:
			var angle := lerpf(-1.02, 1.02, k / 14.0)
			var ridge := 1.0 if k % 2 == 0 else 0.84
			fan.add_vertex(Vector3(sin(angle) * radius * ridge, radius * (0.31 if k % 2 else 0.17), cos(angle) * radius * ridge))
	fan.generate_normals()
	var shell := _piece(parent, fan.commit(), at, Color("ffdec2"))
	(shell.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED

## 短促的两次潮涌只在玩家走近门槛时播放，音量随全局音效设置。
func _shore_sound(board: Node3D) -> void:
	var rate := 11025
	var samples := rate * 3
	var data := PackedByteArray()
	data.resize(samples * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 2317
	var filtered := 0.0
	for i in samples:
		var time := float(i) / rate
		filtered = 0.91 * filtered + 0.09 * random.randf_range(-1, 1)
		var wash := sin(PI * time / 3.0) * (0.55 + 0.45 * sin(TAU * time / 1.8))
		data.encode_s16(i * 2, roundi(30000.0 * filtered * wash))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = -8.0
	board.add_child(sound)
	var shore := Area3D.new()
	shore.collision_layer = 0
	shore.collision_mask = world.get_node("Player").collision_layer
	board.add_child(shore)
	var radius := SphereShape3D.new()
	radius.radius = 2.6
	var area_shape := CollisionShape3D.new()
	area_shape.shape = radius
	shore.add_child(area_shape)
	shore.body_entered.connect(func(body: Node3D) -> void:
		if body == world.get_node("Player") and world.can_process(): sound.play())
	shore.body_exited.connect(func(body: Node3D) -> void:
		if body == world.get_node("Player"): sound.stop())
