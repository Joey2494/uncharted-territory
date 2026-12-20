extends Node3D
## Ephemeral shot lighting. Sampled by the existing reel clock, including pauses.
const GLOW = preload("res://scenes/dungeon/level07/cinema_glow.gdshader")
const FRAME = preload("res://scenes/dungeon/level07/cinema_frame.gdshader")
var lamps: Array[MeshInstance3D]=[]
var keeper: MeshInstance3D
var rim: OmniLight3D
var fill: OmniLight3D
var veil: MeshInstance3D
var faces: Array[Node3D]=[]
var pupils: Array[Node3D]=[]
var brows: Array[Node3D]=[]
var art: Node3D
var world: Node3D
var mist:=ShaderMaterial.new()

static func frame(parent: Control) -> ShaderMaterial:
	var screen:=ColorRect.new()
	screen.name="PeripheralShade"
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader:=ShaderMaterial.new()
	shader.shader=FRAME
	screen.material=shader
	return shader

static func glow(parent: Node3D,width: float,color: Color,core:=1.) -> MeshInstance3D:
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*width
	var mat:=ShaderMaterial.new()
	mat.shader=GLOW
	mat.set_shader_parameter("tint",color)
	mat.set_shader_parameter("core",core)
	var view:=MeshInstance3D.new()
	view.mesh=quad
	view.material_override=mat
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin=width*.5
	parent.add_child(view)
	return view

func _light(color: Color,radius: float) -> OmniLight3D:
	var source:=OmniLight3D.new()
	source.light_color=color
	source.light_specular=.18
	source.omni_range=radius
	source.light_energy=0.
	add_child(source)
	return source

func build(level: Node3D,set_art: Node3D) -> void:
	world=level
	art=set_art
	# One translucent ring behind the island softens the distant pillar bases.
	var band:=CylinderMesh.new()
	band.top_radius=26.
	band.bottom_radius=26.
	band.height=24.
	band.cap_top=false
	band.cap_bottom=false
	band.radial_segments=64
	var horizon:=MeshInstance3D.new()
	horizon.mesh=band
	mist.shader=preload("res://scenes/dungeon/level07/horizon_mist.gdshader")
	horizon.material_override=mist
	horizon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horizon)
	horizon.global_position=world.to_global(Vector3.UP*4.)

	for i in 3:
		var aura:=glow(self,4.2,Color("ffc477"))
		aura.global_position=art.lamp_lights[i].global_position
		lamps.append(aura)
	keeper=glow(self,1.35,Color("ffcd86"))
	veil=glow(self,6.4,Color("80b9ff"),0.)
	rim=_light(Color("88bcff"),5.5)
	fill=_light(Color("ffd296"),3.5)
	# Keep expression geometry under this reel so an interrupted shot leaves no props.
	var ink:=StandardMaterial3D.new()
	ink.albedo_color=Color("382820")
	ink.roughness=.84
	var bead:=SphereMesh.new()
	bead.radial_segments=10
	bead.rings=6
	for resident in art.residents:
		var face:=Node3D.new()
		add_child(face)
		faces.append(face)
		for side: float in [-1,1]:
			for brow in [false,true]:
				var feature:=MeshInstance3D.new()
				feature.mesh=bead
				feature.material_override=ink
				feature.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				feature.position=Vector3(side*.073,.211 if brow else .16,.169)
				feature.scale=Vector3(.073,.014,.018) if brow else Vector3(.036,.049,.024)
				face.add_child(feature)
				if brow: brows.append(feature)
				else: pupils.append(feature)

func sample(t: float,acceptance: float) -> void:
	mist.set_shader_parameter("phase",t)
	mist.set_shader_parameter("accord",acceptance)
	var breath:=sin(t*1.46)
	var crown: Node3D=art.accord.get_node("Body/Crown")
	var back: Vector3=art.accord.global_basis.z.normalized()
	rim.global_position=crown.global_position+back*1.32+Vector3.UP*.85
	rim.light_energy=1.62+.11*breath+.38*acceptance
	veil.global_position=crown.global_position+back*.75
	veil.material_override.set_shader_parameter("strength",.23+.025*breath)
	var hand: Node3D=art.residents[2].get_node("Offering")
	keeper.global_position=hand.to_global(Vector3(0,-.22,.38))
	keeper.material_override.set_shader_parameter("strength",.52+.05*breath)
	fill.global_position=keeper.global_position+Vector3.UP*.23
	fill.light_energy=.74+.06*breath
	for i in 3:
		var energy: float=art.victory_lamps[i] if world.lamps[i].visible else 0.
		lamps[i].material_override.set_shader_parameter("strength",minf(1.,energy*1.72)*(.96+.04*sin(t*2.+i)))
		faces[i].global_transform=art.residents[i].get_node("Head").global_transform
		var phase:=fposmod(t+i*1.71,5.8+i*.34)
		var blink:=smoothstep(2.1,2.2,phase)*(1.-smoothstep(2.2,2.36,phase))
		for j in 2:
			pupils[i*2+j].scale.y=.049*(1.-.82*blink)
			brows[i*2+j].rotation.z=(1.-j*2.)*(.24-.17*acceptance+.035*breath)
