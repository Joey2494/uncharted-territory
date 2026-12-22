extends RefCounted
const ROYAL_SITE := preload("res://scripts/integration/royal_ruin_site.gd")
## 旧王城与洞窟的现场物证。主路发现跟随实物机关，支线调查由玩家亲自在密室完成。

var story: Node
var world: Node3D
var salt: Node3D
var cliff: Node3D
var downstream: Node3D
var cable: Node3D
var sample: Node3D
var gauge: Node3D
var nest: Node3D
var coal_cart: Node3D
var _ore_revealed := false
var lamps: Array[MeshInstance3D] = []

func setup(controller: Node) -> void:
	story = controller
	world = story.world
	if story.host.level_id == 1:
		_castle()
	else:
		_cave()

func _castle() -> void:
	world.watch.story = story
	story.add_record("castle_board", world, Vector3(1.7, 0, 2.45), "paper", ROYAL_SITE)
	salt = story.add_record("courtyard", world, Vector3(-2.4, 0, -18.4), "paper", ROYAL_SITE)
	salt.set_available(true)
	cliff = story.add_record("castle_cliff", world.get_node("Regions/HiddenRewardRoom"), Vector3(2.75, 0, 0.8), "stone", ROYAL_SITE)
	cliff.set_available(false)
	world.get_node("RunePuzzle").solved.connect(cliff.set_available.bind(true))
	downstream = story.add_record("castle_exit", world, Vector3(1.65, 0, -65.5), "stone", ROYAL_SITE)
	downstream.set_available(false)
	world.exit_unlocked.connect(_castle_exit_open)

func _castle_exit_open() -> void:
	downstream.set_available(true)
	story.discover("castle_exit")

func _cave() -> void:
	world.dispatch.story = story
	world.get_node("EnergyRelayPuzzle/SurveyBoard").bind_journal(story)
	story.add_record("mine_entry_log", world, Vector3(3.4, 0, -6.9), "metal")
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
	var rescue_log: Node3D = story.add_record("cave_rescue_letter", world.dispatch.cabinet, Vector3(1.22, 0, 0.64), "paper", DrawerLetter)
	world.dispatch.drawer = rescue_log
	sample.set_available(false)
	rescue_log.set_available(false)
	world.get_node("Gates/Vault").opened.connect(func(_id: StringName) -> void:
		sample.set_available(true))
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
	coal_cart = story.add_record("coal_cart_mark", world, Vector3(10.0, 0, -86.0), "metal")
	coal_cart.set_available(false)
	world.relay_powered.connect(_power_cave)
	world.exit_unlocked.connect(_cave_exit_open)
	world.get_node("Boss").died.connect(_reveal_star_coal)

# 与调度柜共用碰撞体，柜前核对配重，右手边另有 E 可展开下层信件。
class DrawerLetter extends "res://scripts/integration/adventure_site.gd":
	const Fit := preload("res://scenes/dungeon/early/fittings.gd")

	func _ready() -> void:
		add_to_group("world_interactables")
		collision_layer = 0
		collision_mask = 0
		var center := Vector3(-.84, .4, -.09)
		_box("Drawer", center, Vector3(.78, .18, .59), Color("644536"))
		_box("Lip", center + Vector3(0, .025, .3), Vector3(.8, .2, .04), Color("b18654"))
		var letter := _box("Letter", center + Vector3(0, .15, .085), Vector3(.61, .05, .39), Color("ead3a3"))
		letter.rotation.x = .32
		_box("Wax", Vector3(0, .043, .07), Vector3(.12, .036, .09), Color("982f2a"), letter)
		Fit.tag(self, Vector3(.07, 1.01, .37), "下层 · 夹信")

func _power_cave() -> void:
	for lamp in lamps:
		var material := lamp.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color("ffc576")
		material.albedo_color = material.emission
	cable.set_available(true)
	story.update_record("cave_sign", "powered")
	story.discover("relay")
	story.react("relay")

func _cave_exit_open() -> void:
	nest.set_available(true)
	gauge.set_available(true)
	story.discover("cave_nest")
	story.discover("cave_gauge")

func _reveal_star_coal() -> void:
	if _ore_revealed: return
	_ore_revealed = true
	coal_cart.set_available(true)
	story.discover("coal_cart_mark")
	var ore := StandardMaterial3D.new()
	ore.albedo_color = Color("4a1712")
	ore.emission_enabled = true
	ore.emission = Color("ff4a1e")
	ore.emission_energy_multiplier = 0.0
	var sequence := world.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	for i in 5:
		var strip := _box(world, Vector3(6.5 + i * 3.7, 0.18, -77.5), Vector3(2.6, 0.12, 0.5), Color("4a1712"))
		strip.material_override = ore
		sequence.tween_property(ore, "emission_energy_multiplier", 0.75 + i * 0.2, 0.16)
	story.host._hud.show_item_message("矿层重新亮起。最后一车星煤出库，车侧写着「七日用量」。", -1, "深矿")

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
