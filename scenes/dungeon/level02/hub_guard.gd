extends "res://scenes/enemies/MeleeEnemy.gd"
## 保留旧场景序列化字段。网格现在直接读取物理世界，兼容石头凸包和新添的障碍。
@export var cover_shapes: Array[NodePath] = []

func _chapter() -> int:
	return 2
