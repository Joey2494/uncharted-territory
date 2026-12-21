@tool
extends RefCounted
## First chapter only. Keep the wall bodies as owners for camera occlusion.
const PAVING = preload("res://scenes/dungeon/royal_paving.gdshader")
const GRAIN = preload("res://scenes/dungeon/castle_stone_grain.tres")
const ASH := Color("646468")
const EDGE := Color("89867c")
const SHADE := Color("363943")
const GILT := Color("977345")
const PALETTE := {
	"M_RedCloth":"722e32","M_BlueCloth":"354461","M_Gold":"ad864a",
	"M_Metal":"41444a","M_MetalLight":"77736a","M_Wood":"5b4030",
	"M_WoodLight":"836044","M_WoodDark":"412e26","M_Bone":"827966",
	"M_Moss":"464b40","M_Rope":"8e765a","M_Paper":"b4a178"
}
var batch: SurfaceTool
var finish := StandardMaterial3D.new()
var materials := {}

func apply(world: Node3D) -> void:
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	_weather(finish)
	for room in world.get_node("Regions").get_children():
		var geo := room.get_node("Geometry") as Node3D
		if geo.has_meta("royal_finish"): continue
		geo.set_meta("royal_finish",true)
		_pave(room,geo.get_node("Floor"))
		for mesh in geo.find_children("*","MeshInstance3D",true,false):
			_tone(mesh)
		for wall in geo.get_node("Walls").get_children():
			_lamps(wall)
			if room.exploration_room and room.name != &"HiddenRewardRoom":
				_facade(wall,room.name)
	for gate in world.get_node("Gates").get_children():
		var carrier := gate.get_node("Visuals") as Node3D
		if not carrier.has_node("RoyalRelief"): _armor(carrier)
	for frame in world.get_node("Doorways").get_children():
		if frame.has_node("LeftPillar") and not frame.has_node("RoyalRelief"):
			_begin()
			_arch(0,2.11,2.50,0.86,0.29,0.38,17)
			for side in [-2.7,2.7]:
				_pier(side,2.1,0.37,0.38)
			_commit(frame,Transform3D.IDENTITY)

func _pave(room: Node3D,floor_node: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PAVING
	mat.set_shader_parameter("grain",GRAIN)
	mat.set_shader_parameter("origin",Vector2(room.global_position.x,room.global_position.z))
	mat.set_shader_parameter("half_size",room.dimensions*0.5)
	mat.set_shader_parameter("seal_radius",{"EntranceHall":2.32,"Crossroads":3.24,"BossArena":4.85,"ExitChamber":1.67}.get(String(room.name),0.0))
	mat.set_shader_parameter("axis_width",1.56 if not room.exploration_room or room.name==&"EntranceHall" else 0.0)
	for tiles in floor_node.find_children("*","MultiMeshInstance3D",true,false):
		tiles.material_override = mat

func _weather(mat: BaseMaterial3D) -> void:
	mat.albedo_texture = GRAIN
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE*0.16
	mat.roughness = 0.94
	mat.metallic_specular = 0.16

func _tone(mesh: MeshInstance3D) -> void:
	if not mesh.visible or not mesh.mesh: return
	var source := mesh.get_active_material(0) as BaseMaterial3D
	if not source: return
	var id := source.resource_name
	if not (id.begins_with("M_Stone") or PALETTE.has(id)): return
	if not materials.has(source):
		var mat := source.duplicate() as BaseMaterial3D
		if id.begins_with("M_Stone"):
			mat.albedo_color = source.albedo_color*Color(1.21,1.24,1.29)
		else:
			mat.albedo_color = Color(PALETTE[id])
		_weather(mat)
		materials[source] = mat
	mesh.set_surface_override_material(0,materials[source])

func _lamps(wall: Node3D) -> void:
	for prop in wall.get_children():
		if not ("torch" in prop.name or "brazier" in prop.name): continue
		if not prop is Node3D or prop is CollisionShape3D: continue
		for surface in prop.get_children():
			if not surface is MeshInstance3D: continue
			var mat: Material = surface.get_active_material(0)
			if mat == null or mat.resource_name != "M_Fire": continue
			var light := OmniLight3D.new()
			light.light_color = Color("ffbc73")
			light.light_energy = 2.35
			light.omni_range = 4.8
			light.omni_attenuation = 1.48
			light.light_specular = 0.12
			wall.add_child(light)
			light.global_position = surface.to_global(surface.get_aabb().get_center())+prop.global_basis.z.normalized()*0.32
			break

func _begin() -> void:
	batch = SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)

func _commit(parent: Node3D,pose: Transform3D) -> void:
	var relief := MeshInstance3D.new()
	relief.name = "RoyalRelief"
	relief.mesh = batch.commit()
	relief.mesh.surface_set_material(0,finish)
	relief.transform = pose
	parent.add_child(relief)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	batch.set_color(color)
	batch.set_normal((c-a).cross(b-a).normalized())
	for p in [a,b,c,a,c,d]: batch.add_vertex(p)

# Extrude a clockwise profile towards the interior of the room.
func _cut(points: PackedVector2Array,z: float,depth: float,color: Color) -> void:
	var face := PackedVector3Array()
	for p in points: face.append(Vector3(p.x,p.y,z))
	var back := Vector3.FORWARD*depth
	_quad(face[0],face[1],face[2],face[3],color)
	_quad(face[3]+back,face[2]+back,face[1]+back,face[0]+back,color)
	for i in 4:
		var a := face[i]
		var b := face[(i+1)%4]
		_quad(b,a,a+back,b+back,color.darkened(0.1))

func _block(x: float,y: float,w: float,h: float,z: float,d: float,c: Color) -> void:
	var p := Vector2(x-w*0.5,y-h*0.5)
	_cut([p,p+Vector2(0,h),p+Vector2(w,h),p+Vector2(w,0)],z,d,c)

func _pier(x: float,h: float,z: float,w: float) -> void:
	_block(x,h*0.5,w,h,z,0.32,ASH)
	for s in [-0.32,0.32]:
		_block(x+w*s,h*0.5,w*0.072,h-0.6,z+0.017,0.02,SHADE)
	for y in [0.12,h-0.12]:
		_block(x,y,w*1.48,0.24,z+0.09,0.46,EDGE)
	for y in [0.31,h-0.31]:
		_block(x,y,w*1.17,0.1,z+0.04,0.39,EDGE)
		_block(x,y+0.057,w*1.18,0.035,z+0.05,0.37,GILT)

func _arch(x: float,y: float,rx: float,ry: float,w: float,z: float,count: int) -> void:
	var center := Vector2(x,y)
	for i in count:
		var a := PI*(i+0.016)/count
		var b := PI*(i+0.984)/count
		var u := Vector2(cos(a),sin(a))
		var v := Vector2(cos(b),sin(b))
		var key := i*2==count-1
		var outer := Vector2(rx+w,ry+w)
		var inner := Vector2(rx,ry)
		if key:
			outer.y += 0.12
			inner.y -= 0.14
		_cut([center+v*inner,center+v*outer,center+u*outer,center+u*inner],z+(0.04 if key else 0.0),0.32,GILT.darkened(0.16) if key else ASH.lerp(EDGE,0.35+0.3*sin(i*3.7)))
		_cut([center+v*inner,center+v*(inner+Vector2.ONE*0.041),center+u*(inner+Vector2.ONE*0.041),center+u*inner],z+0.012,0.05,GILT)

func _crest(x: float,y: float,z: float) -> void:
	for i in 8:
		var u := Vector2.UP.rotated(i*PI/4)
		var v := u.orthogonal()
		var p := Vector2(x,y)
		_cut([p+u*0.09,p+u*0.24+v*0.071,p+u*(0.52 if i%2==0 else 0.37),p+u*0.24-v*0.071],z,0.056,GILT)
	_block(x,y,0.135,0.135,z+0.012,0.08,EDGE)

func _facade(wall: StaticBody3D,room: StringName) -> void:
	var size: Vector3 = wall.get_node("CollisionShape3D").shape.size
	var span := maxf(size.x,size.z)
	if span<3.2: return
	var north := String(wall.name).begins_with("North")
	var south := String(wall.name).begins_with("South")
	var inward := Vector3.BACK if north else Vector3.FORWARD
	if not north and not south: inward = Vector3.RIGHT if wall.position.x<0 else Vector3.LEFT
	_begin()
	_block(0,0.19,span-0.08,0.38,0.105,0.22,SHADE)
	_block(0,0.415,span-0.06,0.085,0.14,0.24,EDGE)
	_block(0,2.86,span-0.06,0.17,0.075,0.19,SHADE)
	_block(0,2.82,span-0.04,0.038,0.092,0.06,GILT)
	_block(0,3.03,span-0.025,0.18,0.135,0.85,ASH)
	if not south:
		var bays := maxi(1,roundi((span-1.4)/4.65))
		var width := (span-1.46)/bays
		for j in range(bays+1):
			var x := (j-bays*0.5)*width
			_pier(x,3.13,0.235,0.46)
			if j==bays: continue
			var mid := x+width*0.5
			if north or room in [&"BossArena",&"EntranceHall"]:
				_arch(mid,2.03,width*0.5-0.31,0.73,0.235,0.19,11)
			if north and room==&"Crossroads" and absf(mid)<1:
				_block(mid,1.53,1.63,1.97,0.10,0.15,SHADE)
				_block(mid,1.53,1.47,1.83,0.115,0.04,ASH)
				_block(mid,1.53,1.35,1.72,0.125,0.03,SHADE)
				_crest(mid,1.56,0.19)
	_commit(wall,Transform3D(Basis(Vector3.UP,atan2(inward.x,inward.z)),inward*0.30-Vector3.UP*wall.position.y))

# Mirrored plates follow the existing moving slab. The signal diamond stays exposed.
func _armor(carrier: Node3D) -> void:
	_begin()
	for side in [-1.0,1.0]:
		for i in 5:
			var x: float = side*(0.24+i*0.485)
			_block(x,1.60,0.466,3.18,0.307,0.614,ASH.darkened(0.34+0.07*sin(i*7.2)))
		for x in [0.075,2.36]:
			_block(x*side,1.6,0.105,3.18,0.322,0.644,SHADE)
		for y in [0.31,2.9]:
			for x in [0.17,0.83,1.65,2.35]:
				_block(x*side,y,0.079,0.079,0.358,0.716,GILT)
		for y in [0.57,2.62]:
			_block(0.87*side,y,1.31,0.058,0.319,0.638,GILT)
		for x in [0.24,1.50]:
			_block(x*side,1.60,0.051,2.01,0.319,0.638,GILT)
		for y in [0.86,2.34]:
			_block(0.87*side,y,0.23,0.22,0.326,0.652,SHADE)
			_block(0.87*side,y,0.115,0.115,0.338,0.676,GILT)
	_commit(carrier,Transform3D.IDENTITY)
