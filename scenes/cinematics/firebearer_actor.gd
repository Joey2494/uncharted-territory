extends Node3D

const CHARACTERS := preload("res://scenes/player/character_catalog.gd")
const MOTION := preload("res://assets/characters/kaykit/animations/locomotion.tres")
const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const CORE := preload("res://scenes/cinematics/night_lantern_core.gdshader")
const TOWER := preload("res://scenes/cinematics/firebearer_tower.gd")
const IDLE := &"locomotion/Idle_A"
const WALK := &"locomotion/Walking_A"

var _skeleton: Skeleton3D
var _motion: AnimationPlayer
var _sigil: Node3D
var _fire: ShaderMaterial
var _light: OmniLight3D


func _ready() -> void:
	var model := CHARACTERS.create_model("knight")
	model.name = "Knight"
	model.scale = Vector3.ONE * 0.81
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.visible and mesh.get_active_material(0) is StandardMaterial3D:
			var ink := mesh.get_active_material(0).duplicate() as StandardMaterial3D
			ink.albedo_color *= Color("b5aaa0")
			ink.roughness = 0.76
			mesh.material_override = ink
	_skeleton = model.find_child("Skeleton3D", true, false)
	_motion = AnimationPlayer.new()
	_motion.root_node = NodePath("../Knight")
	_motion.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_motion.add_animation_library(&"locomotion", MOTION)
	add_child(_motion)
	_build_sigil()
	present(0.0)


func present(time: float, distance := -1.0, reach := Vector3.ZERO, offer := 0.0) -> Vector3:
	var clip := IDLE if distance < 0.0 else WALK
	if _motion.assigned_animation != clip:
		_motion.play(clip)
		_motion.advance(0.0)
	var phase := time * 0.75 if distance < 0.0 else distance * 0.63 / scale.x
	_motion.seek(fposmod(phase, _motion.get_animation(clip).length), true)
	if distance<0.:
		var head:=_skeleton.find_bone("head")
		var glance:=smoothstep(9.15,10.4,time)*(1.-smoothstep(12.35,14.4,time))
		var nod:=sin(PI*smoothstep(13.6,15.18,time))
		var tilt:=Vector3(.22*glance+.12*nod,-.20*(1.-glance),.025*glance)
		_skeleton.set_bone_pose_rotation(head,_skeleton.get_bone_pose_rotation(head)*Quaternion.from_euler(tilt))
	if offer > 0.0:
		_reach_for_map(reach, offer)
	var chest := _skeleton.get_bone_global_pose(_skeleton.find_bone("chest")).origin
	var local_chest := to_local(_skeleton.to_global(chest))
	_sigil.position = Vector3(local_chest.x, local_chest.y - 0.095, local_chest.z + 0.249)
	var flicker := sin(time * 8.2) * 0.083 + sin(time * 17.0) * 0.036
	_fire.set_shader_parameter("power", 0.64 + flicker)
	_fire.set_shader_parameter("shot_time", time)
	_light.light_energy = 0.52 + flicker
	return _skeleton.to_global(_skeleton.get_bone_global_pose(_skeleton.find_bone("hand.r")).origin)


func ember_position() -> Vector3:
	return _sigil.global_position


func _reach_for_map(target: Vector3, weight: float) -> void:
	var shoulder := _skeleton.find_bone("upperarm.r")
	var elbow := _skeleton.find_bone("lowerarm.r")
	var hand := _skeleton.find_bone("hand.r")
	var a := _skeleton.get_bone_global_pose(shoulder).origin
	var b := _skeleton.get_bone_global_pose(elbow).origin
	var c := _skeleton.get_bone_global_pose(hand).origin
	var goal := c.lerp(_skeleton.to_local(target), weight)
	var first := a.distance_to(b)
	var second := b.distance_to(c)
	var span := clampf(a.distance_to(goal), absf(first - second) + 0.005, first + second - 0.005)
	var direction := (goal - a).normalized()
	if direction.is_zero_approx():
		return
	var along := (first * first - second * second + span * span) / (2.0 * span)
	var bend := (Vector3.DOWN - direction * direction.dot(Vector3.DOWN)).normalized()
	var elbow_goal := a + direction * along + bend * sqrt(maxf(first * first - along * along, 0.0))
	_aim_bone(shoulder, b - a, elbow_goal - a)
	b = _skeleton.get_bone_global_pose(elbow).origin
	c = _skeleton.get_bone_global_pose(hand).origin
	_aim_bone(elbow, c - b, a + direction * span - b)


func _aim_bone(index: int, from: Vector3, to: Vector3) -> void:
	if from.is_zero_approx() or to.is_zero_approx():
		return
	var parent := _skeleton.get_bone_parent(index)
	var parent_rotation := _skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var current := _skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
	var aimed := Quaternion(from.normalized(), to.normalized()) * current
	_skeleton.set_bone_pose_rotation(index, parent_rotation.inverse() * aimed)


func _build_sigil() -> void:
	_sigil = Node3D.new()
	_sigil.name = "ChestEmber"
	add_child(_sigil)
	var rim := MESHES.new()
	rim.weathered(&"brass", Color("87653a"), 0.0, 0.62, 0.61)
	rim.solid(&"recess", Color("221714"))
	rim.box(Vector3.ZERO, Vector3(0.176, 0.176, 0.047), &"brass", Vector3(0, 0, PI * 0.25))
	rim.box(Vector3.BACK * 0.029, Vector3(0.135, 0.135, 0.036), &"recess", Vector3(0, 0, PI * 0.25))
	rim.mount(_sigil)
	var flame := SphereMesh.new()
	flame.radius = 0.050
	flame.height = 0.145
	var core := MeshInstance3D.new()
	core.mesh = flame
	core.position.z = 0.055
	core.scale.z = 0.34
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire = ShaderMaterial.new()
	_fire.shader = CORE
	core.material_override = _fire
	_sigil.add_child(core)
	_light = TOWER.light_at(_sigil, Vector3(0.0, 0.02, 0.20), Color("ffb36a"), 0.52, 2.65)
