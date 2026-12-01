extends RefCounted
## 城堡与洞窟的现场物证。主路发现跟随实物机关，支线拓印由玩家亲自在密室取得。

var story: Node
var world: Node3D
var salt: Node3D
var cliff: Node3D
var downstream: Node3D
var cable: Node3D
var sample: Node3D
var gauge: Node3D
var nest: Node3D
var lamps: Array[MeshInstance3D] = []
var exit_shells: Node3D

func setup(controller: Node) -> void:
	story = controller
	world = story.world
	if story.host.level_id == 1:
		_castle()
	else:
		_cave()

func _castle() -> void:
	var board: Node3D = story.add_record("castle_board", world, Vector3(1.7, 0, 2.45), "wood")
	for i in 3:
		var slip := _box(board, Vector3(0.04 * (i - 1), 0.78 + 0.115 * i, 0.11 + 0.018 * i),
			Vector3(0.58 - 0.055 * i, 0.14, 0.025), [Color("a78856"), Color("c5b17c"), Color("ddc992")][i])
		slip.rotation.z = (i - 1) * 0.13
		_box(slip, Vector3(-0.20, 0.025, 0.019), Vector3(0.032, 0.032, 0.022), Color("574b3c"))
		_box(slip, Vector3(0.04, 0.0, 0.019), Vector3(0.24, 0.016, 0.008), Color("655437"))
	_shell(board, Vector3(-0.48, 0.065, 0.28), 0.38)
	_shore_sound(board)
	salt = story.add_record("courtyard", world, Vector3(8.0, 0, -21.15), "stone")
	for i in 5:
		var t := float(i)
		_shell(salt, Vector3(0.22 + t * 0.07, 0.065, 0.35 - t * 0.54), 0.23 + (i % 2) * 0.05)
	_box(salt, Vector3(0.38, 0.045, -0.62), Vector3(0.13, 0.025, 2.7), Color("bed9cb"))
	salt.set_available(false)
	cliff = story.add_record("castle_cliff", world.get_node("Regions/HiddenRewardRoom"), Vector3(2.75, 0, 0.8), "stone")
	for stroke in [[-0.12, 0.90, 0.60, 0.33], [0.09, 0.94, -0.56, 0.19], [0.20, 0.89, 0.13, 0.10], [0.25, 0.84, -1.04, 0.12]]:
		var groove := _box(cliff, Vector3(stroke[0], stroke[1], 0.15), Vector3(stroke[3], 0.025, 0.014), Color("e4cfa9"))
		groove.rotation.z = stroke[2]
	cliff.set_available(false)
	world.get_node("RunePuzzle").solved.connect(cliff.set_available.bind(true))
	downstream = story.add_record("castle_exit", world, Vector3(31.65, 0, -38.5), "stone")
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
	var signpost: Node3D = story.add_record("cave_sign", world, Vector3(-7.4, 0, -30.65), "metal")
	for x: float in [-0.28, 0.28]:
		lamps.append(_box(signpost, Vector3(x, 1.25, 0.2), Vector3(0.13, 0.14, 0.09), Color("504832")))
	for path in ["Gates/AntechamberSouth", "Gates/Vault"]:
		var housing := _box(world.get_node(path), Vector3(-2.05, 1.6, 0.18), Vector3(0.38, 0.47, 0.3), Color("514839"))
		lamps.append(_box(housing, Vector3(0, 0, 0.17), Vector3(0.24, 0.31, 0.08), Color("504832")))
	cable = story.add_record("relay", world, Vector3(30.2, 0, -32.0), "metal")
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
	sample = story.add_record("cave_sample", world.get_node("Regions/Vault"), Vector3(2.85, 0, 0.65), "stone")
	for i in 3:
		_box(sample, Vector3(0.02, 0.44 + i * 0.08, 0.23), Vector3(0.62, 0.06, 0.10), [Color("3f4745"), Color("e0ceb0"), Color("66675c")][i])
	sample.set_available(false)
	world.get_node("Gates/Vault").opened.connect(func(_id: StringName) -> void: sample.set_available(true))
	nest = story.add_record("cave_nest", world, Vector3(16.0, 0, -55.0), "stone")
	nest.set_available(false)
	# 地面两段同心的巢丝止于切面，两种底色把断层显出来。
	for side: float in [-1.0, 1.0]:
		var bed := _box(nest, Vector3(side * 0.32, 0.045, 0.66), Vector3(0.52, 0.05, 0.65), Color("857661") if side < 0 else Color("d1bf99"))
		for i in 3:
			var strand := _box(bed, Vector3(0, 0.035, (i - 1) * 0.16), Vector3(0.42, 0.022, 0.026), Color("dfd7ac"))
			strand.rotation.y = side * 0.22
	gauge = story.add_record("cave_gauge", world, Vector3(15.8, 0, -83.55), "stone")
	for i in 5:
		_box(gauge, Vector3(-0.15, 0.35 + i * 0.13, 0.24), Vector3(0.23 if i % 2 == 0 else 0.12, 0.025, 0.035), Color("c2ab78"))
	gauge.set_available(false)
	world.relay_powered.connect(_power_cave)
	world.exit_unlocked.connect(_cave_exit_open)

func _power_cave() -> void:
	story.update_record("cave_sign", "powered")
	for lamp in lamps:
		var material := lamp.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color("ffc576")
		material.albedo_color = material.emission
	cable.set_available(true)
	story.discover("relay")
	story.react("relay")

func _cave_exit_open() -> void:
	nest.set_available(true)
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
