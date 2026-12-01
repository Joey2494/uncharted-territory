extends Control
## 台面图的端口直接读取正式机关状态；两类纹路分别用带棱角的实线和圆点沟痕表示。
signal slot_picked(slot: int)

const FONT := preload("res://scenes/ui/dungeon_font.tres")
const LIGHT := Color("#eed8a8")
const WATER := Color("#99dad7")
const RIM := Color("#b49a70")
const ROCK_NAMES := ["砂纹芯","斜纹芯","灰岩芯"]
const STONE := [Color("#66645d"),Color("#65564b"),Color("#50575a")]
var state: Dictionary = {}
var selected_slot := 0

func display(survey: Dictionary, selection: int) -> void:
	state = survey
	selected_slot = selection
	queue_redraw()

func _bed() -> Rect2:
	return Rect2(6.0,28.0,maxf(20,size.x-12),size.y-55.0)

func _fixed_width(bed: Rect2) -> float:
	return clampf(bed.size.x*0.075,21,55)

func _draw() -> void:
	if state.is_empty(): return
	var bed := _bed()
	var fixed := _fixed_width(bed)
	var width := (bed.size.x - 2.0*fixed)/3.0
	var baseline := size.y-7.0
	draw_rect(Rect2(Vector2.ZERO,size),Color("#252725"))
	_text("井口",Vector2(bed.position.x,18),54,LIGHT)
	_text("井底",Vector2(bed.end.x-54,18),54,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(bed.position.x+41,12),Vector2(bed.end.x-41,12),Color("#827969"),1,true)
	draw_line(Vector2(bed.end.x-45,9),Vector2(bed.end.x-41,12),RIM,1,true)
	draw_line(Vector2(bed.end.x-45,15),Vector2(bed.end.x-41,12),RIM,1,true)
	for j in 2:
		var anchor := Rect2(bed.position.x if j==0 else bed.end.x-fixed,bed.position.y,fixed,bed.size.y)
		draw_rect(anchor,Color("#41413b"))
		var end: Vector2i = state.ends[j]
		var a := anchor.position.x
		var b := anchor.end.x
		_mark_line(PackedVector2Array([Vector2(a,_y(bed,end.x)),Vector2(b,_y(bed,end.x))]),false)
		_mark_line(PackedVector2Array([Vector2(a,_y(bed,end.y)),Vector2(b,_y(bed,end.y))]),true)
	for i in 3:
		var tray := Rect2(bed.position.x+fixed+width*i,bed.position.y,width,bed.size.y)
		var chip: int = state.order[i]
		_draw_core(tray,chip,state.flips[i],state.edges[i],i==selected_slot)
		_text(ROCK_NAMES[chip],Vector2(tray.position.x,baseline),width,LIGHT,HORIZONTAL_ALIGNMENT_CENTER)
	if state.tested:
		for j in 4:
			var x := bed.position.x+fixed+j*width
			var flow: Vector2i = state.flow[j]
			var inlet: Vector2i = state.edges[j][0] if j<3 else state.ends[1]
			for channel in 2:
				if flow[channel] == 1: continue
				# 叉号压在发生错位的具体轨道，不会遮住同时接通的另一条纹路。
				var center := Vector2(x,_y(bed,inlet[channel]))
				draw_circle(center,5.8,Color("#492d27"))
				draw_line(center-Vector2(3,3),center+Vector2(3,3),Color("#ffd5ad"),1.8,true)
				draw_line(center-Vector2(3,-3),center+Vector2(3,-3),Color("#ffd5ad"),1.8,true)

func _y(r: Rect2, rail: int) -> float:
	return r.position.y+r.size.y*(0.23+rail*0.27)

func _draw_core(tray: Rect2, id: int, flipped: bool, ports: Array, selected: bool) -> void:
	var r := tray.grow_individual(-2,-2,-2,-2)
	var p := r.position
	var end := r.end
	var perimeter := PackedVector2Array([p+Vector2(6,2),Vector2(end.x-8,p.y),Vector2(end.x,p.y+6),end-Vector2(1,7),end-Vector2(9,1),Vector2(p.x+4,end.y),Vector2(p.x,end.y-6),p+Vector2(1,8)])
	draw_colored_polygon(perimeter,STONE[id])
	var closed := perimeter.duplicate()
	closed.append(perimeter[0])
	draw_polyline(closed,LIGHT if selected else Color("#817761"),2.3 if selected else 1.0,true)
	# 岩层底纹随石块转动。贝壳的扇骨识别取样，形状独立于两条待拼接纹路。
	for i in 4:
		var grain := 0.095+0.21*i
		var pts := PackedVector2Array()
		for n in 5:
			var u := 0.07+n*0.21
			var v := grain+sin(i+u*4.9+id)*0.028
			pts.append(_rotate_point(r,Vector2(u,v),flipped))
		draw_polyline(pts,STONE[id].lightened(0.13),1.0,true)
	var left: Vector2i = ports[0]
	var right: Vector2i = ports[1]
	for channel in 2:
		var y1 := _y(tray,left[channel])
		var y2 := _y(tray,right[channel])
		var bend := [0.47,0.63,0.39][id] as float
		if flipped: bend = 1.0-bend
		if channel==1: bend=1.0-bend
		var pts := PackedVector2Array([
			Vector2(tray.position.x,y1),Vector2(p.x+r.size.x*(bend-0.12),y1),
			Vector2(p.x+r.size.x*(bend+0.12),y2),Vector2(tray.end.x,y2)])
		_mark_line(pts,channel==1)
	if id==0:
		var shell := _rotate_point(r,Vector2(0.75,0.92),flipped)
		var flip_sign := -1.0 if flipped else 1.0
		_draw_shell(shell,flip_sign)
		_draw_shell(shell+Vector2(-16,-1)*flip_sign,flip_sign*0.47)

## 壳扇由弧形外缘与放射细肋辨认；碎片随原岩芯同时换位和旋转。
func _draw_shell(at: Vector2, factor: float) -> void:
	var tips := PackedVector2Array()
	for degree in [-60,-36,-12,12,36,60]:
		var direction := Vector2.UP.rotated(deg_to_rad(degree))
		tips.append(at+direction*13.0*factor)
	var shell := tips.duplicate()
	shell.append(at)
	draw_colored_polygon(shell,Color("#ede2bf"))
	for tip in tips:
		draw_line(at,tip,Color("#7f7359"),1.0,true)
	draw_polyline(tips,Color("#fff1cf"),1.5,true)

func _rotate_point(r: Rect2, uv: Vector2, turned: bool) -> Vector2:
	return r.position+r.size*(Vector2.ONE-uv if turned else uv)

func _mark_line(points: PackedVector2Array, water: bool) -> void:
	draw_polyline(points,Color("#2d3030"),5.5,true)
	if not water:
		draw_polyline(points,LIGHT,3.3,true)
		return
	for i in range(1,points.size()):
		draw_dashed_line(points[i-1],points[i],WATER,2.7,4.7,true)

func _text(caption: String, at: Vector2, width: float, ink: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT,at,caption,align,width,14,ink)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var bed := _bed()
		var offset := _fixed_width(bed)
		var slots := Rect2(bed.position+Vector2(offset,0),bed.size-Vector2(2*offset,0))
		if slots.has_point(event.position):
			slot_picked.emit(clampi(floori(3.0*(event.position.x-slots.position.x)/slots.size.x),0,2))
			accept_event()
