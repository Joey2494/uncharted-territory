extends Node3D
const Art=preload("res://addons/ziyuan_level07/art.gd")
var bird:=Node3D.new()
var wings: Array[Node3D]=[]
var tips: Array[Node3D]=[]
var lamps:=StandardMaterial3D.new()

func paint(tint: String) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.roughness=.94
	return m

func _ready() -> void:
	lamps.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lamps.emission_enabled=true
	lamps.emission=Color("ffd391")
	lamps.albedo_color=Color("ffe3a3")
	var rock:=paint("53677a")
	var far_stone:=paint("ffffff")
	far_stone.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	far_stone.vertex_color_use_as_albedo=true
	far_stone.cull_mode=BaseMaterial3D.CULL_DISABLED
	var masonry:=paint("625e59")
	var rng:=RandomNumberGenerator.new()
	rng.seed=271
	for center: Vector3 in [Vector3(-103,44,-166),Vector3(76,45,-146),Vector3(135,37,-191),Vector3(-9,29,-229)]:
		var ridge:=SurfaceTool.new()
		ridge.begin(Mesh.PRIMITIVE_TRIANGLES)
		var heights: Array[float]=[]
		for i in 45:
			var u:=(i-22)/22.
			var y:=center.y*(1.-pow(absf(u),1.35))+rng.randf_range(-1.6,1.6)
			heights.append(y)
			var base:=Vector3(center.x+u*43.,y,center.z)
			if i==22 or (i>10 and i<34 and i%3==0 and rng.randf()>.32):
				var h:=(10. if center.x==76. else 7.) if i==22 else rng.randf_range(1.,4.)
				Art.stroke(self,[base-Vector3.UP*4.,base+Vector3.UP*h],[2.6,1.45],masonry)
				Art.drop(self,base+Vector3.UP*(h+1.),Vector3(3.,2.8,3.) if i==22 else Vector3(1.85,1.6,1.85),lamps)
				Art.stroke(self,[base+Vector3.UP*(h+2.),base+Vector3.UP*(h+5.)],[2.6,.08],rock)
		for i in 44:
			var a:=Vector3(center.x+(i-22)*43./22.,heights[i],center.z)
			var b:=Vector3(center.x+(i-21)*43./22.,heights[i+1],center.z)
			for v in [a,b,a+Vector3(0,-76,28),b,b+Vector3(0,-76,28),a+Vector3(0,-76,28)]:
				var tone:=smoothstep(-12.,52.,v.y)*.80+.05*sin(v.x*.38)
				ridge.set_color(Color("485a71").lerp(Color("a8adb0"),tone))
				ridge.add_vertex(v)
		ridge.generate_normals()
		var cliff:=MeshInstance3D.new()
		cliff.mesh=ridge.commit()
		rock.cull_mode=BaseMaterial3D.CULL_DISABLED
		cliff.material_override=far_stone
		add_child(cliff)
	add_child(bird)
	var pearl:=paint("fff6df")
	pearl.emission_enabled=true
	pearl.emission=Color(.32,.31,.29)
	var silver:=paint("ced7df")
	Art.drop(bird,Vector3.ZERO,Vector3(.32,.34,.78),pearl)
	Art.drop(bird,Vector3(0,.09,-.34),Vector3(.27,.28,.31),pearl)
	Art.stroke(bird,[Vector3(0,.09,-.45),Vector3(0,.06,-.67)],[.078,.005],masonry)
	for j in range(-3,4):
		Art.stroke(bird,[Vector3(0,0,.19),Vector3(j*.047,-.04,.74-.022*abs(j))],[.071,.029],silver,.28)
	for s: float in [-1.,1.]:
		var wing:=Node3D.new()
		bird.add_child(wing)
		wings.append(wing)
		var tip:=Node3D.new()
		wing.add_child(tip)
		tip.position=Vector3(.58*s,.04,-.08)
		tips.append(tip)
		Art.stroke(wing,[Vector3.ZERO,Vector3(.31*s,.09,.03),tip.position],[.18,.205,.125],pearl,.44)
		for j in 8:
			var k:=j/7.
			Art.stroke(wing,[tip.position*k,tip.position*k+Vector3(.12*s,0,.36-.09*k)],[.099,.026],pearl,.35)
			Art.stroke(tip,[Vector3.ZERO,Vector3(s*(.27+.43*k),-.04,.24-.31*k),Vector3(s*(.32+.55*k),-.09,.37-.45*k)],[.104,.069,.009],silver if j%2 else pearl,.42)

func present(t: float) -> void:
	lamps.emission_energy_multiplier=4.*smoothstep(16.,25.,t)
	bird.visible=t>=18.
	if not bird.visible: return
	var u:=clampf((t-18.)/19.,0.,1.)
	var a:=Vector3(-12,19,34)
	var b:=Vector3(25,28,19)
	var c:=Vector3(-6,49,-24)
	var d:=Vector3(75,53,-142)
	bird.position=a.bezier_interpolate(b,c,d,u)
	bird.position.y-=5.8*smoothstep(26.,31.,t)
	bird.look_at(bird.position+a.bezier_derivative(b,c,d,u))
	bird.rotate_object_local(Vector3.BACK,.32*cos(u*9.))
	var phase:=t*8.7+.29*sin(t*1.05)
	var flap:=(1.-.86*smoothstep(.25,.8,sin(t*1.34)))*(1.-.55*smoothstep(25.,32.,t))
	for i in 2:
		var side:=i*2.-1.
		wings[i].rotation.z=side*(.13+.62*sin(phase)*flap)
		tips[i].rotation.z=side*(-.12+.55*sin(phase-.9)*flap)
