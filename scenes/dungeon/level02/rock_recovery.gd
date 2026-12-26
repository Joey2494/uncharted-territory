extends RefCounted
## 只处理矿石接触，避免把顶着关闭的门、停下施法或静止读手记当成卡住。
var origin := Vector3.INF
var idle := 0.0
var displaced := false

func step(map: Node3D, actor: CharacterBody3D, delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if input.is_zero_approx() or not actor.can_process() or actor.is_dodging() or actor.get_node("CharacterAbility").is_casting():
		origin = actor.global_position
		idle = 0
		displaced = false
		return
	if actor.global_position.distance_squared_to(origin) > 0.0025:
		origin = actor.global_position
		idle = 0
		return
	if displaced: return
	idle += delta
	if idle < 0.5: return
	idle = 0
	var touching := false
	for i in actor.get_slide_collision_count():
		var body := actor.get_slide_collision(i).get_collider() as Node
		if body and body.is_in_group("mine_rocks"): touching = true
	if not touching: return
	var space := actor.get_world_3d().direct_space_state
	var shape := actor.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid()]
	var region: Node3D = map.get_region_at(actor.global_position)
	var away := Vector3(-input.x, 0, -input.y).normalized()
	for distance in [0.35, 0.6, 0.9, 1.2]:
		for i in [0, 1, -1, 2, -2, 3, -3, 4]:
			var offset: Vector3 = away.rotated(Vector3.UP, i * PI / 4.0) * distance
			var point := actor.global_position + offset
			if region == null or map.get_region_at(point) != region: continue
			var support := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				point + Vector3.UP * 0.65, point - Vector3.UP * 0.25, 1))
			if support.is_empty() or support.collider.name != "Floor": continue
			point.y = support.position.y + 0.025
			query.transform = shape.global_transform
			query.transform.origin = point + shape.position
			if not space.intersect_shape(query, 1).is_empty(): continue
			if actor.test_move(actor.global_transform, point - actor.global_position): continue
			actor.global_position = point
			actor.velocity = Vector3.ZERO
			displaced = true
			return
