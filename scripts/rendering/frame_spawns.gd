extends RefCounted
## 为动态模型及特效保留同一个逐帧预算。生命、碰撞、房间登记仍同步完成。
const LIMIT := 3
static var _frame := -1
static var _used := 0
static var _waiting := false
static var _pending: Array[Dictionary] = []

static func enqueue(owner: Node, spawn: Callable) -> void:
	if not is_instance_valid(owner) or not owner.is_inside_tree(): return
	_pending.append({"owner_ref": weakref(owner), "build": spawn})
	_drain(owner.get_tree())

static func _drain(tree: SceneTree) -> void:
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_used = 0
	while _used < LIMIT and not _pending.is_empty():
		var entry: Dictionary = _pending.pop_front()
		var holder := entry.owner_ref.get_ref() as Node
		var build: Callable = entry.build
		if not is_instance_valid(holder) or holder.is_queued_for_deletion() or not holder.is_inside_tree() or not build.is_valid(): continue
		_used += 1
		build.call()
	if not _pending.is_empty() and not _waiting:
		_waiting = true
		tree.process_frame.connect(_next.bind(tree), CONNECT_ONE_SHOT)

static func _next(tree: SceneTree) -> void:
	_waiting = false
	_drain(tree)
