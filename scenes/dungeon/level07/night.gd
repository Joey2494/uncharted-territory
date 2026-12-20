extends "res://scenes/dungeon/depths/depths.gd"
const Ice = preload("res://scenes/dungeon/level07/ice_ring.gd")
const LAMPS := [Vector2(-8,4),Vector2(0,-8),Vector2(8,4)]
const XIAOMAN_START := Vector2(10.,6.45)
const NEST := Vector2(4,4)
const PANEL := Vector2(6,4)
const SHIELD := Vector2(9,0)
const RIFT := Vector2(11,-2)
const ORIGIN := Vector2(-8,8.6)
enum Step { GUIDE, FIRST, NORTH, INTERCEPT, SECOND, MEET, SCREEN, REST, TAKE, SIGNAL, FIGHT, RESCUE, LAST, PIPE, SHARE, DAWN, END }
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

func _ready() -> void:
	names = {"A":"第一古灯","B":"第二古灯","C":"第三古灯","D":"夜心"}
	zones = {"A":Rect2(-16,-4,12.5,20),"B":Rect2(-16,-16,32,12),"C":Rect2(3.5,-4,12.5,20),"D":Rect2(-3.5,-4,7,20)}
	Ice.new().build(self)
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
	station("first",LAMPS[0],"卸下聚光环")
	station("second",LAMPS[1],"接通第二灯")
	station("third",LAMPS[2],"与小满会合")
	station("curtain",PANEL,"移动月帘",1.55)
	station("fire",NEST,"取回碎火，传信山顶",1.55)
	station("heart",Vector2.ZERO,"向晦出示断管",2.25)
	station("relight",LAMPS[2],"驱散伤夜，重燃第三灯",2.45)
	eater = enemy("eater","噬光者",Vector2(6,-9),5)
	enemy("hollow","晦 · 吞光外壳",Vector2.ZERO,30,true)
	$Camera3D.reset_follow()

func zone_at(p: Vector2) -> String:
	if p.length() <= 5.0: return "D"
	if p.y < -absf(p.x)*tan(PI/6): return "B"
	return "A" if p.x < 0 else "C"

func protected_at(p: Vector2) -> bool:
	if shield_time > 0: return true
	for i in 3:
		if lamps[i].visible and p.distance_to(LAMPS[i]) < 2.25: return true
	return false

func advance(delta: float) -> void:
	if _victory_playing(): return
	var p := here()
	# 阅读期间由战役暂停，合上手记才推进下一段。
	if next_page != "":
		var id := next_page
		next_page = ""
		read(id)
		return
	_update_rift(p)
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
				lamps[1].show()
				eater.lure = true
				eater.wake()
				progression_feedback.emit("噬光者正冲向二灯，拦住它！")
		Step.REST: _rest(p,delta)
		Step.SIGNAL:
			# 玩家可能从夜心一侧接火，留出首领入场空间。
			if p.length() > 2.1:
				step = Step.FIGHT
				boss.wake()
		Step.FIGHT:
			drain_time += delta
			if drain_time > 7.0 and not drained:
				drained = true
				lamps[2].hide()
				progression_feedback.emit("三灯被晦压暗。在灯座按 E 恢复庇护。")
		Step.RESCUE:
			shield_time = maxf(0,shield_time-delta)
			ward.visible = shield_time > 0
			ward.position = pos(p,0.94)
			shadow.rotation.y += delta*2.4
			if shield_time <= 0 and p.distance_to(LAMPS[2]) < 2.85: burn()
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
		away = false
	elif dist >= 2.4 and seen:
		away = true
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
	if _victory_playing(): return false
	match id:
		"first": return step == Step.FIRST
		"second": return step == Step.SECOND
		"third": return step == Step.MEET
		"curtain": return step in [Step.SCREEN,Step.REST]
		"fire": return step == Step.TAKE
		"heart": return step in [Step.PIPE,Step.SHARE]
		"relight": return step == Step.RESCUE or (step == Step.FIGHT and drained)
	return false

func use_fixture(id: String) -> void:
	if not can_use(id): return
	match id:
		"first":
			step = Step.NORTH
			collector.hide()
			light_path.show()
			read("first_keeper")
		"second":
			step = Step.MEET
			lamps[1].show()
			strip(LAMPS[1],LAMPS[2],0.06,BLUE)
			trace(beam,pos(LAMPS[2],1.25),pos(PANEL,1.25),0.095)
			read("second_keeper")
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
			step = Step.SIGNAL
			read("sky_signal")
		"relight":
			drained = false
			drain_time = 0
			lamps[2].show()
			if step == Step.RESCUE:
				step = Step.LAST
				shield_time = 0
				ward.hide()
				shadow.hide()
				boss.shield = false
				boss.state_changed.emit("外壳显露")
				progression_feedback.emit("三灯重燃，外壳露出裂痕。")
		"heart":
			if step == Step.PIPE:
				step = Step.SHARE
				fixtures.heart.title = "把半颗火种放入夜心"
				for i in 9:
					var n := mote(Vector2.RIGHT.rotated(i*TAU/9)*1.65,BLUE)
					n.scale = Vector3.ONE*0.42
					released.append(n)
				read("broken_pipe")
			else:
				var connection:=get_node_or_null("FireNightConnection")
				if connection!=null: connection.play(_complete_connection)
				else: _complete_connection()

func _complete_connection() -> void:
	if step!=Step.SHARE or soothed: return
	step=Step.DAWN
	soothed=true
	ember.hide()
	# The third act already shows the connection. Keep the blue night and Hui;
	# do not spawn a second sun or replace the sanctuary with a yellow sky.
	if story!=null and story.has_method("archive_ending") and get_node_or_null("FireNightConnection")!=null:
		story.archive_ending()
		step=Step.END
		open_exit()
		finish()
	else:
		read("new_pact")

func lamp_drained() -> void:
	lamps[1].hide()
	progression_feedback.emit("二灯熄灭。赶走噬光者后可以接回灯火。")

func half_phase() -> void:
	step = Step.RESCUE
	shield_time = 7.0
	for source in lamps: source.hide()
	boss.shield = true
	shadow.show()
	boss.state_changed.emit("抢光 · 去东南第三灯按 E")
	progression_feedback.emit("晦：我不想再疼了！趁碎火还护着你，去小满身边驱散伤夜。")

func actor_down(actor: CharacterBody3D) -> void:
	if actor != boss and actor != eater: return
	var reel:=get_node_or_null("VictoryReel")
	if actor==boss and reel!=null:
		if reel.played: return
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
		fixtures.second.title = "修复熄灭的二灯" if not lamps[1].visible else "拆除聚光件，接通灯路"
	elif actor == boss:
		var reel:=get_node_or_null("VictoryReel")
		if reel!=null: reel.restore_lamps()
		step = Step.PIPE
		ember.show()
		for source in lamps: source.show()

func get_campaign_objectives() -> Dictionary:
	var rescue := step == Step.RESCUE
	var target := NEST
	var hint := "靠近布条围起的碎火，观察它的反应。"
	if seen:
		target = Vector2(4,7.2)
		hint = "保持距离，让光环自己合拢。" if away else "碎火想回到你身上，退到布条外。"
	var tasks: Array[Dictionary] = [
		task("guide","带微光回到第一灯","靠近西南微光，与它一起往北走。",step>Step.GUIDE,Vector2(memory.position.x,memory.position.z),"微光"),
		task("first","在第一灯拆下聚光环","在灯座按 E。",step>Step.FIRST,LAMPS[0],"守名人"),
		task("north","去北边第二灯拦截噬光者","先截住奔向古灯的黑影。",step>Step.INTERCEPT,LAMPS[1],"第二灯"),
		task("second","接回第二灯","回到北灯按 E。",step>Step.SECOND,LAMPS[1],"接线人"),
		task("meet","去东南第三灯见小满","在灯座按 E。",step>Step.MEET,LAMPS[2],"小满"),
		task("screen","让月帘挡住裂口","观察灯线与紫红流向。在帘旁按 E 移帘。",step>Step.SCREEN,PANEL,"月帘"),
		task("rest","让碎火在静夜休息",hint,step>Step.REST,target,"静夜"),
		task("signal","取回碎火，向黎传信","回到光环中心按 E。",step>Step.TAKE,NEST,"碎火"),
		task("hollow","冲向第三灯，按 E 驱散" if rescue else "保护古灯，破开吞光外壳","碎火暂时护住你。东南灯座可驱散伤夜。" if rescue else "看清红印再靠近，灯下可避震。",step>Step.LAST,LAMPS[2] if rescue else Vector2.ZERO,"第三灯" if rescue else "夜心"),
		task("proof","向晦出示夜炉断管","到夜心按 E。",step>Step.PIPE,Vector2.ZERO,"夜心"),
		task("pact","把半颗火种交给夜心","等晦让开，在夜心按 E。",soothed,Vector2.ZERO,"夜心")]
	return {"tasks":tasks,"chapter":"火也需要睡觉","ending":"第二天清晨"}

func get_map_snapshot(status: Dictionary) -> Dictionary:
	var map := super(status)
	# 外圈三段扇形和夜心圆场与区域触发使用同一方位。
	for i in map.rooms.size():
		var room: Dictionary = map.rooms[i]
		var points := PackedVector2Array()
		var start := [PI/2,-5*PI/6,-PI/6,0.0]
		var count := 35 if i==3 else 12
		for j in count+1:
			points.append(Vector2.RIGHT.rotated(start[i]+j*TAU/36)*(5.0 if i==3 else 16.0))
		if i!=3:
			for j in range(count,-1,-1):
				points.append(Vector2.RIGHT.rotated(start[i]+j*TAU/36)*5.0)
		room.polygon = points
		room.bounds = Rect2((Vector2.ZERO if i==3 else LAMPS[i])-Vector2.ONE*3,Vector2(6,6))
		room.done = [step>Step.FIRST,step>Step.SECOND,step>Step.TAKE,soothed][i]
	return map

func get_completion_snapshot() -> Dictionary:
	return {"puzzle_name":"静夜休火","puzzle_solved":resting>=2,"reward_name":"日夜新约","reward_claimed":soothed}

func get_route_reference() -> Dictionary:
	return {"title":"夜之层 · 三灯","body":"从西南引光到一灯，沿亮起的灯路向北，护住第二灯。东南的第三灯旁有人等你。\n\n移动月帘，观察碎火在你靠近和退开时的变化。等光环完整，再取回碎火。\n\n晦夺走灯光时，尽快到东南灯座按 E。外壳破开后回到夜心，先出示断管，再交出半颗火种。"}
