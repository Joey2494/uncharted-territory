extends "res://addons/ziyuan_level03/enemy.gd"
## 战役专用沙甲。与独立试炼共用模型、状态机、招式和死亡演出。
var washed := 0.0
var reminded := false

func take_damage(amount: int) -> bool:
	return super.take_damage(amount * 2 if washed > 0.0 else amount)

func _physics_process(delta: float) -> void:
	if is_instance_valid(_target) and _target.has_meta("arrival_protection"): return
	washed = maxf(0, washed - delta)
	# 工牌只减慢收招，保留判定帧、预警长度与技能伤害。
	if reminded and state == State.RECOVER:
		_remaining += minf(delta * 0.55, _remaining)
	super._physics_process(delta)
