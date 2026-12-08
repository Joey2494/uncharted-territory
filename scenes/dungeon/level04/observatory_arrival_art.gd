extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Dark castle forecourt: one ogival gate, linked buttresses and optical axis.
## Original pedestal, arch-foot, lamp and sign collision envelopes are retained.
const FONT := preload("res://scenes/ui/dungeon_font.tres")
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
const DIAL := Vector3(0,0,0.35)
var surfaces := SURFACES.new()

func build(room: Node3D, plinth: StaticBody3D) -> void:
	name = "ArrivalArt"
	room.add_child(self)
	# The target's background pass owns the Deck material and room profile.
	plinth.get_node("Surface").material_override = _mat(STONE.darkened(0.10))
	plinth.get_node("Surface").set_meta("arrival_castle_finish",true)
	_forecourt_surfaces(room)
	_arch()
	_welcome_instrument()
	_floor_dial()
	for side: float in [-1,1]: _lamp(side)
	_transport_sign()
	_guide_light()
	for at: Vector3 in [Vector3(3.45,0.014,2.1),Vector3(3.8,0.014,0.5),Vector3(3.6,0.014,-1.6)]:
		_chip(at,0.30,STONE.darkened(0.18)).rotation.y = at.z*0.6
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
	view.set_meta("arrival_castle_finish",true)
	return view

func _batch(parent: Node3D) -> void:
	super._batch(parent)
	for child in parent.get_children():
		if child is MeshInstance3D: child.set_meta("arrival_castle_finish",true)

func _forecourt_surfaces(room: Node3D) -> void:
	for view in room.get_node("Deck").get_children():
		if view is MeshInstance3D and view.material_override is ShaderMaterial:
			view.material_override.set_shader_parameter("stone_tint",Color("46545d"))
			view.material_override.set_shader_parameter("accent_tint",Color("8e774f"))
	# The existing optical pedestal cap belongs to the room, not its body.
	for view in room.get_children():
		if view is MeshInstance3D and view.position.is_equal_approx(Vector3(-3.9,1.16,1.6)):
			view.material_override = _mat(DARK,true)
			view.set_meta("arrival_castle_finish",true)
	# Tone down the original practice crate; its script, model geometry and
	# collision remain intact, including sword/projectile damage behaviour.
	var timber := StandardMaterial3D.new()
	timber.albedo_color = Color("5b4939")
	timber.roughness = 0.88
	var grain := NoiseTexture2D.new()
	grain.width = 128
	grain.height = 128
	var noise := FastNoiseLite.new()
	noise.seed = 26041
	noise.frequency = 0.10
	grain.noise = noise
	timber.albedo_texture = grain
	timber.uv1_triplanar = true
	timber.uv1_world_triplanar = true
	timber.uv1_scale = Vector3(3,0.18,3)
	for crate: Node3D in get_tree().get_nodes_in_group("breakable_cover"):
		if room.get_parent().room_at(crate.global_position) != "A": continue
		for view: MeshInstance3D in crate.find_children("*","MeshInstance3D",true,false):
			if not view.mesh is BoxMesh: continue
			var size: Vector3 = view.mesh.size
			view.material_override = _mat(DARK,true) if size.x > 1.7 and size.y < 0.2 else timber
			view.set_meta("arrival_castle_finish",true)
	for body in room.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: continue
		var size: Vector3 = collision.shape.size
		if not is_equal_approx(size.x,0.30) or not is_equal_approx(size.y,1.5): continue
		for view in body.get_children():
			if not view is MeshInstance3D: continue
			view.set_meta("arrival_castle_finish",true)
			view.material_override = surfaces.material("masonry",Color("7a919e")) if view.name == "Surface" else _mat(BRASS,true)

func _ogive(t: float, offset := 0.0) -> Vector3:
	# Two intersecting arcs, vertically compressed to retain the original
	# camera silhouette and the full five-metre approach beneath the gate.
	var phase := minf(t,1.0-t)*2.0
	var angle := lerpf(PI,TAU/3.0,phase)
	var x := 2.98+(5.96+offset)*cos(angle)
	return Vector3(-x if t < 0.5 else x,2.30+(5.96+offset)*sin(angle)*0.72,0)

func _fade(parent: Node3D, merge := true) -> void:
	if merge: _batch(parent)
	for mesh in parent.get_children():
		if mesh is MeshInstance3D:
			mesh.add_to_group("observatory_visual_occluders")
			mesh.set_meta("ignore_shutter_overlay",true)

func _arch_block(parent: Node3D, a: float, b: float, ink: Color) -> void:
	var points: Array[Vector3] = []
	for z: float in [-0.42,0.42]:
		for spec in [Vector2(a,0),Vector2(a,0.58),Vector2(b,0.58),Vector2(b,0)]:
			var point := _ogive(spec.x/PI,spec.y)
			point.z = z
			points.append(point)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad in [[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
		for index in [0,1,2,0,2,3]:
			var point := points[quad[index]]
			surface.set_uv(Vector2(point.x,point.y)*0.4)
			surface.add_vertex(point)
	surface.generate_normals()
	_mesh(parent,surface.commit(),Vector3.ZERO,ink,false,0,true)

func _arch() -> void:
	var arch := Node3D.new()
	arch.name = "MonumentalEntranceArch"
	arch.position.z = -3.65
	add_child(arch)
	for side: float in [-1,1]:
		for n in 4:
			_solid_box(arch,Vector3(side*3.31,0.30+n*0.57,0),Vector3(0.66,0.55,0.79),STONE.darkened(0.025*(n%2)),false,true)
		_solid_box(arch,Vector3(side*3.31,0.12,0),Vector3(0.98,0.24,1.04),DARK,false,true)
		_solid_box(arch,Vector3(side*3.31,2.27,0),Vector3(0.91,0.19,1.00),PALE.darkened(0.2),false,true)
		_box(arch,Vector3(side*3.31,1.09,0.416),Vector3(0.075,1.69,0.035),BRASS,true,true)
		# A single stepped pier and modest finial articulate each arch foot.
		_box(arch,Vector3(side*3.31,2.94,-0.08),Vector3(0.78,1.12,0.76),STONE,false,true)
		_box(arch,Vector3(side*3.31,3.53,-0.08),Vector3(0.84,0.12,0.86),PALE.darkened(0.25),false,true)
		var tip := CylinderMesh.new()
		tip.top_radius = 0
		tip.bottom_radius = 0.22
		tip.height = 0.50
		tip.radial_segments = 4
		_mesh(arch,tip,Vector3(side*3.31,3.84,-0.08),DARK,false,0,true)
	for n in 15:
		var a := n*PI/15+0.009
		var b := (n+1)*PI/15-0.009
		_arch_block(arch,a,b,STONE.lightened(0.055*(n%3)))
		for offset: float in [0.045,0.52]:
			var p := _ogive(a/PI,offset)+Vector3(0,0,0.445)
			var q := _ogive(b/PI,offset)+Vector3(0,0,0.445)
			_rod(arch,p,q,0.034 if offset < 0.1 else 0.018,DARK if offset < 0.1 else BRASS,true)
	var keystone := PrismMesh.new()
	keystone.size = Vector3(0.66,0.66,0.87)
	_mesh(arch,keystone,Vector3(0,6.13,0),STONE.lightened(0.08),false,0,true)
	_buttresses(arch)
	var crest := Node3D.new()
	crest.name = "ObservatoryEntranceCrest"
	arch.add_child(crest)
	crest.position = Vector3(0,5.48,0.34)
	crest.rotation.x = PI/2
	_gear(crest,Vector3.ZERO,0.36,24,0.035)
	_ring(crest,Vector3(0,0.035,0),0.22,0.022,GOLD)
	var lens := SphereMesh.new()
	lens.radius = 0.105
	lens.height = 0.21
	lens.radial_segments = 16
	lens.rings = 8
	_mesh(crest,lens,Vector3.ZERO,BLUE,true,0.25)
	# Clockwork oculus is tied into the gate crown rather than floating above it.
	for side: float in [-1,1]:
		_rod(arch,Vector3(side*0.34,5.48,0.34),Vector3(side*1.02,5.43,0.17),0.035,DARK,true)
	_fade(crest)
	# Each arch stone fades independently when the player walks beneath it.
	_fade(arch,false)

func _buttresses(arch: Node3D) -> void:
	for side: float in [-1,1]:
		var rib := Node3D.new()
		rib.name = "WestButtressRib" if side < 0 else "EastButtressRib"
		arch.add_child(rib)
		var a := Vector3(side*3.31,2.42,0)
		var control := Vector3(side*4.04,3.22,0.72)
		var b := Vector3(side*4.75,2.40,1.45)
		for n in 10:
			var t := n/10.0
			var u := (n+1)/10.0
			var p := a*(1-t)*(1-t)+control*2*t*(1-t)+b*t*t
			var q := a*(1-u)*(1-u)+control*2*u*(1-u)+b*u*u
			var segment := _rod(rib,p,q,0.095,STONE)
			segment.material_override = _mat(STONE)
		_fade(rib)

func _welcome_instrument() -> void:
	var instrument := Node3D.new()
	instrument.name = "BrassWelcomeInstrument"
	instrument.position = Vector3(-3.9,1.28,1.6)
	add_child(instrument)
	_ring(instrument,Vector3.ZERO,0.55,0.055,BRASS)
	_box(instrument,Vector3(0,0.04,0),Vector3(1.10,0.08,0.98),DARK,true)
	for side: float in [-1,1]:
		_rod(instrument,Vector3(side*0.46,0.04,0),Vector3(side*0.46,0.76,0),0.045,BRASS)
		_box(instrument,Vector3(side*0.46,0.12,0),Vector3(0.18,0.12,0.32),DARK,true)
	_rod(instrument,Vector3(-0.56,0.68,0),Vector3(0.56,0.68,0),0.052,DARK)
	_rod(instrument,Vector3(-0.43,0.14,0.35),Vector3(0.43,0.14,0.35),0.021,GOLD)
	var iris := Node3D.new()
	iris.name = "WelcomeOpticalIris"
	instrument.add_child(iris)
	iris.position.y = 0.68
	iris.rotation.x = 0.96
	_gear(iris,Vector3.ZERO,0.56,32,0.04)
	_ring(iris,Vector3.ZERO,0.44,0.035,GOLD)
	for n in 8:
		var angle := n*TAU/8
		var leaf := SurfaceTool.new()
		leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shape: Array[Vector3] = []
		for spec in [Vector2(0.17,angle+0.30),Vector2(0.43,angle-0.15),Vector2(0.40,angle+0.62),Vector2(0.18,angle+0.66)]:
			shape.append(Vector3(cos(spec.y)*spec.x,0.04,sin(spec.y)*spec.x))
		for index in [0,2,1,0,3,2]:
			leaf.set_uv(Vector2(shape[index].x,shape[index].z))
			leaf.add_vertex(shape[index])
		leaf.generate_normals()
		var blade := _mesh(iris,leaf.commit(),Vector3.UP*(n*0.001),DARK,true)
		blade.material_override = blade.material_override.duplicate()
		blade.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring(iris,Vector3(0,0.065,0),0.19,0.025,BLUE)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.168
	glass.bottom_radius = 0.168
	glass.height = 0.008
	glass.radial_segments = 32
	_mesh(iris,glass,Vector3(0,0.052,0),Color(0.36,0.64,0.72,0.40))
	_fade(iris)
	_fade(instrument)

func _floor_dial() -> void:
	var dial := Node3D.new()
	dial.name = "ArrivalScaleInlay"
	add_child(dial)
	for radius in [1.72,2.05]: _ring(dial,DIAL+Vector3.UP*0.023,radius,0.022,BRASS)
	for n in 32:
		var angle := n*TAU/32
		var point := DIAL+Vector3(cos(angle),0,sin(angle))*2.13
		point.y = 0.029
		var tick := _box(dial,point,Vector3(0.22 if n%8 == 0 else 0.095,0.012,0.022),GOLD,true)
		tick.rotation.y = -angle
	for n in 4:
		var angle := n*PI/2
		var at := DIAL+Vector3(cos(angle),0,sin(angle))*1.55
		at.y = 0.026
		var needle := _box(dial,at,Vector3(0.20,0.012,0.08),BRASS,true)
		needle.rotation.y = -angle
	# Quiet meridian joints connect the landing, optical dial and gate.
	for side: float in [-1,1]:
		_box(dial,Vector3(side*0.11,0.024,-0.3),Vector3(0.014,0.008,6.2),BRASS,true)
	_batch(dial)

func _lamp(side: float) -> void:
	var lamp := Node3D.new()
	lamp.name = "MechanicalLampWest" if side < 0 else "MechanicalLampEast"
	lamp.position = Vector3(side*4.75,0,-2.20)
	add_child(lamp)
	_solid_box(lamp,Vector3(0,0.16,0),Vector3(0.67,0.32,0.70),STONE)
	_solid_box(lamp,Vector3(0,1.05,0),Vector3(0.28,1.65,0.30),DARK)
	for y: float in [0.38,1.60,2.25]:
		_box(lamp,Vector3(0,y,0),Vector3(0.45,0.09,0.45),BRASS,true)
	for x: float in [-0.20,0.20]:
		_rod(lamp,Vector3(x,1.65,-0.20),Vector3(x,2.25,-0.20),0.025,GOLD)
		_rod(lamp,Vector3(x,1.65,0.20),Vector3(x,2.25,0.20),0.025,GOLD)
	var prism := PrismMesh.new()
	prism.size = Vector3(0.21,0.46,0.21)
	_mesh(lamp,prism,Vector3(0,1.96,0),Color("d7bb85"),false,0.28)
	_box(lamp,Vector3(0,2.34,0),Vector3(0.52,0.13,0.52),STONE)
	var cap := CylinderMesh.new()
	cap.top_radius = 0
	cap.bottom_radius = 0.30
	cap.height = 0.32
	cap.radial_segments = 4
	_mesh(lamp,cap,Vector3(0,2.56,0),DARK)
	var light := OmniLight3D.new()
	light.name = "AmberGateLantern"
	light.position = Vector3(0,1.98,0.12)
	light.light_color = Color("e4c18a")
	light.light_energy = 0.34
	light.omni_range = 3.4
	light.shadow_enabled = false
	lamp.add_child(light)
	_fade(lamp)

func _transport_sign() -> void:
	var sign := Node3D.new()
	sign.name = "OldTransportSign"
	sign.position = Vector3(3.95,0,1.40)
	add_child(sign)
	_solid_box(sign,Vector3(0,0.12,0),Vector3(0.78,0.24,0.62),STONE)
	_solid_box(sign,Vector3(0,0.76,0),Vector3(0.12,1.30,0.12),BRASS,true)
	_solid_box(sign,Vector3(0,1.52,0),Vector3(1.22,0.85,0.13),STONE)
	for side: float in [-1,1]:
		_rod(sign,Vector3(side*0.59,1.12,0.075),Vector3(side*0.59,1.91,0.075),0.024,BRASS)
		_rod(sign,Vector3(side*0.59,1.91,0.075),Vector3(0,2.08,0.075),0.024,BRASS)
	_box(sign,Vector3(0,1.52,0.075),Vector3(1.09,0.73,0.025),DARK)
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 32
	label.pixel_size = 0.0052
	label.text = "星象观测庭\n↑ 北行装卸场"
	label.modulate = GOLD.lightened(0.2)
	label.outline_size = 0
	label.position = Vector3(0,1.54,0.10)
	sign.add_child(label)
	_fade(sign)

func _guide_light() -> void:
	var guide := Node3D.new()
	guide.name = "BlueWhiteArrivalGuides"
	add_child(guide)
	for side: float in [-1,1]:
		# Beams stay at the sides of the approach, below the arch silhouette.
		_rod(guide,Vector3(side*4.60,1.94,-2.20),Vector3(side*2.70,0.07,-3.22),0.025,Color(0.54,0.82,0.96,0.12))
		for n in 4:
			var light := _box(guide,Vector3(side*0.77,0.031,-1.75-n*0.66),Vector3(0.035,0.012,0.36),BLUE)
			light.material_override = _mat(BLUE,false,0.20)
	for n in 2:
		var arrow := Vector3(0,0.035,-2.45-n*0.86)
		_rod(guide,arrow+Vector3(-0.20,0,0.16),arrow,0.014,Color(0.53,0.80,0.92,0.65))
		_rod(guide,arrow+Vector3(0.20,0,0.16),arrow,0.014,Color(0.53,0.80,0.92,0.65))
	_batch(guide)
