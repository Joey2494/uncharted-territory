@tool
extends RefCounted
## Local +Z faces into the gallery. Batch the opaque pieces and luminous inlays
## separately so both inherit the existing wall's camera fade.
const IRON := Color("303748")
const TIMBER := Color("503c35")
const BRASS := Color("906849")
const STONE := Color("515972")
var solid := SurfaceTool.new()
var glow := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var root: Node3D

func _init() -> void:
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish(parent: Node3D) -> void:
	for batch: SurfaceTool in [solid,glow]:
		if batch == glow and parent is MeshInstance3D: continue
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.88
		mat.metallic_specular = 0.18
		if batch == glow: mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var piece := MeshInstance3D.new()
		piece.mesh = batch.commit()
		piece.mesh.surface_set_material(0,mat)
		root.add_child(piece)
	parent.add_child(root)

func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color,lit := false) -> void:
	var batch := glow if lit else solid
	batch.set_color(color)
	batch.set_normal((c-a).cross(b-a).normalized())
	for p in [a,b,c]: batch.add_vertex(p)

# Octagonal cut corners catch the light on the timber and forged collars.
func _beam(a: Vector3,b: Vector3,w: float,d: float,color: Color,lit := false) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.BACK if absf(axis.z)<0.99 else Vector3.UP).normalized()
	var z := x.cross(axis)
	var ring := PackedVector3Array()
	for v in [Vector2(-0.8,-1),Vector2(0.8,-1),Vector2(1,-0.8),Vector2(1,0.8),Vector2(0.8,1),Vector2(-0.8,1),Vector2(-1,0.8),Vector2(-1,-0.8)]:
		ring.append((x*v.x*w+z*v.y*d)*0.5)
	for i in 8:
		var p := ring[(i+1)%8]
		var q := ring[i]
		_tri(a+p,b+p,a+q,color,lit)
		_tri(a+q,b+p,b+q,color,lit)
		_tri(b,b+q,b+p,color,lit)
		_tri(a,a+p,a+q,color,lit)

func _post(x: float,y: float,z: float,h: float,w: float,d: float,c: Color,lit := false) -> void:
	_beam(Vector3(x,y,z),Vector3(x,y+h,z),w,d,c,lit)

func _light(at: Vector3,c: Color,power: float,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = c
	lamp.light_energy = power
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.45
	lamp.light_specular = 0.15
	root.add_child(lamp)

func _frame(span: float,hoist: bool,side: float) -> void:
	var h := 3.65 if hoist else rng.randf_range(2.85,3.35)
	for s in [-1.0,1.0]:
		var x: float = s*span
		_post(x,0,0.51,h,0.34,0.46,TIMBER)
		_post(x,-0.05,0.51,0.52,0.61,0.64,STONE)
		for y in [0.47,0.71,h-1.16,h-0.31]:
			_post(x,y,0.51,0.14,0.41,0.52,IRON)
			_post(x,y+0.04,0.78,0.065,0.09,0.05,BRASS)
		_beam(Vector3(x,h-1.05,0.5),Vector3(x-s*0.95,h,0.5),0.23,0.34,TIMBER)
	_beam(Vector3(-span-0.36,h,0.51),Vector3(span+0.36,h,0.51),0.36,0.52,TIMBER)
	if hoist:
		var centre := Vector3(0,2.31,0.84)
		for i in 24:
			var a := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/24)
			var b := Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*TAU/24)
			_beam(centre+a,centre+b,0.16,0.24,BRASS)
			_beam(centre+a*0.8,centre+b*0.8,0.11,0.18,IRON)
			if i%3 == 0: _beam(centre,centre+a,0.095,0.15,TIMBER)
		_beam(centre-Vector3.BACK*1.3,centre+Vector3.BACK*0.21,0.45,0.45,IRON)
		_post(0,2.19,1.08,0.24,0.24,0.1,BRASS)
		for x in [-0.96,0.96]: _post(x,0,0.86,2.31,0.048,0.05,BRASS)
	var lx := span*side
	_beam(Vector3(lx,2.66,0.62),Vector3(lx,2.66,1.19),0.11,0.12,IRON)
	_post(lx,2.3,1.08,0.4,0.045,0.045,BRASS)
	_post(lx,1.93,1.08,0.39,0.24,0.24,Color("ffcf83"),true)
	for y in [1.85,2.3]: _post(lx,y,1.08,0.09,0.36,0.36,BRASS)
	for dx in [-0.11,0.11]: _post(lx+dx,1.93,1.2,0.4,0.024,0.024,IRON)
	_light(Vector3(lx,2.06,1.45),Color("ffc283"),2.2,4.9)

func _crystal(p: Vector3,h: float,r: float,lean: float,bright: bool) -> void:
	var axis := Vector3(lean,1,0.46).normalized()
	var u := axis.cross(Vector3.BACK).normalized()
	var v := axis.cross(u)
	var tip := p+axis*h
	var phase := rng.randf_range(0,TAU)
	for i in 5:
		var a := phase+i*TAU/5
		var b := a+TAU/5
		var s := (u*cos(a)+v*sin(a))*r
		var t := (u*cos(b)+v*sin(b))*r
		var l := tip-axis*r*1.6+s*0.82
		var m := tip-axis*r*1.6+t*0.82
		var c := Color("293567").lerp(Color("8683cc"),rng.randf()) if bright else IRON.lightened(rng.randf()*0.19)
		_tri(p+s,l,p+t,c,bright)
		_tri(p+t,l,m,c,bright)
		_tri(l,tip,m,c.lerp(Color("b4eaff"),0.63) if bright else c,bright)

func _seam(span: float,scale: float) -> void:
	var slope := rng.randf_range(-0.34,0.34)
	var last := Vector3(-span,1.32-slope*span,0.45)
	var count := ceili(span*6)
	var upper := last
	var lower := last
	for i in count:
		var x := lerpf(-span,span,float(i+1)/count)
		var p := Vector3(x,1.32+slope*x+rng.randf_range(-0.17,0.17),rng.randf_range(0.58,0.72))
		var weight := sin(PI*(i+0.5)/count)
		var up := p+Vector3(0,weight*rng.randf_range(0.21,0.63),-0.64)
		var down := p-Vector3(0,weight*rng.randf_range(0.13,0.46),0.57)
		var coal := Color("25283e").lerp(Color("484661"),rng.randf())
		_tri(last,upper,p,coal)
		_tri(upper,up,p,coal.darkened(0.2))
		_tri(last,p,lower,coal.darkened(0.35))
		_tri(p,down,lower,coal)
		upper = up
		lower = down
		_beam(last,p,weight*rng.randf_range(0.033,0.093)+0.012,0.044,Color("8d9def"),true)
		if rng.randf()<0.27:
			var fork := p+Vector3(0.22,rng.randf_range(-0.35,0.45),-0.13)
			_beam(p,fork,0.026,0.034,Color("707dbb"),true)
			_beam(fork,fork+Vector3(0.32,0.11,-0.23),0.017,0.02,Color("778cd2"),true)
		last = p
	for i in 19:
		var x := rng.randf_range(-1.0,1.0)
		var h := (1.23-absf(x)*0.73)*rng.randf_range(0.57,1.44)*scale
		_crystal(Vector3(x,0.01,rng.randf_range(0.15,0.53)),h,h*0.17,x+rng.randf_range(-0.27,0.27),i%3!=0)
	_light(Vector3(0,1.28,1.25),Color("828dff"),2.8,5.6*scale)
	var dust := CPUParticles3D.new()
	dust.amount = 13
	dust.lifetime = 5
	dust.preprocess = 2
	dust.position = Vector3(0,0.3,1)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.3,0.3,0.7)
	dust.gravity = Vector3(0.01,0.13,0)
	dust.initial_velocity_max = 0.21
	dust.scale_amount_min = 0.012
	dust.scale_amount_max = 0.036
	var mote := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.billboard_keep_scale = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("a5baff")
	mote.material = mat
	dust.mesh = mote
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dust)

func wall_art(wall: StaticBody3D,region: String,normal: Vector3,length: float,room: bool) -> void:
	if normal.z>0 or length<3.7: return
	rng.seed = (region+String(wall.name)).hash()
	var north := normal.z<0
	var left := String(wall.name).ends_with("1")
	var hoist := north and left and region in ["Hub","Boss","Archive"]
	var ore := (north and not left) or (not north and normal.x<0 and not left or normal.x>0 and region in ["Hub","Boss","Relay"])
	if region == "Relay" and north and left: return
	if region == "Hub" and north and not left: return
	if not room:
		if normal.x>0: return
		ore = false
	elif not north and (length<6 or (normal.x>0 and left)): return
	root = Node3D.new()
	root.name = "MineWorkings"
	root.position = Vector3(0,-1.5,0)
	root.basis = Basis(Vector3.UP,atan2(-normal.x,-normal.z))
	var span := minf(length*0.5-0.78,3.3)
	if ore:
		_seam(span,1.39 if region in ["Boss","Vault"] else rng.randf_range(0.85,1.12))
	else:
		_frame(minf(span,2.05 if hoist else 1.63),hoist,1 if left else -1)
	_finish(wall)


func rails(path: MeshInstance3D) -> void:
	var length := maxf(path.scale.x,path.scale.z)
	var horizontal := path.scale.x > path.scale.z
	root = Node3D.new()
	root.name = "HaulTrack"
	# Cancel the signal strip's nonuniform scale without changing its material.
	var orientation := Basis(Vector3.UP,PI/2 if horizontal else 0.0)
	root.transform = path.transform.affine_inverse()*Transform3D(orientation,Vector3(path.position.x,0,path.position.z))
	rng.seed = String(path.name).hash()
	var end := length*0.5
	for side in [-0.51,0.51]:
		_beam(Vector3(side,0.015,-end),Vector3(side,0.015,end),0.14,0.055,IRON)
		_beam(Vector3(side,0.044,-end),Vector3(side,0.044,end),0.068,0.016,Color("85838a"))
	var count := roundi(length/0.86)
	for i in count:
		var z := (i+0.5)*length/count-end
		var w := rng.randf_range(0.72,0.82)
		var c := TIMBER.lerp(IRON,rng.randf_range(0.23,0.64))
		_beam(Vector3(-w,-0.012,z),Vector3(w,-0.012,z),0.05,0.19,c)
		for x in [-0.62,0.62]: _post(x,0.012,z,0.022,0.074,0.074,BRASS)
	# Rails have no luminous geometry. The centre strip is the gameplay signal.
	_finish(path)
