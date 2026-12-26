extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## 所有矿区设施通过背包的最近目标交互。勘验台、取样铸牌与补给箱各保留单一实体碰撞。

const REACH := 1.8
const MAX_HEIGHT_DIFFERENCE := 2.0

@export var receiver_path: NodePath
@export var control_id: StringName
@export var caption := "机关"
@export var accent := Color(0.38, 0.83, 0.8)

@onready var _receiver := get_node_or_null(receiver_path)
@onready var _label: Label3D = $Caption
@onready var _signal_mesh: MeshInstance3D = $Signal
@onready var _body: StaticBody3D = $Base
var _material: StandardMaterial3D

func _ready() -> void:
	add_to_group("world_interactables")
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_signal_mesh.material_override = _material
	match control_id:
		&"survey": _make_bench()
		&"inspect": _make_plate()
		&"reward": _make_chest()
	set_display(caption, false)

func set_display(text: String, lit: bool) -> void:
	_label.text = text
	_material.albedo_color = accent if lit else accent.darkened(0.62)

## 世界模型和 E 的视线豁免共用同一个 Base，玩家和弹道均按柜体尺寸碰撞。
func _base(dimensions: Vector3, color: Color) -> void:
	var surface := BoxMesh.new()
	surface.size = dimensions
	var stone := StandardMaterial3D.new()
	stone.albedo_color = color
	surface.material = stone
	$Base/Mesh.mesh = surface
	var shape := BoxShape3D.new()
	shape.size = dimensions
	$Base/CollisionShape3D.shape = shape
	_body.position.y = dimensions.y * 0.5

func _block(at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	geometry.material = material
	part.mesh = geometry
	add_child(part)
	part.position = at
	return part

func _lamp(at: Vector3, dimensions: Vector3) -> void:
	var lamp := BoxMesh.new()
	lamp.size = dimensions
	_signal_mesh.mesh = lamp
	_signal_mesh.position = at
	_signal_mesh.rotation = Vector3.ZERO

func _make_bench() -> void:
	_base(Vector3(2.15,0.88,1.0), Color("#51463b"))
	_block(Vector3(0,0.91,0), Vector3(2.26,0.11,1.07), Color("#876748"))
	# 岩芯与抽屉同排，台面和弹窗均沿井口至井底铺开。
	for i in 3:
		var x := (i-1)*0.65
		_block(Vector3(x,0.47,0.52),Vector3(0.59,0.49,0.045),Color("#6f5946"))
		_block(Vector3(x,0.52,0.56),Vector3(0.20,0.06,0.06),Color("#cfab6f"))
		var chip := _block(Vector3(x,1.02,0),Vector3(0.48,0.14,0.47),Color("#99968b").darkened(i*0.09))
		chip.rotation.y = (i-1)*0.09
		var vein := _block(Vector3(x,1.096,0),Vector3(0.044,0.009,0.35),Color("#d9b782"))
		vein.rotation.y = 0.38
	_lamp(Vector3(-0.96,1.01,-0.34),Vector3(0.14,0.11,0.14))
	_label.position.y = 1.54

func _make_plate() -> void:
	_base(Vector3(0.83,0.82,0.35),Color("#55504a"))
	var face := _block(Vector3(0,0.98,0.0),Vector3(0.96,0.55,0.10),Color("#9b7853"))
	face.rotation.x = -0.30
	for i in 3:
		_block(Vector3(-0.07,0.90+i*0.09,0.074),Vector3(0.54-i*0.05,0.021,0.045),Color("#584432"))
	_lamp(Vector3(0.34,1.12,0.056),Vector3(0.07,0.07,0.055))
	_label.position.y = 1.48

func _make_chest() -> void:
	_base(Vector3(1.18,0.70,0.76),Color("#68503c"))
	_block(Vector3(0,0.72,0),Vector3(1.23,0.09,0.80),Color("#866748"))
	for x in [-0.40,0.40]:
		_block(Vector3(x,0.39,0),Vector3(0.10,0.77,0.78),Color("#454947"))
	_lamp(Vector3(0,0.50,0.41),Vector3(0.13,0.17,0.07))
	_label.position.y = 1.17

func can_interact(player: CharacterBody3D) -> bool:
	if not is_instance_valid(player) or not player.can_process() or player.is_dead() or not can_process():
		return false
	if not is_visible_in_tree() or not is_instance_valid(_receiver) or not _receiver.can_process():
		return false
	var offset := player.global_position - global_position
	if absf(offset.y) > MAX_HEIGHT_DIFFERENCE or Vector2(offset.x, offset.z).length() > REACH:
		return false
	if not _receiver.is_control_available(control_id, player):
		return false
	var start := player.global_position + Vector3.UP * 0.8
	var finish := global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(start, finish, 1, [player.get_rid(), _body.get_rid()])
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func try_interact(player: CharacterBody3D) -> bool:
	return can_interact(player) and _receiver.perform_control(control_id, player)

func get_interaction_prompt() -> String:
	if is_instance_valid(_receiver) and _receiver.has_method("get_control_prompt"):
		return _receiver.get_control_prompt(control_id)
	return "[" + Keys.key("interact") + "] " + caption
