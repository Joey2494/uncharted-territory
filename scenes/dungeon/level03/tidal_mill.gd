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
var tide_pointer: MeshInstance3D
var spills: Array[MeshInstance3D] = []
var columns: Array[MeshInstance3D] = []
var reference: Node3D
var travel := 0.0
var pressure := 0.0
var _sand_patch: MeshInstance3D
var _grain: ImageTexture
var _hero: Node3D

# One repeatable, linearly filtered lattice shared by sand and stone. The
# noise has the same smooth interpolation as the procedural fragment path.
func _grain_lattice() -> Texture2D:
	if _grain == null:
		var bytes := PackedByteArray()
		bytes.resize(256*256)
		var rng := RandomNumberGenerator.new()
		rng.seed = 629444
		for i in bytes.size(): bytes[i] = rng.randi() & 255
		_grain = ImageTexture.create_from_image(Image.create_from_data(256,256,false,Image.FORMAT_R8,bytes))
	return _grain

func _metal(tint: Color,rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = 0.42
	mat.metallic_specular = 0.28
	mat.albedo_texture = GRAIN
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE*0.28
	return mat

func build(layout: Node3D,level: Node3D) -> void:
	name = "TidalMachinery"
	_hero = level.get_node_or_null("Player") as Node3D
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
		if station.name in [&"tide",&"charge",&"release",&"director",&"conductor"]:
			_console(station)
	_desert(layout)
	for center in [Vector3.ZERO,Vector3(25,0,-23),Vector3(-25,0,-24)]:
		_turntable(center)

var sandstone_grain: NoiseTexture2D

func _stone(hex: String) -> StandardMaterial3D:
	var stone := _metal(Color(hex),.96)
	stone.metallic = 0.
	stone.metallic_specular = .08
	if sandstone_grain == null:
		var noise := FastNoiseLite.new()
		noise.frequency = .052
		noise.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color("b7ae9e"),Color("e2dcd1"),Color("fff9f0")])
		ramp.offsets = PackedFloat32Array([0.,.46,1.])
		sandstone_grain = NoiseTexture2D.new()
		sandstone_grain.noise = noise
		sandstone_grain.seamless = true
		sandstone_grain.color_ramp = ramp
	stone.albedo_texture = sandstone_grain
	stone.uv1_scale = Vector3(.082,.44,.082)
	stone.vertex_color_use_as_albedo = true
	return stone

func _sand(hex: String, dunes := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/dungeon/level03/desert_stone.gdshader")
	mat.set_shader_parameter("lattice",_grain_lattice())
	mat.set_shader_parameter("ochre",Color(hex))
	mat.set_shader_parameter("dunes",dunes)
	return mat

func _desert(layout: Node3D) -> void:
	# Override cached and procedural stone alike, leaving water and moving decks intact.
	# The existing cut slabs have individual tints, bevels and broken corners.
	var paving := ShaderMaterial.new()
	paving.shader = preload("res://scenes/dungeon/level03/temple_paving.gdshader")
	paving.set_shader_parameter("lattice",_grain_lattice())
	var finishes := {
		"ThickSandstoneCourses": _stone("79695e"),
		"WornCutStonePavement": paving,
		"DriftsAndSettledDust": _sand("b59871"),
		"DeepStoneJoints": _stone("493e36"),
		"FlutedShaftAndLotusCapital": _stone("b7a58c"),
		"SolidVaultAndPylons": _stone("948376"),
		"CarvedSignsAndFadedRelief": _stone("355b5d"),
		"PortalReliefs": _stone("28566d"),
		"CarvedAnthropoidLid": _stone("807365"),
		"HollowWeatheredStoneCoffin": _stone("706254")
	}
	for light in layout.find_children("WarmTorchLight*","OmniLight3D",true,false):
		light.light_energy = .68
		light.omni_range = 4.5
	for mesh in layout.find_children("*","MeshInstance3D",true,false):
		if finishes.has(String(mesh.name)):
			mesh.material_override = finishes[String(mesh.name)]
		elif mesh.name == &"WrappedMummyRemains":
			mesh.hide()
	var terrain := PlaneMesh.new()
	# Moving by whole cells keeps every visible dune vertex fixed in world
	# space. The original full atlas sent 56,834 triangles every frame.
	terrain.size = Vector2(64,48)
	terrain.subdivide_width = 79
	terrain.subdivide_depth = 59
	var desert := MeshInstance3D.new()
	desert.name = "WindSculptedSand"
	desert.mesh = terrain
	desert.material_override = _sand("b99668",true)
	desert.position = Vector3(0,-1.11,-12)
	desert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	desert.extra_cull_margin = 1.0
	add_child(desert)
	_sand_patch = desert
	_follow_sand()
	_perimeter()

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

func _pipe(a: Vector3,b: Vector3,r: float,mat: Material,sides := 12) -> void:
	var shape := CylinderMesh.new()
	shape.height = a.distance_to(b)
	shape.top_radius = r
	shape.bottom_radius = r
	shape.radial_segments = sides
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
	var wheelhouse := north and ((room=="B" and pos.x>0) or room=="F")
	var pump := north and span>=5.5 and room in ["B","F","I"]
	var channel := (north and room in ["B","F","H"]) or (not north and room in ["D","E"] and span>6.1)
	var h := 3.79 if north else 3.29
	var end := span*0.5
	if pump:
		var y := h
		var r := 0.155
		_pipe(Vector3(-end,y,0.30),Vector3(end,y,0.30),r,bronze)
		var count := ceili(span/2.25)
		for j in range(count+1):
			var x := lerpf(-end,end,float(j)/count)
			_pipe(Vector3(x-0.053,y,0.30),Vector3(x+0.053,y,0.30),r+0.044,rim)
			_box(Vector3(x,y,0.13),Vector3(0.21,0.49,0.25),iron)
	# Keep the low dark plinth flush with the wall. Only wide bays need pilasters.
	_box(Vector3(0,.23,.082),Vector3(span+.56,.46,.19),basalt)
	if north and span>5.4 and room in ["B","F","J"]:
		for x: float in [-end+.46,end-.46]:
			_pipe(Vector3(x,.05,.25),Vector3(x,h,.25),.31,limestone)
			for y: float in [.25,h-.35]:
				_pipe(Vector3(x,y-.12,.25),Vector3(x,y+.12,.25),.35,basalt)
			_box(Vector3(x,h,.25),Vector3(.81,.23,.81),limestone)
	if north and room=="H" and span>6.0:
		_wedjat(1.)
	_flush(bay)
	if north:
		# A carved panel or wheel already fills this bay.
		var relief := body.get_node_or_null("SandstoneWall/CarvedSignsAndFadedRelief")
		if relief: relief.hide()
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
	spills.append(_sheet(bay,Vector3(x,y*0.5,0.74),Vector2(0.65,y),true))
	_flush(bay)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x,0.88,1.45)
	lamp.light_color = Color("70cae5")
	lamp.light_energy = 0.38
	lamp.light_specular = 0.26
	lamp.omni_range = 4.3
	bay.add_child(lamp)

func _console(station: Node3D) -> void:
	for s: float in [-1,1]:
		_box(Vector3(s*0.51,0.4,0),Vector3(0.093,0.75,0.93),bronze)
		_box(Vector3(s*0.51,0.74,0),Vector3(0.159,0.09,0.93),rim)
	if station.name != &"tide":
		_flush(station)
		return
	_ring(Vector3(0,0.39,0.478),0.241,0.044,rim)
	_pipe(Vector3(0,0.39,0.456),Vector3(0,0.39,0.493),0.202,iron)
	var hand := _flush(station)
	hand.name = "GaugeHousing"
	_box(Vector3(0,0.074,0),Vector3(0.039,0.20,0.027),rim)
	var pointer := _flush(station)
	pointer.position = Vector3(0,0.39,0.518)
	tide_pointer = pointer

func _turntable(center: Vector3) -> void:
	var root := Node3D.new()
	root.name = "RegulatorDeck"
	add_child(root,true)
	root.position = center
	for r: float in [1.74,2.12]:
		_ring(Vector3(0,0.023,0),r,0.024,bronze,false)
	_pipe(Vector3(0,.002,0),Vector3(0,.018,0),1.72,basalt,40)
	for i in 12:
		var axis := Basis(Vector3.UP,i*TAU/12)
		_box(axis.x*1.928+Vector3.UP*0.024,Vector3(0.30,0.026,0.26 if i%3==0 else 0.11),rim if i%3==0 else iron,axis)
	_flush(root)

func _follow_sand() -> void:
	if not is_instance_valid(_hero) or not _hero.is_inside_tree(): return
	var centre := _hero.global_position.snapped(Vector3(4,1,4))
	var at := Vector3(centre.x,-1.11,centre.z-4)
	if _sand_patch.global_position != at: _sand_patch.global_position = at

func _process(delta: float) -> void:
	if _sand_patch: _follow_sand()
	pressure = move_toward(pressure,1.0 if reference.visible else 0.0,delta*1.6)
	travel += delta*(0.12+pressure*0.34)
	for gear in gears:
		var rate := float(gear.get_meta("drive"))
		gear.rotation.z = travel*rate+(PI/12.0 if rate<0 else 0.0)
	for column in columns: column.scale.y = lerpf(0.19,1.0,pressure)
	if tide_pointer: tide_pointer.rotation.z = lerpf(1.12,-1.12,pressure)
	for spill in spills: spill.scale.x = lerpf(.23,1.,pressure)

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
	for side: float in [-1,1]:
		for y: float in [.29,3.13]:
			_box(Vector3(side*3.02,y,0),Vector3(1.06,.24,1.46),basalt)
	_box(Vector3(0,4.77,0),Vector3(7.15,.73,1.49),basalt)
	_box(Vector3(0,5.15,0),Vector3(7.43,.15,1.64),faience)
	_box(Vector3(0,5.25,0),Vector3(7.53,.09,1.71),limestone)
	if is_zero_approx(holder.position.x):
		_sun_disk(Vector3(0,4.76,.81),1.42)
	_flush(holder)

var basalt := _stone("454547")
var faience := _metal(Color("24494b"),.78)
var limestone := _stone("a59379")
var carnelian := _metal(Color("924e2e"),.72)

func _sun_disk(at: Vector3, radius: float) -> void:
	_pipe(at,at+Vector3.BACK*.095,.23*radius,carnelian,24)
	_ring(at+Vector3.BACK*.102,.235*radius,.036,rim)
	for side: float in [-1,1]:
		for i in 10:
			var t := i/9.
			var axis := Basis(Vector3.BACK,side*(.24+.56*t))
			var feather := at+Vector3(side*(.31+t*.93),.02+.17*t*t,.024)*radius
			_box(feather,Vector3(.087,.32-.19*t,.056)*radius,faience if i%3 else oxide,axis)
			_box(feather+axis.y*(.145-.09*t)*radius,Vector3(.105,.046,.066)*radius,rim,axis)
# Only the sands outside the perimeter carry monuments. No physics nodes.
func _perimeter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31007
	var sandstone := _stone("b18056")
	for site: Vector2 in [Vector2(-9,19),Vector2(9,19),Vector2(-9,-47),Vector2(9,-47),
			Vector2(-38,-30),Vector2(38,-5),Vector2(56,-28),Vector2(-60,-4)]:
		var base := Vector3(site.x,-1.1,site.y)
		var height := 5.3 if absf(site.x)==9 else rng.randf_range(3.8,6.7)
		_box(base,Vector3(2.26,1.48,2.26),sandstone)
		_box(base+Vector3.UP*.81,Vector3(1.86,.24,1.86),limestone)
		var shaft := CylinderMesh.new()
		shaft.radial_segments = 4
		shaft.rings = 0
		shaft.bottom_radius = .97
		shaft.top_radius = .62
		shaft.height = height
		var pose := Basis(Vector3.UP,PI/4)
		_add(shaft,Transform3D(pose,base+Vector3.UP*(.92+height*.5)),limestone)
		var tip := shaft.duplicate() as CylinderMesh
		tip.height = .98
		tip.bottom_radius = .63
		tip.top_radius = 0.
		_add(tip,Transform3D(pose,base+Vector3.UP*(1.41+height)),rim)
		for y: float in [1.12,1.33,height+.69]:
			var width := 1.42-.49*(y-.92)/height
			_box(base+Vector3.UP*y,Vector3(width,.112,width),faience)
		for i in 7:
			var h := 1.7+i*(height-1.5)/7.
			var z := .69-.247*(h-.92)/height
			_box(base+Vector3(0,h,z),Vector3(.184,.184,.026),bronze,Basis(Vector3.BACK,PI*.25))
		for i in 7:
			var a := rng.randf()*TAU
			var scale := rng.randf_range(.15,.69)
			var offset := Vector3(cos(a),0,sin(a))*rng.randf_range(1.35,2.53)
			_box(base+offset,Vector3(scale,scale*.76,scale*1.55),sandstone,Basis.from_euler(Vector3(.32,a,.24)))
	_flush(self)

# Mirrored ochre and faience relief on the sanctuary wall.
func _wedjat(side: float) -> void:
	var at := Vector3(0,3.08,.17)
	for y: float in [-.89,.89]:
		_box(at+Vector3(0,y,0),Vector3(3.26,.085,.066),bronze)
		_box(at+Vector3(0,y*.84,0),Vector3(3.26,.045,.071),faience)
	var paths := [
		[Vector2(-1.39,.24),Vector2(-.92,.32),Vector2(-.34,.55),Vector2(.34,.56),Vector2(.95,.37)],
		[Vector2(-1.34,.04),Vector2(-.86,.06),Vector2(-.36,.29),Vector2(.22,.29),Vector2(.91,.02),Vector2(.23,-.15),Vector2(-.32,-.16),Vector2(-.86,.06)],
		[Vector2(.07,-.13),Vector2(.07,-.36),Vector2(-.16,-.65)],
		[Vector2(-.35,-.14),Vector2(-.67,-.52),Vector2(-1.,-.51),Vector2(-1.13,-.32),Vector2(-.97,-.24)]
	]
	for path: Array in paths:
		for i in path.size()-1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i+1]
			_pipe(at+Vector3(side*a.x,a.y,0),at+Vector3(side*b.x,b.y,0),.057,faience)
	_pipe(at+Vector3(0,.06,0),at+Vector3(0,.06,.08),.196,faience)
	_pipe(at+Vector3(0,.06,.08),at+Vector3(0,.06,.102),.091,rim)