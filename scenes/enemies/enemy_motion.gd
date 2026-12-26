extends RefCounted
## 普通敌人的等级修正只读章节。独立平衡的首领、召唤物使用各自的固定数值。
const CELL := 0.5
const WORLD := 1
const NAVIGATION := &"enemy_navigation"

class Travel:
	var radius := 0.4
	var last_position: Vector3
	var stuck := 0.0
	var next_path := 0.0
	var path := PackedVector2Array()
	var last_frame := -1
	var wall_force := Vector3.ZERO

static func level_hp(base_hp: int, chapter: int) -> int:
	return base_hp + clampi(chapter - 1, 0, 6) if base_hp > 0 else 0

static func setup(actor: CharacterBody3D, chapter: int, boss := false) -> void:
	if actor.has_meta(NAVIGATION): return
	var nav := Travel.new()
	nav.last_position = actor.global_position
	actor.set_meta(NAVIGATION, nav)
	actor.set_meta("enemy_chapter", chapter)
	actor.add_to_group("enemies")
	# 移除敌人间的刚性阻挡。保留原先的世界、主角遮罩及特殊首领的受击代理。
	actor.collision_mask &= ~4
	for node in actor.get_children():
		if not node is CollisionShape3D or not node.shape is CapsuleShape3D: continue
		var capsule := node.shape.duplicate() as CapsuleShape3D
		if not boss: capsule.radius *= 0.8
		node.shape = capsule
		nav.radius = capsule.radius
		break

static func steer(actor: CharacterBody3D, target: Vector3, delta: float) -> void:
	if not actor.has_meta(NAVIGATION): return
	var nav := actor.get_meta(NAVIGATION) as Travel
	var desired := Vector3(actor.velocity.x, 0, actor.velocity.z)
	var speed := desired.length()
	if speed < 0.001: return
	var pos := actor.global_position
	var frame := Engine.get_physics_frames()
	if frame - nav.last_frame > 1 or pos.distance_squared_to(nav.last_position) > 0.04:
		nav.stuck = 0
		nav.last_position = pos
	nav.last_frame = frame
	nav.stuck += delta
	nav.next_path -= delta
	if nav.next_path <= 0:
		nav.next_path = 0.22
		nav.path.clear()
		nav.wall_force = Vector3.ZERO
		# 保留远程拉开距离、绕侧与后撤的设计，只在直达目标被挡时建局部网格。
		if desired.dot(target - pos) > 0:
			nav.path = _route(actor, target, nav)
	var here := Vector2(pos.x, pos.z)
	while not nav.path.is_empty() and here.distance_squared_to(nav.path[0]) < 0.035:
		nav.path.remove_at(0)
	if not nav.path.is_empty():
		var dir := here.direction_to(nav.path[0])
		desired = Vector3(dir.x, 0, dir.y) * speed
	# 在探测到近墙时逐渐减小朝墙分量，保留沿墙走位，最终仍由真实碰撞阻止穿墙。
	var push := nav.wall_force if desired.dot(nav.wall_force) < 0.0 else Vector3.ZERO
	for other in actor.get_tree().get_nodes_in_group("enemies"):
		if other == actor or not other is CharacterBody3D or not other.can_process() or not other.is_visible_in_tree(): continue
		if other.get_world_3d() != actor.get_world_3d(): continue
		var gap: Vector3 = pos - other.global_position
		gap.y = 0
		if gap.length_squared() > 9: continue
		var peer := other.get_meta(NAVIGATION, null) as Travel if other.has_meta(NAVIGATION) else null
		if peer == null or (other.has_method("is_dead") and other.is_dead()): continue
		var clearance := nav.radius + peer.radius + 0.3
		if gap.length() < clearance:
			if gap.is_zero_approx(): gap.x = 0.01 if actor.get_instance_id() > other.get_instance_id() else -0.01
			push += gap.normalized() * (1.0 - gap.length() / clearance)
	var motion := (desired + push.limit_length() * speed * 1.3).limit_length(speed)
	actor.velocity.x = motion.x
	actor.velocity.z = motion.z
	if nav.stuck >= 1.5:
		# 用真实碰撞体扫掠，永不隔墙传送。网格失败仍由原 move_and_slide 沿墙滑行。
		for turn in [0.0, PI/4, -PI/4, PI/2, -PI/2, PI]:
			var step := desired.normalized().rotated(Vector3.UP, turn) * CELL
			if actor.test_move(actor.global_transform, step): continue
			actor.move_and_collide(step)
			break
		nav.stuck = 0
		nav.next_path = 0

static func _route(actor: CharacterBody3D, goal: Vector3, nav: Travel) -> PackedVector2Array:
	var radius := nav.radius
	var start := actor.global_position
	goal.y = start.y
	var omit: Array[RID] = [actor.get_rid()]
	for body in actor.get_collision_exceptions():
		if is_instance_valid(body): omit.append(body.get_rid())
	var space := actor.get_world_3d().direct_space_state
	var side := (goal - start).normalized().cross(Vector3.UP) * radius
	var blocked := false
	for edge: Vector3 in [Vector3.ZERO, side, -side]:
		var offset := Vector3.UP * 0.75 + edge
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start + offset, goal + offset, WORLD, omit))
		if not hit.is_empty():
			var normal: Vector3 = hit.normal
			normal.y = 0
			var gap := start.distance_to(hit.position) - radius
			nav.wall_force = normal.normalized() * 0.55 * clampf(1.0 - gap / CELL, 0.0, 1.0)
			blocked = true
			break
	if not blocked: return PackedVector2Array()
	# 一次宽相查询，按碰撞体外包矩形填充不可走的格子，避免每个格子单独查询物理世界。
	var a := Vector2(start.x, start.z)
	var b := Vector2(goal.x, goal.z)
	var area := Rect2(a, Vector2.ZERO).expand(b).grow(5.0)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((area.size / CELL).ceil()) + Vector2i.ONE)
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = area.position
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(area.size.x, 0.5, area.size.y)
	query.shape = box
	query.collision_mask = WORLD
	query.exclude = omit
	query.transform.origin = (start + goal) * 0.5 + Vector3.UP * 0.75
	for entry in space.intersect_shape(query, 128):
		var body := entry.collider as CollisionObject3D
		if body == null: continue
		var owner_id := body.shape_find_owner(entry.shape)
		var collider := body.shape_owner_get_owner(owner_id) as CollisionShape3D
		if collider == null or collider.shape == null: continue
		var bounds: AABB = collider.global_transform * collider.shape.get_debug_mesh().get_aabb()
		var border := Vector2.ONE * (radius + 0.08)
		var lo := Vector2i(((Vector2(bounds.position.x, bounds.position.z) - border - grid.offset) / CELL).ceil())
		var hi := Vector2i(((Vector2(bounds.end.x, bounds.end.z) + border - grid.offset) / CELL).floor())
		grid.fill_solid_region(Rect2i(lo, hi - lo + Vector2i.ONE).intersection(grid.region))
	var origin := Vector2i(((a - grid.offset) / CELL).round())
	var destination := Vector2i(((b - grid.offset) / CELL).round())
	grid.set_point_solid(origin, false)
	var path := grid.get_point_path(origin, destination, true)
	if not path.is_empty(): path.remove_at(0)
	return path
