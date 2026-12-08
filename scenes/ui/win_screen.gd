extends Control

signal restart_requested
signal main_menu_requested
signal level_select_requested
signal next_level_requested
signal settlement_retry_requested

@export_range(1, 99, 1) var completed_rooms: int = 3

@onready var restart_button: Button = %RestartButton
@onready var summary_label: Label = %SummaryLabel

var _run_result: Dictionary = {}
var _reveal: Tween
var _layout_pending := false
var offer_next_level := false
var _retry: Button
@onready var next_level_button: Button = %NextLevelButton


func _ready() -> void:
	var host := _run_host()
	if host != null:
		var items: Node = host.get_node("DungeonTest/Player/ItemInventory")
		_run_result["potions_remaining"] = items.potion_count
		_run_result["runes_remaining"] = items.rune_count
		%LevelSelectButton.pressed.connect(host.get_node("MenuNavigation").return_to_level_select)
		if host.can_descend_to_palace():
			offer_next_level = false
			%PalaceDescentButton.show()
			%PalaceDescentButton.pressed.connect(host.descend_to_palace)
		if host.level_id == 4 and host._story.has_evidence("lamp_lit"):
			%ReturnJournalButton.show()
			%ReturnJournalButton.pressed.connect(host._story.open_journal.bind("lamp_lit"))
			var backing := StyleBoxFlat.new()
			backing.bg_color = Color("#15140fcc")
			backing.content_margin_top = 5
			backing.content_margin_bottom = 5
			summary_label.add_theme_stylebox_override("normal", backing)
		host.get_node("VictoryPresentation").present()
		var next_level_message: String = host.get_next_level_block_reason()
		if not next_level_message.is_empty(): show_progress_message(next_level_message)
	next_level_button.visible = offer_next_level
	next_level_button.pressed.connect(func() -> void: next_level_requested.emit())
	theme = theme.duplicate(true)
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	%MainMenuButton.pressed.connect(func() -> void: main_menu_requested.emit())
	%LevelSelectButton.pressed.connect(func() -> void: level_select_requested.emit())
	visibility_changed.connect(_focus_action)
	resized.connect(_queue_layout)
	# Text wrapping updates minimum height after a width change.
	%SettlementLabel.minimum_size_changed.connect(_queue_layout)
	%ProgressLabel.minimum_size_changed.connect(_queue_layout)
	summary_label.minimum_size_changed.connect(_queue_layout)
	# 结算存档失败时出现的重试按钮；默认隐藏，由布局引擎放入按钮行。
	_retry = Button.new()
	_retry.text = "重试保存金币和道具"
	_retry.visible = false
	_retry.pressed.connect(func() -> void: settlement_retry_requested.emit())
	$Center/Card/Padding/Content.add_child(_retry)
	_build_rewards()
	_refresh_result()
	_queue_layout()
	_focus_action()
	_play_reveal()

func _run_host() -> Node:
	var node := get_parent()
	while node != null:
		if node.has_method("get_run_state"):
			return node
		node = node.get_parent()
	return null


func set_run_result(result: Dictionary) -> void:
	_run_result = result.duplicate(true)
	if is_node_ready():
		_refresh_result()


func show_progress_message(message: String) -> void:
	%ProgressLabel.text = message


func _refresh_result() -> void:
	var settlement_ok: bool = _run_result.get("settlement_ok", true)
	if is_instance_valid(_retry):
		_retry.visible = not settlement_ok and not _run_result.is_empty()
	%ResultDetails.visible = not _run_result.is_empty()
	%SettlementLabel.visible = not _run_result.is_empty()
	if _run_result.is_empty():
		summary_label.text = "本次探索已结束"
		_queue_layout()
		return
	summary_label.text = "%s%s · 成功离开地牢" % [_run_result.get("boss_name", "最终Boss"), "已击败" if _run_result.get("boss_defeated", false) else "战斗结束"]
	if _run_result.has("completion_summary"): summary_label.text = _run_result.completion_summary
	var seconds := floori(maxf(0.0, float(_run_result.get("elapsed_seconds", 0.0))))
	%TimeLabel.text = "通关用时：%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	%ExplorationLabel.text = "探索区域：%d/%d" % [_run_result.get("rooms_visited", 0), _run_result.get("rooms_total", completed_rooms)]
	%HealthLabel.text = "剩余生命：%d/%d" % [_run_result.get("player_hp", 0), _run_result.get("player_max_hp", 0)]
	%PuzzleLabel.text = "%s：%s" % [_run_result.get("puzzle_name", "岩芯勘验" if _run_result.get("level_id", 1) == 2 else "符文机关"), "已解开" if _run_result.get("puzzle_solved", false) else "未解开"]
	%RewardLabel.text = "%s：%s" % [_run_result.get("reward_name", "密室奖励"), "已领取" if _run_result.get("reward_claimed", false) else "未领取"]
	%SettlementLabel.text = ("通关已存入永久背包 · 共享金币 %d" % _run_result.get("wallet_balance", 0)) if settlement_ok else "金币和道具保存失败，请重试后再离开"
	if _run_result.get("practice_run", false):
		%SettlementLabel.text = "独立试玩已结束 · 本局金币和进度不计入战役"
	_queue_layout()


func _focus_action() -> void:
	if is_node_ready() and is_visible_in_tree():
		var target: Control = next_level_button if next_level_button.visible and not next_level_button.disabled else restart_button
		if %PalaceDescentButton.visible: target = %PalaceDescentButton
		if is_instance_valid(_retry) and _retry.visible:
			target = _retry
		target.grab_focus.call_deferred()


func _play_reveal() -> void:
	$Backdrop.modulate.a = 0.0
	$GoldGlow.modulate.a = 0.0
	%Card.self_modulate.a = 0.0
	_reveal = create_tween().set_parallel(true)
	_reveal.tween_property($Backdrop, "modulate:a", 1.0, 0.85)
	_reveal.tween_property($GoldGlow, "modulate:a", 1.0, 1.2).set_delay(0.2)
	_reveal.tween_property(%Card, "self_modulate:a", 1.0, 0.6).set_delay(0.3)
	var entries: Array[Control] = []
	for child in $Center/Card/Padding/Content.get_children():
		if child == %ResultDetails:
			for row in child.get_children():
				entries.append(row)
		else:
			entries.append(child)
	for i in range(entries.size()):
		entries[i].modulate.a = 0.0
		_reveal.tween_property(entries[i], "modulate:a", 1.0, 0.45).set_delay(0.30 + i * 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _build_rewards() -> void:
	%RewardsPanel.tooltip_text = "本局实际剩余补给；结算展示不会重复发放物品。"
	var definitions := [[preload("res://assets/ui/potion.svg"), "生命药剂", "potions_remaining"], [preload("res://assets/ui/attack_rune.svg"), "强化符文", "runes_remaining"]]
	for entry in definitions:
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.texture = entry[0]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.self_modulate = Color("c7ad70")
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		%RewardsRow.add_child(icon)
		var label := Label.new()
		label.text = "%s ×%d" % [entry[1], maxi(0, int(_run_result.get(entry[2], 0)))]
		label.add_theme_font_size_override("font_size", 14)
		%RewardsRow.add_child(label)


func _queue_layout() -> void:
	if _layout_pending:
		return
	_layout_pending = true
	_layout_result.call_deferred()


func _layout_result() -> void:
	_layout_pending = false
	var margin := 32.0
	var wide := size.x >= 1100.0
	var compact_journal: bool = %ReturnJournalButton.visible and size.x < 680
	%CompactVeil.visible = compact_journal
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons: Array[Button] = [%RestartButton, %LevelSelectButton, %MainMenuButton]
	if %ReturnJournalButton.visible:
		buttons.push_front(%ReturnJournalButton)
	if offer_next_level:
		buttons.push_front(next_level_button)
	if %PalaceDescentButton.visible:
		buttons.push_front(%PalaceDescentButton)
	if is_instance_valid(_retry) and _retry.visible:
		buttons.push_front(_retry)
	if compact_journal:
		_layout_compact_journal(buttons)
		return
	%TitleLabel.add_theme_font_size_override("font_size", 80 if wide else 62)
	_place(%Eyebrow, Vector2(0, size.y * 0.16), Vector2(size.x, 24))
	_place(%TitleLabel, Vector2(0, size.y * 0.19), Vector2(size.x, 100))
	var summary_width := minf(620, size.x - margin * 2) if %ReturnJournalButton.visible else size.x
	_place(%SummaryLabel, Vector2((size.x - summary_width) * 0.5, size.y * 0.19 + 106), Vector2(summary_width, 32))
	_place(%ResultDetails, Vector2(margin, size.y - 218), Vector2(380 if wide else 320, 80))
	_place(%RewardsPanel, Vector2(size.x - margin - 290, size.y - 218), Vector2(290, 72))
	_place(%ProgressLabel, Vector2(margin, size.y - 102), Vector2(size.x - margin * 2, 22))
	%Content.custom_minimum_size.y = 0.0
	var count := buttons.size()
	# Preserve each action's text width when the retry action joins a compact row.
	var row_width := 12.0 * (count - 1)
	for button in buttons:
		row_width += button.get_combined_minimum_size().x
	var extra := maxf(0.0, (size.x - margin * 2 - row_width) / count)
	var widths: Array[float] = []
	row_width = 12.0 * (count - 1)
	for button in buttons:
		var minimum := button.get_combined_minimum_size().x
		var width := maxf(minimum, minf(210, minimum + extra))
		widths.append(width)
		row_width += width
	var start_x := size.x - margin - row_width
	for i in range(count):
		_place(buttons[i], Vector2(start_x, size.y - 64), Vector2(widths[i], 42))
		start_x += widths[i] + 12
	_place(%SettlementLabel, Vector2(margin, size.y - 132), Vector2(size.x - margin * 2, 22))

# 拾火者手记加入操作行后，小窗把信息和操作纵向排列，并允许滚动整页。
func _layout_compact_journal(buttons: Array[Button]) -> void:
	var margin := 18.0
	var width := size.x - 16 - margin * 2
	var top := 12.0
	%TitleLabel.add_theme_font_size_override("font_size", 42)
	for pair in [[%Eyebrow, 22], [%TitleLabel, 60], [%SummaryLabel, 56], [%ResultDetails, 86],
			[%RewardsPanel, 57], [%SettlementLabel, 42], [%ProgressLabel, 44]]:
		var control: Control = pair[0]
		_place(control, Vector2(margin,top), Vector2(width,pair[1]))
		top += maxf(control.size.y, pair[1]) + 5
	var columns := 2 if width >= 340 else 1
	var column_width := (width - 8 * (columns - 1)) / columns
	for index in buttons.size():
		var at := Vector2(margin + (index % columns) * (column_width + 8), top + floorf(float(index)/columns) * 48)
		_place(buttons[index], at, Vector2(column_width, 42))
	%Content.custom_minimum_size.y = top + ceilf(float(buttons.size()) / columns) * 48 + 12

func _place(control: Control, at: Vector2, dimensions: Vector2) -> void:
	control.position = at
	control.size = dimensions
