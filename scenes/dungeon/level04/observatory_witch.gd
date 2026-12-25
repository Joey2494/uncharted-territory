extends "res://addons/ziyuan_level04/witch.gd"
## 字远女巫保留所有招式；适配张宏伟的实体石岛绕行与半血让出扳杆路线。
var encounter: Node3D
var advancing := false
var advance_goal := Vector3.ZERO
var _advance_left := 0.0
var star_target := 0
var _cast_progress := 0.0
var _star_destination := Vector3.ZERO

## 试炼暗场独占施法，已落地的毒池和尖蓟近卫仍然有效。
func aim_starlight(cell: int, destination: Vector3, progress: float) -> void:
	if star_target == 0 and state in [State.WINDUP,State.STRIKE]:
		_clear_warning()
		attack_resolved.emit(enemy_id,_mode)
		state = State.CHASE
	star_target = cell
	_star_destination = destination
	_cast_progress = progress

func end_starlight() -> void:
	star_target = 0

## 竖屏和方形窗口横向可视距离比射程短。先走近到玩家能看到法杖和轮廓，再起手。
func _can_cast_here() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return true
	var safe := Rect2(0.05,0.05,0.90,0.90)
	var viewport_size := get_viewport().get_visible_rect().size
	for point: Vector3 in [global_position+Vector3.LEFT,global_position+Vector3.RIGHT,global_position+Vector3.UP*2.7]:
		if not camera.is_position_in_frustum(point) or not safe.has_point(camera.unproject_position(point)/viewport_size):
			return false
	return true

func begin_attack(mode: int = -1) -> bool:
	return star_target == 0 and super.begin_attack(mode)

func start_dome_encounter() -> void:
	if not _battle:
		_battle = true
		battle_started.emit()

func announce_advance(goal: Vector3) -> void:
	advancing = true
	advance_goal = goal
	_advance_left = 6.5

func _walk_toward(goal: Vector3, delta: float, speed: float) -> void:
	var heading := goal-global_position
	heading.y = 0.0
	heading = heading.normalized()
	velocity.x = heading.x*speed
	velocity.z = heading.z*speed
	Motion.steer(self,goal,delta)
	if not heading.is_zero_approx(): _visual.rotation.y = atan2(-heading.x,-heading.z)

func _physics_process(delta: float) -> void:
	if is_instance_valid(_target) and _target.has_meta("arrival_protection"): return
	if star_target != 0 and not advancing and state not in [State.TRANSITION, State.RECOVER]:
		if not is_encounter_active() or not _live_target(): return
		velocity = Vector3.ZERO
		_slow = maxf(0,_slow-delta)
		_stance_cd = maxf(0,_stance_cd-delta)
		var heading := _star_destination - global_position
		_visual.rotation.y = atan2(-heading.x,-heading.z)
		_visual.pose(State.WINDUP if _cast_progress < 0.8 else State.STRIKE,_cast_progress,0.0,delta,0)
		return
	if not advancing:
		super._physics_process(delta)
		return
	if not is_encounter_active() or not _live_target(): return
	_advance_left -= delta
	var offset := advance_goal-global_position
	offset.y = 0.0
	if offset.length() < 0.8 or _advance_left <= 0.0:
		advancing = false
		return
	_walk_toward(advance_goal,delta,4.8)
	velocity.y = 0.0 if is_on_floor() else get_gravity().y*delta
	var heading := Vector3(velocity.x,0,velocity.z).normalized()
	move_and_slide()
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() == _target:
			var lateral := Vector3(-heading.z,0,heading.x)
			if (_target.global_position-global_position).dot(lateral) < 0: lateral = -lateral
			var step := (lateral+heading*0.4).normalized()*minf(0.20,delta*11)
			if _target.test_move(_target.global_transform,step): step = (-lateral+heading*0.6).normalized()*step.length()
			_target.move_and_collide(step)
			break
	_visual.pose(State.CHASE,0,Vector2(velocity.x,velocity.z).length(),delta,0)
