extends Node3D
## 交接星片与试炼共用曝光柜的交接次序。黎顺时针逐格引光，跃过当轮交接星。
const FONT := preload("res://scenes/ui/dungeon_font.tres")
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const CELL := 5.8
const START := 6.0
const FIRST_CAST := 7.35
const INTERVAL := 0.64
const STRIKE := FIRST_CAST + INTERVAL*7
const CYCLE := 12.5
const ORDER := [1,2,3,6,9,8,7,4,5]
const JADE := Color("85f0e0")
const BRASS := Color("e4bf75")
const AMBER := Color("ff9760")
var world: Node3D
var elapsed := 0.0
var turn := 0
var safe := 2
var impacts := 0
var brightest := 0
var dark := false
var _shot := 0
var _caster: CharacterBody3D
var _ray: MeshInstance3D
var _orb: MeshInstance3D
var _burst: Node3D
var _last_cell := 0
var _tiles: Array[Node3D] = []
var _glyphs: Array[Label3D] = []
var _flashes: Array[MeshInstance3D] = []
var _wash := ColorRect.new()
var _chart := Control.new()
var _glyph := Node3D.new()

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
	add_child(_glyph)
	for i in 9:
		var p := cell_center(i+1)
		var tile := Node3D.new()
		add_child(tile)
		tile.position = p
		_tiles.append(tile)
		var digit: Label3D = world.layout.caption(tile,str(i+1),Vector3(0,0.025,0))
		digit.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		digit.rotation.x = -PI/2
		digit.pixel_size = 0.022
		_glyphs.append(digit)
		_flashes.append(_light_tile(i))
	_ray = _block(self,Vector3.ZERO,Vector3(0.053,0.053,1),AMBER)
	_orb = _block(self,Vector3.ZERO,Vector3.ONE*0.31,Color("ffe8a2"))
	_burst = Node3D.new()
	add_child(_burst)
	for i in 4:
		_block(_glyph,Vector3.ZERO,Vector3(2.10 if i%2 == 0 else 1.60,0.045,0.08),JADE).rotation.y = i * PI/4
		_block(_burst,Vector3.ZERO,Vector3(2.65,0.08,0.11),AMBER).rotation.y = i * PI/4
	_reset()

## 将外侧格裁到穹顶轮廓，扫到墙边的判定与地面发光范围吻合。
func _light_tile(index: int) -> MeshInstance3D:
	var limits := [-16.0, -CELL*0.5, CELL*0.5,16.0]
	var col := index%3
	var row := floori(index/3.0)
	var rect := PackedVector2Array([Vector2(limits[col],limits[row]),Vector2(limits[col+1],limits[row]),
		Vector2(limits[col+1],limits[row+1]),Vector2(limits[col],limits[row+1])])
	var polygon := Geometry2D.intersect_polygons(PLAN.outline("I"),rect)[0]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in Geometry2D.triangulate_polygon(polygon):
		surface.add_vertex(Vector3(polygon[v].x,0.018,polygon[v].y))
	for n in polygon.size():
		var start := polygon[n]
		var end := polygon[(n+1)%polygon.size()]
		var mid := (start+end)*0.5
		_block(self,Vector3(mid.x,0,mid.y),Vector3(start.distance_to(end),0.025,0.046),BRASS).rotation.y = -(end-start).angle()
	var tile := MeshInstance3D.new()
	tile.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tile.material_override = mat
	tile.hide()
	add_child(tile)
	return tile

func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return world.layout.block(parent,at,size,color,true)

func cell_center(n: int) -> Vector3:
	return Vector3(((n-1)%3-1)*CELL,0,(floori((n-1)/3.0)-1)*CELL)

func cell_at(point: Vector3) -> int:
	var relative := point - global_position
	if not Geometry2D.is_point_in_polygon(Vector2(relative.x,relative.z),PLAN.outline("I")): return 0
	var x := clampi(floori(relative.x/CELL+1.50),0,2)
	var z := clampi(floori(relative.z/CELL+1.50),0,2)
	return 1+x+z*3

func _reset() -> void:
	hide()
	_wash.hide()
	_chart.hide()
	if is_instance_valid(_caster): _caster.end_starlight()
	_caster = null
	_shot = 0
	elapsed = 0
	turn = 0
	safe = 2
	_last_cell = 0
	brightest = 0
	dark = false

func target_for(index: int) -> int:
	var count := 0
	for id: int in ORDER:
		if id == safe: continue
		if count == index: return id
		count += 1
	return 0

func _strike(id: int) -> void:
	impacts += 1
	_last_cell = id
	if cell_at(world.player.global_position) == id:
		world.player.take_damage(1)

func _cast_position(id: int) -> Vector3:
	return cell_center(id) + Vector3.UP * (2.12 if id == 5 else 0.22)

func advance(delta: float) -> void:
	if world.combat.active_room != "I" or not is_instance_valid(world.combat.boss_guard()) or world.player.is_dead():
		if visible or _chart.visible: _reset()
		return
	_caster = world.combat.boss_guard()
	elapsed += delta
	# 每格只有一次落点；低帧率越过多个时刻时也按序结算，不合并为全场伤害。
	while _shot < 8 and elapsed >= FIRST_CAST + INTERVAL*_shot:
		_strike(target_for(_shot))
		_shot += 1
		if world.player.is_dead():
			_reset()
			return
	if elapsed >= CYCLE:
		elapsed -= CYCLE
		turn += 1
		_shot = 0
		_last_cell = 0
		_caster.end_starlight()
	safe = world.puzzles.TRAIL[turn%3]
	dark = elapsed >= START
	brightest = target_for(_shot) if dark else 0
	visible = dark
	_wash.visible = dark
	_chart.visible = world.puzzles.calibrated
	if _chart.visible: _chart.queue_redraw()
	if not dark: return
	var amount := smoothstep(START,START+0.75,elapsed) * (1.0-smoothstep(STRIKE+0.2,CYCLE,elapsed))
	_wash.color = Color(0.012,0.025,0.074,0.37*amount)
	_glyph.position = cell_center(safe) + Vector3(0,0.38+0.08*sin(elapsed*5),-1.25)
	_glyph.rotation.y = elapsed * 0.78
	var due := FIRST_CAST + _shot*INTERVAL
	var progress := clampf(1.0-(due-elapsed)/(FIRST_CAST-START if _shot == 0 else INTERVAL),0,1)
	for i in 9:
		_glyphs[i].modulate = JADE if i+1 == safe else (Color.WHITE if i+1 == brightest else BRASS)
		var flash := _flashes[i]
		flash.visible = i+1 in [safe,brightest]
		if flash.visible:
			var mat := flash.material_override as StandardMaterial3D
			mat.albedo_color = Color(JADE,0.16) if i+1 == safe else Color(AMBER.lerp(Color.WHITE,progress*0.42),0.38+progress*0.32)
	_burst.visible = _shot > 0 and elapsed-(due-INTERVAL) < 0.28
	if _burst.visible:
		_burst.position = _cast_position(_last_cell)
		_burst.scale = Vector3.ONE*(1.0-smoothstep(0,0.28,elapsed-(due-INTERVAL)))
	_ray.visible = brightest > 0
	_orb.visible = brightest > 0
	if brightest == 0: return
	var destination := _cast_position(brightest)
	_caster.aim_starlight(brightest,to_global(destination),progress)
	var source := to_local(_caster.global_position) + Vector3.UP*2.36
	_ray.position = (source+destination)*0.5
	_ray.scale.z = source.distance_to(destination)
	_ray.look_at(to_global(destination),Vector3.UP if Vector2(source.x-destination.x,source.z-destination.z).length() > 0.01 else Vector3.RIGHT)
	_orb.position = source.lerp(destination,progress*progress)
	_orb.rotation = Vector3(0.5,elapsed*4,0.75)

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
		_chart.draw_rect(cell, Color("307467") if target else (AMBER if i+1==brightest else Color("243843")))
		_chart.draw_rect(cell,JADE if target else Color("71817d"),false,2 if target else 1)
		if i+1 == where: _chart.draw_circle(cell.get_center(),3,Color.WHITE)
	var line := "交接星  %d" % safe
	if dark: line = "安全格  %d" % safe
	var countdown := "正瞄准 %d 格" % brightest if dark else "2   →   9   →   8"
	if _shot == 8: countdown = "落光结束"
	_chart.draw_string(FONT,at+Vector2(67,26),line,HORIZONTAL_ALIGNMENT_LEFT,-1,16,JADE if dark else BRASS)
	_chart.draw_string(FONT,at+Vector2(67,49),countdown,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
