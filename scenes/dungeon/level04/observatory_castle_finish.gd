extends "res://scenes/dungeon/level04/observatory_castle_art_base.gd"
## Final authored pass for D–L and their infrastructure. Resources and visuals
## only: no old nodes are moved, hidden, reparented, removed or rebound.
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const CORRIDORS := preload("res://scenes/dungeon/level04/observatory_castle_corridors.gd")
const ROOM_TINTS := {"D":"414e58","E":"505a60","F":"44545f","G":"49565c","H":"4b5860","I":"46545f","J":"4c5961","K":"46515e","L":"414b57"}
var scopes := {}
var _world: Node3D
var _camera: Camera3D
var _protected: Array[Material] = []

func apply(world: Node3D) -> void:
	if world.has_node("CastleArtFinish"): return
	name = "CastleArtFinish"
	_world = world
	_camera = world.get_node("Camera3D")
	world.add_child(self)
	_protected.append(world.layout.get_node("L/NightDarkroomArt")._status)
	for indicator: Dictionary in world.layout.get_node("G/MailMaintenanceArt").indicators: _protected.append(indicator.material)
	for id: String in ROOM_TINTS:
		var room: Node3D = world.layout.get_node(id)
		_reskin(room)
		for view in room.get_node("Deck").get_children():
			if view is MeshInstance3D and view.material_override is ShaderMaterial:
				view.material_override.set_shader_parameter("stone_tint",Color(ROOM_TINTS[id]))
				view.material_override.set_shader_parameter("accent_tint",Color("8e774f"))
		var scope := _scope(self,id)
		scope.global_transform = room.global_transform
		scopes[id] = scope
	# Existing station fittings belong to their moving authoritative parents.
	for container: String in ["Stations","Puzzles"]:
		for view: MeshInstance3D in world.get_node(container).find_children("*","MeshInstance3D",true,false):
			var local_room: String = world.layout.room_at(Vector3(view.global_position.x,0,view.global_position.z))
			if ROOM_TINTS.has(local_room) and view.get_meta("observatory_art_detail",false): _reskin_view(view)
	_counterweight(scopes.D)
	_archive(scopes.E)
	_refraction(scopes.F)
	_mail(scopes.G)
	_shutters(scopes.H)
	_dome(scopes.I)
	_lift(scopes.J)
	_mirrors(scopes.K)
	_darkroom(scopes.L)
	CORRIDORS.new().apply(world)

func _reskin(branch: Node3D) -> void:
	for view: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
		if view.get_parent() is StaticBody3D or view.get_meta("observatory_art_detail",false) or view.has_meta("observatory_background_surface"):
			_reskin_view(view)

func _reskin_view(view: MeshInstance3D) -> void:
	var previous := view.material_override as StandardMaterial3D
	if _camera._faded_meshes.has(view.get_instance_id()): previous = _camera._faded_meshes[view.get_instance_id()].original_material as StandardMaterial3D
	if previous == null or previous in _protected: return
	if previous.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or previous.emission_enabled: return
	var path := str(view.get_path())
	if "Scroll" in path or "Paper" in path: return
	var kind := previous.resource_name.trim_prefix("ObservatorySample_") if previous.resource_name.begins_with("ObservatorySample_") else ""
	# Original architecture used non-metallic placeholder colours for metal caps.
	if kind.is_empty() and view.get_parent() is StaticBody3D and previous.metallic < 0.25:
		var old_ink := previous.albedo_color
		kind = "brass" if old_ink.r > old_ink.g*1.07 and old_ink.b < old_ink.g*0.94 else "stone"
	if kind.is_empty():
		var ink := previous.albedo_color
		if ink.r > ink.g*1.07 and ink.b < ink.g*0.94 and previous.metallic < 0.25: return
		kind = ("iron" if ink.get_luminance() < 0.28 else "edge" if previous.roughness < 0.45 else "brass") if previous.metallic > 0.25 else "stone"
	if view.get_meta("observatory_background_surface","") in ["shaft","masonry","vault"]: kind = "masonry"
	# Large equipment skins are iron. Small brass rules, collars and worn edges
	# retain contrast instead of coating entire machines in the same gold.
	if kind in ["brass","edge"]:
		if view.mesh is BoxMesh:
			var size: Vector3 = view.mesh.size
			if maxf(size.x*size.z,maxf(size.x*size.y,size.y*size.z)) > 1.25: kind = "iron"
		elif view.mesh is CylinderMesh and view.mesh.top_radius > 0.9 and view.mesh.height < 0.2: kind = "iron"
	var tint: Color = {"stone":Color("93a1a8"),"damp":Color("8b9ca6"),"masonry":Color("7a919e"),"iron":Color("879dab"),"brass":Color("d0d0c2"),"edge":Color("e4e3d0"),"copper":Color("a5b5b1")}.get(kind,Color.WHITE)
	var material := surfaces.material(kind,tint,previous.cull_mode == BaseMaterial3D.CULL_DISABLED)
	# Match A's exact metal palette, including iron's dark cool core.
	if kind == "iron": material = _mat(DARK,true)
	elif kind == "brass": material = _mat(BRASS,true)
	elif kind == "edge": material = _mat(GOLD,true)
	view.set_meta("castle_campaign_finish",true)
	_assign(view,material)

func _assign(view: MeshInstance3D, material: Material) -> void:
	var id := view.get_instance_id()
	if not _camera._faded_meshes.has(id):
		view.material_override = material
		return
	# Updating a temporarily faded actor occluder must also update its restore
	# resource; otherwise camera recovery would bring the old pale finish back.
	var entry: Dictionary = _camera._faded_meshes[id]
	entry.original_material = material
	entry.material = material.duplicate()
	entry.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	entry.material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	entry.alpha = material.albedo_color.a
	var ink: Color = material.albedo_color
	ink.a *= 1.0-entry.fade
	entry.material.albedo_color = ink
	view.material_override = entry.material

func _counterweight(s: Node3D) -> void:
	var crown := _scope(s,"CounterweightBearingCrown")
	# The original rear piers at x=-4.3/3.2 carry the new pointed bearing rib.
	_rib(crown,Vector3(-4.3,4.95,-6.35),Vector3(3.2,4.95,-6.35),0.95,0.18,STONE)
	for x: float in [-4.3,3.2]:
		_box(crown,Vector3(x,4.68,-6.35),Vector3(0.68,0.28,0.62),DARK,true)
		_rod(crown,Vector3(x,4.75,-6.2),Vector3(-1,4.9,-1.3),0.068,DARK,true)
	# Readable load-path flanges terminate at the existing hoist beam.
	for x: float in [-3.1,1.1]:
		_box(crown,Vector3(x,4.9,-1.3),Vector3(0.24,0.55,0.74),BRASS,true)
		for z: float in [-1.57,-1.03]: _bolt(crown,Vector3(x,5.18,z))
	_finish(crown)
	var gauges := _scope(s,"VerticalLoadDatums")
	for x: float in [-4.3,3.2]:
		_box(gauges,Vector3(x,2.1,-5.98),Vector3(0.22,3.4,0.028),DARK,true)
		for n in 18: _box(gauges,Vector3(x,0.55+n*0.18,-5.95),Vector3(0.17 if n%3 == 0 else 0.08,0.012,0.012),GOLD,true)
	_lamp(gauges,Vector3(3.2,3.8,-5.90),Color("d9b780"),0.28,3.8)
	_finish(gauges)

func _archive(s: Node3D) -> void:
	var art: Node3D = _world.layout.get_node("E/ExposureArchiveArt")
	_assign(_world.puzzles.hood,_mat(DARK,true))
	_world.puzzles.hood.set_meta("castle_campaign_finish",true)
	for view in _world.get_node("Stations/p_dial").get_children():
		if view is MeshInstance3D and view.mesh is CylinderMesh:
			_assign(view,_mat(BRASS,true))
			view.set_meta("castle_campaign_finish",true)
	# Small blind lancets belong to the case bank, not another room-wide arch.
	for cabinet: Node3D in art.cabinets:
		var cap := _scope(cabinet,"ArchiveCaseLancet")
		_rib(cap,Vector3(-0.57,2.08,0),Vector3(0.57,2.08,0),0.64,0.065,STONE)
		_rod(cap,Vector3(0,2.08,0.03),Vector3(0,2.65,0.03),0.020,BRASS)
		_finish(cap)
	var retable := _scope(s,"ObservationRegisterRetable",Vector3(0,0,-7))
	for x: float in [-0.90,0.90]:
		_box(retable,Vector3(x,1.68,0),Vector3(0.22,3.36,0.28),STONE)
		_box(retable,Vector3(x,2.95,0.1),Vector3(0.08,0.56,0.035),BRASS,true)
	_rib(retable,Vector3(-0.9,3.36,0),Vector3(0.9,3.36,0),0.65,0.11,STONE)
	_lamp(retable,Vector3(-0.9,2.1,0.16),Color("d7bb85"),0.20,3.3)
	_lamp(retable,Vector3(0.9,2.1,0.16),Color("d7bb85"),0.20,3.3)
	_finish(retable)
	# Two wide floor bays organise the three original exposure machines.
	var floor := _scope(s,"ArchiveWorkingBays")
	for z: float in [-3.6,4.35]: _box(floor,Vector3(-5.8,0.021,z),Vector3(2.45,0.010,0.022),BRASS,true)
	_box(floor,Vector3(-4.65,0.021,0.3),Vector3(0.018,0.010,7.9),BRASS,true)
	_finish(floor)

func _refraction(s: Node3D) -> void:
	var cage: StaticBody3D = _world.combat._cage
	_reskin(cage)
	_assign(cage.get_node("Surface"),_mat(DARK,true))
	var suspension := _scope(cage,"CageLiftingStraps")
	for side: float in [-1,1]:
		_box(suspension,Vector3(0,side*0.70,0),Vector3(1.80,0.08,1.57),DARK,true)
		for x: float in [-0.74,0.74]: _bolt(suspension,Vector3(x,side*0.70,0.80),Vector3.BACK,0.045)
	_finish(suspension)
	var optics := _scope(s,"TwinRefractorBearingFrames")
	# Rise only from the two existing 1.35m equipment pedestals.
	for spec in [[-6.5,0.25],[6.6,0.10]]:
		var head := _scope(optics,"CollimatorYoke",Vector3(spec[0],0,spec[1]))
		for x: float in [-0.48,0.48]:
			_box(head,Vector3(x,2.03,0),Vector3(0.14,0.79,0.16),DARK,true)
			_box(head,Vector3(x,1.75,0),Vector3(0.23,0.10,0.24),BRASS,true)
		_rib(head,Vector3(-0.48,2.4,0),Vector3(0.48,2.4,0),0.5,0.065,STONE)
		_finish(head)
	var sub := _scope(s,"CrossedUnderdeckRibs")
	# Lower stone ribs reveal the bridge's actual load paths through its glass.
	for z: float in [-4.0,3.7]:
		for side: float in [-1,1]:
			_rib(sub,Vector3(side*3.8,-2.2,z),Vector3(side*9.6,-2.2,z),0.95,0.16,STONE.darkened(0.20))
	_finish(sub)

func _mail(s: Node3D) -> void:
	var art: Node3D = _world.layout.get_node("G/MailMaintenanceArt")
	for gantry: Node3D in art.find_children("TransportGantry*","Node3D",true,false):
		var knees := _scope(gantry,"FreightGantryKnees")
		for side: float in [-1,1]:
			_rib(knees,Vector3(side*2.8,2.45,0),Vector3(side*1.55,3.63,0),0.18,0.07,STONE)
			_box(knees,Vector3(side*2.8,0.6,0),Vector3(0.20,0.63,0.22),DARK,true)
		_finish(knees)
	var drive := art.get_node("StoneMaintenanceDais") as Node3D
	var back := _scope(drive,"RailDriveStonePediment")
	_rib(back,Vector3(-0.89,1.8,-0.35),Vector3(0.89,1.8,-0.35),0.78,0.11,STONE)
	for x: float in [-0.89,0.89]: _box(back,Vector3(x,1.48,-0.35),Vector3(0.16,0.62,0.25),STONE)
	_finish(back)
	var cross := _scope(s,"MailSwitchInspectionMarks")
	for side: float in [-1,1]: _box(cross,Vector3(side*1.18,0.023,-0.2),Vector3(0.022,0.012,9.4),BRASS,true)
	_lamp(cross,Vector3(-4.4,2.15,-4.2),Color("d7bb85"),0.26,4.0)
	_finish(cross)

func _shutters(s: Node3D) -> void:
	var art: Node3D = _world.layout.get_node("H/ShutterTestArt")
	var rig: Node3D = art.get_node("BrassLouverRig")
	var crown := _scope(rig,"LouverDriveStoneCrown")
	# Frame the seven authoritative moving blades; no detail is attached across them.
	_rib(crown,Vector3(-3.25,5.03,0),Vector3(3.25,5.03,0),1.14,0.17,STONE)
	for side: float in [-1,1]:
		_box(crown,Vector3(side*3.25,3.2,0),Vector3(0.18,1.8,0.28),DARK,true)
		_rod(crown,Vector3(side*3.25,2.25,0.32),Vector3(side*3.25,4.94,0.32),0.025,BRASS)
		_lamp(crown,Vector3(side*3.25,2.15,0.42),Color("d9b780"),0.25,3.7)
	_finish(crown)
	var rim := _scope(s,"TrialTurntableSector")
	_sector(rim,Vector3(0,0.020,-0.4),2.45,2.70,0.2,2.45,DARK)
	_sector(rim,Vector3(0,0.020,-0.4),2.45,2.70,PI+0.2,PI+2.45,DARK)
	_finish(rim,_world.combat._sweeps.H.effect)

func _dome(s: Node3D) -> void:
	var island: Node3D = _world.layout.get_node("I/InstrumentIsland")
	var bearings := _scope(island,"EquatorialStoneFork")
	# The massive fork sits within the original 2.3m blocking island.
	for side: float in [-1,1]:
		_box(bearings,Vector3(side*1.87,1.35,0),Vector3(0.36,0.80,0.46),STONE)
		_rod(bearings,Vector3(side*1.87,1.65,-0.32),Vector3(side*1.87,1.65,0.32),0.19,BRASS)
		_ring(bearings,Vector3(side*1.87,1.65,0.34),0.23,0.038,GOLD).rotation.x = PI/2
		_rib(bearings,Vector3(side*2.05,0.85,0),Vector3(side*0.75,1.95,0),0.28,0.10,STONE)
	_finish(bearings)
	# Gothic ribs are woven into the existing rear half-dome, without filling its oculus.
	var vault := _scope(s,"OpenCelestialVaultTracery")
	var dome: Node3D = _world.layout.get_node("I/DomeArt")
	for index in [1,3,5,7]:
		var angle: float = PI+index*PI/8
		for n in 6:
			var a: Vector3 = dome._dome_point(angle,n*0.19)
			var b: Vector3 = dome._dome_point(angle,(n+1)*0.19)
			_rod(vault,a,b,0.12,STONE,true).material_override = _mat(STONE)
	_finish(vault)
	for body in _world.layout.get_node("I").get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D or not collision.shape.size.is_equal_approx(Vector3(1.4,1.64,1.35)): continue
		var facing := _scope(body,"InstrumentButtressFacing")
		_box(facing,Vector3(0,0,0.684),Vector3(1.08,1.30,0.016),DARK,true)
		_rib(facing,Vector3(-0.47,0.08,0.70),Vector3(0.47,0.08,0.70),0.46,0.035,BRASS,true)
		for x: float in [-0.47,0.47]: _rod(facing,Vector3(x,-0.56,0.70),Vector3(x,0.08,0.70),0.025,BRASS)
		_finish(facing)
	var datum := _scope(s,"DomeMeridianThreshold")
	for x: float in [-0.10,0.10]: _box(datum,Vector3(x,0.023,5.7),Vector3(0.015,0.010,4.8),BRASS,true)
	_finish(datum,_world.combat._sweeps.I.effect)

func _lift(s: Node3D) -> void:
	for view: MeshInstance3D in _world.layout.get_node("J").find_children("*","MeshInstance3D",true,false):
		if view.global_position.y > 0.2 or (not view.mesh is CylinderMesh and not view.mesh is TorusMesh): continue
		view.set_meta("castle_campaign_finish",true)
		_assign(view,_mat(DARK if view.mesh is CylinderMesh else GOLD,true))
	var portal := _scope(s,"NorthernLiftHeadframe",Vector3(0,0,-5))
	# Rear supports stay inside the old north rail footprint. The exit pad stays flat.
	for side: float in [-1,1]:
		_box(portal,Vector3(side*2.7,1.45,0),Vector3(0.64,2.9,0.28),STONE)
		_box(portal,Vector3(side*2.7,1.4,0.1),Vector3(0.10,2.4,0.03),DARK,true)
	_rib(portal,Vector3(-2.7,2.90,0),Vector3(2.7,2.90,0),1.55,0.22,STONE)
	_box(portal,Vector3(0,3.05,0),Vector3(5.4,0.18,0.28),DARK,true)
	for x: float in [-0.70,0.70]:
		_ring(portal,Vector3(x,3.5,0),0.37,0.065,BRASS).rotation.x = PI/2
		_rod(portal,Vector3(x,3.05,0),Vector3(x,3.86,0),0.022,DARK)
		_lamp(portal,Vector3(x*3.86,1.9,0.16),Color("d7bb85"),0.25,3.8)
	_finish(portal)
	var deck := _scope(s,"LiftDeckMechanics")
	var deck_iron := surfaces.material("iron",Color("d4dadd"))
	for n in 16:
		_sector(deck,Vector3(0,0.085,-1),2.02,2.53,n*TAU/16+0.012,(n+1)*TAU/16-0.012,DARK)
		deck.get_child(deck.get_child_count()-1).material_override = deck_iron
		var angle := (n+0.5)*TAU/16
		_bolt(deck,Vector3(sin(angle)*2.36,0.103,-1-cos(angle)*2.36),Vector3.UP,0.03)
	for z: float in [-3.0,-2.2,-1.4,-0.6]:
		_box(deck,Vector3(0,0.11,z),Vector3(3.65,0.012,0.024),BRASS,true)
	for x: float in [-2.1,2.1]:
		_box(deck,Vector3(x,0.022,-1.8),Vector3(0.07,0.015,4.6),DARK,true)
		for z: float in [-3.6,0.0]:
			_box(deck,Vector3(x,0.036,z),Vector3(0.20,0.014,0.26),BRASS,true)
	_finish(deck)

func _mirrors(s: Node3D) -> void:
	for head: Node3D in _world.puzzles.heads:
		for view in head.get_children():
			if view is MeshInstance3D and view.mesh is BoxMesh and view.mesh.size.is_equal_approx(Vector3(1.2,0.85,0.16)):
				_assign(view,_mat(DARK,true))
				view.set_meta("castle_campaign_finish",true)
	var art: Node3D = _world.layout.get_node("K/MirrorRoomArt")
	var antique: Node3D = art.get_node("BrokenAntiqueMirror")
	var mantle := _scope(antique,"AntiqueMirrorStoneRetable")
	# Fit the original tilted mirror and plinth rather than adding a second mirror.
	for side: float in [-1,1]:
		_box(mantle,Vector3(side*1.94,-0.55,-0.04),Vector3(0.18,2.55,0.18),STONE)
		_rib(mantle,Vector3(side*1.94,0.70,-0.04),Vector3(side*1.13,1.85,-0.04),0.18,0.09,STONE)
	_rib(mantle,Vector3(-1.94,0.72,-0.05),Vector3(1.94,0.72,-0.05),1.95,0.12,STONE)
	_finish(mantle)
	var record := _scope(s,"MirrorOpticalSurveyLine")
	# Short inlays follow, but never replace, the live mirror ray source/receiver.
	for z: float in [-2.6,2.35]:
		_box(record,Vector3(-4.45,0.021,z),Vector3(3.9,0.010,0.018),BRASS,true)
	_lamp(record,Vector3(5.05,0.9,-6.05),Color("a7bdcb"),0.24,3.5)
	_finish(record)

func _darkroom(s: Node3D) -> void:
	var art: Node3D = _world.layout.get_node("L/NightDarkroomArt")
	# A damp stone service arcade follows the three existing east-side film cases.
	var bank := _scope(s,"DarkroomServiceArcade")
	for cabinet: Node3D in art.find_children("MechanicalFilmCabinet*","Node3D",true,false):
		var head := _scope(cabinet,"FilmCaseStoneCoping")
		_rib(head,Vector3(-0.64,2.14,0),Vector3(0.64,2.14,0),0.44,0.08,STONE)
		_finish(head)
	# Amber-red hood lamps mark the rinse/print side, preserving original status lamps.
	_lamp(bank,Vector3(7.11,1.35,1.0),Color("d49b78"),0.20,3.3)
	_finish(bank)
	var sink: Node3D = art.get_node("StoneRinseBench")
	var pipe := _scope(sink,"RinseBenchServiceBack")
	for side: float in [-1,1]:
		_rod(pipe,Vector3(side*0.73,0.62,-0.43),Vector3(side*0.73,1.58,-0.43),0.028,DARK)
	_rib(pipe,Vector3(-0.73,1.58,-0.43),Vector3(0.73,1.58,-0.43),0.36,0.055,STONE)
	_rod(pipe,Vector3(-0.73,1.02,-0.43),Vector3(0.73,1.02,-0.43),0.024,BRASS)
	_finish(pipe)
	var table: Node3D = _world.get_node("Stations/p_lightbox")
	var carriage := _scope(table,"PlateRegistrationCarriage")
	for z: float in [-0.32,0,0.32]:
		_rod(carriage,Vector3(-0.88,0.887,z),Vector3(0.88,0.887,z),0.015,DARK)
		for x: float in [-0.88,0.88]:
			_box(carriage,Vector3(x,0.88,z),Vector3(0.08,0.10,0.14),BRASS,true)
	_finish(carriage)
	var contact := _scope(s,"DarkroomProcessBays")
	for z: float in [-0.5,3.0]: _box(contact,Vector3(1.6,0.022,z),Vector3(5.7,0.010,0.018),BRASS,true)
	_finish(contact)
