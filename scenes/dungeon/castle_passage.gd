@tool
extends "res://scenes/dungeon/dungeon_region.gd"
## First-level passage skin. The unchanged base class remains the sole physics builder.
const FINISH := preload("res://scenes/dungeon/castle_stone_finish.gd")
const FLOORS := {
	"plain":preload("res://assets/dungeon/almsyone/SM_Floor_Stone.glb"),
	"cracked":preload("res://assets/dungeon/almsyone/SM_Floor_Stone_Cracked.glb"),
	"mossy":preload("res://assets/dungeon/almsyone/SM_Floor_Stone_Mossy.glb"),
}
var _stone: RefCounted

func _rebuild_geometry() -> void:
	super._rebuild_geometry()
	_stone = FINISH.new()
	var geometry: Node3D = get_node("Geometry")
	_floor(geometry.get_node("Floor"))
	for body in geometry.get_node("Walls").get_children(): _wall(body)

func _floor(body: StaticBody3D) -> void:
	body.get_node("MeshInstance3D").hide()
	var columns := maxi(1,roundi(dimensions.x/2))
	var rows := maxi(1,roundi(dimensions.y/2))
	var cell := dimensions/Vector2(columns,rows)
	var tiles := {"plain":[],"cracked":[],"mossy":[]}
	for z in rows:
		for x in columns:
			var edge := x == 0 or z == 0 or x == columns-1 or z == rows-1
			var variant := "plain"
			if edge and (x*3+z*5)%7 == 2: variant = "cracked"
			if edge and optional_branch and (x+z*3)%11 == 3: variant = "mossy"
			tiles[variant].append(Vector2i(x,z))
	for variant in tiles:
		var scene: PackedScene = FLOORS[variant]
		var parts: Array[Dictionary] = _stone.visuals.parts(scene)
		# Match the courtyard's subdued moss palette, without editing the shared helper/assets.
		var tinted := {}
		for part in parts:
			var material: BaseMaterial3D = part.mesh.surface_get_material(0)
			if material.resource_name == "M_Moss" and not tinted.has(material.get_instance_id()):
				tinted[material.get_instance_id()] = true
				var color := material.albedo_color
				material.albedo_color = Color(color.r*0.4,color.g*0.4,color.b*0.4,color.a)
		for surface in parts.size():
			var part: Dictionary = parts[surface]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = part.mesh
			multi.instance_count = tiles[variant].size()
			for i in tiles[variant].size():
				var tile: Vector2i = tiles[variant][i]
				var yaw := PI if (tile.x+tile.y)%2 == 0 else 0.0
				var bounds: AABB = _stone.bounds(scene,yaw)
				var factor := Vector3(cell.x/bounds.size.x,1,cell.y/bounds.size.z)
				# Visible tiles fit the original region, never the overlapping physics slab.
				# Top sits below room tiles/markers to avoid coplanar boundary flicker.
				var position := Vector3((tile.x+0.5)*cell.x-dimensions.x/2,0.246,(tile.y+0.5)*cell.y-dimensions.y/2)
				position -= Vector3(bounds.get_center().x*factor.x,bounds.end.y,bounds.get_center().z*factor.z)
				var pose := Transform3D(Basis.from_scale(factor)*Basis(Vector3.UP,yaw),position)
				multi.set_instance_transform(i,pose*part.transform)
			var mesh := MultiMeshInstance3D.new()
			mesh.name = "CastleFloor_"+variant+str(surface)
			mesh.multimesh = multi
			mesh.set_meta("source_model",scene.resource_path)
			body.add_child(mesh)

func _wall(body: StaticBody3D, spans: Variant = null) -> void:
	body.get_node("MeshInstance3D").hide()
	var size: Vector3 = body.get_node("CollisionShape3D").shape.size
	var along_x := size.x > size.z
	var full_length := size.x if along_x else size.z
	if spans == null: spans = [Vector2(-full_length/2,full_length/2)]
	for segment in spans.size():
		var span: Vector2 = spans[segment]
		var length := span.y-span.x
		if length < 0.02: continue
		var mid := (span.x+span.y)/2
		var jamb := minf(0.16,length/2-0.004)
		var core := length-2*jamb-0.008
		var count := maxi(1,roundi(core/2))
		# Skin, footing, coping and jambs occupy disjoint bands, with mortar joints.
		# Do not put the skin's top/end faces under the equally deep trim faces.
		if core > 0.008:
			for i in count:
				var width := core/count-0.004
				var piece := Vector3(width,size.y-0.368,size.z-0.02) if along_x else Vector3(size.x-0.02,size.y-0.368,width)
				var offset := mid-core/2+(i+0.5)*core/count
				var center := Vector3(offset,0.06,0) if along_x else Vector3(0,0.06,offset)
				_stone.fit(body,_stone.WALL,"CastleWall%d_%d" % [segment,i],center,piece,0 if along_x else PI/2)
		# Recess the outer trim faces from native room/exit pillars. Their top/bottom
		# planes otherwise coincide at world Y=3/0 even after the wall-skin overlap is removed.
		var extent := Vector3(length,0.232,size.z-0.02) if along_x else Vector3(size.x-0.02,0.232,length)
		var origin := Vector3(mid,0,0) if along_x else Vector3(0,0,mid)
		_stone.courses(body,origin+Vector3(0,-size.y/2+0.124,0),extent,"FootCourse%d_" % segment)
		extent.y = 0.112
		_stone.courses(body,origin+Vector3(0,size.y/2-0.064,0),extent,"WallCoping%d_" % segment)
		for side in [-1,1]:
			var offset: float = mid+side*(length/2-jamb/2)
			var center := Vector3(offset,0.06,0) if along_x else Vector3(0,0.06,offset)
			var trim := Vector3(jamb,size.y-0.368,size.z-0.02) if along_x else Vector3(size.x-0.02,size.y-0.368,jamb)
			_stone.box(body,"JambEdge%d_%d" % [segment,side],center,trim,Color("353630"))

## Original physics slabs overlap at joins. Assign their visible overlap to one wall only.
## Existing room art wins; within passage art, stable scene/wall order owns each corner.
func resolve_wall_junctions(regions: Array[Node]) -> void:
	var walls := get_node("Geometry/Walls").get_children()
	for index in walls.size():
		var body: StaticBody3D = walls[index]
		var size: Vector3 = body.get_node("CollisionShape3D").shape.size
		var axis := 0 if size.x > size.z else 2
		var cross_axis := 2 if axis == 0 else 0
		var spans: Array[Vector2] = [Vector2(-size[axis]/2,size[axis]/2)]
		var envelope := AABB(-size/2,size)
		for region in regions:
			if region != self and region.has_method("resolve_wall_junctions") and regions.find(region) > regions.find(self): continue
			var other_walls := region.get_node("Geometry/Walls").get_children()
			for other in other_walls:
				if region == self and other_walls.find(other) >= index: continue
				var other_size: Vector3 = other.get_node("CollisionShape3D").shape.size
				var transformed: AABB = (body.global_transform.affine_inverse()*other.global_transform)*AABB(-other_size/2,other_size)
				var overlap := envelope.intersection(transformed)
				if overlap.size[axis] < 0.001 or overlap.size[cross_axis] < size[cross_axis]-0.002 or overlap.size.y < size.y-0.002: continue
				var low := overlap.position[axis]-0.004
				var high := overlap.end[axis]+0.004
				var remainder: Array[Vector2] = []
				for span in spans:
					if high <= span.x or low >= span.y: remainder.append(span)
					else:
						if low > span.x: remainder.append(Vector2(span.x,low))
						if high < span.y: remainder.append(Vector2(high,span.y))
				spans = remainder
		for child in body.get_children():
			if child is CollisionShape3D or child.name == "MeshInstance3D": continue
			body.remove_child(child)
			child.queue_free()
		_wall(body,spans)
