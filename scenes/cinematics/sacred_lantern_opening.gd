extends CanvasLayer

signal ready_to_enter_level

@onready var _reel: Control = %Reel
@onready var _fade: ColorRect = %Fade
@onready var _last_frame: TextureRect = %LastFrame
@onready var _skip_button: Button = %SkipPrologueButton
var _finishing := false

func _ready() -> void:
	_reel.finished.connect(_finish, CONNECT_ONE_SHOT)
	_reel.playback_started.connect(_skip_button.show, CONNECT_ONE_SHOT)
	_skip_button.pressed.connect(_finish)
	_skip_button.visible = _reel.is_processing()


func _input(event: InputEvent) -> void:
	# 播放画面拦住其余鼠标操作，让跳过按钮接收正常的点击事件。
	if _skip_button.visible and event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if _skip_button.visible and event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if code == KEY_ENTER or code == KEY_KP_ENTER:
			_finish()


func _finish() -> void:
	if _finishing:
		return
	_finishing = true
	_skip_button.hide()
	# 留下最后一帧，先释放序章的三维场景与视口，再启动第一关。
	_last_frame.texture = _reel.capture_frame()
	_fade.visible = _last_frame.texture != null
	remove_child(_reel)
	_reel.queue_free()
	var tree := get_tree()
	while is_instance_valid(_reel):
		await tree.process_frame
	reparent(tree.root)
	ready_to_enter_level.emit()
	if _fade.visible:
		await tree.process_frame
		await RenderingServer.frame_post_draw
		await create_tween().tween_property(_fade, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE).finished
	queue_free()
