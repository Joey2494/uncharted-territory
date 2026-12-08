extends StaticBody3D
## The inspectable and its footprint share one transform. E uses the inventory's nearest-target arbitration.
var story: Node
var record_id: String
var kind: String
var title: String
var available := true

func _ready() -> void:
	add_to_group("world_interactables")
	collision_layer = 1
	collision_mask = 0
	_build_model()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.72,1.14,0.34)
	var collision := CollisionShape3D.new()
	collision.name = "Footprint"
	collision.shape = shape
	collision.position.y = 0.57
	add_child(collision)
	set_available(available)

func _build_model() -> void:
	var palette: Dictionary = {
		"paper": ["5b412e","d8b884"], "wood": ["463026","946a43"],
		"stone": ["454848","8b8979"], "metal": ["304443","a27d4c"],
		"glass": ["293b44","65939b"]
	}
	var colors: Array = palette.get(kind, palette.paper)
	var dark := Color(colors[0])
	var face := Color(colors[1])
	_box("Foot", Vector3(0,0.09,0), Vector3(0.64,0.18,0.44), dark)
	_box("Spine", Vector3(0,0.45,0), Vector3(0.22,0.76,0.18), dark)
	var panel := _box("Panel", Vector3(0,0.86,0), Vector3(0.83,0.57,0.11), dark)
	panel.rotation.x = -0.38
	var inset := _box("Face", Vector3.ZERO, Vector3(0.73,0.47,0.026), face, panel)
	inset.position.z = 0.069
	if kind == "wood":
		for y in [-0.10,0.09]:
			_box("Seam",Vector3(0,y,0.018),Vector3(0.72,0.014,0.008),dark,inset)
	elif kind == "glass":
		_box("Film",Vector3(-0.08,0,0.02),Vector3(0.39,0.32,0.012),face.lightened(0.25),inset)
	for i in 3:
		_box("Inscription",Vector3(-0.10,0.11-i*0.09,0.035),Vector3(0.40-i*0.075,0.019,0.012),dark,inset)

func _box(label_text: String, at: Vector3, dimensions: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh_box := BoxMesh.new()
	mesh_box.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	var part := MeshInstance3D.new()
	part.name = label_text
	part.mesh = mesh_box
	part.material_override = material
	parent.add_child(part,true)
	part.position = at
	return part

func set_available(value: bool) -> void:
	available = value
	visible = value
	if has_node("Footprint"):
		$Footprint.set_deferred("disabled",not value)

func can_interact(player: CharacterBody3D) -> bool:
	if not available or not is_visible_in_tree() or not player.can_process() or player.is_dead(): return false
	var offset := player.global_position - global_position
	if absf(offset.y) > 1.3 or Vector2(offset.x,offset.z).length() > 1.9: return false
	if not story.can_inspect(): return false
	var origin := player.global_position + Vector3.UP * 0.84
	var end := Vector3(global_position.x,origin.y,global_position.z)
	if origin.is_equal_approx(end): return true
	var ray := PhysicsRayQueryParameters3D.create(origin,end,1,[player.get_rid(),get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func get_interaction_prompt() -> String:
	var verb: String = {"paper":"展开","wood":"翻看","stone":"辨读","metal":"擦读","glass":"检视"}.get(kind,"查看")
	return "[E] %s%s" % [verb,title]

func try_interact(player: CharacterBody3D) -> bool:
	return can_interact(player) and story.inspect(record_id)
