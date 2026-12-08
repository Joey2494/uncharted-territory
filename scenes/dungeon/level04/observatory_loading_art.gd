extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Castle service yard: freight portal, hoist and optical alignment share one axis.
## The original cover, seven rack colliders, crates and encounter lanes are retained.
const IRON := Color("35464c")
const RUST := Color("6d5541")
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
var surfaces := SURFACES.new()
var _timber: StandardMaterial3D

func build(room: Node3D, tower: StaticBody3D) -> void:
	name = "LoadingWorkshopArt"
	room.add_child(self)
	# Keep the target's background floor and its actual Deck child structure.
	tower.get_node("Surface").material_override = surfaces.material("masonry",Color("7a919e"))
	tower.get_node("Surface").set_meta("loading_castle_finish",true)
	_yard_surfaces(room)
	_freight_portal()
	_transport_axis()
	_lifting_crane()
	_cargo_rack(Vector3(8.5,0,3.8))
	_calibration()
	_loose_parts()
	_batch(self)

func _mat(color: Color, metal := false, emission := 0.0) -> StandardMaterial3D:
	if color.a < 1 or emission > 0: return super._mat(color,metal,emission)
	var kind := "stone"
	var base := Color("858a80")
	var ink := Color(color.r*0.70,color.g*0.72,color.b*0.74)
	if metal:
		kind = "iron" if color.get_luminance() < 0.27 or color == IRON or color == RUST else "edge" if color == GOLD else "brass"
		base = {"iron":Color("495358"),"edge":Color("c5ad77"),"brass":Color("ae905d")}[kind]
		ink = Color("514638") if color == RUST else Color("26343c") if kind == "iron" else Color("b19a6c") if kind == "edge" else Color("8e774f")
	return surfaces.material(kind,Color(ink.r/base.r,ink.g/base.g,ink.b/base.b))

func _mesh(parent: Node3D, shape: Mesh, at: Vector3, ink: Color, metal := false, emission := 0.0, occluder := false) -> MeshInstance3D:
	var view := super._mesh(parent,shape,at,ink,metal,emission,occluder)
	view.set_meta("loading_castle_finish",true)
	return view

func _batch(parent: Node3D) -> void:
	super._batch(parent)
	for child in parent.get_children():
		if child is MeshInstance3D: child.set_meta("loading_castle_finish",true)

func _yard_surfaces(room: Node3D) -> void:
	for view in room.get_node("Deck").get_children():
		if view is MeshInstance3D and view.material_override is ShaderMaterial:
			view.material_override.set_shader_parameter("stone_tint",Color("49575e"))
			view.material_override.set_shader_parameter("accent_tint",Color("8e774f"))
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: continue
		var size: Vector3 = collision.shape.size
		if not is_equal_approx(size.x,0.30) or not is_equal_approx(size.y,1.5): continue
		for view in body.get_children():
			if not view is MeshInstance3D: continue
			view.set_meta("loading_castle_finish",true)
			view.material_override = surfaces.material("masonry",Color("7a919e")) if view.name == "Surface" else _mat(BRASS,true)
	_timber = StandardMaterial3D.new()
	_timber.albedo_color = Color("5b4939")
	_timber.roughness = 0.88
	var grain := NoiseTexture2D.new()
	grain.width = 128
	grain.height = 128
	var noise := FastNoiseLite.new()
	noise.seed = 26041
	noise.frequency = 0.10
	grain.noise = noise
	_timber.albedo_texture = grain
	_timber.uv1_triplanar = true
	_timber.uv1_world_triplanar = true
	_timber.uv1_scale = Vector3(3,0.18,3)
	for crate: Node3D in get_tree().get_nodes_in_group("breakable_cover"):
		if room.get_parent().room_at(crate.global_position) != "B": continue
		for view: MeshInstance3D in crate.find_children("*","MeshInstance3D",true,false):
			if not view.mesh is BoxMesh: continue
			var size: Vector3 = view.mesh.size
			view.material_override = _mat(IRON,true) if size.x > 1.7 and size.y < 0.2 else _timber
			view.set_meta("loading_castle_finish",true)

func _freight_curve(t: float, offset := 0.0) -> Vector3:
	var phase := minf(t,1-t)*2
	var angle := lerpf(PI,TAU/3,phase)
	var x := 2.8+(5.6+offset)*cos(angle)
	return Vector3(-x if t < 0.5 else x,2.55+(5.6+offset)*sin(angle)*0.42,0)

func _freight_portal() -> void:
	var portal := Node3D.new()
	portal.name = "GothicFreightPortal"
	portal.position.z = -8.0
	add_child(portal)
	# Feet sit on the existing north boundary, outside the five-metre doorway.
	for side: float in [-1,1]:
		_box(portal,Vector3(side*3.10,1.28,0),Vector3(0.60,2.56,0.28),STONE,false,true)
		_box(portal,Vector3(side*3.10,2.56,0),Vector3(0.78,0.14,0.30),PALE.darkened(0.30),false,true)
		_box(portal,Vector3(side*3.10,1.38,0.16),Vector3(0.12,2.20,0.045),IRON,true,true)
	for n in 14:
		var a := n/14.0+0.0015
		var b := (n+1)/14.0-0.0015
		var points: Array[Vector3] = []
		for z: float in [-0.16,0.16]:
			for spec in [Vector2(a,0),Vector2(a,0.49),Vector2(b,0.49),Vector2(b,0)]:
				var p := _freight_curve(spec.x,spec.y)
				p.z = z
				points.append(p)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for quad in [[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
			for index in [0,1,2,0,2,3]:
				var p := points[quad[index]]
				surface.set_uv(Vector2(p.x,p.y)*0.4)
				surface.add_vertex(p)
		surface.generate_normals()
		_mesh(portal,surface.commit(),Vector3.ZERO,STONE.lightened(0.025*(n%3)),false,0,true)
		var p := _freight_curve(a,0.06)+Vector3(0,0,0.18)
		var q := _freight_curve(b,0.06)+Vector3(0,0,0.18)
		_rod(portal,p,q,0.028,IRON,true)
	var keystone := PrismMesh.new()
	keystone.size = Vector3(0.59,0.54,0.35)
	_mesh(portal,keystone,Vector3(0,4.62,0),STONE,false,0,true)
	for side: float in [-1,1]:
		_box(portal,Vector3(side*3.10,2.10,0.25),Vector3(0.25,0.34,0.20),IRON,true,true)
		_box(portal,Vector3(side*3.10,2.10,0.36),Vector3(0.12,0.20,0.018),Color("d7bb85"),false,true).material_override = _mat(Color("d7bb85"),false,0.22)
		_work_light(portal,Vector3(side*3.10,2.12,0.38),Color("e4c18a"),0.26,3.0)
	_fade_batch(portal,false)

func _transport_axis() -> void:
	var axis := Node3D.new()
	axis.name = "InsetFreightRoute"
	add_child(axis)
	for side: float in [-1,1]:
		_box(axis,Vector3(side*1.35,0.022,0),Vector3(0.065,0.018,14.5),IRON,true)
		_box(axis,Vector3(side*1.39,0.027,0),Vector3(0.012,0.006,14.5),BRASS,true)
	for z: float in [-5.8,-3.0,3.1,5.9]:
		_box(axis,Vector3(0,0.023,z),Vector3(2.76,0.012,0.07),IRON,true)
	_batch(axis)

func _work_light(parent: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.name = "CastleWorkLight"
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	parent.add_child(light)

func _fade_batch(parent: Node3D, merge := true) -> void:
	if merge: _batch(parent)
	for view in parent.get_children():
		if view is MeshInstance3D:
			view.add_to_group("observatory_visual_occluders")
			view.set_meta("ignore_shutter_overlay",true)

func _disc(parent: Node3D, at: Vector3, radius: float, height: float, ink: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 24
	shape.rings = 0
	return _mesh(parent,shape,at,ink,true)

func _lifting_crane() -> void:
	var crane := Node3D.new()
	crane.name = "HeavyLiftingCrane"
	add_child(crane)
	_box(crane,Vector3(4,1.80,1),Vector3(1.98,0.08,2.36),IRON,true)
	for y in [0.3,0.8,1.3]:
		_box(crane,Vector3(4,y,2.14),Vector3(1.50,0.04,0.025),DARK)
	_disc(crane,Vector3(4,1.90,1),0.69,0.15,IRON)
	_ring(crane,Vector3(4,2.01,1),0.57,0.045,GOLD)
	_box(crane,Vector3(4,3.03,1),Vector3(0.47,2.10,0.47),IRON,true)
	for side: float in [-1,1]:
		_box(crane,Vector3(4+side*0.25,3.03,1),Vector3(0.055,2.10,0.57),IRON,true)
		_rod(crane,Vector3(4+side*0.72,1.85,1.70),Vector3(4+side*0.26,3.36,1.25),0.07,IRON)
	for y: float in [2.10,3.40,4.03]:
		_box(crane,Vector3(4,y,1),Vector3(0.66,0.085,0.66),BRASS,true)
	var pivot := Vector3(4,4.13,1)
	var tip := Vector3(7.7,4.13,-2.8)
	var side := pivot.direction_to(tip).cross(Vector3.UP)*0.26
	for sign_value: float in [-1,1]:
		_rod(crane,pivot+side*sign_value,tip+side*sign_value,0.085,BRASS)
		_rod(crane,pivot+side*sign_value+Vector3.UP*0.52,tip+side*sign_value,0.049,IRON)
	for n in 7:
		var p := pivot.lerp(tip,n/6.0)
		_rod(crane,p-side,p+side,0.045,GOLD)
		if n < 6: _rod(crane,p-side,pivot.lerp(tip,(n+1)/6.0)+side,0.026,RUST)
	# Parked chain ends above heads, outside the central fighting lane.
	for offset: float in [-0.09,0.09]:
		_rod(crane,tip+Vector3(offset,0,0),tip+Vector3(offset,-1.47,0),0.018,IRON)
	_box(crane,tip+Vector3(0,-1.48,0),Vector3(0.38,0.30,0.25),BRASS,true)
	var hook := Node3D.new()
	hook.name = "LoadingHook"
	crane.add_child(hook)
	hook.position = tip+Vector3(0,-1.72,0)
	var path := [Vector3(0,0.20,0),Vector3(0,0,0),Vector3(-0.19,-0.13,0),Vector3(-0.15,-0.34,0),Vector3(0.12,-0.38,0),Vector3(0.25,-0.16,0)]
	for i in range(path.size()-1): _rod(hook,path[i],path[i+1],0.045,IRON)
	_fade_batch(hook)
	var pulley_positions := [Vector3(3.59,2.45,1.34),Vector3(3.59,3.12,1.18),Vector3(7.7,4.18,-2.8)]
	for i in pulley_positions.size():
		var pulley := Node3D.new()
		pulley.name = "GearedHoistPulley%d" % i
		crane.add_child(pulley)
		pulley.position = pulley_positions[i]
		pulley.rotation.z = PI/2
		if i < 2: _gear(pulley,Vector3.ZERO,0.32,20,0.04)
		else:
			_ring(pulley,Vector3.ZERO,0.31,0.048,IRON)
			for spoke in 4:
				var angle := TAU*spoke/4
				_rod(pulley,Vector3.ZERO,Vector3(cos(angle)*0.28,0,sin(angle)*0.28),0.026,BRASS)
		_ring(pulley,Vector3(0,0.025,0),0.21,0.035,IRON)
		_disc(pulley,Vector3.ZERO,0.09,0.14,GOLD)
		_fade_batch(pulley)
	_hoist_drive(crane)
	# Separate jib members fade locally; a single merged AABB would erase the
	# whole diagonal crane whenever an actor passes anywhere below its span.
	_fade_batch(crane,false)

func _hoist_drive(crane: Node3D) -> void:
	var yoke := Node3D.new()
	yoke.name = "StoneHoistYoke"
	crane.add_child(yoke)
	for side: float in [-1,1]:
		# Clustered stone piers remain within the original tower footprint.
		var x := 4+side*0.79
		_box(yoke,Vector3(x,2.36,1.72),Vector3(0.24,1.04,0.30),STONE)
		_box(yoke,Vector3(x,2.91,1.72),Vector3(0.27,0.10,0.34),PALE.darkened(0.30))
		var rib := _rod(yoke,Vector3(x,2.98,1.72),Vector3(4,3.66,1.72),0.095,STONE)
		rib.material_override = _mat(STONE)
	_fade_batch(yoke)
	var drive := Node3D.new()
	drive.name = "HoistDriveAndCableRun"
	crane.add_child(drive)
	_box(drive,Vector3(3.49,2.31,1.47),Vector3(0.28,0.48,0.68),IRON,true)
	_rod(drive,Vector3(3.45,2.45,1.34),Vector3(3.79,2.45,1.34),0.12,BRASS)
	for z: float in [1.15,1.47]:
		_box(drive,Vector3(3.53,2.12,z),Vector3(0.43,0.12,0.14),IRON,true)
	# Continuous cable route makes the two drive gears and tip sheave legible.
	var cables := Node3D.new()
	cables.name = "HoistCableRun"
	drive.add_child(cables)
	for side: float in [-1,1]:
		var offset := Vector3(side*0.035,0,0)
		_rod(cables,Vector3(3.59,3.12,1.18)+offset,Vector3(4,4.45,1)+offset,0.015,IRON)
		_rod(cables,Vector3(4,4.45,1)+offset,Vector3(7.7,4.18,-2.8)+offset,0.015,IRON)
	_fade_batch(cables,false)
	_fade_batch(drive)
	_work_light(crane,Vector3(3.30,2.6,2.0),Color("dfbe87"),0.24,3.1)

func _cargo_rack(at: Vector3) -> void:
	var rack := Node3D.new()
	rack.name = "InstrumentTransportRack"
	rack.position = at
	add_child(rack)
	for x: float in [-0.70,0.70]:
		for z: float in [-1.22,1.22]:
			_solid_box(rack,Vector3(x,0.99,z),Vector3(0.10,1.98,0.10),BRASS,true)
	for y: float in [0.16,1.05,1.95]:
		var shelf := _solid_box(rack,Vector3(0,y,0),Vector3(1.52,0.08,2.64),IRON,true)
		if y > 0.5:
			shelf.mesh = _shelf_grating()
			shelf.set_meta("loading_grated_shelf",true)
	# One secured optical barrel and one timber transit case replace repeated props.
	for z: float in [-0.64,0.64]:
		_ring(rack,Vector3(0,0.49,z),0.29,0.045,BRASS).rotation.x = PI/2
	_rod(rack,Vector3(0,0.49,-0.66),Vector3(0,0.49,0.66),0.205,IRON)
	_disc(rack,Vector3(0,0.49,0.68),0.18,0.012,Color(0.40,0.64,0.72,0.45)).rotation.x = PI/2
	var case_view := _solid_box(rack,Vector3(0,1.28,0),Vector3(0.86,0.36,1.65),STONE)
	case_view.material_override = _timber
	for z: float in [-0.57,0.57]:
		_box(rack,Vector3(0,1.475,z),Vector3(0.89,0.035,0.08),IRON,true)
	# Pointed bracing belongs to the rack frame; it never covers the room.
	for z: float in [-1.22,1.22]:
		_rod(rack,Vector3(-0.7,1.99,z),Vector3(0,2.60,z),0.047,IRON)
		_rod(rack,Vector3(0,2.60,z),Vector3(0.7,1.99,z),0.047,IRON)
	_rod(rack,Vector3(0.75,0.2,-1.2),Vector3(0.75,1.90,1.2),0.029,RUST)
	_fade_batch(rack)

func _shelf_grating() -> ArrayMesh:
	# Same visible outer bounds and original solid shelf collision; grating
	# reveals the secured cargo without introducing walkable/invisible gaps.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bars: Array = []
	for side: float in [-1,1]:
		bars.append([Vector3(side*0.72,0,0),Vector3(0.08,0.08,2.64)])
		bars.append([Vector3(0,0,side*1.28),Vector3(1.36,0.08,0.08)])
	for z: float in [-0.96,-0.64,-0.32,0,0.32,0.64,0.96]:
		bars.append([Vector3(0,0,z),Vector3(1.36,0.06,0.045)])
	for spec: Array in bars:
		var box := BoxMesh.new()
		box.size = spec[1]
		surface.append_from(box,0,Transform3D(Basis.IDENTITY,spec[0]))
	return surface.commit()

func _calibration() -> void:
	var projection := Node3D.new()
	projection.name = "BlueWhiteCalibration"
	add_child(projection)
	for x: float in [-7.3,-2.7]:
		_box(projection,Vector3(x,0.023,-3.0),Vector3(0.026,0.012,2.2),BLUE)
	for z: float in [-4.1,-1.9]:
		_box(projection,Vector3(-5,0.023,z),Vector3(4.6,0.012,0.026),BLUE)
	for n in 17:
		_box(projection,Vector3(-7+n*0.25,0.025,-4.04),Vector3(0.016,0.009,0.10 if n%4 else 0.23),BLUE)
	for p in [Vector3(-7.3,0.025,-3),Vector3(-2.7,0.025,-3)]:
		_box(projection,p,Vector3(0.29,0.012,0.028),BLUE)
		_box(projection,p,Vector3(0.028,0.012,0.29),BLUE)
	for x: float in [-7.4,-2.4]:
		_box(projection,Vector3(x,0.15,-4.40),Vector3(0.22,0.30,0.28),BRASS,true)
		var lens := _box(projection,Vector3(x,0.31,-4.40),Vector3(0.10,0.02,0.13),BLUE)
		lens.material_override = _mat(BLUE,false,0.25)
		var source := Vector3(x,0.44,-4.40)
		var target := Vector3(-5,0.03,-3.0)
		var holder := _rod(projection,source-Vector3.RIGHT*0.12,source+Vector3.RIGHT*0.12,0.075,IRON)
		holder.quaternion = Quaternion(Vector3.UP,(target-source).normalized())
		var collar := _ring(projection,source+(target-source).normalized()*0.12,0.09,0.012,BRASS)
		collar.quaternion = holder.quaternion
	_batch(projection)

func _loose_parts() -> void:
	var parts := Node3D.new()
	parts.name = "AbandonedMetalComponents"
	add_child(parts)
	for n in 2:
		_box(parts,Vector3(8.0+n*0.26,0.055,6.35),Vector3(0.12,0.10,1.02),RUST,true)
	_ring(parts,Vector3(8.75,0.08,6.35),0.30,0.045,IRON)
	_batch(parts)
