@tool
extends Node3D
## 石块按可见顶点在 XZ 平面投影。直立凸包避免胶囊沿倾斜石面爬升或被窄缝夹住。
const CAVERN = preload("res://scenes/dungeon/level02/cavern_geometry.gd")

func _ready() -> void:
	var cover := get_parent()
	var maker := CAVERN.new()
	for body in cover.get_children():
		if not body is StaticBody3D: continue
		var old := body.get_node_or_null("StoneCover")
		if old != null:
			body.remove_child(old)
			old.queue_free()
		var placeholder := body.get_node("Mesh") as MeshInstance3D
		placeholder.hide()
		var visual := maker.cover_mesh(String(body.name), placeholder.mesh.get_aabb().size)
		body.add_child(visual)
		var rock := visual.get_node("FracturedBoulder") as MeshInstance3D
		body.get_node("CollisionShape3D").shape = _footprint(rock.mesh.get_faces(), rock.mesh.get_aabb())
		body.add_to_group("mine_rocks")

static func add_outcrops(geometry: Node3D) -> void:
	# 随房间几何重建，单独补足灰盒内侧的岩沿，不改变墙体的门洞宽度。
	var outcrops := Node3D.new()
	outcrops.name = "Outcrops"
	geometry.add_child(outcrops)
	_add_fragments(geometry, outcrops)
	for wall: StaticBody3D in geometry.get_node("Walls").get_children():
		var size: Vector3 = wall.get_node("CollisionShape3D").shape.size
		var normal := Vector3.RIGHT if size.x < size.z else Vector3.BACK
		var rock := StaticBody3D.new()
		rock.name = wall.name
		rock.collision_layer = 1
		rock.collision_mask = 0
		rock.add_to_group("mine_rocks")
		rock.add_to_group("camera_occluders")
		outcrops.add_child(rock)
		rock.position = wall.position - normal * signf(normal.dot(wall.position)) * (normal.dot(size) + 0.23) * 0.5
		var collider := CollisionShape3D.new()
		collider.name = "Rim"
		var box := BoxShape3D.new()
		box.size = size + normal * (0.23 - normal.dot(size))
		collider.shape = box
		rock.add_child(collider)

static func _footprint(points: PackedVector3Array, bounds: AABB) -> ConvexPolygonShape3D:
	var flat := PackedVector2Array()
	for point in points: flat.append(Vector2(point.x, point.z))
	var hull := PackedVector3Array()
	for corner in Geometry2D.convex_hull(flat):
		hull.append(Vector3(corner.x, bounds.position.y, corner.y))
		hull.append(Vector3(corner.x, bounds.end.y, corner.y))
	var shape := ConvexPolygonShape3D.new()
	shape.margin = 0.008
	shape.points = hull
	return shape

static func _add_fragments(geometry: Node3D, outcrops: Node3D) -> void:
	var detail := geometry.get_node("Floor/CavernGroundDetail")
	var rubble := detail.get_node_or_null("SettledStoneFragments") as MeshInstance3D
	if not rubble: return
	# 地表把碎石合成单一绘制批次。按共享顶点分离，兼容静态缓存和现场生成的网格。
	var vertices := rubble.mesh.get_faces()
	var links := {}
	for i in range(0, vertices.size(), 3):
		for j in 3:
			var vertex := vertices[i+j]
			if not links.has(vertex): links[vertex] = []
			links[vertex].append(vertices[i+(j+1)%3])
	for first: Vector3 in links.keys():
		if not links.has(first): continue
		var points := PackedVector3Array()
		var stack: Array[Vector3] = [first]
		var bounds := AABB(first, Vector3.ZERO)
		while not stack.is_empty():
			var point := stack.pop_back() as Vector3
			if not links.has(point): continue
			stack.append_array(links[point])
			links.erase(point)
			points.append(point)
			bounds = bounds.expand(point)
		if maxf(bounds.size.x, bounds.size.z) < 0.5 or bounds.size.y < 0.17: continue
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group("mine_rocks")
		body.name = "GroundStone"
		outcrops.add_child(body, true)
		var center := bounds.get_center()
		body.global_transform = rubble.global_transform.translated_local(center)
		bounds.position -= center
		for i in points.size(): points[i] -= center
		var collider := CollisionShape3D.new()
		collider.name = "Footprint"
		bounds.size.y = maxf(bounds.size.y, 0.46)
		collider.shape = _footprint(points, bounds)
		body.add_child(collider)
