extends CanvasLayer
## 光书位置与倒挂的三维书架逐册对应。抽出的册子留在原处，可中途翻手记。
const FONT = preload("res://scenes/ui/hand_ledger_font.tres")
const Keys = preload("res://scripts/integration/game_controls.gd")
const SIZE := Vector2(630,662)
const GOLD := Color("f6cb82")
const JADE := Color("95dfcd")
const IVORY := Color("ede8d1")
const WALNUT := [Color("754331"),Color("805438"),Color("624240"),Color("4e5751")]
var device: Node
var story: Node
var board := Control.new()
var current := 0
var message := "依凿井令牌的顺序，抽出发光的书。"
var pulse := 0.

func _init(owner_device: Node) -> void:
	device = owner_device
	story = device.world.story
	layer = 108
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("071419ce")
	add_child(dim)
	add_child(board)
	board.size = SIZE
	board.draw.connect(_draw_shelf)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var ratio := (viewport_size - Vector2(24,24))/SIZE
	board.scale = Vector2.ONE*minf(ratio.x,ratio.y)
	board.position = (viewport_size - SIZE*board.scale)*.5

func _process(delta:float) -> void:
	pulse = fmod(pulse+delta,TAU)
	board.queue_redraw()

func _text(line:String,y:int,point_size:int,color:Color) -> void:
	board.draw_string(FONT,Vector2(0,y),line,HORIZONTAL_ALIGNMENT_CENTER,SIZE.x,point_size,color)

func _spine(i:int,slot:int) -> Rect2:
	return Rect2(87+51*slot,123+34*i,47,27)

func _draw_shelf() -> void:
	board.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("132626"))
	board.draw_rect(Rect2(Vector2.ONE*6,SIZE-Vector2.ONE*12),Color("bc9856"),false,2)
	_text("王 令 廊    ·    倒 悬 书 架",45,26,GOLD)
	_text(message,78,17,IVORY)
	_text("天  顶",105,14,JADE)
	board.draw_rect(Rect2(62,112,506,8),Color("be915a"))
	for x in [71,554]:
		board.draw_rect(Rect2(x,119,6,422),Color("896337"))
		board.draw_circle(Vector2(x+3,541),7,GOLD)
	for i in 12:
		var row := Rect2(81,120+34*i,468,33)
		board.draw_rect(row,Color("332322"))
		board.draw_rect(Rect2(row.position+Vector2(1,30),Vector2(466,3)),Color("956842"))
		if current==i: board.draw_rect(row.grow(1),GOLD,false,2)
		for slot in 9:
			var book := _spine(i,slot)
			var tip := slot==i%9
			var pulled:bool = tip and device.volumes.has(i+1)
			var ink := IVORY
			if pulled:
				book = book.grow(3)
				ink = GOLD
				board.draw_rect(book.grow(2),Color("151616"))
			board.draw_rect(book,Color("3c7b72") if tip else WALNUT[(i*5+slot*3)%4])
			for dx in [-15,15]:
				var at := book.get_center()+Vector2(dx,-10)
				board.draw_line(at,at+Vector2.DOWN*20,ink if tip else Color("a67f5c"),1.5)
			if tip:
				var center := book.get_center()
				var index: int = device.volumes.find(i+1)
				if pulled:
					board.draw_string(FONT,center+Vector2(-12,7),"取晦为薪"[index],HORIZONTAL_ALIGNMENT_CENTER,24,20,GOLD)
				else:
					board.draw_circle(center,8+sin(pulse*4)*1.5,Color("85e0cd50"))
					board.draw_circle(center,4,JADE)
		var y := row.position.y+16.
		if i==current:
			board.draw_colored_polygon(PackedVector2Array([Vector2(38,y-7),Vector2(52,y),Vector2(38,y+7)]),GOLD)
	var line := ""
	for i in 4: line += ("取晦为薪"[i] if i<device.volumes.size() else "□")+"  "
	_text(line.strip_edges(),579,25,GOLD)
	_text("点击发光书脊，或用 ↑ ↓ 选层、%s 抽书" % Keys.key("interact"),612,17,IVORY)
	_text("%s 翻手记      Esc 暂离" % Keys.key("open_journal"),637,15,JADE)

func _take() -> void:
	if device.volumes.has(current+1):
		message = "这册已经抽出。"
		return
	device._pull(current)
	if device.seal:
		story.close_device(self)
		return
	message = "书脊一齐缩回。请从天顶往下数。" if device.volumes.is_empty() else "刻石浮出旧字。还差 %d 册。" % (4-device.volumes.size())

func _input(event:InputEvent) -> void:
	if not visible: return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var pos := board.get_local_mouse_position()
		for i in 12:
			if not _spine(i,i%9).grow(3).has_point(pos): continue
			current = i
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				_take()
			return
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	get_viewport().set_input_as_handled()
	if Keys.pressed(event,"interact"):
		_take()
		return
	if Keys.pressed(event,"open_journal"):
		story.attach_journal(self)
		return
	match event.keycode:
		KEY_UP: current=posmod(current-1,12)
		KEY_DOWN: current=(current+1)%12
		KEY_ENTER,KEY_SPACE: _take()
		KEY_ESCAPE: story.close_device(self)
		_:
			if Keys.pressed(event,"move_forward"): current=posmod(current-1,12)
			if Keys.pressed(event,"move_backward"): current=(current+1)%12
