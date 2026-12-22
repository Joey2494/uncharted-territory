extends SceneTree
## 在正式观测站布局中检查实物结构、中空框架、低台上方，以及玩家与枪弹的扫掠。
const BOLT := preload("res://scenes/skills/EnergyBolt.tscn")
var level: Node3D
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func fixture_hit(room: String, local: Vector3, direction: Vector3) -> bool:
	var point: Vector3 = level.layout.room_center(room) + local
	var query := PhysicsRayQueryParameters3D.create(point - direction, point + direction, 1)
	var hit := level.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider.is_in_group("observatory_fixed_structures")

func check_body_and_bolt(room: String, local: Vector3, direction: Vector3 = Vector3.RIGHT) -> void:
	var point: Vector3 = level.layout.room_center(room) + local
	var player: CharacterBody3D = level.player
	player.global_position = point - direction * 1.6 + Vector3.UP * 0.055
	var bump := player.move_and_collide(direction * 2.5, true)
	check(bump != null and bump.get_collider().is_in_group("observatory_fixed_structures"), room + " player capsule stops on the fixture")
	var bolt := BOLT.instantiate()
	level.add_child(bolt)
	bolt.global_position = player.global_position + Vector3.UP * 0.95
	bolt.scale = Vector3.ONE * 0.52
	var hits: Array[Node] = []
	bolt.impacted.connect(func(body: Node) -> void: hits.append(body))
	bolt.launch(direction, 2, 45.0, 14.0, player)
	bolt._physics_process(0.10)
	check(hits.size() == 1 and hits[0].is_in_group("observatory_fixed_structures"), room + " fast shot stops on the first fixture")
	bolt.queue_free()

## 用角色的实际胶囊采样十六条连桥的两个端点，含门内 1.5 米和左右侧移余量。
func check_entrances() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule: CollisionShape3D = level.player.get_node("CollisionShape3D")
	query.shape = capsule.shape
	query.collision_mask = 1
	var space := level.get_world_3d().direct_space_state
	for link: String in level.PLAN.LINKS:
		for room: String in [link[0], link[1]]:
			var other := link[1] if room == link[0] else link[0]
			var path: PackedVector2Array = level.PLAN.bridge_path(room, other)
			var inward := path[1].direction_to(path[0])
			var obstruction := ""
			for forward in [0.0, 0.5, 1.0, 1.5]:
				for lateral in [-0.5, 0.0, 0.5]:
					var p: Vector2 = path[0] + inward * forward + inward.orthogonal() * lateral
					query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 0.055, p.y)) * capsule.transform
					for hit in space.intersect_shape(query):
						if hit.collider.is_in_group("observatory_fixed_structures"):
							obstruction = str(hit.collider.get_path())
			check(obstruction.is_empty(), "%s entrance from %s: %s" % [room, other, obstruction])

func run() -> void:
	change_scene_to_file("res://scenes/dungeon/level04/Level04World.tscn")
	for i in 8: await physics_frame
	level = current_scene
	level.player.set_physics_process(false)
	for row in [
		["A", Vector3(3.31, 1.0, -3.65), "arch post"],
		["A", Vector3(4.75, 1.0, -2.20), "lamp standard"],
		["B", Vector3(8.5, 1.05, 3.8), "middle rack shelf"],
		["B", Vector3(8.5, 1.27, 3.8), "instrument on shelf"],
		["C", Vector3(-5.3, 1.25, 4.8), "stone column"],
		["C", Vector3(4.6, 0.38, -0.75), "console plinth"],
		["E", Vector3(-7.96, 1.25, -6.0), "archive cabinet"],
		["E", Vector3(5.6, 0.48, 4.0), "recording desk"],
		["G", Vector3(-6.3, 1.25, -2.3), "tool locker"],
		["G", Vector3(2.8, 1.25, 5), "gantry post"],
		["G", Vector3(4.65, 0.4, 4.6), "repair bench"],
		["G", Vector3(-4.4, 1.2, -4.6), "transmission backplate"],
		["H", Vector3(-7.35, 0.4, -2.4), "calibration console"],
		["H", Vector3(0.25, 1.0, -5.9), "shutter frame pillar"],
		["K", Vector3(6.2, 0.4, 5.6), "records desk"],
		["L", Vector3(6.85, 1.25, 0), "film cabinet"],
		["L", Vector3(-6.3, 0.4, 1.4), "rinse bench"],
	]:
		var direction := Vector3.LEFT if row[1].x < 0 else Vector3.RIGHT
		check(fixture_hit(row[0], row[1], direction * 2.0), row[0] + " " + row[2])
	for row in [
		["A", Vector3(0, 1.0, -3.65), "arch passage"],
		["B", Vector3(8.5, 0.75, 3.8), "gap between shelves"],
		["C", Vector3(4.6, 1.25, -0.75), "above console"],
		["C", Vector3(0, 1.0, -0.75), "open dial"],
		["G", Vector3(0, 1.25, 5), "gantry passage"],
		["H", Vector3(-3, 1.25, -5.9), "shutter frame passage"],
	]:
		var at: Vector3 = level.layout.room_center(row[0]) + row[1]
		var ray := PhysicsRayQueryParameters3D.create(at - Vector3.RIGHT, at + Vector3.RIGHT, 1)
		check(level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), row[0] + " " + row[2])
	# Approach the rack along its side to avoid the separate combat crate.
	check_body_and_bolt("B", Vector3(8.5, 0, 3.8), Vector3.BACK)
	check_body_and_bolt("C", Vector3(-5.3, 0, 4.8))
	level.player.global_position = level.layout.room_center("G") + Vector3(-7.6, 0.055, 0)
	check(level.player.move_and_collide(Vector3.RIGHT * 3.6, true) == null, "G west doorway admits the full player capsule")
	check_entrances()
	level.queue_free()
	for i in 3: await physics_frame
	print("LEVEL04_FIXED_STRUCTURES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
