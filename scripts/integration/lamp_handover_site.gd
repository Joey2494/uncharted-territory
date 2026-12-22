extends "res://scripts/integration/adventure_site.gd"
## 开砖后灯机显形；双手接过、回到俯视镜头后再读警报。
const LAMP := preload("res://scripts/integration/ancient_lamp_machine.gd")
const DURATION := 1.0
var chapter
var prop: Node3D
var _sand: Array[MeshInstance3D] = []
var _reveal := -1.0
var _revealed := false
var _playing := false
var _returning := false
var _return_tween: Tween
var _elapsed := 0.0
var _player: CharacterBody3D
var _rig: Skeleton3D
var _animator: AnimationPlayer
var _camera: Camera3D
var _shot: Camera3D
var _saved := {}
var _feet: Dictionary = {}
var _weapon: Node3D
var _interaction_view := Transform3D.IDENTITY
var _hidden_labels: Array[Node3D] = []
var _overhead: CanvasLayer

func _ready() -> void:
	super._ready()
	collision_layer = 0

func _build_model() -> void:
	prop = LAMP.new()
	prop.name = "AncientLampMachine"
	add_child(prop)
	for i in 18:
		var grain := _box("SandClump", Vector3.ZERO, Vector3(0.15, 0.11, 0.13), Color("75654e"))
		var angle := i * 2.4
		grain.position = Vector3(cos(angle) * 0.21, 0.08 + (i % 4) * 0.085, sin(angle) * 0.16)
		grain.rotation = Vector3(0.1 * i, angle, 0.13 * i)
		_sand.append(grain)

func reveal_at(at: Vector3) -> void:
	global_position = at
	set_available(true)
	_reveal = 0.0

func get_interaction_prompt() -> String:
	return "[E] 拾取灯机"

func try_interact(player: CharacterBody3D) -> bool:
	if not can_interact(player) or chapter == null: return false
	return chapter.play_lamp_handover()

func can_interact(player: CharacterBody3D) -> bool:
	return _revealed and not _playing and not chapter._echo_played and super.can_interact(player)

func begin_pickup() -> bool:
	if not _revealed or _playing or _returning: return false
	_player = story.host._player
	_rig = _player.get_node("Visuals").find_child("Skeleton3D", true, false)
	_animator = _player.get_node("Visuals/Model/AnimationPlayer")
	_camera = story.world.get_node("Camera3D")
	_weapon = _rig.find_child("EquippedWeapon", true, false)
	_overhead = _player.get_node_or_null("PlayerOverheadBars")
	_saved = {"mode": _player.process_mode, "physics": _player.is_physics_processing(), "visual": _player.visuals.transform,
		"at": _player.global_position, "prop": prop.global_position, "callback": _animator.callback_mode_process,
		"clip": _animator.assigned_animation, "time": _animator.current_animation_position,
		"playing": _animator.is_playing(), "speed": _animator.speed_scale,
		"camera_process": _camera.is_processing(), "camera_physics": _camera.is_physics_processing(),
		"weapon_visible": _weapon.visible if _weapon != null else false,
		"overhead_visible": _overhead.visible if _overhead != null else false}
	_player.velocity = Vector3.ZERO
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.set_physics_process(false)
	_camera.set_process(false)
	_camera.set_physics_process(false)
	if _weapon != null: _weapon.hide()
	if _overhead != null: _overhead.hide()
	_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animator.play(&"locomotion/Idle_A", 0)
	_animator.seek(0, true)
	for side: String in ["l", "r"]:
		_feet[side] = _rig.get_bone_global_pose(_rig.find_bone("foot." + side)).origin
	_shot = Camera3D.new()
	_shot.name = "LampPickupCamera"
	story.world.add_child(_shot)
	_shot.global_transform = _camera.global_transform
	_shot.fov = _camera.fov
	_interaction_view = _choose_interaction_view()
	# Nearby pickup captions can otherwise cover the hands in the closer view.
	for label: Node3D in story.world.find_children("*", "Label3D", true, false):
		if label.is_visible_in_tree():
			_hidden_labels.append(label)
			label.hide()
	_shot.make_current()
	story.set_cinematic(true)
	_playing = true
	# Establish the shot before the one-second body action starts.
	_elapsed = -0.20
	return true

func _input(_event: InputEvent) -> void:
	if _playing or _returning:
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _reveal >= 0.0 and not _revealed:
		_reveal = minf(_reveal + delta, 0.45)
		var amount := smoothstep(0, 0.45, _reveal)
		for i in _sand.size():
			var grain := _sand[i]
			var angle := i * 2.4
			grain.position.x = cos(angle) * (0.21 + amount * 0.30)
			grain.position.z = sin(angle) * (0.16 + amount * 0.25)
			grain.position.y = lerpf(0.08 + (i % 4) * 0.085, 0.01, amount)
			grain.scale = Vector3.ONE * (1.0 - amount)
		_revealed = _reveal == 0.45
	if not _playing: return
	_elapsed = minf(_elapsed + delta, DURATION)
	_present(_elapsed)
	if _elapsed == DURATION:
		_finish_pickup()

func _present(time: float) -> void:
	var forward: Vector3 = (_saved.prop - _saved.at) * Vector3(1, 0, 1)
	forward = forward.normalized() if not forward.is_zero_approx() else Vector3.FORWARD
	var stand: Vector3 = _saved.prop - forward * 0.42
	stand.y = _saved.at.y
	_player.global_position = (_saved.at as Vector3).lerp(stand, smoothstep(0, 0.14, time))
	_player.visuals.look_at(_player.global_position + forward, Vector3.UP)
	_rig.reset_bone_poses()
	_animator.seek(0, true)
	var crouch := smoothstep(0.12, 0.40, time) * (1.0 - smoothstep(0.48, 0.82, time))
	var hips := _rig.find_bone("hips")
	_rig.set_bone_pose_position(hips, _rig.get_bone_pose_position(hips) - Vector3.UP * crouch * 0.40)
	for side: String in ["l", "r"]:
		_reach("upperleg." + side, "lowerleg." + side, "foot." + side, _feet[side], Vector3.BACK, 1.0)
	var lifted: Vector3 = _player.global_position + forward * 0.29 + Vector3.UP * 0.74
	prop.global_position = (_saved.prop as Vector3).lerp(lifted, smoothstep(0.42, 0.78, time))
	prop.global_basis = _player.visuals.global_basis * Basis(Vector3.UP, PI)
	var grip_weight := smoothstep(0.14, 0.40, time) * (1.0 - smoothstep(0.90, 1.0, time))
	for side: String in ["l", "r"]:
		var grip: Marker3D = prop.get_node("LeftGrip" if side == "l" else "RightGrip")
		var pole := Vector3(1 if side == "l" else -1, -0.5, 0)
		_reach("upperarm." + side, "lowerarm." + side, "hand." + side, _rig.to_local(grip.global_position), pole, grip_weight)
	# Hold one composition throughout the crouch and rise instead of aiming at
	# the moving lamp or orbiting behind the character's head.
	var weight := smoothstep(-0.20, 0.0, time)
	_shot.global_transform = _camera.global_transform.interpolate_with(_interaction_view, weight)
	_shot.fov = lerpf(_camera.fov, 55, weight)

func _choose_interaction_view() -> Transform3D:
	var at: Vector3 = _saved.at
	var lamp: Vector3 = _saved.prop
	var forward := ((lamp - at) * Vector3(1, 0, 1)).normalized()
	if forward.is_zero_approx(): forward = Vector3.FORWARD
	var right := forward.cross(Vector3.UP)
	var focus := at.lerp(lamp, 0.5) + Vector3.UP * 0.85
	var points: Array[Vector3] = [at + Vector3.UP * 1.8, at + Vector3.UP * 0.65,
		lamp + Vector3.UP * 0.22, lamp - forward * 0.42 + Vector3.UP * 1.8,
		lamp - forward * 0.42 + Vector3.UP * 0.55]
	var blockers: Array[MeshInstance3D] = []
	var corpse: Node3D = story.world.get_node_or_null("BossRemains")
	if corpse != null:
		for mesh: MeshInstance3D in corpse.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree(): blockers.append(mesh)
	for structure: Node3D in get_tree().get_nodes_in_group("tomb_visual_occluders"):
		if not story.world.is_ancestor_of(structure): continue
		for mesh: MeshInstance3D in structure.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree(): blockers.append(mesh)
	var best := Transform3D.IDENTITY
	var best_cost := INF
	for angle: float in [-0.85, 0.85, -1.4, 1.4, -2.1, 2.1]:
		var eye := focus + (forward * cos(angle) + right * sin(angle)) * 4.4 + Vector3.UP * 3.3
		var cost := 0.0
		for target: Vector3 in points:
			var query := PhysicsRayQueryParameters3D.create(eye, target, 1, [_player.get_rid(), get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): cost += 20.0
			for mesh: MeshInstance3D in blockers:
				var inverse := mesh.global_transform.affine_inverse()
				if mesh.get_aabb().intersects_segment(inverse * eye, inverse * target):
					cost += 1.0
		if cost < best_cost:
			best_cost = cost
			best = Transform3D(Basis.IDENTITY, eye).looking_at(focus)
	return best

func _reach(upper_name: String, lower_name: String, end_name: String, target: Vector3, pole: Vector3, weight: float) -> void:
	var upper := _rig.find_bone(upper_name)
	var lower := _rig.find_bone(lower_name)
	var end := _rig.find_bone(end_name)
	var upper_pose := _rig.get_bone_pose_rotation(upper)
	var lower_pose := _rig.get_bone_pose_rotation(lower)
	var a := _rig.get_bone_global_pose(upper).origin
	var b := _rig.get_bone_global_pose(lower).origin
	var c := _rig.get_bone_global_pose(end).origin
	var first := a.distance_to(b)
	var second := b.distance_to(c)
	var span := clampf(a.distance_to(target), absf(first - second) + 0.002, first + second - 0.002)
	var direction := (target - a).normalized()
	var along := (first * first - second * second + span * span) / (2 * span)
	var bend := (pole - direction * direction.dot(pole)).normalized()
	var elbow := a + direction * along + bend * sqrt(maxf(first * first - along * along, 0))
	_aim(upper, b - a, elbow - a)
	b = _rig.get_bone_global_pose(lower).origin
	c = _rig.get_bone_global_pose(end).origin
	_aim(lower, c - b, a + direction * span - b)
	_rig.set_bone_pose_rotation(upper, upper_pose.slerp(_rig.get_bone_pose_rotation(upper), weight))
	_rig.set_bone_pose_rotation(lower, lower_pose.slerp(_rig.get_bone_pose_rotation(lower), weight))

func _aim(index: int, from: Vector3, to: Vector3) -> void:
	if from.is_zero_approx() or to.is_zero_approx(): return
	var parent := _rig.get_bone_parent(index)
	var basis := _rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var current := _rig.get_bone_global_pose(index).basis.get_rotation_quaternion()
	_rig.set_bone_pose_rotation(index, basis.inverse() * Quaternion(from.normalized(), to.normalized()) * current)

func _finish_pickup() -> void:
	_playing = false
	prop.hide()
	set_available(false)
	# Return only after the rise and two-handed pickup have finished in full view.
	_returning = true
	_return_tween = create_tween().set_parallel(true)
	_return_tween.tween_property(_shot,"global_transform",_camera.global_transform,0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_return_tween.tween_property(_shot,"fov",_saved.get("camera_fov",_camera.fov),0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_return_tween.chain().tween_callback(_complete_pickup)

func _complete_pickup() -> void:
	_returning = false
	_restore()
	chapter._handover_playing = false
	chapter.on_lamp_machine_taken()

func _restore() -> void:
	if not is_instance_valid(_player): return
	_player.visuals.transform = _saved.visual
	_rig.reset_bone_poses()
	_animator.callback_mode_process = _saved.callback
	_animator.speed_scale = _saved.speed
	_animator.play(_saved.clip, 0)
	_animator.seek(_saved.time, true)
	if not _saved.playing: _animator.pause()
	if _weapon != null: _weapon.visible = _saved.weapon_visible
	if is_instance_valid(_overhead): _overhead.visible = _saved.overhead_visible
	_player.process_mode = _saved.mode
	_player.set_physics_process(_saved.physics)
	if is_instance_valid(_camera):
		_camera.set_process(_saved.camera_process)
		_camera.set_physics_process(_saved.camera_physics)
		if _camera.is_inside_tree(): _camera.make_current()
	if is_instance_valid(_shot): _shot.queue_free()
	for label: Node3D in _hidden_labels:
		if is_instance_valid(label): label.show()
	_hidden_labels.clear()
	if is_instance_valid(story): story.set_cinematic(false)

func _exit_tree() -> void:
	if _playing or _returning:
		if _return_tween != null: _return_tween.kill()
		_restore()
