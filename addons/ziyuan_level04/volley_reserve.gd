extends RefCounted
## 预备弹道的物理体和外观。每个施法者独立保管，所有施法者共享每渲染帧的创建额度。
const Bolt = preload("spore_projectile.gd")
const Hazard = preload("room_hazard.gd")
static var _frame := -1
static var _created := 0
var _ready := {}

static func claim() -> bool:
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_created = 0
	if _created >= 3: return false
	_created += 1
	return true

func _build(kind: String) -> Node3D:
	var node: Node3D = Bolt.new() if kind in ["needle","pulse"] else Hazard.new()
	node.prepare(kind)
	return node

func prepare(source: Node3D, kind: String, count: int) -> void:
	if not _ready.has(kind): _ready[kind] = []
	while _ready[kind].size() < count and claim():
		var node := _build(kind)
		node.hide()
		node.process_mode = Node.PROCESS_MODE_DISABLED
		source.add_child(node)
		_ready[kind].append(node)

func release(container: Node3D, kind: String) -> Node3D:
	var node: Node3D
	if _ready.has(kind) and not _ready[kind].is_empty():
		node = _ready[kind].pop_back()
		node.reparent(container,false)
		node.process_mode = Node.PROCESS_MODE_INHERIT
		node.show()
	else:
		# 单步调试或低帧率跨过整段前摇时也不能丢失伤害帧。
		node = _build(kind)
		container.add_child(node)
	return node
