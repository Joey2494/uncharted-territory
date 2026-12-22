extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## E/D/I surface and engineering pass. Never rebuilds or reparents old nodes.
## New meshes are shallow equipment fittings, inside existing occupied volumes.
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
var surfaces := SURFACES.new()

func apply(level: Node3D) -> void:
	if level.has_node("SampleRoomFinish"): return
	name = "SampleRoomFinish"
	level.add_child(self)
	for id: String in ["E","D","I"]:
		var room: Node3D = level.layout.get_node(id)
		_finish_room(room,id)
		for view in room.get_node("Deck").get_children():
			if not view is MeshInstance3D: continue
			if view.material_override is ShaderMaterial:
				view.material_override.set_shader_parameter("sample_finish",1.0)
	for path: String in ["p_dial/ExposureWheelHousing","p_dial/ExposureIndexCollar","p_safe/ArchiveSafeHousing","left/BrassChainWheel","right/BrassChainWheel"]:
		var branch := level.get_node_or_null("Stations/"+path)
		if branch != null: _finish_branch(branch,"E" if path.begins_with("p_") else "D")
	_finish_branch(level.puzzles.hood.get_node("HingedSafeTrim"),"E")
	_archive(level.layout.get_node("E/ExposureArchiveArt"))
	_well(level.layout.get_node("D/CounterweightWellArt"))
	_dome(level.layout.get_node("I/InstrumentIsland/AstronomicalEngine"))

func _finish_room(room: Node3D, id: String) -> void:
	for child in room.get_children():
		if child.name in ["ExposureArchiveArt","CounterweightWellArt","DomeArt","InstrumentIsland"]:
			_finish_branch(child,id)
		elif child is StaticBody3D and child.has_node("Surface"):
			# Boundary masonry and the existing well guardrail: resources only.
			var shape := child.get_child(0) as CollisionShape3D
			if shape != null and shape.shape is BoxShape3D:
				var size: Vector3 = shape.shape.size
				if size.y <= 1.51: _finish_branch(child,id)

func _finish_branch(branch: Node3D, id: String) -> void:
	for view: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
		var previous := view.material_override as StandardMaterial3D
		if previous == null or previous.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or previous.emission_enabled: continue
		# Keep observation paper, prism glass and all clue/projection shaders.
		if "SuspendedObservationScroll" in str(view.get_path()): continue
		var kind := "stone"
		if previous.metallic > 0.25:
			kind = "iron" if previous.albedo_color.get_luminance() < 0.29 else "brass"
			if previous.albedo_color.get_luminance() > 0.52: kind = "edge"
		if id == "D" and kind == "stone": kind = "damp"
		var background_kind: String = view.get_meta("observatory_background_surface","")
		if background_kind in ["shaft","masonry","vault"] or (view.name == "Surface" and branch is StaticBody3D): kind = "masonry"
		var tint := Color("e5dfcc") if id == "E" else Color("d0dbdf") if id == "D" else Color("dce4ec")
		var finish := surfaces.material(kind,tint,previous.cull_mode == BaseMaterial3D.CULL_DISABLED)
		view.material_override = finish
		# Archive cases are the only new shadow casters. Arena/shaft remain clear.
		if id == "E" and view.get_node_or_null("ArtBody") != null:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _mat(color: Color, metal := false, emission := 0.0) -> StandardMaterial3D:
	if emission > 0 or color.a < 1: return super._mat(color,metal,emission)
	var kind := "stone"
	if metal: kind = "iron" if color.get_luminance() < 0.27 else "edge" if color == GOLD else "copper" if color == BLUE else "brass"
	return surfaces.material(kind)

func _detail(parent: Node3D, label: String) -> Node3D:
	var detail := Node3D.new()
	detail.name = label
	parent.add_child(detail)
	return detail

func _finish_detail(detail: Node3D, fade := true) -> void:
	_batch(detail)
	for view: MeshInstance3D in detail.get_children():
		view.set_meta("ignore_shutter_overlay",true)
		if fade: view.add_to_group("observatory_visual_occluders")

func _bolt(parent: Node3D, at: Vector3, axis := Vector3.UP, radius := 0.035) -> void:
	var head := CylinderMesh.new()
	head.top_radius = radius
	head.bottom_radius = radius
	head.height = radius*0.45
	head.radial_segments = 6
	var view := _mesh(parent,head,at,GOLD,true)
	view.quaternion = Quaternion(Vector3.UP,axis.normalized())

func _collar(parent: Node3D, at: Vector3, axis: Vector3, radius: float) -> void:
	var ring := _ring(parent,at,radius,0.024,BRASS)
	ring.quaternion = Quaternion(Vector3.UP,axis.normalized())

func _archive(art: Node3D) -> void:
	for i in art.cabinets.size():
		var cabinet: Node3D = art.cabinets[i]
		var fittings := _detail(cabinet,"DrawerRunnersAndWear")
		# Dark drawer rebates, worn grips and latches stay against the old face.
		for row in 5:
			var y := 0.25+row*0.34
			_box(fittings,Vector3(0,y-0.135,0.369),Vector3(1.10,0.012,0.009),DARK,true)
			_box(fittings,Vector3(-0.025,y+0.015,0.425),Vector3(0.17,0.008,0.008),GOLD,true)
			_bolt(fittings,Vector3(-0.20,y,0.38),Vector3.FORWARD,0.024)
			_bolt(fittings,Vector3(0.20,y,0.38),Vector3.FORWARD,0.024)
		# One repaired corner per bank rather than identical damage on every case.
		if i in [0,3]:
			_box(fittings,Vector3(0.54,0.15+i*0.34,0.373),Vector3(0.08,0.23,0.014),DARK,true)
			for y in [-0.07,0.07]: _bolt(fittings,Vector3(0.54,0.15+i*0.34+y,0.386),Vector3.FORWARD,0.022)
		_finish_detail(fittings)
	for i in art.exposure_units.size():
		var unit: Node3D = art.exposure_units[i]
		var detail := _detail(unit,"OpticalCarriageAndFocusingScrew")
		# Barrel saddle, focusing screw and dark bellows: optical machinery only.
		for z: float in [-0.26,0.26]:
			_rod(detail,Vector3(-0.36,0.70,z),Vector3(0.36,0.70,z),0.026,DARK)
			for x: float in [-0.31,0.31]: _bolt(detail,Vector3(x,0.623,z),Vector3.UP,0.032)
		_rod(detail,Vector3(-0.34,0.74,0.32),Vector3(0.34,0.74,0.32),0.021,GOLD)
		for n in 9:
			_collar(detail,Vector3(-0.28+n*0.055,0.74,0.32),Vector3.RIGHT,0.027)
		_box(detail,Vector3(-0.09,0.73,0.32),Vector3(0.11,0.10,0.09),DARK,true)
		# A polished barrel contact strip, not another decorative gear wheel.
		_box(detail,Vector3(0,1.104,0),Vector3(0.43,0.012,0.034),GOLD,true)
		_finish_detail(detail)
	var desk: Node3D = art.get_node("MechanicalRecordingDesk")
	var recording := _detail(desk,"RecorderBearingAndPaperFeed")
	for x: float in [-0.84,0.84]:
		for z: float in [-0.29,0.29]:
			_box(recording,Vector3(x,0.86,z),Vector3(0.20,0.07,0.13),DARK,true)
			_bolt(recording,Vector3(x+0.06,0.902,z),Vector3.UP,0.024)
	_rod(recording,Vector3(-0.63,0.86,-0.28),Vector3(0.62,0.86,-0.28),0.018,DARK)
	_box(recording,Vector3(0.48,0.845,0.22),Vector3(0.31,0.012,0.13),DARK,true)
	for n in 4: _box(recording,Vector3(0.38+n*0.035,0.854,0.22),Vector3(0.006,0.004,0.10),GOLD,true)
	# A hooded working lamp attached to the existing desk footprint.
	_rod(recording,Vector3(0.94,0.82,-0.30),Vector3(0.94,1.39,-0.30),0.028,DARK)
	_rod(recording,Vector3(0.94,1.39,-0.30),Vector3(0.60,1.47,-0.20),0.023,DARK)
	_box(recording,Vector3(0.58,1.46,-0.20),Vector3(0.34,0.065,0.23),DARK,true)
	_box(recording,Vector3(0.58,1.42,-0.20),Vector3(0.25,0.014,0.15),Color("f5d6a0"))
	_finish_detail(recording)
	_lamp(desk,"RecorderWorkLight",Vector3(0.58,1.34,-0.20),Color("f1d5ac"),0.55,3.3)
	_lamp(art,"ArchiveCoolFill",Vector3(-5.9,2.6,-2.2),Color("a9c4d0"),0.28,4.0)

func _well(art: Node3D) -> void:
	# Fixed bearings attach to the fixed beam; rotating hubs attach to pulleys.
	var bearings := _detail(art,"PulleyShaftBearings")
	for x: float in [-3.15,1.15]:
		_box(bearings,Vector3(x,4.90,-0.999),Vector3(0.46,0.34,0.035),BRASS,true)
		for dx: float in [-0.15,0.15]:
			for y: float in [4.79,5.01]: _bolt(bearings,Vector3(x+dx,y,-0.972),Vector3.FORWARD,0.038)
	for pulley: Node3D in art.pulleys:
		var x := pulley.position.x
		_rod(bearings,Vector3(x,4.50,-1.48),Vector3(x,4.50,-0.60),0.105,DARK)
		for z: float in [-1.42,-0.66]:
			_box(bearings,Vector3(x,4.74,z),Vector3(0.32,0.18,0.14),DARK,true)
			_collar(bearings,Vector3(x,4.50,z),Vector3.FORWARD,0.15)
			for side: float in [-1,1]: _bolt(bearings,Vector3(x+side*0.105,4.82,z),Vector3.UP,0.034)
		var hub := _detail(pulley,"KeyedHub")
		_rod(hub,Vector3(0,-0.16,0),Vector3(0,0.16,0),0.115,DARK)
		_collar(hub,Vector3(0,0.17,0),Vector3.UP,0.14)
		_box(hub,Vector3(0,0.18,0),Vector3(0.20,0.035,0.045),GOLD,true)
		_finish_detail(hub)
	_finish_detail(bearings)
	for item: Dictionary in art.weights:
		var weight: Node3D = item.node
		var guide := _detail(weight,"CounterweightGuideShoes")
		for x: float in [-0.43,0.43]:
			for y: float in [-0.88,0.88]:
				_box(guide,Vector3(x,y,0.53),Vector3(0.20,0.19,0.035),DARK,true)
				_bolt(guide,Vector3(x,y,0.554),Vector3.FORWARD,0.046)
			_box(guide,Vector3(x,0,0.552),Vector3(0.024,1.52,0.008),GOLD,true)
		_finish_detail(guide)
	# Discontinuous damp streaks follow shaft drainage; never cross a doorway.
	var shaft := _detail(art,"ShaftDrainAndRailWear")
	for spec in [Vector3(-2.80,-3.2,-0.68),Vector3(0.79,-6.5,-0.76),Vector3(-1.6,-9.4,-1.89)]:
		_box(shaft,spec,Vector3(0.045,2.3,0.025),BLUE,true)
	_finish_detail(shaft,false)
	_lamp(art,"PulleyMaintenanceLight",Vector3(-1.0,4.22,-2.1),Color("d6c3a0"),0.45,4.2)

func _dome(engine: Node3D) -> void:
	var drive := _detail(engine,"EquatorialAxisAndWormDrive")
	# Functional paired bearing blocks support the existing armillary pivot.
	for side: float in [-1,1]:
		var x := side*1.54
		_box(drive,Vector3(x,1.94,0),Vector3(0.24,0.27,0.36),DARK,true)
		_rod(drive,Vector3(x-side*0.18,1.96,0),Vector3(x+side*0.16,1.96,0),0.10,GOLD)
		_collar(drive,Vector3(x+side*0.17,1.96,0),Vector3.RIGHT,0.14)
		for z: float in [-0.12,0.12]: _bolt(drive,Vector3(x,2.085,z),Vector3.UP,0.034)
	# One tangent worm gear, enclosed by a service housing on the pedestal.
	_box(drive,Vector3(0,1.04,1.72),Vector3(1.20,0.28,0.26),DARK,true)
	_rod(drive,Vector3(-0.68,1.17,1.70),Vector3(0.68,1.17,1.70),0.070,DARK)
	for n in 15: _collar(drive,Vector3(-0.43+n*0.061,1.17,1.70),Vector3.RIGHT,0.085)
	for x: float in [-0.57,0.57]:
		_box(drive,Vector3(x,1.15,1.70),Vector3(0.14,0.22,0.24),BRASS,true)
		_bolt(drive,Vector3(x,1.27,1.70),Vector3.UP,0.038)
	# Segmented access plate fasteners are on the existing pedestal face.
	for i in 6:
		var angle := i*TAU/6+0.26
		var outward := Vector3(cos(angle),0,sin(angle))
		for y: float in [-0.30,0.36]: _bolt(drive,outward*2.28+Vector3.UP*y,outward,0.038)
	_finish_detail(drive)
	# A soft cool fill reveals ring planes without colouring the warning floor.
	_lamp(engine,"OculusInstrumentFill",Vector3(0,4.1,-0.3),Color("c2d1df"),0.30,4.0)

func _lamp(parent: Node3D, label: String, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.name = label
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	parent.add_child(light)
