@tool
extends RefCounted
## Visual meshes only. Every fitted part stays inside the supplied original envelope.
const VISUALS := preload("res://scenes/dungeon/almsyone_visuals.gd")
const WALL := preload("res://assets/dungeon/almsyone/SM_Wall.glb")
const PILLAR := preload("res://assets/dungeon/almsyone/SM_Pillar.glb")
var visuals := VISUALS.new()
var _bounds: Dictionary = {}
var _materials: Dictionary = {}

func bounds(scene: PackedScene, yaw := 0.0) -> AABB:
	var key := scene.resource_path+str(yaw)
	if not _bounds.has(key):
		var result := AABB()
		var first := true
		for part in visuals.parts(scene):
			var box: AABB = Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)*part.transform*part.mesh.get_aabb()
			result = box if first else result.merge(box)
			first = false
		_bounds[key] = result
	return _bounds[key]

func fit(parent: Node3D, scene: PackedScene, label: String, center: Vector3, size: Vector3, yaw := 0.0) -> Node3D:
	var box := bounds(scene,yaw)
	var factor := size / box.size
	var basis := Basis.from_scale(factor)*Basis(Vector3.UP,yaw)
	return visuals.add_model(parent,scene,label,Transform3D(basis,center-box.get_center()*factor))

func box(parent: Node3D, label: String, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	var block := BoxMesh.new()
	block.size = size
	var key := color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.88
		_materials[key] = material
	block.material = _materials[key]
	mesh.mesh = block
	mesh.position = center
	parent.add_child(mesh)
	return mesh

func courses(parent: Node3D, center: Vector3, size: Vector3, label: String) -> void:
	var along_x := size.x > size.z
	var length := size.x if along_x else size.z
	var count := maxi(1,ceili(length/1.05))
	for i in count:
		var piece := size
		var position := center
		if along_x:
			piece.x = length/count-0.014
			position.x += -length/2+(i+0.5)*length/count
		else:
			piece.z = length/count-0.014
			position.z += -length/2+(i+0.5)*length/count
		var tone: Color = [Color("292b28"),Color("30322e"),Color("33342f")][i%3]
		box(parent,label+str(i),position,piece,tone)
