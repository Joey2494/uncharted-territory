extends StaticBody3D
## 王城机关使用共用物品交互入口。指引与按键经过同一个距离和遮挡检查。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
var world: Node3D
var station_id: StringName
var title: String
var kind: StringName

func _ready() -> void:
	collision_mask = 0
	var size := Vector3(0.65, 0.75, 0.64)
	if kind == &"desk": size = Vector3(2.1, 0.91, 1.02)
	if kind == &"chest": size = Vector3(1.4, 0.78, 0.96)
	if kind == &"crown": size = Vector3(0.8, 0.35, 0.72)
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.position.y = size.y * 0.5
	collider.shape = box
	add_child(collider)
	if kind != &"lamp":
		Layout.block(self, collider.position, size, Color("#6f4d34"))
		Layout.block(self, Vector3(0, size.y, 0), Vector3(size.x, 0.08, size.z), Layout.BRASS)
	match kind:
		&"desk":
			for x in [-0.58, 0.0, 0.58]:
				Layout.block(self, Vector3(x, size.y + 0.07, 0), Vector3(0.26, 0.09, 0.79), Color("#cfaa6e"))
		&"lever":
			var lever := Layout.block(self, Vector3(0, 1.0, 0), Vector3(0.13, 0.55, 0.17), Layout.BRASS)
			lever.rotation.z = -0.45
		&"chest":
			Layout.block(self, Vector3(0, 0.52, size.z / 2), Vector3(0.19, 0.23, 0.08), Color("#e8be6a"))
		&"crown":
			for x in [-0.23, -0.01, 0.27]:
				var shard := Layout.block(self, Vector3(x, 0.50, 0), Vector3(0.13, 0.24, 0.13), Color("#d3ab52"), true)
				shard.rotation.z = x * 2.3
	add_to_group("world_interactables")

func can_interact(actor: CharacterBody3D) -> bool:
	if not is_visible_in_tree() or not world.is_control_available(station_id, actor):
		return false
	var offset := global_position - actor.global_position
	if absf(offset.y) > 1.3 or Vector2(offset.x, offset.z).length_squared() > 1.85 * 1.85:
		return false
	var at := actor.global_position + Vector3.UP * 0.82
	var end := Vector3(global_position.x, at.y, global_position.z)
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at, end, 1, [get_rid(), actor.get_rid()])).is_empty()

func get_interaction_prompt() -> String:
	return "[E] " + title

func try_interact(actor: CharacterBody3D) -> bool:
	return can_interact(actor) and world.perform_control(station_id)
