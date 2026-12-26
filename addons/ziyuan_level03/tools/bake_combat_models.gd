extends SceneTree
## 在项目根目录运行 godot --headless --script res://addons/ziyuan_level03/tools/bake_combat_models.gd
## 图鉴、预览和原始美术模型保留原始分件。实战版只合并随同一关节运动且材料相同的几何。
const MODELS := ["BoneAxe","BoneSpike","TombSword","ChainJailer","SandKing"]
const PATH := "res://addons/ziyuan_level03/models/"
const PIVOTS := [".","Body","Body/Head","LegL","LegR","ArmL","ArmR","ChainL","ChainR"]

class Batch:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var welded := {}

	func vertex(position: Vector3, normal: Vector3, texcoord: Vector2) -> int:
		# 几毫米以下的相邻重复顶点来自分件接缝。这里以关节局部坐标焊接，避免简化时撕裂轮廓。
		var key := Vector3i((position * 320.0).round())
		if not welded.has(key):
			welded[key] = vertices.size()
			vertices.append(position)
			normals.append(normal)
			uv.append(texcoord)
		return welded[key]

	func append(source: Array, local: Transform3D) -> void:
		var normal_matrix := local.basis.inverse().transposed()
		var remap := PackedInt32Array()
		for i in source[Mesh.ARRAY_VERTEX].size():
			var v: Vector3 = local * source[Mesh.ARRAY_VERTEX][i]
			var n: Vector3 = normal_matrix * source[Mesh.ARRAY_NORMAL][i]
			var texcoord: Vector2 = source[Mesh.ARRAY_TEX_UV][i] if source[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO
			remap.append(vertex(v,n.normalized(),texcoord))
		var faces: PackedInt32Array
		if source[Mesh.ARRAY_INDEX] == null:
			faces = remap
		else:
			for i in source[Mesh.ARRAY_INDEX]: faces.append(remap[i])
		for i in range(0,faces.size(),3):
			var a := faces[i]
			var b := faces[i+1]
			var c := faces[i+2]
			if a==b or a==c or b==c: continue
			indices.append(a)
			indices.append(b)
			indices.append(c)

	func arrays() -> Array:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = vertices
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_INDEX] = indices
		return data

	func reduce() -> Array:
		var lod := ImporterMesh.new()
		lod.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays())
		lod.generate_lods(55.0,65.0,[])
		var best := indices
		for i in lod.get_surface_lod_count(0):
			var candidate := lod.get_surface_lod_indices(0,i)
			if candidate.size() < maxf(96.0,indices.size()*0.075): continue
			if candidate.size() < best.size(): best = candidate
		var compact := Batch.new()
		for i in best:
			compact.indices.append(compact.vertex(vertices[i],normals[i],uv[i]))
		return compact.arrays()

func _initialize() -> void:
	for model in MODELS:
		if not bake(model):
			quit(1)
			return
	quit()

func bake(id: String) -> bool:
	var model: Node3D = load(PATH+id+"Model.tscn").instantiate()
	var groups := {}
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var pivot: Node3D = node.get_parent()
		var local := node.transform
		while String(model.get_path_to(pivot)) not in PIVOTS:
			local = pivot.transform * local
			pivot = pivot.get_parent()
		if not groups.has(pivot): groups[pivot] = {}
		var material := node.material_override as StandardMaterial3D
		if not groups[pivot].has(material): groups[pivot][material] = Batch.new()
		var source := node.mesh
		if source is SphereMesh or source is TorusMesh:
			source = source.duplicate()
			if source is SphereMesh:
				source.radial_segments = 8
				source.rings = 4
			else:
				source.rings = 10
				source.ring_segments = 5
		# 逐零件简化再按关节、材质合批。先合并再抽稀会把小件（如眼、肋骨、指节）整块删掉。
		var part := Batch.new()
		part.append(source.surface_get_arrays(0),local)
		if not part.indices.is_empty():
			var data := part.reduce() if part.indices.size()>300 else part.arrays()
			groups[pivot][material].append(data,Transform3D.IDENTITY)
		node.free()
	var triangle_count := 0
	var surfaces := 0
	for pivot: Node3D in groups:
		var joint := MeshInstance3D.new()
		joint.name = "CombatGeometry"
		var geometry := ArrayMesh.new()
		for material: StandardMaterial3D in groups[pivot]:
			if groups[pivot][material].indices.is_empty(): continue
			var result: Array = groups[pivot][material].arrays()
			geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result)
			var appearance := material.duplicate(true) as StandardMaterial3D
			appearance.normal_enabled = false
			appearance.normal_texture = null
			geometry.surface_set_material(geometry.get_surface_count()-1,appearance)
			triangle_count += result[Mesh.ARRAY_INDEX].size() / 3
			surfaces += 1
		joint.mesh = geometry
		pivot.add_child(joint)
		joint.owner = model
	var scene := PackedScene.new()
	if scene.pack(model) != OK:
		model.free()
		return false
	model.free()
	print(id," ",surfaces," surfaces, ",triangle_count," triangles")
	return ResourceSaver.save(scene,PATH+id+"Combat.scn",ResourceSaver.FLAG_COMPRESS)==OK
