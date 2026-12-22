extends Node3D
## Visual hydraulic equipment follows the existing route visibility. The mill never
## opens a barrier or changes a station, deck, water volume or actor transform.
const WATER := preload("res://scenes/dungeon/level03/mill_water.gdshader")
const GRAIN := preload("res://scenes/dungeon/castle_stone_grain.tres")
var iron := _metal(Color("485965"),0.79)
var bronze := _metal(Color("996649"),0.64)
var rim := _metal(Color("be8b58"),0.55)
var oxide := _metal(Color("477573"),0.82)
var batches := {}
var gears: Array[MeshInstance3D] = []
var levels: Array[Node3D] = []
var columns: Array[MeshInstance3D] = []
var reference: Node3D
var travel := 0.0
var pressure := 0.0

func _metal(tint: Color,rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = 0.36
	mat.metallic_specular = 0.28
	mat.albedo_texture = GRAIN
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE*0.28
	return mat

func build(layout: Node3D,level: Node3D) -> void:
	name = "TidalMachinery"
	reference = layout._water[&"BC"]
	for id in layout._water:
		for panel: MeshInstance3D in layout._water[id].find_children("*","MeshInstance3D",true,false):
			var size: Vector3 = panel.mesh.size
			var across := size.x>size.z
			panel.material_overlay = _water(Vector2(size.x,size.z),Vector2.RIGHT if across else Vector2.UP)
	for id in layout._float_decks:
		for plate: MeshInstance3D in layout._float_decks[id].find_children("*","MeshInstance3D",true,false):
			plate.material_override = iron
			var size: Vector3 = plate.mesh.size
			var axis := Vector3.RIGHT if size.x>size.z else Vector3.BACK
			for signum: float in [-1,1]:
				_box(axis*signum*1.91+Vector3.UP*0.044,Vector3(0.16,0.018,0.16),bronze)
				_pipe(axis*signum*1.91,axis*signum*1.91+Vector3.UP*0.069,0.053,rim)
			_flush(plate)
	# Register the actual masonry segments so doorway edges always stay clear.
	for body in layout.get_children():
		if body.has_meta("mill_frame"): _arch(body,body.get_meta("mill_frame"))
		if not body is StaticBody3D or not is_equal_approx(body.position.y,0.57): continue
		_wall(body,layout)
	for station in level.get_node("Stations").get_children():
		_console(station)
	for mesh in layout.find_children("*","MeshInstance3D",true,false):
		if mesh.name in [&"CarvedSignsAndFadedRelief",&"WrappedMummyRemains",&"PortalReliefs",&"SealReliefs"]:
			mesh.hide()
		elif mesh.name in [&"CarvedAnthropoidLid",&"HollowWeatheredStoneCoffin"]:
			mesh.material_override = bronze if mesh.name==&"CarvedAnthropoidLid" else iron
	for center in [Vector3.ZERO,Vector3(25,0,-23),Vector3(-25,0,-24)]:
		_turntable(center)
	# The service basin is below every walkable deck and has no collision.
	var pool := _sheet(self,Vector3(-3,-0.68,-12),Vector2(116,92),false)
	pool.material_override.set_shader_parameter("deep",true)

func _water(size: Vector2,flow: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("half_size",size*0.5)
	material.set_shader_parameter("flow",flow)
	return material

func _sheet(parent: Node3D,at: Vector3,size: Vector2,fall: bool) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	if fall: plane.orientation = PlaneMesh.FACE_Z
	sheet.mesh = plane
	sheet.position = at
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.material_override = _water(size,Vector2.DOWN if fall else Vector2.RIGHT)
	sheet.material_override.set_shader_parameter("spill",fall)
	parent.add_child(sheet)
	return sheet

func _add(mesh: Mesh,pose: Transform3D,mat: Material) -> void:
	if not batches.has(mat):
		batches[mat]=SurfaceTool.new()
		batches[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
	batches[mat].append_from(mesh,0,pose)

func _box(at: Vector3,size: Vector3,mat: Material,basis_:=Basis.IDENTITY) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_add(shape,Transform3D(basis_,at),mat)

func _pipe(a: Vector3,b: Vector3,r: float,mat: Material) -> void:
	var shape := CylinderMesh.new()
	shape.height = a.distance_to(b)
	shape.top_radius = r
	shape.bottom_radius = r
	shape.radial_segments = 12
	shape.rings = 0
	_add(shape,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*0.5),mat)

func _ring(at: Vector3,r: float,w: float,mat: Material,upright:=true) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = r-w
	shape.outer_radius = r+w
	shape.rings = 40
	shape.ring_segments = 6
	_add(shape,Transform3D(Basis(Vector3.RIGHT,PI/2 if upright else 0.0),at),mat)

func _flush(parent: Node3D) -> MeshInstance3D:
	if batches.is_empty(): return null
	var mesh := ArrayMesh.new()
	for mat in batches:
		batches[mat].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	batches.clear()
	var view := MeshInstance3D.new()
	view.mesh = mesh
	parent.add_child(view)
	return view

func _wheel(parent: Node3D,at: Vector3,teeth: int,ratio: float) -> void:
	var r := teeth*0.057
	_ring(Vector3.ZERO,r-0.09,0.105,bronze)
	_ring(Vector3(0,0,0.09),r-0.14,0.029,rim)
	for i in teeth:
		var axis := Basis(Vector3.BACK,i*TAU/teeth)
		_box(axis.y*(r+0.045),Vector3(0.148,0.142,0.18),bronze,axis)
		if i%4==0: _box(axis.y*r*0.49,Vector3(0.119,r*0.88,0.11),oxide,axis)
	_pipe(Vector3(0,0,-0.19),Vector3(0,0,0.15),r*0.23,bronze)
	_pipe(Vector3(0,0,0.15),Vector3(0,0,0.215),r*0.14,rim)
	var wheel := _flush(parent)
	wheel.position = at
	wheel.set_meta("drive",ratio)
	gears.append(wheel)

func _wall(body: StaticBody3D,layout: Node3D) -> void:
	var pos := Vector2(body.position.x,body.position.z)
	var n := Vector2.ZERO
	var room := ""
	for id in layout.ROOMS:
		var rect: Rect2 = layout.ROOMS[id]
		if not rect.grow(0.01).has_point(pos): continue
		if is_equal_approx(pos.y,rect.position.y): n=Vector2.DOWN
		elif is_equal_approx(pos.x,rect.position.x): n=Vector2.RIGHT
		elif is_equal_approx(pos.x,rect.end.x): n=Vector2.LEFT
		if n!=Vector2.ZERO:
			room=String(id)
			break
	if n==Vector2.ZERO: return
	var size: Vector3 = body.get_child(0).shape.size
	var span := (size.x if n.y!=0 else size.z)-0.62
	if span<3.6: return
	var bay := Node3D.new()
	bay.name = "HydraulicBay"
	body.add_child(bay)
	bay.position.y = -body.position.y
	bay.rotation.y = atan2(n.x,n.y)
	var north := n.y>0
	var wheelhouse := north and ((room=="B" and pos.x>0) or room=="F" or room=="J")
	var pump := north and span>=5.5 and room in ["B","D","E","F","I","J"]
	var channel := (north and room in ["A","B","F","G","H","J"]) or (not north and room in ["B","D","E","F","H"] and span>6.1)
	var h := 3.79 if north else 3.29
	var end := span*0.5
	for row in (2 if pump or room=="F" else 1):
		var y := h+0.39*row
		var r := 0.155 if row==0 else 0.091
		_pipe(Vector3(-end,y,0.30),Vector3(end,y,0.30),r,bronze if row==0 else oxide)
		var count := ceili(span/2.25)
		for j in range(count+1):
			var x := lerpf(-end,end,float(j)/count)
			_pipe(Vector3(x-0.053,y,0.30),Vector3(x+0.053,y,0.30),r+0.044,rim)
			_box(Vector3(x,y,0.13),Vector3(0.21,0.49,0.25),iron)
	for x: float in [-end+0.13,end-0.13]:
		_pipe(Vector3(x,0.06,0.31),Vector3(x,h,0.31),0.125,oxide)
		for y: float in [0.32,1.04,h-0.38,h]:
			_pipe(Vector3(x,y-0.067,0.31),Vector3(x,y+0.067,0.31),0.181,bronze)
	if wheelhouse:
		_millwheel(bay)
		if room=="F" and span>9.0: _sight_glasses(bay)
	elif pump:
		_box(Vector3(0,2.03,0.23),Vector3(4.12,2.95,0.25),iron)
		_ring(Vector3(-0.72,2.12,0.40),1.34,0.052,oxide)
		_ring(Vector3(1.20,2.12,0.40),0.88,0.052,oxide)
	_flush(bay)
	if pump and not wheelhouse:
		_wheel(bay,Vector3(-0.72,2.12,0.56),20,1.0)
		_wheel(bay,Vector3(1.20,2.12,0.56),12,-20.0/12.0)
	if channel and span>4.2:
		_channel(bay,minf(7.6,span-0.5),pump)
	elif north and room in ["C","G","H","J"]:
		_box(Vector3(0,1.02,0.42),Vector3(2.52,0.12,0.75),bronze)
		for i in 7:
			var x := (i-3)*0.32
			_pipe(Vector3(x,1.03,0.39),Vector3(x,1.73,0.39),0.102,oxide)
		_flush(bay)

func _sight_glasses(bay: Node3D) -> void:
	var fluid := StandardMaterial3D.new()
	fluid.albedo_color = Color("278fac")
	fluid.emission_enabled = true
	fluid.emission = Color("1b839d")
	for x: float in [-3.55,3.55]:
		_pipe(Vector3(x,0.18,0.4),Vector3(x,3.79,0.4),0.135,oxide)
		_box(Vector3(x,1.94,0.42),Vector3(0.69,2.68,0.24),iron)
		for side: float in [-1,1]:
			_pipe(Vector3(x+side*0.26,0.68,0.61),Vector3(x+side*0.26,3.2,0.61),0.052,rim)
		for y: float in [0.68,3.2]:
			_pipe(Vector3(x,y-0.145,0.48),Vector3(x,y+0.145,0.48),0.41,bronze)
			_ring(Vector3(x,y,0.48),0.41,0.038,rim,false)
		for i in 9:
			_box(Vector3(x,0.98+i*0.24,0.77),Vector3(0.59 if i%4==0 else 0.37,0.031,0.035),bronze)
		_flush(bay)
		_pipe(Vector3.ZERO,Vector3.UP*2.19,0.178,fluid)
		var column := _flush(bay)
		column.position = Vector3(x,0.835,0.58)
		columns.append(column)

func _channel(bay: Node3D,width: float,pump: bool) -> void:
	var half := width*0.5
	for z: float in [0.30,1.30]:
		_box(Vector3(0,0.044,z),Vector3(width,0.076,0.12),bronze)
	for x: float in [-half,half]:
		_box(Vector3(x,0.044,0.8),Vector3(0.13,0.077,1.1),iron)
	for j in 3:
		var x := (j-1)*half*0.69
		for k in 4: _box(Vector3(x+(k-1.5)*0.112,0.074,0.8),Vector3(0.052,0.032,1.02),iron)
	_sheet(bay,Vector3(0,0.059,0.80),Vector2(width,1.0),false)
	var x := half*0.64 if pump else 0.0
	var y := 0.67 if pump else 1.38
	_box(Vector3(x,y,0.41),Vector3(0.98,0.20,0.67),bronze)
	_box(Vector3(x,y-0.083,0.68),Vector3(0.77,0.14,0.25),iron)
	_sheet(bay,Vector3(x,y*0.5,0.74),Vector2(0.65,y),true)
	_flush(bay)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x,0.88,1.45)
	lamp.light_color = Color("70cae5")
	lamp.light_energy = 0.83
	lamp.light_specular = 0.26
	lamp.omni_range = 4.3
	bay.add_child(lamp)

func _console(station: Node3D) -> void:
	for s: float in [-1,1]:
		_box(Vector3(s*0.51,0.4,0),Vector3(0.093,0.75,0.93),bronze)
		_box(Vector3(s*0.51,0.74,0),Vector3(0.159,0.09,0.93),rim)
	_ring(Vector3(0,0.39,0.478),0.241,0.044,rim)
	_pipe(Vector3(0,0.39,0.456),Vector3(0,0.39,0.493),0.202,iron)
	var hand := _flush(station)
	hand.name = "GaugeHousing"
	_box(Vector3(0,0.074,0),Vector3(0.039,0.20,0.027),rim)
	var pointer := _flush(station)
	pointer.position = Vector3(0,0.39,0.518)
	if station.name in [&"tide",&"reset"]: levels.append(pointer)
	else: pointer.rotation.z = -0.63

func _turntable(center: Vector3) -> void:
	var root := Node3D.new()
	root.name = "RegulatorDeck"
	add_child(root,true)
	root.position = center
	for r: float in [1.74,2.12]:
		_ring(Vector3(0,0.023,0),r,0.024,bronze,false)
	for i in 32:
		var axis := Basis(Vector3.UP,i*TAU/32)
		_box(axis.x*1.928+Vector3.UP*0.024,Vector3(0.30,0.026,0.28 if i%4==0 else 0.16),rim if i%4==0 else iron,axis)
	_flush(root)

func _process(delta: float) -> void:
	pressure = move_toward(pressure,1.0 if reference.visible else 0.0,delta*1.6)
	travel += delta*(0.12+pressure*0.34)
	for gear in gears:
		var rate := float(gear.get_meta("drive"))
		gear.rotation.z = travel*rate+(PI/12.0 if rate<0 else 0.0)
	for column in columns: column.scale.y = lerpf(0.19,1.0,pressure)
	for pointer in levels: pointer.rotation.z = lerpf(1.12,-1.12,pressure)

func _millwheel(bay: Node3D) -> void:
	var center := Vector3(0,1.94,0.65)
	_ring(center-Vector3.BACK*0.36,1.59,0.141,iron)
	_pipe(center-Vector3.BACK*0.64,center+Vector3.BACK*0.32,0.209,bronze)
	for side: float in [-1,1]:
		_box(center+Vector3(side*1.71,0, -0.32),Vector3(0.125,3.26,0.26),oxide)
		_pipe(center+Vector3(side*1.71,1.4,-0.32),center+Vector3(side*1.71,1.65,-0.32),0.16,bronze)
	_flush(bay)
	for z: float in [-0.18,0.18]:
		_ring(Vector3(0,0,z),1.36,0.085,bronze)
		_ring(Vector3(0,0,z),1.11,0.051,rim)
	for i in 16:
		var ax := Basis(Vector3.BACK,i*TAU/16)
		_box(ax.y*1.29,Vector3(0.083,0.452,0.45),oxide,ax*Basis(Vector3.BACK,0.26))
		if i%2==0:
			_box(ax.y*0.75,Vector3(0.124,1.26,0.21),bronze,ax)
			_pipe(ax.y*1.34+Vector3.BACK*0.19,ax.y*1.34+Vector3.BACK*0.285,0.055,rim)
	_ring(Vector3(0,0,0.10),0.44,0.071,rim)
	_pipe(Vector3(0,0,-0.2),Vector3(0,0,0.23),0.32,iron)
	var rotor := _flush(bay)
	rotor.position=center
	rotor.set_meta("drive",0.72)
	gears.append(rotor)

func _arch(parent: Node3D,frame: Array) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = frame[0]
	holder.rotation.y = PI/2 if frame[1] else 0.0
	for s: float in [-1,1]:
		for y: float in [0.37,3.1]:
			_box(Vector3(s*3.02,y,0),Vector3(1.01,0.16,1.44),bronze)
		_box(Vector3(s*3.02,1.72,0.69),Vector3(0.26,2.42,0.072),iron)
		_pipe(Vector3(s*3.02,0.56,0.75),Vector3(s*3.02,2.96,0.75),0.062,oxide)
	for i in 11:
		var a := PI*i/11
		var b := PI*(i+1)/11
		var p := Vector3(cos(a)*2.87,3.25+sin(a)*1.38,0.668)
		var q := Vector3(cos(b)*2.87,3.25+sin(b)*1.38,0.668)
		_pipe(p,q,0.065,bronze)
		if i%2==1: _pipe(p.lerp(q,0.39),p.lerp(q,0.61),0.104,rim)
	_box(Vector3(0,4.60,0.69),Vector3(0.54,0.54,0.13),iron,Basis(Vector3.BACK,PI/4))
	_ring(Vector3(0,4.60,0.79),0.19,0.047,rim)
	_flush(holder)
