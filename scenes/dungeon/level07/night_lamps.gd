extends RefCounted
## 三盏古灯共用的刻度与投影。只有按下配平台才会对预览计错。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const RUNES := "取夜骨痛停"
const TABLE := Vector2(8,8.85)
const CAST := Vector2(0,-5.2)
const WICK := Vector2(-2.85,-6.1)
const CLUE := "旧铭文　旧制总光十八，夜骨日损。总光若低于九，伤夜便漫过灯路。\n\n守灯者补刻　每灯不越四档，三灯相加至多十档。相邻两座相差过一档，灯路就会断开。\n\n小满的笔记　我这边人最多。第三灯要比第一灯刚好多留一档。\n\n灯座与联调台共用刻度。只在确认配平时检验。"
var w: Node3D
var glyphs: Array[Node3D] = []
var peg_flash: OmniLight3D
var taken := 0
var misses := 0
var wounded := false
var ring := false
var has_shadow := false
var projections: Array[MeshInstance3D] = []
var mirrors: Array[Node3D] = []
var heads: Array[Label3D] = []
var directions := [1,1]
var shadow_word: Label3D
var inscription: Node3D
var thread: Node3D
var hook: Node3D
var cage: Node3D
var missing: Node3D
var altar: Node3D
var preview: Label3D
var scales: Array[Label3D] = []
var pointers: Array[Node3D] = []
var segments: Array[MeshInstance3D] = []
var dials := [6,6,6]
var streak := 0
var relit := [false,false,false]
var spreading:=false
var wick_found:=false
var called: Array[String]=[]
var veil: Node3D
var wick_fire: Node3D
var ring_bands: Array[MeshInstance3D]=[]
var names: Array[Node3D]=[]
var encroaching: Array[Node3D]=[]
var angry := false
var pulse := 0.
var warning := ""
var warning_clock := 0.
var silhouette: Node3D
var tremor := 0.
var old_offset := Vector2.ZERO

func setup(world: Node3D) -> void:
	w=world
	for i in 5:
		# 后排两榫略向两侧错开，避开灯拱和守名人。
		var p: Vector2 = w.LAMPS[0]+[Vector2(0,2.8),Vector2(-2.78,-2.31),Vector2(2.55,.72),Vector2(-2.71,.88),Vector2(2.1,-2.42)][i]
		var id := "peg"+str(i)
		var peg: Node3D=w.station(id,p,"拆「%s」字卡榫"%RUNES[i],1.35)
		var token := Node3D.new()
		peg.add_child(token)
		var slab := Art.box(token,Vector3.UP*.46,Vector3(.68,.92,.26),w.route.obsidian)
		slab.rotation.y=.36
		for y in [.12,.88]:
			Art.ring(token,Vector3.UP*y,.35,.04,w.route.gold)
		Art.ellipsoid(token,Vector3.UP,Vector3(.16,.11,.16),w.route.amber)
		var letter: Label3D=w.sign_at(RUNES[i],p,1.47,w.GOLD)
		letter.no_depth_test=true
		letter.font_size=48
		letter.reparent(token,true)
		glyphs.append(token)
		token.hide()
	peg_flash=w.light(w,Vector3.ZERO,w.GOLD,1.62,.0)
	_build_statues()
	_build_scales()
	_build_wick()
	for i in 3:
		w.station("relight"+str(i),w.LAMPS[i],["将散光环装回一灯","借自己的影子辨认灯芯","打开守名册，念回四个名字"][i],2.45)

func can_use(id: String) -> bool:
	if id.begins_with("peg"): return w.step==w.Step.CATCH and int(id[-1])>=taken
	if id.begins_with("mirror") or id=="cast": return w.step==w.Step.CAST
	if id.begins_with("dial"): return w.step==w.Step.TUNE
	if id=="table": return w.step in [w.Step.REFUGE,w.Step.TUNE]
	if id=="wick": return w.step==w.Step.RESCUE and wick_found
	if id.begins_with("relight"):
		var i:=int(id[-1])
		if (i==0 and spreading) or (i==1 and wick_found): return false
		if w.step==w.Step.RESCUE and not [ring,has_shadow,w.refuge.book][i]: return false
		return (w.step==w.Step.RESCUE and not relit[i]) or (w.step==w.Step.FIGHT and i==2 and w.drained)
	return false

func use(id: String) -> void:
	if id.begins_with("peg"): _pull(int(id[-1]))
	elif id.begins_with("mirror"):
		var i:=int(id[-1])
		directions[i]*=-1
		_cast_rays()
	elif id=="cast": _cast()
	elif id.begins_with("dial"):
		var i:=int(id[-1])
		dials[i]=dials[i]%6+1
		refresh()
	elif id=="table":
		if w.step==w.Step.REFUGE:
			w.hint("先去庇护所，确认要守护的人。")
		else: _balance()
	elif id.begins_with("relight"): _relight(int(id[-1]))
	elif id=="wick":
		wick_found=false
		wick_fire.hide()
		veil.hide()
		silhouette.hide()
		w.hint("灯绳接上了。二灯又亮起来了。")
		_restore(1)

func inspect_ring() -> void:
	for token in glyphs: token.show()
	w.step=w.Step.CATCH
	w.field("runes","聚光环上的凹点","吾等【取】【夜】【骨】为薪……\n知其【痛】，仍不肯【停】。\n\n守名人摸了摸铭文。字里有凹点，榫头上也有。照着这一行往下念，一个个松开，别惊动冰下的影子。")

func _pull(i: int) -> void:
	var token:=glyphs[i]
	if i!=taken:
		misses+=1
		var t:=token.create_tween()
		t.tween_property(token,"position:y",.5,.12)
		t.tween_property(token,"position:y",0.,.24).set_trans(Tween.TRANS_BOUNCE)
		pulse=1.6
		var cam: Camera3D=w.get_node("Camera3D")
		if tremor<=0.: old_offset=Vector2(cam.h_offset,cam.v_offset)
		tremor=.38
		w.hint("晦　又亮了……　凹点在「%s」字上闪了一下。"%RUNES[taken])
		if misses==3:
			wounded=true
			_fracture()
			w.hint("冰裂了！守名人用肩替你挡下碎冰，回音中钻出无面影。")
			w.conflict.shades(w.LAMPS[0])
		return
	taken+=1
	token.hide()
	if taken<5:
		w.hint("冰下的絮语渐轻。卡榫已松开 %d / 5。"%taken)
		return
	ring=true
	w.collector.hide()
	w.step=w.Step.SHADOW
	w.route.toggle("AF",true)
	w.read("first_keeper")

func _fracture() -> void:
	for angle: float in [.55,2.28,3.82,5.5]:
		var dir:=Vector2.RIGHT.rotated(angle)
		var start: Vector2=w.LAMPS[0]+dir*.88
		for j in 5:
			var end:=start+dir*.68+dir.orthogonal()*(.29 if j%2==0 else -.21)
			var seam: Node3D=Art.rod(w,w.pos(start,.065),w.pos(end,.065),.044,w.route.wound,.48)
			seam.scale=Vector3.ONE*.001
			seam.create_tween().tween_property(seam,"scale",Vector3.ONE,.11).set_delay(.047*j)
			start=end

func _build_statues() -> void:
	for i in 3:
		var loc: Vector2=[Vector2(-2.6,-11.3),Vector2(2.6,-11.3),Vector2(0,-12.7)][i]
		var statue := Node3D.new()
		w.add_child(statue)
		statue.position=w.pos(loc)
		Art.rod(statue,Vector3.ZERO,Vector3.UP*1.35,.48,w.route.stone,.52)
		Art.ellipsoid(statue,Vector3.UP*1.45,Vector3(.5,.64,.47),w.route.pale)
		Art.ring(statue,Vector3.UP*1.3,.28,.05,w.route.gold)
		Art.ellipsoid(statue,Vector3(0,1.5,.22),Vector3(.19,.13,.13),w.route.amber)
		mirrors.append(statue)
		var ray:=Art.box(w,Vector3.ZERO,Vector3.ONE,w.route.amber)
		projections.append(ray)
		ray.hide()
		if i==2: break
		var title: Label3D=w.sign_at("",loc,2.18,w.GOLD)
		heads.append(title)
		w.station("mirror"+str(i),loc,"转动散光环这一侧",1.55)
	silhouette=Node3D.new()
	w.add_child(silhouette)
	Art.ellipsoid(silhouette,Vector3(0,0,1.06),Vector3(.53,.04,2.1),w.route.obsidian)
	Art.ellipsoid(silhouette,Vector3(0,0,2.18),Vector3(.38,.04,.52),w.route.obsidian)
	silhouette.hide()
	w.station("cast",CAST,"以身补笔，投出自己的影子",1.45)
	shadow_word=w.sign_at("",w.LAMPS[1],2.29,w.GOLD)
	shadow_word.font_size=68
	shadow_word.no_depth_test=true
	_build_inscription()

func _stroke(parent: Node3D,points: Array,material: Material) -> void:
	for i in range(0,points.size()-2,2):
		var a:=Vector3(points[i],points[i+1],0)
		var b:=Vector3(points[i+2],points[i+3],0)
		Art.rod(parent,a,b,.044,material)

func _build_inscription() -> void:
	# 两侧石像分别投出绞丝旁和勹，北面定住上撇。玩家在反面补最后一笔。
	inscription=w.group_at(w.LAMPS[1],2.24)
	inscription.rotation.x=-.58
	thread=Node3D.new()
	hook=Node3D.new()
	cage=Node3D.new()
	missing=Node3D.new()
	for n in [thread,hook,cage,missing]: inscription.add_child(n)
	_stroke(thread,[-.37,.65,-.68,.15,-.29,.2],w.route.amber)
	_stroke(thread,[-.16,.43,-.65,-.22,-.12,-.1],w.route.amber)
	_stroke(thread,[-.7,-.56,-.12,-.37],w.route.amber)
	_stroke(hook,[.2,.62,-.04,.13],w.route.moon)
	_stroke(hook,[.13,.4,.65,.4,.6,-.51,.48,-.63,.25,-.57],w.route.amber)
	_stroke(missing,[.08,.09,.31,-.16],w.route.moon)
	_stroke(cage,[-.11,.69,0,.54],w.route.wound)
	_stroke(cage,[-.6,.2,-.58,.46,.63,.46,.51,.22],w.route.wound)
	_stroke(cage,[-.29,.26,-.49,-.11],w.route.wound)
	_stroke(cage,[-.39,.08,.46,.08],w.route.wound)
	_stroke(cage,[-.59,-.24,.6,-.24],w.route.wound)
	_stroke(cage,[0,.27,0,-.67],w.route.wound)
	inscription.hide()

func fit_ring() -> void:
	w.step=w.Step.CAST
	w.lamps[1].show()
	ring=false
	w.collector.position=w.pos(w.LAMPS[1])
	w.collector.get_child(3).hide()
	w.collector.show()
	_cast_rays()
	w.field("night_accord","第二古灯 · 借影接线","两边石像都看着同一岸，刻出的便是牢。\n\n转动任一侧的散光环，让两边的眼睛都望向中间。三尊石像只刻了三笔，剩下的一笔，得有人站在它们对面的金圈里，借自己的影子填上。")

func _cast_rays() -> void:
	inscription.show()
	warning_clock=0.
	shadow_word.text=""
	cage.visible=directions[0]==directions[1]
	thread.visible=not cage.visible
	hook.visible=not cage.visible
	thread.position.x=-.72 if directions[0]<0 else 0.
	hook.position.x=.72 if directions[1]>0 else 0.
	missing.hide()
	for i in 3:
		var s:=mirrors[i]
		var dest: Vector2=w.LAMPS[1]
		if i<2:
			heads[i].text="→" if directions[i]>0 else "←"
			if directions[i]!=(1 if i==0 else -1): dest.x+=directions[i]*5.2
		var end: Vector3=w.pos(dest,.24)
		var d:=end-s.position
		s.rotation.y=atan2(d.x,d.z)
		w.trace(projections[i],s.position+Vector3.UP*1.42,end,.055)

func _cast() -> void:
	if directions!=[1,-1]:
		var same: bool=directions[0]==directions[1]
		w.hint("晦　那是你们划的牢。石像又朝向了一侧。" if same else "两道光都离开了灯，转动两边的环，让它们相向。")
		directions=[1,1]
		_cast_rays()
		inscription.hide()
		shadow_word.text="牢" if same else "散"
		warning_clock=2.5
		return
	inscription.hide()
	shadow_word.text="约"
	silhouette.hide()
	warning_clock=2.5
	for ray in projections: ray.hide()
	for head in heads: head.text=""
	w.light_path.show()
	w.strip(w.LAMPS[1],w.LAMPS[2],.06,w.BLUE)
	w.trace(w.beam,w.pos(w.LAMPS[2],1.25),w.pos(w.PANEL,1.25),.095)
	w.collector.hide()
	ring=true
	has_shadow=true
	w.step=w.Step.BRIDGE
	w.route.toggle("BE",true)
	w.read("second_keeper")

func _build_scales() -> void:
	altar=Node3D.new()
	w.add_child(altar)
	w.station("table",TABLE,"确认配平",1.45)
	Art.rod(altar,w.pos(TABLE),w.pos(TABLE,.7),.71,w.route.obsidian,.82)
	Art.ring(altar,w.pos(TABLE,.71),.56,.06,w.route.gold)
	# 读数刻在台西侧。站上金台时，正中由角色、血条和交互提示占用。
	preview=w.sign_at("",TABLE+Vector2(-3.85,-.8),1.52,w.GOLD)
	preview.no_depth_test=true
	preview.font_size=36
	preview.reparent(altar,true)
	for i in 3:
		# 同一刻度可以从灯座和联调台两端控制。
		var p:=Vector2(5.45+i*2.55,11.1 if i<2 else 10.65)
		w.station("dial"+str(i),p,"转动%s灯刻度"%"一二三"[i],1.36)
		w.station("dialLocal"+str(i),w.LAMPS[i],"转动%s灯刻度"%"一二三"[i],1.72)
		for place: Vector2 in [p,w.LAMPS[i]]:
			var sign_text: Label3D=w.sign_at("",place,1.1 if place==p else 2.15,w.BLUE)
			sign_text.no_depth_test=true
			sign_text.reparent(altar,true)
			scales.append(sign_text)
			var dial:=Node3D.new()
			altar.add_child(dial)
			dial.position=w.pos(place,.13)
			pointers.append(dial)
			var r:=.72 if place==p else 1.23
			ring_bands.append(Art.ring(dial,Vector3.ZERO,r,.047,w.route.gold))
			for j in 6:
				var offset:=Vector3.BACK.rotated(Vector3.UP,TAU*j/6.)*r
				Art.rod(dial,offset,offset+Vector3.UP*(.33 if j==0 else .13),.057,w.route.amber if j==0 else w.route.pale)
		if i>0:
			var pos: Vector3=pointers[2*i-2].position
			var edge:=Art.box(altar,Vector3.ZERO,Vector3.ONE,w.route.moon)
			w.trace(edge,pos+Vector3.UP*.12,w.pos(p,.25),.06)
			segments.append(edge)
	altar.hide()

func show_table() -> void:
	altar.show()
	preview.text="先安置月牙光团"
	for sign_text in scales: sign_text.text=""

func refresh() -> void:
	warning=""
	if names.is_empty(): _build_names()
	_signal()
	for i in 3:
		for j in 2:
			scales[2*i+j].text="%s · %d"%["一二三"[i],dials[i]]
			pointers[2*i+j].rotation.y=dials[i]*TAU/6.
		if i<2:
			var gap:=absi(dials[i+1]-dials[i])
			segments[i].material_override=w.route.moon if gap<=1 else w.route.wound
	preview.text="总光 %d　·　确认配平"%total()
	preview.modulate=w.GOLD
	w.fixtures.table.title="确认配平　%d · %d · %d"%dials
	var broken: Array[String]=[]
	if absi(dials[0]-dials[1])>1: broken.append("一二")
	if absi(dials[1]-dials[2])>1: broken.append("二三")
	var road: String="灯路相连" if broken.is_empty() else "、".join(broken)+"断路"
	for i in 3:
		w.fixtures["dialLocal"+str(i)].title="转动%s灯　%d·%d·%d　总光 %d　%s"%["一二三"[i],dials[0],dials[1],dials[2],total(),road]

func total() -> int:
	return dials[0]+dials[1]+dials[2]

func diagnose() -> String:
	if dials.max()>4 or total()>10: return "过亮"
	if total()<9: return "过暗"
	if absi(dials[0]-dials[1])>1: return "一二"
	if absi(dials[1]-dials[2])>1: return "二三"
	if dials[2]!=dials[0]+1: return "小满"
	return ""

func _balance() -> void:
	warning=diagnose()
	if warning=="过亮": streak+=1
	else: streak=0
	var feedback: String
	match warning:
		"过亮": feedback="晦　又亮了……太亮会伤到夜。"
		"过暗": feedback="伤夜逼近。光太弱，护不住路。"
		"一二","二三": feedback="%s灯路断开，相邻两灯最多相差一档。"%warning
		"小满": feedback="小满　第三灯下的人最多，要比第一灯再多留一分。"
		_:
			altar.hide()
			w.step=w.Step.SIGNAL
			w.route.unlock_heart()
			w.hint("灯光停在三、三、四。絮语安静了，夜心入口已开。")
			return
	preview.text="总光 %d　·　%s"%[total(),warning+"灯路断开" if warning in ["一二","二三"] else warning]
	preview.modulate=w.WOUND
	_signal()
	w.hint(feedback)
	if streak==3:
		streak=0
		w.conflict.shades(TABLE)

func _build_names() -> void:
	# 月牙对应刚刚归龛的四个人，分布在联调台与灯座之间。
	for i in 4:
		var name_light:=Node3D.new()
		altar.add_child(name_light)
		names.append(name_light)
		Art.ellipsoid(name_light,Vector3.ZERO,Vector3(.26,.31,.26),w.route.moon)
		var mark:=Node3D.new()
		name_light.add_child(mark)
		mark.position.y=.36
		mark.scale=Vector3.ONE*.56
		w.refuge.emblem(mark,true)
		var shard:=Node3D.new()
		altar.add_child(shard)
		for j in 3:
			Art.rod(shard,Vector3((j-1)*.29,-.09,0),Vector3(.06,.57-.13*absf(j-1),.45),.13,w.route.obsidian,.03)
			Art.rod(shard,Vector3((j-1)*.29,.01,.14),Vector3(.06,.53-.13*absf(j-1),.49),.021,w.route.wound)
		encroaching.append(shard)

func _signal() -> void:
	for band in ring_bands: band.material_override=w.route.wound if warning=="过亮" else w.route.gold
	for shard in encroaching: shard.visible=warning=="过暗"

func _names_tick(dt: float) -> void:
	for i in names.size():
		var p:=Vector2(TABLE.x+(i-1.5)*.88,7.16)
		var anxious:=warning=="过暗"
		var jitter:=Vector2(sin(w.elapsed*35.+2.*i),cos(w.elapsed*31.+i))*.078 if anxious else Vector2.ZERO
		names[i].position=w.pos(p+jitter,.92+.1*sin(w.elapsed*(26. if anxious else 2.)+i))
		var shard:=encroaching[i]
		if anxious: shard.position=shard.position.move_toward(w.pos(p-Vector2(0,.68)),2.85*dt)
		else: shard.position=w.pos(p-Vector2(0,2.32),-.3)

func _build_wick() -> void:
	w.station("wick",WICK,"顺着影子接回二灯真芯",1.13)
	veil=w.group_at(w.LAMPS[1])
	for i in 10:
		var d:=Vector3.BACK.rotated(Vector3.UP,i*TAU/10.)
		Art.rod(veil,d*.83,d*.46+Vector3.UP*(1.73+.2*sin(i)),.27,w.route.obsidian,.12)
		Art.rod(veil,d*1.12,d*.59+Vector3.UP*1.6,.035,w.route.wound,.03)
	veil.hide()
	wick_fire=w.group_at(WICK)
	Art.ring(wick_fire,Vector3.UP*.21,.54,.052,w.route.amber)
	Art.rod(wick_fire,Vector3.ZERO,Vector3.UP*.61,.14,w.route.gold)
	Art.ellipsoid(wick_fire,Vector3.UP*.84,Vector3(.28,.57,.3),w.route.amber)
	w.light(wick_fire,Vector3.UP,Color("ffc367"),2.3,1.25)
	wick_fire.hide()

func veil_wick() -> void:
	veil.show()

func _borrow_shadow() -> void:
	wick_found=true
	var from: Vector2=w.LAMPS[1]
	var line:=WICK-from
	silhouette.position=w.pos(from,.12)
	silhouette.rotation.y=PI/2.-line.angle()
	silhouette.scale.z=line.length()/2.3
	silhouette.show()
	wick_fire.show()
	wick_fire.scale=Vector3.ONE*.08
	wick_fire.create_tween().tween_property(wick_fire,"scale",Vector3.ONE,.32)
	w.hint("虚火退开了。顺着灯下的影子，走到金焰旁按 E 接回灯芯。")

func _relight(i: int) -> void:
	if w.step==w.Step.FIGHT:
		w.drained=false
		w.drain_time=0.
		w.lamps[2].show()
		return
	match i:
		0:
			if ring and w.story!=null and w.story.has_method("choose"):
				w.story.choose("第一灯 · 散光环","聚光能立刻点灯，也会让晦重新想起被取骨的痛。",["将光散开，等一息","转回聚光，立刻点灯"],_light_first)
			else: _light_first(0)
		1:
			if not has_shadow: return
			_borrow_shadow()
		2:
			if not w.refuge.book: return
			_roll_call()

func _roll_call() -> void:
	var remaining: Array[String]=[]
	for i in w.refuge.MOON:
		var name: String=w.refuge.NAMES[i]
		if name not in called: remaining.append(name)
	if remaining.is_empty():
		w.hint("、".join(called)+"。四个名字照穿了伤夜。")
		_call_names()
		_restore(2)
		return
	var prompt: String="小满　把守名册上的四个人，一个一个喊回来。"
	if not called.is_empty(): prompt="已经应声　"+"、".join(called)+"\n\n还有人等你叫到他的名字。"
	if w.story!=null and w.story.has_method("choose"):
		w.story.choose("第三灯 · 守名册　%d / 4"%called.size(),prompt,remaining,_call_one.bind(remaining))

func _call_one(choice: int,remaining: Array[String]) -> void:
	if choice<0 or w.step!=w.Step.RESCUE or relit[2]: return
	called.append(remaining[choice])
	w.fixtures.relight2.title="继续点名　%d / 4"%called.size()
	_roll_call()

func _call_names() -> void:
	for i in 4:
		var p: Vector2=w.LAMPS[2]+Vector2((i-1.5)*.93,.84)
		var text: Label3D=w.sign_at(called[i],p,1.33,w.GOLD)
		text.no_depth_test=true
		text.font_size=26
		var rise:=text.create_tween()
		rise.tween_property(text,"position:y",2.24,.64).set_delay(i*.15)
		rise.tween_property(text,"modulate:a",0.,.58)
		rise.tween_callback(text.queue_free)

func _light_first(i: int) -> void:
	if i<0 or w.step!=w.Step.RESCUE or relit[0]: return
	if i==1:
		angry=true
		w.hint("晦　你们又要把光扎进我身体里！")
		_restore(0)
	else:
		spreading=true
		w.hint("一灯的光慢慢铺开。")
		w.create_tween().tween_callback(_restore.bind(0)).set_delay(1.15)

func _restore(i: int) -> void:
	if w.step!=w.Step.RESCUE: return
	if i==0: spreading=false
	relit[i]=true
	w.lamps[i].show()
	if i==2: w.shadow.hide()
	if w.lamps.all(func(v): return v.visible):
		w.step=w.Step.LAST
		w.shield_time=0.
		w.ward.hide()
		w.boss.shield=false
		w.boss.state_changed.emit("狂暴 · 弦月连发" if angry else "外壳显露")
		w.hint("三灯重燃，外壳露出裂痕。")

func advance(dt: float) -> void:
	if tremor>0.:
		tremor=maxf(0.,tremor-dt)
		var cam: Camera3D=w.get_node("Camera3D")
		cam.h_offset=old_offset.x+.26*tremor*sin(tremor*55.)
		cam.v_offset=old_offset.y+.21*tremor*sin(tremor*43.)
	if w.step==w.Step.CAST:
		var p: Vector2=w.here()
		silhouette.visible=p.distance_to(CAST)<2.4
		missing.visible=directions==[1,-1] and p.distance_to(CAST)<=w.fixtures.cast.radius
		if silhouette.visible:
			var offset: Vector2=w.LAMPS[1]-p
			silhouette.position=w.pos(p,.12)
			silhouette.rotation.y=PI/2.-offset.angle()
			silhouette.scale.z=maxf(.1,offset.length()/2.3)
	if pulse>0 and taken<5:
		pulse-=dt
		glyphs[taken].position.y=.14*(1.-cos(pulse*16.)) if pulse>0 else 0.
		peg_flash.global_position=glyphs[taken].global_position+Vector3.UP*1.16
		peg_flash.light_energy=1.8*(1.-cos(pulse*16.))
	else: peg_flash.light_energy=0.
	if warning_clock>0:
		warning_clock-=dt
		if warning_clock<=0:
			shadow_word.text=""
			inscription.visible=w.step==w.Step.CAST
	if w.step==w.Step.TUNE:
		_names_tick(dt)
		for i in 2:
			var broken:=absi(dials[i+1]-dials[i])>1
			segments[i].visible=not broken or sin(w.elapsed*9.)>0
		if warning=="过暗": preview.position.y=1.52+.08*sin(w.elapsed*27.)
		else: preview.position.y=1.52
