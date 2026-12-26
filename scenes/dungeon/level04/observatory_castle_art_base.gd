extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Common craft language, not a room template. No helper creates physics.
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
var surfaces := SURFACES.new()

func _mat(color: Color, metal := false, emission := 0.0) -> StandardMaterial3D:
	if color.a < 1 or emission > 0: return super._mat(color,metal,emission)
	var kind := "stone"
	var base := Color("858a80")
	var ink := Color(color.r*0.70,color.g*0.72,color.b*0.74)
	if metal:
		kind = "iron" if color.get_luminance() < 0.27 else "edge" if color == GOLD else "brass"
		base = {"iron":Color("495358"),"edge":Color("c5ad77"),"brass":Color("ae905d")}[kind]
		ink = Color("26343c") if kind == "iron" else Color("b19a6c") if kind == "edge" else Color("8e774f")
	return surfaces.material(kind,Color(ink.r/base.r,ink.g/base.g,ink.b/base.b))

func _scope(parent: Node3D, title: String, at := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = title
	parent.add_child(node)
	node.position = at
	return node

func _rib(parent: Node3D, a: Vector3, b: Vector3, rise: float, radius: float, ink: Color, metal := false) -> void:
	# Two circular arcs meet in a pointed crown. Supports are supplied by each
	# room's own equipment, old piers or boundary, never a generic new foot.
	var midpoint := (a+b)*0.5
	for side in 2:
		var start := a if side == 0 else b
		for n in 9:
			var t := n/9.0
			var u := (n+1)/9.0
			var p := _rib_point(start,midpoint,t,rise)
			var q := _rib_point(start,midpoint,u,rise)
			var view := _rod(parent,p,q,radius,ink,true)
			view.material_override = _mat(ink,metal)

func _rib_point(start: Vector3, midpoint: Vector3, t: float, rise: float) -> Vector3:
	var angle := lerpf(PI,TAU/3,t)
	return start.lerp(midpoint,2+2*cos(angle))+Vector3.UP*rise*sin(angle)/sin(TAU/3)

func _sector(parent: Node3D, at: Vector3, inner: float, outer: float, start: float, end: float, ink: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 24:
		var a := lerpf(start,end,n/24.0)
		var b := lerpf(start,end,(n+1)/24.0)
		var points: Array[Vector3] = []
		for spec in [Vector2(a,inner),Vector2(a,outer),Vector2(b,outer),Vector2(b,inner)]:
			points.append(Vector3(sin(spec.x)*spec.y,0,-cos(spec.x)*spec.y))
		for index in [0,2,1,0,3,2]:
			surface.set_uv(Vector2(points[index].x,points[index].z))
			surface.add_vertex(points[index])
	surface.generate_normals()
	_mesh(parent,surface.commit(),at,ink,true)

func _bolt(parent: Node3D, at: Vector3, axis := Vector3.UP, radius := 0.035) -> void:
	var head := CylinderMesh.new()
	head.top_radius = radius
	head.bottom_radius = radius
	head.height = radius*0.48
	head.radial_segments = 6
	_mesh(parent,head,at,GOLD,true).quaternion = Quaternion(Vector3.UP,axis.normalized())

func _lamp(parent: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	_box(parent,at,Vector3(0.22,0.36,0.16),DARK,true)
	_box(parent,at+Vector3(0,0,0.09),Vector3(0.10,0.23,0.012),tint).material_override = _mat(tint,false,0.23)
	var lamp := OmniLight3D.new()
	lamp.position = at+Vector3(0,0,0.18)
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	parent.add_child(lamp)

func _finish(parent: Node3D, overlay: Material = null) -> void:
	# Local batches avoid huge room-wide AABBs, which would fade unrelated parts.
	_batch(parent)
	for view: MeshInstance3D in parent.find_children("*","MeshInstance3D",true,false):
		view.set_meta("castle_campaign_finish",true)
		var bounds := view.transform*view.get_aabb()
		var elevated := bounds.end.y > 0.18 or view.is_in_group("observatory_visual_occluders")
		view.set_meta("ignore_shutter_overlay",elevated)
		if elevated: view.add_to_group("observatory_visual_occluders")
		elif overlay != null: view.material_overlay = overlay
