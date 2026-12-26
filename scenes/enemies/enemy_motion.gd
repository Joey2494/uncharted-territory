extends RefCounted
## Shared body clearance, local routing and chapter health. Boss/summon stats stay independent.
const CELL := 0.5
const WORLD := 1
const NAVIGATION := &"enemy_navigation"
const SUPPORT_TOLERANCE := 0.08

class Travel:
	extends Node
	var radius := 0.4
	var body_shape: CollisionShape3D
	var last_position: Vector3
	var last_safe: Vector3
	var has_safe := false
	var stuck := 0.0
	var next_path := 0.0
	var path := PackedVector2Array()
	var clearance_check: Callable
	var next_clearance := 0.0
	func _physics_process(delta: float) -> void:
		var actor := get_parent() as CharacterBody3D
		if (actor.collision_mask & 1) == 0 or not actor.is_visible_in_tree(): return
		if actor.has_method("is_dead") and actor.is_dead(): return
		next_clearance -= delta
		if next_clearance > 0: return
		next_clearance = 0.25
		clearance_check.call()

static func level_hp(base_hp: int, chapter: int) -> int:
	return base_hp + clampi(chapter - 1, 0, 6) if base_hp > 0 else 0

static func setup(actor: CharacterBody3D, chapter: int, boss := false) -> void:
	if actor.has_meta(NAVIGATION): return
	var nav := Travel.new()
	nav.name = "EnemyNavigation"
	nav.process_physics_priority = -80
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
		nav.body_shape = node
		nav.radius = capsule.radius
		break
	# Idle and attacking actors also need clearance checks, not just pursuing actors.
	nav.clearance_check = _recover_overlap.bind(actor,nav)
	actor.add_child(nav)

static func _query(actor: CharacterBody3D, nav: Travel, at: Vector3) -> PhysicsShapeQueryParameters3D:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = nav.body_shape.shape
	query.transform = nav.body_shape.global_transform
	query.transform.origin += at - actor.global_position
	query.collision_mask = WORLD
	var omit: Array[RID] = [actor.get_rid()]
	for body in actor.get_collision_exceptions():
		if is_instance_valid(body): omit.append(body.get_rid())
	query.exclude = omit
	return query

static func _bounds(entry: Dictionary) -> AABB:
	var body := entry.collider as CollisionObject3D
	var owner := body.shape_find_owner(entry.shape)
	for index in body.shape_owner_get_shape_count(owner):
		if body.shape_owner_get_shape_index(owner,index) != entry.shape: continue
		var shape := body.shape_owner_get_shape(owner,index)
		# CollisionPolygon3D also owns physics shapes; its walls must not disappear from paths.
		return body.global_transform * body.shape_owner_get_transform(owner) * shape.get_debug_mesh().get_aabb()
	return AABB()

static func _radius(nav: Travel) -> float:
	return nav.radius * maxf(nav.body_shape.global_basis.x.length(),nav.body_shape.global_basis.z.length())

static func _footprint(entry: Dictionary) -> PackedVector2Array:
	var body := entry.collider as CollisionObject3D
	var owner := body.shape_find_owner(entry.shape)
	for index in body.shape_owner_get_shape_count(owner):
		if body.shape_owner_get_shape_index(owner,index) != entry.shape: continue
		var shape := body.shape_owner_get_shape(owner,index)
		var pose := body.global_transform * body.shape_owner_get_transform(owner)
		var points := PackedVector2Array()
		for vertex: Vector3 in shape.get_debug_mesh().get_faces():
			var at: Vector3 = pose * vertex
			points.append(Vector2(at.x,at.z))
		return Geometry2D.convex_hull(points)
	return PackedVector2Array()

static func _near_footprint(point: Vector2, polygon: PackedVector2Array, radius: float) -> bool:
	if Geometry2D.is_point_in_polygon(point,polygon): return true
	for i in polygon.size():
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,polygon[i],polygon[(i+1)%polygon.size()])) <= radius*radius:
			return true
	return false

static func _contacts(actor: CharacterBody3D, nav: Travel, at: Vector3) -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	for hit in actor.get_world_3d().direct_space_state.intersect_shape(_query(actor,nav,at),64):
		# Floor contact is support; low rocks and props must still count as obstacles.
		# Sliding can leave the feet a few centimetres below the support plane.
		# Treating that floor as a new wall repeatedly rewinds an otherwise free actor.
		if _bounds(hit).end.y <= at.y + SUPPORT_TOLERANCE: continue
		contacts.append(hit)
	return contacts

static func _contact_key(hit: Dictionary) -> String:
	return "%d:%d" % [hit.collider_id,hit.shape]

static func _supported(actor: CharacterBody3D, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.12,at+Vector3.DOWN*0.35,WORLD,[actor.get_rid()])
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y > 0.6

# 关门时身体可能已经嵌在门板中。只允许沿原侧退出，不能把对面当成最近空地。
# 使用碰撞形状的局部轴，兼容横闸、纵闸和斜桥。矮石、柱子仍可向任意一侧脱困。
static func _exit_plane(hit: Dictionary, start: Vector3, nav: Travel) -> Plane:
	var body := hit.collider as CollisionObject3D
	var owner := body.shape_find_owner(hit.shape)
	var col := body.shape_owner_get_owner(owner) as CollisionShape3D
	if not col or not col.shape is BoxShape3D: return Plane()
	var size: Vector3 = col.shape.size * col.global_basis.get_scale().abs()
	if size.y < minf(size.x,size.z) or maxf(size.x,size.z) < 2.0*minf(size.x,size.z): return Plane()
	var normal := (col.global_basis.x if size.x < size.z else col.global_basis.z).normalized()
	var side := normal.dot(start-col.global_position)
	if is_zero_approx(side) and nav.has_safe:
		side = normal.dot(nav.last_safe-col.global_position)
	if is_zero_approx(side): return Plane()
	return Plane(normal*signf(side), col.global_position)

static func _exit_is_clear(actor: CharacterBody3D, nav: Travel, at: Vector3, overlaps: Dictionary) -> bool:
	for plane: Plane in overlaps.values():
		if plane.normal != Vector3.ZERO and plane.distance_to(at) < 0.0: return false
	if not _contacts(actor,nav,at).is_empty(): return false
	var start := actor.global_position
	var steps := ceili(start.distance_to(at)/0.15)
	for i in range(1,steps+1):
		var sample := start.lerp(at,float(i)/steps)
		if not _supported(actor,sample): return false
		for hit in _contacts(actor,nav,sample):
			# Leave only shapes already intersecting us, never a different wall or door.
			if not overlaps.has(_contact_key(hit)): return false
	return true

static func _recover_overlap(actor: CharacterBody3D, nav: Travel) -> void:
	if not is_instance_valid(nav.body_shape) or nav.body_shape.disabled: return
	var overlaps := {}
	for hit in _contacts(actor,nav,actor.global_position):
		overlaps[_contact_key(hit)] = _exit_plane(hit,actor.global_position,nav)
	if overlaps.is_empty():
		if _supported(actor,actor.global_position):
			nav.last_safe = actor.global_position
			nav.has_safe = true
		return
	var start := actor.global_position
	var limit := maxf(3.0,_radius(nav)*3.0)
	var exit_point := start
	var found := false
	if nav.has_safe and start.distance_to(nav.last_safe) <= limit and absf(start.y-nav.last_safe.y)<0.2:
		if _exit_is_clear(actor,nav,nav.last_safe,overlaps):
			exit_point = nav.last_safe
			found = true
	if not found:
		for ring in range(1,ceili(limit/0.25)+1):
			for spoke in 24:
				var candidate := start + Vector3.RIGHT.rotated(Vector3.UP,spoke*TAU/24.0)*(ring*0.25)
				if not _exit_is_clear(actor,nav,candidate,overlaps): continue
				exit_point = candidate
				found = true
				break
			if found: break
	if not found: return
	# Kinematic sweeps cannot escape some embedded starts. Only correct an existing overlap,
	# after checking the full capsule, every crossed shape and floor support along its exit.
	actor.global_position = exit_point
	actor.velocity = Vector3.ZERO
	nav.last_position = exit_point
	nav.last_safe = exit_point
	nav.has_safe = true
	nav.stuck = 0
	nav.next_path = 0
	nav.path.clear()

static func steer(actor: CharacterBody3D, target: Vector3, delta: float) -> void:
	if not actor.has_meta(NAVIGATION): return
	var nav := actor.get_meta(NAVIGATION) as Travel
	var desired := Vector3(actor.velocity.x, 0, actor.velocity.z)
	var speed := desired.length()
	if speed < 0.001: return
	var pos := actor.global_position
	if pos.distance_squared_to(nav.last_position) > 0.04:
		nav.stuck = 0
		nav.last_position = pos
	nav.stuck += delta
	nav.next_path -= delta
	if nav.next_path <= 0:
		nav.next_path = 0.22
		nav.path.clear()
		# 保留远程拉开距离、绕侧与后撤的设计，只在直达目标被挡时建局部网格。
		var toward := (target-pos)*Vector3(1,0,1)
		var goal := target if desired.normalized().dot(toward.normalized()) > 0.5 else pos+desired.normalized()*maxf(2.0,speed*0.75)
		nav.path = _route(actor, goal, nav)
	var here := Vector2(pos.x, pos.z)
	while not nav.path.is_empty() and here.distance_squared_to(nav.path[0]) < 0.035:
		nav.path.remove_at(0)
	if not nav.path.is_empty():
		var dir := here.direction_to(nav.path[0])
		desired = Vector3(dir.x, 0, dir.y) * speed
	var push := Vector3.ZERO
	for other in actor.get_tree().get_nodes_in_group("enemies"):
		if other == actor or not other is CharacterBody3D or not other.can_process() or not other.is_visible_in_tree(): continue
		if other.get_world_3d() != actor.get_world_3d(): continue
		var gap: Vector3 = pos - other.global_position
		gap.y = 0
		if gap.length_squared() > 9: continue
		var peer := other.get_meta(NAVIGATION, null) as Travel if other.has_meta(NAVIGATION) else null
		if peer == null or (other.has_method("is_dead") and other.is_dead()): continue
		var clearance := _radius(nav) + _radius(peer) + 0.3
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
			if not _supported(actor,actor.global_position+step): continue
			actor.move_and_collide(step)
			break
		nav.stuck = 0
		nav.next_path = 0

static func _route(actor: CharacterBody3D, goal: Vector3, nav: Travel) -> PackedVector2Array:
	var radius := _radius(nav)
	var start := actor.global_position
	goal.y = start.y
	var space := actor.get_world_3d().direct_space_state
	if not is_instance_valid(nav.body_shape): return PackedVector2Array()
	var sweep := _query(actor,nav,start)
	sweep.motion = goal-start
	# Sweep the real capsule, including feet: eye-height rays miss low rocks and props.
	if space.cast_motion(sweep)[0] >= 1.0: return PackedVector2Array()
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
	var height: float = nav.body_shape.shape.height * nav.body_shape.global_basis.y.length()
	box.size = Vector3(area.size.x,height-0.06,area.size.y)
	query.shape = box
	query.collision_mask = WORLD
	query.exclude = sweep.exclude
	query.transform.origin = (start + goal) * 0.5 + Vector3.UP * (height*0.5+0.03)
	for entry in space.intersect_shape(query, 512):
		var bounds := _bounds(entry)
		if bounds.end.y <= start.y+SUPPORT_TOLERANCE: continue
		var footprint := _footprint(entry)
		var border := Vector2.ONE * (radius + 0.08)
		var lo := Vector2i(((Vector2(bounds.position.x, bounds.position.z) - border - grid.offset) / CELL).ceil())
		var hi := Vector2i(((Vector2(bounds.end.x, bounds.end.z) + border - grid.offset) / CELL).floor())
		var region := Rect2i(lo, hi - lo + Vector2i.ONE).intersection(grid.region)
		# A rotated wall's world AABB may cover most of an otherwise walkable room.
		# Rasterize its actual footprint, expanded by the actor's world-space radius.
		for x in range(region.position.x,region.end.x):
			for y in range(region.position.y,region.end.y):
				var cell := Vector2i(x,y)
				if _near_footprint(grid.get_point_position(cell),footprint,radius+0.08): grid.set_point_solid(cell)
	var origin := Vector2i(((a - grid.offset) / CELL).round())
	var destination := Vector2i(((b - grid.offset) / CELL).round())
	grid.set_point_solid(origin, false)
	var path := grid.get_point_path(origin, destination, true)
	if not path.is_empty(): path.remove_at(0)
	return path
