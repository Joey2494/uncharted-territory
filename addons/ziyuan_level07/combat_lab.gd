extends "res://scenes/dungeon/enemy_trial.gd"
const Keys = preload("res://scripts/integration/game_controls.gd")

const Catalog = preload("catalog.gd")
const HINTS := [
	"它抬起空白的脸时，横移避开撕咬。",
	"合翼时命中可救灯。它会侧飞反扑，等它转向后横移闪避。靠近暗灯按 E 重燃。",
	"影子被抽走时离开原位。两道弧光会在你刚才的位置相遇。",
	"用冰棱挡住星流。半血触发抢光，按 T 可直接练习二阶段。",
]
var _truce_line := 0

func _init() -> void:
	_catalog = Catalog
	_hints = HINTS
	_title = "夜之层"
	_player_spawn = Vector3(-1.65, 0.05, 4.0)
	_prefix = "l7:trial:"
	_panel_color = Color("080f21f7")
	_accent = Color("446286")
	_text_color = Color("ceebff")
	_button_colors = [Color("192745"),Color("2b476e"),Color("345f89")]
	arena = preload("arena.gd").new()
	encounter = preload("encounter.gd").new()

func load_trial(index: int) -> void:
	_truce_line = 0
	super.load_trial(index)
	_line.text = Keys.text(HINTS[selected])
	_info.show()
	_refresh_lamps()

func _unhandled_input(event: InputEvent) -> void:
	if not _codex.visible and not get_tree().paused and event is InputEventKey and event.pressed and not event.echo:
		if Keys.pressed(event,"interact") and _started and not _ended:
			if encounter.field.relight(): _say("拾火者","灯亮了。")
			return
		if event.keycode == KEY_T and selected == 3 and not _ended and actor.boss_phase == 1:
			if not _started: _advance()
			actor.take_damage(actor.hp - actor.max_hp / 2)
			return
	super._unhandled_input(event)

func _process(delta: float) -> void:
	super._process(delta)
	if not get_tree().paused and is_instance_valid(player): _refresh_lamps()

func _refresh_lamps() -> void:
	var field: Node = encounter.field
	if _started and not _ended and selected == 1 and actor._counter_left > 0:
		_state.text = "准备反扑"
	var status := PackedStringArray()
	for i in 3:
		status.append(["熄灭","亮","遮蔽"][field.states[i]])
	var message := "静夜安全   ·   WASD 移动    J 攻击    Space 闪避    L 技能"
	if _ended:
		message = "黑潮退去" if coins > 0 else "试炼结束"
	elif field.flooding or field.lit_count() < 3:
		if is_instance_valid(field.veil):
			message = "攻击南灯残影，再按 " + Keys.key("interact") + " 重燃"
		elif field.lit_count() < 3:
			message = "靠近熄灭的古灯按 " + Keys.key("interact") + " 重燃"
		else:
			message = "三灯齐明，黑潮退去，晦的外壳受到双倍伤害"
		if field.dangerous_at(player.global_position):
			message += "    ·    护火 %.1f 秒" % field.grace if field.grace > 0 else "    ·    伤夜侵蚀！"
		elif field.protected_at(player.global_position): message += "    ·    灯下安全"
	_info.text = "西灯 %s     东灯 %s     南灯 %s     /     %s" % [status[0],status[1],status[2],message]

func _finish_boss() -> void:
	_state.text = "停手 · 夜心开启"
	_truce_line = 0
	_play_line()

func _after_boss_line() -> void:
	_truce_line += 1
	if _truce_line < Catalog.DIALOGUE.truce.size(): _play_line()

func _play_line() -> void:
	var line: Array = Catalog.DIALOGUE.truce[_truce_line]
	_say(line[0],line[1])
	_voice_time = maxf(3.0, line[1].length() * 0.13)
