extends Node3D
## Decoration only: all lamp, curtain, story, combat and ending state belongs to night.gd.
const Art = preload("res://addons/ziyuan_level05/art.gd")
const NightVisual = preload("res://addons/ziyuan_level07/visual.gd")
const STONE = preload("res://scenes/dungeon/level07/sanctum_stone.gdshader")
var world: Node3D
var slate := surface("495966")
var stone := surface("737a79")
var limestone := surface("898b81")
var bronze := surface("7d7c70",1.)
var pale_gold := surface("978c70",1.)
var floor_stone := surface("505e68",0.,1.)
var cavern_stone := surface("303f4a")
var moon := emission("7aafbd",.32)
var ember := emission("cfb786",.40)
var lake: MeshInstance3D
var core: Node3D
var core_light: OmniLight3D
var core_rings: Array[Node3D] = []
var lamp_dressings: Array[Node3D] = []
var lamp_lights: Array[OmniLight3D] = []
var floaters: Array[Node3D] = []
var residents: Array[Node3D] = []
var actor_views: Dictionary = {}
var accord: Node3D
var pact_light: OmniLight3D
var dust: CPUParticles3D
var elapsed := 0.
var _reconciled := false
var _wounded := false
var victory_calm := -1.0
var victory_lighting := false
var victory_lamps := Vector3.ZERO
var victory_core := .65

static func surface(hex: String,metal:=0.,paving:=0.) -> ShaderMaterial:
	var result:=ShaderMaterial.new()
	result.shader=STONE
	result.set_shader_parameter("tint",Color(hex))
	result.set_shader_parameter("metal",metal)
	result.set_shader_parameter("paving",paving)
	return result

static func emission(hex: String,power: float) -> StandardMaterial3D:
	var result:=Art.material(Color(hex),false,true)
	result.albedo_color=Color(hex).darkened(.52)
	result.emission_energy_multiplier=power
	result.roughness=.82
	return result

func _ready() -> void: _build.call_deferred()

func _build() -> void:
	world=get_parent()
	_environment()
	_existing_surfaces()
	_lake_and_island()
	_geological_outcrops()
	_routes()
	for i in 3: _lamp_shrine(i)
	_vault()
	_floating_islands()
	_heart()
	_residents()
	_story_props()
	_actors()
	_drifting_motes()
	_batch_static()
	set_meta("visual_only",true)

func _environment() -> void:
	var env: Environment=world.get_node("WorldEnvironment").environment
	env.background_color=Color("101c2a")
	env.ambient_light_color=Color(.76,.83,.91)
	env.ambient_light_energy=.43
	env.reflected_light_source=2
	env.fog_light_color=Color("344856")
	env.fog_light_energy=.42
	env.fog_density=.0022
	env.fog_height=-2.2
	env.fog_height_density=.035
	var sun: DirectionalLight3D=world.get_node("Sun")
	sun.light_color=Color(.86,.92,1.)
	sun.light_energy=.42

func _existing_surfaces() -> void:
	for node: Node in world.hall.find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		var material:=mesh.material_override as StandardMaterial3D
		if material!=null and mesh.mesh is CylinderMesh and material.albedo_color.is_equal_approx(Color("517b95")):
			mesh.hide()
			continue
		if mesh.mesh is SphereMesh and is_equal_approx(mesh.position.y,.038):
			mesh.material_override=moon
		if material==null or material.emission_enabled or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: continue
		if mesh.mesh is CylinderMesh and mesh.mesh.bottom_radius>17.:
			mesh.material_override=floor_stone
		elif mesh.mesh is CylinderMesh and mesh.mesh.top_radius<mesh.mesh.bottom_radius*.15:
			mesh.material_override=slate
			# Distant ice-like spikes are replaced by suspended, rounded strata.
			mesh.hide()
		else:
			var color:=material.albedo_color
			mesh.material_override=bronze if color.r>color.b*1.15 else stone

func _lake_and_island() -> void:
	var water:=PlaneMesh.new()
	water.size=Vector2(400,400)
	water.subdivide_width=40
	water.subdivide_depth=40
	var material:=ShaderMaterial.new()
	material.shader=preload("res://scenes/dungeon/level07/night_lake.gdshader")
	lake=Art.mesh(self,water,Vector3(0,-1.85,0),material)
	lake.name="DeepNightLake"
	for tier in 3:
		Art.rod(self,Vector3(0,-2.3-tier*1.2,0),Vector3(0,-1.25-tier*1.2,0),18.4+tier*.9,slate,.97)
	for i in 48:
		var a:=TAU*i/48.
		var p:=Vector3(cos(a),0,sin(a))*17.85
		Art.box(self,p+Vector3.DOWN*.50,Vector3(.28,1.0,.40),stone).rotation.y=-a
		if i%4==0:
			Art.box(self,p+Vector3.DOWN*.15,Vector3(.12,.18,.08),moon).rotation.y=-a
	for radius in [17.1,17.8]: Art.ring(self,Vector3.DOWN*.12,radius,.06,stone)

func _routes() -> void:
	for i in 3:
		var target: Vector3=world.pos(world.LAMPS[i])
		var direction:=target.normalized()
		var side:=direction.cross(Vector3.UP)
		# Flush inlays mark three routes without adding a step or changing the collision floor.
		for row in 12:
			var p:=direction*lerpf(3.1,target.length()+2.8,row/11.)
			for offset: float in [-.52,.52]:
				var tile:=Art.box(self,p+side*offset+Vector3.UP*.012,Vector3(.88,.018,.82),stone)
				tile.rotation.y=atan2(direction.x,direction.z)
		for sign_: float in [-1,1]:
			Art.rod(self,direction*3.2+side*sign_*1.05+Vector3.UP*.035,
				direction*(target.length()+2.6)+side*sign_*1.05+Vector3.UP*.035,.021,bronze)
		for j in 5:
			var p:=direction*(4.+j*1.12)
			Art.box(self,p+Vector3.UP*.045,Vector3(.085,.018,.11),moon).rotation.y=atan2(direction.x,direction.z)
	for r in [3.0,3.14,9.7,10.0,14.8]: Art.ring(self,Vector3.UP*.024,r,.026,bronze if r<4 else stone)
	for i in 72:
		var d:=Vector3(cos(i*TAU/72),0,sin(i*TAU/72))
		Art.rod(self,d*9.74+Vector3.UP*.035,d*(9.94 if i%6 else 10.22)+Vector3.UP*.035,.018,limestone)

func _lamp_shrine(index: int) -> void:
	var at: Vector3=world.pos(world.LAMPS[index])
	var direction:=at.normalized()
	var side:=direction.cross(Vector3.UP)
	var shrine:=Node3D.new()
	shrine.name="AncientLampShrine%d" % (index+1)
	add_child(shrine)
	lamp_dressings.append(shrine)
	for radius in [1.35,2.05,2.45]: Art.ring(shrine,at+Vector3.UP*.025,radius,.055,limestone if radius<2 else slate)
	for sign_: float in [-1,1]:
		var base:=at+direction*1.2+side*sign_*1.6
		Art.box(shrine,base+Vector3.UP*.12,Vector3(.80,.24,.80),slate)
		Art.rod(shrine,base+Vector3.UP*.24,base+Vector3.UP*3.1,.24,stone,.87)
		for height in [.45,2.75,3.12]: Art.ring(shrine,base+Vector3.UP*height,.28,.035,bronze)
		Art.box(shrine,base+Vector3.UP*3.22,Vector3(.7,.20,.7),limestone)
	var center:=at+direction*1.2
	for i in 16:
		var a:=PI*i/16.
		var b:=PI*(i+1)/16.
		Art.rod(shrine,center+side*cos(a)*1.6+Vector3.UP*(3.3+sin(a)*1.0),center+side*cos(b)*1.6+Vector3.UP*(3.3+sin(b)*1.0),.12,stone)
	for i in 8:
		var a:=i*TAU/8.
		var p:=at+Vector3(cos(a),0,sin(a))*1.82
		Art.box(shrine,p+Vector3.UP*.046,Vector3(.08,.028,.16),pale_gold).rotation.y=-a
	var source:=_light(at+Vector3.UP*2.25,Color("d5c399"),.0,5.5)
	lamp_lights.append(source)
	# Soften the existing flame only; its visibility remains controlled by the real lamp state.
	for node in world.lamps[index].get_children():
		if node is OmniLight3D:
			node.light_energy=1.15
			node.light_color=Color("d9c69d")
		if node is MeshInstance3D: node.material_override=ember

func _vault() -> void:
	var crown:=Vector3(0,24,-22)
	# Geological enclosure behind the architectural vault, never above the player camera.
	for i in 21:
		var angle:=PI-.18+i*(PI+.36)/20.
		var at:=Vector3(cos(angle)*53.,8.,sin(angle)*53.-10.)
		_rock(self,at,Vector3(9.,14.+2.*sin(i*2.1),8.),cavern_stone,i+93)
		_rock(self,at+Vector3(0,12.,-3.),Vector3(8.,7.,7.),cavern_stone,i+156)
	for i in 13:
		var angle:=PI+i*PI/12.
		var p:=Vector3(cos(angle)*34.,-2.,sin(angle)*34.-5.)
		Art.box(self,p+Vector3.UP*.8,Vector3(3.0,1.6,3.),slate)
		Art.rod(self,p+Vector3.UP*1.6,p+Vector3.UP*10.5,.78,slate,.80)
		for offset: float in [-.54,.54]:
			Art.box(self,p+Vector3(offset,6.,.7),Vector3(.18,7.3,.14),stone)
		for height in [2.,9.8,10.7]: Art.ring(self,p+Vector3.UP*height,.90,.08,bronze)
		Art.box(self,p+Vector3.UP*11.,Vector3(2.4,.45,2.4),stone)
		var top:=p+Vector3.UP*11.2
		for j in 12:
			var a:=j/12.
			var b:=(j+1)/12.
			var pa:=top.lerp(crown,a)+Vector3.UP*sin(a*PI)*4.3
			var pb:=top.lerp(crown,b)+Vector3.UP*sin(b*PI)*4.3
			Art.rod(self,pa,pb,.22,stone)
		if i<12:
			var next_angle:=PI+(i+1)*PI/12.
			var next:=Vector3(cos(next_angle)*34.,9.2,sin(next_angle)*34.-5.)
			for j in 10:
				var a:=j/10.
				var b:=(j+1)/10.
				Art.rod(self,top.lerp(next,a)+Vector3.UP*sin(a*PI)*2.8,top.lerp(next,b)+Vector3.UP*sin(b*PI)*2.8,.18,stone)
		if i%2==0:
			Art.box(self,p+Vector3(0,7.,.85),Vector3(.20,1.6,.06),moon)
			_light(p+Vector3(0,7.,3.),Color("8baec0"),1.0,12.)
	# A distant half-dome of stone panels; the playable ceiling stays open to the camera.
	for i in 20:
		var a:=PI+i*PI/20.
		var b:=PI+(i+1)*PI/20.
		var bottom_a:=Vector3(cos(a)*43.,-6.,sin(a)*43.-9.)
		var bottom_b:=Vector3(cos(b)*43.,-6.,sin(b)*43.-9.)
		var mid_a:=Vector3(cos(a)*35.,17.,sin(a)*35.-14.)
		var mid_b:=Vector3(cos(b)*35.,17.,sin(b)*35.-14.)
		_panel([bottom_a,bottom_b,mid_b,mid_a],cavern_stone)
		_panel([mid_a,mid_b,crown+Vector3(0,4.,-2.)],cavern_stone)
	for r in [2.5,3.1]: Art.ring(self,crown,r,.10,bronze)
	for i in 24:
		var a:=i*TAU/24.
		Art.ellipsoid(self,crown+Vector3(cos(a)*2.8,-.1,sin(a)*2.8),Vector3.ONE*.10,moon)

func _panel(points: Array,material: Material) -> void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for p: Vector3 in [points[0],points[i],points[i+1]]: tool.add_vertex(p)
	tool.generate_normals()
	Art.mesh(self,tool.commit(),Vector3.ZERO,material)

func _floating_islands() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=7026
	for i in 22:
		var angle:=i*TAU/22.
		var radius:=rng.randf_range(36.,46.)
		var p:=Vector3(cos(angle)*radius,rng.randf_range(.4,6.),sin(angle)*radius)
		var root:=Node3D.new()
		root.name="FloatingStrata"
		root.position=p
		root.set_meta("rest_height",p.y)
		add_child(root,true)
		floaters.append(root)
		var size:=rng.randf_range(1.2,3.2)
		_rock(root,Vector3.ZERO,Vector3(size,size*.54,size*.74),slate,i)
		_rock(root,Vector3(0,.18,0),Vector3(size*.88,size*.30,size*.72),stone,i+37)
		if i%3==0:
			Art.ring(root,Vector3.UP*.30,size*.45,.018,bronze)
			Art.ellipsoid(root,Vector3(0,.4,0),Vector3(.08,.24,.08),moon)

func _geological_outcrops() -> void:
	var points: Array[Vector2]=world.Ice.OUTCROPS
	for i in points.size():
		var at: Vector3=world.pos(points[i])
		_rock(self,at+Vector3.UP*.42,Vector3(.84,.70,.78),slate,i+120)
		_rock(self,at+Vector3(.12,.86,0),Vector3(.62,.30,.59),stone,i+180)

func _rock(parent: Node3D,at: Vector3,size: Vector3,material: Material,seed_: int) -> void:
	var sphere:=SphereMesh.new()
	sphere.radial_segments=12
	sphere.rings=6
	sphere.radius=1.
	sphere.height=2.
	var arrays:=sphere.get_mesh_arrays()
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p:=vertices[i]
		vertices[i]=p*(1.+.13*sin(p.x*8.+p.z*7.+seed_)) * size
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var geometry:=ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	Art.mesh(parent,geometry,at,material)

func _heart() -> void:
	core=Node3D.new()
	core.name="NightHeart"
	add_child(core)
	for radius in [1.05,1.9,2.45]: Art.ring(core,Vector3.UP*.055,radius,.06,stone)
	for i in 8:
		var a:=i*TAU/8.
		var d:=Vector3(cos(a),0,sin(a))
		var petal:=Art.box(core,d*1.7+Vector3.UP*.06,Vector3(.30,.09,.62),limestone)
		petal.rotation.y=PI/2-a
		Art.rod(core,d*.70+Vector3.UP*.08,d*1.25+Vector3.UP*.08,.022,moon)
	Art.ellipsoid(core,Vector3.UP*.40,Vector3(.38,.56,.38),emission("426e7d",.22))
	for i in 3:
		var ring:=Art.ring(core,Vector3.UP*.43,.78+i*.18,.017,bronze if i==1 else moon)
		ring.rotation=Vector3(.45+i*.4,i*.9,.2)
		core_rings.append(ring)
	core_light=_light(Vector3(0,1.7,0),Color("8ebfc9"),.6,6.)
	pact_light=_light(Vector3(0,4.,0),Color("ddcda9"),0.,10.)

func _residents() -> void:
	var positions: Array[Vector2]=[Vector2(-9.7,3.2),Vector2(-1.6,-9.3),world.XIAOMAN_START]
	var colors: Array[String]=["59677b","526f75","77756b"]
	for i in 3:
		var resident: Node3D
		for node in world.hall.get_children():
			if node is Node3D and node.position.distance_to(world.pos(positions[i]))<.01:
				resident=node
				break
		if resident==null: continue
		for child in resident.get_children():
			if child is MeshInstance3D: child.hide()
		var figure:=Node3D.new()
		figure.name=["FirstKeeper","SecondKeeper","Xiaoman"][i]
		resident.add_child(figure)
		residents.append(figure)
		var robe:=surface(colors[i])
		var skin:=surface("ac9683")
		var hair:=surface("4b4c4b")
		Art.cloth(figure,Vector3.UP*1.18,.26,.51,1.05,robe)
		Art.ellipsoid(figure,Vector3.UP*1.3,Vector3(.62,.48,.42),robe)
		var head:=Node3D.new()
		head.name="Head"
		head.position=Vector3.UP*1.50
		figure.add_child(head)
		Art.ellipsoid(head,Vector3.UP*.17,Vector3(.38,.47,.37),skin)
		Art.ellipsoid(head,Vector3(0,.32,-.04),Vector3(.43,.26,.40),hair)
		# Shoulder-height pivot keeps both arms, hands and their lantern connected.
		var offering:=Node3D.new()
		offering.name="Offering"
		offering.position=Vector3.UP*1.34
		figure.add_child(offering)
		for side: float in [-1,1]:
			var leg:=Node3D.new()
			leg.name="LegL" if side<0 else "LegR"
			leg.position=Vector3(side*.12,.42,0)
			figure.add_child(leg)
			Art.rod(leg,Vector3(0,-.40,0),Vector3(0,-.08,0),.09,slate)
			Art.rod(offering,Vector3(side*.29,0,0),Vector3(side*.34,-.29,.18),.105,robe)
			Art.rod(offering,Vector3(side*.34,-.29,.18),Vector3(side*.16,-.30,.35),.085,robe)
			Art.ellipsoid(offering,Vector3(side*.16,-.30,.35),Vector3(.13,.15,.14),skin)
			if i==2: Art.ellipsoid(head,Vector3(side*.19,.29,-.09),Vector3(.16,.18,.18),hair)
		Art.ring(figure,Vector3.UP*.96,.27,.025,bronze)
		Art.rod(offering,Vector3(0,-.42,.36),Vector3(0,-.15,.36),.11,bronze)
		Art.ellipsoid(offering,Vector3(0,-.22,.38),Vector3(.12,.20,.12),ember)
		if i<2:
			Art.cloth(figure,Vector3(0,1.73,-.16),.22,.33,.45,robe)
			Art.box(figure,Vector3(0,1.17,.24),Vector3(.08,.18,.035),pale_gold)
		_light(resident.position+Vector3(0,1.7,1.),Color("c1d1d2"),.45,2.8)

func _story_props() -> void:
	for mote: Node3D in [world.memory,world.spark,world.ember]:
		for part in mote.get_children():
			if part is MeshInstance3D: part.material_override=ember if mote==world.spark else moon
			elif part is OmniLight3D:
				part.light_energy=.65
				part.light_color=Color("d2bf99") if mote==world.spark else Color("8aafb9")
	var wound_glow:=emission("916f8f",.25)
	for node in world.hall.get_children():
		if node is Node3D and node.position.distance_to(world.pos(world.RIFT))<.01:
			for part in node.get_children():
				if part is MeshInstance3D:
					var previous:=part.material_override as StandardMaterial3D
					if previous!=null and previous.emission_enabled: part.material_override=wound_glow
				elif part is OmniLight3D:
					part.light_color=Color("9a7d9c")
					part.light_energy=.8
	for surge in world.surge: surge.material_override=wound_glow
	# Add detailing to the real moving curtain, not to a detached substitute.
	for child in world.curtain.get_children():
		if child is MeshInstance3D:
			var previous:=child.material_override as StandardMaterial3D
			child.material_override=ember if previous!=null and previous.emission_enabled else slate
	for offset: float in [-1.,1.]:
		Art.rod(world.curtain,Vector3(0,.25,offset*1.50),Vector3(0,2.8,offset*1.50),.055,bronze)
	for i in 7:
		Art.box(world.curtain,Vector3(.09,1.72,i*.39-1.17),Vector3(.018,.36,.027),moon)
	# The conversation with Li is conveyed by three converging, restrained signal threads.
	var signal_root:=Node3D.new()
	signal_root.name="SummitSignal"
	core.add_child(signal_root)
	for i in 3:
		var at: Vector3=world.pos(world.LAMPS[i],.07)
		Art.rod(signal_root,at,Vector3(0,.1,0),.014,moon)
	signal_root.hide()

func _actors() -> void:
	for actor in world.actors:
		for child in actor.model.get_children():
			if child is VisualInstance3D or child is Node3D: child.hide()
		var view:=NightVisual.new()
		view.enemy_id="hui" if actor.chief else "light_devourer"
		view.name="SanctumAppearance"
		actor.model.add_child(view)
		# The old hollow's scale is baked into its root; use world-scale dimensions here.
		view.scale=Vector3.ONE*(.78 if actor.chief else .85)/actor.model.scale.x
		view.rotation.y=PI
		actor_views[actor]=view
		actor.flare.light_color=Color("7da7bd")
	# The peaceful presence is visual only; it appears after the actual shell is broken.
	accord=NightVisual.new()
	accord.enemy_id="hui"
	accord.name="HuiAtPeace"
	accord.scale=Vector3.ONE*.78
	accord.position=Vector3(0,0,-1.65)
	accord.rotation.y=PI
	add_child(accord)
	accord.hide()

func begin_standoff() -> void:
	# Continue the real defeated body's position and silhouette, without a second spawn.
	_reconciled=true
	accord.global_transform=actor_views[world.boss].global_transform
	accord.show()
	accord.wound()
	var source: Node3D=actor_views[world.boss].get_node("Body")
	accord.get_node("Body").transform=source.transform
	for joint_name in ["Crown","MantleL","MantleR","ShellL","ShellR"]:
		accord.get_node("Body/"+joint_name).transform=source.get_node(joint_name).transform

func _light(at: Vector3,color: Color,power: float,radius: float) -> OmniLight3D:
	var source:=OmniLight3D.new()
	source.position=at
	source.light_color=color
	source.light_energy=power
	source.omni_range=radius
	add_child(source)
	return source

func _drifting_motes() -> void:
	dust=CPUParticles3D.new()
	dust.name="QuietLakeMotes"
	dust.amount=44
	dust.lifetime=14.
	dust.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents=Vector3(16,3,16)
	dust.position.y=2.
	dust.gravity=Vector3(0,.002,0)
	dust.direction=Vector3.UP
	dust.spread=180.
	dust.initial_velocity_min=.015
	dust.initial_velocity_max=.05
	dust.scale_amount_min=.009
	dust.scale_amount_max=.025
	var mesh:=SphereMesh.new()
	mesh.radius=.5
	mesh.height=1.
	dust.mesh=mesh
	dust.material_override=moon
	add_child(dust)

func _batch_static() -> void:
	var surfaces: Dictionary={}
	var materials: Dictionary={}
	for node: Node in find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		if mesh==lake or core.is_ancestor_of(mesh) or accord.is_ancestor_of(mesh): continue
		if floaters.any(func(f): return f.is_ancestor_of(mesh)): continue
		var key:=mesh.material_override.get_instance_id()
		if not surfaces.has(key):
			var tool:=SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[key]=tool
			materials[key]=mesh.material_override
		surfaces[key].append_from(mesh.mesh,0,global_transform.affine_inverse()*mesh.global_transform)
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	for key: int in surfaces:
		Art.mesh(self,surfaces[key].commit(),Vector3.ZERO,materials[key])

func _process(delta: float) -> void:
	if world==null: return
	elapsed+=delta
	# 外围三个独立房间看不到湖面光尘。回到古灯区后恢复。
	var on_lake:bool=not world.route.RAD.has(world.current) or victory_lighting
	if dust.emitting!=on_lake: dust.emitting=on_lake
	if not on_lake:
		core_light.hide()
		pact_light.hide()
		for source in lamp_lights: source.hide()
		return
	core_light.show()
	pact_light.show()
	for i in floaters.size():
		floaters[i].position.y=floaters[i].get_meta("rest_height")+sin(elapsed*.18+i*1.7)*.13*(1.-maxf(0.,victory_calm))
	for i in 3:
		lamp_lights[i].visible=world.lamps[i].visible or victory_lighting
		lamp_lights[i].light_energy=lerpf(lamp_lights[i].light_energy,.5 if world.lamps[i].visible else .0,minf(1,delta*2.))
	for i in core_rings.size(): core_rings[i].rotation.y+=delta*(.035+i*.009)*(1.-maxf(0.,victory_calm))
	var linked: bool=world.route.shortcuts
	core.get_node("SummitSignal").visible=linked and not victory_lighting
	core_light.light_energy=lerpf(core_light.light_energy,1.05 if linked else .6,minf(1,delta))
	pact_light.light_energy=lerpf(pact_light.light_energy,.85 if world.soothed else .0,minf(1,delta))
	if victory_lighting:
		core_light.light_energy=lerpf(.25,victory_core,victory_calm)
		for i in lamp_lights.size(): lamp_lights[i].light_energy=victory_lamps[i]
	for actor: Node3D in actor_views:
		var view: Node3D=actor_views[actor]
		if actor.is_encounter_active():
			var t: float=1.-actor.wind/maxf(.01,actor.duration)
			view.pose(1 if actor.wind>0 else 0,t if actor.wind>0 else 0.,actor.velocity.length(),delta)
			if actor.chief and actor.phase==2 and not _wounded:
				_wounded=true
				view.wound()
	if world.boss.is_dead() and not _reconciled:
		_reconciled=true
		accord.show()
		accord.fall()
