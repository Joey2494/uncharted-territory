extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Decorative fittings only. No collision, interaction, or per-frame code.
const AZURE := Color("75aeec")
const AMBER := Color("ffc17b")
const SLATE := Color("354453")

func build(level: Node3D) -> void:
	name = "MeridianDetails"
	level.add_child(self)
	var court := _scope(Vector3(0,-2.50,-74),"CourtSundial")
	_sundial(court)
	for side: float in [-1,1]:
		var arrival := _scope(level.layout.room_center("A")+Vector3(7.53*side,0,-1.23),"TransitGallery")
		arrival.rotation.y = -side*0.44
		_arcade(arrival,1.52,side,true)
		var wing := _scope(level.layout.room_center("C")+Vector3(5.64*side,0,-7.57),"IndexArcade")
		_arcade(wing,1.86,side,false)
		var vault := _scope(level.layout.room_center("I")+Vector3(9.65*side,0,-12.81),"CelestialVault")
		vault.rotation.y = -side*0.61
		_arcade(vault,2.42,side,false)
	_optics(level)
	var dome := _scope(level.layout.room_center("I"),"DomeMeridian")
	_dome(dome)
	# Keep the scale bands in the same camera fade group as the solid island.
	var collar := Node3D.new()
	collar.name = "EquatorialScale"
	level.layout.get_node("I/InstrumentIsland").add_child(collar)
	for y: float in [-0.69,0.53]:
		_ring(collar,Vector3.UP*y,2.31,0.054,BRASS)
	for i in 48:
		var angle := i*TAU/48
		var outward := Vector3(sin(angle),0,cos(angle))
		var major := i%4==0
		var mark := _box(collar,outward*2.34+Vector3.DOWN*0.29,Vector3(0.058,0.38 if major else 0.16,0.042),GOLD if major else DARK,true)
		mark.rotation.y = angle
	_batch(collar)
	for point in [Vector3(-5.8,0.84,-3.8),Vector3(5.8,0.84,-4.1)]:
		_light(dome,point,AZURE,1.64,2.15)
	var lift := _scope(level.layout.room_center("J"),"LiftEnclosure")
	_lift(lift)
	var hall := _scope(level.layout.room_center("C"),"IndexMeridian")
	_chart(hall,Vector3(0,0.041,-0.75),3.70,0.32,0.97)
	_chart(hall,Vector3(0,0.041,-0.75),3.62,3.28,1.16)
	_light(hall,Vector3(0,2.85,-5.78),AZURE,2.0,5.6)
	for side: float in [-1,1]:
		_light(hall,Vector3(side*3.13,2.1,-5.89),AMBER,1.85,4.2)
		_light(self,level.layout.room_center("A")+Vector3(side*4.34,1.85,-2.64),AMBER,2.2,5.0)
	_light(self,Vector3(0,3.4,-4.05),AZURE,1.6,4.3)
	_batch(hall)
	# Local pools for workstations. Keep the live signal bulbs independent.
	for data in [["B",4,1],["E",-5.9,0],["F",-6,4],["G",0,-3],["K",0,-4],["L",4,2],["D",-4,0],["H",3,5.5]]:
		_light(self,level.layout.room_center(data[0])+Vector3(data[1],2.45,data[2]),AMBER,1.18,5.3)

func _scope(at: Vector3,label: String) -> Node3D:
	var part := Node3D.new()
	part.name = label
	add_child(part)
	part.position = at
	return part

func _light(parent: Node3D,at: Vector3,ink: Color,energy: float,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = ink
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.42
	lamp.light_specular = 0.18
	parent.add_child(lamp)

func _star(parent: Node3D,at: Vector3,r: float) -> void:
	var lens := SphereMesh.new()
	lens.radius = r
	lens.height = r*1.6
	lens.radial_segments = 10
	lens.rings = 4
	_mesh(parent,lens,at,AZURE,false,0.82)

func _chart(parent: Node3D,origin: Vector3,r: float,start: float,arc: float) -> void:
	var last := Vector3.ZERO
	for i in 7:
		var angle := start+arc*i/6
		var distance := r+0.21*sin(2.6*i+start*5.7)
		var p := origin+Vector3(cos(angle),0,sin(angle))*distance
		if i>0: _rod(parent,last,p,0.015,Color("739abb"))
		_star(parent,p,0.081 if i%3==0 else 0.049)
		if i%3==0: _ring(parent,p,0.128,0.014,BRASS)
		last = p

func _sundial(parent: Node3D) -> void:
	# The style and its open triangular truss stay entirely below the EF deck.
	var toe := Vector3(0.0,0.10,0.0)
	var peak := Vector3(3.24,2.12,3.70)
	var heel := Vector3(3.24,0.10,3.70)
	for p in [toe,heel]:
		_ring(parent,p,0.52,0.09,BRASS)
		_rod(parent,p-Vector3.UP*0.1,p+Vector3.UP*0.16,0.41,SLATE)
	_rod(parent,toe,heel,0.17,BRASS)
	_rod(parent,heel,peak,0.14,BRASS)
	_rod(parent,toe,peak,0.135,GOLD)
	var normal := Vector3(-peak.z,0,peak.x).normalized()
	for side: float in [-1,1]:
		var offset := normal*side*0.32
		_rod(parent,heel+offset,peak,0.082,BRASS)
		_rod(parent,toe,heel+offset,0.075,BRASS)
	_rod(parent,heel+Vector3.UP*0.23,toe.lerp(peak,0.56),0.07,SLATE)
	for i in range(1,6):
		var t := i/6.0
		_rod(parent,toe.lerp(heel,t),toe.lerp(peak,t),0.038,BRASS)
	_ring(parent,peak,0.34,0.052,GOLD).rotation.x = PI/2
	_star(parent,peak,0.15)
	for i in 12:
		var angle := i*TAU/12
		var dir := Vector3(sin(angle),0,cos(angle))
		var hub := dir*5.64+Vector3.UP*0.065
		_ring(parent,hub,0.30,0.037,BRASS)
		_star(parent,hub,0.099)
		for offset: float in [-0.08,0.08]:
			_rod(parent,dir.rotated(Vector3.UP,offset)*4.5+Vector3.UP*0.046,hub,0.026,GOLD)
	for i in 4: _chart(parent,Vector3.UP*0.055,3.42,i*PI/2+0.08,1.19)
	_light(parent,peak+Vector3.UP*0.24,AZURE,2.0,5.4)
	_batch(parent)

func _dome(parent: Node3D) -> void:
	for index in [1,2,3,5,6,7]:
		var angle: float = PI+index*PI/8
		var foot := Vector3(cos(angle)*10.85,0,sin(angle)*8.65)
		if index==3: foot.x-=0.65
		for y: float in [0.18,2.18]:
			_box(parent,foot+Vector3.UP*y,Vector3(0.71,0.23,0.75),SLATE)
			_box(parent,foot+Vector3.UP*(y+0.125),Vector3(0.72,0.037,0.76),BRASS,true)
		_box(parent,foot+Vector3(0,1.24,0.35),Vector3(0.20,1.47,0.04),SLATE)
		_box(parent,foot+Vector3(0,1.24,0.38),Vector3(0.04,1.38,0.02),GOLD,true)
		if index in [2,6]:
			_star(parent,foot+Vector3(0,1.74,0.43),0.12)
			_light(parent,foot+Vector3(0,1.75,0.9),AZURE,2.35,5.1)
	for i in 4: _chart(parent,Vector3.UP*0.044,4.48,0.18+i*PI/2,1.05)
	_light(parent,Vector3(0,3.17,0),AZURE,2.72,6.3)
	_batch(parent)

func _lift(parent: Node3D) -> void:
	# Leave the central shutter free to travel and the ignition lamp initially off.
	for side: float in [-1,1]:
		var x := side*1.56
		_box(parent,Vector3(x,1.27,-4.19),Vector3(0.34,2.48,0.31),SLATE)
		for y: float in [0.28,2.34]:
			_box(parent,Vector3(x,y,-4.19),Vector3(0.49,0.24,0.45),STONE)
			_box(parent,Vector3(x,y+0.14,-4.19),Vector3(0.51,0.047,0.46),BRASS,true)
		_rod(parent,Vector3(x,0.41,-4.01),Vector3(x,2.25,-4.01),0.045,GOLD)
		_light(parent,Vector3(side*2.8,2.1,-3.78),AMBER,1.44,4.3)
	for i in 20:
		var a := PI*i/20
		var b := PI*(i+1)/20
		var c := Vector3(0,1.43,-4.12)
		_rod(parent,c+Vector3(cos(a),sin(a),0)*1.52,c+Vector3(cos(b),sin(b),0)*1.52,0.079,BRASS)
		if i%4==2: _star(parent,c+Vector3(cos(a),sin(a),0)*1.52,0.07)
	_chart(parent,Vector3.UP*0.05,3.21,0.27,1.04)
	_chart(parent,Vector3.UP*0.05,3.21,1.83,1.08)
	_batch(parent)

# All gallery masonry is outside the deck outline. The central sight line stays open.
func _arcade(parent: Node3D,r: float,side: float,transit: bool) -> void:
	var spring := 2.26
	var limestone := Color("81898a")
	for sign_x: float in [-1,1]:
		var foot := Vector3(sign_x*r,0,0)
		_box(parent,foot+Vector3.DOWN*2.1,Vector3(0.93,4.2,1.04),SLATE)
		_box(parent,foot+Vector3.UP*1.1,Vector3(0.61,2.2,0.66),STONE)
		for j in 3:
			var width := 1.07+0.14*j
			var ink := Color("2b3846").lerp(Color("0c172a"),j*0.48)
			_box(parent,foot+Vector3.DOWN*(6.2+4*j),Vector3(width,4.02,width),ink)
		for y: float in [-3.8,-1.52,0.08,2.14]:
			_box(parent,foot+Vector3.UP*y,Vector3(1.09,0.28,1.12) if y<0 else Vector3(0.91,0.28,0.9),limestone)
			_box(parent,foot+Vector3.UP*(y+0.16),Vector3(0.87,0.056,0.86),BRASS,true)
		for dx: float in [-0.19,0,0.19]:
			_box(parent,foot+Vector3(dx,1.16,0.34),Vector3(0.065,1.61,0.044),SLATE)
		var lamp := foot+Vector3(0,1.56,0.49)
		_rod(parent,lamp-Vector3.UP*0.31,lamp+Vector3.UP*0.31,0.134,BRASS)
		var glass := CylinderMesh.new()
		glass.top_radius = 0.106
		glass.bottom_radius = 0.106
		glass.height = 0.42
		_mesh(parent,glass,lamp+Vector3.BACK*0.074,AMBER,false,0.85)
		_light(parent,lamp+Vector3.BACK*0.28,AMBER,1.78,3.28)
	var center := Vector3.UP*spring
	var step := PI/17
	for i in 17:
		var a := (i+0.5)*step
		var direction := Vector3(cos(a),sin(a),0)
		var key := i==8
		var brick := _mesh(parent,_voussoir(r,step,key),center+direction*r,limestone if key or i%4==0 else STONE)
		brick.rotation.z = a
		var inner := center+direction*(r-0.29)+Vector3.BACK*0.31
		_box(parent,inner,Vector3(0.075,(r-0.29)*step*1.02,0.095),BRASS,true).rotation.z = a
		if i%4==0: _star(parent,center+direction*r+Vector3.BACK*0.45,0.082)
	_box(parent,Vector3(0,-0.66,0),Vector3(2*r,0.59,0.79),SLATE)
	_box(parent,Vector3(0,-0.31,0),Vector3(2*r,0.12,0.83),BRASS,true)
	if transit:
		var pivot := Vector3(0,1.44,0)
		_rod(parent,Vector3.DOWN*0.27,pivot,0.16,STONE)
		_ring(parent,pivot,1.04,0.075,BRASS).rotation.x = PI*0.5
		_ring(parent,pivot,0.87,0.044,GOLD).rotation = Vector3(0.65,0,side*0.53)
		_ring(parent,pivot,0.78,0.048,SLATE).rotation.z = -side*0.91
		var axis := Vector3(side*0.71,0.64,0.29).normalized()
		_rod(parent,pivot-axis*1.25,pivot+axis*1.25,0.053,GOLD)
		_star(parent,pivot,0.24)
		_light(parent,pivot+Vector3.BACK*0.4,AZURE,1.83,3.4)
	_batch(parent)

func _optics(level: Node3D) -> void:
	var room := _scope(level.layout.room_center("E"),"ExposureScales")
	# Graduated arcs around the fixed optical benches never indicate puzzle state.
	const ARCHIVE = preload("res://scenes/dungeon/level04/observatory_exposure_art.gd")
	for z: float in ARCHIVE.UNIT_Z:
		var center := Vector3(ARCHIVE.UNIT_X,0.032,z)
		for i in 13:
			var angle := (i-6)*PI/18
			var dir := Vector3(cos(angle),0,sin(angle))
			var tick := _box(room,center+dir*1.26,Vector3(0.22 if i%3==0 else 0.10,0.012,0.041),BRASS,true)
			tick.rotation.y = -angle
			if i>0:
				_rod(room,center+dir*1.41,center+dir.rotated(Vector3.UP,PI/18)*1.41,0.014,SLATE)
	_light(room,Vector3(-5.3,2.15,-2.75),AZURE,1.95,4.3)
	_light(room,Vector3(2.8,2.6,-3.9),AMBER,1.65,4.5)
	_batch(room)

# Taper the joints radially so the stone blocks meet along the whole arch.
func _voussoir(radius: float,step: float,key: bool) -> ArrayMesh:
	var source := BoxMesh.new()
	source.size = Vector3(0.78 if key else 0.52,1.0,0.86 if key else 0.64)
	var data := source.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y *= 2.0*(radius+points[i].x)*tan(step*0.5)-0.014
	data[Mesh.ARRAY_VERTEX] = points
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
