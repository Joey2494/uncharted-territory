extends Control
## One continuous move through the original lantern room door.
const STAGE=preload("res://scenes/cinematics/FirebearerStage.tscn")
const FONT=preload("res://scenes/ui/dungeon_font.tres")
const LENGTH:=38.
var vista:=preload("res://scenes/cinematics/dawn_isles.gd").new()
var inscription:=ShaderMaterial.new()
var stage: Node3D
var tower: Node3D
var town: Node3D
var eye: Camera3D
var beacon: OmniLight3D
var lens:=StandardMaterial3D.new()
var panes: Array[MeshInstance3D]=[]
var cards: Array[Control]=[]
var logo:=TextureRect.new()
var veil: ColorRect
var view: SubViewport
const Balance=preload("res://scenes/dungeon/level07/balance_lighting.gd")
const DAWN_DISC:=Vector2(-.438,.072)
var shade: ShaderMaterial
var wick_halo: MeshInstance3D
var crown_halo: MeshInstance3D
var windows: Array[MeshInstance3D]=[]

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	view=SubViewport.new()
	view.own_world_3d=true
	view.handle_input_locally=false
	view.msaa_3d=Viewport.MSAA_2X
	add_child(view)
	var display:=TextureRect.new()
	add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	display.texture=view.get_texture()
	get_viewport().size_changed.connect(_layout)
	stage=STAGE.instantiate()
	# Keep the opening set without replaying the departure or casting its hero.
	stage.set_script(null)
	stage.get_node("Firebearer").free()
	tower=stage.get_node("LanternTower")
	town=stage.get_node("EmberTown")
	eye=stage.get_node("Camera3D")
	view.add_child(stage)
	eye.make_current()
	eye.far=440.
	# The opening's mist banks sit directly between the retreating camera
	# and the street. Leave only a thin layer along the valley floor.
	for bank in town._mist: bank.set_shader_parameter("sheet_weight",.035)
	town._environment.tonemap_exposure=.97
	town._sky.set_shader_parameter("dawn_disc",DAWN_DISC)
	town._environment.glow_enabled=false
	town._environment.volumetric_fog_enabled=false
	town.get_node("ColdNight").directional_shadow_max_distance=180.
	stage.add_child(vista)
	inscription.shader=preload("res://scenes/cinematics/ending_inscription.gdshader")
	town.get_node("TownSquare/EmberKeeper").hide()
	beacon=tower.light_at(tower,Vector3.UP*6.3,Color("ffda91"),0.,10.)
	# The lantern gallery sits between the sixteen original stone uprights.
	var drum:=CylinderMesh.new()
	drum.height=1.26
	drum.top_radius=2.92
	drum.bottom_radius=2.92
	drum.radial_segments=32
	var lantern:=MeshInstance3D.new()
	lantern.mesh=drum
	lantern.position=Vector3.UP*6.35
	lantern.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lens.emission_enabled=true
	lens.emission=Color("ffd288")
	lantern.material_override=lens
	tower.add_child(lantern)
	wick_halo=Balance.glow(tower,2.38,Color("ffad56"),.23)
	wick_halo.position=tower._light.position+Vector3.BACK*.3
	crown_halo=Balance.glow(tower,13.,Color("ffc36e"),.34)
	crown_halo.position=Vector3(0,6.35,3.08)
	var glass:=BoxMesh.new()
	glass.size=Vector3(.222,.645,.012)
	for at: Vector3 in town.get_node("HillsideHouses").get_meta("window_centres"):
		var pane:=MeshInstance3D.new()
		pane.mesh=glass
		pane.position=at
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled=true
		mat.emission=Color("ffc072")
		pane.material_override=mat
		stage.add_child(pane)
		panes.append(pane)
		if panes.size()%2==0:
			var halo:=Balance.glow(stage,1.86,Color("ffb561"),.16)
			halo.position=(at+panes[-2].position)*.5+Vector3.BACK*.19
			windows.append(halo)
	shade=Balance.frame(self)
	veil=ColorRect.new()
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color=Color("090f19")
	add_child(logo)
	logo.texture=preload("res://scenes/cinematics/ending_logo.gd").texture()
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.material=inscription
	logo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cards.append(logo)
	for text in ["旅途终有尽时，灯火永不熄灭。","白鸦「主人睡着了。先别叫她。」"]:
		var label:=Label.new()
		add_child(label)
		label.text=text
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",FONT)
		label.add_theme_color_override("font_color",Color("e1bf80") if cards.size()%2==0 else Color("f3ebd8"))
		label.add_theme_constant_override("outline_size",5 if cards.size()==2 else 0)
		label.add_theme_color_override("font_shadow_color",Color(.06,.04,.02,.8))
		label.add_theme_constant_override("shadow_offset_y",3)
		if cards.size()==1:
			label.add_theme_color_override("font_color",Color("fff2d4"))
			label.add_theme_color_override("font_shadow_color",Color("241b26"))
			label.add_theme_constant_override("shadow_offset_y",1)
			label.add_theme_constant_override("outline_size",4)
			label.add_theme_color_override("font_outline_color",Color(.039,.059,.098,.74))
		cards.append(label)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	# Canvas coordinates can be smaller than the actual display on high DPI.
	view.size=Vector2i((size*get_screen_transform().get_scale()).round().max(Vector2.ONE))
	var unit:=minf(size.x/1280.,size.y/720.)
	logo.size=Vector2(680,158)*unit*.91
	logo.pivot_offset=logo.size*.5
	logo.position=(Vector2(size.x*.5,size.y*.139)-logo.size*.5).round()
	for i in range(1,cards.size()):
		var label:=cards[i] as Label
		label.add_theme_font_size_override("font_size",maxi(12,roundi((26 if i==1 else 25)*unit)))
		label.size=Vector2(size.x,120.*unit)
		label.position=Vector2(0,size.y*(.273 if i==1 else .88)-label.size.y*.5).round()

func sample(t: float) -> void:
	var glow:=smoothstep(1.3,5.6,t)
	var dawn:=smoothstep(8.,20.,t)
	var move:=smoothstep(5.,21.,t)
	var travel:=smoothstep(0.,1.,move)
	var hand: Vector3=tower.present(12.+t,0.,0.)
	tower.get_node("PatchedRouteMap").global_position=hand+Vector3(0,.035,.05)
	tower.get_node("PatchedRouteMap").rotation=Vector3(.31,-.22,.04)
	var head: Node3D=tower.get_node("EmberKeeper/HoodedHead")
	var settle:=sin(PI*smoothstep(1.8,6.5,t))
	head.rotation.z+=.037*settle
	head.rotation.x-=.44*glow-.043*settle
	head.rotation.y-=.62*glow
	tower._wick.set_shader_parameter("power",.12+.87*glow)
	var flicker:=.96+.027*sin(t*3.5)+.013*sin(t*6.1)
	tower._light.light_energy=.18+3.25*glow*flicker
	wick_halo.material_override.set_shader_parameter("strength",(.12+.53*glow)*flicker)
	var crown:=smoothstep(4.,8.5,t)
	beacon.light_energy=11.*crown
	crown_halo.material_override.set_shader_parameter("strength",crown*(1.-.45*dawn)*.84)
	lens.albedo_color=Color("302f32").lerp(Color("ffcf85"),crown)
	lens.emission_energy_multiplier=2.4*crown
	town.present_embers(19.+t)
	town._light.light_energy=1.+2.*dawn
	town._environment.ambient_light_energy=.32+.27*dawn
	town.get_node("ColdNight").light_energy=.43+.63*dawn
	town.get_node("ColdNight").light_color=Color("afc1d5").lerp(Color("ffe0ae"),dawn)
	# Each pair of panes shares a wick. The wave travels downhill from the tower.
	for i in windows.size():
		var at:=windows[i].position
		var start:=8.5+(at.z+16.)*.21+.38*sin(i*2.39)
		var strength:=smoothstep(start,start+1.8,t)
		var warmth:=.5+.5*sin(i*1.73)
		var tone:=Color("ffad54").lerp(Color("ffdb90"),warmth)
		windows[i].material_override.set_shader_parameter("strength",strength*(.54+.19*warmth)*(1.-.32*dawn))
		for j in 2:
			var mat: StandardMaterial3D=panes[2*i+j].material_override
			mat.albedo_color=Color(tone,strength)
			mat.emission_energy_multiplier=strength*(.58+.29*warmth)
	var at:=Vector3(.65-1.1*glow+move*5.,1.87+10.*travel,3.05+.38*glow+45.*move)
	var rise:=smoothstep(14.,37.,t)
	at+=Vector3(-10.,31.,34.)*rise
	eye.position=tower.to_global(at)
	eye.look_at(tower.to_global(Vector3(-.45+move*.45,1.38+2.3*move+23.5*rise,-1.+10.*travel-15.*rise)))
	eye.fov=53.-2.4*smoothstep(21.,34.,t)
	vista.present(t)
	var title:=smoothstep(23.,28.,t)
	var toward_sun:=Vector3(DAWN_DISC.x,DAWN_DISC.y,-sqrt(1.-DAWN_DISC.length_squared()))
	shade.set_shader_parameter("daylight",eye.unproject_position(eye.global_position+toward_sun*100.)/Vector2(view.size))
	shade.set_shader_parameter("title",title)
	shade.set_shader_parameter("amount",.85+.15*title)
	logo.scale=Vector2.ONE*lerpf(.95,1.,smoothstep(24.,30.,t))
	town._sky.set_shader_parameter("morning",smoothstep(11.,30.,t))
	town._environment.fog_density=lerpf(.0016,.00185,rise)
	town._environment.fog_light_color=Color("27313d").lerp(Color("8598b1"),rise)
	veil.color.a=maxf(1.-smoothstep(0.,1.7,t),smoothstep(34.,38.,t))
	inscription.set_shader_parameter("sunlight",lerpf(-.2,1.3,smoothstep(26.,33.,t)))
	cards[0].modulate.a=smoothstep(24.,28.,t)*(1.-smoothstep(34.,37.,t))
	cards[1].modulate.a=smoothstep(28.,30.5,t)*(1.-smoothstep(34.,37.,t))
	cards[2].modulate.a=smoothstep(1.7,2.5,t)*(1.-smoothstep(5.,6.,t))
