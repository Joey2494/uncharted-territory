extends RefCounted
## 援兵跟随房间的封场与死亡登记。金币仍由原有领队掉落，避免额外的可刷奖励。
const Spawns = preload("res://scripts/rendering/frame_spawns.gd")
const GUARD = preload("res://scenes/enemies/guard_body.tscn")
const MODEL = preload("res://scenes/enemies/guard_model.tscn")
const Animator = preload("res://scenes/enemies/melee_enemy_animation.gd")
const SHOOTER = preload("res://scenes/enemies/ruin_sentinel.gd")
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Balance = preload("res://data/enemy_balance.gd")

static func place(parent: Node3D, id: String, point: Vector3, chapter: int, ranged := false) -> CharacterBody3D:
	var guard := GUARD.instantiate() as CharacterBody3D
	if ranged:
		guard.set_script(SHOOTER)
		guard.shot_recovery = 2.75
		guard.preferred_distance = 6.5
	guard.name = id
	guard.set_meta("chapter", chapter)
	guard.target_path = NodePath("../Player" if chapter == 1 else "../../Player")
	guard.max_hp = Motion.level_hp(Balance.ENEMIES.ruin_guard.hp, chapter)
	guard.gold_reward = 0
	guard.move_speed = 2.3
	guard.detection_range = 8.5 if chapter == 1 else 7.0
	guard.lose_range = 25
	guard.visible = chapter != 1
	guard.position = point
	parent.add_child(guard)
	Spawns.enqueue(guard, _mount.bind(guard, ranged))
	return guard

static func _mount(guard: CharacterBody3D, ranged: bool) -> void:
	if guard.is_dead():
		guard.queue_free()
		return
	var model := MODEL.instantiate() as Node3D
	if ranged: model.scale *= 0.91
	guard.get_node("Visuals").add_child(model)
	var animator := Animator.new()
	animator.name = "EnemyAnimation"
	animator.death_finished.connect(guard.queue_free)
	guard.add_child(animator)
