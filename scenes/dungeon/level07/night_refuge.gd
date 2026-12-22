extends RefCounted
## 碎火照近处的记号。月牙归龛，圆点逐一送到告别台，两种进度互不阻塞。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Path = preload("res://scenes/dungeon/level07/night_walkways.gd")
const NAMES := ["檀叔","林砚","秋葵","穗娘","孟婆婆","阿照","水生","阿桐","石生"]
const MOON := [1,3,5,8]
const LETTER := "哥，井口又封了。\n\n头几天我挨个问他们叫什么。后来他们忘得太快，我索性把名字绣在衬里，每天睡前摸一遍。\n\n檀叔给我削过铅笔，秋葵说她会唱九种催眠曲。孟婆婆腌的菜，水生扎的筏子，阿桐留在门框上的身高……我都还记得。\n\n要是我回去晚了，给窗边留一点空。我想种一盆夜里才开的花。\n\n小满"
var w: Node3D
var globes: Array[Node3D] = []
var marks: Array[Node3D] = []
var saved: Array[int] = []
var farewells: Array[int] = []
var held := -1
var book := false
var pedestal: Label3D
var tally: Label3D
var hand: Node3D

static func place(i: int) -> Vector2:
	return Path.point("G",21.+(i%3)*3.,-3.9+floori(i/3.)*3.9)

static func table() -> Vector2:
	return Path.point("G",24,6.36)

static func niche(i: int) -> Vector2:
	return Path.point("G",21.+i*2.,-6.45)

func setup(world: Node3D) -> void:
	w=world
	for i in 9:
		var p:=place(i)
		w.station("orb"+str(i),p,"以碎火辨认光团",1.57)
		var n:=Node3D.new()
		n.position=w.pos(p)
		w.add_child(n)
		globes.append(n)
		Art.ring(n,Vector3.ZERO,.42,.035,w.route.gold)
		Art.ellipsoid(n,Vector3.ZERO,Vector3(.48,.53,.48),w.route.moon)
		var mark:=Node3D.new()
		n.add_child(mark)
		mark.position.y=.91
		emblem(mark,i in MOON)
		marks.append(mark)
		mark.hide()
	for i in 4:
		var p:=niche(i)
		Art.rod(w,w.pos(p),w.pos(p,.66),.55,w.route.stone,.74)
		Art.ring(w,w.pos(p,.65),.37,.05,w.route.moon)
		Art.ring(w,w.pos(p,1.08),.59,.04,w.route.gold).rotation.x=PI/2
	var t:=table()
	w.station("farewell",t,"在告别台念名",1.65)
	Art.rod(w,w.pos(t),w.pos(t,.81),.8,w.route.obsidian,.72)
	Art.ring(w,w.pos(t,.78),.62,.052,w.route.amber)
	# 告别台留一扇朝夜空敞开的石拱，送别的记忆沿着弧顶升起。
	for side in [-1,1]:
		var base:=Path.point("G",24.+side*1.34,6.64)
		Art.rod(w,w.pos(base),w.pos(base,1.64),.18,w.route.pale,.73)
		Art.ring(w,w.pos(base,1.57),.18,.05,w.route.gold)
		var last: Vector3=w.pos(base,1.64)
		for i in 9:
			var a: float=(i+1)*PI/18.
			var next: Vector3=w.pos(Path.point("G",24.+side*1.34*cos(a),6.64),1.64+sin(a)*1.34)
			Art.rod(w,last,next,.13,w.route.stone)
			Art.rod(w,last+Vector3.UP*.16,next+Vector3.UP*.16,.035,w.route.amber)
			last=next
	pedestal=w.sign_at("告别台　0 / 5",t,1.8,w.GOLD)
	pedestal.no_depth_test=true
	tally=w.sign_at("灯龛　0 / 4",Path.point("G",24,-6.6),2.27,w.BLUE)
	hand=Art.ellipsoid(w,Vector3.ZERO,Vector3(.19,.39,.2),w.route.amber)
	hand.hide()

func emblem(parent: Node3D,moon: bool) -> void:
	if moon:
		var previous:=Vector3(.12,.29,0)
		for i in 12:
			var next:=Vector3.RIGHT.rotated(Vector3.BACK,1.17+(i+1)*.327)*.314
			Art.rod(parent,previous,next,.068,w.route.amber)
			previous=next
	else:
		Art.ellipsoid(parent,Vector3.ZERO,Vector3.ONE*.32,w.route.amber)

func can_use(id: String) -> bool:
	if w.step not in [w.Step.REFUGE,w.Step.TUNE,w.Step.SIGNAL]: return false
	if id=="farewell": return held>=0
	if not id.begins_with("orb"): return false
	var i:=int(id[-1])
	return i not in saved and i not in farewells and (i in MOON or held<0)

func use(id: String) -> void:
	if id=="farewell":
		_send_off()
		return
	var i:=int(id[-1])
	if i not in MOON:
		held=i
		w.hint("把%s的记忆带到南侧告别台，在灯前念名。"%NAMES[i])
		w.fixtures.farewell.title="送别"+NAMES[i]
		return
	if i==1 and w.story!=null:
		var known: bool=w.story.has_token("crew_list")
		var words:="第六关班组名单上，509 号旁边写着林砚。黑影托着一只没有提绳的灯。"
		if not known: words="矿灯底刻着「509　林砚」。你抹去结霜，朝灯里喊了一声。"
		w.story.choose("月牙下的矿号",words,["林砚，交班了","509 号，归队"],_answer)
	else: _shelter(i)

func _answer(choice: int) -> void:
	if choice==0: _shelter(1)
	elif choice==1: w.hint("他没有应声。矿号不是名字。")

func _shelter(i: int) -> void:
	if i in saved: return
	var p:=niche(saved.size())
	saved.append(i)
	tally.text="灯龛　%d / 4"%saved.size()
	var n:=globes[i]
	var t:=n.create_tween()
	t.tween_property(n,"position",w.pos(p,1.11),.85).set_trans(Tween.TRANS_SINE)
	w.sign_at(NAMES[i],p,1.68,w.GOLD).font_size=28
	marks[i].hide()
	if saved.size()==4:
		book=true
		w.step=w.Step.TUNE
		w.rings.refresh()
		w.field("night_ledger","守名册 · 四个人的名字","林砚、穗娘、阿照、石生。四盏灯龛都亮了。余下圆点是记忆，可以到告别台送别。\n\n"+w.rings.CLUE)
	else: w.hint("%s应了一声，月牙归入灯龛。"%NAMES[i])

func _send_off() -> void:
	var n:=globes[held]
	farewells.append(held)
	pedestal.text="告别台　%d / 5"%farewells.size()
	var t:=n.create_tween().set_parallel()
	t.tween_property(n,"position",w.pos(table(),3.6),1.8)
	t.tween_property(n,"scale",Vector3.ONE*.012,1.78)
	w.hint("%s，一路好走。"%NAMES[held])
	held=-1
	if farewells.size()==5:
		w.field("xiaoman_complete","小满的信","有人替他们点了一盏灯。\n\n"+LETTER)

func advance(p: Vector2) -> void:
	var near:=Path.local("G",p).x>16.
	hand.visible=near
	if held>=0 and not near:
		globes[held].position=w.pos(place(held),.9)
		held=-1
		w.hint("还没送别的记忆回到了庇护所，随时可以回来。")
	hand.position=w.pos(p+Vector2(.52,0),1.22+.13*sin(w.elapsed*4.))
	for i in 9:
		if i in saved or i in farewells: continue
		var n:=globes[i]
		if i==held:
			n.position=w.pos(p+Vector2(-.59,.15),1.41)
			marks[i].hide()
			continue
		n.position.y=.89+.14*sin(w.elapsed*2.5+i)
		var lit:=near and p.distance_to(place(i))<3.25
		marks[i].visible=lit
		if lit:
			marks[i].rotation.y=.34*sin(w.elapsed*1.7+i)
			w.fixtures["orb"+str(i)].title="月牙 · 送回灯龛" if i in MOON else "圆点 · 带去告别台（可选）"
		else:
			w.fixtures["orb"+str(i)].title="以碎火辨认光团"

func target() -> Vector2:
	if Path.local("G",w.here()).x<16.: return Path.link("CG")
	if held>=0: return table()
	# 让玩家自己靠近辨认九个记号。地图只指示灯龛所在的一排。
	return Path.point("G",24.,-6.45)
