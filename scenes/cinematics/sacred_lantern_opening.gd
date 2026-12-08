extends CanvasLayer

signal ready_to_enter_level

@onready var _reel: Control = %Reel
@onready var _fade: ColorRect = %Fade

func _ready() -> void:
	_reel.finished.connect(_finish, CONNECT_ONE_SHOT)


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _finish() -> void:
	_fade.color = Color.BLACK
	remove_child(_reel)
	_reel.queue_free()
	var tree := get_tree()
	while is_instance_valid(_reel):
		await tree.process_frame
	# Keep the closing veil alive while the original run scene replaces its menu.
	reparent(tree.root)
	ready_to_enter_level.emit()
	# Give the native HUD a frame to lay out before revealing it.
	await tree.process_frame
	await create_tween().tween_property(_fade, "color:a", 0.0, 0.55).finished
	queue_free()
