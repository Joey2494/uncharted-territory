extends RefCounted
## 倒塌帷架挡住抽光，在两条错开的影道间留出横向避险带。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const WARNING_TIME := 1.05
const SWEEP_TIME := 1.45
const CYCLE := 4.2
const SHELTER_HALF_WIDTH := 1.1
const SWEEP_HALF_DEPTH := 0.55
const SOUTH_SHADE := 20.0
const NORTH_SHADE := 15.0
const SHELTER_NORTH := 2.85
const SHELTER_SOUTH := 4.55

var area: Rect2
var clock := 0.0
var pulse_hit := false
var active := false
var _warning: MeshInstance3D
var _sweep: MeshInstance3D
var _shadows: Array[MeshInstance3D] = []

func build(parent: Node3D, bounds: Rect2) -> void:
	area = bounds
	var center := bounds.get_center()
	for spec in [Vector2(NORTH_SHADE, bounds.position.y + 0.6), Vector2(SOUTH_SHADE, bounds.end.y - 0.3)]:
		# 北帷跨过通往传灯前室的门洞，两端都落到廊壁上。只画吊架，不占通道。
		var rail := Layout.block(parent, Vector3(17.5, 3.05, spec.y), Vector3(11.6, 0.15, 0.2), Layout.BRASS)
		rail.name = "CurtainRailNorth" if spec.x == NORTH_SHADE else "CurtainRailSouth"
		for side in [-1, 1]:
			var x: float = side * 5.46
			var bronze := Color("694836")
			Layout.block(rail, Vector3(x, -1.06, 0), Vector3(.18, 2.26, .24), bronze)
			Layout.block(rail, Vector3(x, -1.94, 0), Vector3(.39, .36, .51), Layout.BRASS)
			var brace := Layout.block(rail, Vector3(x - side * .43, -.42, 0), Vector3(.11, 1.26, .16), bronze)
			brace.rotation.z = side * PI / 4
			Layout.block(rail, Vector3(x, 0, 0), Vector3(.32, .35, .34), Color("#dab77f"))
		for i in 5:
			Layout.block(parent, Vector3(spec.x + (i - 2) * 0.43, 2.63, spec.y + sin(i) * 0.09),
				Vector3(0.46, 0.78, 0.14), Color("#554552").lightened(i % 2 * 0.08))
	_warning = Layout.block(parent, Vector3(center.x, 0.06, center.y), Vector3(bounds.size.x, 0.012, bounds.size.y), Color(0.95, 0.31, 0.17, 0.3))
	_sweep = Layout.block(parent, Vector3(center.x, 0.09, bounds.position.y), Vector3(bounds.size.x, 0.018, SWEEP_HALF_DEPTH * 2.0), Color(1.0, 0.39, 0.13, 0.72), true)
	_add_shadow(parent, NORTH_SHADE, bounds.position.y, SHELTER_NORTH, SHELTER_HALF_WIDTH * 2.0)
	_add_shadow(parent, SOUTH_SHADE, SHELTER_SOUTH, bounds.end.y, SHELTER_HALF_WIDTH * 2.0)
	_add_shadow(parent, center.x, SHELTER_NORTH, SHELTER_SOUTH, bounds.size.x)
	_warning.hide()
	_sweep.hide()

func _add_shadow(parent: Node3D, x: float, north: float, south: float, width: float) -> void:
	var tint := Color("#315861")
	_shadows.append(Layout.block(parent, Vector3(x, 0.043, (north + south) * 0.5),
		Vector3(width, 0.018, south - north), tint))

func is_sheltered(point: Vector2) -> bool:
	if point.y >= SHELTER_NORTH and point.y <= SHELTER_SOUTH: return true
	var center := NORTH_SHADE if point.y < SHELTER_NORTH else SOUTH_SHADE
	return absf(point.x - center) <= SHELTER_HALF_WIDTH

func tick(delta: float, player: CharacterBody3D) -> void:
	for shadow in _shadows: shadow.visible = active
	_warning.hide()
	_sweep.hide()
	if not active:
		clock = 0.0
		pulse_hit = false
		return
	clock = fposmod(clock + delta, CYCLE)
	var windup := CYCLE - WARNING_TIME - SWEEP_TIME
	_warning.visible = clock >= windup and clock < windup + WARNING_TIME
	if clock < windup + WARNING_TIME:
		pulse_hit = false
		return
	_sweep.show()
	_sweep.position.z = area.position.y + (clock - windup - WARNING_TIME) / SWEEP_TIME * area.size.y
	var point := Vector2(player.position.x, player.position.z)
	if not pulse_hit and area.has_point(point) and absf(point.y - _sweep.position.z) <= SWEEP_HALF_DEPTH and not is_sheltered(point):
		pulse_hit = true
		player.take_direct_damage(2, _sweep.global_position, "crown_siphon", false)
