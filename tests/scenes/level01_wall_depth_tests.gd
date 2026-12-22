extends SceneTree
## Regression for overlapping skin/trim bands and flush metal/stone frame faces.
const WORLD := preload("res://scenes/dungeon/DungeonTest.tscn")
const TARGETS := ["ArrivalLanding","EntrancePassage","EastPassage","WestPassage","ExitPassage","SecretPassage","HiddenRewardRoom"]
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",message)
func bounds(node: Node3D, reference: Node3D) -> AABB:
	var meshes: Array = [node] if node is MeshInstance3D else node.find_children("*","MeshInstance3D",true,false)
	var result := AABB()
	var first := true
	for mesh: MeshInstance3D in meshes:
		var box: AABB = (reference.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result
func run() -> void:
	var world: Node3D = WORLD.instantiate()
	root.add_child(world)
	world.get_node("Player").set_physics_process(false)
	for i in 4: await process_frame
	for id in TARGETS:
		for wall: StaticBody3D in world.get_node("Regions/"+id+"/Geometry/Walls").get_children():
			var groups: Array[AABB] = []
			for child in wall.get_children():
				if str(child.name).begins_with("CastleWall") or str(child.name).begins_with("FootCourse") or str(child.name).begins_with("WallCoping") or str(child.name).begins_with("JambEdge"):
					groups.append(bounds(child,wall))
			for i in groups.size():
				for j in range(i+1,groups.size()):
					var overlap := groups[i].intersection(groups[j])
					check(overlap.size.x < 0.0001 or overlap.size.y < 0.0001 or overlap.size.z < 0.0001,"Skin and trim occupy separate volumes: "+id+"/"+str(wall.name))
	for frame: Node3D in world.get_node("Doorways").get_children():
		var art: Node3D = frame.get_node("CastleStoneFinish")
		for key in ["LeftPillar","RightPillar","Lintel"]:
			var original := frame.get_node_or_null(key) as MeshInstance3D
			if original != null: check(not original.visible,"Original flat frame stays hidden: "+str(frame.name)+"/"+key)
		for plaque in art.get_children():
			if not str(plaque.name).begins_with("BronzeSeal"): continue
			var metal := bounds(plaque,frame)
			for stone in art.get_children():
				if not str(stone.name).begins_with("LintelStone"): continue
				var masonry := bounds(stone,frame)
				check(absf(metal.end.z-masonry.end.z) >= 0.005 and absf(metal.position.z-masonry.position.z) >= 0.005,"Metal plaque is separated from the stone depth plane: "+str(frame.name))
	world.queue_free()
	await process_frame
	print("LEVEL01_WALL_DEPTH_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
