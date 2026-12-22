extends SceneTree
## 实场物理审计：实体外形、玩家扫掠、门口净空和机关可达性。
const LEVEL = preload("res://scenes/dungeon/level04/Level04Campaign.tscn")
var checks := 0
var failures := 0
var level: Node3D

func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await physics_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func run() -> void:
	level = LEVEL.instantiate()
	root.add_child(level)
	await frames(10)
	level.player.set_physics_process(false)
	var bodies := get_nodes_in_group("observatory_art_colliders")
	check(bodies.size() > 80,"Scenery has physical shells across all restored rooms")
	var space := level.get_world_3d().direct_space_state
	var all_rids: Array[RID] = []
	for node in level.find_children("*","PhysicsBody3D",true,false): all_rids.append(node.get_rid())
	for body: StaticBody3D in bodies:
		var shape: CollisionShape3D = body.get_node("Shape")
		check(body.collision_layer == 1 and body.collision_mask == 0 and not shape.disabled,"Scenery blocks world movement without becoming an attack target: "+str(body.get_path()))
		var excluded := all_rids.duplicate()
		excluded.erase(body.get_rid())
		var bounds: AABB = shape.shape.get_debug_mesh().get_aabb()
		var center := bounds.get_center()
		var radius: float = bounds.size.x/2+0.3
		var ray := PhysicsRayQueryParameters3D.create(shape.to_global(center-Vector3.RIGHT*radius),shape.to_global(center+Vector3.RIGHT*radius),1,excluded)
		var hit := space.intersect_ray(ray)
		check(not hit.is_empty() and hit.collider == body,"Physical server detects the model shell: "+str(body.get_path()))
		if body.get_parent().mesh is BoxMesh:
			check(shape.shape is BoxShape3D and shape.shape.size == body.get_parent().mesh.size,"Box shell matches model dimensions")
		elif body.get_parent().get_meta("loading_grated_shelf",false):
			check(body.get_parent().mesh.get_aabb().size.is_equal_approx(shape.shape.size),"Grated equipment retains its original solid bounding envelope: "+str(body.get_path())+" mesh="+str(body.get_parent().mesh.get_aabb().size)+" shape="+str(shape.shape.size))
	# 直接用正式玩家胶囊扫向各类落地实体，不能依赖美术包围盒判定。
	for spec in [["A",Vector3(3.31,0,-3.65)], ["B",Vector3(8.5,0,3.8)],
			["C",Vector3(-2.95,0,5)], ["C",Vector3(4.6,0,-0.75)],
			["E",Vector3(-7.96,0,-6.0)], ["E",Vector3(6.3,0,4.98)],
			["G",Vector3(2.8,0,5)], ["G",Vector3(-6.3,0,-2.3)],
			["G",Vector3(4.65,0,4.6)], ["H",Vector3(6.45,0,-5.9)],
			["H",Vector3(6.35,0,4.7)], ["K",Vector3(3.4,0,-6.35)],
			["K",Vector3(6.2,0,5.6)], ["L",Vector3(6.85,0,0)],
			["K",Vector3(-6.5,0,2.35)], ["K",Vector3(-1.8,0,5.6)], ["K",Vector3(6.1,0,-2.6)],
			["L",Vector3(-6.3,0,1.5)]]:
		var point: Vector3 = level.layout.room_center(spec[0])+spec[1]+Vector3.UP*0.06
		var transform: Transform3D = level.player.global_transform
		transform.origin = point+Vector3(0,0,2)
		check(level.player.test_move(transform,Vector3(0,0,-4)),"Player capsule cannot cross solid prop in "+spec[0]+str(spec[1]))
	# 所有门槛中心保留玩家通路，门架不能被一个大盒子封住。
	for room: String in level.combat.ROSTERS: level.combat._cleared[room] = true
	level.puzzles.calibrated = true
	level.puzzles.ledger_open = true
	level.puzzles.film_developed = true
	level.combat.cage_placed = true
	level._refresh_gates()
	await frames(75)
	for edge: String in level.PLAN.LINKS:
		for room: String in [edge[0],edge[1]]:
			var other := edge.replace(room,"")
			var path: PackedVector2Array = level.PLAN.bridge_path(room,other)
			var direction := path[0].direction_to(path[1])
			var transform: Transform3D = level.player.global_transform
			transform.origin = Vector3(path[0].x,0.06,path[0].y)-Vector3(direction.x,0,direction.y)
			var collision := KinematicCollision3D.new()
			var blocked: bool = level.player.test_move(transform,Vector3(direction.x,0,direction.y)*2,collision)
			check(not blocked,"Doorway stays traversable: "+room+other+(" blocked by "+str(collision.get_collider().get_path()) if blocked else ""))
	for spec in [["A",Vector3(0,0,-3.65)], ["G",Vector3(0,0,5)], ["G",Vector3(0,0,-5.1)], ["H",Vector3(3.2,0,-5.9)]]:
		var transform: Transform3D = level.player.global_transform
		transform.origin = level.layout.room_center(spec[0])+spec[1]+Vector3(0,0.06,1)
		check(not level.player.test_move(transform,Vector3(0,0,-2)),"Player can pass beneath open arch/gantry in "+spec[0])
	# 从真实无障碍站位检查 E 射线；完整桌台不能遮住本台自身的交互。
	var clearance := CapsuleShape3D.new()
	clearance.radius = 0.4
	clearance.height = 1.8
	for id: StringName in [&"p_dial",&"p_safe",&"p_ledger",&"p_alpha",&"p_beta",&"p_chart",&"p_lightbox",&"p_print",&"p_photo",&"p_negative",&"p_window"]:
		level.puzzles.calibrated = id != &"p_safe"
		level.puzzles.ledger_open = id in [&"p_alpha",&"p_beta",&"p_chart"]
		level.puzzles.mirror_solved = id == &"p_chart"
		var station: Node3D = level.get_node("Stations/"+String(id))
		var accessible := false
		for n in 16:
			var angle := n*TAU/16
			var at := station.global_position+Vector3(cos(angle)*1.55,0.06,sin(angle)*1.55)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = clearance
			query.transform.origin = at+Vector3.UP*0.9
			query.collision_mask = 1
			if not space.intersect_shape(query,1).is_empty(): continue
			if level.layout.room_at(at).is_empty(): continue
			level.player.global_position = at
			if station.can_interact(level.player): accessible = true
		check(accessible,"Solid instrument remains reachable by E: "+String(id))
	level.queue_free()
	await frames()
	print("LEVEL04_ART_COLLISION: %d checks, %d failures; %d scenery bodies" % [checks,failures,bodies.size()])
	quit(1 if failures else 0)
