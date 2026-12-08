extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Castle metrology hall: a walkable dividing circle below a stone-framed meridian.
## Existing pillar/console shells, four rotors, branch signs and beacons are retained.
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
const FONT := preload("res://scenes/ui/dungeon_font.tres")
var surfaces := SURFACES.new()
var rotors: Array[Dictionary] = []
var _layout: Node3D
const DIAL_CENTER := Vector3(0,0,-0.75)

func build(layout: Node3D) -> void:
	name = "IndexHallArt"
	_layout = layout
	var room: Node3D = layout.get_node("C")
	room.add_child(self)
	# Keep the target's floor, wing signs, beacons and all doorway geometry.
	_hall_surfaces(room)
	_scale_floor()
	_mechanism()
	_pillars()
	_console(Vector3(-6.25,0,-0.65),0.13,true)
	_console(Vector3(4.6,0,-0.75),-0.35,false)
	_meridian_arch()
	_survey_gallery()
	_measurement_links()
	_batch(self)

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

func _mesh(parent: Node3D, shape: Mesh, at: Vector3, ink: Color, metal := false, emission := 0.0, occluder := false) -> MeshInstance3D:
	var view := super._mesh(parent,shape,at,ink,metal,emission,occluder)
	view.set_meta("index_castle_finish",true)
	return view

func _batch(parent: Node3D) -> void:
	super._batch(parent)
	for child in parent.get_children():
		if child is MeshInstance3D: child.set_meta("index_castle_finish",true)

func _hall_surfaces(room: Node3D) -> void:
	for view in room.get_node("Deck").get_children():
		if view is MeshInstance3D and view.material_override is ShaderMaterial:
			view.material_override.set_shader_parameter("stone_tint",Color("4b5962"))
			view.material_override.set_shader_parameter("accent_tint",Color("8e774f"))
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var shape := body.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D: continue
		if not is_equal_approx(shape.shape.size.x,0.30) or not is_equal_approx(shape.shape.size.y,1.5): continue
		for view in body.get_children():
			if view is MeshInstance3D:
				view.set_meta("index_castle_finish",true)
				view.material_override = surfaces.material("masonry",Color("7a919e")) if view.name == "Surface" else _mat(BRASS,true)

func _annular_sector(parent: Node3D, center: Vector3, inner: float, outer: float, start: float, finish: float, ink: Color, metal := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 6:
		var a := lerpf(start,finish,n/6.0)
		var b := lerpf(start,finish,(n+1)/6.0)
		var corners: Array[Vector3] = []
		for spec in [Vector2(a,inner),Vector2(a,outer),Vector2(b,outer),Vector2(b,inner)]:
			corners.append(Vector3(sin(spec.x)*spec.y,0,-cos(spec.x)*spec.y))
		for index in [0,2,1,0,3,2]:
			surface.set_uv(Vector2(corners[index].x,corners[index].z))
			surface.add_vertex(corners[index])
	surface.generate_normals()
	_mesh(parent,surface.commit(),center,ink,metal)

func _scale_floor() -> void:
	var scale := Node3D.new()
	scale.name = "GreatDividingCircle"
	add_child(scale)
	# Flush stone sectors and a worn bronze track establish one seven-metre instrument.
	for n in 24:
		_annular_sector(scale,DIAL_CENTER+Vector3.UP*0.019,3.00,3.57,n*TAU/24+0.006,(n+1)*TAU/24-0.006,DARK.lightened(0.018*(n%3)))
		_annular_sector(scale,DIAL_CENTER+Vector3.UP*0.023,3.12,3.42,n*TAU/24+0.006,(n+1)*TAU/24-0.006,BRASS,true)
	for spec in [Vector2(3.44,0.065),Vector2(3.13,0.026),Vector2(2.96,0.018)]:
		_ring(scale,DIAL_CENTER+Vector3.UP*0.027,spec.x,spec.y,BRASS)
	for i in 120:
		var angle := i*TAU/120
		var length := 0.31 if i%10 == 0 else (0.19 if i%5 == 0 else 0.095)
		var at := DIAL_CENTER+Vector3(sin(angle)*3.30,0.038,-cos(angle)*3.30)
		var tick := _box(scale,at,Vector3(0.026 if i%10 else 0.045,0.012,length),DARK if i%5 else GOLD,true)
		tick.rotation.y = -angle
	for i in 12:
		var angle := i*TAU/12
		var number := Label3D.new()
		number.text = str(i*30)+"°"
		number.font = FONT
		number.font_size = 32
		number.pixel_size = 0.007
		number.modulate = GOLD.darkened(0.14)
		number.outline_size = 0
		number.no_depth_test = false
		number.position = DIAL_CENTER+Vector3(sin(angle)*2.83,0.031,-cos(angle)*2.83)
		number.rotation.x = -PI/2
		scale.add_child(number)
	# Four fixed index needles and subdued luminous reference marks.
	for i in 4:
		var angle := i*TAU/4
		var at := DIAL_CENTER+Vector3(sin(angle)*3.65,0.03,-cos(angle)*3.65)
		_box(scale,at,Vector3(0.14,0.025,0.14),BRASS,true).rotation.y = angle+PI/4
		_box(scale,at+Vector3.UP*0.018,Vector3(0.065,0.01,0.065),Color(0.42,0.72,0.84,0.5)).rotation.y = angle+PI/4
	for side: float in [-1,1]:
		_box(scale,DIAL_CENTER+Vector3(side*0.09,0.024,0),Vector3(0.014,0.008,10.7),BRASS,true)
	for angle: float in [PI/4,3*PI/4,5*PI/4,7*PI/4]:
		_rod(scale,DIAL_CENTER+Vector3(sin(angle)*1.8,0.027,-cos(angle)*1.8),DIAL_CENTER+Vector3(sin(angle)*2.75,0.027,-cos(angle)*2.75),0.009,BRASS)
	_batch(scale)

func _disc(parent: Node3D, radius: float, height: float, at: Vector3, ink: Color, metal := true) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 64
	shape.rings = 0
	_mesh(parent,shape,at,ink,metal)

func _rotor(at: Vector3, radius: float, teeth: int, speed: float) -> Node3D:
	var rotor := Node3D.new()
	rotor.name = "PrecisionRotor"
	add_child(rotor)
	rotor.position = at
	_gear(rotor,Vector3.ZERO,radius,teeth,0.043)
	_ring(rotor,Vector3(0,0.008,0),radius*0.77,0.028,GOLD)
	for i in 6:
		var angle := i*TAU/6
		_rod(rotor,Vector3(0,0.006,0),Vector3(sin(angle)*radius*0.84,0.006,cos(angle)*radius*0.84),0.022,BRASS)
	_disc(rotor,radius*0.19,0.035,Vector3(0,0.025,0),GOLD)
	_batch(rotor)
	rotors.append({"node":rotor,"speed":speed})
	return rotor

func _mechanism() -> void:
	# Less than ten centimetres of visual relief; the original flat floor owns collision.
	_disc(self,1.72,0.018,DIAL_CENTER+Vector3.UP*0.016,DARK)
	var dial := _rotor(DIAL_CENTER+Vector3.UP*0.046,1.60,80,0.08)
	_disc(dial,1.43,0.018,Vector3(0,0.008,0),DARK,true)
	for radius in [0.53,0.91,1.30]: _ring(dial,Vector3(0,0.025,0),radius,0.022,GOLD)
	for i in 8:
		var angle := i*TAU/8
		var at := Vector3(sin(angle)*0.90,0.039,cos(angle)*0.90)
		var aperture := _box(dial,at,Vector3(0.12,0.008,0.52),BRASS,true)
		aperture.rotation.y = -angle
		_box(dial,at+Vector3.UP*0.007,Vector3(0.04,0.006,0.22),Color(0.31,0.61,0.73,0.25)).rotation.y = -angle
	_disc(dial,0.20,0.034,Vector3(0,0.04,0),BRASS)
	_ring(dial,Vector3(0,0.064,0),0.14,0.014,Color(0.55,0.84,1.0,0.8))
	_batch(dial)
	_rotor(Vector3(-2.28,0.048,-0.75),0.59,30,-0.08*80/30)
	_rotor(Vector3(-2.28,0.048,-1.87),0.49,25,0.08*80/25)
	_rotor(Vector3(-1.45,0.048,-2.75),0.68,34,-0.08*80/34)

func _pillars() -> void:
	# Shift edge details clear of the target's CE/CF/CD entrances and wing signs.
	for spec in [Vector3(-5.3,0,4.8),Vector3(7.0,0,1.7),Vector3(-6.9,0,1.9),Vector3(-2.95,0,5.0),Vector3(2.95,0,5.0)]:
		var pier := Node3D.new()
		pier.name = "SurveyDatumPier"
		pier.position = spec
		add_child(pier)
		# Same three original collision shapes and transforms, with no enlarged foot.
		_solid_box(self,spec+Vector3.UP*0.12,Vector3(0.58,0.24,0.58),DARK,false,true)
		_solid_box(self,spec+Vector3.UP*1.00,Vector3(0.39,1.65,0.43),STONE,false,true)
		_solid_box(self,spec+Vector3.UP*1.87,Vector3(0.59,0.14,0.6),PALE.darkened(0.25),false,true)
		for x: float in [-0.14,0.14]:
			_rod(pier,Vector3(x,0.27,0.14),Vector3(x,1.78,0.14),0.045,STONE,true).material_override = _mat(STONE)
		for y: float in [0.35,1.66]:
			_box(pier,Vector3(0,y,0),Vector3(0.43,0.055,0.46),DARK,true,true)
		_box(pier,Vector3(0,1.02,0.224),Vector3(0.16,1.20,0.016),DARK,true,true)
		for n in 13:
			_box(pier,Vector3(0,0.48+n*0.088,0.238),Vector3(0.11 if n%3 == 0 else 0.055,0.009,0.012),GOLD,true,true)
		_box(pier,Vector3(0,2.08,0),Vector3(0.26,0.28,0.28),STONE,false,true)
		if not is_equal_approx(absf(spec.x),2.95):
			var finial := CylinderMesh.new()
			finial.top_radius = 0
			finial.bottom_radius = 0.19
			finial.height = 0.36
			finial.radial_segments = 4
			_mesh(pier,finial,Vector3(0,2.40,0),DARK,false,0,true)
		_ring(pier,Vector3(0,1.97,0),0.105,0.018,GOLD,true)

func _console(at: Vector3, yaw: float, telescope: bool) -> void:
	var console := Node3D.new()
	console.name = "MechanicalConsole"
	add_child(console)
	console.position = at
	console.rotation.y = yaw
	console.set_meta("survey_station","telescope" if telescope else "micrometer")
	_box(console,Vector3(0,0.29,0),Vector3(1.38,0.58,0.70),STONE,false,true)
	var panel := Node3D.new()
	console.add_child(panel)
	panel.position.y = 0.67
	panel.rotation.x = 0.27
	_box(panel,Vector3.ZERO,Vector3(1.55,0.10,0.85),BRASS,true,true)
	# One ground-supported shell closes the recess beneath the sloping lip.
	# Separate base/top colliders can push the capsule into the floor margin,
	# exhausting move_and_slide on floor contacts even when walking away.
	_grounded_console_shell(console,Vector3(1.55,0.84,0.85))
	_box(panel,Vector3(0,0.058,0),Vector3(1.40,0.022,0.70),DARK,false,true)
	for i in 3:
		var at_gauge := Vector3((i-1)*0.40,0.08,-0.06)
		_ring(panel,at_gauge,0.14,0.021,GOLD,true)
		var hand := _box(panel,at_gauge+Vector3.UP*0.022,Vector3(0.014,0.014,0.20),Color(0.60,0.84,0.96,0.8),false,true)
		hand.rotation.y = -0.75+i*0.50
		_box(panel,Vector3((i-1)*0.40,0.09,0.24),Vector3(0.07,0.08,0.08),BRASS,true,true)
	for side: float in [-1,1]:
		_rod(console,Vector3(side*0.61,0.57,0.35),Vector3(side*0.61,0.78,0.55),0.025,BRASS,true)
		var wheel := _ring(console,Vector3(side*0.61,0.80,0.55),0.10,0.023,GOLD,true)
		wheel.rotation.x = PI/2
	_optical_head(console,telescope)

func _optical_head(console: Node3D, telescope: bool) -> void:
	var head := Node3D.new()
	head.name = "TransitTelescope" if telescope else "VernierReadingHead"
	console.add_child(head)
	for side: float in [-1,1]:
		_box(head,Vector3(side*0.40,0.96,-0.12),Vector3(0.12,0.51,0.22),DARK,true,true)
		_rod(head,Vector3(side*0.40,1.20,-0.25),Vector3(side*0.40,1.20,0.02),0.078,BRASS,true)
	if telescope:
		_rod(head,Vector3(-0.61,1.20,-0.12),Vector3(0.61,1.20,-0.12),0.105,BRASS,true)
		_rod(head,Vector3(-0.40,1.20,-0.12),Vector3(0.40,1.20,-0.12),0.119,DARK,true)
		for x: float in [-0.60,-0.35,0.35,0.60]:
			_ring(head,Vector3(x,1.20,-0.12),0.115,0.021,GOLD,true).rotation.z = PI/2
		var lens := CylinderMesh.new()
		lens.top_radius = 0.087
		lens.bottom_radius = 0.087
		lens.height = 0.012
		lens.radial_segments = 24
		_mesh(head,lens,Vector3(0.625,1.20,-0.12),Color(0.35,0.64,0.72,0.65),true,0,true).rotation.z = PI/2
	else:
		_rod(head,Vector3(-0.51,1.20,-0.12),Vector3(0.51,1.20,-0.12),0.045,GOLD,true)
		var reader := Node3D.new()
		reader.position = Vector3(0,1.20,-0.12)
		reader.rotation.x = 0.5
		head.add_child(reader)
		_ring(reader,Vector3.ZERO,0.28,0.05,BRASS,true)
		for n in 24:
			var angle := n*TAU/24
			_box(reader,Vector3(sin(angle)*0.28,0.055,cos(angle)*0.28),Vector3(0.012,0.012,0.060),GOLD,true,true).rotation.y = -angle
		_rod(reader,Vector3(-0.32,0.08,0),Vector3(0.32,0.08,0),0.014,DARK,true)
		_ring(reader,Vector3(0.13,0.14,0),0.10,0.022,GOLD,true)

func _arch_curve(t: float, offset := 0.0) -> Vector3:
	var phase := minf(t,1-t)*2
	var angle := lerpf(PI,TAU/3,phase)
	var x := 2.84+(5.68+offset)*cos(angle)
	return Vector3(-x if t < 0.5 else x,2.42+(5.68+offset)*sin(angle)*0.57,0)

func _meridian_arch() -> void:
	var arch := Node3D.new()
	arch.name = "MeridianMeasuringArch"
	arch.position = Vector3(0,0,-6.50)
	add_child(arch)
	# All ground supports lie within the original north boundary's 30cm depth.
	# This is a single open instrument frame, not a new perimeter wall or roof.
	for side: float in [-1,1]:
		for n in 5:
			_box(arch,Vector3(side*3.12,0.25+n*0.47,0),Vector3(0.56,0.45,0.28),STONE.lightened(0.02*(n%2)),false,true)
		for x: float in [-0.18,0.18]:
			_rod(arch,Vector3(side*3.12+x,0.28,0.09),Vector3(side*3.12+x,2.30,0.09),0.055,STONE,true).material_override = _mat(STONE)
		_box(arch,Vector3(side*3.12,2.40,0),Vector3(0.70,0.16,0.30),PALE.darkened(0.26),false,true)
		_box(arch,Vector3(side*3.12,2.92,0),Vector3(0.45,0.88,0.28),STONE,false,true)
		_box(arch,Vector3(side*3.12,3.40,0),Vector3(0.62,0.12,0.30),DARK,false,true)
		_rod(arch,Vector3(side*3.12,2.58,0.13),Vector3(side*2.22,2.68,0.13),0.055,DARK,true)
		_rod(arch,Vector3(side*3.12,1.98,0.13),Vector3(side*2.22,2.68,0.13),0.045,BRASS,true)
	for n in 18:
		var a := n/18.0+0.0015
		var b := (n+1)/18.0-0.0015
		var points: Array[Vector3] = []
		for z: float in [-0.14,0.14]:
			for spec in [Vector2(a,0),Vector2(a,0.47),Vector2(b,0.47),Vector2(b,0)]:
				var p := _arch_curve(spec.x,spec.y)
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
		_mesh(arch,surface.commit(),Vector3.ZERO,STONE.lightened(0.025*(n%3)),false,0,true)
		for offset: float in [0.04,0.42]:
			_rod(arch,_arch_curve(a,offset)+Vector3(0,0,0.15),_arch_curve(b,offset)+Vector3(0,0,0.15),0.024,DARK if offset < 0.1 else BRASS,true)
	var keystone := PrismMesh.new()
	keystone.size = Vector3(0.52,0.54,0.31)
	_mesh(arch,keystone,Vector3(0,5.48,0),STONE.lightened(0.10),false,0,true)
	_meridian_instrument(arch)
	for side: float in [-1,1]:
		_box(arch,Vector3(side*3.12,1.85,0.19),Vector3(0.22,0.35,0.12),DARK,true,true)
		_box(arch,Vector3(side*3.12,1.85,0.26),Vector3(0.12,0.23,0.012),Color("d7bb85"),false,true).material_override = _mat(Color("d7bb85"),false,0.24)
		var light := OmniLight3D.new()
		light.position = Vector3(side*3.05,2.05,0.32)
		light.light_color = Color("e4c18a")
		light.light_energy = 0.32
		light.omni_range = 3.8
		light.shadow_enabled = false
		arch.add_child(light)

func _meridian_instrument(arch: Node3D) -> void:
	var instrument := Node3D.new()
	instrument.name = "GreatMeridianQuadrant"
	arch.add_child(instrument)
	instrument.position = Vector3(0,2.68,0.14)
	# Upper semicircle leaves the two live wing lamps and their labels unobscured.
	var face := Node3D.new()
	face.rotation.x = PI/2
	instrument.add_child(face)
	for n in 36:
		_annular_sector(face,Vector3.ZERO,2.02,2.20,-PI/2+n*PI/36+0.002,-PI/2+(n+1)*PI/36-0.002,BRASS,true)
		var angle := -PI/2+n*PI/36
		var point := Vector3(sin(angle)*2.11,0.016,-cos(angle)*2.11)
		_box(face,point,Vector3(0.016,0.012,0.14 if n%3 == 0 else 0.07),GOLD,true,true).rotation.y = -angle
	for angle: float in [-PI/2,-PI/4,0,PI/4,PI/2]:
		_rod(face,Vector3.ZERO,Vector3(sin(angle)*2.0,0,-cos(angle)*2.0),0.028,DARK,true)
	_rod(instrument,Vector3(-2.20,0,0),Vector3(2.20,0,0),0.065,DARK,true)
	for x: float in [-2.20,0,2.20]:
		_ring(instrument,Vector3(x,0,0),0.14,0.032,GOLD,true).rotation.x = PI/2
	# Inclined alidade and sight tube share the measuring circle's central bearing.
	var alidade := Node3D.new()
	alidade.name = "BrassMeridianAlidade"
	alidade.rotation.z = 0.51
	instrument.add_child(alidade)
	_rod(alidade,Vector3(-1.94,0,0.10),Vector3(1.94,0,0.10),0.033,GOLD,true)
	_rod(alidade,Vector3(-0.86,0.16,0.12),Vector3(1.12,0.16,0.12),0.11,BRASS,true)
	for x: float in [-0.80,-0.38,0.65,1.10]:
		_ring(alidade,Vector3(x,0.16,0.12),0.12,0.025,DARK,true).rotation.z = PI/2
	_rod(alidade,Vector3(-0.38,0,0.10),Vector3(-0.38,0.16,0.12),0.045,DARK,true)
	_rod(alidade,Vector3(0.65,0,0.10),Vector3(0.65,0.16,0.12),0.045,DARK,true)
	# No batching across this elevated mechanism: actor fade stays local to each part.
	for view: MeshInstance3D in instrument.find_children("*","MeshInstance3D",true,false):
		view.add_to_group("observatory_visual_occluders")
		view.set_meta("ignore_shutter_overlay",true)

func _measurement_links() -> void:
	var links := Node3D.new()
	links.name = "InlaidSurveyConnections"
	add_child(links)
	for spec in [[Vector3(-5.45,0.025,-0.65),Vector3(-3.58,0.025,-0.75)],[Vector3(3.55,0.025,-0.75),Vector3(3.97,0.025,-0.75)]]:
		for z: float in [-0.055,0.055]:
			_rod(links,spec[0]+Vector3(0,0,z),spec[1]+Vector3(0,0,z),0.009,BRASS)
	# A low, cool datum is framed by the paired warm instrument lamps.
	var light := OmniLight3D.new()
	light.name = "CoolDividingCircleFill"
	light.position = DIAL_CENTER+Vector3(0,2.8,0)
	light.light_color = Color("94b7c4")
	light.light_energy = 0.20
	light.omni_range = 5.4
	light.shadow_enabled = false
	links.add_child(light)
	_batch(links)

func _gallery_curve(t: float) -> Vector3:
	var phase := minf(t,1-t)*2
	var angle := lerpf(PI,TAU/3,phase)
	var x := 2.95+5.90*cos(angle)
	return Vector3(-x if t < 0.5 else x,2.19+5.90*sin(angle)*0.34,5.0)

func _survey_gallery() -> void:
	var gallery := Node3D.new()
	gallery.name = "OpenSurveyGallery"
	add_child(gallery)
	# A slender archivolt rises from the existing southern datum piers. It adds
	# depth to the hall without a roof surface, enlarged feet or new collision.
	for n in 20:
		var a := _gallery_curve(n/20.0)
		var b := _gallery_curve((n+1)/20.0)
		_rod(gallery,a,b,0.115,STONE,true).material_override = _mat(STONE)
		_rod(gallery,a+Vector3(0,0.13,0),b+Vector3(0,0.13,0),0.028,BRASS,true)
	# Keep each short segment independently fadeable beneath the instrument axis.
	for view: MeshInstance3D in gallery.get_children():
		view.set_meta("ignore_shutter_overlay",true)

func _process(delta: float) -> void:
	var player := _layout.get_parent().get_node_or_null("Player") as Node3D
	if player == null or player.global_position.distance_squared_to(global_position) > 400: return
	for rotor: Dictionary in rotors:
		rotor.node.rotation.y = wrapf(rotor.node.rotation.y+rotor.speed*delta,-PI,PI)
