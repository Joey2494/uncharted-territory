extends Node3D
## 铜纹、地印和留影随真实步序更新，玩家在厅内就能看清局面。

const Art = preload("res://addons/ziyuan_level05/art.gd")
const LABEL_FONT = preload("res://scenes/ui/dungeon_font.tres")
const BRONZE := Color("#8f734e")
const READY := Color("#edc783")
const SHADE := Color("#88e3df")

var board: RefCounted
var plates: Array[Node3D] = []
var echo: Node3D
var beats: Array[MeshInstance3D] = []
var rail_material: StandardMaterial3D

func build(model: RefCounted, stations: Dictionary) -> void:
	board = model
	var plan: Dictionary = board.plan
	rail_material = Art.material(BRONZE)
	for i in plan.points.size():
		plates.append(stations[board.station_id(i)])
		for neighbor: int in plan.links[i]:
			if neighbor <= i: continue
			var bends: Array = [plan.points[i]]
			bends.append_array(plan.corners.get(Vector2i(i, neighbor), []))
			bends.append(plan.points[neighbor])
			for step in range(1, bends.size()):
				_lay_inlay(bends[step - 1], bends[step])
		make_label(self, plan.names[i], _at(plan.points[i], 0.29), Color("#fff0cc"))
	var first: Vector2 = plan.points[0]
	var pair_count: int = plan.limit
	for i in pair_count:
		var x := (i - (pair_count - 1) / 2.0) * 0.28
		var bead := Art.ellipsoid(self, _at(first + Vector2(x, 1.16), 0.09),
			Vector3(0.14, 0.09, 0.14), Art.material(READY, true, true))
		beats.append(bead)
	echo = Node3D.new()
	echo.name = "CeremonyEcho"
	add_child(echo)
	var mist := Art.material(Color(0.39, 0.77, 0.78, 0.46), false, true)
	var edge := Art.material(Color(0.37, 0.62, 0.69, 0.74), false, true)
	Art.cloth(echo, Vector3(0, 1.29, 0), 0.39, 0.53, 1.13, mist)
	Art.ellipsoid(echo, Vector3(0, 1.54, 0), Vector3(0.46, 0.53, 0.43), mist)
	Art.ring(echo, Vector3(0, 0.048, 0), 0.89, 0.028, edge)
	make_label(echo, "残影", Vector3(0, 1.96, 0), SHADE)
	refresh()

func refresh() -> void:
	var shade: int = board.shadow()
	var available: Array = board.available()
	var active: bool = not board.attempt_complete() and board.remaining() > 0
	for i in plates.size():
		var color := SHADE if i == shade else (READY if active and i in available else BRONZE)
		plates[i].set_imprint_color(color, i == shade or (active and i in available))
	for i in beats.size():
		beats[i].visible = i < board.remaining()
	echo.visible = shade >= 0
	if shade >= 0: echo.position = _at(board.plan.points[shade], 0.055)

func _lay_inlay(first: Vector2, second: Vector2) -> void:
	var delta := second - first
	var line := Art.box(self, _at((first + second) * 0.5, 0.037),
		Vector3(delta.length(), 0.026, 0.105), rail_material)
	line.rotation.y = -atan2(delta.y, delta.x)

static func _at(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)

static func make_label(parent: Node3D, caption: String, at: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.font = LABEL_FONT
	label.font_size = 39
	label.outline_size = 9
	label.pixel_size = 0.008
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
