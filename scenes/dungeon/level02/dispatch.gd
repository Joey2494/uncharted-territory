extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## 母蛛残片、末班调度柜、道岔和实际行驶的 103 号车。各机关的授权只在本局生效。
const Fit = preload("res://scenes/dungeon/early/fittings.gd")
const NEST := Vector3(24,0,-22)
const VAULT := Vector3(-34,0,-55)
const TICKET := Vector3(14,0,-51.5)
const BRAKE := Vector3(16.65,0,-65)
const RAIL_X := [9.8,14.0,18.2]
const SWITCH_Z := -42.4
const SWITCH_VIEW_ENTER := 3.0
const SWITCH_VIEW_EXIT := 3.6
const SWITCH_PRIORITY_RADIUS := 1.5
const GUIDE := "← 西侧回环返回 B 中庭，前往 G 岩芯勘验室，再到 H 档案区取 103 号调度单。"
var world: Node3D
var story: Node
var desk := preload("res://scenes/dungeon/early/mechanism.gd").new()
var nest: Node3D
var pieces := 0
var wired := false
var sample := false
var cabinet: Node3D
var cases: Array[Node3D] = []
var slice_view: Node3D
var drawer: Node3D
var empty_track := -1
var ticket := false
var switch_points: Array[Node3D] = []
var rods: Array[Node3D] = []
var signals: Array[Label3D] = []
var outlines: Array[StandardMaterial3D] = []
var switch_bases: Array[MeshInstance3D] = []
var _wall: StaticBody3D
var _foreground_walls: Array[Node3D] = []
var _switch_view_active := false
var switches := [false,false,false]
var checked := false
var terminal: Node3D
var indicator: Label3D
var sign: MeshInstance3D
var pushing := false
var cart: Node3D
var brake: Node3D
var handle: Node3D
var cart_status: Label3D
var rolling := false
var restoring := false
var cooldown := 0.0
var impact := false
var near_gate := false
var sign_read := false

func _ready() -> void:
	world = get_parent()
	add_child(desk)
	_setup_relay()
	_setup_vault()
	_setup_switches()
	_setup_slope()
	Fit.way_lamp(self,Vector3(-5.65,0,-5.2),1)
	Fit.way_lamp(self,Vector3(9.85,0,-31.7),2)
	Fit.way_lamp(self,Vector3(27.45,0,-59.4),3)

func _setup_relay() -> void:
	for enemy: Node3D in [world.get_node("Enemies/Relay1"),world.get_node("Enemies/Relay2")]:
		enemy.died.connect(_collect.bind(enemy))
	nest = Fit.post(self,NEST,"搜查幼蛛巢 · 拆下残片",_nest)
	nest.enabled = false
	Fit.tag(nest,Vector3(0,1.45,0),"幼蛛巢")
	for i in 8:
		var pos := Vector3(cos(i*2.25),0.32,sin(i*2.25)) * 0.61
		Fit.disc(nest,pos,0.29,0.51,Color("cabca1")).rotation.z = (i-4)*0.12
		Fit.bar(nest,Vector3(0,0.27,0),Vector3(0.032,0.032,2.05),Color("d1dbca")).rotation.y = i*PI/8
	Fit.bar(nest, Vector3(0,0.58,0),Vector3(0.84,0.09,0.45),Fit.BRASS,0.55).rotation.z = 0.36
	world.progress.room_completed.connect(_completed)

func _completed(id: StringName) -> void:
	if id == world.RELAY: nest.enabled = true
	elif id == world.ANTECHAMBER:
		terminal.enabled = true
		for post in switch_points: post.enabled = true
		if not ticket: _missing()
	elif id == world.BOSS:
		brake.enabled = false
		cart_status.text = "103  ·  七日用量"
		rolling = false
		restoring = false
		cart.position = Vector3(14,1.04,-79.4)

func _collect(source: Node3D) -> void:
	pieces += 1
	var shard := Fit.bar(self,source.global_position+Vector3.UP*0.65,Vector3(0.46,0.13,0.46),Fit.GOLD,1.25)
	var slide := shard.create_tween()
	slide.tween_property(shard,"position:y",1.7,0.3)
	slide.tween_property(shard,"position",world.get_node("Devices/Relay").global_position+Vector3.UP,0.6)
	slide.tween_callback(shard.queue_free)
	world.feedback.emit("线路残片  %d / 3"%pieces)

func _nest() -> void:
	if not nest.enabled: return
	nest.enabled = false
	_collect(nest)
	nest.hide()
	world.feedback.emit("三块导线已找齐。回到导能核心，按 %s 拼接断路。" % Keys.key("interact"))

func start_board() -> void:
	if pieces < 3:
		world.feedback.emit("还缺一块导线。看看回廊西南角的幼蛛巢。")
		return
	desk.open("circuit",_energize,story)

func _energize() -> void:
	wired = true
	world.perform_control(&"relay",world.player)

func turn_sign() -> void:
	var state := "取样灯已亮，沿青线向西可到岩芯勘验室。" if world.relay_activated else "取样灯与前厅共用东线。沿铜线向东，找到导能核心。"
	var line := "我把三片铜线都拔了。那东西还亮着，蛛群就还会来。有人捡到，记得先清巢再送电。"
	sign_read = true
	var plate: Node3D = world.get_node("Devices/WestPanel")
	plate.create_tween().tween_property(plate,"rotation:y",plate.rotation.y+PI,0.48)
	if story: story.note("cave_plate","末班矿工 · 供电牌背面",line)
	world.feedback.emit(state+"\n背面刻着「"+line+"」")

func _setup_vault() -> void:
	# 与三只档案匣一起摆放房名，避免挡住左匣弧纹和破坏洞穴的静态美术缓存。
	var vault_sign: Label3D = world.get_node("Signs/Vault")
	vault_sign.position = Vector3(-34,3.1,-56.6)
	vault_sign.no_depth_test = true
	world.get_node("Gates/Vault").opened.connect(_take_sample)
	# 匣盖留着上半截弧线。靠近时，取回的切片补在下方，只有一匣能严丝合缝。
	for i in 3:
		var day: String = ["第八天","第九天","第十天"][i]
		var item := Fit.post(self,VAULT+Vector3((i-1)*3.1,0,0),"比对骨纹 · "+day,_compare.bind(i),2.35)
		Fit.cabinet(item,false)
		_arc(item,[.78,.55,.28][i],-1.,Fit.GOLD)
		Fit.tag(item,Vector3(0,2.07,-.53),day+" · 档案匣")
		cases.append(item)
	cabinet=cases[1]
	slice_view=Node3D.new()
	add_child(slice_view)
	_arc(slice_view,.55,1.,Fit.GREEN)
	slice_view.hide()
	Fit.tag(self,Vector3(-28.9,2,-51),"调度廊 →")
	Fit.tag(self,Vector3(-22.5,1.4,-46.4),"共鸣前厅 →")
	for x in [-19,-14,-9,-4]:
		Fit.disc(self,Vector3(x,0.23,-45),0.18,0.07,Fit.GREEN,0.95)

func _arc(parent: Node3D,radius: float,side: float,tint: Color) -> void:
	for i in 14:
		var a := (i+.5)*PI/14.
		var p := Vector3(cos(a)*radius,1.40,sin(a)*radius*side*.62)
		var bone := Fit.bar(parent,p,Vector3(.067,.062,PI*radius/14.+.013),tint,.9)
		bone.rotation.y=atan2(-sin(a),cos(a)*side*.62)
		if i in [3,7,10]: Fit.disc(parent,p,.074,.071,tint,.55)

func _place_slice() -> void:
	if not sample or ticket:
		slice_view.hide()
		return
	var nearest:=3.2
	slice_view.hide()
	for item in cases:
		var gap: float=world.player.global_position.distance_to(item.global_position)
		if gap>=nearest: continue
		nearest=gap
		slice_view.position=item.position
		slice_view.show()

func _compare(index: int) -> void:
	if index!=1:
		world.feedback.emit("两端宽度不同。找一只刻痕能和手中骨纹合成整圈的匣子。")
		return
	_ledger()

func _take_sample(_id: StringName) -> void:
	sample = true
	if story:
		story.grant_token("bone_sample")
		story.note("survey_slice","骨纹切片","断面有一道细小的节理，像某种骨头。矿工叫它地底的太阳。柜门上的凹纹与它吻合。")
	world.feedback.emit("取得骨纹切片 · 在北侧 H 样本库比对匣盖，让两道弧纹合成整圈。")

func _ledger() -> void:
	if not sample:
		world.feedback.emit("档案匣上留着一排骨纹。先去 G 勘验岩芯。")
		return
	if ticket:
		if story: story.inspect("cave_dispatch")
		else: world.feedback.emit("103 号车停在坡顶，调度廊向东通往共鸣前厅。")
		return
	if drawer and not drawer.visible:
		drawer.set_available(true)
		drawer.position.z=.29
		drawer.create_tween().tween_property(drawer,"position:z",.64,.43).set_trans(Tween.TRANS_SINE)
	cabinet.label = "第九天 · 核准配重和供燃天数"
	desk.open("weight",_issue,story)

func _issue() -> void:
	if ticket or not sample: return
	ticket = true
	var line := "103 号车 · 14 吨，供燃七天。装满，停坡顶，车闸未松。出库走□号道。油污盖住了道号。"
	if story: story.note("cave_dispatch","103 号调度单",line)
	cabinet.label = "查看调度单"
	var sheet := Fit.bar(cabinet,Vector3(0,1.06,0.45),Vector3(0.69,0.05,0.10),Color("e5d6ab"))
	sheet.create_tween().tween_property(sheet,"position:z",0.82,0.46)
	sheet.create_tween().tween_property(sheet,"scale:z",7.0,0.46)
	world.get_node("Gates/Transfer").open_gate()
	world.open_loop()
	world.feedback.emit(line+"\n沿调度廊向东核对轨道。")
	indicator.text = "核验调度单"

func _rail(cx: float, z: float, length: float, tint: Color) -> void:
	for dx in [-0.59,0.59]:
		Fit.bar(self,Vector3(cx+dx,0.20,z),Vector3(0.112,0.06,length),tint)
	for i in int(length/0.92):
		Fit.bar(self,Vector3(cx,0.157,z+length/2-0.45-i*0.92),Vector3(1.65,0.052,0.19),Color("63462d"))

func _setup_switches() -> void:
	_wall = world.get_node("Regions/Antechamber/Geometry/Walls/SouthWall")
	_wall.set_meta(&"switch_opacity",0.30)
	_foreground_walls.append(_wall)
	# Neighbouring cave roofs extend beyond their collision boxes and cover these switches.
	for region in ["Hub","Relay"]:
		for wall: Node3D in world.get_node("Regions/"+region+"/Geometry/Walls").get_children():
			if String(wall.name).begins_with("North"): _foreground_walls.append(wall)
	for i in 3:
		var cx: float = RAIL_X[i]
		_rail(cx,-45,9.7,Color("a48e71") if i == 0 else Color("859091"))
		for k in 10:
			if i == 0:
				var dust := Fit.disc(self,Vector3(cx+sin(k)*0.21,0.24,-40.8-k*0.90),0.84,0.043,Color("756457"))
				var ash := dust.material_override as StandardMaterial3D
				ash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				ash.albedo_color.a = 0.44 + sin(k)*0.11
				dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				dust.scale.z = 0.77+cos(k)*0.17
				dust.rotation.y = sin(k)*0.21
			else:
				var z := (-41.6-k*0.70) if i == 1 else (-49.0+k*0.69)
				for dx in [-0.57,0.57]:
					Fit.bar(self,Vector3(cx+dx,0.255,z),Vector3(0.098,0.024,0.71),Color("161515") if i==1 else Fit.BRASS)
					if k%3 == 1:
						var arrow := Fit.bar(self,Vector3(cx+dx*0.42,0.28,z),Vector3(0.085,0.045,0.76),Fit.GOLD if i == 1 else Color("ae8468"),0.5)
						arrow.rotation.y = signf(dx)*(0.76 if i==1 else -0.76)
		var post := Fit.post(self,Vector3(cx,0,SWITCH_Z),"扳动 %d 号岔\n当前：关闭 → 接通"%(i+1),_toggle.bind(i),2.15)
		post.set_meta(&"interaction_anchor",Vector3(0,4.5,0))
		# A patrol can drop coins at the player's feet while guarding the lever.
		post.set_meta(&"interaction_priority_radius",SWITCH_PRIORITY_RADIUS)
		post.enabled = false
		switch_points.append(post)
		switch_bases.append(Fit.disc(post,Vector3(0,0.08,0),0.64,0.055,Fit.GOLD,0.35))
		var rod := _lever(post)
		rod.scale = Vector3.ONE*1.25
		rods.append(rod)
		var rim := StandardMaterial3D.new()
		rim.cull_mode = BaseMaterial3D.CULL_FRONT
		rim.grow = true
		rim.grow_amount = 0.05
		rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rim.albedo_color = Fit.GOLD
		outlines.append(rim)
		for part: MeshInstance3D in rod.get_children(): part.material_override.next_pass = rim
		signals.append(Fit.tag(post,Vector3(0,2.9,0),"%d 号岔\n已关闭"%(i+1)))
		signals[i].font_size = 36
		signals[i].no_depth_test = true
		signals[i].modulate = Fit.GOLD
		Fit.tag(self,Vector3(cx,1.53,-48.6),["厚灰未动","深刹痕 ↑","拖痕 ↓"][i])
		Fit.bar(self,Vector3(cx,0.38,-49.86),Vector3(1.85,0.44,0.37),Color("713925"))
	# 核验台旁的短横轨承接全关时的空车，和三条纵向出库轨道区分开。
	for side in [-1,1]:
		Fit.bar(self,Vector3(8.95,.20,-50.76+side*.59),Vector3(5.14,.058,.11),Color("806c56"))
	Fit.bar(self,Vector3(11.56,.39,-50.76),Vector3(.25,.52,1.67),Color("73321e"))
	terminal = Fit.post(self,TICKET,"核验调度单与道岔",_verify,2.5)
	terminal.enabled = false
	sign = Fit.bar(terminal,Vector3(-1.82,1.36,0),Vector3(0.96,0.54,0.16),Fit.BRASS)
	Fit.bar(terminal,Vector3(-1.82,0.58,0),Vector3(0.1,1.12,0.1),Fit.IRON)
	Fit.disc(terminal,Vector3(0,0.18,0),0.9,0.1,Fit.BRASS,0.38)
	indicator = Fit.tag(terminal,Vector3(0,1.82,0),"北门 · 调度单")

func _lever(parent: Node3D) -> Node3D:
	Fit.disc(parent,Vector3(0,0.25,0),0.40,0.36,Fit.IRON)
	var rod := Node3D.new()
	parent.add_child(rod)
	rod.position.y = 0.36
	rod.rotation.z = 0.54
	Fit.disc(rod,Vector3(0,0.46,0),0.065,0.92,Fit.BRASS)
	Fit.disc(rod,Vector3(0,0.95,0),0.155,0.21,Fit.GOLD,0.65)
	return rod

func _missing() -> void:
	var plate := sign.material_override as StandardMaterial3D
	plate.emission_enabled = true
	plate.emission = Fit.GOLD
	indicator.text = "← 西侧回环柄 · 经 B 到 G 勘验室、H 档案区"
	world.feedback.emit(GUIDE)

func _toggle(index: int) -> void:
	if checked or pushing: return
	if not ticket:
		_missing()
		return
	switches[index] = not switches[index]
	var on: bool = switches[index]
	rods[index].create_tween().tween_property(rods[index],"rotation:z",-0.54 if on else 0.54,0.24)
	signals[index].text = "%d 号岔\n%s"%[index+1,"已接通" if on else "已关闭"]
	signals[index].modulate = Fit.GREEN if on else Fit.GOLD
	outlines[index].albedo_color = signals[index].modulate
	switch_points[index].label = "扳动 %d 号岔\n当前：%s → %s"%[index+1,"接通" if on else "关闭","关闭" if on else "接通"]
	var base := switch_bases[index].material_override as StandardMaterial3D
	base.albedo_color = signals[index].modulate
	base.emission = signals[index].modulate
	world.feedback.emit("在北门前按 %s 核验。出库轨道上应该留着向外的深刹痕。" % Keys.key("interact"))

func _verify() -> void:
	if not world.progress.is_complete(world.ANTECHAMBER) or pushing or checked: return
	if not ticket:
		_missing()
		return
	if switches != [false,true,false]:
		# 只让误接通的道岔出错。全关时试车在分流前受阻，不把正确的二轨演成死路。
		_empty_run(0 if switches[0] else (2 if switches[2] else -1))
		return
	checked = true
	terminal.enabled = false
	indicator.text = "二号道 · 放行"
	for post in switch_points: post.enabled = false
	world.get_node("Gates/AntechamberNorth").open_gate()
	world.feedback.emit("北门放行 · 巨蝎甲壳滚烫，把它引到坡轨下方，靠近车闸按 %s。" % Keys.key("interact"))

func _empty_run(index: int) -> void:
	pushing = true
	empty_track=index
	var empty := _cart(false)
	var run := empty.create_tween()
	if index<0:
		empty.position=Vector3(6.95,.19,-50.76)
		empty.rotation.y=PI/2
		run.tween_property(empty,"position:x",10.5,.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		run.tween_property(empty,"rotation:x",.17,.09)
		run.tween_property(empty,"position:x",10.1,.29)
	else:
		empty.position = Vector3(RAIL_X[index],0.19,-41.1)
		run.tween_property(empty,"position:z",-48.62,0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		run.tween_property(empty,"rotation:x",-0.29,0.09)
		run.tween_property(empty,"position:z",-48.04,0.29)
	run.tween_callback(empty.queue_free)
	run.tween_callback(func() -> void: pushing = false)
	if index<0: world.feedback.emit("三道全关。空车没进分岔口就撞上了拦木，先接通一道。")
	else: world.feedback.emit("%d 号道的空车撞上了缓冲墩。只接通有出库刹痕的那条轨道。"%(index+1))

func _cart(loaded: bool) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	for dx in [-0.59,0.59]:
		for dz in [-0.61,0.61]:
			Fit.disc(body,Vector3(dx,0.26,dz),0.27,0.18,Fit.IRON).rotation.z = PI/2
		Fit.bar(body,Vector3(dx,0.87,0),Vector3(0.16,0.85,1.86),Color("785444")).rotation.z = -dx*0.31
	for dz in [-0.87,0.87]:
		Fit.bar(body,Vector3(0,0.87,dz),Vector3(1.38,0.85,0.12),Color("79513b"))
		Fit.bar(body,Vector3(0,1.25,dz),Vector3(1.63,0.10,0.16),Fit.BRASS)
	Fit.bar(body,Vector3(0,0.48,0),Vector3(1.40,0.15,1.78),Fit.IRON)
	if loaded:
		for i in 9:
			Fit.bar(body,Vector3((i%3-1)*0.39,1.26+0.12*sin(i),floori(i/3.0)*0.55-0.56),Vector3(0.39,0.49,0.47),Color("732f20"),0.86).rotation.z = i*1.2
		for i in 7:
			Fit.bar(body,Vector3((i-3)*0.135,0.9,0.943),Vector3(0.044,0.31,0.04),Fit.GOLD,0.76)
	return body

func _setup_slope() -> void:
	world.boss.hot_armor = true
	_rail(14,-69,21,Color("ae8156"))
	for side in [-1,1]:
		var lip := Fit.bar(self,Vector3(14+side*0.60,0.64,-76.5),Vector3(0.12,0.13,6.1),Color("986d45"))
		lip.rotation.x = 0.137
	for n in 7:
		var h := n*0.137
		Fit.bar(self,Vector3(14,0.16+h*0.5,-73.5-n),Vector3(1.72,0.11+h,0.20),Color("63462d"))
	for k in 6:
		for dx in [-1.0,1.0]:
			Fit.bar(self,Vector3(14+dx*0.16,0.245,-77.4+k*3.3),Vector3(0.08,0.04,0.48),Fit.GOLD,0.62).rotation.y = -dx*0.8
	cart = _cart(true)
	cart.position = Vector3(14,1.04,-79.4)
	Fit.tag(cart,Vector3(0,2.05,0),"103")
	brake = Fit.post(self,BRAKE,"松开 103 号车闸",_launch,3.35)
	brake.enabled = false
	brake.add_to_group("combat_story_interaction")
	handle = _lever(brake)
	cart_status = Fit.tag(brake,Vector3(0,1.85,0),"坡轨 · 车闸")
	world._encounters[world.BOSS].battle_started.connect(func(_id: StringName) -> void:
		brake.enabled = true
		cart_status.text = "引蝎到轨上 · %s 松闸" % Keys.key("interact"))

func reset_cart() -> void:
	brake.enabled = false
	impact = false
	rolling = false
	restoring = false
	cooldown = 0
	cart.position = Vector3(14, 1.04, -79.4)
	cart.rotation.x = 0
	handle.rotation.z = 0.54
	cart_status.text = "坡轨 · 车闸"

func _update_switch_view() -> void:
	var near := false
	var selected := -1
	var at: Vector3 = world.player.global_position
	var radius := SWITCH_VIEW_EXIT if _switch_view_active else SWITCH_VIEW_ENTER
	for i in switch_points.size():
		var post := switch_points[i]
		if post.global_position.distance_squared_to(at) > radius*radius: continue
		near = true
		if post.can_interact(world.player): selected = i
	_switch_view_active = near
	for wall in _foreground_walls:
		if not is_instance_valid(wall) or not wall.is_inside_tree(): continue
		if near and not wall.is_in_group("mine_switch_foreground"):
			wall.add_to_group("mine_switch_foreground")
		elif not near and wall.is_in_group("mine_switch_foreground"):
			wall.remove_from_group("mine_switch_foreground")
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var viewport_height := maxf(get_viewport().get_visible_rect().size.y,1.0)
	for i in signals.size():
		var depth: float = -(camera.get_camera_transform().affine_inverse()*signals[i].global_position).z
		var pixels := 20.0 if i==selected else 18.0
		signals[i].pixel_size = pixels*2.0*maxf(depth,camera.near)*tan(deg_to_rad(camera.fov)*0.5)/(viewport_height*signals[i].font_size)

func _launch() -> void:
	if not checked or not brake.enabled or not is_instance_valid(world.boss) or world.boss.is_dead(): return
	brake.enabled = false
	impact = false
	rolling = true
	handle.create_tween().tween_property(handle,"rotation:z",-0.6,0.14)
	cart_status.text = "103 · 下坡"

func _physics_process(delta: float) -> void:
	if not world.is_run_active(): return
	_place_slice()
	_update_switch_view()
	if not checked and terminal.enabled:
		var near: bool = world.player.global_position.distance_to(TICKET) < 3.15
		if near and not near_gate:
			if not ticket:
				_missing()
			elif story and story.has_token("convoy_map"):
				world.feedback.emit("路线图原定三号道，车却被拉回库里。应以向外的刹痕为准。")
		near_gate = near
	if not is_instance_valid(world.boss) or world.boss.is_dead(): return
	if rolling or restoring:
		cart.position.y = 0.215+maxf(-73.5-cart.position.z,0)*0.137
		cart.rotation.x = 0.137 if cart.position.z < -73.5 else 0.0
	if rolling:
		var prev := cart.position.z
		cart.position.z = minf(-58.4,prev + delta*(13.0+(prev+79.4)*1.06))
		var pos: Vector3 = world.boss.global_position
		if not impact and absf(pos.x-14) < 1.92 and pos.z >= prev-1.22 and pos.z <= cart.position.z+1.22:
			impact = true
			world.boss.crack_shell()
			world.feedback.emit("命中！外壳开裂，十秒内伤害翻倍。")
		if cart.position.z >= -58.41:
			rolling = false
			restoring = true
			cart_status.text = "绞车回收"
	elif restoring:
		cart.position.z = maxf(-79.4,cart.position.z-9*delta)
		if cart.position.z <= -79.39:
			restoring = false
			cooldown = 20.0
			handle.create_tween().tween_property(handle,"rotation:z",0.54,0.36)
	elif cooldown > 0:
		cooldown = maxf(0,cooldown-delta)
		cart_status.text = "车闸冷却 %d 秒"%ceili(cooldown)
		if cooldown == 0:
			brake.enabled = true
			cart_status.text = "引蝎到轨上 · %s 松闸" % Keys.key("interact")
