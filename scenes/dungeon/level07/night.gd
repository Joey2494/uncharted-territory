extends "res://scenes/dungeon/depths/depths.gd"
const Keys = preload("res://scripts/integration/game_controls.gd")
const Ice = preload("res://scenes/dungeon/level07/ice_ring.gd")
const LAMPS := [Vector2(-8,4),Vector2(0,-8),Vector2(8,4)]
const XIAOMAN_START := Vector2(10.,6.45)
const NEST := Vector2(4,4)
const PANEL := Vector2(6,4)
const SHIELD := Vector2(9,0)
const RIFT := Vector2(11,-2)
const ORIGIN := Vector2(-8,8.6)
enum Step {
	GUIDE, FIRST, CATCH, SHADOW, ECHO, NORTH, INTERCEPT, SECOND, CAST, BRIDGE,
	MEET, SCREEN, REST, TAKE, REFUGE, TUNE, SIGNAL, FIGHT, RESCUE, LAST,
	PIPE, THIN, SHARE, DAWN, END
}
var route := preload("res://scenes/dungeon/level07/night_walkways.gd").new()
var rings := preload("res://scenes/dungeon/level07/night_lamps.gd").new()
var conflict := preload("res://scenes/dungeon/level07/night_conflict.gd").new()
var escort := preload("res://scenes/dungeon/level07/night_escort.gd").new()
var refuge := preload("res://scenes/dungeon/level07/night_refuge.gd").new()
var step := Step.GUIDE
var lamps: Array[Node3D] = []
var curtain: Node3D
var collector: Node3D
var spark: Node3D
var string: MeshInstance3D
var memory: Node3D
var eater: CharacterBody3D
var light_path: Node3D
var beam: Node3D
var surge: Array[Node3D] = []
var quiet: Array[Node3D] = []
var moon: Label3D
var ward: Node3D
var shadow: Node3D
var ember: Node3D
var away := false
var seen := false
var resting := 0.0
var shut := false
var shield_time := 0.0
var drain_time := 0.0
var drained := false
var soothed := false
var next_page := ""
var released: Array[Node3D] = []
var gale:=AudioStreamPlayer.new()
var refuge_rings: Array[Node3D]=[]

func _ready() -> void:
	names = {"A":"第一古灯","B":"第二古灯","C":"第三古灯","D":"夜心"}
	zones = {"A":Rect2(-16,-4,12.5,20),"B":Rect2(-16,-16,32,12),"C":Rect2(3.5,-4,12.5,20),"D":Rect2(-3.5,-4,7,20)}
	names.merge({"F":"影主回音洞","E":"骨川断桥","G":"静夜庇护所"})
	for id: String in route.RAD:
		zones[id]=Rect2(route.point(id,24.,0.)-Vector2(3,3),Vector2(6,6))
	Ice.new().build(self)
	route.build(self)
	curtain.rotation.y = -0.5
	memory = mote(ORIGIN)
	string = Art.box(hall,Vector3.ZERO,Vector3.ONE,mat(BLUE,true))
	spark = mote(NEST,GOLD)
	spark.scale = Vector3.ONE*0.45
	spark.hide()
	beam = Art.box(hall,Vector3.ZERO,Vector3.ONE,mat(GOLD,true))
	beam.hide()
	light_path = strip(LAMPS[0],LAMPS[1],0.055,BLUE)
	light_path.hide()
	moon = sign_at("",NEST,1.92,BLUE)
	for i in 24:
		var a := NEST+Vector2.RIGHT.rotated(i*TAU/24)*2.4
		var b := NEST+Vector2.RIGHT.rotated((i+0.94)*TAU/24)*2.4
		quiet.append(strip(a,b,0.084,BLUE,0.091))
		quiet.back().hide()
	for i in 13:
		var v := Art.box(hall,Vector3.ZERO,Vector3(0.62,0.09,0.1),mat(WOUND,true))
		surge.append(v)
	shadow = group_at(LAMPS[2])
	Art.ellipsoid(shadow,Vector3.UP*0.93,Vector3(2.0,2.6,2.0),mat(Color("#25172f")))
	for i in 4:
		Art.ring(shadow,Vector3.UP*1.05,1.14,0.048,mat(WOUND,true)).rotation = Vector3(0.72,i*0.9,0)
	shadow.hide()
	ward = Art.ring(hall,Vector3.UP,1.05,0.063,mat(GOLD,true))
	ward.hide()
	ember = mote(Vector2.ZERO)
	ember.hide()
	station("first",LAMPS[0],"查看聚光环上的铭文")
	station("second",LAMPS[1],"装入散光环")
	station("third",LAMPS[2],"与小满会合")
	station("curtain",PANEL,"移动月帘",1.55)
	station("fire",NEST,"取回碎火，传信山顶",1.55)
	station("heart",Vector2.ZERO,"向晦出示断管和守名册",2.25)
	rings.setup(self)
	escort.setup(self)
	refuge.setup(self)
	conflict.setup(self)
	eater = enemy("eater","噬光者",Vector2(6,-9),Enemy.Motion.level_hp(5,7))
	enemy("hollow","晦 · 吞光外壳",Vector2.ZERO,30,true)
	gale.stream=preload("res://assets/audio/sfx/mixkit-magic-sparkle-whoosh-2350.wav")
	gale.volume_db=-13.
	add_child(gale)
	for lamp: Vector2 in LAMPS:
		var outline:=Art.ring(hall,pos(lamp,.14),2.25,.067,route.amber)
		outline.hide()
		refuge_rings.append(outline)
	boss.state_changed.connect(_warn_quake)
	$Camera3D.reset_follow()

func _process(_delta:float) -> void:
	conflict.prepare()
	if conflict.queue.is_empty(): set_process(false)

func zone_at(p: Vector2) -> String:
	return route.zone(p)

func in_combat() -> bool:
	return super() or not conflict.rivals.is_empty() or (step==Step.THIN and is_instance_valid(conflict.shell) and not conflict.shell.is_dead())

var _resume_step: int = -1

func retry_checkpoint(point: Vector3) -> Vector3:
	if step==Step.ECHO:
		conflict.suspend_echo()
		route.toggle("AF",true)
		step=Step.SHADOW
	elif step==Step.INTERCEPT:
		eater.rest()
		conflict.suspend_echo()
		route.toggle("FB",true)
		step=Step.NORTH
	elif step in [Step.FIGHT,Step.LAST,Step.RESCUE]:
		_resume_step=step
		boss.rest()
		conflict.cancel()
		step=Step.SIGNAL
	elif step==Step.THIN and is_instance_valid(conflict.shell):
		conflict.shell.queue_free()
		conflict.shell.label.hide()
		conflict.armed=false
		step=Step.PIPE
	match zone_at(Vector2(point.x,point.z)):
		"G": return pos(route.point("G",21.,0.),.06)
		"F":
			if step>=Step.NORTH: return pos(route.point("F",21.,5.6),.06)
		"C": return pos(Vector2(8.,5.3),.06)
	return pos(ORIGIN,.06)

func is_camera_target_relevant(actor: Node3D,target: Node3D) -> bool:
	return super(actor,target) or actor in conflict.rivals

func field(id: String,title: String,body: String) -> void:
	if story==null or not story.has_method("note"):
		hint(body)
		return
	story.note(id,title,body)
	story.inspect(id)

func hint(text: String) -> void:
	progression_feedback.emit(text)

func _input(event: InputEvent) -> void:
	if not active or get_tree().paused or _victory_playing() or player.is_dead(): return
	if event.is_action("attack") and intercept_attack(event.is_action_pressed("attack") and not event.is_echo()):
		get_viewport().set_input_as_handled()

func intercept_attack(pressed: bool) -> bool:
	return _victory_playing() or conflict.intercept_attack(pressed)

func protected_at(p: Vector2) -> bool:
	if shield_time > 0: return true
	for i in 3:
		if lamps[i].visible and p.distance_to(LAMPS[i]) < 2.25: return true
	return false

func blocks_attack(p: Vector2,surge: bool) -> bool:
	# 灯下庇护仅能抵抗环震，红印和弦月仍需侧移。
	return surge and protected_at(p)

func shock_radius() -> float:
	return 10.5

func _warn_quake(message: String) -> void:
	if not message.begins_with("环震"): return
	gale.pitch_scale=gale.stream.get_length()/boss.duration
	gale.play()
	hint("风声在脚底聚拢。进亮着的金圈避震，红印和弦月要另外躲。")

func _show_refuges() -> void:
	var charging: bool=boss.wind>0. and boss.cycle%3==0 and boss.is_encounter_active()
	for i in 3:
		refuge_rings[i].visible=charging and lamps[i].visible
		if charging: refuge_rings[i].position.y=.14+.06*sin(elapsed*10.)
	if not charging and gale.playing: gale.stop()

func advance(delta: float) -> void:
	var p := here()
	_show_refuges()
	if _victory_playing():
		if escort.returning: escort.advance(p,delta)
		return
	# 阅读期间由战役暂停，合上手记才推进下一段。
	if next_page != "":
		var id := next_page
		next_page = ""
		read(id)
		return
	_update_rift(p)
	rings.advance(delta)
	conflict.advance(p,delta)
	if step>=Step.BRIDGE: escort.advance(p,delta)
	if step in [Step.REFUGE,Step.TUNE,Step.SIGNAL]: refuge.advance(p)
	match step:
		Step.GUIDE:
			var at := Vector2(memory.position.x,memory.position.z)
			var gap := at.distance_to(p)
			if gap < 4.5:
				at = at.move_toward(p,delta*5.5)
				memory.position = pos(at,1.16+0.12*sin(elapsed*4))
				trace(string,memory.position,pos(p,0.7))
			else:
				string.hide()
			if at.distance_to(LAMPS[0]) <= 1.6:
				step = Step.FIRST
				memory.hide()
				string.hide()
				lamps[0].show()
				progression_feedback.emit("它认出了自己的灯。拆掉灯顶的聚光环。")
		Step.NORTH:
			if p.distance_to(LAMPS[1]) <= 5:
				step = Step.INTERCEPT
				route.toggle("FB",false)
				lamps[1].show()
				eater.lure = true
				eater.wake()
				conflict.activate("B")
				progression_feedback.emit("噬光者正冲向二灯，拦住它！")
		Step.REST: _rest(p,delta)
		Step.SIGNAL:
			if p.length() < 3.:
				step = _resume_step if _resume_step>=0 else Step.FIGHT
				_resume_step=-1
				route.link_lamps()
				escort.return_to_lamps()
				boss.wake()
				conflict.skip=2.8
				hint("沿三条直道继续重燃古灯。" if step==Step.RESCUE else "三条灯路已接通。躲开弦月与红印，亮灯能避震。")
		Step.FIGHT:
			drain_time += delta
			# 蓄力已经亮出的金圈必须安全到震击结算，避免抵达时脚下忽然熄灯。
			if drain_time > 7.0 and not drained and boss.wind<=0. and boss.cooldown<1.2:
				drained = true
				lamps[2].hide()
				progression_feedback.emit("第三灯被晦压暗。在灯座按 " + Keys.key("interact") + " 恢复庇护。")
		Step.RESCUE:
			shield_time = maxf(0,shield_time-delta)
			ward.visible = shield_time > 0
			ward.position = pos(p,0.94)
			shadow.rotation.y += delta*2.4
			if shield_time <= 0 and shadow.visible and p.distance_to(LAMPS[2]) < 2.85: burn()
		Step.SHARE,Step.DAWN:
			_move_released(delta)
			if step == Step.DAWN:
				step = Step.END
				read("sunrise")
		Step.END:
			open_exit()
			finish()

func _move_released(delta: float) -> void:
	for i in released.size():
		var n:=released[i]
		n.position=n.position.move_toward(pos(LAMPS[i%3],1.4),delta*2.4)

func _update_rift(p: Vector2) -> void:
	var end := SHIELD if shut else NEST
	for i in surge.size():
		var v := surge[i]
		v.visible = step < Step.TAKE
		if not v.visible: continue
		var t := fmod(i/13.0+elapsed*0.42,1.0)
		var c := RIFT.lerp(end,t)+Vector2(0.22,0.25)*sin(19*t+elapsed*3)
		v.position = pos(c,0.14+sin(t*15)*0.06)
		v.rotation.y = -0.66+0.37*sin(15*t)
	# 会面点和静夜本身不扣血，只有裂口翻涌区域危险。
	if step < Step.TAKE and p.distance_to(RIFT) < 1.36: burn()

func _rest(p: Vector2,delta: float) -> void:
	var dist := p.distance_to(NEST)
	if dist < 1.6:
		if not seen: progression_feedback.emit("碎火正往你怀里钻。小满轻声说：让它自己待一会。")
		seen = true
	away = seen and dist >= 2.4
	if not away and resting > 0.:
		resting = 0.
		spark.scale = Vector3.ONE*.45
		for piece in quiet: piece.hide()
		hint("碎火又惊醒了。退到布条外，连续等满两秒。")
	var pull := seen and not away
	spark.position = spark.position.move_toward(pos(NEST.lerp(p,0.75),1.63) if pull else pos(NEST,1.03),delta*3.7)
	moon.text = "碎火在追你" if pull else ("安 眠" if away else "同源碎火")
	if away:
		resting = minf(2,resting+delta)
		spark.scale = Vector3.ONE*(0.45+resting*0.33)
		for i in quiet.size(): quiet[i].visible = i < floori(resting*12)
		if resting >= 2:
			step = Step.TAKE
			moon.text = "碎火醒了"
			progression_feedback.emit("光环合拢了。回到静夜中心取回碎火。")

func can_use(id: String) -> bool:
	if _victory_playing() or not conflict.rivals.is_empty(): return false
	if in_combat() and id not in ["heart","wick"] and not id.begins_with("relight"): return false
	match id:
		"first": return step == Step.FIRST
		"second": return step == Step.SECOND
		"third": return step == Step.MEET
		"curtain": return step in [Step.SCREEN,Step.REST]
		"fire": return step == Step.TAKE
		"heart":
			if step==Step.SHARE: return true
			if step!=Step.PIPE: return false
			# 演出验收可在无战役宿主的独立场景中直接布置停战状态。
			if story==null or not story.has_method("has_token"): return true
			return refuge.book and story.has_token("broken_pipe")
		"handlamp": return escort.can_use()
	return rings.can_use(id) or refuge.can_use(id)

func use_fixture(id: String) -> void:
	if not can_use(id): return
	match id:
		"first": rings.inspect_ring()
		"second": rings.fit_ring()
		"handlamp": escort.operate()
		"third":
			step = Step.SCREEN
			lamps[2].show()
			next_page = "quiet_fire"
			read("lan_reunion" if player.character_id == "lan" else "unsent_letter")
		"curtain":
			shut = not shut
			var at := SHIELD if shut else PANEL
			fixtures.curtain.position = pos(at)
			var slide := curtain.create_tween().set_parallel()
			slide.tween_property(curtain,"position",pos(at),0.42)
			slide.tween_property(curtain,"rotation:y",0.86 if shut else -0.5,0.42)
			trace(beam,pos(LAMPS[2],1.25),pos(LAMPS[0] if shut else PANEL,1.25),0.078)
			step = Step.REST if shut else Step.SCREEN
			resting = 0
			seen = false
			away = false
			moon.text = ""
			spark.visible = shut
			spark.position = pos(NEST,1.03)
			spark.scale = Vector3.ONE*0.45
			for piece in quiet: piece.hide()
			progression_feedback.emit("伤夜止住了。小满把一缕火放进布条围起的静夜。" if shut else "灯路再次被遮断。")
		"fire":
			moon.hide()
			spark.hide()
			beam.hide()
			step = Step.REFUGE
			route.toggle("CG",true)
			rings.show_table()
			read("sky_signal")
		"heart":
			if step == Step.PIPE:
				step = Step.SHARE
				fixtures.heart.title = "把半颗火种放入夜心"
				for i in 4:
					var n := mote(Vector2.RIGHT.rotated(i*TAU/4)*1.65,BLUE)
					var mark:=Node3D.new()
					n.add_child(mark)
					mark.position.y=.86
					refuge.emblem(mark,true)
					n.scale = Vector3.ONE*0.75
					released.append(n)
				read("broken_pipe")
			else:
				var connection:=get_node_or_null("FireNightConnection")
				if connection!=null: connection.play(_complete_connection)
				else: _complete_connection()
		_:
			if refuge.can_use(id): refuge.use(id)
			else: rings.use(id)

func _complete_connection() -> void:
	if step != Step.SHARE or soothed: return
	step = Step.DAWN
	soothed = true
	ember.hide()
	read("new_pact")


func lamp_drained() -> void:
	lamps[1].hide()
	progression_feedback.emit("二灯熄灭。赶走噬光者后可以接回灯火。")

func half_phase() -> void:
	step = Step.RESCUE
	shield_time = 9.0
	conflict.cancel()
	rings.relit=[false,false,false]
	rings.veil_wick()
	for source in lamps: source.hide()
	boss.shield = true
	shadow.show()
	boss.state_changed.emit("抢光 · 三灯都要重燃")
	hint("沿直道重燃三灯。一灯装散光环，二灯借影，三灯点名。")

func actor_down(actor: CharacterBody3D) -> void:
	if actor != boss and actor != eater: return
	if actor==eater and not conflict.rivals.is_empty(): return
	var reel:=get_node_or_null("VictoryReel")
	if actor==boss and reel!=null:
		if reel.played: return
		conflict.truce()
		route.set_shortcuts_hidden(true)
		if reel.play(_report_battle.bind(actor)): return
	_report_battle(actor)

func _victory_playing() -> bool:
	var reel:=get_node_or_null("VictoryReel")
	var connection:=get_node_or_null("FireNightConnection")
	return (reel!=null and reel.playing) or (connection!=null and connection.playing)

func _report_battle(actor: CharacterBody3D) -> void:
	if story != null:
		story.after_battle("D" if actor == boss else "B", _release_room.bind(actor))
	else:
		_release_room(actor)

func _release_room(actor: CharacterBody3D) -> void:
	if actor == eater:
		step = Step.SECOND
		route.toggle("FB",true)
		fixtures.second.title = "装入散光环，修复二灯" if not lamps[1].visible else "装入散光环"
	elif actor == boss:
		var reel:=get_node_or_null("VictoryReel")
		if reel!=null: reel.restore_lamps()
		step = Step.PIPE
		conflict.armed=false
		ember.show()
		for source in lamps: source.show()

func get_campaign_objectives() -> Dictionary:
	var rest_target := NEST
	var rest_hint := "靠近布条围起的碎火，观察它的反应。"
	if seen:
		rest_target=Vector2(4,7.2)
		rest_hint="保持距离，等满两秒让光环合拢。" if away else "碎火想回到你身上，退到布条外。"
	var first_point: Vector2=LAMPS[0]
	var first_hint:="在一灯按 " + Keys.key("interact") + "，读刻有凹点的字。"
	if step==Step.CATCH:
		first_hint="按铭文拆除五个卡榫。已拆 %d / 5。"%rings.taken
		if not conflict.rivals.is_empty(): first_hint="先清除裂冰中钻出的无面影。"
	var f_point: Vector2=route.link("AF") if step==Step.SHADOW else route.point("F",24,0)
	var b_point: Vector2=route.link("FB") if current=="F" else LAMPS[1]
	var c_point: Vector2=route.link("EC") if current=="E" else LAMPS[2]
	var count: int=rings.relit.count(true)
	var dark: int=rings.relit.find(false)
	var boss_point: Vector2=LAMPS[dark] if dark>=0 and step==Step.RESCUE else Vector2.ZERO
	var boss_hint:="看清红印，侧移躲开弦月，亮灯下可避震。"
	if step==Step.RESCUE: boss_hint=("沿三条直道去灯座按 " + Keys.key("interact") + "。已重燃 %d / 3。")%count
	if step==Step.RESCUE and rings.wick_found:
		boss_point=rings.WICK
		boss_hint="跟着借来的影子找到二灯真芯，在金焰旁按 " + Keys.key("interact") + " 接回灯绳。"
	if step==Step.THIN: boss_hint="只需击破薄壳一次。别再追击了。"
	var tasks: Array[Dictionary] = [
		task("guide","带微光回到第一灯","靠近西南微光，与它一起往北走。",step>Step.GUIDE,Vector2(memory.position.x,memory.position.z),"微光"),
		task("first","拆下聚光环",first_hint,step>Step.CATCH,first_point,"第一灯"),
		task("echo","夺回被偷走的影子","经西北灯路进入回音洞，留意影主借还的攻击。",step>Step.ECHO,f_point,"回音洞"),
		task("north","在第二灯拦截噬光者","离开洞的另一端，拦住奔向灯座的黑影。",step>Step.INTERCEPT,b_point,"第二灯"),
		task("second","拼出「约」，接回第二灯","装上散光环，转动两侧石像，到南侧借影补笔。",step>Step.CAST,rings.CAST if step==Step.CAST else LAMPS[1],"第二灯"),
		task("bridge","和两位守灯者渡过骨川",escort.prompt(),step>Step.BRIDGE,escort.goal(),"骨川断桥"),
		task("meet","去东南第三灯见小满","在灯座按 " + Keys.key("interact") + "。",step>Step.MEET,c_point,"小满"),
		task("screen","让月帘挡住裂口","观察灯线与紫红流向。在帘旁按 " + Keys.key("interact") + " 移帘。",step>Step.SCREEN,PANEL,"月帘"),
		task("rest","让碎火在静夜休息",rest_hint,step>Step.REST,rest_target,"静夜"),
		task("signal","取回碎火，向黎传信","回到光环中心按 " + Keys.key("interact") + "。",step>Step.TAKE,NEST,"碎火"),
		task("refuge","在庇护所安置四团月牙","靠近辨认记号。月牙 %d / 4，圆点可送别。"%refuge.saved.size(),step>Step.REFUGE,refuge.target(),"静夜庇护所"),
		task("tune","回第三灯，配平三灯","在联调台调档，回到金台确认。规则记在守名册中。",step>Step.TUNE,rings.TABLE,"联调台"),
		task("summit","走进夜心","从第三灯走向岛心。",step>Step.SIGNAL,Vector2.ZERO,"夜心"),
		task("hollow","重燃三灯" if step==Step.RESCUE else "破开吞光外壳",boss_hint,step>Step.LAST and step!=Step.THIN,boss_point,"古灯" if step==Step.RESCUE else "夜心"),
		task("proof","向晦出示断管与守名册","停手，到夜心按 " + Keys.key("interact") + "。",step>Step.THIN,Vector2.ZERO,"夜心"),
		task("pact","把半颗火种交给夜心","读完晦的回应，再到夜心按 " + Keys.key("interact") + "。",soothed,Vector2.ZERO,"夜心")]
	return {"tasks":tasks,"chapter":"火也需要睡觉","ending":"第二天清晨"}

func resolved(id: String) -> bool:
	match id:
		"A": return step>Step.CATCH
		"F": return step>Step.ECHO
		"B": return step>Step.CAST
		"E": return step>Step.BRIDGE
		"C": return step>Step.TUNE
		"G": return refuge.book
		_: return soothed

func get_map_snapshot(status: Dictionary) -> Dictionary:
	var map := super(status)
	route.map_layout(map)
	for unit in conflict.rivals:
		map.enemies.append({"point":Vector2(unit.position.x,unit.position.z),"name":"影主" if unit.enemy_id=="shadow_elder" else "无面影"})
	return map

func get_completion_snapshot() -> Dictionary:
	return {"puzzle_name":"三灯配平","puzzle_solved":route.summit,"reward_name":"日夜新约","reward_claimed":soothed}

func get_route_reference() -> Dictionary:
	return {"title":"夜之层 · 三灯","body":"西南引光，照凹点拆环。沿西北灯路穿过回音洞，让两边石像相向。站到对面，用自己的影子补笔。\n\n骨川要横移手提灯，两次对正金圈与蓝环。过桥后移帘，靠近碎火再退开，让它休息。庇护所的月牙归龛，圆点可到告别台送别。\n\n取回守名册，在第三灯联调台调档，另按确认。夜心抢光时循三条直道重燃古灯。破壳后停手，分两次按 " + Keys.key("interact") + " 出示信物、归还火种。"}
