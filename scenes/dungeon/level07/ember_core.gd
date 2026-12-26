extends Node3D
## All animation uses the cinematic clock so pause and replay stay synchronized.
var layers: Array[ShaderMaterial]=[]
var rings: Array[Node3D]=[]
var motes: Array[MeshInstance3D]=[]
var feeds:=ImmediateMesh.new()
var light:=OmniLight3D.new()
var mineral:=Node3D.new()
var relic:=Node3D.new()
var ribbon:=StandardMaterial3D.new()
var power:=0.

func _ready() -> void:
	add_child(relic)
	relic.add_child(mineral)
	var halo:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(3.6,3.6)
	halo.mesh=quad
	var aura:=ShaderMaterial.new()
	aura.shader=preload("res://scenes/dungeon/level07/ember_aura.gdshader")
	halo.material_override=aura
	halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	relic.add_child(halo)
	var sphere:=SphereMesh.new()
	sphere.radial_segments=24
	sphere.rings=18
	for i in 3:
		var shell:=MeshInstance3D.new()
		shell.mesh=sphere
		shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://scenes/dungeon/level07/ember_shard.gdshader")
		mat.set_shader_parameter("layer",float(i))
		mat.render_priority=90+i
		layers.append(mat)
		shell.material_override=mat
		shell.extra_cull_margin=1.
		mineral.add_child(shell)
	var gold:=StandardMaterial3D.new()
	gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color=Color("d5c399")
	gold.emission_enabled=true
	gold.emission=Color(.18,.13,.065)
	for i in 3:
		var arc:=preload("res://addons/ziyuan_level07/art.gd").arc(relic,Vector3.ZERO,.62+.13*i,0.,5.65,.014,gold)
		rings.append(arc)
		if i==1:
			for j in 8:
				var a:=TAU*j/8.
				var mark:=preload("res://addons/ziyuan_level07/art.gd").drop(arc,Vector3(cos(a),sin(a),0)*.75,Vector3(.085,.026,.023),gold)
				mark.rotation.z=a
	var spark:=SphereMesh.new()
	spark.radial_segments=6
	spark.rings=4
	for i in 36:
		var mote:=MeshInstance3D.new()
		mote.mesh=spark
		mote.material_override=gold
		mote.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		relic.add_child(mote)
		motes.append(mote)
	light.light_color=Color("edcf98")
	light.omni_attenuation=1.35
	add_child(light)
	ribbon.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ribbon.vertex_color_use_as_albedo=true
	ribbon.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	ribbon.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh:=MeshInstance3D.new()
	mesh.mesh=feeds
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)

func sample(t: float, lamps: Array, view: Basis) -> void:
	feeds.clear_surfaces()
	power=0.
	for i in 3:
		var age:=t-8.1-i*1.75
		power+=smoothstep(2.,3.,age)/3.
		if age<=0. or age>=6.: continue
		var start:=to_local(lamps[i].global_position+Vector3.UP*2.25)
		var side:=start.cross(Vector3.UP).normalized()
		var width_dir:=view.z.cross(start).normalized()
		var front:=smoothstep(0.,2.6,age)
		var tail:=smoothstep(3.,6.,age)
		for strand in 2:
			feeds.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ribbon)
			for j in 49:
				var u:=lerpf(tail,front,j/48.)
				var phase:=u*13.-age*4.+i*2.1
				var p:=start*(1.-u)+(Vector3.UP*(1.1+.22*cos(phase))+side*(.55+.3*sin(phase)))*sin(PI*u)
				var w:=(.11 if strand==0 else .032)*sin(PI*j/48.)*(front-tail)
				var color:=Color(.47,.69,.93,.51) if strand==0 else Color(1.,.84,.53,.95)
				color.a*=.75+.25*cos(phase)
				feeds.surface_set_color(color)
				feeds.surface_add_vertex(p-width_dir*w)
				feeds.surface_add_vertex(p+width_dir*w)
			feeds.surface_end()
	var lift:=smoothstep(4.,9.,t)
	var beat:=1.+.024*sin(t*1.1)
	relic.scale=Vector3.ONE*(.22+.32*lift+.77*power)*beat
	mineral.rotation=Vector3(.09*sin(t*.53),t*.33,.1*cos(t*.42))
	for mat in layers:
		mat.set_shader_parameter("clock",t)
		mat.set_shader_parameter("charge",power)
	for i in rings.size():
		var pledge:=smoothstep(26.,31.,t)
		rings[i].rotation=Vector3(lerpf(.45+i*.4,1.17+i*.12,pledge)+.09*sin(t*.52+i),i*.9+t*.13,t*(.24+i*.08))
		rings[i].scale=Vector3.ONE*maxf(.001,smoothstep(6.+i*2.,9.+i*2.,t))
	for i in motes.size():
		var f:=fposmod(t*(.16+.013*(i%7))+i*.618,1.)
		var a:=i*2.4+t*.64+f*2.
		motes[i].position=Vector3(cos(a)*(.56+.57*f),f*1.85-.48,sin(a)*(.56+.57*f))
		motes[i].scale=Vector3(.024,.034,.024)*sin(PI*f)*lift
	light.omni_range=2.6+3.2*lift+3.6*power
	light.light_energy=(.24+.86*lift+4.5*power)*beat*beat
