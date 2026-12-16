extends RefCounted
const Surfaces = preload("res://scenes/dungeon/level06/civilization_surfaces.gd")
const Art = preload("res://addons/ziyuan_level05/art.gd")

static func make(id: String) -> Node3D:
	var rig := Node3D.new()
	var dark := Art.material(Color("#27243c"))
	var rim := Art.material(Color("#b57946") if id in ["furnace","smelter","slag"] else Color("#8787ca"))
	var hot := Art.material(Color("#ff6737") if id in ["furnace","smelter","slag"] else Color("#c36aff"),false,true)
	var pale := Art.material(Color("#ffd78d"),false,true)
	if id in ["furnace","smelter","slag"]:
		dark.albedo_color=Color("525c66")
		rim.albedo_color=Color("858174")
		hot.albedo_color=Color("e4af5d")
		hot.emission=Color("e4af5d")
		hot.emission_energy_multiplier=.65
		pale.emission_energy_multiplier=.65
	if id == "furnace":
		for i in 5:
			var h := i*0.54
			Art.rod(rig,Vector3.UP*h,Vector3.UP*(h+0.5),1.43-h*0.17,dark,0.91)
			Art.ring(rig,Vector3.UP*(h+0.51),1.32-h*0.16,0.075,hot if i%2==0 else rim)
		for side in [-1,1]:
			var base := Vector3(side*1.04,0.35,0)
			Art.rod(rig,base,base+Vector3(side*0.36,2.9,0),0.34,rim,0.72)
			Art.ellipsoid(rig,base+Vector3(side*0.36,3,0),Vector3(0.36,0.65,0.36),hot)
		Art.ellipsoid(rig,Vector3(0,1.29,1.08),Vector3(1.7,1.85,0.65),hot)
		Art.ring(rig,Vector3(0,1.29,1.16),0.91,0.14,rim).rotation.x = PI/2
		for x in [-0.48,-0.16,0.16,0.48]:
			Art.rod(rig,Vector3(x,0.56,1.41),Vector3(x,2.05,1.41),0.066,dark)
	elif id == "smelter":
		Art.rod(rig,Vector3.UP*0.42,Vector3.UP*1.45,0.38,dark,1.4)
		Art.ellipsoid(rig,Vector3.UP*1.64,Vector3(0.86,0.79,0.84),rim)
		Art.box(rig,Vector3(0,1.63,0.38),Vector3(0.57,0.125,0.10),hot)
		Art.ring(rig,Vector3.UP*1.38,0.49,0.069,rim)
		for side in [-1,1]:
			Art.rod(rig,Vector3(side*0.26,0.02,0),Vector3(side*0.22,0.76,0),0.17,rim)
			Art.rod(rig,Vector3(side*0.56,1.32,0),Vector3(side*0.64,0.59,0.23),0.18,rim,1.3)
			Art.ellipsoid(rig,Vector3(side*0.64,0.62,0.23),Vector3.ONE*0.32,hot)
	else:
		var size := 1.0 if id != "hollow" else 1.92
		rig.scale = Vector3.ONE*size
		var c := Vector3.UP*0.86
		Art.ellipsoid(rig,c,Vector3(1.24,1.17,1.18),dark)
		Art.ellipsoid(rig,c+Vector3.BACK*0.55,Vector3(0.68,0.29,0.24),hot)
		Art.ellipsoid(rig,c+Vector3.BACK*0.65,Vector3(0.085,0.25,0.08),pale)
		for i in 10:
			var dir := Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*i/10)
			var v := dir.rotated(Vector3.FORWARD,0.32)
			Art.rod(rig,c+dir*0.52,c+v*(1.11 if i%2==0 else 0.87),0.18,rim if i%2==0 else hot,0.02)
		if id == "slag":
			for i in 6:
				var v := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6)
				Art.rod(rig,c+v*0.42,v*0.81,0.18,dark,0.32)
		else:
			for i in 2:
				Art.ring(rig,c,0.84+i*0.32,0.032,hot).rotation = Vector3(1.12,i*0.8,0)
			Art.cloth(rig,Vector3.UP*0.8,0.35,0.66,0.77,dark)
	if id in ["furnace","smelter","slag"]:
		for node: Node in rig.find_children("*","MeshInstance3D",true,false):
			var material: Material=node.material_override
			if material is StandardMaterial3D and not material.emission_enabled:
				node.material_override=Surfaces.make(material.albedo_color,1.0)
		_industrial_trim(rig,id)
	return rig

static func _industrial_trim(rig: Node3D,id: String) -> void:
	var gold:=Surfaces.make(Color("938670"),1.0)
	var iron:=Surfaces.make(Color("5a646d"),1.0)
	var bone:=Surfaces.make(Color("8b908b"))
	if id=="furnace":
		for i in 12:
			var a:=i*TAU/12
			var p:=Vector3(sin(a)*1.3,.6,cos(a)*1.3)
			Art.rod(rig,p,p+Vector3(0,1.6,0),.045,gold)
			for h in [.2,.8,1.4]: Art.ellipsoid(rig,p+Vector3.UP*h,Vector3.ONE*.085,gold)
		for side: int in [-1,1]:
			Art.rod(rig,Vector3(side*1.2,.4,-.1),Vector3(side*1.5,3.2,-.1),.18,iron)
			for y in [.6,1.4,2.2,2.9]: Art.ring(rig,Vector3(side*(1.2+(y-.4)*.107),y,-.1),.23,.035,gold)
		for y in [.5,2.3]: Art.box(rig,Vector3(0,y,1.12),Vector3(1.65,.10,.10),bone)
	elif id=="smelter":
		Art.box(rig,Vector3(0,.95,.4),Vector3(.63,.67,.06),iron)
		for i in 4:
			for side: int in [-1,1]: Art.ellipsoid(rig,Vector3(side*.27,.7+i*.16,.45),Vector3.ONE*.045,gold)
		for side: int in [-1,1]: Art.ring(rig,Vector3(side*.59,.86,.14),.2,.035,bone)
	else:
		for i in 9:
			var a:=i*TAU/9
			Art.ellipsoid(rig,Vector3(sin(a)*.58,.86+cos(a)*.58,0),Vector3(.34,.24,.58),bone if i%3==0 else iron)
