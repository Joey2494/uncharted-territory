extends Control
## 随行旅图纸缩放的线描地标。保持现有迷雾、标签及原生按钮的层级。
const INK := Color("684523")
const PAPER := Color("e4b578")
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func line(a: Vector2,b: Vector2,alpha := 0.8,weight := 0.9) -> void:
	draw_line(a,b,Color(INK,alpha),weight,true)

func outline(poly: PackedVector2Array,fill := true) -> void:
	if fill: draw_colored_polygon(poly,Color(PAPER,0.8))
	draw_polyline(poly,INK,1.1,true)

func ellipse(p: Vector2,r: float,flat: float,alpha := 0.8) -> void:
	var path := PackedVector2Array()
	for i in 37:
		path.append(p+Vector2(cos(TAU*i/36)*r,sin(TAU*i/36)*flat))
	draw_polyline(path,Color(INK,alpha),0.85,true)

func column(x: float,y: float,r: float,h: float) -> void:
	var foot := Vector2(x,y)
	var top := foot-Vector2(0,h)
	var v := Vector2.RIGHT*r
	outline([foot-v,top-v*0.72,top+v*0.72,foot+v,foot-v])
	for i in 5:
		var d := v*(0.1+i*0.17)
		line(foot+d,top+d*0.72,0.5)
	for i in range(3,int(h),6):
		var p := foot-Vector2(0,i)
		line(p-v*0.86,p+v*0.86,0.52)
	for i in 2: ellipse(top+Vector2.DOWN*i*2,r*0.88,r*0.23)
	ellipse(foot,r,r*0.27)

func _draw() -> void:
	rng.seed = 1314
	if size.x < 1: return
	var scale_factor := Vector2.ONE*size.x/930.0
	for site in 2:
		draw_set_transform(size*(Vector2(.27,.203) if site==0 else Vector2(.143,.41)),0.0,scale_factor)
		for i in 135:
			var p := Vector2(rng.randf_range(-87,87),rng.randf_range(-9,19))
			line(p,p+Vector2(rng.randf_range(2,11),-2),0.31,0.7)
		if site == 0: _foundry()
		else: _lamps()

func _foundry() -> void:
	for i in 5:
		var x := -54+i*24
		var h := 43.0+sin(i*1.7)*13
		for j in 11:
			var p := Vector2(x+sin(j*0.68)*3-j*2,-h-j*2.6)
			line(p,p+Vector2(-rng.randf_range(4,11),-5),0.38)
		column(x,0,5,h)
	for i in 3:
		var p := Vector2(-70+i*44,-6+i%2*5)
		var a := p+Vector2(0,-21)
		outline([p,a,a+Vector2(19,-11),a+Vector2(39,0),a+Vector2(39,21),p])
		for j in 8:
			var v := a+Vector2(19+j*2.5,-10+j*1.3)
			line(v,v+Vector2(11,-5),0.5)
		for j in 5:
			var v := p+Vector2(4+7*j,-13)
			line(v,v+Vector2.DOWN*9,0.9,2.8)
		line(a,a+Vector2(39,0))
	for x in [-16,16]: column(x,8,6,28)
	for i in 4:
		draw_arc(Vector2(0,8),7+i*1.6,PI,TAU,21,INK,1.0,true)
	for x in [-6,6]: line(Vector2(x,8),Vector2(2.6*x+8,27))
	for i in 6: line(Vector2(-8-i,10+i*3),Vector2(10+i*3,10+i*3))

func _lamps() -> void:
	for i in 17:
		var x := -70+i*8
		var p := Vector2(x,rng.randf_range(-4,6))
		var tip := p+Vector2(rng.randf_range(-18,18),-rng.randf_range(13,51))
		outline([p-Vector2(9,0),tip,p+Vector2(10,0),p-Vector2(9,0)])
		for j in 5: line(p+Vector2.RIGHT*j*2,tip,0.57)
	for r in [44,49,60,67]: ellipse(Vector2(0,4),r,r*0.22)
	for x in [-37,0,37]:
		var p := Vector2(x,8 if x!=0 else -4)
		var h := 26 if x!=0 else 44
		column(x,p.y,6,h)
		for i in 3: ellipse(p+Vector2.DOWN*i*2,9+i*2,2+i*0.4)
		var q := p-Vector2(0,h)
		for dx in [-7,0,7]: line(q+Vector2(dx,0),q+Vector2(dx,-13))
		ellipse(q,9,3)
		ellipse(q-Vector2(0,13),9,3)
		draw_arc(q-Vector2(0,13),7,PI,TAU,12,INK,1.2,true)
		line(q-Vector2(0,20),q-Vector2(0,25))
