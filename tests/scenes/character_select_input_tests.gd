extends SceneTree
## 角色确认与左右切换互不抢键，切换按钮上移且不覆盖人物预览区。
const PROFILE = preload("res://scripts/integration/player_profile.gd")
var failures := 0

func _initialize() -> void:
	PROFILE.override_path = "user://character-select-input.cfg"
	PROFILE.ensure_loaded()
	PROFILE.unlocked = ["knight", "lan", "iron", "astra"]
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func frames(n := 6) -> void:
	for i in n: await process_frame

func run() -> void:
	var selector := preload("res://scenes/ui/character_select.tscn").instantiate()
	root.size = Vector2i(1280,720)
	root.add_child(selector)
	selector.show_selection("knight")
	selector._layout_page()
	await frames()
	check(selector.size.is_equal_approx(root.get_visible_rect().size), "角色选择页自动铺满测试窗口")

	for button: Button in [selector.get_node("%PreviousButton"), selector.get_node("%NextButton"),
			selector.get_node("%ConfirmButton"), selector.get_node("%UnlockButton"), selector.get_node("%BackButton")]:
		check(button.focus_neighbor_left == ^"." and button.focus_neighbor_right == ^".", "左右方向不移动按钮焦点：" + button.name)

	var confirm: Button = selector.get_node("%ConfirmButton")
	confirm.grab_focus()
	var before: String = selector.get_selected_id()
	var action := InputEventAction.new()
	action.action = "ui_right"
	action.pressed = true
	root.push_input(action, true)
	await frames(2)
	check(selector.get_selected_id() != before, "右方向键切换角色")
	check(root.gui_get_focus_owner() == confirm, "切换角色不把确认焦点移走")

	var preview_bottom: float = selector.get_node("Preview").position.y + selector.get_node("Preview").size.y
	var action_label: Control = selector.get_node("%ActionLabel")
	var navigation: Control = selector.get_node("%Navigation")
	var confirm_top: float = confirm.position.y
	check(navigation.position.y > action_label.position.y + action_label.size.y - 1.0, "切换按钮在动作说明下方")
	check(navigation.position.y + navigation.size.y < confirm_top, "切换按钮不与确认按钮重叠")
	check(navigation.position.y > preview_bottom, "切换按钮在人物预览区下方，不遮挡人物")

	selector.queue_free()
	if FileAccess.file_exists(PROFILE.override_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE.override_path))
	print("CHARACTER_SELECT_INPUT: ", failures, " failures")
	quit(1 if failures else 0)
