extends Node
## 模态空格先供 GUI 正常确认，再在闪避输入之前终止传播。
@onready var host: Node = get_parent()
var _space_held := false
var _consume_after_gui := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _is_space(event: InputEvent) -> bool:
	return event is InputEventKey and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE)

func _input(event: InputEvent) -> void:
	_consume_after_gui = false
	if not _is_space(event): return
	var modal: bool = get_tree().paused or host.get_run_state() != host.RunState.PLAYING
	# 上一模态可能提前吃掉松开；新的非重复按下始终属于新一轮输入。
	if not modal and event.pressed and not event.echo:
		_space_held = false
		return
	if not modal and not _space_held: return
	_consume_after_gui = true
	_space_held = event.pressed
	if not modal:
		# 按住空格时用鼠标/Esc 关窗，剩余重复/松开不能激活新的控件。
		get_viewport().set_input_as_handled()

func _shortcut_input(event: InputEvent) -> void:
	# GUI 回调可能已关闭面板并恢复战斗，仍按接收此事件时的归属处理。
	if _consume_after_gui and _is_space(event):
		get_viewport().set_input_as_handled()
