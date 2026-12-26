extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## Runs in the actual night layer. No replacement scenery or player teleport.
signal finished
const FIRST_DURATION := 24.0
const Response = preload("res://scenes/dungeon/level07/lamp_response.gd")
const DURATION := FIRST_DURATION+Response.DURATION
const RETURN_SECONDS := 1.6
const Art = preload("res://addons/ziyuan_level07/art.gd")
const LINES := [
	[.9,4.3,"晦", "……还要把我绑回去吗？"],
	[4.6,7.6,"拾火者", "你看，剑收起来了。我就在这儿。"],
	[8.,12.,"小满", "别抢走它。像从前那样，让这点火歇一会儿。"],
	[12.5,16.5,"晦", "……就这一点。别再靠近。"],
	[19.,23.5,"小满", "第一盏灯还在。沿着灯路，我们把人带回去。"]
]
var _answer_at := -1.0
var playing := false
var played := false
var elapsed := 0.0
var world: Node3D
var art: Node3D
var camera: Camera3D
var _callback: Callable
var _start: Transform3D
var _meeting: Transform3D
var _wide: Transform3D
var _camera_axis: Vector3
var _group_focus: Vector3
var _group_distance := 12.0
var _animation_speed := 1.0
var _chest_pose_scale := Vector3.ONE
var _breath := 0.0
var _respect := 0.0
var _attention: Vector3
var _skeleton: Skeleton3D
var _callback_mode: int
var _facing: float
var _toward_hui: float
var _hui: Node3D
var _hui_start: Transform3D
var _rest_at: Vector3
var _recoil_mid: Vector3
var _hui_body_start: Transform3D
var _crown_start := 0.0
var _mantle_start := 0.0
var _xiaoman: Node3D
var _xiaoman_start: Transform3D
var _xiaoman_head_start: Transform3D
var _approach: Array[Vector3] = []
var _approach_length := 0.0
var _walk_direction := Vector3.FORWARD
var _weapon: Node3D
var _weapon_parent: Node
var _weapon_pose: Transform3D
var _weapon_visible := false
var _weapon_stowed := false
var _holster: BoneAttachment3D
var _lantern_light: OmniLight3D
var _offer: Node3D
var _fire: Node3D
var _shelter: Node3D
var _chest: Node3D
var _chest_light: OmniLight3D
var _subtitle_layer: CanvasLayer
var _subtitle: Label
var _caption := ""
var _fade: ColorRect
var _response: Node3D
var _player_mode: int
var _animation_mode: int
var _protection: float
var _animator: AnimationPlayer
var _visibility: Dictionary = {}
var _actor_modes: Dictionary = {}
var _lamp_state: Array = []
var _mist: Array[MeshInstance3D] = []
var _wound: Node3D
var _host: Node
var _game_camera: Camera3D

const Balance=preload("res://scenes/dungeon/level07/balance_lighting.gd")
var _lighting: Balance

func _ready() -> void:
	world=get_parent()
	_build_mist.call_deferred()

func _build_mist() -> void:
	var gradient:=Gradient.new()
	gradient.set_color(0,Color(1,1,1,.30))
	gradient.set_color(1,Color(1,1,1,0))
	var texture:=GradientTexture2D.new()
	texture.gradient=gradient
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5)
	texture.fill_to=Vector2(.98,.5)
	for i in 4:
		var mesh:=MeshInstance3D.new()
		mesh.mesh=QuadMesh.new()
		mesh.mesh.size=Vector2(3.5,2.2)
		var material:=StandardMaterial3D.new()
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		material.albedo_texture=texture
		material.albedo_color=Color(.10,.14,.20,.38)
		material.no_depth_test=false
		mesh.material_override=material
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.position=Vector3(cos(i*1.7)*1.65,.8+i*.18,sin(i*1.7)*1.65)
		mesh.visible=false
		add_child(mesh)
		_mist.append(mesh)

func play(continuation: Callable) -> bool:
	if played or playing or not world.boss.is_dead() or world.player.is_dead(): return false
	played=true
	playing=true
	_callback=continuation
	elapsed=0
	art=world.get_node_or_null("SanctumArt")
	if art!=null:
		art.victory_lighting=true
		art.begin_standoff()
	_host=world.get_parent()
	_game_camera=world.get_node("Camera3D")
	_start=_game_camera.global_transform
	var player: CharacterBody3D=world.player
	_player_mode=player.process_mode
	_protection=player._invulnerability_remaining
	player._invulnerability_remaining=maxf(30.,_protection)
	player.velocity=Vector3.ZERO
	player.process_mode=Node.PROCESS_MODE_DISABLED
	for overlay in player.find_children("*","CanvasLayer",true,false): _hide(overlay)
	_animator=player.get_node("Visuals/Model/AnimationPlayer")
	_animation_mode=_animator.process_mode
	_callback_mode=_animator.callback_mode_process
	_animation_speed=_animator.speed_scale
	_animator.speed_scale=1.
	_animator.process_mode=Node.PROCESS_MODE_PAUSABLE
	_animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animator.play("locomotion/Idle_A",.35)
	_skeleton=player.get_node("Visuals/Model/Knight/Rig_Medium/Skeleton3D")
	_chest_pose_scale=_skeleton.get_bone_pose_scale(_skeleton.find_bone("chest"))
	_facing=player.get_node("Visuals").rotation.y
	for actor: Node3D in world.actors:
		_actor_modes[actor]=actor.process_mode
		actor.cancel_cast()
		actor.velocity=Vector3.ZERO
		actor.process_mode=Node.PROCESS_MODE_DISABLED
	for node in world.hall.find_children("*","Label3D",true,false): _hide(node)
	if _host.get("_hud")!=null:
		_hide(_host._hud)
		_hide(_host._boss_bar)
	if world.story!=null: world.story.set_cinematic(true)
	for lamp: Node3D in world.lamps:
		var lights: Array=[]
		for child in lamp.get_children():
			if child is OmniLight3D: lights.append([child,child.light_energy])
		_lamp_state.append([lamp,lamp.visible,lamp.scale,lights])
		lamp.hide()
	world.shadow.hide()
	world.ward.hide()
	for node in world.hall.get_children():
		if node is Node3D and node.position.distance_to(world.pos(world.RIFT))<.01:
			_wound=node
	for wave in world.surge: wave.hide()
	_hide(world.string)
	_hide(world.ember)
	_stage_interaction()
	_compose_camera()
	_response=Response.new()
	add_child(_response)
	_response.build(world,art)
	_lighting=Balance.new()
	add_child(_lighting)
	_lighting.build(world,art)
	camera=Camera3D.new()
	camera.name="VictoryCamera"
	camera.far=220
	camera.near=.10
	camera.fov=_game_camera.fov
	add_child(camera)
	camera.global_transform=_start
	camera.make_current()
	get_node("/root/MusicManager").set_ambience_duck(self,true)
	return true

func _stage_interaction() -> void:
	_hui=art.accord
	_hui_start=_hui.global_transform
	# Leave the interaction disc clear before control returns. Land on the
	# flat north apron, inside the second lamp and outside the heart rings.
	var feet: Vector3=world.player.global_position
	feet.y=_hui_start.origin.y
	_rest_at=world.to_global(Vector3(-.85,0,-4.55))
	if feet.distance_to(_rest_at)<3.4:
		_rest_at=world.to_global(Vector3(-4.25,0,-2.45))
	_recoil_mid=_hui_start.origin.lerp(_rest_at,.5)
	var nearest:=Geometry3D.get_closest_point_to_segment(feet,_hui_start.origin,_rest_at)
	if nearest.distance_to(feet)<2.2:
		var normal:=(_rest_at-_hui_start.origin).cross(Vector3.UP).normalized()
		if normal.dot(feet-nearest)>0.: normal=-normal
		_recoil_mid+=normal*(2.2-nearest.distance_to(feet))*1.6
	_hui_body_start=_hui.get_node("Body").transform
	_crown_start=_hui.get_node("Body/Crown").rotation.x
	_mantle_start=_hui.get_node("Body/MantleL").rotation.z
	_xiaoman=art.residents[2]
	_xiaoman_start=_xiaoman.global_transform
	_xiaoman_head_start=_xiaoman.get_node("Head").transform
	_offer=_xiaoman.get_node("Offering")
	# Follow the third shrine's outer edge before joining its existing causeway.
	# Only the presentation figure walks; the fixture and its interaction root stay.
	# Round the outside of the south column before turning toward the night heart.
	var knots: Array[Vector3]=[_xiaoman_start.origin]
	for point: Vector3 in [
		Vector3(9.42,0,7.16),Vector3(8.38,0,7.42),
		Vector3(7.08,0,6.95),Vector3(6.48,0,5.32),Vector3(6.18,0,3.14),
		Vector3(4.35,0,1.35)]:
		knots.append(world.to_global(point))
	for i in knots.size()-1:
		for j in 12:
			_approach.append(knots[i].cubic_interpolate(knots[i+1],knots[maxi(0,i-1)],knots[mini(knots.size()-1,i+2)],j/12.))
	_approach.append(knots.back())
	for i in _approach.size()-1: _approach_length+=_approach[i].distance_to(_approach[i+1])
	_weapon=world.player.get_node("WeaponLoadout")._model
	_weapon_parent=_weapon.get_parent()
	_weapon_pose=_weapon.transform
	_weapon_visible=_weapon.visible
	_holster=BoneAttachment3D.new()
	_holster.name="CinematicHolster"
	_holster.bone_name="hips"
	_skeleton.add_child(_holster)
	_lantern_light=OmniLight3D.new()
	_offer.add_child(_lantern_light)
	_lantern_light.position=Vector3(0,-.22,.38)
	_lantern_light.light_color=Color("dcc28a")
	_lantern_light.light_energy=.35
	_lantern_light.omni_range=3.2
	var player_at: Vector3=world.player.global_position
	var hui_at:=_rest_at
	var away:=player_at-hui_at
	away.y=0
	if away.length()<.1: away=Vector3.BACK
	away=away.normalized()
	_toward_hui=atan2(away.x,away.z)
	_chest=Node3D.new()
	world.player.get_node("Visuals").add_child(_chest)
	_chest.position=Vector3(0,1.08,-.25)
	var gold:=Art.glow("c6a66e")
	Art.spark(_chest,Vector3.ZERO,.065,gold)
	var light:=OmniLight3D.new()
	light.light_color=Color("e3c38a")
	light.light_energy=.18
	light.omni_range=1.3
	_chest.add_child(light)
	_chest_light=light
	_fire=Node3D.new()
	add_child(_fire)
	Art.spark(_fire,Vector3.ZERO,.11,gold)
	_shelter=Node3D.new()
	add_child(_shelter)
	# Three open arcs cradle a fragment: no cage, attack ring or fuel transfer.
	for i in 3:
		var arc:=Art.arc(_shelter,Vector3.ZERO,.31+i*.045,.2,PI*1.65,.016,Art.glow("668d9d"))
		arc.rotation=Vector3(.4+i*.65,i*.9,0)
	_fire.hide()
	_shelter.hide()
	_subtitle_layer=CanvasLayer.new()
	_subtitle_layer.layer=45
	add_child(_subtitle_layer)
	var layout:=Control.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_subtitle_layer.add_child(layout)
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
	_subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_font_override("font",preload("res://scenes/ui/dungeon_font.tres"))
	_subtitle.add_theme_font_size_override("font_size",25)
	_subtitle.add_theme_color_override("font_color",Color("fff1d5"))
	_subtitle.add_theme_color_override("font_shadow_color",Color(0,0,0,.9))
	_subtitle.add_theme_constant_override("shadow_offset_y",2)
	_subtitle.add_theme_constant_override("outline_size",4)
	_subtitle.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _act(delta: float) -> void:
	# Evaluate the existing idle once, then apply local bone poses; no detached hands.
	_animator.advance(delta)
	_skeleton.force_update_all_bone_transforms()
	var restore:=1.-smoothstep(DURATION,DURATION+RETURN_SECONDS,elapsed)
	_approach_with_lantern()
	var settle:=smoothstep(0.,3.8,elapsed)
	_hui.global_position=_hui_start.origin.lerp(_recoil_mid,settle).lerp(_recoil_mid.lerp(_rest_at,settle),settle)
	_player_act(restore)
	# Hui's last relaxation follows the player's respectful withdrawal, not a
	# victory timer alone. He remains wounded and does not surrender his heart.
	var soften:=smoothstep(11.5,15.8,elapsed)*lerpf(.45,1.,_respect)
	_hui._art.plume.set_shader_parameter("rim",Color("997ca8").lerp(Color("7ba5b1"),soften))
	_hui._art.dusk.set_shader_parameter("rim",Color("705780").lerp(Color("547a8c"),soften))
	var guard:=_window(4.,5.6,10.,13.8)*(1.-_respect)
	var relief:=_nod(14.8,18.5)
	var echo:=_nod(28.8,31.)+.8*_nod(33.,35.)+.65*_nod(37.6,40.)
	var recoil:=sin(smoothstep(0.,3.,elapsed)*PI)
	var toward_player: Vector3=world.player.global_position-_hui.global_position
	_hui.rotation.y=lerp_angle(_hui_start.basis.get_euler().y,atan2(-toward_player.x,-toward_player.z),smoothstep(2.,5.,elapsed))
	var body: Node3D=_hui.get_node("Body")
	var collapse:=smoothstep(.15,2.8,elapsed)
	body.position=_hui_body_start.origin+Vector3.DOWN*.09*collapse
	body.rotation.x=lerpf(_hui_body_start.basis.get_euler().x,lerpf(-.62,-.34,soften),collapse)
	body.rotation.z=lerpf(_hui_body_start.basis.get_euler().z,lerpf(.12,.065,soften),collapse)
	body.get_node("Crown").rotation.x=lerpf(_crown_start,lerpf(-.46,-.17,soften)+recoil*.22,smoothstep(0.,2.8,elapsed))
	body.get_node("MantleL").rotation.z=lerpf(_mantle_start,lerpf(.42,.15,soften),smoothstep(0.,2.8,elapsed))
	body.get_node("MantleR").rotation.z=-body.get_node("MantleL").rotation.z
	body.get_node("Heart").scale=Vector3.ONE*(1.+.055*sin(elapsed*1.6))
	body.rotation.x+=-.11*guard+.07*relief+.018*sin(elapsed*1.55)*collapse
	body.get_node("MantleL").rotation.z+=.24*guard-.12*relief-.09*echo
	body.get_node("MantleR").rotation.z-=.15*guard-.08*relief-.06*echo
	body.get_node("Heart").scale*=1.+.10*echo+.09*relief
	var hand: Vector3=_skeleton.to_global(_skeleton.get_bone_global_pose(_skeleton.find_bone("hand.l")).origin)
	var watch:=_hui.to_local(hand)
	body.get_node("Crown").rotation.y=clampf(atan2(-watch.x,-watch.z),-.18,.18)*smoothstep(3.8,6.,elapsed)
	body.get_node("Crown").rotation.x+=.045*_nod(14.,16.)
	var strain:=.52*_window(.4,2.,3.,5.)+.36*_nod(14.,16.)+.21*_nod(39.,41.)
	for eye_name in ["EyeL","EyeR"]:
		var eye:=body.get_node_or_null("Crown/"+eye_name) as Node3D
		if eye: eye.scale.y=1.-strain
	var shell:=1.-smoothstep(.2,2.8,elapsed)
	for joint_name in ["ShellL","ShellR","FissureL","FissureR"]:
		body.get_node(joint_name).scale=Vector3.ONE*maxf(.001,shell)
		body.get_node(joint_name).visible=shell>.001
	# The attached arms carry the real hand-lantern throughout the approach.
	var lift:=smoothstep(7.,9.5,elapsed)*(1.-smoothstep(16.,19.,elapsed))
	_offer.rotation.x=-.65*lift+.027*sin(elapsed*2.1)*_window(5.5,7.,13.,14.5)
	_offer.rotation.z=-_xiaoman.rotation.z*.62
	var toward_hui:=_hui.global_position-_xiaoman.global_position
	var xiao_to_player: Vector3=world.player.global_position-_xiaoman.global_position
	var xiao_yaw:=atan2(toward_hui.x,toward_hui.z)
	if elapsed<14.:
		xiao_yaw=lerp_angle(atan2(_walk_direction.x,_walk_direction.z),xiao_yaw,smoothstep(12.,14.,elapsed))
	xiao_yaw=lerp_angle(xiao_yaw,atan2(xiao_to_player.x,xiao_to_player.z),.30*_window(7.8,9.,10.3,12.))
	_xiaoman.global_rotation.y=lerp_angle(_xiaoman_start.basis.get_euler().y,xiao_yaw,maxf(lift,smoothstep(4.4,6.4,elapsed)))
	_xiaoman.get_node("Head").rotation.x=_xiaoman_head_start.basis.get_euler().x+.09*_nod(9.,10.5)+.06*_nod(14.,16.)
	_xiaoman.get_node("Head").rotation.y=_xiaoman_head_start.basis.get_euler().y+clampf(wrapf(atan2(xiao_to_player.x,xiao_to_player.z)-xiao_yaw,-PI,PI),-.39,.39)*_window(7.1,8.6,10.6,12.3)
	var from: Vector3=_offer.to_global(Vector3(0,-.22,.38))
	var rest: Vector3=body.to_global(Vector3(1.0,1.64,-1.10))
	var travel:=smoothstep(11.5,16.,elapsed)
	_fire.global_position=from.lerp(rest,travel)+Vector3.UP*sin(travel*PI)*.35
	_shelter.global_position=rest
	_fire.visible=elapsed>=11.5 and elapsed<FIRST_DURATION
	_shelter.visible=elapsed>=14. and elapsed<FIRST_DURATION
	var release:=1.-smoothstep(22.,FIRST_DURATION,elapsed)
	_fire.scale=Vector3.ONE*release
	_shelter.scale=Vector3.ONE*smoothstep(14.,16.5,elapsed)*release
	_chest.visible=true
	_caption=""
	_subtitle.modulate.a=0
	var lines: Array=LINES if elapsed<FIRST_DURATION else Response.LINES
	var local_time:=elapsed if elapsed<FIRST_DURATION else elapsed-FIRST_DURATION
	for line: Array in lines:
		if local_time>=line[0] and local_time<=line[1]:
			_caption=line[2]+"：「"+line[3]+"」"
			_subtitle.text=_caption
			if _answer_at<0. and elapsed>=10.5 and elapsed<11.9:
				_subtitle.text+="  [" + Keys.key("interact") + "] 收回手"
			_subtitle.modulate.a=smoothstep(line[0],line[0]+.35,local_time)*(1.-smoothstep(line[1]-.35,line[1],local_time))
			break

func _approach_with_lantern() -> void:
	# Short hesitation while checking the player's hand.
	var progress:=.48*smoothstep(5.5,9.4,elapsed)+.52*smoothstep(9.65,14.,elapsed)
	var remaining:=_approach_length*progress
	for i in _approach.size()-1:
		var length:=_approach[i].distance_to(_approach[i+1])
		if remaining<=length or i==_approach.size()-2:
			var fraction:=clampf(remaining/maxf(.001,length),0.,1.)
			_xiaoman.global_position=_approach[i].lerp(_approach[i+1],fraction)
			_walk_direction=(_approach[i+1]-_approach[maxi(0,i-1)]).lerp(_approach[mini(i+2,_approach.size()-1)]-_approach[i],fraction).normalized()
			break
		remaining-=length
	var walking:=_window(5.5,6.5,8.4,9.4)+_window(9.65,10.65,12.8,14.)
	var stride:=_approach_length*progress*PI/.38
	_xiaoman.get_node("LegL").rotation.x=sin(stride)*.28*walking
	_xiaoman.get_node("LegR").rotation.x=-sin(stride)*.28*walking
	_xiaoman.rotation.x=.045*walking+.10*_window(12.,14.8,16.,19.)
	_xiaoman.rotation.z=.028*cos(stride)*walking
	_xiaoman.global_position.y+=pow(sin(stride),2.)*.019*walking

func _window(start: float,rise: float,fall: float,end: float) -> float:
	return smoothstep(start,rise,elapsed)*(1.-smoothstep(fall,end,elapsed))

func _nod(start: float,end: float) -> float:
	return sin(PI*smoothstep(start,end,elapsed))

func _player_act(restore: float) -> void:
	var visuals: Node3D=world.player.get_node("Visuals")
	var stop:=smoothstep(1.,3.8,elapsed)
	_respect=smoothstep(12.6 if _answer_at<0. else _answer_at,15. if _answer_at<0. else _answer_at+1.7,elapsed)
	_breath=sin(elapsed*1.55+.70*(1.-exp(-elapsed*.18)))
	var settling:=1.-smoothstep(0.,13.,elapsed)
	var open:=smoothstep(3.8,6.,elapsed)*(1.-_respect)
	var route_gesture:=maxf(_window(21.,23.,25.,28.),maxf(_window(31.,32.6,34.,36.),_window(35.8,37.2,38.6,40.)))
	var touch:=maxf(_respect*(1.-smoothstep(16.5,19.,elapsed)),_window(40.,42.5,45.5,47.5))
	var hui_at:=_hui.global_position+Vector3.UP*1.9
	_attention=hui_at
	var listen:=_window(6.8,8.4,10.1,12.)
	_attention=_attention.lerp(_xiaoman.global_position+Vector3.UP*1.65,listen)
	if elapsed>=10.1 and elapsed<14.:
		var following: Vector3=(_xiaoman.global_position+Vector3.UP*1.4).lerp(_hui.global_position+Vector3.UP*1.35,smoothstep(10.1,13.,elapsed))
		_attention=_attention.lerp(following,_window(10.1,10.8,13.,14.))
	var lamp_target: Vector3=world.lamps[0].global_position
	lamp_target=lamp_target.lerp(world.lamps[1].global_position,smoothstep(30.,32.,elapsed))
	lamp_target=lamp_target.lerp(world.lamps[2].global_position,smoothstep(35.8,37.4,elapsed))
	_attention=_attention.lerp(lamp_target,_window(19.,22.,42.,44.))
	var base:=lerp_angle(_facing,_toward_hui,stop)
	var toward: Vector3=_attention-world.player.global_position
	var target_yaw:=atan2(-toward.x,-toward.z)
	# Keep looking over the same shoulder as the route crosses behind us.
	var turn:=wrapf(target_yaw-base,-PI,PI)
	if elapsed>=19. and elapsed<45. and absf(turn)>2.4:
		turn*=1.-smoothstep(2.4,PI,absf(turn))
	var shoulder_turn:=clampf(turn,-1.65,1.65)*maxf(listen*.52,_window(19.,22.,42.,45.)*.25)
	visuals.rotation.y=base+shoulder_turn*restore
	var gaze:=clampf(turn-shoulder_turn,-.75,.75)*restore
	var lean: float=(.045*open-.018*touch+_breath*(.010+.012*settling))*restore
	var sway: float=(.012*sin(elapsed*.46)-.012*stop)*restore
	_pose_bone("spine",Vector3(lean,gaze*.14,sway))
	_pose_bone("chest",Vector3(_breath*(.010+.008*settling),gaze*.10,-sway*.45)*restore)
	var chest:=_skeleton.find_bone("chest")
	var expansion:=_breath*.007*restore
	_skeleton.set_bone_pose_scale(chest,_chest_pose_scale*Vector3(1.+expansion,1.+expansion*.5,1.+expansion))
	_skeleton.force_update_all_bone_transforms()
	var head:=_skeleton.find_bone("head")
	var head_at:=_skeleton.to_global(_skeleton.get_bone_global_pose(head).origin)
	var pitch:=clampf(-atan2(_attention.y-head_at.y,Vector2(toward.x,toward.z).length()),-.14,.18)
	var nod:=.065*_nod(4.4,5.6)+.085*_nod(9.1,10.5)+.10*_nod(13.2,15.2)+.06*_nod(24.,25.8)
	_pose_bone("head",Vector3(pitch+nod,gaze*.76,-sway*.5)*restore)
	var sheath:=_window(1.8,3.8,4.4,6.)
	_aim_bone("upperarm.r","lowerarm.r",Vector3(-.18,-.96,.13).lerp(Vector3(-.60,-.65,-.45),sheath),stop*restore)
	_aim_bone("lowerarm.r","hand.r",Vector3(-.05,-.98,.10).lerp(Vector3(.05,-.30,-.95),sheath),stop*restore)
	if elapsed>=4.4 and not _weapon_stowed:
		# Transfer at the hand's hip pose, preserving the actual world transform.
		# No duplicate weapon, inventory switch, or independent flying prop.
		_weapon.reparent(_holster,true)
		_weapon_stowed=true
	var reach:=maxf(open,route_gesture*.55)
	var upper:=Vector3(.24,-.55,.80).lerp(Vector3(.18,-.60,.78),touch)
	var lower:=Vector3(-.20,.30,.93).lerp(Vector3(-.70,.45,-.15),touch)
	var hands:=maxf(maxf(reach,touch),_window(10.,11.,15.,18.)*.82)*restore
	_aim_bone("upperarm.l","lowerarm.l",upper,hands)
	_aim_bone("lowerarm.l","hand.l",lower,hands)
	_pose_bone("hand.l",Vector3(.25,0,.32)*hands)
	# Breath and acknowledgements remain attached to the moving chest, not a
	# stationary icon. No fragment leaves this ember and no inventory is modified.
	var chest_at:=_skeleton.to_global(_skeleton.get_bone_global_pose(chest).origin)
	_chest.global_position=chest_at-visuals.global_basis.z*.17+Vector3.UP*.04
	_chest.scale=Vector3.ONE*(.90+.045*_breath+.12*route_gesture)
	_chest_light.light_energy=.16+.018*_breath+.045*route_gesture

func _pose_bone(bone_name: String,angles: Vector3) -> void:
	var index:=_skeleton.find_bone(bone_name)
	if index>=0:
		_skeleton.set_bone_pose_rotation(index,_skeleton.get_bone_pose_rotation(index)*Quaternion.from_euler(angles))
		_skeleton.force_update_all_bone_transforms()

func _aim_bone(bone_name: String,child_name: String,direction: Vector3,weight: float) -> void:
	var index:=_skeleton.find_bone(bone_name)
	var child:=_skeleton.find_bone(child_name)
	if index<0 or child<0: return
	var at:=_skeleton.get_bone_global_pose(index)
	var next:=_skeleton.get_bone_global_pose(child)
	var turn:=Quaternion((next.origin-at.origin).normalized(),direction.normalized())
	var parent:=_skeleton.get_bone_parent(index)
	var parent_rotation:=_skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var desired:=parent_rotation.inverse()*turn*at.basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(index,_skeleton.get_bone_pose_rotation(index).slerp(desired,weight))
	_skeleton.force_update_all_bone_transforms()

func _shot(at: Vector3,target: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY,at).looking_at(target,Vector3.UP)

func _compose_camera() -> void:
	var people: Array[Vector3]=[world.player.global_position,_hui.global_position,_xiaoman.global_position]
	people.append(_rest_at)
	people.append(_approach.back())
	_group_focus=(people[0]+people[1]+people[2])/3.+Vector3.UP*1.2
	var size:=get_viewport().get_visible_rect().size
	var aspect:=size.x/maxf(1.,size.y)
	# Choose the axis once from the real positions. There is no orbit or live
	# reframing, and the whole trio stays in view during the hand/lantern exchange.
	var preferred:=Vector3(-.65,0,.76).normalized()
	var best_score:=-INF
	var chosen:=preferred
	var distance:=9.
	for angle: float in [0.,-.12,.12]:
		_camera_axis=preferred.rotated(Vector3.UP,angle)
		_group_distance=8.25
		for attempt in 45:
			_meeting=_group_shot(_group_focus,_group_distance)
			var fits:=true
			for i in people.size():
				for height: float in [.0,3.9 if i in [1,3] else 2.0]:
					var point:=_meeting.affine_inverse()*(people[i]+Vector3.UP*height)
					var half: float=-point.z*tan(deg_to_rad(55.)*.5)
					fits=fits and half>.01 and absf(point.x)<half*aspect*.84 and absf(point.y)<half*.77
			if fits: break
			_group_distance+=.25
		var blocked:=false
		for person in people:
			for height: float in [1.05,1.70]:
				for part: Node in world.curtain.find_children("*","MeshInstance3D",true,false):
					var mesh:=part as MeshInstance3D
					if mesh.is_visible_in_tree() and mesh.get_aabb().grow(.05).intersects_segment(mesh.to_local(_meeting.origin),mesh.to_local(person+Vector3.UP*height))!=null:
						blocked=true
		# Compare projected shoulder positions at both ends of the walk.
		var score:=2.5
		for pair in [[1,2],[3,2],[3,4]]:
			var shoulder: Vector3=_meeting.affine_inverse()*(people[0]+Vector3.UP*1.25)
			for index: int in pair:
				var other: Vector3=_meeting.affine_inverse()*(people[index]+Vector3.UP*(1.8 if index in [1,3] else 1.25))
				var delta:=shoulder/shoulder.z-other/other.z
				score=minf(score,Vector2(delta.x,delta.y*.6).length()*_group_distance)
		score-=absf(angle)*.65
		if blocked: score-=10.
		if score>best_score:
			best_score=score
			chosen=_camera_axis
			distance=_group_distance
	_camera_axis=chosen
	_group_distance=distance
	_meeting=_group_shot(_group_focus,_group_distance)
	var center: Vector3=world.to_global(Vector3(0,.8,0))
	_wide=_group_shot(center,maxf(19.,_group_distance))

func _group_shot(focus: Vector3,distance: float) -> Transform3D:
	return _shot(focus+(_camera_axis+Vector3.UP*.58)*distance,focus)

func _hide(node: Node) -> void:
	_visibility[node]=node.visible
	node.hide()

func _input(event: InputEvent) -> void:
	if playing and _answer_at<0. and elapsed>=10.5 and elapsed<11.9 and event.is_action_pressed("interact"):
		_answer_at=elapsed
	if playing and not event.is_action("pause"): get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not playing:
		if not played and is_instance_valid(world.boss):
			for mist in _mist: mist.visible=world.boss.phase==2 and world.boss.is_encounter_active()
		return
	_advance(delta)

func _advance(delta: float) -> void:
	elapsed=minf(DURATION+RETURN_SECONDS,elapsed+delta)
	_act(delta)
	var calm:=smoothstep(0.,4.,elapsed)
	if art!=null: art.victory_calm=calm
	if is_instance_valid(_wound):
		_wound.scale.y=maxf(.001,1.-calm)
		_wound.visible=calm<1.
	for i in _mist.size():
		var mist:=_mist[i]
		mist.visible=elapsed<5.
		mist.position=Vector3(cos(i*1.7)*(1.65+calm*1.9),.8+i*.18+calm*.45,sin(i*1.7)*(1.65+calm*1.9))
		mist.material_override.albedo_color.a=.38*(1.-smoothstep(0.,4.8,elapsed))
	_stable_camera(elapsed)
	if elapsed<FIRST_DURATION:
		var glow:=smoothstep(21.,23.5,elapsed)
		world.lamps[0].visible=glow>0.
		world.lamps[0].scale=Vector3.ONE*lerpf(.20,.42,glow)
		for entry: Array in _lamp_state[0][3]: entry[0].light_energy=.18*glow
		art.victory_lamps=Vector3(.12*glow,0,0)
	else:
		_response.sample(minf(Response.DURATION,elapsed-FIRST_DURATION))
	_lighting.sample(elapsed,.58*smoothstep(12.,22.,elapsed))
	if _host.get("_hud")!=null:
		_host._hud.hide()
		_host._boss_bar.hide()
	if elapsed>=DURATION+RETURN_SECONDS: _finish()

func _stable_camera(time: float) -> void:
	# One continuous take: locked axis and lens, gentle ease into the lamps' wider
	# space. Entry/exit alone fade; neither act boundary nor dialogue causes a cut.
	camera.fov=55.
	if time<.65:
		camera.global_transform=_start
		camera.fov=_game_camera.fov
	elif time<DURATION+RETURN_SECONDS*.5:
		var opening_push:=1.32*smoothstep(.65,14.,time)
		var reveal:=smoothstep(16.,32.,time)
		var exchange: Vector3=(_rest_at+world.player.global_position)*.5+Vector3.UP*1.35
		var drift:=(exchange-_group_focus).limit_length(.85)*smoothstep(4.,15.,time)
		var focus:=(_group_focus+drift).lerp(world.to_global(Vector3(0,.8,0)),reveal)
		var return_to_pair:=smoothstep(39.,48.,time)
		# Follow the three responses with a restrained lateral drift on the fixed axis.
		for i in 3:
			var cue: float=[28.8,33.,37.6][i]
			var emphasis:=_window(cue-2.3,cue,cue+.45,cue+2.75)
			focus+=(world.lamps[i].global_position-focus).limit_length(.54)*emphasis
		focus=focus.lerp(exchange,return_to_pair*.24)
		var distance:=lerpf(_group_distance-opening_push,maxf(19.,_group_distance),reveal)
		camera.global_transform=_group_shot(focus,distance-1.8*return_to_pair)
	else:
		camera.global_transform=_game_camera.global_transform
		camera.fov=_game_camera.fov
	var opacity:=0.0
	for cut: Array in [[.65,.65],[DURATION+RETURN_SECONDS*.5,RETURN_SECONDS*.5]]:
		var distance: float=absf(time-cut[0])
		opacity=maxf(opacity,1.-smoothstep(0.,cut[1],distance))
	_fade.color.a=opacity
	_subtitle.modulate.a*=1.-opacity

func _finish() -> void:
	if not playing: return
	playing=false
	_game_camera.make_current()
	camera.queue_free()
	camera=null
	world.player.process_mode=_player_mode
	world.player._invulnerability_remaining=_protection
	_animator.process_mode=_animation_mode
	_release_acting(false)
	for actor: Node3D in _actor_modes:
		if is_instance_valid(actor): actor.process_mode=_actor_modes[actor]
	for node: Node in _visibility:
		if is_instance_valid(node): node.visible=_visibility[node]
	if world.story!=null: world.story.set_cinematic(false)
	get_node("/root/MusicManager").set_ambience_duck(self,false)
	var continuation:=_callback
	_callback=Callable()
	if continuation.is_valid(): continuation.call()
	finished.emit()

func restore_lamps() -> void:
	if _lamp_state.is_empty(): return
	for state: Array in _lamp_state:
		state[0].scale=state[2]
		for entry: Array in state[3]: entry[0].light_energy=entry[1]
	if is_instance_valid(_response): _response.queue_free()
	if art!=null:
		art.victory_lighting=false
		art.victory_lamps=Vector3.ZERO
		art.victory_core=.65

func _release_acting(cancelled: bool) -> void:
	if is_instance_valid(_lighting): _lighting.queue_free()
	if is_instance_valid(_hui):
		for eye_name in ["EyeL","EyeR"]:
			var eye:=_hui.get_node_or_null("Body/Crown/"+eye_name) as Node3D
			if eye: eye.scale.y=1.
	if is_instance_valid(_weapon) and is_instance_valid(_weapon_parent):
		if _weapon_stowed: _weapon.reparent(_weapon_parent,false)
		_weapon.transform=_weapon_pose
		_weapon.visible=_weapon_visible
	if is_instance_valid(_holster): _holster.queue_free()
	if is_instance_valid(_lantern_light): _lantern_light.queue_free()
	if is_instance_valid(_response):
		_response.release_gestures()
		if cancelled: _response.queue_free()
	if is_instance_valid(_animator):
		_animator.advance(0)
		_animator.callback_mode_process=_callback_mode
		_animator.speed_scale=_animation_speed
		_skeleton.set_bone_pose_scale(_skeleton.find_bone("chest"),_chest_pose_scale)
		_skeleton.force_update_all_bone_transforms()
	if is_instance_valid(_chest): _chest.queue_free()
	if is_instance_valid(_fire): _fire.queue_free()
	if is_instance_valid(_shelter): _shelter.queue_free()
	if is_instance_valid(_subtitle_layer): _subtitle_layer.queue_free()
	if is_instance_valid(_offer): _offer.rotation=Vector3.ZERO
	if is_instance_valid(_xiaoman): _xiaoman.get_node("Head").transform=_xiaoman_head_start
	if is_instance_valid(_xiaoman):
		_xiaoman.get_node("LegL").rotation.x=0
		_xiaoman.get_node("LegR").rotation.x=0
		_xiaoman.rotation.x=0
	if cancelled:
		if is_instance_valid(_xiaoman): _xiaoman.global_transform=_xiaoman_start
		world.player.get_node("Visuals").rotation.y=_facing
		if is_instance_valid(_hui):
			_hui.global_transform=_hui_start
			_hui.get_node("Body").transform=_hui_body_start

func _exit_tree() -> void:
	if playing and is_instance_valid(world.player):
		world.player.process_mode=_player_mode
		world.player._invulnerability_remaining=_protection
		if is_instance_valid(_animator): _animator.process_mode=_animation_mode
		_release_acting(true)
		if is_instance_valid(_game_camera): _game_camera.make_current()
		for node: Node in _visibility:
			if is_instance_valid(node): node.visible=_visibility[node]
		for actor: Node3D in _actor_modes:
			if is_instance_valid(actor): actor.process_mode=_actor_modes[actor]
		if is_instance_valid(world.story): world.story.set_cinematic(false)
		if is_instance_valid(art):
			art.victory_calm=-1.
			art.victory_lighting=false
			art.victory_lamps=Vector3.ZERO
			art.victory_core=.65
		for state: Array in _lamp_state:
			if not is_instance_valid(state[0]): continue
			state[0].visible=state[1]
			state[0].scale=state[2]
			for entry: Array in state[3]:
				if is_instance_valid(entry[0]): entry[0].light_energy=entry[1]
	var music:=get_node_or_null("/root/MusicManager")
	if music!=null: music.set_ambience_duck(self,false)
