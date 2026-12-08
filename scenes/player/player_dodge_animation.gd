extends Node
## Shared dodge presentation. Player owns dodge movement and invulnerability timing.

const FORWARD: StringName = &"dodge/Dodge_Forward"
const BACKWARD: StringName = &"dodge/Dodge_Backward"
const LEFT: StringName = &"dodge/Dodge_Left"
const RIGHT: StringName = &"dodge/Dodge_Right"

@onready var _actor: CharacterBody3D = get_parent()
@onready var _visuals: Node3D = $"../Visuals"
@onready var _locomotion: Node = $"../LocomotionAnimation"
@onready var _hit_animation: Node = $"../HitAnimation"
@onready var _cast_animation: Node = $"../CastAnimation"
@onready var _animator: AnimationPlayer = $"../Visuals/Model/AnimationPlayer"

var _playing: bool = false
var _clip: StringName = &""
var _previous_callback_mode: AnimationMixer.AnimationCallbackModeProcess
const DODGE_OPACITY := 0.45
const GHOST_INTERVAL := 0.04
const GHOST_LIFETIME := 0.22
const MAX_GHOSTS := 6
var _opacity_bindings: Array[Dictionary] = []
var _dodge_label: Label3D
var _ghosts: Array[Dictionary] = []
var _ghost_clock := 0.0
var _last_ghost_position := Vector3.ZERO


func _ready() -> void:
	_actor.dodge_started.connect(_on_dodge_started)
	_actor.dodge_finished.connect(_on_dodge_finished)
	_actor.died.connect(_on_died)
	_dodge_label = Label3D.new()
	_dodge_label.name = "DodgeLabel"
	_dodge_label.text = "闪避"
	_dodge_label.position.y = 2.6
	_dodge_label.font_size = 48
	_dodge_label.pixel_size = 0.007
	_dodge_label.outline_size = 8
	_dodge_label.modulate = Color("fff0c9")
	_dodge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visuals.add_child(_dodge_label)
	_dodge_label.hide()


func _physics_process(delta: float) -> void:
	_update_ghosts(delta)
	_dodge_label.visible = _actor.is_dodge_invulnerable()
	if not _actor.is_dodge_invulnerable():
		_restore_opacity()
	if _playing:
		_update_pose()
	if _actor.is_dodge_invulnerable():
		_ghost_clock += delta
		if _ghost_clock >= GHOST_INTERVAL and _actor.global_position.distance_squared_to(_last_ghost_position) >= 0.04:
			_ghost_clock = 0.0
			_spawn_ghost()


func _on_dodge_started() -> void:
	# A solid hit-flash overlay must not conceal the translucent dodge state.
	_actor.get_node("HitFlash").reset()
	if _actor.is_dodge_invulnerable():
		_apply_dodge_opacity()
	# Release lower-priority actions before taking animation control.
	_cast_animation.cancel()
	_hit_animation.cancel()
	# Visuals uses -Z forward; the imported Knight is corrected by Model's PI yaw.
	var local_direction: Vector3 = _visuals.global_basis.orthonormalized().inverse() * _actor.get_dodge_direction()
	# Nearest cardinal direction; exact diagonals consistently prefer forward/back.
	if absf(local_direction.x) > absf(local_direction.z) + 0.000001:
		_clip = RIGHT if local_direction.x > 0.0 else LEFT
	else:
		_clip = BACKWARD if local_direction.z > 0.0 else FORWARD
	_playing = true
	_locomotion.set_action_override(true)
	_previous_callback_mode = _animator.callback_mode_process
	_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animator.speed_scale = 1.0
	_animator.play(_clip, 0.0)
	_update_pose()
	_ghost_clock = 0.0
	_dodge_label.visible = _actor.is_dodge_invulnerable()
	if _actor.is_dodge_invulnerable(): _spawn_ghost()


func _update_pose() -> void:
	# Sample the full 0.4 s source clip over the physical dodge's 0.2 s clock.
	# No root motion or second timer can alter displacement or drift from its end.
	var animation := _animator.get_animation(_clip)
	_animator.seek(animation.length * _actor.get_dodge_progress(), true)


func _on_dodge_finished() -> void:
	_dodge_label.hide()
	_restore_opacity()
	if not _playing:
		return
	_update_pose()
	_playing = false
	_animator.pause()
	_animator.callback_mode_process = _previous_callback_mode
	_locomotion.set_action_override(false)


func _exit_tree() -> void:
	_restore_opacity()
	_clear_ghosts(true)
	if _playing and is_instance_valid(_animator):
		_animator.callback_mode_process = _previous_callback_mode


func _transparent_copy(original: Material, opacity: float = DODGE_OPACITY) -> Material:
	# Local material copies also work with the project's Compatibility renderer.
	# Preserve shared model resources and any pre-existing material overrides.
	if not original is BaseMaterial3D:
		return original
	var material := original.duplicate() as BaseMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a *= opacity
	return material


func _apply_dodge_opacity() -> void:
	if not _opacity_bindings.is_empty(): return
	for node in _visuals.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		var surfaces: Array[Material] = []
		for surface in mesh.mesh.get_surface_count():
			surfaces.append(mesh.get_surface_override_material(surface))
		_opacity_bindings.append({"mesh":weakref(mesh), "override":mesh.material_override, "surfaces":surfaces})
		if mesh.material_override != null:
			mesh.material_override = _transparent_copy(mesh.material_override)
		else:
			for surface in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(surface, _transparent_copy(mesh.get_active_material(surface)))


func _restore_opacity() -> void:
	for binding in _opacity_bindings:
		var mesh = binding.mesh.get_ref()
		if not is_instance_valid(mesh): continue
		mesh.material_override = binding.override
		for surface in binding.surfaces.size():
			mesh.set_surface_override_material(surface, binding.surfaces[surface])
	_opacity_bindings.clear()


func _spawn_ghost() -> void:
	# Copy only the visual hierarchy, including its current skeleton pose.
	# No actor, collision, scripts, groups or gameplay signals are duplicated.
	var ghost := _visuals.duplicate(0) as Node3D
	ghost.name = "DodgeAfterimage"
	for node in ghost.find_children("*", "AnimationPlayer", true, false):
		node.get_parent().remove_child(node)
		node.free()
	var label := ghost.get_node_or_null("DodgeLabel")
	if label != null:
		ghost.remove_child(label)
		label.free()
	ghost.process_mode = Node.PROCESS_MODE_DISABLED
	var materials: Array[Dictionary] = []
	for mesh in ghost.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_overlay = null
		for surface in mesh.mesh.get_surface_count():
			var material := _transparent_copy(mesh.get_active_material(surface), 0.55) as BaseMaterial3D
			if material == null: continue
			materials.append({"material":material, "alpha":material.albedo_color.a})
			mesh.set_surface_override_material(surface, material)
		mesh.material_override = null
	_actor.add_child(ghost)
	ghost.top_level = true
	ghost.global_transform = _visuals.global_transform
	_ghosts.append({"node":ghost, "remaining":GHOST_LIFETIME, "materials":materials})
	_last_ghost_position = _actor.global_position
	if _ghosts.size() > MAX_GHOSTS:
		var oldest: Dictionary = _ghosts.pop_front()
		oldest.node.free()


func _update_ghosts(delta: float) -> void:
	for i in range(_ghosts.size()-1, -1, -1):
		var ghost: Dictionary = _ghosts[i]
		ghost.remaining = maxf(0.0, ghost.remaining-delta)
		if not is_instance_valid(ghost.node) or ghost.remaining <= 0.0:
			if is_instance_valid(ghost.node): ghost.node.free()
			_ghosts.remove_at(i)
			continue
		for binding in ghost.materials:
			binding.material.albedo_color.a = binding.alpha * ghost.remaining/GHOST_LIFETIME


func _clear_ghosts(defer_release: bool = false) -> void:
	for ghost in _ghosts:
		if not is_instance_valid(ghost.node): continue
		if defer_release:
			# The actor can already be removing children during scene replacement.
			ghost.node.hide()
			ghost.node.queue_free()
		else: ghost.node.free()
	_ghosts.clear()


func _on_died() -> void:
	_dodge_label.hide()
	_restore_opacity()
	_clear_ghosts()
