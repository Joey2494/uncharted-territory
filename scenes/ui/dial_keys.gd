extends RefCounted
## 只在当前机关接收输入，不占用行走、快捷栏或其他模态界面的按键。
const HELP := "← → 选位   ↑ ↓ 或 +/- 调整   数字键直输   Enter 确认"

static func read(event: InputEvent, numbers := true) -> int:
	if not event is InputEventKey or not event.pressed: return KEY_NONE
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return KEY_NONE
	var key: int = event.keycode if event.keycode else event.physical_keycode
	match key:
		KEY_UP, KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: return KEY_UP
		KEY_DOWN, KEY_MINUS, KEY_KP_SUBTRACT: return KEY_DOWN
		KEY_LEFT, KEY_RIGHT: return key
		KEY_ENTER, KEY_KP_ENTER: return KEY_ENTER
	if numbers:
		if key >= KEY_0 and key <= KEY_9: return key
		if key >= KEY_KP_0 and key <= KEY_KP_9: return KEY_0 + key - KEY_KP_0
	return KEY_NONE
