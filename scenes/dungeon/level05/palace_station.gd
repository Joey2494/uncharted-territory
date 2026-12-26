extends StaticBody3D
## 王城机关使用共用物品交互入口。指引与按键经过同一个距离和遮挡检查。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const Art = preload("res://addons/ziyuan_level05/art.gd")
var world: Node3D
var station_id: StringName
var title: String
var kind: StringName
var _imprint_band: StandardMaterial3D

func _ready() -> void:
	collision_mask = 0
	add_to_group("world_interactables")
	if station_id in [&"watch_lamp", &"king_left", &"king_right"] or String(station_id).begins_with("ward"):
		add_to_group("combat_story_interaction")
	if kind == &"imprint":
		# 地印齐平铺设，角色能踩到印心。铜环不占据实体碰撞层。
		collision_layer = 0
		_imprint_band = Art.material(Color("#8f734e"), true)
		Art.rod(self, Vector3.UP * 0.012, Vector3.UP * 0.052, 0.83, Art.material(Color("#292e32")))
		Art.ring(self, Vector3.UP * 0.06, 0.78, 0.034, _imprint_band)
		Art.ring(self, Vector3.UP * 0.06, 0.60, 0.012, _imprint_band)
		var seal := Art.box(self, Vector3.UP * 0.06, Vector3(0.36, 0.022, 0.36), _imprint_band)
		seal.rotation.y = PI * 0.25
		return
	var size := Vector3(0.65, 0.75, 0.64)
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
		&"lever":
			var lever := Layout.block(self, Vector3(0, 1.0, 0), Vector3(0.13, 0.55, 0.17), Layout.BRASS)
			lever.rotation.z = -0.45
		&"chest":
			Layout.block(self, Vector3(0, 0.52, size.z / 2), Vector3(0.19, 0.23, 0.08), Color("#e8be6a"))
		&"crown":
			for x in [-0.23, -0.01, 0.27]:
				var shard := Layout.block(self, Vector3(x, 0.50, 0), Vector3(0.13, 0.24, 0.13), Color("#d3ab52"), true)
				shard.rotation.z = x * 2.3
		&"bell":
			var gold := Art.material(Color("#b58b55"), true)
			Art.rod(self, Vector3(0, 0.83, 0), Vector3(0, 1.09, 0), 0.3, gold, 0.56)
			Art.ellipsoid(self, Vector3(0, 1.13, 0), Vector3(0.17, 0.2, 0.17), gold)

func set_imprint_color(color: Color, lit: bool) -> void:
	_imprint_band.albedo_color = color
	_imprint_band.emission = color
	_imprint_band.emission_enabled = lit
	_imprint_band.emission_energy_multiplier = 0.48

func can_interact(actor: CharacterBody3D) -> bool:
	if not is_visible_in_tree() or not world.is_control_available(station_id, actor):
		return false
	var offset := global_position - actor.global_position
	var radius := 0.96 if kind == &"imprint" else 1.85
	if station_id == &"shelf":
		# 站在柜体正面和铜印之间都能取书，背后与两侧不能穿柜操作。
		if offset.z < -1.15 or offset.z > 2.15 or absf(offset.x) > 1.9: return false
		radius = 2.9
	if absf(offset.y) > 1.3 or Vector2(offset.x, offset.z).length_squared() > radius * radius:
		return false
	var at := actor.global_position + Vector3.UP * 0.82
	var end := Vector3(global_position.x, at.y, global_position.z)
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at, end, 1, [get_rid(), actor.get_rid()])).is_empty()

func get_interaction_prompt() -> String:
	return "[%s] " % preload("res://scripts/integration/game_controls.gd").key("interact") + title

func try_interact(actor: CharacterBody3D) -> bool:
	return can_interact(actor) and world.perform_control(station_id)
