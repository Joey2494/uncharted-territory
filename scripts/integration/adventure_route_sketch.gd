extends Control
## 北向右旋转的长幅手绘图，和现场的 X/Z 坐标、通道折角共用同一份几何。
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const FONT := preload("res://scenes/ui/hand_paper_font.tres")
const INK := Color("#453321")
const OCHRE := Color("#865529")

var rooms: Array[String] = []
var links: Array[String] = []

func configure(visited: Array, crossed: Array) -> void:
	rooms.clear()
	links.clear()
	for value: Variant in visited:
		var room_id := str(value)
		if PLAN.CENTERS.has(room_id) and not rooms.has(room_id):
			rooms.append(room_id)
	for value: Variant in crossed:
		var link := str(value)
		if link.length() != 2: continue
		if not PLAN.PATHS.has(link): link = link.reverse()
		if PLAN.PATHS.has(link) and link[0] in rooms and link[1] in rooms and link not in links:
			links.append(link)
	custom_minimum_size = Vector2(0, 174)
	mouse_filter = MOUSE_FILTER_IGNORE
	queue_redraw()

func _project(point: Vector2) -> Vector2:
	var scale_factor := minf((size.x - 44) / 168.0, (size.y - 70) / 83.0)
	return Vector2(size.x * 0.5, size.y * 0.54) + Vector2(-point.y - 84, point.x + 0.5) * scale_factor

func _draw() -> void:
	draw_line(Vector2(0, 4), Vector2(size.x, 4), Color(OCHRE, 0.32))
	draw_string(FONT, Vector2(0, 24), "实地经过", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	draw_string(FONT, Vector2(size.x - 57, 24), "北 →", HORIZONTAL_ALIGNMENT_RIGHT, 56, 14, OCHRE)
	for link in links:
		var line := PackedVector2Array([_project(PLAN.CENTERS[link[0]])])
		for point: Vector2 in PLAN.PATHS[link]:
			line.append(_project(point))
		line.append(_project(PLAN.CENTERS[link[1]]))
		draw_polyline(line, OCHRE, 2, true)
	for room_id in rooms:
		var point := _project(PLAN.CENTERS[room_id])
		draw_circle(point, 3.7, INK, true, -1, true)
		draw_string(FONT, point + Vector2(4, -5), room_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	draw_string(FONT, Vector2(0, size.y - 3), "实点 · 到过的房间　　 墨线 · 走过的通道", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
