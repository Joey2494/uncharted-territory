extends "res://scenes/dungeon/level04/observatory_castle_art_base.gd"
## Sixteen actual paths, with functional details fitted to their existing rails.
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const ROLES := {
	"AB":"freight_approach","BC":"graduation_approach","CE":"exposure_datum",
	"EF":"optical_crossbridge","FH":"power_trial_feed","HI":"celestial_procession",
	"IJ":"lift_approach","CD":"counterweight_service","EK":"mirror_alignment",
	"FG":"mail_switch","HL":"darkroom_service","CF":"collimation_datum",
	"DF":"cage_return","GE":"record_delivery","EH":"calibration_trial_feed","LI":"developed_plate_route"
}
var scopes := {}

func apply(world: Node3D) -> void:
	if world.has_node("CastleCorridorArt"): return
	name = "CastleCorridorArt"
	world.add_child(self)
	for link: String in PLAN.LINKS:
		var bridge: Node3D = world.layout.get_node(link)
		var scope := _scope(self,link)
		scope.set_meta("corridor_role",ROLES[link])
		scopes[link] = scope
		_palette(world,bridge)
		var path := PLAN.bridge_path(link[0],link[1])
		match link:
			"AB":
				_tracks(scope,path,0.78)
				_floor_clamps(scope,path,3)
			"BC":
				_meridian(scope,path)
				_ticks(scope,path,0.22)
			"CE":
				_meridian(scope,path)
				_corner_prism(scope,path[1],path[1].direction_to(path[2]))
			"EF":
				_underbridge(scope,path,0)
				_ticks(scope,path,0.14)
			"FH":
				_side_conduit(scope,path,-1)
				_corner_dial(scope,path[1])
			"HI":
				_meridian(scope,path)
				_underbridge(scope,path,1)
				_floor_clamps(scope,path,2)
			"IJ":
				_tracks(scope,path,1.35)
				_floor_clamps(scope,path,4)
			"CD":
				_side_conduit(scope,path,1)
				_ticks(scope,path,0.28)
			"EK":
				_meridian(scope,path)
				_ticks(scope,path,0.18)
			"FG":
				_tracks(scope,path,0.69)
				_corner_dial(scope,path[1])
			"HL":
				_side_conduit(scope,path,-1)
				_floor_clamps(scope,path,2)
			"CF":
				_meridian(scope,path)
				_corner_prism(scope,path[1],path[1].direction_to(path[2]))
			"DF":
				_tracks(scope,path,0.86)
				_underbridge(scope,path,0)
			"GE":
				_tracks(scope,path,0.55)
				_corner_dial(scope,path[1])
			"EH":
				_side_conduit(scope,path,1)
				_corner_prism(scope,path[1],path[1].direction_to(path[2]))
			"LI":
				_meridian(scope,path)
				_underbridge(scope,path,1)
				_corner_dial(scope,path[1])
		_finish(scope)
		_rail_fixture(bridge,link)

func _rail_fixture(bridge: Node3D, link: String) -> void:
	# One functional fitting on an EXISTING long rail makes the corridor's
	# purpose readable above its parapet. Its X/Z footprint stays in that rail.
	var rail: StaticBody3D
	var longest := 0.0
	for body in bridge.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var collision := body.get_child(0) as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D: continue
		var size: Vector3 = collision.shape.size
		if not is_equal_approx(size.x,0.30) or not is_equal_approx(size.y,1.5): continue
		if size.z > longest:
			rail = body
			longest = size.z
	if rail == null or longest < 1.2: return
	var fixture := _scope(rail,"CastleRouteFitting_"+link)
	fixture.set_meta("corridor_role",ROLES[link])
	_box(fixture,Vector3(0,0.76,0),Vector3(0.26,0.08,0.62),DARK,true)
	match link:
		"BC","CE","CF","EK","LI":
			for z: float in [-0.17,0.17]: _box(fixture,Vector3(0,0.90,z),Vector3(0.16,0.22,0.07),BRASS,true)
			_rod(fixture,Vector3(0,1.04,-0.28),Vector3(0,1.04,0.28),0.064,DARK)
			for z: float in [-0.27,0.27]: _ring(fixture,Vector3(0,1.04,z),0.072,0.012,GOLD).rotation.x = PI/2
		"CD","DF","FH","EH":
			_box(fixture,Vector3(0,1.03,0),Vector3(0.17,0.47,0.24),STONE)
			_ring(fixture,Vector3(0.10,1.13,0),0.17,0.024,BRASS).rotation.z = PI/2
			_rod(fixture,Vector3(0.13,1.03,-0.07),Vector3(0.13,1.23,0.07),0.010,GOLD)
		"FG","GE":
			_box(fixture,Vector3(0,0.99,0),Vector3(0.22,0.38,0.40),DARK,true)
			_sector(fixture,Vector3(0,1.19,0),0.06,0.13,-PI/2,PI/2,BRASS)
			_rod(fixture,Vector3(0,1.20,-0.18),Vector3(0,1.20,0.18),0.015,GOLD)
		"HL":
			_box(fixture,Vector3(0,1.00,0),Vector3(0.20,0.40,0.26),DARK,true)
			_box(fixture,Vector3(0,1.23,0),Vector3(0.27,0.10,0.32),STONE)
			_box(fixture,Vector3(0,1.01,0.14),Vector3(0.11,0.24,0.012),Color("d49b78")).material_override = _mat(Color("d49b78"),false,0.16)
		_:
			_box(fixture,Vector3(0,0.94,0),Vector3(0.22,0.28,0.44),STONE)
			for z: float in [-0.15,0.15]:
				_box(fixture,Vector3(0,1.10,z),Vector3(0.24,0.04,0.07),BRASS,true)
				_bolt(fixture,Vector3(0,1.13,z))
	_finish(fixture)

func _palette(world: Node3D, bridge: Node3D) -> void:
	var camera: Camera3D = world.get_node("Camera3D")
	for view: MeshInstance3D in bridge.find_children("*","MeshInstance3D",true,false):
		if view.get_parent().name == "Deck": continue
		if not view.get_meta("observatory_art_detail",false) and view.name != "Surface": continue
		var previous := view.material_override as StandardMaterial3D
		if camera._faded_meshes.has(view.get_instance_id()): previous = camera._faded_meshes[view.get_instance_id()].original_material as StandardMaterial3D
		if previous == null or previous.emission_enabled or previous.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
		var kind := previous.resource_name.trim_prefix("ObservatorySample_")
		var material := surfaces.material("masonry",Color("7a919e"))
		if kind in ["iron","brass","edge"] or previous.metallic > 0.25:
			# Most railing structure is iron; reserve brass for worn handrails.
			material = _mat(GOLD if view.position.y > 0.65 else DARK,true)
		view.set_meta("castle_campaign_finish",true)
		var finish := world.get_node("UnifiedRuinsArt")
		if finish.has_method("_assign"): finish._assign(view,material)
		else: view.material_override = material

func _p(point: Vector2, height := 0.025) -> Vector3:
	return Vector3(point.x,height,point.y)

func _tracks(s: Node3D, path: PackedVector2Array, half_width: float) -> void:
	for n in range(path.size()-1):
		var normal := path[n].direction_to(path[n+1]).orthogonal()
		for side: float in [-1,1]:
			_rod(s,_p(path[n]+normal*side*half_width),_p(path[n+1]+normal*side*half_width),0.013,BRASS)

func _meridian(s: Node3D, path: PackedVector2Array) -> void:
	_tracks(s,path,0.09)

func _floor_clamps(s: Node3D, path: PackedVector2Array, count: int) -> void:
	var a := path[0]
	var b := path[1]
	var axis := a.direction_to(b)
	for n in count:
		var at := a.lerp(b,(n+1.0)/(count+1.0))
		for side: float in [-1,1]:
			var view := _box(s,_p(at+axis.orthogonal()*side*1.68,0.021),Vector3(0.30,0.012,0.16),DARK,true)
			view.rotation.y = -axis.angle()
			_bolt(s,view.position+Vector3.UP*0.013,Vector3.UP,0.027)

func _ticks(s: Node3D, path: PackedVector2Array, size: float) -> void:
	var a := path[0]
	var b := path[1]
	var axis := a.direction_to(b)
	var count := maxi(3,ceili(a.distance_to(b)/1.7))
	for n in range(1,count):
		var at := a.lerp(b,n/float(count))+axis.orthogonal()*1.7
		_box(s,_p(at),Vector3(size if n%3 == 0 else size*0.5,0.010,0.022),BRASS,true).rotation.y = -axis.angle()

func _side_conduit(s: Node3D, path: PackedVector2Array, side: float) -> void:
	for n in range(path.size()-1):
		var axis := path[n].direction_to(path[n+1])
		var normal := axis.orthogonal()
		# Keep pipe centres within the old low-rail body's X/Z envelope.
		var a := path[n]+normal*side*2.49
		var b := path[n+1]+normal*side*2.49
		# Rails stop at the interior elbow; do not carry an elevated pipe across
		# the neighbouring segment's walkable corner.
		if n > 0: a += axis*2.7
		if n < path.size()-2: b -= axis*2.7
		if (b-a).dot(axis) < 0.4: continue
		for y: float in [0.52,0.76]: _rod(s,_p(a,y),_p(b,y),0.025,DARK)
		var count := maxi(2,ceili(a.distance_to(b)/5))
		for i in range(1,count):
			var at := a.lerp(b,i/float(count))
			var strap := _box(s,_p(at,0.65),Vector3(0.07,0.35,0.14),BRASS,true)
			strap.rotation.y = -axis.angle()

func _corner_prism(s: Node3D, at: Vector2, axis: Vector2) -> void:
	# Glass stays flush at the optical bend, never a new pedestal in the junction.
	var plaque := _scope(s,"FlushOpticalBend",_p(at,0.027))
	var prism := PrismMesh.new()
	prism.size = Vector3(0.34,0.018,0.46)
	_mesh(plaque,prism,Vector3.ZERO,DARK,true).rotation.y = -axis.angle()
	_ring(plaque,Vector3.ZERO,0.34,0.015,BRASS)
	_rod(plaque,Vector3(-0.25,0.012,0),Vector3(0.25,0.012,0),0.008,GOLD)

func _corner_dial(s: Node3D, at: Vector2) -> void:
	_ring(s,_p(at),0.50,0.024,DARK)
	_sector(s,_p(at,0.023),0.38,0.46,-PI/3,PI/3,BRASS)
	for n in 5:
		var angle := -PI/3+n*PI/6
		_box(s,_p(at+Vector2(sin(angle),-cos(angle))*0.42,0.033),Vector3(0.014,0.008,0.065),GOLD,true).rotation.y = -angle

func _underbridge(s: Node3D, path: PackedVector2Array, segment: int) -> void:
	segment = mini(segment,path.size()-2)
	var a := path[segment]
	var b := path[segment+1]
	if a.distance_to(b) < 5: return
	var axis := a.direction_to(b)
	# Sub-deck support can be seen at the sides and through F glass paths.
	for side: float in [-1,1]:
		var start := _p(a+axis.orthogonal()*side*2.42,-1.8)
		var end := _p(b+axis.orthogonal()*side*2.42,-1.8)
		_rib(s,start,end,1.0,0.16,STONE.darkened(0.15))
