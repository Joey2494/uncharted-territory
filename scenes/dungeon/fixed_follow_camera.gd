extends "res://scenes/dungeon/follow_camera.gd"
## 平面地牢的固定透视镜头。角色的实际水平速度决定向前预留的视野。

const LOOK_AHEAD_SECONDS := 0.19
const MAX_LOOK_AHEAD := 1.0
const LEAD_RESPONSE := 6.5
const MAX_FOCUS_OFFSET := 1.6

var _smoothed_lead := Vector3.ZERO

# 四关使用同一组镜头参数，沿用折流廊的近景。
func _init() -> void:
	follow_speed = 10.0
	pitch_degrees = 55.0
	minimum_distance = 15.0
	fov = 60.0


func reset_follow() -> void:
	if not is_instance_valid(_target):
		return
	_view_basis = Basis(Vector3.RIGHT, -deg_to_rad(pitch_degrees))
	_distance = minimum_distance
	_smoothed_lead = Vector3.ZERO
	_focus = _player_anchor()
	_apply_view()


func set_safe_frame(frame: Rect2) -> void:
	# HUD 仍可查询无遮挡区域；开关首领栏和任务提示时画面保持稳定。
	_safe_frame = frame


func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var anchor := _player_anchor()
	var lead := Vector3.ZERO
	var body := _target as CharacterBody3D
	if body:
		var motion := body.get_real_velocity()
		lead = (Vector3(motion.x, 0.0, motion.z) * LOOK_AHEAD_SECONDS).limit_length(MAX_LOOK_AHEAD)
	# 只对前瞻单独缓动，短促折返或擦墙时的瞬时速度不会直接甩动画面。
	_smoothed_lead = _smoothed_lead.lerp(lead, 1.0 - exp(-LEAD_RESPONSE * delta))
	var next_focus := _focus.lerp(anchor + _smoothed_lead, 1.0 - exp(-follow_speed * delta))
	# 翻滚、传送或掉帧时也将角色限制在画面中央附近。
	_focus = anchor + (next_focus - anchor).limit_length(MAX_FOCUS_OFFSET)
	_apply_view()
	var actors := _get_actors()
	_update_labels(actors)
	_update_occluders(actors, delta)


func _player_anchor() -> Vector3:
	# 房间共用关卡地面基准，碰撞体踏过地砖高差时相机不会升降。
	var anchor := _target.global_position
	anchor.y = (get_parent() as Node3D).global_position.y + 1.0
	return anchor


func _apply_view() -> void:
	global_basis = _view_basis
	global_position = _focus + _view_basis.z * _distance
