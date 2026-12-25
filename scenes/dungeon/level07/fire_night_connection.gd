extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## The third act follows the existing proof and half-ember interaction.
signal finished
const Art = preload("res://addons/ziyuan_level07/art.gd")
const Stone = preload("res://addons/ziyuan_level05/art.gd")
const Keeper = preload("res://addons/ziyuan_level04/witch_model.gd")
const PACT_START := 28.0
const Homecoming=preload("res://scenes/cinematics/ember_homecoming.gd")
const TOWN_START:=PACT_START+27.
const DURATION:=TOWN_START+Homecoming.LENGTH
var home: Homecoming
var _eyes: Array[Node3D]=[]
var _upper: Node3D
var _lower: Node3D
var _detail: Vector3
var _pair: Vector3
var _pivot: Vector3
var _hui_mark: Vector3
const PACT_ARC:=.95

const LINES := [
	[.9,3.5,"晦","不再取骨？"],
	[3.8,7.7,"拾火者","不再取骨。你也不再吞人。"],
	[8.2,12.2,"小满","别追。你看，坠火也在往这边靠。"],
	[14.,18.5,"黎 · 山顶","供煤已经停了。现在可以拉下「解除镜阵」了。"],
	[21.,25.8,"晦","这一次，夜不是牢，火也不是刀。"],
	[30.,33.3,"晦","入夜，我守着它。"],
	[35.,38.6,"拾火者","天亮了，我来接。"],
	[44.,47.4,"黎 · 山顶","看，它又升起来了。"]
]
var _answer_at := -1.0
var playing := false
var played := false
var elapsed := 0.0
var world: Node3D
var art: Node3D
var camera: Camera3D
var sun: Node3D
const EmberCore=preload("res://scenes/dungeon/level07/ember_core.gd")
var half_ember: EmberCore
var _close: Transform3D
var _establish: Vector3
var _roots: Array[Node3D]=[]
var chest_ember: Node3D
var night_cradle: Node3D
var _visuals: Node3D
var _sun_material: ShaderMaterial
var _night_material: StandardMaterial3D
var _sun_light: OmniLight3D
var _mirror_locks: Array[Node3D] = []
var _summit: Node3D
var _li: Keeper
var _hinge: Node3D
var _grip: Node3D
var _streams: Array = []
var _callback: Callable
var _game_camera: Camera3D
var _camera_start: Transform3D
var _camera_take: Transform3D
var _animator: AnimationPlayer
var _skeleton: Skeleton3D
var _animation_state: Array
var _chest_scale: Vector3
var _player_mode: int
var _protection: float
var _facing: float
var _visibility: Dictionary = {}
var _environment_state: Dictionary = {}
var _hui_state: Dictionary = {}
var _core_state: Array = []
var _memory_lights: Array = []
var _memory_positions: Array = []
var _art_state: Array
var _weapon: Node3D
var _weapon_parent: Node
var _weapon_pose: Transform3D
var _holster: BoneAttachment3D
var _holstered := false
var _layer: CanvasLayer
var _subtitle: Label
var _fade: ColorRect
var _xiaoman_head: Transform3D
var _xiaoman_arms: Transform3D
var _seed_from: Vector3

const Balance=preload("res://scenes/dungeon/level07/balance_lighting.gd")
var _lighting: Balance

func _ready() -> void: world=get_parent()

func play(continuation: Callable) -> bool:
	if played or playing or world.step!=world.Step.SHARE or world.soothed or not world.boss.is_dead() or world.player.is_dead(): return false
	# inspect() has to be confirmed first. Never bypass the required proof page.
	if world.story!=null and not world.story.evidence.get("broken_pipe",{}).get("read",false): return false
	played=true
	playing=true
	elapsed=0
	_callback=continuation
	art=world.get_node("SanctumArt")
	if not art.accord.visible: art.begin_standoff()
	_art_state=[art.victory_lighting,art.victory_calm,art.victory_lamps,art.victory_core]
	art.victory_lighting=true
	art.victory_calm=1.
	art.victory_lamps=Vector3.ONE*.45
	art.victory_core=.82
	var hui: Node3D=art.accord
	_hui_state["root"]=hui.global_transform
	for path in ["Body","Body/Crown","Body/MantleL","Body/MantleR"]: _hui_state[path]=hui.get_node(path).transform
	for id in ["EyeL","EyeR"]:
		var eye:=hui.get_node_or_null("Body/Crown/"+id) as Node3D
		if eye!=null: _eyes.append(eye)
	for ring: Node3D in art.core_rings: _core_state.append(ring.transform)
	_xiaoman_head=art.residents[2].get_node("Head").transform
	_xiaoman_arms=art.residents[2].get_node("Offering").transform
	var player: CharacterBody3D=world.player
	_player_mode=player.process_mode
	_protection=player._invulnerability_remaining
	player._invulnerability_remaining=maxf(30.,_protection)
	player.velocity=Vector3.ZERO
	player.process_mode=Node.PROCESS_MODE_DISABLED
	_facing=player.get_node("Visuals").rotation.y
	_animator=player.get_node("Visuals/Model/AnimationPlayer")
	_animation_state=[_animator.process_mode,_animator.callback_mode_process,_animator.speed_scale]
	_animator.process_mode=Node.PROCESS_MODE_PAUSABLE
	_animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animator.speed_scale=1.
	_animator.play("locomotion/Idle_A",.3)
	_skeleton=player.get_node("Visuals/Model/Knight/Rig_Medium/Skeleton3D")
	_chest_scale=_skeleton.get_bone_pose_scale(_skeleton.find_bone("chest"))
	_weapon=player.get_node("WeaponLoadout")._model
	_weapon_parent=_weapon.get_parent()
	_weapon_pose=_weapon.transform
	_holster=BoneAttachment3D.new()
	_holster.name="ConnectionHolster"
	_holster.bone_name="hips"
	_skeleton.add_child(_holster)
	for overlay in player.find_children("*","CanvasLayer",true,false): _hide(overlay)
	for label in world.hall.find_children("*","Label3D",true,false): _hide(label)
	_hide(world.ember)
	_hide(world.string)
	# The freed names stay present. Their old combat-strength lights must not
	# wash out the player's hands or become an explosion at the night heart.
	for memory: Node3D in world.released:
		_memory_positions.append([memory,memory.position])
		for light in memory.get_children():
			if light is OmniLight3D: _memory_lights.append([light,light.light_energy])
	var host:=world.get_parent()
	if host.get("_hud")!=null:
		_hide(host._hud)
		_hide(host._boss_bar)
	if world.story!=null: world.story.set_cinematic(true)
	var env: Environment=world.get_node("WorldEnvironment").environment
	for key in ["background_color","ambient_light_color","ambient_light_energy","fog_light_color","fog_density"]: _environment_state[key]=env.get(key)
	_environment_state["sun_color"]=world.get_node("Sun").light_color
	_environment_state["sun_energy"]=world.get_node("Sun").light_energy
	_build()
	_game_camera=world.get_node("Camera3D")
	_camera_start=_game_camera.global_transform
	var focus:=world.to_global(Vector3(0,3.2,0))
	var distance:=8.3
	var reel:=world.get_node_or_null("VictoryReel")
	var side_axis:=Vector3(-.18,0,.98).normalized()
	if reel!=null and reel._camera_axis.length_squared()>.9: side_axis=reel._camera_axis
	# Keep the approach on the same side, with the north and east marks
	# bracketing every position in the heart interaction disc.
	var yaw:=clampf(atan2(side_axis.x,side_axis.z)-.54,-.73,-.60)
	var axis: Vector3=(Vector3.BACK.rotated(Vector3.UP,yaw)+Vector3.UP*.48).normalized()
	var aspect: float=get_viewport().get_visible_rect().size.aspect()
	# Keep Hui on screen left throughout the arc, even when the player
	# interacts from the near side of the heart. Ease into this mark in act III.
	var right:=Vector3.UP.cross(axis).normalized()
	var across:=right.rotated(Vector3.UP,PACT_ARC*.5)
	var gap:=player.global_position-world.to_global(Vector3(-3.2,0,-2.6))
	gap.y=0.
	var lateral:=minf(gap.dot(right),gap.dot(right.rotated(Vector3.UP,PACT_ARC)))
	gap+=across*maxf(0.,(3.65-lateral)/cos(PACT_ARC*.5))
	gap=gap.normalized()*maxf(5.25,gap.length()+.45)
	_hui_mark=player.global_position-gap
	_hui_mark.y=world.global_position.y
	var points: Array[Vector3]=[player.global_position,player.global_position+Vector3.UP*2.,art.residents[2].global_position+Vector3.UP*1.8,_hui_mark+Vector3.UP*2.,world.to_global(Vector3(0,7.3,0))]
	for attempt in 30:
		_camera_take=Transform3D(Basis.IDENTITY,focus+axis*distance).looking_at(focus,Vector3.UP)
		var fits:=true
		for point in points:
			var p:=_camera_take.affine_inverse()*point
			var half: float=-p.z*tan(deg_to_rad(55.)*.5)
			fits=fits and half>.01 and absf(p.x)<half*aspect*.80 and absf(p.y)<half*.78
		if fits: break
		distance+=.5
	# 三人的肩部和脚下都纳入构图，晶体升起时再向外退镜。
	var xiao: Vector3=art.residents[2].global_position
	var trio: Array[Vector3]=[player.global_position,xiao,_hui_mark]
	_close=Transform3D(_camera_take.basis,_group_eye(trio,_camera_take.basis,aspect))
	_establish=_close.origin+axis*1.6+Vector3.UP*.22
	_detail=world.to_global(Vector3(0,1.92,0))+axis*maxf(5.18,6.4/aspect)-right*.47
	var side:=Basis(Vector3.UP,PACT_ARC*.46)*_camera_take.basis
	_pair=_group_eye(trio,side,aspect)
	_pivot=_pair-side.z*5.6
	camera=Camera3D.new()
	camera.name="FireNightCamera"
	camera.near=.1
	camera.far=220
	add_child(camera)
	camera.global_transform=_camera_start
	camera.fov=_game_camera.fov
	camera.make_current()
	get_node("/root/MusicManager").set_ambience_duck(self,true)
	_advance(0)
	return true

var _corona: MeshInstance3D
func _build() -> void:
	_lighting=Balance.new()
	add_child(_lighting)
	_lighting.build(world,art)
	_visuals=Node3D.new()
	_visuals.name="FireAndNight"
	add_child(_visuals)
	var gold:=Art.glow("c8ae79")
	chest_ember=Art.spark(_visuals,Vector3.ZERO,.12,gold)
	half_ember=EmberCore.new()
	_visuals.add_child(half_ember)
	half_ember.name="HalfEmberConnection"
	sun=Node3D.new()
	sun.name="FallenSunAtSummit"
	sun.set_meta("remote_summit",true)
	sun.position=Vector3(0,5.8,0)
	_visuals.add_child(sun)
	_sun_material=ShaderMaterial.new()
	_sun_material.shader=preload("res://scenes/dungeon/level07/fallen_sun.gdshader")
	Art.drop(sun,Vector3.ZERO,Vector3.ONE*1.75,_sun_material)
	_sun_light=OmniLight3D.new()
	_sun_light.light_color=Color("d5bd8d")
	_sun_light.light_energy=0
	_sun_light.omni_range=8.
	sun.add_child(_sun_light)
	_corona=Balance.glow(sun,5.4,Color("ffcf83"),.0)
	# The remote mirror frame opens rather than shattering into an explosion.
	for i in 3:
		var lock:=Art.arc(sun,Vector3.ZERO,1.20+i*.09,i*TAU/3.+.08,(i+1)*TAU/3.-.08,.035,Art.glow("8b9b9d"))
		_mirror_locks.append(lock)
	_build_summit()
	night_cradle=Node3D.new()
	night_cradle.name="NightCarriesTheFire"
	_visuals.add_child(night_cradle)
	_night_material=Art.glow("507fb3")
	_night_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_night_material.albedo_color.a=0
	for i in 3:
		var bow:=Art.arc(night_cradle,Vector3(0,5.8,0),1.46+i*.18,PI+.18,TAU-.18,.036,_night_material)
		bow.rotation.y=(i-1)*.40
	_lower=Node3D.new()
	_visuals.add_child(_lower)
	_upper=Node3D.new()
	_visuals.add_child(_upper)
	for side: float in [-1,1]:
		var stream: Array=[]
		for i in 40:
			var a:=i/40.
			var b:=(i+1)/40.
			var material:=StandardMaterial3D.new()
			material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color=Color("c8ae79") if side<0 else Color("6b9ca9")
			material.albedo_color.a=0
			var part:=Art.stroke(_upper,[_thread(a,side),_thread(b,side)],[.038,.038],material)
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stream.append(part)
		_streams.append(stream)
	for i in 24:
		var a:=i/24.
		var b:=(i+1)/24.
		var vein:=Art.glow("a7bfc1")
		vein.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		vein.albedo_color.a=0.
		var segment:=Art.stroke(_lower,[_root_point(a),_root_point(b)],[.044,.044],vein)
		_roots.append(segment)
	sun.hide()
	night_cradle.hide()
	_layer=CanvasLayer.new()
	_layer.layer=45
	add_child(_layer)
	var layout:=Control.new()
	_layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Balance.frame(layout)
	_fade=ColorRect.new()
	layout.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.color=Color(.012,.020,.030,0)
	_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_subtitle=Label.new()
	layout.add_child(_subtitle)
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle.offset_left=40
	_subtitle.offset_right=-40
	_subtitle.offset_top=-108
	_subtitle.offset_bottom=-34
	_subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_override("font",preload("res://scenes/ui/dungeon_font.tres"))
	_subtitle.add_theme_font_size_override("font_size",25)
	_subtitle.add_theme_color_override("font_color",Color("fff1d5"))
	_subtitle.add_theme_constant_override("outline_size",4)
	_subtitle.mouse_filter=Control.MOUSE_FILTER_IGNORE

# 在坠火旁投出山顶的镜面倒影。沿用第四关黎的实际模型和青色左杆。
func _build_summit() -> void:
	_summit=Art.joint(_visuals,"ObservatoryReflection",Vector3.ZERO)
	_summit.hide()
	var copper:=Art.glow("bea579")
	var turquoise:=Art.glow("86d4dc")
	Art.drop(_summit,Vector3(0,0,-1.35),Vector3(4.62,4.62,.16),Art.glow("172635"))
	for i in 12:
		var a:=i*PI/6.
		Art.arc(_summit,Vector3(0,0,-1.18),2.26,a+.01,a+PI/6.-.01,.038,copper)
		Art.arc(_summit,Vector3(0,0,-1.21),1.94,a+.06,a+PI/6.-.06,.014,turquoise)
		var tick:=Vector3(cos(a),sin(a),0.)
		Stone.rod(_summit,tick*2.1-Vector3.BACK,tick*2.29-Vector3.BACK,.024,copper)
	var stage:=Art.joint(_summit,"LeverDais",Vector3(.18,-1.83,0))
	stage.rotation.y=2.34
	_li=Keeper.new()
	stage.add_child(_li)
	_li.right_arm.get_node("Staff").hide()
	_li.raven.hide()
	_li.left_arm.rotation=Vector3(.18,0,-.23)
	var base:=Art.joint(stage,"Unseal",Vector3(.68,1.23,-.68))
	Stone.box(base,Vector3(0,-.62,0),Vector3(.62,1.23,.55),Art.glow("47546a"))
	for side in [-1,1]:
		Stone.box(base,Vector3(side*.2,.66,0),Vector3(.12,.31,.32),Art.glow("977a58"))
		Stone.rod(base,Vector3(side*.2,-1.14,-.29),Vector3(side*.2,.50,-.29),.022,copper)
	_hinge=Art.joint(base,"MirrorLever",Vector3.UP*.65)
	_hinge.rotation.x=-.55
	_hinge.scale=Vector3.ONE*.72
	Stone.box(_hinge,Vector3.UP*.35,Vector3(.09,.70,.09),copper)
	_grip=Stone.box(_hinge,Vector3.UP*.74,Vector3(.5,.13,.13),turquoise)
	Art.spark(_grip,Vector3(.26,0,0),.064,turquoise)
	var fill:=OmniLight3D.new()
	_summit.add_child(fill)
	# 与观测站同一套守灯人模型和材质，镜内柔和暖白主光保留袍纹的暗面。
	fill.position=Vector3(-1.55,2.05,2.15)
	fill.omni_range=4.2
	fill.light_color=Color("e0d4bc")
	fill.light_energy=.36
	for mesh: GeometryInstance3D in _summit.find_children("*","GeometryInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _reflect_summit() -> void:
	_summit.visible=elapsed>12.25 and elapsed<21.15
	if not _summit.visible: return
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	var reveal:=smoothstep(12.25,13.75,elapsed)*(1.-smoothstep(19.65,21.15,elapsed))
	var extent:=9.8*tan(deg_to_rad(27.5))
	var radius:=.84*maxf(.001,reveal)*minf(1.,aspect/1.12)
	var center:=Vector3(extent*.66*aspect,extent*.43,-9.8)
	_summit.global_transform=camera.global_transform*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*radius),center)
	var grasp:=smoothstep(13.6,15.,elapsed)*(1.-smoothstep(17.3,18.6,elapsed))
	var pull:=smoothstep(15.,17.1,elapsed)
	_hinge.rotation.x=lerpf(-.55,1.72,pull)
	_li.head.rotation.x=-.11*grasp+.065*smoothstep(17.,18.8,elapsed)
	_li.head.rotation.y=-.17*grasp
	# 手腕紧贴活动杆末端，按真实接触点解算肩部角度和袖长。
	var arm:=_li.right_arm
	var target:=_li.to_local(_grip.global_position)-arm.position
	var length:=sqrt(maxf(.0001,target.y*target.y+target.z*target.z-.07*.07))
	arm.scale.y=lerpf(1.,length/.73,grasp)
	arm.rotation=Vector3(lerpf(.14,atan2(-target.z,-target.y)-atan2(.07,length),grasp),0.,.18*(1.-grasp))

func _root_point(u: float) -> Vector3:
	var r:=.23*sin(PI*u)
	return Vector3(r*cos(TAU*u),lerpf(.43,2.7,u),r*sin(TAU*u))

func _thread(t: float,side: float) -> Vector3:
	var radius:=sin(t*PI)*(.34+.28*t)
	return Vector3(cos(t*PI*1.4)*radius*side,lerpf(2.7,5.8,t),sin(t*PI*1.4)*radius*side)

func _hide(node: Node) -> void:
	_visibility[node]=node.visible
	node.hide()

func _input(event: InputEvent) -> void:
	if playing and _answer_at<0. and elapsed>=4 and elapsed<6.5 and event.is_action_pressed("interact"):
		_answer_at=elapsed
	if playing and not event.is_action("pause"): get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if playing: _advance(delta)

func _advance(delta: float) -> void:
	elapsed=minf(DURATION,elapsed+delta)
	if elapsed>=TOWN_START:
		if home==null:
			home=Homecoming.new()
			_layer.add_child(home)
		home.sample(elapsed-TOWN_START)
		if elapsed>=DURATION: _finish()
		return
	_act(delta)
	_environment()
	if elapsed>=PACT_START: _promise(elapsed-PACT_START)
	_lighting.sample(48.+elapsed,.58+.42*smoothstep(5.,27.,elapsed))
	_camera()
	_reflect_summit()


func _act(delta: float) -> void:
	world._move_released(delta)
	_animator.advance(delta)
	_skeleton.force_update_all_bone_transforms()
	var hui: Node3D=art.accord
	var opening:=.57*smoothstep(.8,3.8,elapsed)+.43*smoothstep(4.,7.,elapsed)
	var consent:=sin(PI*smoothstep(4.6,7.6,elapsed))
	var release:=smoothstep(8.,12.,elapsed)
	var answer:=sin(PI*smoothstep(18.,23.,elapsed))
	hui.global_position=_hui_state.root.origin.lerp(_hui_mark,opening)
	hui.global_position+=Vector3.UP*(.19*sin(PI*opening)-.09*consent)
	var to_player: Vector3=world.player.global_position-hui.global_position
	if to_player.length()>.2: hui.global_rotation.y=lerp_angle(_hui_state.root.basis.get_euler().y,atan2(-to_player.x,-to_player.z),opening)
	var body: Node3D=hui.get_node("Body")
	body.rotation.x=lerpf(_hui_state.Body.basis.get_euler().x,-.24,smoothstep(4.,17.,elapsed))
	body.get_node("MantleL").rotation.z=lerpf(_hui_state["Body/MantleL"].basis.get_euler().z,-.16,smoothstep(5.,15.,elapsed))
	body.get_node("MantleR").rotation.z=-body.get_node("MantleL").rotation.z
	body.get_node("Crown").rotation.x=lerpf(_hui_state["Body/Crown"].basis.get_euler().x,.28,smoothstep(10.,19.,elapsed))+.025*sin(elapsed*1.2)
	body.get_node("Crown").rotation.x-=.17*consent+.12*answer
	body.rotation.z=_hui_state.Body.basis.get_euler().z+.055*consent-.04*answer
	var ease:=smoothstep(.8,3.,elapsed)
	var breath:=sin(elapsed*1.24)*ease
	body.rotation.x+=.018*breath
	body.get_node("Crown").rotation.z=_hui_state["Body/Crown"].basis.get_euler().z+.038*consent-.025*answer
	for eye in _eyes:
		eye.scale.y=1.-.47*consent-.32*answer
	var visuals: Node3D=world.player.get_node("Visuals")
	var facing:=_facing
	var to_hui: Vector3=hui.global_position-world.player.global_position
	if to_hui.length()>.2: facing=atan2(-to_hui.x,-to_hui.z)
	var to_sun: Vector3=world.to_global(Vector3(0,5.8,0))-world.player.global_position
	var sun_yaw:=facing if Vector2(to_sun.x,to_sun.z).length()<.65 else atan2(-to_sun.x,-to_sun.z)
	var stance:=lerp_angle(facing,sun_yaw,.35*smoothstep(8.,16.,elapsed))
	visuals.global_rotation.y=lerp_angle(_facing,stance,smoothstep(.8,4.,elapsed))
	var breathe:=sin(elapsed*1.5)
	_pose("spine",Vector3(.018*breathe,0,.009*sin(elapsed*.45)))
	_pose("chest",Vector3(.012*breathe,0,0))
	_skeleton.set_bone_pose_scale(_skeleton.find_bone("chest"),_chest_scale*(1.+.005*breathe))
	var lift_start:=_answer_at if _answer_at>=0. else 6.5
	var active:=smoothstep(lift_start,minf(lift_start+1.6,7.8),elapsed)
	var cup:=(.35*smoothstep(3.5,5.,elapsed)+.65*active)*(1.-smoothstep(15.,22.,elapsed))
	var sheath:=smoothstep(.4,2.,elapsed)*(1.-smoothstep(2.8,4.,elapsed))
	_aim("upperarm.r","lowerarm.r",Vector3(-.18,-.96,.13).lerp(Vector3(-.60,-.65,-.45),sheath),1.)
	_aim("lowerarm.r","hand.r",Vector3(-.05,-.98,.10).lerp(Vector3(.05,-.30,-.95),sheath),1.)
	if elapsed>=2.8 and not _holstered:
		_weapon.reparent(_holster,true)
		_holstered=true
	for side in ["l","r"]:
		var sign_: float=1. if side=="l" else -1.
		_aim("upperarm."+side,"lowerarm."+side,Vector3(.25*sign_,-.25+.24*release,.94),cup)
		_aim("lowerarm."+side,"hand."+side,Vector3((-.45+.39*release)*sign_,.48+.22*release,.76),cup)
		_pose("hand."+side,Vector3(.22-.32*release,0,(.36+.25*release)*sign_)*cup)
	_pose("head",Vector3(lerpf(.06+.14*consent,-.32,smoothstep(8.,17.,elapsed))+.32*smoothstep(20.,24.,elapsed),clampf(wrapf(sun_yaw-visuals.global_rotation.y,-PI,PI),-.55,.55)*smoothstep(8.,17.,elapsed),0))
	_skeleton.force_update_all_bone_transforms()
	var chest:=_bone("chest").origin-visuals.global_basis.z*.16+Vector3.UP*.04
	var palms:=(_bone("hand.l").origin+_bone("hand.r").origin)*.5+Vector3.UP*.07
	chest_ember.global_position=chest
	chest_ember.scale=Vector3.ONE*lerpf(1.,.62,smoothstep(5.,9.,elapsed))*(1.+.04*breathe)
	var handover:=smoothstep(lift_start,minf(lift_start+2.,8.),elapsed)
	var rise:=smoothstep(8.,14.,elapsed)
	_seed_from=palms
	half_ember.global_position=chest.lerp(palms,handover).lerp(world.to_global(Vector3(0,2.7,0)),rise)
	half_ember.sample(elapsed,world.lamps,_camera_take.basis)
	for i in 3:
		var age:=elapsed-8.1-i*1.75
		art.victory_lamps[i]=.43+.55*smoothstep(0.,1.,age)*(1.-smoothstep(2.,4.,age))
	var reply:=smoothstep(10.,19.,elapsed)
	sun.visible=elapsed>=10.
	sun.scale=Vector3.ONE*lerpf(.80,1.,reply)
	_sun_material.set_shader_parameter("accord",reply)
	_sun_material.set_shader_parameter("phase",elapsed)
	_sun_material.set_shader_parameter("reveal",reply)
	_night_material.albedo_color.a=.89*reply
	_sun_light.light_energy=.65*reply
	_corona.material_override.set_shader_parameter("strength",reply*(.64+.05*sin(elapsed*1.12)+.21*smoothstep(40.,47.,elapsed)))
	night_cradle.visible=elapsed>=11.
	night_cradle.scale=Vector3.ONE*lerpf(.96,1.,reply)
	for i in _mirror_locks.size():
		_mirror_locks[i].scale=Vector3.ONE*maxf(.001,smoothstep(10.,14.,elapsed))
		_mirror_locks[i].rotation.y=(i-1)*.72*smoothstep(16.,20.,elapsed)
		_mirror_locks[i].position.x=(i-1)*.45*smoothstep(16.,20.,elapsed)
	for i in _roots.size():
		var arrival:=13.5+(1.-i/24.)*2.7
		_roots[i].material_override.albedo_color.a=.78*smoothstep(arrival,arrival+.6,elapsed)
	for side in 2:
		for i in _streams[side].size():
			var t: float=(i+.5)/40.
			var progress:=smoothstep(13.,18.,elapsed) if side==0 else smoothstep(11.,17.,elapsed)
			if side==1: t=1.-t
			_streams[side][i].material_override.albedo_color.a=smoothstep(t-.08,minf(1.,t+.08),progress)*(.48 if side==0 else .56)
	for i in art.core_rings.size():
		art.core_rings[i].rotation.x=lerpf(_core_state[i].basis.get_euler().x,.20+i*.36,smoothstep(6.,15.,elapsed))
	art.core.get_node("SummitSignal").hide()
	art.victory_core=lerpf(.82,1.,reply)
	art.residents[2].get_node("Offering").rotation.x=_xiaoman_arms.basis.get_euler().x-.28*smoothstep(5.,9.,elapsed)*(1.-smoothstep(20.,24.,elapsed))
	art.residents[2].get_node("Head").rotation.x=_xiaoman_head.basis.get_euler().x-.17*smoothstep(10.,16.,elapsed)+.055*sin(PI*smoothstep(18.,23.,elapsed))
	_subtitle.modulate.a=0
	for line: Array in LINES:
		if elapsed>=line[0] and elapsed<=line[1]:
			_subtitle.text=line[2]+"：「"+line[3]+"」"
			if _answer_at<0. and elapsed>=4 and elapsed<6.5:
				_subtitle.text+="  [" + Keys.key("interact") + "] 托起火种"
			_subtitle.modulate.a=smoothstep(line[0],line[0]+.35,elapsed)*(1.-smoothstep(line[1]-.35,line[1],elapsed))
			break

# Act IV shares the live rig, camera, and cancellation boundary of act III.
func _promise(t: float) -> void:
	var body: Node3D=art.accord.get_node("Body")
	var crown: Node3D=body.get_node("Crown")
	var listen:=smoothstep(0.,3.,t)*(1.-smoothstep(10.,14.,t))
	var bow:=sin(PI*smoothstep(3.6,7.4,t))
	var reply:=sin(PI*smoothstep(7.,10.6,t))
	var open:=smoothstep(5.,10.,t)
	var dawn:=smoothstep(12.,19.,t)
	var rest:=smoothstep(9.,14.,t)
	var gaze:=smoothstep(12.,16.,t)
	var visuals: Node3D=world.player.get_node("Visuals")
	var facing: Vector3=art.accord.global_position-world.player.global_position
	var turn:=wrapf(atan2(-facing.x,-facing.z)-visuals.global_rotation.y,-PI,PI)
	visuals.global_rotation.y+=turn*listen*.78
	# Hui lowers his gaze first. The player's hand only opens after the bow.
	body.rotation.x+=-.19*bow+.12*open
	crown.rotation.x+=-.29*listen-.18*bow+.14*gaze
	crown.rotation.z+=.045*bow-.026*reply
	body.get_node("MantleL").rotation.z-=.34*open-.15*bow
	body.get_node("MantleR").rotation.z+=.34*open-.15*bow
	var blink:=sin(PI*smoothstep(4.8,6.3,t))
	for eye in _eyes:
		eye.scale.y=1.-.88*blink-.12*rest
	var pledge:=smoothstep(1.,4.,t)*(1.-smoothstep(10.,13.,t))
	var palm:=smoothstep(5.8,8.8,t)
	_pose("spine",Vector3(.12*reply,0.,-.025*pledge))
	_pose("head",Vector3(.18*reply-.32*gaze,clampf(turn,-.52,.52)*listen,0.))
	_aim("upperarm.l","lowerarm.l",Vector3(.31,-.54,.8).lerp(Vector3(.25,-.25,.94),palm),pledge)
	_aim("lowerarm.l","hand.l",Vector3(-.72,.53,-.12).lerp(Vector3(-.12,.35,.93),palm),pledge)
	_pose("hand.l",Vector3(.23-.4*palm,0.,.32+.48*palm)*pledge)
	_skeleton.force_update_all_bone_transforms()
	chest_ember.global_position=_bone("chest").origin-visuals.global_basis.z*.16+Vector3.UP*.04
	chest_ember.scale*=1.+.55*reply
	art.residents[2].get_node("Offering").rotation.x-=.33*reply
	art.residents[2].get_node("Head").rotation.x+=.22*reply-.13*gaze
	# The night carries the sun. Keep both ends of the upper veins attached.
	var height:=1.65*dawn
	sun.position.y=5.8+height
	night_cradle.position.y=height
	# 近镜开始前将晶体和三圈光环一起托起，最低一圈也留在角色头顶以上。
	var shift:=1.22*smoothstep(0.,4.6,t)+.10*smoothstep(7.,10.,t)+1.55*dawn
	half_ember.position.y=2.7+shift
	_lower.scale.y=1.+shift/(2.7-.43)
	_lower.position.y=.43*(1.-_lower.scale.y)
	_upper.scale.y=1.+(height-shift)/3.1
	_upper.position.y=shift+2.7*(1.-_upper.scale.y)
	half_ember.scale=Vector3.ONE*(1.-.54*rest)
	half_ember.light.light_energy*=1.-.78*rest
	_sun_light.light_energy+=1.15*dawn
	art.victory_core=1.+.35*reply-.35*rest
	for i in 3:
		var wave:=sin(PI*smoothstep(8.+i,11.+i,t))
		art.victory_lamps[i]=.43+.42*wave-.15*dawn
	var env: Environment=world.get_node("WorldEnvironment").environment
	env.fog_light_color=env.fog_light_color.lerp(Color("8a8788"),dawn*.45)
	env.ambient_light_color=env.ambient_light_color.lerp(Color("e3d3b8"),dawn*.31)
	world.get_node("Sun").light_energy+=.16*dawn
	world.get_node("Sun").light_color=Color("c9c1b0").lerp(Color("ffdcaf"),dawn)

func _environment() -> void:
	for state: Array in _memory_lights:
		state[0].light_energy=lerpf(state[1],.055,smoothstep(0.,1.2,elapsed))
	var amount:=smoothstep(10.,24.,elapsed)
	var env: Environment=world.get_node("WorldEnvironment").environment
	env.ambient_light_color=_environment_state.ambient_light_color.lerp(Color("b8cbdc"),amount*.32)
	env.ambient_light_energy=lerpf(_environment_state.ambient_light_energy,.46,amount)
	env.fog_light_color=_environment_state.fog_light_color.lerp(Color("3c535e"),amount*.6)
	world.get_node("Sun").light_color=_environment_state.sun_color.lerp(Color("c9c1b0"),amount*.4)
	world.get_node("Sun").light_energy=lerpf(_environment_state.sun_energy,.58,amount)

func _group_eye(actors: Array[Vector3], basis: Basis, aspect: float) -> Vector3:
	# Solve the left and right frustum limits independently. Hui's mantle
	# gets extra space, without adding the same margin to Xiaoman's side.
	var slope:=tan(deg_to_rad(27.5))*.86
	var left:=-INF
	var right:=-INF
	var top:=-INF
	var bottom:=-INF
	for i in actors.size():
		for h: float in [-.14,3.35 if i==2 else 2.05]:
			var q:=basis.inverse()*(actors[i]+Vector3.UP*h)
			var pad:=.86 if i==2 else .42
			left=maxf(left,q.z+(pad-q.x)/(slope*aspect))
			right=maxf(right,q.z+(pad+q.x)/(slope*aspect))
			top=maxf(top,q.z+q.y/slope)
			bottom=maxf(bottom,q.z-q.y/slope)
	var z:=maxf((left+right)*.5,(top+bottom)*.5)
	var player_depth: float=(basis.inverse()*actors[0]).z
	return basis*Vector3((right-left)*slope*aspect*.5,(top-bottom)*slope*.5,maxf(z,player_depth+4.45))

func _camera() -> void:
	if elapsed<.65:
		camera.global_transform=_camera_start
		camera.fov=_game_camera.fov
	else:
		camera.global_transform=_close
		var hands:=smoothstep(.65,7.6,elapsed)
		var feed:=smoothstep(8.,14.,elapsed)
		var summit:=smoothstep(14.,19.5,elapsed)
		var return_to_cast:=smoothstep(20.,PACT_START,elapsed)
		var eye:=_establish.lerp(_close.origin,hands)
		eye=eye.lerp(_detail,feed).lerp(_camera_take.origin,summit)
		camera.global_position=eye.lerp(_close.origin,return_to_cast)
		if elapsed>=PACT_START:
			var t:=elapsed-PACT_START
			var approach:=smoothstep(0.,5.6,t)
			var lift:=smoothstep(12.,20.,t)
			var track:=approach*(1.-lift)
			camera.global_basis=Basis(Vector3.UP,PACT_ARC*.46*track)*_camera_take.basis
			# 后退的同时只托起半米构图中心，晶体尖端与人物脚下都留在画面内。
			var near_focus:=_pivot+Vector3.UP*.50
			var depth:=6.63-.14*sin(PI*smoothstep(4.,12.,t))
			var start_focus:=_close.origin-_camera_take.basis.z*5.6
			var end_focus:=world.to_global(Vector3(0,3.92,0))
			var far_depth:=_camera_take.origin.distance_to(world.to_global(Vector3(0,3.2,0)))
			var focus:=start_focus.lerp(near_focus,approach).lerp(end_focus,lift)
			var radius:=lerpf(lerpf(5.6,depth,approach),far_depth,lift)
			var wide:=smoothstep(18.,TOWN_START-PACT_START,t)
			camera.global_position=focus+camera.global_basis.z*(radius+10.55*wide)
		camera.fov=55.
	var dissolve:=smoothstep(TOWN_START-2.35,TOWN_START,elapsed)
	_fade.color=Color("030508").lerp(Color("090f19"),dissolve)
	_fade.color.a=maxf(1.-smoothstep(0.,.65,absf(elapsed-.65)),dissolve)
	_subtitle.modulate.a*=1.-_fade.color.a

func _bone(bone_name: String) -> Transform3D:
	return _skeleton.global_transform*_skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name))

func _pose(bone_name: String,angles: Vector3) -> void:
	var index:=_skeleton.find_bone(bone_name)
	_skeleton.set_bone_pose_rotation(index,_skeleton.get_bone_pose_rotation(index)*Quaternion.from_euler(angles))
	_skeleton.force_update_all_bone_transforms()

func _aim(bone_name: String,child_name: String,direction: Vector3,weight: float) -> void:
	var index:=_skeleton.find_bone(bone_name)
	var child:=_skeleton.find_bone(child_name)
	var at:=_skeleton.get_bone_global_pose(index)
	var next:=_skeleton.get_bone_global_pose(child)
	var turn:=Quaternion((next.origin-at.origin).normalized(),direction.normalized())
	var parent:=_skeleton.get_bone_parent(index)
	var rotation:=_skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var desired:=rotation.inverse()*turn*at.basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(index,_skeleton.get_bone_pose_rotation(index).slerp(desired,weight))
	_skeleton.force_update_all_bone_transforms()

func _finish() -> void:
	playing=false
	_restore(false)
	var callback:=_callback
	_callback=Callable()
	if callback.is_valid(): callback.call()
	finished.emit()

func _restore(cancelled: bool) -> void:
	if is_instance_valid(_lighting): _lighting.queue_free()
	world.player.process_mode=_player_mode
	world.player._invulnerability_remaining=_protection
	_animator.advance(0)
	_skeleton.set_bone_pose_scale(_skeleton.find_bone("chest"),_chest_scale)
	_animator.process_mode=_animation_state[0]
	_animator.callback_mode_process=_animation_state[1]
	_animator.speed_scale=_animation_state[2]
	if is_instance_valid(_weapon) and is_instance_valid(_weapon_parent):
		if _holstered: _weapon.reparent(_weapon_parent,false)
		_weapon.transform=_weapon_pose
	_holster.queue_free()
	_game_camera.make_current()
	if is_instance_valid(camera): camera.queue_free()
	if is_instance_valid(_layer): _layer.queue_free()
	for eye in _eyes: eye.scale.y=1.
	if cancelled: chest_ember.queue_free()
	else:
		var remaining:=BoneAttachment3D.new()
		remaining.name="RemainingEmber"
		remaining.bone_name="chest"
		_skeleton.add_child(remaining)
		chest_ember.reparent(remaining,true)
	half_ember.queue_free()
	for node: Node in _visibility:
		if is_instance_valid(node): node.visible=_visibility[node]
	art.victory_lighting=_art_state[0]
	art.victory_calm=_art_state[1]
	art.victory_lamps=_art_state[2]
	art.victory_core=_art_state[3]
	art.residents[2].get_node("Head").transform=_xiaoman_head
	art.residents[2].get_node("Offering").transform=_xiaoman_arms
	if cancelled:
		world.player.get_node("Visuals").rotation.y=_facing
		art.accord.global_transform=_hui_state.root
		for path in ["Body","Body/Crown","Body/MantleL","Body/MantleR"]: art.accord.get_node(path).transform=_hui_state[path]
		for i in art.core_rings.size(): art.core_rings[i].transform=_core_state[i]
		var env: Environment=world.get_node("WorldEnvironment").environment
		for key in ["background_color","ambient_light_color","ambient_light_energy","fog_light_color","fog_density"]: env.set(key,_environment_state[key])
		world.get_node("Sun").light_color=_environment_state.sun_color
		world.get_node("Sun").light_energy=_environment_state.sun_energy
		for state: Array in _memory_lights:
			if is_instance_valid(state[0]): state[0].light_energy=state[1]
		for state: Array in _memory_positions:
			if is_instance_valid(state[0]): state[0].position=state[1]
		_visuals.queue_free()
	if world.story!=null: world.story.set_cinematic(false)
	get_node("/root/MusicManager").set_ambience_duck(self,false)

func _exit_tree() -> void:
	if playing and is_instance_valid(world.player):
		playing=false
		_restore(true)
