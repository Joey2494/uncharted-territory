extends Node3D
## Decorative architecture stays beyond playable footprints; no new collision or combat rules.
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
var stone: ShaderMaterial
var bone: ShaderMaterial
var gold: StandardMaterial3D
var candles: Array[OmniLight3D] = []
var wisps: Array[MeshInstance3D] = []
var crown_fx: Node3D
var umbra: MeshInstance3D
var world: Node3D
var clock := 0.0
var _absorbing := false

func _ready() -> void:
	world = get_parent()
	stone = _stone(Color("3c3c44"))
	bone = _stone(Color("a39b8a"))
	bone.set_shader_parameter("blockwork",0.0)
	gold = Art.material(Color("94703c"), true)
	gold.roughness = 0.78
	gold.metallic = 0.48
	for gate: Node3D in world.gates.values():
		for part: Node in gate.get_node("Visuals").get_children():
			if part is MeshInstance3D:
				part.material_override = stone if part.name == &"Slab" else gold
		var seal := Art.material(Color("b99859"),true,true)
		seal.emission_energy_multiplier = .32
		gate.get_node("Visuals/LockRune").material_override = seal
	_undercroft()
	# Leaning wings form a submerged skyline beyond the original collision walls.
	_wing(Vector3(-29, -1.8, 10), -0.22, 0.12, 5)
	_wing(Vector3(34, -3, 4), 0.32, -0.18, 4)
	_wing(Vector3(-16, -2.3, -39), -0.28, -0.2, 4)
	_wing(Vector3(18, -3.4, -93), 0.19, 0.15, 5)
	for at: Vector3 in [Vector3(-10,0,17),Vector3(-28,0,-8),Vector3(25,0,-16),Vector3(-15,0,-91),Vector3(15,0,-96)]:
		_statue(at)
	_throne()
	preload("res://scenes/dungeon/level05/palace_arcades.gd").new().build(self)
	for at: Vector3 in [Vector3(-5.2,0,22),Vector3(5.2,0,22),Vector3(-7,0,-18),Vector3(6.2,0,-19),Vector3(-11.8,0,-90),Vector3(11.8,0,-90),Vector3(-8.5,0,-97.6),Vector3(8.5,0,-97.6)]:
		_candelabrum(at)
	# Light absorption follows the existing king and his actual attack signals.
	var king: Node3D = world.get_campaign_boss()
	crown_fx = Node3D.new()
	crown_fx.name = "CrownAbsorption"
	king._visual.crown.add_child(crown_fx)
	var void_mat := Art.material(Color("09070d"))
	void_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	umbra = Art.ellipsoid(crown_fx, Vector3(0,.22,0), Vector3(.42,.33,.42), void_mat)
	umbra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := Art.ring(crown_fx,Vector3(0,.28,0),.34,.024,bone)
	rim.rotation.x = .32
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ember := Art.material(Color("d39a59"), false, true)
	ember.roughness = 0.94
	ember.metallic_specular = 0.05
	ember.emission_energy_multiplier = .32
	for i in 14:
		var mote := Art.ellipsoid(crown_fx, Vector3.ZERO, Vector3(.035,.11,.035), ember)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisps.append(mote)
	king.attack_telegraphed.connect(func(_id: String, move: String, _duration: float) -> void: _absorbing = move in ["eclipse", "tribute"])
	king.attack_resolved.connect(func(_id: String, _move: String) -> void: _absorbing = false)
	king.died.connect(func() -> void: crown_fx.hide(); _absorbing = false)
	set_meta("decorative_only", true)

func _stone(tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Layout.MASONRY
	mat.set_shader_parameter("stone", tint)
	return mat

func _undercroft() -> void:
	# Real depth beneath the surviving streets: collapsed courts and buried masonry.
	var rock := _stone(Color("19181e"))
	rock.set_shader_parameter("blockwork",0.0)
	Art.box(self,Vector3(0,-7,-30),Vector3(105,2,155),rock)
	for side in [-1,1]:
		for i in 15:
			var z := 30.0-i*8.4
			var x: float = side*(35+sin(i*2.1)*4)
			var height := 8.0+sin(i*1.7)*3
			Art.rod(self,Vector3(x,-7,z),Vector3(x+side*2,height-7,z-1),3.6,rock,.6)
			if i % 2 == 0:
				var terrace := Art.box(self,Vector3(side*23,-3.4,z),Vector3(13,.65,7),stone)
				terrace.rotation.z = side*.1
				Art.rod(self,Vector3(side*24,-6,z),Vector3(side*24,0,z),.65,stone)
	for id: StringName in Layout.ROOMS:
		var rect: Rect2i = Layout.ROOMS[id]
		var center := Rect2(rect).get_center()
		Art.box(self,Vector3(center.x,-2.0,center.y),Vector3(rect.size.x*.93,3.5,rect.size.y*.91),stone)
		for side in [-1,1]:
			var x: float = center.x+side*(rect.size.x*.5-.3)
			Art.box(self,Vector3(x,-.8,center.y),Vector3(.35,.19,rect.size.y),gold)

func _wing(at: Vector3, lean: float, yaw: float, bays: int) -> void:
	var root := Node3D.new()
	root.name = "TiltedPalaceWing"
	add_child(root, true)
	root.position = at
	root.rotation = Vector3(0, yaw, lean)
	for i in bays:
		var z := (i - bays * .5) * 4.2
		Art.box(root, Vector3(0, .4, z), Vector3(4.2, .8, 4), stone)
		for side in [-1,1]:
			var x: float = side * 1.8
			Art.rod(root,Vector3(x,.8,z),Vector3(x,5.2,z),.28,bone)
			for y in [1.1,4.4,5.0]: Art.ring(root,Vector3(x,y,z),.32,.045,gold)
			# Segmented pointed arches, missing alternating voussoirs.
			for j in 7:
				if i % 3 == 1 and j in [2,3]: continue
				var a := float(j) / 7
				var b := float(j+1) / 7
				Art.rod(root,Vector3(x,4.1+sin(a*PI)*1.8,z+a*4.2),Vector3(x,4.1+sin(b*PI)*1.8,z+b*4.2),.16,bone)
		Art.box(root,Vector3(0,4.0,z),Vector3(3.9,.18,.22),gold)
		if i % 2 == 0:
			var roof := Art.box(root,Vector3(.3,5.6,z),Vector3(3.8,.3,3.1),stone)
			roof.rotation.z = .25
		# Sunken foundation blocks extend below the walkable level.
		Art.box(root,Vector3(0,-2,z),Vector3(4.3,4,3.8),stone)

func _statue(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "FracturedRoyalStatue"
	add_child(root, true)
	root.position = at
	Art.box(root,Vector3(0,.22,0),Vector3(1.8,.44,1.7),stone)
	Art.box(root,Vector3(0,.49,0),Vector3(1.6,.1,1.5),gold)
	Art.cloth(root,Vector3(0,2.8,0),.36,.73,2.1,bone)
	Art.ellipsoid(root,Vector3(0,2.8,0),Vector3(.95,.8,.5),bone)
	Art.rod(root,Vector3(-.4,2.8,0),Vector3(-.63,2.2,0),.14,bone)
	# Detached head and forearm retain visible separation at their broken joints.
	Art.ellipsoid(root,Vector3(.95,.45,.6),Vector3(.48,.56,.48),bone).rotation.z = .9
	Art.rod(root,Vector3(.6,.18,-.5),Vector3(1.3,.18,-.7),.14,bone)
	Art.ring(root,Vector3(0,2.3,0),.48,.035,gold)
	for i in 4:
		var fragment := Art.box(root,Vector3(-.7+i*.36,.12,.8),Vector3(.21,.19,.36),bone)
		fragment.rotation.y = i*.71

func _throne() -> void:
	var root := Node3D.new()
	root.name = "RuinedRoyalThrone"
	add_child(root, true)
	root.position = Vector3(-6.3,0,-97.6)
	root.rotation.z = -.12
	for i in 3: Art.box(root,Vector3(0,.12+i*.15,0),Vector3(3-i*.4,.24,2.5-i*.3),stone)
	Art.box(root,Vector3(0,1.15,0),Vector3(1.5,1.1,1.35),stone)
	Art.box(root,Vector3(0,2.45,-.5),Vector3(1.65,2.9,.25),stone)
	for side in [-1,1]:
		Art.rod(root,Vector3(side*.82,1,-.55),Vector3(side*.82,4.3,-.55),.09,gold)
		Art.box(root,Vector3(side*.85,1.8,0),Vector3(.22,.23,1.7),bone)
	Art.crown(root,Vector3(0,3.9,-.55),1.0,gold,Art.material(Color("151216")))
	# Broken ribs frame the northern wall without crossing the exit corridor.
	for side in [-1,1]:
		for i in 3:
			var x: float = side*(8.8+i*2.1)
			Art.rod(self,Vector3(x,-.3,-100),Vector3(x+side*.7,5.6-i*.7,-100),.38,stone)
			Art.rod(self,Vector3(x+side*.7,5.6-i*.7,-100),Vector3(side*6,6.7-i*.4,-101),.18,bone)

func _candelabrum(at: Vector3) -> void:
	Art.rod(self,at,at+Vector3.UP*1.3,.065,gold)
	Art.box(self,at+Vector3.UP*.08,Vector3(.55,.16,.55),stone)
	for side in [-1,0,1]:
		var tip := at+Vector3(side*.27,1.3-abs(side)*.13,0)
		Art.rod(self,at+Vector3.UP*.9,tip,.035,gold)
		Art.rod(self,tip,tip+Vector3.UP*.24,.055,bone)
		Art.ellipsoid(self,tip+Vector3.UP*.31,Vector3(.08,.21,.08),Art.material(Color("ffba64"),false,true))
	var light := OmniLight3D.new()
	light.position = at+Vector3.UP*1.7
	light.light_color = Color("ffbd79")
	light.light_energy = 1.35
	light.omni_range = 5.3
	light.shadow_enabled = at.z < -85
	light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	add_child(light)
	candles.append(light)

func _process(delta: float) -> void:
	clock += delta
	for i in candles.size():
		candles[i].visible = candles[i].global_position.distance_squared_to(world.player.global_position)<20.*20.
		if not candles[i].visible: continue
		var target := 1.35 + .065*sin(clock*3.1+i*2.7) + .025*sin(clock*8.3+i)
		if _absorbing and candles[i].position.z < -85: target *= .48
		candles[i].light_energy = lerpf(candles[i].light_energy,target,1-exp(-delta*4))
	if not is_instance_valid(crown_fx) or not crown_fx.is_visible_in_tree(): return
	# Expand the dark core inside the coronet only during its existing draw phase.
	var size := 0.68 if _absorbing else 0.42
	umbra.scale = umbra.scale.lerp(Vector3(size,size*0.82,size),1.0-exp(-delta*5.5))
	for i in wisps.size():
		var t := fposmod(clock*(.36 if _absorbing else .13)+i/float(wisps.size()),1.0)
		var angle := i*2.4+t*2.7
		var radius := lerpf(1.7 if _absorbing else .9,.15,t)
		wisps[i].position = Vector3(cos(angle)*radius,.12+(1-t)*.45,sin(angle)*radius)
		var inward := -wisps[i].position.normalized()
		wisps[i].quaternion = Quaternion(Vector3.UP,inward)
		wisps[i].scale = Vector3(0.065,0.32,0.065)*sin(t*PI)*(1.0 if _absorbing else 0.54)
