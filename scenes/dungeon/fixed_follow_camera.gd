extends "res://scenes/dungeon/follow_camera.gd"
## 平面地牢的固定透视镜头。角色的实际水平速度决定向前预留的视野。

const LOOK_AHEAD_SECONDS := 0.19
const MAX_LOOK_AHEAD := 1.0
const LEAD_RESPONSE := 6.5
const MAX_FOCUS_OFFSET := 1.6
const EXPLORE_FOV := 60.0
const EXPLORE_TANGENT := tan(deg_to_rad(EXPLORE_FOV) * 0.5)
const LENS_RESPONSE := 3.5
const LENS_RELEASE_DELAY := 0.34
const SCREEN_EDGES := Rect2(0.025, 0.025, 0.95, 0.95)

var _smoothed_lead := Vector3.ZERO
var _lens_target := EXPLORE_FOV
var _lens_release := 0.0
var _combat_bias := Vector3.ZERO

# 四关使用同一组镜头参数，沿用折流廊的近景。
func _init() -> void:
	follow_speed = 10.0
	pitch_degrees = 55.0
	minimum_distance = 15.0
	fov = EXPLORE_FOV


func reset_follow() -> void:
	if not is_instance_valid(_target):
		return
	_view_basis = Basis(Vector3.RIGHT, -deg_to_rad(pitch_degrees))
	_distance = minimum_distance
	_smoothed_lead = Vector3.ZERO
	_focus = _player_anchor()
	fov = EXPLORE_FOV
	_lens_target = EXPLORE_FOV
	_lens_release = 0.0
	_combat_bias = Vector3.ZERO
	# 父场景完成初始化后，传送、重新开局也要在首次绘制前完成构图。
	if get_parent().is_node_ready():
		_frame_combat(_get_actors(), 1.0, 1.0, 0.0)
	_apply_view()


func set_safe_frame(frame: Rect2) -> void:
	_safe_frame = frame


func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var lead := Vector3.ZERO
	var body := _target as CharacterBody3D
	if body:
		var motion := body.get_real_velocity()
		lead = (Vector3(motion.x, 0.0, motion.z) * LOOK_AHEAD_SECONDS).limit_length(MAX_LOOK_AHEAD)
	# 只对前瞻单独缓动，短促折返或擦墙时的瞬时速度不会直接甩动画面。
	_smoothed_lead = _smoothed_lead.lerp(lead, 1.0 - exp(-LEAD_RESPONSE * delta))
	var actors := _get_actors()
	_frame_combat(actors, 1.0 - exp(-follow_speed * delta), 1.0 - exp(-LENS_RESPONSE * delta), delta)
	_apply_view()
	_update_labels(actors)
	_update_occluders(actors, delta)


func _frame_combat(actors: Array[Node3D], follow_weight: float, lens_weight: float, delta: float) -> void:
	var anchor := _player_anchor()
	var threats: Array[Node3D] = []
	for actor in actors:
		if actor == _target or not actor.can_process() or not actor.is_visible_in_tree():
			continue
		if actor.has_method("is_camera_threat") and actor.is_camera_threat():
			threats.append(actor)
		elif actor.has_method("is_encounter_active") and actor.is_encounter_active():
			threats.append(actor)
	var points := _actor_visibility_points(threats)
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var desired_focus := anchor + _smoothed_lead
	# 只在常规近景裁到攻击者时借出一小段构图空间。以原始近景计算，避免镜头左右找位。
	var bounds := _combat_bounds(points, desired_focus, aspect)
	var safe := _combat_frame()
	var overflow := (bounds.position - safe.position).min(Vector2.ZERO) + (bounds.end - safe.end).max(Vector2.ZERO)
	var half_height := minimum_distance * EXPLORE_TANGENT
	var bias := Vector3(overflow.x * aspect, 0.0, overflow.y / sin(deg_to_rad(pitch_degrees))) * (2.0 * half_height)
	if not threats.is_empty() or _lens_release <= delta:
		_combat_bias = bias.limit_length(1.0)
	var next_focus := _focus.lerp(desired_focus + _combat_bias, follow_weight)
	# 翻滚、传送或掉帧时也将角色限制在画面中央附近。
	_focus = anchor + (next_focus - anchor).limit_length(MAX_FOCUS_OFFSET)
	bounds = _combat_bounds(points, _focus, aspect)
	var desired_fov := _fit_fov(bounds, safe)
	# 目标擦过房间边界或短暂丢失仇恨时，保留刚借出的视野，避免立即收回又撑开。
	if desired_fov >= _lens_target:
		_lens_target = desired_fov
		_lens_release = LENS_RELEASE_DELAY
	else:
		_lens_release = maxf(0.0, _lens_release - delta)
		if is_zero_approx(_lens_release):
			_lens_target = desired_fov
	# 通常在屏内留白内平滑调整。攻击者刚出现或窗口突变时，当前帧至少要看得到出招。
	var edge_fov := _fit_fov(bounds, SCREEN_EDGES)
	fov = maxf(edge_fov, lerpf(fov, _lens_target, lens_weight))


## 取得攻击者在默认视场中的投影范围，与正在缓动的镜头视场无关。
func _combat_bounds(points: PackedVector3Array, focus: Vector3, aspect: float) -> Rect2:
	var centre := Vector2(0.5, 0.5)
	var bounds := Rect2(centre, Vector2.ZERO)
	var inverse := _view_basis.transposed()
	for point in points:
		var local := inverse * (point - focus)
		var depth := maxf(near, minimum_distance - local.z)
		var projected := centre + Vector2(local.x / aspect, -local.y) / (2.0 * depth * EXPLORE_TANGENT)
		bounds = bounds.expand(projected)
	return bounds


## 采用 HUD 留出的空间，并避免狭屏的边角面板把战斗构图挤成一道窄缝。
func _combat_frame() -> Rect2:
	var start := _safe_frame.position.clamp(Vector2(0.05, 0.08), Vector2(0.09, 0.25))
	var end := _safe_frame.end.clamp(Vector2(0.91, 0.75), Vector2(0.95, 0.92))
	return Rect2(start, end - start)


func _fit_fov(bounds: Rect2, frame: Rect2) -> float:
	var left := (0.5 - bounds.position.x) / (0.5 - frame.position.x)
	var right := (bounds.end.x - 0.5) / (frame.end.x - 0.5)
	var top := (0.5 - bounds.position.y) / (0.5 - frame.position.y)
	var bottom := (bounds.end.y - 0.5) / (frame.end.y - 0.5)
	var scale_needed := maxf(1.0, maxf(maxf(left, right), maxf(top, bottom)))
	return rad_to_deg(2.0 * atan(EXPLORE_TANGENT * scale_needed))


func _player_anchor() -> Vector3:
	# 房间共用关卡地面基准，碰撞体踏过地砖高差时相机不会升降。
	var anchor := _target.global_position
	anchor.y = (get_parent() as Node3D).global_position.y + 1.0
	return anchor


func _apply_view() -> void:
	global_basis = _view_basis
	global_position = _focus + _view_basis.z * _distance
