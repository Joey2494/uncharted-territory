extends Node3D
## 交接星片以曝光柜同一九宫次序投影。石板与小图共用格位计算，只有亮光落下的一瞬判伤。
const FONT := preload("res://scenes/ui/dungeon_font.tres")
const CELL := 4.4
const START := 3.0
const STRIKE := 6.8
const CYCLE := 8.0
const JADE := Color("85f0e0")
const BRASS := Color("e4bf75")
const AMBER := Color("ff9760")
var world: Node3D
var elapsed := 0.0
var turn := 0
var safe := 2
var impacts := 0
var dark := false
var _armed := false
var _tiles: Array[Node3D] = []
var _glyphs: Array[Label3D] = []
var _flashes: Array[MeshInstance3D] = []
var _wash := ColorRect.new()
var _chart := Control.new()
var _glyph := Node3D.new()
var _safe_frame := Node3D.new()

func setup(host: Node3D) -> void:
	world = host
	position = world.layout.room_center("I") + Vector3.UP * 0.095
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	layer.add_child(_wash)
	_wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wash.hide()
	layer.add_child(_chart)
	_chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chart.draw.connect(_draw_chart)
	_chart.hide()
	add_child(_safe_frame)
	add_child(_glyph)
	for i in 9:
		var p := cell_center(i+1)
		var tile := Node3D.new()
		add_child(tile)
		tile.position = p
		_tiles.append(tile)
		for side in [-1,1]:
			_block(tile, Vector3(side*(CELL/2-0.075),0,0), Vector3(0.032,0.016,CELL-0.15),BRASS)
			_block(tile, Vector3(0,0,side*(CELL/2-0.075)), Vector3(CELL-0.15,0.016,0.032),BRASS)
		var digit: Label3D = world.layout.caption(tile,str(i+1),Vector3(0,0.025,0))
		digit.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		digit.rotation.x = -PI/2
		digit.pixel_size = 0.022
		_glyphs.append(digit)
		var flash := _block(tile, Vector3(0,0.08,0),Vector3(CELL-0.28,0.025,CELL-0.28),AMBER)
		var mat := flash.material_override.duplicate() as StandardMaterial3D
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0,0.45,0.13,0.32)
		flash.material_override = mat
		flash.hide()
		_flashes.append(flash)
	for side in [-1,1]:
		_block(_safe_frame,Vector3(side*CELL/2,0.03,0),Vector3(0.13,0.065,CELL),JADE)
		_block(_safe_frame,Vector3(0,0.03,side*CELL/2),Vector3(CELL,0.065,0.13),JADE)
	for i in 4:
		_block(_glyph,Vector3.ZERO,Vector3(2.10 if i%2 == 0 else 1.60,0.045,0.08),JADE).rotation.y = i * PI/4
	_reset()

func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return world.layout.block(parent,at,size,color,true)

func cell_center(n: int) -> Vector3:
	return Vector3(((n-1)%3-1)*CELL,0,(floori((n-1)/3.0)-1)*CELL)

func cell_at(point: Vector3) -> int:
	var relative := point - global_position
	var x := floori(relative.x/CELL+1.50)
	var z := floori(relative.z/CELL+1.50)
	return 1+x+z*3 if x >= 0 and x < 3 and z >= 0 and z < 3 else 0

func _reset() -> void:
	hide()
	_wash.hide()
	_chart.hide()
	_armed = false
	dark = false

func advance(delta: float) -> void:
	if world.combat.active_room != "I" or not is_instance_valid(world.combat.boss_guard()) or world.player.is_dead():
		if visible or _chart.visible: _reset()
		return
	elapsed += delta
	if elapsed >= CYCLE:
		elapsed -= CYCLE
		turn += 1
		_armed = false
		for flash in _flashes: flash.hide()
	safe = world.puzzles.TRAIL[turn%3]
	dark = elapsed >= START
	visible = dark
	_wash.visible = dark
	_chart.visible = world.puzzles.calibrated
	if _chart.visible: _chart.queue_redraw()
	if not dark: return
	var amount := smoothstep(START,START+0.75,elapsed) * (1.0-smoothstep(STRIKE+0.2,CYCLE,elapsed))
	_wash.color = Color(0.012,0.025,0.074,0.37*amount)
	_safe_frame.position = cell_center(safe)
	_glyph.position = cell_center(safe) + Vector3(0,0.38+0.08*sin(elapsed*5),-1.25)
	_glyph.rotation.y = elapsed * 0.78
	for i in 9:
		_glyphs[i].modulate = JADE if i+1 == safe else AMBER.lerp(Color.WHITE,smoothstep(STRIKE-1,STRIKE,elapsed))
		if i+1 != safe:
			var flash := _flashes[i]
			flash.visible = elapsed > STRIKE-1.6
			var fill := 0.06 + smoothstep(STRIKE-1.6,STRIKE,elapsed)*0.94
			flash.scale = Vector3(fill,1,fill)
			flash.position.y = 0.08 + maxf(0,elapsed-STRIKE) * 0.46
	if elapsed >= STRIKE and not _armed:
		_armed = true
		impacts += 1
		if cell_at(world.player.global_position) != safe:
			world.player.take_damage(1)
		else:
			world.note("星片合拢。你避开了这一次落光。")

func _draw_chart() -> void:
	var at := Vector2(_chart.size.x * 0.5 - 84, _chart.size.y*0.18)
	var panel := Rect2(at,Vector2(168,66))
	_chart.draw_rect(panel,Color("091319e7"))
	_chart.draw_rect(panel,JADE if dark else BRASS,false,1)
	var where := cell_at(world.player.global_position)
	for i in 9:
		var top := at + Vector2(7 + 18*(i%3),7 + 18*floori(i/3.0))
		var cell := Rect2(top,Vector2(16,16))
		var target := i+1 == safe
		_chart.draw_rect(cell, Color("307467") if target else Color("243843"))
		_chart.draw_rect(cell,JADE if target else Color("71817d"),false,2 if target else 1)
		if i+1 == where: _chart.draw_circle(cell.get_center(),3,Color.WHITE)
	var line := "交接星  %d" % safe
	if dark: line = "安全格  %d" % safe
	var countdown := "落光  %.1f 秒" % maxf(0,STRIKE-elapsed) if dark else "2   →   9   →   8"
	if _armed: countdown = "落光结束"
	_chart.draw_string(FONT,at+Vector2(67,26),line,HORIZONTAL_ALIGNMENT_LEFT,-1,16,JADE if dark else BRASS)
	_chart.draw_string(FONT,at+Vector2(67,49),countdown,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
