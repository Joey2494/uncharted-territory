extends RefCounted
## 三盏古灯共用的刻度与投影。只有按下配平台才会对预览计错。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const RUNES := "取夜骨痛停"
const TABLE := Vector2(8,8.85)
const CAST := Vector2(0,-5.2)
const CLUE := "旧铭文　旧制总光十八，夜骨日损。总光若低于九，伤夜便漫过灯路。\n\n守灯者补刻　每灯不越四档，三灯相加至多十档。相邻两座相差过一档，灯路就会断开。\n\n小满的笔记　我这边人最多。第三灯要比第一灯刚好多留一档。\n\n灯座与联调台共用刻度。只在确认配平时检验。"
var w: Node3D
var glyphs: Array[Node3D] = []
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
var altar: Node3D
var preview: Label3D
var scales: Array[Label3D] = []
var pointers: Array[Node3D] = []
var segments: Array[MeshInstance3D] = []
var dials := [6,6,6]
var streak := 0
var relit := [false,false,false]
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
	_build_statues()
	_build_scales()
	for i in 3:
		w.station("relight"+str(i),w.LAMPS[i],["将散光环装回一灯","借自己的影子辨认灯芯","打开守名册，念回四个名字"][i],2.45)

func can_use(id: String) -> bool:
	if id.begins_with("peg"): return w.step==w.Step.CATCH and int(id[-1])>=taken
	if id.begins_with("mirror") or id=="cast": return w.step==w.Step.CAST
	if id.begins_with("dial"): return w.step==w.Step.TUNE
	if id=="table": return w.step in [w.Step.REFUGE,w.Step.TUNE]
	if id.begins_with("relight"):
		var i:=int(id[-1])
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
		shadow_word.text="牢" if directions[0]==directions[1] else "散"
		w.hint("晦　那是你们划的牢。石像又朝向了一侧。" if shadow_word.text=="牢" else "两道光都离开了灯，转动两边的环，让它们相向。")
		directions=[1,1]
		_cast_rays()
		warning_clock=2.5
		return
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
	preview=w.sign_at("",TABLE,1.52,w.GOLD)
	preview.font_size=32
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
			Art.ring(dial,Vector3.ZERO,r,.047,w.route.gold)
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
	w.hint(feedback)
	if streak==3:
		streak=0
		w.conflict.shades(TABLE)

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
			w.hint("影子压住虚火，真正的灯芯露了出来。")
			_restore(1)
		2:
			if not w.refuge.book: return
			w.hint("林砚、穗娘、阿照、石生。四个名字照穿了伤夜。")
			_restore(2)

func _light_first(i: int) -> void:
	if i<0 or w.step!=w.Step.RESCUE or relit[0]: return
	if i==1:
		angry=true
		w.hint("晦　你们又要把光扎进我身体里！")
		_restore(0)
	else:
		relit[0]=true
		w.hint("一灯的光慢慢铺开。")
		w.create_tween().tween_callback(_restore.bind(0)).set_delay(1.15)

func _restore(i: int) -> void:
	if w.step!=w.Step.RESCUE: return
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
		if silhouette.visible:
			var offset: Vector2=w.LAMPS[1]-p
			silhouette.position=w.pos(p,.12)
			silhouette.rotation.y=PI/2.-offset.angle()
			silhouette.scale.z=maxf(.1,offset.length()/2.3)
	if pulse>0 and taken<5:
		pulse-=dt
		glyphs[taken].position.y=.14*(1.-cos(pulse*16.)) if pulse>0 else 0.
	if warning_clock>0:
		warning_clock-=dt
		if warning_clock<=0: shadow_word.text=""
	if w.step==w.Step.TUNE:
		for i in 2:
			var broken:=absi(dials[i+1]-dials[i])>1
			segments[i].visible=not broken or sin(w.elapsed*9.)>0
		if warning=="过暗": preview.position.y=1.52+.08*sin(w.elapsed*27.)
		else: preview.position.y=1.52
