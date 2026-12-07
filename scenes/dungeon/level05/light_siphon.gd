extends RefCounted
## 闸板横移后，地面实时显示它挡下抽光的范围。预警用整片地面，伤害只随扫线结算。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const WARNING_TIME := 1.05
const SWEEP_TIME := 1.45
const CYCLE := 4.2
const SHELTER_HALF_WIDTH := 1.1
const SWEEP_HALF_DEPTH := 0.55

var area: Rect2
var target_x: float
var clock := 0.0
var pulse_hit := false
var active := false
var _shield: MeshInstance3D
var _warning: MeshInstance3D
var _sweep: MeshInstance3D
var _shadow: MeshInstance3D
var _stops: Vector2

func build(parent: Node3D, bounds: Rect2, lanes: Vector2) -> void:
	area = bounds
	_stops = lanes
	target_x = lanes.x
	var center := bounds.get_center()
	Layout.block(parent, Vector3(center.x, 0.027, bounds.position.y), Vector3(bounds.size.x, 0.025, 0.22), Color("#ce9358"))
	# 闸板悬在通道上方，下沿高过角色和投射物可通行的高度。
	Layout.block(parent, Vector3(center.x, 3.14, bounds.position.y), Vector3(bounds.size.x, 0.15, 0.24), Color("#7a715f"))
	_shield = Layout.block(parent, Vector3(target_x, 2.61, bounds.position.y), Vector3(2.2, 0.91, 0.28), Color("#3e646d"))
	_warning = Layout.block(parent, Vector3(center.x, 0.06, center.y), Vector3(bounds.size.x, 0.012, bounds.size.y), Color(0.95, 0.31, 0.17, 0.3))
	_sweep = Layout.block(parent, Vector3(center.x, 0.09, bounds.position.y), Vector3(bounds.size.x, 0.018, SWEEP_HALF_DEPTH * 2.0), Color(1.0, 0.39, 0.13, 0.72), true)
	_shadow = Layout.block(parent, Vector3(target_x, 0.102, center.y), Vector3(SHELTER_HALF_WIDTH * 2.0, 0.016, bounds.size.y), Color("#284959"), true)
	_warning.hide()
	_sweep.hide()

func switch_lane() -> void:
	target_x = _stops.y if is_equal_approx(target_x, _stops.x) else _stops.x

func is_sheltered(x: float) -> bool:
	return absf(x - _shield.position.x) <= SHELTER_HALF_WIDTH

func tick(delta: float, player: CharacterBody3D) -> void:
	_shield.position.x = move_toward(_shield.position.x, target_x, 10.0 * delta)
	_shadow.position.x = _shield.position.x
	_shadow.visible = active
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
	if not pulse_hit and area.has_point(point) and absf(point.y - _sweep.position.z) <= SWEEP_HALF_DEPTH and not is_sheltered(point.x):
		pulse_hit = true
		player.take_direct_damage(2, _sweep.global_position, "crown_siphon", false)
