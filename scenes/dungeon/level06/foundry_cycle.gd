extends Node
## 状态只属于本次下井。手记可回看，重开关卡不会跳过交接。
const Signals = preload("res://scenes/dungeon/level06/foundry_signals.gd")
const Encounter = preload("res://addons/ziyuan_level06/encounter.gd")
const ORDER := ["314","205","108","412"]
const CREW := ["108  ·  阿灯","205  ·  石青","314  ·  周伯","412  ·  许岚","509  ·  林砚  ×"]
const NOTE := "班长总是最先报号，也最先下井。\n108 怕黑，紧跟着 205，绝不走最后。412 殿后收缆，在没下井的 509 前面。\n\n509 是我。我不干了。名字已划掉，我那道闸也锈死了，别碰。"
const PLAN := "小满把检修出口画了箭头。回流的水珠逆着往上走，主井每十二秒跳一次。\n\n回流未断，严禁封闭主井。余压会把伤夜逼进检修管。井下还有人，检修出口必须留通。"
const MANUAL := "点炉顺序为清空阀芯、投入星煤、开启夜层。停机时把步骤整个反过来。"
const STOPS := [5.8,-5.7]
const CALLS := [2,1]
var w:Node
var art := Signals.new()
var doors := {}
var encounters := {}
var battle := ""
var cleared := {}
var segment := 0
var heard := false
var input := ""
var roster := false
var opened := 0
var core := false
var feed_step := 0
var annotated := false
var labeled := 0
var cuts := 0
var psi := 100.
var alarm := 0.
var saved := 0
var window := 0.
var calls := 0
var waiting := false
var escort_sign:Node3D

func build(world:Node) -> void:
	w=world
	add_child(art)
	art.build(w)
	for key in ["G","J"]:
		var g:bool = key=="G"
		var p := Vector2(0,-4.8) if g else Vector2(21,10.5)
		doors[key] = w.slab(p,Vector2(4.45,.42),1.71,w.BRASS,-3.)
		var enc := Encounter.new()
		w.get_node("Combat").add_child(enc)
		encounters[key] = enc
		var def := {"id":"slag_beast","position":Vector3(0,.04,-12.45),"hp":9,"damage":1} if g else {"id":"charred_knight","position":Vector3(21,.04,18),"hp":29,"damage":3}
		enc.spawn_roster(w.player,[def],"forge_"+key)
		var unit:Node3D = enc.actors[0]
		unit.hide()
		if g:
			unit.armored_roll = true
			unit.armor_cracked.connect(_cracked)
		enc.encounter_cleared.connect(_finish.bind(key))
		enc.reward_requested.connect(func(id:String,gold:int): w.player.get_node("ItemInventory").add_gold(gold,id))
	doors["I"] = w.slab(Vector2(21,-10.5),Vector2(4.48,.46),1.7,w.BRASS)
	escort_sign = w.station("recall",Vector2(0,0),"隔栅呼唤",2.65)

func _cracked() -> void:
	art.sound("rust")
	w.progression_feedback.emit("硬壳撞裂了！趁它喘息快出手。")

func _finish(room:String) -> void:
	if w.story: w.story.after_battle(room,_release.bind(room))
	else: _release(room)

func _release(room:String) -> void:
	cleared[room]=true
	battle=""
	doors[room].position.y=-3
	if room=="J":
		w.player.get_node("ItemInventory").grant_reward("forge:knight",{w.Items.ATTACK_RUNE:1,w.Items.HEALTH_POTION:2},25)
		w.progression_feedback.emit("焦铁甲里藏着强化符文与两瓶药。")
	else:
		w.progression_feedback.emit("靠近北墙按 E，听清响声和停顿。")

func advance(delta:float,p:Vector2) -> void:
	if w.current in encounters and not cleared.has(w.current) and battle.is_empty() and w.zones[w.current].grow(-1.65).has_point(p):
		battle=w.current
		doors[battle].position.y=.85
		var enc:Node=encounters[battle]
		enc.actors[0].show()
		enc.set_encounter_active(true)
		if battle=="G": w.progression_feedback.emit("等炉渣兽蓄势再横移。让它撞柱或撞墙，硬壳才会破。")
	var playing := art.play_segment>=0
	art.advance(delta)
	if playing and art.play_segment<0:
		heard = w.current=="G"
		w.fixtures.tap.title = "按节奏敲回或重听" if heard else "听炉壁敲击"
	if not w.boss.is_encounter_active(): return
	alarm=maxf(0.,alarm-delta)
	if cuts==1: psi=move_toward(psi,0.,delta*31.)
	if window>0:
		window=maxf(0.,window-delta)
		if window<=0: w.progression_feedback.emit("炉眼闭合。回检修灯直接复呼 509。")
	if alarm>0: return
	art.pressure.modulate=w.BLUE if psi<=0 else w.GOLD
	art.pressure.text="压力  %d" % ceili(psi)
	if cuts==2:
		art.pressure.text="唤名  %d / 4" % saved if saved<4 else ("炉眼暴露  %.1f" % window if window>0 else "检修灯 · 呼唤 509")

func can_use(id:String) -> bool:
	if id=="tap": return cleared.has("G") and segment<3 and art.play_segment<0
	if id=="roster": return not w.in_combat()
	if id in Signals.WHEELS: return not core
	if id=="plan": return w.vented and labeled<3
	if id.begins_with("cut"): return w.boss.is_encounter_active() and cuts<2 and not (id=="cut0" and cuts>0)
	if id=="names": return w.boss.is_encounter_active() and cuts==2
	if id=="recall": return waiting
	return false

func use(id:String) -> void:
	match id:
		"tap":
			if heard: _echo()
			else: art.start(segment)
		"roster":
			roster=true
			w.story.note("shift","排班表与家书",NOTE)
			w.story.inspect("shift")
		"valve":
			w.story.note("furnace_manual","铸炉师手册",MANUAL)
			_feed()
		"plan":
			if not annotated:
				w.story.note("stop_manual","设计图 · 停炉批注",PLAN)
				annotated=true
				w.story.inspect("stop_manual")
			else: _label()
		"names": _call()
		"recall": w.story.choose("隔栅呼名",fragment()+"  ·  哪一位在发抖？",CREW,_guide)
		_:
			if id in Signals.WHEELS: _wheel(id)
			elif id.begins_with("cut"): _cut(id.right(1).to_int())

func _echo() -> void:
	w.story.choose("炉壁回音  %d / 3" % (segment+1),"短停分位，长鸣为零。照样敲回去。\n%s\n已敲  %s" % [art.writing,input],["敲一下","敲两下","敲三下","敲四下","敲五下","长鸣","从头重听本段"],_answer)

func _answer(i:int) -> void:
	if i<0: return
	if i==6:
		input=""
		heard=false
		art.start(segment)
		return
	var n := (i+1)%6
	input+=str(n)
	art.sound("tap" if n else "long")
	if input.length()<3:
		_echo()
		return
	var ok:bool = input==Signals.CODES[segment]
	input=""
	heard=false
	if ok: segment+=1
	else: w.progression_feedback.emit("炉壁没有回应。留意长鸣和两次停顿。")
	if segment<3:
		art.start(segment)
		return
	art.knock_sign.text="班组名单 · 去西北宿舍核对排班"
	w.story.grant_token("crew_list")
	w.story.note("shift_roll","班组名单","第一声来自 314。随后是 205 和 412。\n"+"\n".join(CREW))
	w.story.inspect("shift_roll")

func _wheel(id:String) -> void:
	if id=="509":
		art.sound("rust")
		w.progression_feedback.emit("509 的闸锈死了，别碰。")
		return
	if segment<3 or not roster:
		w.progression_feedback.emit("名单和排班缺一不可。先听炉壁，再去西北宿舍。")
		return
	if id!=ORDER[opened]:
		var next:String = ORDER[opened]
		for n in opened: art.set_wheel(ORDER[n],false)
		opened=0
		w.progression_feedback.emit("水压回顶。%s 号闸尚未排空，从头再开。" % next)
		return
	art.set_wheel(id,true)
	opened+=1
	art.sound("water")
	if opened<4:
		w.progression_feedback.emit("闸门排空  %d / 4" % opened)
		return
	art.set_wheel("509",true)
	core=true
	w.lock_c.position.y=-3
	w.story.note("valve_core","泄压阀芯","锈闸自行松脱。井下顺序 314 → 205 → 108 → 412。")
	w.progression_feedback.emit("509 号闸松动，拾得泄压阀芯。去东边投料台。")

func _feed() -> void:
	if not core or not w.story.has_token("crown_piece"):
		w.progression_feedback.emit("授权纹需要冠片，检修需要泄压阀芯。")
		return
	w.story.choose("冠片授权  ·  逆转投料台",MANUAL+"\n已完成 %d / 3" % feed_step,["撤出星煤","向槽内投入星煤","关闭夜层","在空引火槽插入阀芯"],_feed_answer)

func _feed_answer(i:int) -> void:
	if i<0: return
	if i != [2,0,3][feed_step]:
		feed_step=0
		w.progression_feedback.emit("白鸦：手册写的是怎么点炉，我们要它停下。料槽已复位。")
		return
	feed_step+=1
	if feed_step<3:
		_feed()
		return
	w.raise_press()
	doors.I.position.y=-3
	w.progression_feedback.emit("沿北门去设计图室。先看批注，再对照实管贴签。")

func _label() -> void:
	w.story.choose("引管 "+["甲","乙","丙"][labeled]+" · 贴签","从左至右，甲有上爬的水珠，乙旁画有铅笔箭头，丙间歇震动。\nTab 可重读停炉批注。",["◆ 夜层主井管","↑ 回流管","◇ 检修出口"],_label_answer)

func _label_answer(i:int) -> void:
	if i<0: return
	if i!=[1,2,0][labeled]:
		w.progression_feedback.emit("图纸上的箭头和管迹对不上。检查这一段。")
		return
	art.pipe_labels[labeled].text=Signals.PIPES[labeled]
	labeled+=1
	if labeled<3: _label()
	else:
		w.lock_d.position.y=-3
		w.story.note("pipe_key","管路标签","甲 ↑ 回流管　乙 ◇ 检修出口　丙 ◆ 夜层主井管\n"+PLAN)
		w.progression_feedback.emit("三管已标明，东侧检修通路解锁。")

func _cut(i:int) -> void:
	if i==1 or (i==2 and psi>0):
		alarm=2.
		var msg:String = "◇ 撤离通道 · 严禁切断" if i==1 else ("回流未断！" if cuts==0 else "余压未消！")
		art.pressure.modulate=w.BLUE if i==1 else w.WOUND
		art.pressure.text=msg
		w.progression_feedback.emit(msg)
		return
	cuts+=1
	art.pipe_labels[i].text="已断开"
	art.tubes[i].create_tween().tween_property(art.tubes[i],"position:y",-1.65,.52)
	art.sound("rust")
	alarm=0
	if cuts==1:
		w.progression_feedback.emit("等压力降至零，再断主井。检修出口留通。")
	else:
		w.boss.take_damage(w.boss.max_hp)
		w.progression_feedback.emit("炉壳裂开。到南侧青灯下依次唤名。")

func _call() -> void:
	if saved==4:
		w.story.choose("检修灯 · 划掉的名字","矿工：「还有一个人，一直在井口等我们。」",["念出 509 · 林砚","暂时不念"],_last)
		return
	w.story.choose("检修灯 · 唤回矿工","照开闸顺序喊出名字，已救出 %d / 4。Tab 可查手记。" % saved,CREW,_rescue)

func _rescue(i:int) -> void:
	if i<0: return
	if CREW[i].left(3)!=ORDER[saved]:
		w.progression_feedback.emit("没有回应。已获救的人还在灯下。")
		return
	art.souls[saved].show()
	saved+=1
	w.boss.cooldown+=.48
	_call()

func _last(i:int) -> void:
	if i!=0:
		w.progression_feedback.emit("四人留在检修灯下。随时可以回来念出 509。")
		return
	window=10.
	w.boss.cancel_cast()
	w.progression_feedback.emit("509 回应了！炉眼暴露 10 秒。")

func stop_at(previous:float) -> void:
	if waiting or calls>=STOPS.size(): return
	if previous>=STOPS[calls] and w.rail_x<=STOPS[calls]:
		w.rail_x=STOPS[calls]
		# 呼唤点必须落在检修道一侧，铁栅始终保留实体碰撞。
		escort_sign.position=w.pos(Vector2(w.rail_x,3.05 if calls==0 else -3.05))
		waiting=true

func fragment() -> String:
	return CREW[CALLS[calls]].left(2)+"_"

func _guide(i:int) -> void:
	if i==CALLS[calls]:
		calls+=1
		waiting=false
		w.progression_feedback.emit("它听见了。走在它的西侧。")
	elif i>=0:
		w.progression_feedback.emit("名字不符。看看光点上的两位工号。")
