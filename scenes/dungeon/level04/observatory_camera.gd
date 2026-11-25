extends "res://scenes/dungeon/fixed_follow_camera.gd"
## 新版十二房、十六通路共用玩家跟随与固定视距，不再按战斗房包围盒拉远。

func _ready() -> void:
	set_safe_frame(Rect2(0.07,0.18,0.86,0.72))
	super._ready()

func _update_occluders(actors: Array[Node3D], delta: float) -> void:
	super._update_occluders(actors,delta)
	var points := _actor_visibility_points(actors)
	var eye := get_camera_transform().origin
	for mesh in get_tree().get_nodes_in_group("observatory_visual_occluders"):
		if not get_parent().is_ancestor_of(mesh) or not mesh.is_visible_in_tree(): continue
		var inverse: Transform3D = mesh.global_transform.affine_inverse()
		var bounds: AABB = mesh.get_aabb().grow(0.12)
		var blocked := false
		for point in points:
			if bounds.intersects_segment(inverse*eye,inverse*point) != null:
				blocked = true
				break
		if mesh.get_meta("observatory_mirror_surface",false):
			mesh.material_override.set_shader_parameter("occlusion_alpha",0.04 if blocked else 1.0)
			continue
		if not blocked: continue
		var id: int = mesh.get_instance_id()
		if not _faded_meshes.has(id): _remember_occluder(mesh)
		if _faded_meshes.has(id):
			var entry: Dictionary = _faded_meshes[id]
			entry.fade = 0.96
			var material: BaseMaterial3D = entry.material
			var color := material.albedo_color
			color.a = entry.alpha*0.04
			material.albedo_color = color
