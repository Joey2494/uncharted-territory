extends SceneTree
const BASE := preload("res://scenes/dungeon/dungeon_region.gd")
const WORLD := preload("res://scenes/dungeon/DungeonTest.tscn")
const REGIONS := ["ArrivalLanding","EntrancePassage","EastPassage","WestPassage","ExitPassage","SecretPassage","HiddenRewardRoom"]
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await physics_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
func enclosed(inner: AABB, outer: AABB) -> bool:
	return outer.grow(0.002).encloses(inner)
func run() -> void:
	var world := WORLD.instantiate()
	root.add_child(world)
	await frames()
	var player: CharacterBody3D = world.get_node("Player")
	player.set_physics_process(false)
	for id in REGIONS:
		var region: Node3D = world.get_node("Regions/"+id)
		var base := BASE.new()
		for key in ["dimensions","open_north","open_south","open_east","open_west","doorway_width"]: base.set(key,region.get(key))
		root.add_child(base)
		await frames()
		var original: Node = base.get_node("Geometry")
		var changed: Node = region.get_node("Geometry")
		var shapes := original.find_children("*","CollisionShape3D",true,false)
		check(shapes.size() == changed.find_children("*","CollisionShape3D",true,false).size(),"No collider added or removed in "+id)
		for shape: CollisionShape3D in shapes:
			var actual: CollisionShape3D = changed.get_node(original.get_path_to(shape))
			check(actual.shape.size == shape.shape.size and actual.transform == shape.transform and actual.get_parent().transform == shape.get_parent().transform,"Exact base collision shape and pose preserved: "+id+str(shape.get_path()))
		for body: StaticBody3D in changed.get_node("Walls").get_children():
			var size: Vector3 = body.get_node("CollisionShape3D").shape.size
			var envelope := AABB(-size/2,size)
			check(not body.get_node("MeshInstance3D").visible,"Original flat wall is visually replaced: "+id)
			for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
				if not mesh.visible: continue
				var bounds: AABB = (body.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
				check(enclosed(bounds,envelope),"Stone, foot and jamb mesh stays within original wall: "+id+str(mesh.name))
		check(not changed.get_node("Floor/MeshInstance3D").visible,"Flat floor is replaced: "+id)
		var floors := changed.get_node("Floor").find_children("*","MultiMeshInstance3D",true,false)
		check(not floors.is_empty(),"Batched stone floor is present: "+id)
		for floor: MultiMeshInstance3D in floors:
			for i in floor.multimesh.instance_count:
				var bounds: AABB = Transform3D(Basis.IDENTITY,Vector3(0,-0.25,0))*floor.multimesh.get_instance_transform(i)*floor.multimesh.mesh.get_aabb()
				check(bounds.end.y <= 0.001 and bounds.position.x >= -region.dimensions.x/2-0.002 and bounds.end.x <= region.dimensions.x/2+0.002 and bounds.position.z >= -region.dimensions.y/2-0.002 and bounds.end.z <= region.dimensions.y/2+0.002,"Floor stays below route markers and within the authored footprint: "+id)
		base.queue_free()
		await frames()
	check(not world.get_node("Regions/SecretPassage").visible and not world.get_node("Regions/HiddenRewardRoom").visible,"Secret area remains hidden before solving")
	var puzzle: Node = world.get_node("RunePuzzle")
	var door: Node3D = puzzle.get_node("HiddenDoor/MeshInstance3D")
	var art: Node3D = door.get_node("CastleStoneFinish")
	var before: Vector3 = art.global_position
	for kind in [1,2,0]:
		player.global_position = puzzle._runes[kind].global_position+Vector3(0,0,1.1)
		check(puzzle.activate_rune(kind,player),"Original rune interaction works: "+str(kind))
		await create_timer(0.25).timeout
	await create_timer(0.9).timeout
	check(puzzle.is_solved() and world.get_node("Regions/HiddenRewardRoom").visible,"Original puzzle unlocks the dressed secret area")
	check(is_equal_approx(art.global_position.y,before.y-3.6) and not art.is_visible_in_tree() and puzzle.get_node("HiddenDoor/CollisionShape3D").disabled,"Stone door follows the original sinking animation and clears with its original collider")
	# Measure the dressed passage after its normal progression gate opens.
	var courtyard_gate: Node = world.get_node("Gates/CourtyardGate")
	courtyard_gate.open_gate()
	await create_timer(courtyard_gate.opening_duration).timeout
	await frames()
	check(courtyard_gate.is_open(), "Courtyard passage is open for the clearance check")
	var routes := [
		[Vector3(0,0.06,11),Vector3(0,0,-2)],
		[Vector3(0,0.06,-9),Vector3(0,0,-6)],
		[Vector3(10,0.06,-23),Vector3(8,0,0)],
		[Vector3(-18,0.06,-23),Vector3(8,0,0)],
		[Vector3(30,0.06,-34),Vector3(0,0,-5)],
		[Vector3(-26,0.06,-31),Vector3(0,0,-4)],
		[Vector3(-23.8,0.06,-44),Vector3(0,0,6)],
	]
	await frames()
	for route in routes:
		var pose := player.global_transform
		pose.origin = route[0]
		check(not player.test_move(pose,route[1]),"Player capsule retains passage clearance: "+str(route[0]))
	world.queue_free()
	await frames()
	print("LEVEL01_PASSAGE_ART_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
