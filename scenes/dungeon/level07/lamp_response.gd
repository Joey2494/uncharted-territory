extends Node3D
## Act II is presentation only: it reconnects repaired lamps, never grants the pact.
const Art = preload("res://addons/ziyuan_level07/art.gd")
const DURATION := 24.0
const LINES := [
	[.6,3.9,"小满","灯路还在。让这点光先过去。"],
	[4.9,8.4,"守名人","第一盏灯，接住了。"],
	[9.2,13.2,"接线人","收到。这里的名字，还记得回去的方向。"],
	[14.,17.5,"小满","三盏灯接上了。它们护住的是路，不再是牢。"],
	[18.,23.5,"小满","你的火种能接上两边。但要不要打开夜心，得由晦自己决定。"]
]
var world: Node3D
var art: Node3D
var strength := Vector3.ZERO
var links: Array = []
var inward: Array = []
var contacts: Array[Node3D] = []
var _offerings: Array = []
var _heads: Array = []
var _center: Node3D
var _source: Dictionary = {}
var _junction := Vector3.ZERO

func build(level: Node3D, dressing: Node3D) -> void:
	world=level
	art=dressing
	name="AncientLampResponse"
	for resident: Node3D in art.residents:
		var offering: Node3D=resident.get_node("Offering")
		_offerings.append([offering,offering.transform])
		var head: Node3D=resident.get_node("Head")
		_heads.append([head,head.transform])
	# Follow the original radial inlays and the inner ring, not a beam through the air.
	for i in 3:
		var at: Vector3=world.pos(world.LAMPS[i],.09)
		var direction:=Vector3(at.x,0,at.z).normalized()
		inward.append(_route([at,direction*1.15+Vector3.UP*.09]))
		var halo:=Node3D.new()
		add_child(halo)
		halo.position=world.pos(world.LAMPS[i],.075)
		for j in 20:
			var a:=j*TAU/20.
			var b:=(j+.72)*TAU/20.
			_stroke(halo,Vector3(cos(a),0,sin(a))*1.78,Vector3(cos(b),0,sin(b))*1.78,.017)
		halo.hide()
		contacts.append(halo)
	_center=Node3D.new()
	_center.name="UnjoinedNightHeart"
	add_child(_center)
	# The open ring deliberately leaves a gap. No upward sun beam before the pact.
	for i in 28:
		var a:=lerpf(.28,TAU-.28,i/28.)
		var b:=lerpf(.28,TAU-.28,(i+.82)/28.)
		_stroke(_center,Vector3(cos(a),.095,sin(a))*.92,Vector3(cos(b),.095,sin(b))*.92,.018)
	_center.hide()
	visible=false

func _from_junction(index: int) -> Array:
	var to: Vector3=world.pos(world.LAMPS[index],.09)
	var a:=atan2(_junction.z,_junction.x)
	var b:=a+wrapf(atan2(to.z,to.x)-a,-PI,PI)
	var points: Array=[]
	for i in 17:
		var angle:=lerpf(a,b,i/16.)
		points.append(Vector3(cos(angle)*3.08,.09,sin(angle)*3.08))
	points.append(to)
	return points

func _stroke(parent: Node3D,from: Vector3,to: Vector3,width: float) -> Node3D:
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color=Color(1.,.79,.40,.0)
	var mesh:=Art.stroke(parent,[from,to],[width,width],material)
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func _route(points: Array) -> Dictionary:
	var parts: Array=[]
	var total:=0.0
	# Arc-length subdivision gives every segment an even reveal speed.
	for i in points.size()-1:
		var from: Vector3=points[i]
		var to: Vector3=points[i+1]
		var count:=maxi(1,ceili(from.distance_to(to)/.38))
		for j in count:
			var a:=from.lerp(to,j/float(count))
			var b:=from.lerp(to,(j+1)/float(count))
			var part:=_stroke(self,a,b,.052)
			var length:=a.distance_to(b)
			parts.append([part,total+length*.5])
			total+=length
	var pulse:=Node3D.new()
	add_child(pulse)
	Art.spark(pulse,Vector3.ZERO,.12,Art.glow("ffe5a5"))
	var ember:=preload("res://scenes/dungeon/level07/balance_lighting.gd").glow(pulse,1.48,Color("ffb457"))
	ember.material_override.set_shader_parameter("strength",.82)
	pulse.hide()
	return {"points":points,"parts":parts,"length":total,"pulse":pulse,"hover":.12}

func _trace(route: Dictionary,progress: float,opacity: float) -> void:
	var distance: float=route.length*progress
	for part: Array in route.parts:
		var mesh: MeshInstance3D=part[0]
		mesh.material_override.albedo_color.a=smoothstep(part[1]-.30,part[1]+.30,distance)*opacity
	var remaining:=distance
	var points: Array=route.points
	for i in points.size()-1:
		var from: Vector3=points[i]
		var to: Vector3=points[i+1]
		var length:=from.distance_to(to)
		if remaining<=length or i==points.size()-2:
			route.pulse.position=from.lerp(to,clampf(remaining/maxf(.001,length),0.,1.))+Vector3.UP*route.hover
			break
		remaining-=length
	route.pulse.visible=progress>.001 and progress<.999

func sample(time: float) -> void:
	if _source.is_empty():
		# Capture the actual hand-lantern after Xiaoman has walked up to Hui.
		var offering: Node3D=art.residents[2].get_node("Offering")
		var lantern:=to_local(offering.to_global(Vector3(0,-.22,.38)))
		var foot:=to_local(art.residents[2].global_position)
		_junction=Vector3(foot.x,0,foot.z).normalized()*3.08+Vector3.UP*.09
		_source=_route([lantern,Vector3(foot.x,.24,foot.z),_junction])
		_source.hover=0.
		for i in 3: links.append(_route(_from_junction(i)))
	visible=true
	var first:=smoothstep(4.8,6.2,time)
	strength=Vector3(lerpf(.18,.70,first),.70*smoothstep(9.,10.5,time),.70*smoothstep(13.6,15.,time))
	for i in 3:
		var lamp: Node3D=world.lamps[i]
		var amount: float=strength[i]
		lamp.visible=amount>.001
		lamp.scale=Vector3.ONE*lerpf(.30,.85,amount/.70)
		# Match act I exactly at the boundary; then grow without a flare or exposure jump.
		if i==0: lamp.scale=Vector3.ONE*lerpf(.42,.85,first)
		for child in lamp.get_children():
			if child is OmniLight3D: child.light_energy=amount
		contacts[i].visible=amount>.20
		for part in contacts[i].get_children():
			part.material_override.albedo_color.a=maxf(0.,amount-.18)*1.12
	art.victory_lamps=strength*.62
	_trace(_source,smoothstep(0.,2.,time),.62*(1.-smoothstep(2.5,4.,time)))
	_trace(links[0],smoothstep(2.,4.8,time),.87)
	_trace(links[1],smoothstep(6.,9.,time),.87)
	_trace(links[2],smoothstep(10.6,13.6,time),.87)
	var return_light:=smoothstep(15.6,19.5,time)
	for i in inward.size():
		var arrival:=smoothstep(15.6+i*.55,18.5+i*.5,time)
		_trace(inward[i],arrival,.68)
	_center.visible=time>18.5
	for part in _center.get_children(): part.material_override.albedo_color.a=smoothstep(18.5,19.5,time)*.48
	for i in _offerings.size():
		var start: float=[4.5,8.7,13.3][i]
		var answer:=smoothstep(start,start+1.6,time)*(1.-smoothstep(start+3.,start+5.,time))
		_offerings[i][0].rotation.x=_offerings[i][1].basis.get_euler().x-(.22+.08*i)*answer
		_heads[i][0].rotation.x=_heads[i][1].basis.get_euler().x+.075*sin(PI*smoothstep(start-.5,start+1.8,time))
	# The night heart only answers softly; there is no fuel, half-ember or dawn here.
	art.victory_core=lerpf(.65,.82,return_light)

func release_gestures() -> void:
	for state: Array in _offerings:
		if is_instance_valid(state[0]): state[0].transform=state[1]
	for state: Array in _heads:
		if is_instance_valid(state[0]): state[0].transform=state[1]
