extends Node3D
## Visual-only dressing; reads furnace state without changing a fixture or collider.
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Surfaces = preload("res://scenes/dungeon/level06/civilization_surfaces.gd")
var world: Node3D
var iron := Surfaces.make(Color("5c6264"),1.0)
var bronze := Surfaces.make(Color("81796b"),1.0)
var gold := Surfaces.make(Color("95866a"),1.0)
var bone := Surfaces.make(Color("7c7c73"))
var stone := Surfaces.make(Color("686b66"))
var soot := Surfaces.make(Color("555751"))
var furnace_lights: Array[OmniLight3D] = []
var sparks: CPUParticles3D
var wall_lights: Array[OmniLight3D] = []
var _lit_room: String="?"
var clock := 0.0
var corrosion: ShaderMaterial

func _ready() -> void: _build.call_deferred()
func _build() -> void:
	world=get_parent()
	corrosion=ShaderMaterial.new()
	corrosion.shader=preload("res://scenes/dungeon/level06/night_corrosion.gdshader")
	var floor_material := ShaderMaterial.new()
	floor_material.shader=preload("res://scenes/dungeon/level06/iron_floor.gdshader")
	for node: Node in world.hall.find_children("*","MeshInstance3D",true,false):
		var mesh := node as MeshInstance3D
		var material := mesh.material_override as StandardMaterial3D
		# 留住机关自己的颜色。无光照的水珠、心跳与路标不能统一刷成金属。
		if material == null or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
		# Chimney caps use their own restrained material; tactical lights stay intact.
		if material.emission_enabled and mesh.mesh is CylinderMesh and mesh.mesh.height < .08 and mesh.global_position.y > 2:
			var cap := material.duplicate() as StandardMaterial3D
			cap.emission_energy_multiplier=.32
			cap.albedo_color=Color("aa7549")
			mesh.material_override=cap
		if material.emission_enabled or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
		var body := mesh.get_parent() as StaticBody3D
		var collision := body.get_node_or_null("CollisionShape3D") as CollisionShape3D if body != null else null
		if collision == null and body != null:
			for child in body.get_children():
				if child is CollisionShape3D: collision=child; break
		if collision != null and collision.shape is BoxShape3D and absf(collision.shape.size.y-.48)<.01:
			mesh.material_override=floor_material
		else:
			var color := material.albedo_color
			var is_wall: bool=collision != null and collision.shape is BoxShape3D and absf(collision.shape.size.y-1.15)<.01
			if is_wall:
				mesh.material_override=stone
			else:
				mesh.material_override=bronze if color.r>color.g*1.2 else iron
	# Colonnades and heavy manifolds are entirely outside the authored floor bounds.
	for x in [-18,-8,2,12,22,32,42,52]:
		for side: int in [-1,1]:
			var z: float=side*(26.0 if x<30 else 15.0)
			_pier(Vector3(x,-1,z))
			_pipe(Vector3(x-4,2,z),Vector3(x+4,2,z),.34)
			_pipe(Vector3(x,2,z),Vector3(x,4.3,z),.25)
	for side: int in [-1,1]:
		for x in [15,26,38,46,54]:
			var at:=Vector3(x,.7,side*(10.85 if x<30 else 12.35))
			Art.box(self,at,Vector3(1.9,.88,.05),iron)
			for i in 5: Art.box(self,at+Vector3(-.72+i*.36,0,-.035),Vector3(.035,.72,.025),bronze)
			Art.ring(self,at+Vector3(0,0,-.05),.25,.028,bone).rotation.x=PI/2
	# Brass pressure collars remain attached to the real moving press.
	for z in [-2.1,2.1]:
		Art.ring(world.press,Vector3(.0,.7,z),.33,.04,gold).rotation.z=PI/2
	for z in [-1.65,1.65]:
		_pipe(Vector3(47,.5,z),Vector3(58,1.4,signf(z)*7),.63)
		var glow := OmniLight3D.new()
		glow.position=Vector3(48,1.9,z)
		glow.light_color=Color("edc18a")
		glow.light_energy=.95
		glow.omni_range=5.5
		glow.shadow_enabled=true
		glow.omni_shadow_mode=OmniLight3D.SHADOW_CUBE
		add_child(glow)
		furnace_lights.append(glow)
	_civilization_lighting()
	_local_wound()
	for source: Node in world.fire_core.get_children():
		if source is OmniLight3D:
			source.light_energy=2.0
			source.light_color=Color("edc18a")
	_particles()
	_exhaust_hall()
	_batch_shell()
	set_meta("visual_only",true)

func _exhaust_hall() -> void:
	Art.box(self,Vector3(18,-5,0),Vector3(96,2,70),soot)
	for x in [32,40,48,56]:
		Art.box(self,Vector3(x,3,-28),Vector3(1.7,8,1.8),soot)
		for side: int in [-1,1]: Art.box(self,Vector3(x+side*.65,3,-27),Vector3(.18,6,.15),bone)
		Art.box(self,Vector3(x,6.7,-28),Vector3(2.2,.35,2.2),bone)
		if x<56:
			for i in 6:
				var a:=float(i)/6
				var b:=float(i+1)/6
				Art.rod(self,Vector3(x+a*8,6.4+sin(a*PI)*2.3,-28),Vector3(x+b*8,6.4+sin(b*PI)*2.3,-28),.22,bone)
		var center:=Vector3(x+3.4,-1,-31)
		Art.rod(self,center,center+Vector3.UP*7,2.0,iron,.82)
		for y in [1,3,5.8]: Art.ring(self,center+Vector3.UP*y,2.02-y*.05,.075,bronze)
		_pipe(center+Vector3.UP*5,Vector3(x+3.4,5,-27.6),.55)

func _civilization_lighting() -> void:
	var warm := Art.material(Color("eed8b3"),false,true)
	warm.emission_energy_multiplier=.45
	for x in [-20,-8,4,12,25,34,46,54]:
		for side: int in [-1,1]:
			var z: float=side*(4.65 if x<12 else (10.35 if x<30 else 11.85))
			var origin:=Vector3(x,0,z)
			Art.rod(self,origin,origin+Vector3.UP*2.0,.07,bronze)
			Art.box(self,origin+Vector3.UP*1.75,Vector3(.55,.75,.23),bone)
			Art.box(self,origin+Vector3.UP*1.77+Vector3(0,0,-side*.14),Vector3(.22,.46,.025),warm)
			for i in 3:
				var rune:=Art.box(self,origin+Vector3((i-1)*.13,1.76,-side*.17),Vector3(.025,.20,.015),gold)
				rune.rotation.z=(i-1)*.3
			var source:=OmniLight3D.new()
			source.position=origin+Vector3(0,2.1,-side*.5)
			source.light_color=Color("f1dab5")
			source.light_energy=.65
			source.omni_range=5.0
			add_child(source)
			wall_lights.append(source)

func _local_wound() -> void:
	# Move with the existing dangerous strip; regular dark floors remain ordinary floors.
	for side: int in [-1,1]:
		Art.rod(world.hazard,Vector3(side*.57,.06,-3.2),Vector3(side*.57,.06,3.2),.045,corrosion)
	var mist:=CPUParticles3D.new()
	mist.name="LocalizedWoundMist"
	mist.emitting=false
	mist.amount=18
	mist.lifetime=2.0
	mist.position.y=.12
	mist.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents=Vector3(.58,.04,3.1)
	mist.direction=Vector3.UP
	mist.spread=30
	mist.gravity=Vector3(0,.03,0)
	mist.initial_velocity_min=.05
	mist.initial_velocity_max=.18
	mist.scale_amount_min=.10
	mist.scale_amount_max=.23
	var quad:=SphereMesh.new()
	quad.radius=.5
	quad.height=1
	mist.mesh=quad
	mist.material_override=Art.material(Color(.09,.055,.12,.17))
	world.hazard.add_child(mist)

func _pipe(a: Vector3,b: Vector3,radius: float) -> void:
	Art.rod(self,a,b,radius,iron if radius>.5 else bronze)
	var axis: Vector3=(b-a).normalized()
	for t in [.08,.48,.92]:
		var collar:=Art.ring(self,a.lerp(b,t),radius*1.06,radius*.11,bronze)
		collar.quaternion=Quaternion(Vector3.UP,axis)
		for i in 6:
			var normal:=axis.cross(Vector3.FORWARD).normalized()
			if normal.length()<.1: normal=Vector3.RIGHT
			normal=normal.rotated(axis,i*TAU/6)
			Art.ellipsoid(self,a.lerp(b,t)+normal*radius*1.12,Vector3.ONE*.09,iron)

func _pier(at: Vector3) -> void:
	var root:=Node3D.new()
	root.name="AncientFoundryPier"
	add_child(root,true)
	root.position=at
	Art.box(root,Vector3(0,.4,0),Vector3(2.2,.8,2.2),soot)
	Art.rod(root,Vector3(0,.8,0),Vector3(0,6,0),.62,stone)
	for side: int in [-1,1]:
		Art.box(root,Vector3(side*.58,3.1,0),Vector3(.16,4.4,.74),bone)
		Art.rod(root,Vector3(side*.6,5.3,0),Vector3(side*1.5,6.4,0),.18,bone)
	for y in [1,4.7,5.8]: Art.ring(root,Vector3(0,y,0),.71,.055,bronze)
	Art.box(root,Vector3(0,6.1,0),Vector3(1.8,.3,1.8),bone)

func _particles() -> void:
	sparks=CPUParticles3D.new()
	sparks.name="FurnaceAsh"
	sparks.position=Vector3(47,3.2,0)
	sparks.amount=34
	sparks.lifetime=3.4
	sparks.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius=1.3
	sparks.direction=Vector3.UP
	sparks.spread=25
	sparks.gravity=Vector3(0,.08,0)
	sparks.initial_velocity_min=.25
	sparks.initial_velocity_max=.65
	sparks.scale_amount_min=.012
	sparks.scale_amount_max=.035
	sparks.color=Color("c38b57")
	var quad:=SphereMesh.new()
	quad.radius=.5
	quad.height=1
	sparks.mesh=quad
	sparks.material_override=Art.material(Color("ad7748"),false,true)
	add_child(sparks)

func _batch_shell() -> void:
	var surfaces: Dictionary={}
	var materials: Dictionary={}
	for node: Node in find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		var id:=mesh.material_override.get_instance_id()
		if not surfaces.has(id):
			var surface:=SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[id]=surface
			materials[id]=mesh.material_override
		surfaces[id].append_from(mesh.mesh,0,global_transform.affine_inverse()*mesh.global_transform)
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	for id: int in surfaces:
		var merged:=MeshInstance3D.new()
		merged.mesh=surfaces[id].commit()
		merged.material_override=materials[id]
		add_child(merged)

func _process(delta: float) -> void:
	if world == null: return
	clock+=delta
	var stopped: bool=world.returning
	var nearby:bool=world.current=="D"
	if world.current!=_lit_room:
		_lit_room=world.current
		for fixture in wall_lights:
			fixture.visible=world.zone_at(Vector2(fixture.position.x,fixture.position.z))==_lit_room
	for i in furnace_lights.size():
		furnace_lights[i].visible=nearby
		if not nearby: continue
		var energy:=.95+sin(clock*2.4+i)*.08
		furnace_lights[i].light_energy=lerpf(furnace_lights[i].light_energy,.04 if stopped else energy,minf(1,delta*2))
	if sparks != null: sparks.emitting=nearby and not stopped
	var mist:=world.hazard.get_node_or_null("LocalizedWoundMist") as CPUParticles3D
	if mist != null: mist.emitting=nearby and world.vented and not stopped
