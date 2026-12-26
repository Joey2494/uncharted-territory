extends Node
## 状态只属于本次下井。手记可回看，重开关卡不会跳过交接。
const Signals = preload("res://scenes/dungeon/level06/foundry_signals.gd")
const Keys = preload("res://scripts/integration/game_controls.gd")
const Encounter = preload("res://addons/ziyuan_level06/encounter.gd")
const ORDER := ["314","205","108","412"]
const CREW := ["108  ·  阿灯","205  ·  石青","314  ·  周伯","412  ·  许岚","509  ·  林砚  ×"]
const NOTE := "下井排班 · 北井夜班\n\n班长总是第一个敲墙报号，也永远第一个下井。\n412 号殿后收缆，排在没下井的 509 号前面。"
const LETTER := "阿姐，108 怕黑，不敢走最后，每次都紧跟着 205 下井。\n\n509 号是我。我不干了。名字划掉了，我那道闸也锈死了，别碰。\n\n灯不灭，我就在井口等他们。\n林砚"
const PLAN := "小满把检修出口画了箭头。回流的水珠逆着往上走，主井每十二秒跳一次。\n\n回流未断，严禁封闭主井。余压会把伤夜逼进检修管。井下还有人，检修出口必须留通。"
const MANUAL := "《点炉篇》\n一、从引火槽抽出阀芯。\n二、推入星煤。\n三、开启夜层。\n\n王族授权纹已亮。北侧为夜层闸和星煤车，南侧为引火槽。"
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
var rhythm := preload("res://scenes/dungeon/level06/forge_rhythm.gd").new()
var has_shift := false
var has_letter := false
var roster := false
var authorized := false
var machine := preload("res://scenes/dungeon/level06/forge_feed.gd").new()
var opened := 0
var core := false
var feed_step := 0
var annotated := false
var labeled := 0
var tagged := {}
var cuts := 0
var psi := 100.
var alarm := 0.
var saved := 0
var recalled := false
var window := 0.
var calls := 0
var waiting := false
var escort_sign:Node3D

func build(world:Node) -> void:
	w=world
	add_child(art)
	art.build(w)
	add_child(rhythm)
	rhythm.build(self)
	add_child(machine)
	machine.build(w)
	for key in ["G","J"]:
		var g:bool = key=="G"
		var p := Vector2(0,-4.8) if g else Vector2(21,10.5)
		doors[key] = w.slab(p,Vector2(4.45,.42),1.71,w.BRASS,-3. if g else 0.)
		var enc := Encounter.new()
		w.get_node("Combat").add_child(enc)
		encounters[key] = enc
		var def := {"id":"slag_beast","position":Vector3(0,.04,-12.45),"hp":9,"damage":1} if g else {"id":"charred_knight","position":Vector3(21,.04,18),"hp":29,"damage":3}
		var roster:=[def]
		var positions:=[Vector2(-5,-15),Vector2(5,-15),Vector2(-5,-8)] if g else [Vector2(16,20),Vector2(26,20),Vector2(26,14)]
		for i in positions.size():
			roster.append({"id":"slag_beast" if not g and i==1 else "night_smith","position":w.pos(positions[i],.04),"hp":3,"damage":1,"support":true})
		enc.prepare(roster,"forge_"+key)
		enc.encounter_cleared.connect(_finish.bind(key))
		enc.reward_requested.connect(func(id:String,gold:int): w.player.get_node("ItemInventory").add_gold(gold,id))
	doors["I"] = w.slab(Vector2(21,-10.5),Vector2(4.48,.46),1.7,w.BRASS)
	escort_sign = w.station("recall",Vector2(0,0),"隔栅呼唤",2.65)

# 第一批已在建场时摆好，后续每帧最多装入三名休眠敌人。
func _process(_delta:float) -> void:
	var budget:=3
	for room in ["G","J"]:
		var enc:Encounter=encounters[room]
		while not enc.reserves.is_empty():
			var unit:=enc.warm(w.player,6)
			if room=="G" and enc.actors.size()==1:
				unit.armored_roll=true
				unit.armor_cracked.connect(_cracked)
			budget-=1
			if budget==0: return
	if budget<2: return
	w.add_feed_support()
	set_process(false)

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
		w.progression_feedback.emit("靠近北墙按 " + Keys.key("interact") + "，听清响声和停顿。")

func advance(delta:float,p:Vector2) -> void:
	var ready_room:bool = w.current=="G" or (w.current=="J" and w.cleared)
	if ready_room and not cleared.has(w.current) and battle.is_empty() and w.zones[w.current].grow(-1.65).has_point(p):
		if not encounters[w.current].reserves.is_empty(): return
		battle=w.current
		doors[battle].position.y=.85
		var enc:Node=encounters[battle]
		enc.activate()
		if battle=="G": w.progression_feedback.emit("等炉渣兽蓄势再横移。让它撞柱或撞墙，硬壳才会破。")
	var playing := art.play_segment>=0
	art.advance(delta)
	if playing and art.play_segment<0:
		heard = w.current=="G"
		w.fixtures.tap.title = "敲回 · Q 重听" if heard else "听炉壁敲击"
	rhythm.advance(delta)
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
	if id in ["roster","letter"]: return not w.in_combat()
	if id in machine.PARTS: return authorized and not w.vented and not w.in_combat()
	if id in Signals.WHEELS: return not core
	if id=="plan": return w.vented
	if id.begins_with("tag"): return annotated and not tagged.has(int(id[-1]))
	if id.begins_with("cut"): return w.boss.is_encounter_active() and cuts<2 and not (id=="cut0" and cuts>0)
	if id=="names": return w.boss.is_encounter_active() and cuts==2
	if id=="recall": return waiting
	return false

func use(id:String) -> void:
	match id:
		"tap":
			if not heard: art.start(segment)
		"roster","letter":
			var shift := id=="roster"
			var page := "shift" if shift else "miner_letter"
			w.story.note(page,"排班表" if shift else "工人家书",NOTE if shift else LETTER)
			w.story.inspect(page)
			if shift: has_shift=true
			else: has_letter=true
			roster=has_shift and has_letter
		"valve":
			if not core or not w.story.has_token("crown_piece"):
				w.progression_feedback.emit("授权纹需要冠片，检修需要泄压阀芯。")
				return
			authorized=true
			machine.unlock()
			w.story.note("furnace_manual","铸炉师手册",MANUAL)
			w.story.inspect("furnace_manual")
		"shutter","carriage","slot": _feed(id)
		"plan":
			w.story.note("stop_manual","设计图 · 停炉批注",PLAN)
			if w.story.inspect("stop_manual"):
				annotated=true
				w.fixtures.plan.title="重读停炉批注"
		"names": _call()
		"recall": w.story.choose("隔栅呼名",fragment()+"  ·  哪一位在发抖？",CREW,_guide)
		_:
			if id in Signals.WHEELS: _wheel(id)
			elif id.begins_with("tag"): _label(int(id[-1]))
			elif id.begins_with("cut"): _cut(id.right(1).to_int())

func cancel_echo() -> void:
	heard=false
	art.play_segment=-1
	w.fixtures.tap.title="听炉壁敲击"
	art.knock_sign.text="炉壁 · 短响计数，长鸣为零"
	art.reset_lights()

func replay(msg: String="") -> void:
	rhythm.clear()
	heard=false
	if not msg.is_empty(): w.progression_feedback.emit(msg)
	art.start(segment)

func submit_echo(reply:String) -> void:
	if not heard or segment>=3: return
	if reply!=Signals.CODES[segment]:
		replay("铁壁没有回应。听清每一组，遇到长鸣就按住 " + Keys.key("interact") + "。")
		return
	heard=false
	segment+=1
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
		art.warn_wheel(next)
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

func _feed(id:String) -> void:
	if feed_step>=3: return
	if id!=machine.PARTS[feed_step]:
		feed_step=0
		machine.reset()
		art.sound("rust")
		w.progression_feedback.emit("白鸦：手册写的是怎么点炉，我们要它停下。料槽已复位。")
		return
	feed_step+=1
	machine.operate(id)
	art.sound("tap")
	if feed_step<3:
		w.progression_feedback.emit("夜层已隔断。" if feed_step==1 else "星煤已撤出，引火槽空了。")
		return
	w.raise_press()
	doors.I.position.y=-3
	w.progression_feedback.emit("压模升起。沿北门去设计图室，先看批注，再对照实管贴签。")

func _label(slot:int) -> void:
	w.story.choose("引管 "+["甲","乙","丙"][slot]+" · 贴签","给眼前的管子挂上铭牌。依据管壁、水声和脉动辨认，按 %s 可查停炉批注。"%Keys.key("open_journal"),["◆ 夜层主井管","↑ 回流管","◇ 检修出口"],_label_answer.bind(slot))

func _label_answer(i:int,slot:int) -> void:
	if i<0 or tagged.has(slot): return
	if i!=[1,2,0][slot]:
		w.progression_feedback.emit("铭牌与管迹不符。再等一轮，看看管壁有什么变化。")
		return
	tagged[slot]=true
	art.pipe_labels[slot].text=Signals.PIPES[slot]
	art.pipe_marks[slot].text=Signals.PIPES[slot]
	art.pipe_marks[slot].modulate=Signals.INKS[slot]
	labeled+=1
	if labeled<3:
		w.progression_feedback.emit("铭牌已挂好 · %d / 3" % labeled)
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
		var roll:="314  周伯    ✓      205  石青    ✓\n108  阿灯    ✓      412  许岚    ✓\n\n纸背还透着一行被划掉的字。"
		if w.story.choose("班组名单 · 检修灯",roll,["×  509  ·  林砚     念出他的名字","暂时不念"],_last):
			var menu:Node=w.story.panel
			menu.buttons[0].add_theme_color_override("font_color",w.GOLD)
			if not recalled:
				recalled=true
				menu.introduce("矿工　「还有一个人，一直在井口等我们。」",preload("res://assets/audio/voice/forge_waiting.wav"))
		return
	w.story.choose("检修灯 · 唤回矿工","照开闸顺序喊出名字，已救出 %d / 4。按 %s 可查手记。" % [saved,Keys.key("open_journal")],CREW,_rescue)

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
