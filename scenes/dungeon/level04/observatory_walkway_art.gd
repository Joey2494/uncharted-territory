extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Visual suspension, glass deck and abyss. Original collision geometry is retained.
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
const DECK = preload("res://scenes/dungeon/level04/prismatic_walkway.gdshader")
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
var surfaces := SURFACES.new()
var dressed_rails: Array[StaticBody3D] = []
var glass_surfaces: Array[MeshInstance3D] = []
var optical_devices: Array[Node3D] = []

func build(layout: Node3D) -> void:
	name = "WalkwayArt"
	var room: Node3D = layout.get_node("F")
	room.add_child(self)
	var surface := _deck_surface(room)
	_glass(surface,false)
	_dress_rails(room)
	for link: String in PLAN.LINKS:
		if not link.contains("F"): continue
		var bridge: Node3D = layout.get_node(link)
		_dress_rails(bridge)
		_glass(_deck_surface(bridge),true)
	_floor_frames()
	_stonework(room)
	_suspension()
	_abyss()
	_prisms()
	_optical_devices(room)
	_batch(self)

func _mat(color: Color, metal := false, emission := 0.0) -> StandardMaterial3D:
	if color.a < 1 or emission > 0: return super._mat(color,metal,emission)
	var kind := "stone"
	var base := Color("858a80")
	if metal:
		kind = "iron" if color.get_luminance() < 0.27 else "edge" if color == GOLD else "brass"
		base = {"iron":Color("495358"),"edge":Color("c5ad77"),"brass":Color("ae905d")}[kind]
	# Preserve the depth palette while adding mineral relief and metal wear.
	return surfaces.material(kind,Color(color.r/base.r,color.g/base.g,color.b/base.b))

func _glass(view: MeshInstance3D, bridge: bool) -> void:
	var material := ShaderMaterial.new()
	material.shader = DECK
	var previous := view.material_override as ShaderMaterial
	if previous != null:
		for uniform: Dictionary in previous.shader.get_shader_uniform_list():
			var value: Variant = previous.get_shader_parameter(uniform.name)
			if value != null: material.set_shader_parameter(uniform.name,value)
	material.set_shader_parameter("background_finish",true)
	material.set_shader_parameter("bridge_mode",bridge)
	material.set_shader_parameter("walkway_finish",not bridge)
	view.material_override = material
	glass_surfaces.append(view)

func _deck_surface(parent: Node3D) -> MeshInstance3D:
	# Bent corridor Decks have several collision children before the one mesh.
	for child in parent.get_node("Deck").get_children():
		if child is MeshInstance3D: return child
	push_error("Missing observatory Deck render surface: "+str(parent.get_path()))
	return null

func _dress_rails(parent: Node3D) -> void:
	for body in parent.get_children():
		if not body is StaticBody3D or body.get_child_count() < 2: continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: continue
		var size: Vector3 = collision.shape.size
		if not is_equal_approx(size.x,0.30) or not is_equal_approx(size.y,1.5): continue
		dressed_rails.append(body)
		for child in body.get_children():
			if child is MeshInstance3D: child.hide()
		var trim := Node3D.new()
		trim.name = "CarvedBrassRail"
		body.add_child(trim)
		var length := size.z-0.06
		if parent.name == "F":
			_structural_rail(trim,length)
			continue
		for height: float in [-0.12,0.70]:
			_box(trim,Vector3(0,height,0),Vector3(0.15,0.075,length),BRASS,true)
		_box(trim,Vector3(0,0.76,0),Vector3(0.19,0.045,length),GOLD,true)
		var bays := maxi(1,ceili(length/1.3))
		for n in range(bays+1):
			var z := -length/2+length*n/bays
			_box(trim,Vector3(0,0.28,z),Vector3(0.11,0.86,0.11),BRASS,true)
			_box(trim,Vector3(0,0.76,z),Vector3(0.23,0.10,0.23),GOLD,true)
		for n in bays:
			var z := -length/2+length*(n+0.5)/bays
			var span := length/bays*0.42
			var points := [Vector3(0,0.58,z),Vector3(0,0.27,z+span),Vector3(0,-0.03,z),Vector3(0,0.27,z-span)]
			for i in 4: _rod(trim,points[i],points[(i+1)%4],0.018,GOLD)
			var curl := _ring(trim,Vector3(0,0.27,z),0.12,0.014,BRASS)
			curl.rotation.z = PI/2
		_batch(trim)

func _structural_rail(trim: Node3D, length: float) -> void:
	# Stone sill, iron uprights and a worn brass handrail replace ornamental
	# diamonds in the room. All meshes stay inside the original rail envelope.
	var sill := _box(trim,Vector3(0,-0.12,0),Vector3(0.28,0.38,length),STONE)
	sill.material_override = surfaces.material("masonry",Color("b6c2c8"))
	_box(trim,Vector3(0,0.70,0),Vector3(0.16,0.075,length),GOLD,true)
	_box(trim,Vector3(0,0.35,0),Vector3(0.09,0.055,length),DARK,true)
	var bays := maxi(1,ceili(length/2.8))
	for n in range(bays+1):
		var z := -length/2+length*n/bays
		_box(trim,Vector3(0,0.34,z),Vector3(0.12,0.78,0.12),DARK,true)
		_box(trim,Vector3(0,0.73,z),Vector3(0.20,0.08,0.20),BRASS,true)
	_batch(trim)

func _stonework(room: Node3D) -> void:
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: continue
		var size: Vector3 = collision.shape.size
		if not is_equal_approx(size.y,1.72) and not size.is_equal_approx(Vector3(1.35,1.64,1.3)): continue
		body.get_node("Surface").material_override = surfaces.material("masonry",Color("bbc7ca"))

func _floor_frames() -> void:
	for side: float in [-1,1]:
		for x: float in [2.94,4.66]:
			_box(self,Vector3(side*x,0.018,0),Vector3(0.045,0.025,10.3),BRASS,true)
		for n in 6:
			var z := -5.0+n*1.7
			_box(self,Vector3(side*3.8,0.021,z),Vector3(1.76,0.035,0.10),BRASS,true)
	# Localised repairs rather than identical chips along every edge.
	for at: Vector3 in [Vector3(-9.6,0.015,-4.8),Vector3(8.9,0.015,3.2),Vector3(-8.4,0.015,4.8)]:
		var chip := _chip(at,0.66,STONE.darkened(0.12))
		chip.rotation.y = at.x*0.31
	# Worn bronze seams on the original two central partitions.
	for z: float in [-4.45,4.45]:
		_box(self,Vector3(0.8,1.72,z),Vector3(0.55,0.07,3.75),BRASS,true,true)
		for side: float in [-1,1]:
			_box(self,Vector3(0.8+side*0.265,0.85,z),Vector3(0.025,1.62,0.10),BRASS,true,true)

func _suspension() -> void:
	for x: float in [-8,-3.8,3.8,8]:
		_box(self,Vector3(x,-0.74,0),Vector3(0.22,0.4,13.3),DARK,true)
	for z: float in [-5.8,-1.0,4.0]:
		_box(self,Vector3(0,-0.9,z),Vector3(22,0.38,0.32),DARK,true)
		for side: float in [-1,1]:
			var end := Vector3(side*10.7,-0.8,z)
			var anchor := Vector3(side*7.8,-4.0,z)
			_rod(self,end,anchor,0.12,BRASS)
			_rod(self,anchor,Vector3(side*3.8,-0.85,z),0.10,BRASS)
			var gear := _ring(self,anchor,0.42,0.09,BRASS)
			gear.rotation.x = PI/2
	# Lower cradles are visible through both glass lanes.
	for side: float in [-1,1]:
		for n in 5:
			var at := Vector3(side*3.8,-2.1,-4.1+n*1.7)
			var prism := PrismMesh.new()
			prism.size = Vector3(0.75,0.9,0.48)
			_mesh(self,prism,at,Color(0.25,0.52,0.65,0.6),true,0.10).rotation.z = side*0.4
			_ring(self,at-Vector3(0,0.48,0),0.49,0.035,BRASS)

func _abyss() -> void:
	# Layered masonry piers follow the bridge's load paths below the deck.
	# No giant decorative halos extend through neighbouring rooms.
	var substructure := Node3D.new()
	substructure.name = "MasonrySubstructure"
	add_child(substructure)
	for spec: Vector3 in [Vector3(-9.6,-3.7,-4.4),Vector3(9.6,-3.7,3.7),Vector3(-7.5,-7.2,3.6),Vector3(7.5,-7.2,-4.4)]:
		var ink := Color("344750").darkened(absf(spec.y)*0.025)
		_box(substructure,spec,Vector3(1.3,5.4,1.5),ink)
		for dy: float in [-1.8,0.0,1.8]:
			_box(substructure,spec+Vector3(0,dy,0),Vector3(1.44,0.13,1.64),ink.lightened(0.04))
		_rod(substructure,spec+Vector3(0,2.5,0),Vector3(signf(spec.x)*3.8,-0.95,spec.z),0.11,DARK)
	_batch(substructure)
	var depth := CylinderMesh.new()
	depth.top_radius = 34
	depth.bottom_radius = 34
	depth.height = 0.05
	depth.radial_segments = 64
	depth.rings = 0
	_mesh(self,depth,Vector3(0,-17,0),Color("101d29")).set_meta("observatory_background_surface","abyss")

func _optical_devices(room: Node3D) -> void:
	for body in room.get_children():
		if not body is StaticBody3D: continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D or not collision.shape.size.is_equal_approx(Vector3(1.35,1.64,1.3)): continue
		var device := Node3D.new()
		device.name = "CollimatorAssembly" if body.position.x < 0 else "PrismCalibrationCradle"
		body.add_child(device)
		device.position.y = 0.82
		optical_devices.append(device)
		_box(device,Vector3(0,0.035,0),Vector3(1.05,0.07,0.96),DARK,true)
		for x: float in [-0.40,0.40]:
			for z: float in [-0.35,0.35]: _bolt(device,Vector3(x,0.08,z))
		if body.position.x < 0: _collimator(device)
		else: _prism_cradle(device)
		_batch(device)
		for view: MeshInstance3D in device.get_children():
			view.add_to_group("observatory_visual_occluders")
			view.set_meta("ignore_shutter_overlay",true)

func _bolt(parent: Node3D, at: Vector3) -> void:
	var head := CylinderMesh.new()
	head.top_radius = 0.032
	head.bottom_radius = 0.032
	head.height = 0.018
	head.radial_segments = 6
	_mesh(parent,head,at,GOLD,true)

func _collimator(parent: Node3D) -> void:
	for x: float in [-0.28,0.25]:
		_box(parent,Vector3(x,0.21,0),Vector3(0.14,0.28,0.42),BRASS,true)
	_rod(parent,Vector3(-0.44,0.47,0),Vector3(0.35,0.47,0),0.20,DARK)
	for x: float in [-0.43,-0.18,0.34]:
		var collar := _ring(parent,Vector3(x,0.47,0),0.215,0.025,GOLD)
		collar.rotation.z = PI/2
	var lens := CylinderMesh.new()
	lens.top_radius = 0.177
	lens.bottom_radius = 0.177
	lens.height = 0.012
	lens.radial_segments = 32
	_mesh(parent,lens,Vector3(0.367,0.47,0),Color(0.45,0.74,0.80,0.48)).rotation.z = PI/2
	_rod(parent,Vector3(-0.35,0.14,0.34),Vector3(0.30,0.14,0.34),0.022,GOLD)
	_box(parent,Vector3(-0.10,0.15,0.34),Vector3(0.12,0.10,0.12),BRASS,true)
	# Worn focusing contact, kept within the old pedestal footprint.
	_box(parent,Vector3(0.05,0.674,0),Vector3(0.33,0.012,0.035),GOLD,true)

func _prism_cradle(parent: Node3D) -> void:
	_ring(parent,Vector3(0,0.12,0),0.38,0.026,BRASS)
	var glass := PrismMesh.new()
	glass.size = Vector3(0.45,0.53,0.42)
	_mesh(parent,glass,Vector3(0,0.42,0),Color(0.48,0.76,0.81,0.58)).rotation.y = 0.32
	for i in 3:
		var angle := TAU*i/3+0.4
		var at := Vector3(cos(angle)*0.28,0.22,sin(angle)*0.28)
		_box(parent,at,Vector3(0.08,0.29,0.11),DARK,true).rotation.y = -angle
		_bolt(parent,Vector3(at.x,0.37,at.z))
	_rod(parent,Vector3(-0.38,0.13,-0.32),Vector3(0.38,0.13,-0.32),0.018,GOLD)

func _prisms() -> void:
	for side: float in [-1,1]:
		var source := Vector3(side*11.65,0.6,-3.5)
		var target := Vector3(side*13.4,-6.5,4.2)
		_rod(self,Vector3(side*10.7,-0.8,-3.5),source,0.055,BRASS)
		var prism := PrismMesh.new()
		prism.size = Vector3(0.55,0.95,0.46)
		_mesh(self,prism,source,BLUE,true,0.25,true).rotation.z = side*0.35
		var beam := CylinderMesh.new()
		beam.top_radius = 0.045
		beam.bottom_radius = 0.32
		beam.height = source.distance_to(target)
		beam.radial_segments = 6
		beam.rings = 0
		var light := _mesh(self,beam,(source+target)*0.5,Color(0.50,0.78,0.96,0.13),false,0.30)
		light.quaternion = Quaternion(Vector3.UP,(source-target).normalized())
		_rod(self,source,target,0.013,Color(0.72,0.90,1.0,0.22))
