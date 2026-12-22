extends Node3D
## 敲击音、铆钉闪光、手柄脉冲取自同一时钟。暂停读手记时停止推进。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const CODES := ["314","205","412"]
const WHEELS := ["205","412","509","108","314"]
const PIPES := ["↑ 回流管","◇ 检修出口","◆ 夜层主井管"]
const INKS := [Color("61cfde"),Color("f6cb7c"),Color("e64c61")]
const CUTS := [Vector2(39,-6.8),Vector2(39,0),Vector2(39,6.8)]
const KNOCK := Vector2(0,-15.5)
var w:Node3D
var rivets:Array[MeshInstance3D] = []
var wheels := {}
var gauges := {}
var needle_warning := ""
var pressure_time := 0.0
var pipe_marks := []
var alarmed_wheel: Label3D
var core_pin: Node3D
var steam := {}
var speakers := {}
var drops := []
var heart:Node3D
var pulse:MeshInstance3D
var pipe_labels := []
var tubes := []
var knock_sign:Label3D
var pressure:Label3D
var beat := 0.0
var play_segment := -1
var strikes := 0
var digit := 0
var wait := 0.
var response_time := 0.
var next_stream := 0.
var flash := 0.
var souls := []

func build(world:Node) -> void:
	w = world
	for key in ["tap","long","heart","water","rust","backflow"]:
		var voice:Node
		if key in ["backflow","heart"]:
			var local := AudioStreamPlayer3D.new()
			local.position=Vector3(16 if key=="backflow" else 26,2.1,-20)
			local.unit_size=13
			local.max_distance=46
			voice=local
		else: voice=AudioStreamPlayer.new()
		voice.stream = _sample("water" if key=="backflow" else key)
		voice.volume_db = -14 if key in ["water","backflow"] else -8
		if AudioServer.get_bus_index("SFX")>=0: voice.bus = "SFX"
		add_child(voice)
		speakers[key] = voice
	_bunks()
	_rivets()
	_sluices()
	_pipes()
	for pos in [Vector2(15,15),Vector2(27,19)]:
		var base:StaticBody3D = w.slab(pos,Vector2(2,3),.93,w.INK)
		Art.box(base,Vector3.UP*.48,Vector3(1.6,.03,2.6),w.mat(w.FIRE,true))
		for a in [-.86,.86]: Art.box(base,Vector3(a,.61,0),Vector3(.13,.27,3),w.mat(w.BRASS))

func _sample(key:String) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var seconds:float = {"tap":.18,"long":.72,"heart":.62,"water":1.48,"rust":.37}[key]
	var data := PackedByteArray()
	var size := roundi(seconds*sample.mix_rate)
	data.resize(size*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 412
	var low := 0.
	for i in size:
		var t := float(i)/sample.mix_rate
		var v := 0.
		match key:
			"tap": v = (.63*sin(TAU*325*t)+.35*sin(TAU*722*t))*exp(-21*t)
			"long": v = (.45*sin(TAU*198*t)+.23*sin(TAU*396*t))
			"heart":
				var x := t if t<.24 else t-.24
				v = sin(TAU*(89-70*x)*x)*exp(-13*x)*(.9 if t<.24 else .61)
			"water":
				low = .94*low + .06*rng.randf_range(-1.,1.)
				v = low*2.1 + .09*sin(TAU*(175*t+110*t*t)+3*sin(t*24.))
			"rust": v = .24*rng.randf_range(-1.,1.)+.35*sin(TAU*590*t+6*sin(t*90))
		data.encode_s16(i*2,int(clampf(v,-1,1)*30000*minf(1,t*300)*minf(1,(seconds-t)*17)))
	sample.data = data
	return sample

func sound(key:String) -> void:
	speakers[key].play()
	if key not in ["water","backflow"] or (key=="backflow" and w.here().distance_to(Vector2(16,-20))<3.):
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad,.10 if key=="backflow" else .24,.36,.56 if key=="long" else (.32 if key=="backflow" else .095))

func _bunks() -> void:
	for side in [-1,1]:
		var bunk:StaticBody3D = w.slab(Vector2(-17+side*3.45,-13.6),Vector2(1.96,5),.42,w.BRASS)
		for y in [0.25,1.73]:
			Art.box(bunk,Vector3(0,y,0),Vector3(1.94,.24,4.86),w.mat(w.EDGE))
			Art.box(bunk,Vector3(0,y+.19,-1.86),Vector3(1.58,.2,.77),w.mat(w.GOLD))
		for x in [-.9,.9]:
			for z in [-2.38,2.38]:
				Art.rod(bunk,Vector3(x,0,z),Vector3(x,2.28,z),.065,w.mat(w.BRASS))
	var desk:StaticBody3D = w.slab(Vector2(-17,-15.5),Vector2(3,1.2),.83,w.INK)
	for i in 3:
		Art.box(desk,Vector3(-.94+i*.93,.44,0),Vector3(.7,.025,.96),w.mat(w.GOLD)).rotation.y = .15*i
	w.station("roster",Vector2(-17,-14.35),"核对排班表",1.54)
	w.sign_at("排班表",Vector2(-17,-15.5),1.64)
	var letter := Vector3(-15.44,.91,-10.25)
	Art.box(self,letter-Vector3.UP*.46,Vector3(.92,.88,.72),w.mat(w.BRASS))
	Art.box(self,letter,Vector3(.75,.04,.48),w.mat(w.GOLD,true)).rotation.y=.31
	Art.rod(self,letter,letter+Vector3.UP*.065,.099,w.mat(w.WOUND))
	w.station("letter",Vector2(-16.3,-10.25),"读信封上的家书")
	w.sign_at("工人家书",Vector2(-15.44,-10.25),1.66)

func _rivets() -> void:
	for side in [-1,1]:
		var column:StaticBody3D = w.slab(Vector2(side*3.45,-10.25),Vector2(1.45,1.45),2.54,w.INK)
		for y in [-1.,.55,1.19]:
			Art.box(column,Vector3.UP*y,Vector3(1.65,.14,1.65),w.mat(w.BRASS))
	for side in [-1,1]:
		var p := Vector3(2.94*side,0,-17.98)
		Art.rod(w.hall,p,p+Vector3.UP*3.86,.13,w.mat(w.BRASS))
		for k in [0.22,3.48]:
			Art.ring(w.hall,p+Vector3.UP*k,.22,.063,w.mat(w.GOLD))
		for k in [0.36, 1.3, 2.9]:
			var bend := Vector3(side*6.9,k,-17.98)
			Art.rod(w.hall,p+Vector3.UP*k,bend,.19,w.mat(w.BRASS))
			Art.rod(w.hall,bend,bend+Vector3(0,0,7.9),.19,w.mat(w.BRASS))
			for j in 5: Art.ring(w.hall,bend+Vector3(0,0,j*1.97),.22,.044,w.mat(w.EDGE)).rotation.x=PI/2
	var plate:StaticBody3D = w.slab(Vector2(0,-18.34),Vector2(6.1,.54),4.08,w.INK)
	for j in 4:
		for i in 4:
			var at := Vector3(-1.95+i*1.3,1.39-j*.81,.31)
			Art.ring(plate,at,.27,.044,w.mat(w.BRASS)).rotation.x = PI/2
			rivets.append(Art.ellipsoid(plate,at,Vector3(.44,.44,.36),w.mat(w.EDGE)))
	w.station("tap",KNOCK,"听炉壁敲击")
	knock_sign = w.sign_at("炉壁 · 短响计数，长鸣为零",Vector2(0,-18.34),4.64,w.BLUE)

func _sluices() -> void:
	for i in WHEELS.size():
		var id:String = WHEELS[i]
		var p := Vector2(-6+i*3,12)
		w.station(id,p,"转动 "+id+" 号闸",1.48)
		w.sign_at(id+(" ×" if id=="509" else ""),p,2.35,w.FIRE if id=="509" else w.GOLD)
		var base:StaticBody3D = w.slab(p+Vector2(0,1.9),Vector2(2.68,1.15),2.01,w.INK)
		for side in [-1,1]: Art.box(base,Vector3(side*1.23,0,-.57),Vector3(.15,2.24,.14),w.mat(w.BRASS))
		var vent := Art.box(base,Vector3(0,-.82,-.6),Vector3(2.3,.11,.1),w.mat(w.BLUE,true))
		vent.hide()
		steam[id] = vent
		var wheel:Node3D = w.group_at(p,1.1)
		wheels[id]=wheel
		var dial:Node3D=w.group_at(p+Vector2(0,1.26),1.78)
		dial.rotation.x=-.57
		Art.rod(dial,Vector3.ZERO,Vector3.BACK*.08,.42,w.mat(w.INK))
		Art.ring(dial,Vector3.BACK*.09,.42,.043,w.mat(w.BRASS)).rotation.x=PI/2
		for j in 7:
			var v:=Vector3.UP.rotated(Vector3.BACK,(j-3)*.39)
			Art.box(dial,v*.33+Vector3.BACK*.11,Vector3(.036,.07,.03),w.mat(w.BLUE if j>2 else w.FIRE,true)).rotation.z=(j-3)*.39
		var needle:=Node3D.new()
		dial.add_child(needle)
		Art.box(needle,Vector3(0,.14,.13),Vector3(.05,.34,.04),w.mat(w.GOLD,true))
		needle.rotation.z=-1.1
		gauges[id]=needle
		if id=="509":
			core_pin=w.group_at(p+Vector2(0,.78),.87)
			Art.rod(core_pin,Vector3.ZERO,Vector3.BACK*.52,.13,w.mat(w.BRASS))
			Art.ring(core_pin,Vector3.BACK*.53,.17,.035,w.mat(w.GOLD,true)).rotation.x=PI/2
		Art.rod(wheel,Vector3.DOWN*1.1,Vector3.ZERO,.11,w.mat(w.EDGE))
		Art.ring(wheel,Vector3.ZERO,.81,.094,w.mat(w.BRASS if id!="509" else w.INK))
		for k in 3:
			Art.box(wheel,Vector3.ZERO,Vector3(1.65,.075,.09),w.mat(w.BRASS)).rotation.y = k*PI/3

	alarmed_wheel=w.sign_at("",Vector2.ZERO,2.97,w.FIRE)
	alarmed_wheel.hide()

func warn_wheel(id:String) -> void:
	needle_warning=id
	pressure_time=4.0
	alarmed_wheel.position=Vector3(wheels[id].position.x,3.15,12.8)
	alarmed_wheel.text=id+" · 余压"
	alarmed_wheel.show()

func set_wheel(id:String,opened:bool) -> void:
	steam[id].visible = opened
	gauges[id].rotation.z=1.1 if opened else -1.1
	if opened:
		pressure_time=0.
		alarmed_wheel.hide()
	if id=="509" and opened:
		var t:=core_pin.create_tween()
		t.tween_property(core_pin,"position:z",11.92,.34)
		t.tween_property(core_pin,"position:y",.21,.27).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		t.tween_property(core_pin,"scale",Vector3.ONE*.001,.31)
	wheels[id].create_tween().tween_property(wheels[id],"rotation:y",PI*1.5 if opened else 0.,.49)

func _pipes() -> void:
	var dark_water:=Art.material(Color("16729a"))
	var heartbeat:=Art.material(Color("a92333"))
	for accent in [dark_water,heartbeat]: accent.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 3:
		var x := float(16+5*i)
		var pipe:Node3D = w.group_at(Vector2(x,-20))
		Art.rod(pipe,Vector3.ZERO,Vector3.UP*4.12,.58,w.mat(w.INK))
		for h in [.4,1.45,3.68,4.03]:
			Art.ring(pipe,Vector3.UP*h,.59,.095,w.mat(w.BRASS))
		if i==0:
			for j in 5:
				drops.append(Art.ellipsoid(pipe,Vector3(.25*sin(j),j*.6,.56),Vector3(.185,.34,.155),dark_water))
		if i==1:
			var arrow:Label3D=w.sign_at("↑ 检修出口 · 小满",Vector2(x,-18.96),2.95)
			arrow.no_depth_test=true
			arrow.pixel_size=.0105
		if i==2:
			heart=pipe
			pulse=Art.ring(pipe,Vector3.UP*2.1,.63,.095,heartbeat)
		pipe_marks.append(w.sign_at(["甲","乙","丙"][i],Vector2(x,-20.2),4.65))
		w.station("tag"+str(i),Vector2(x,-18.87),"在管壁贴签 · "+["甲","乙","丙"][i],1.48)
		var at:Vector2 = CUTS[i]
		w.station("cut"+str(i),at,PIPES[i],2.04)
		var tube:Node3D = w.group_at(at)
		var dest:Vector3 = w.pos(Vector2(47,0),.6)-tube.position
		Art.rod(tube,Vector3.ZERO,Vector3.UP*1.25,.34,w.mat(w.BRASS))
		Art.ring(tube,Vector3.UP*1.29,.62,.086,w.mat(INKS[i],true))
		Art.rod(tube,Vector3.UP*.17,dest,.15,w.mat(INKS[i],true))
		tubes.append(tube)
		pipe_labels.append(w.sign_at("引管 "+["甲","乙","丙"][i],at,2.08,INKS[i]))
	w.station("plan",Vector2(21,-16.5),"阅读停炉批注",1.65)
	var table:Node3D = w.group_at(Vector2(21,-16.5))
	Art.box(table,Vector3.UP*.55,Vector3(3.2,.15,1.54),w.mat(w.BRASS))
	Art.box(table,Vector3.UP*.65,Vector3(2.96,.028,1.32),w.mat(w.GOLD))
	for j in 3:
		var v := Vector3((j-1)*.86,.69,0)
		Art.box(table,v,Vector3(.065,.03,1.02),w.mat(INKS[j],true))
		Art.ring(table,v+Vector3(0,0,-.39),.145,.027,w.mat(INKS[j],true))
		Art.box(table,v+Vector3(0,0,.38),Vector3(.42,.021,.061),w.mat(INKS[j],true))
		var left := Vector3(16+j*5,.063,-19.6)
		var right := Vector3(20.15+.85*j,.063,-17.25)
		Art.rod(w.hall,left,right,.043,w.mat(w.BRASS))
	for side in [-1,1]:
		var shelf:StaticBody3D=w.slab(Vector2(21+side*7.45,-16.5),Vector2(1.05,6.2),1.68,w.INK)
		for j in 6:
			var at := Vector3(0,.54,j-2.5)
			Art.rod(shelf,at,at+Vector3.UP*.54,.31,w.mat(w.BRASS))
			Art.ring(shelf,at+Vector3.UP*1.01,.32,.041,w.mat(w.EDGE))
	w.sign_at("设计图  ·  停炉批注",Vector2(18.2,-16.5),1.15)
	w.station("names",Vector2(42,4.5),"检修灯 · 唤名",2.45)
	w.sign_at("检修灯 · 唤名",Vector2(42,4.5),2.74,w.BLUE)
	pressure = w.sign_at("压力 100",Vector2(39,-3.4),2.2)
	for i in 4:
		var mote:Node3D = w.mote(Vector2(41+i,6.65))
		mote.hide()
		souls.append(mote)

func start(segment:int) -> void:
	play_segment = segment
	strikes = 0
	digit = 0
	wait = .55
	reset_lights()
	knock_sign.text="听  ·  %d / 3" % (segment+1)

func reset_lights() -> void:
	for rivet in rivets: rivet.material_override = w.mat(w.EDGE)

func return_note(group:int, offset:int, long_note:bool) -> void:
	reset_lights()
	sound("long" if long_note else "tap")
	response_time=.58 if long_note else .16
	for j in (4 if long_note else 1):
		rivets[group*4+offset+j].material_override=w.mat(w.BLUE,true)

func advance(delta:float) -> void:
	if pressure_time>0:
		pressure_time-=delta
		gauges[needle_warning].rotation.z=-1.1+sin(pressure_time*18)*.16
		if pressure_time<=0: alarmed_wheel.hide()
	if w.current=="I":
		next_stream -= delta
		beat -= delta
		if next_stream<=0:
			next_stream = 1.48
			sound("backflow")
		if beat<=0:
			beat = 12.
			sound("heart")
		var throb := maxf(0,beat-11.3)/.7
		heart.position.x = 26+sin(beat*59)*.105*throb
		pulse.scale = Vector3.ONE*(1+throb*.45)
		pulse.visible = throb>0
	else:
		beat = 0.
	if response_time>0:
		response_time-=delta
		if response_time<=0: reset_lights()
	if play_segment < 0: return
	if w.current != "G":
		play_segment = -1
		return
	wait -= delta
	flash -= delta
	if flash<=0:
		for rivet in rivets: rivet.material_override = w.mat(w.EDGE)
	if wait>0: return
	if digit==3:
		play_segment = -1
		knock_sign.text = "轮到你了"
		return
	var n := int(CODES[play_segment][digit])
	var index := digit*4+strikes
	if n==0:
		sound("long")
		for j in 4: rivets[index+j].material_override=w.mat(w.BLUE,true)
		flash=.65
		wait=.78
	else:
		sound("tap")
		rivets[index].material_override=w.mat(w.GOLD,true)
		flash=.145
		wait=.285
	strikes += 1
	if strikes>=n:
		digit+=1
		strikes=0
		wait+=.57


func _process(delta:float) -> void:
	if w.current!="I": return
	for drop in drops:
		drop.position.y = .41+fposmod(drop.position.y-.41+delta*1.14,3.48)
