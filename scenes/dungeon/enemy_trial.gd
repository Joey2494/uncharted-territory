extends Node3D
const InputKeys = preload("res://scripts/integration/game_controls.gd")
## F6 trial. Local kills unlock the viewer only until this scene is closed.
const Profile = preload("res://scripts/integration/player_profile.gd")
const FONT = preload("res://scenes/ui/dungeon_font.tres")
var arena: Node3D
var encounter: Node3D
var _catalog: Script
var _hints: Array
var _title: String
var _prefix: String
var _info: Label
var _player_spawn := Vector3(0, 0.05, 4.25)
var _panel_color := Color("16121af5")
var _accent := Color("975332")
var _text_color := Color("f9d9a8")
var _button_colors := [Color("3e3030"), Color("6b412c"), Color("993b20")]
var player: CharacterBody3D
var _party: Node3D
var actor: CharacterBody3D
var selected := 0
var known: Array[String] = []
var coins := 0
var _started := false
var _ended := false
var _was_paused := false
var _tabs: Array[Button] = []
var _action: Button
var _pause_button: Button
var _state: Label
var _line: Label
var _stats: Label
var _enemy_status: HBoxContainer
var _enemy_hp: ProgressBar
var _enemy_value: Label
var _codex := preload("res://scenes/ui/EnemyCodex.tscn").instantiate()
var _voice_time := 0.0

func _ready() -> void:
	Profile.ensure_loaded()
	known = Profile.discovered_enemies.duplicate()
	process_mode = PROCESS_MODE_ALWAYS
	arena.process_mode = PROCESS_MODE_PAUSABLE
	add_child(arena)
	arena.add_child(encounter)
	encounter.dialogue_requested.connect(_say)
	encounter.reward_requested.connect(func(_id: String, amount: int): coins += amount)
	encounter.encounter_cleared.connect(_won)
	_build_ui()
	load_trial(0)

func _panel(parent: Control, top: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = _panel_color
	style.border_color = _accent
	style.border_width_bottom = 2 if top else 0
	style.border_width_top = 0 if top else 2
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_END if top else Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	panel.add_child(box)
	return box

func _label(parent: Control, title: String, size: int) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", _text_color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _button(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 33
	button.pressed.connect(callback)
	var states := ["normal", "hover", "pressed"]
	for i in states.size():
		var style := StyleBoxFlat.new()
		style.bg_color = _button_colors[i]
		style.set_corner_radius_all(4)
		button.add_theme_stylebox_override(states[i], style)
	parent.add_child(button)
	return button

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var hud := Control.new()
	layer.add_child(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.theme = Theme.new()
	hud.theme.default_font = FONT
	hud.theme.default_font_size = 16
	var top := _panel(hud, true)
	var row := HBoxContainer.new()
	top.add_child(row)
	_label(row, _title + "  /  敌人试炼", 19)
	_state = _label(row, "", 17)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tabs := HBoxContainer.new()
	top.add_child(tabs)
	var group := ButtonGroup.new()
	for i in _catalog.IDS.size():
		var tab := _button(tabs, "%d   %s" % [i + 1, _catalog.ENEMIES[_catalog.IDS[i]].name], load_trial.bind(i))
		tab.toggle_mode = true
		tab.button_group = group
		_tabs.append(tab)
	var status := HBoxContainer.new()
	top.add_child(status)
	_stats = _label(status, "", 15)
	_stats.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status.add_theme_constant_override("separation", 24)
	_enemy_status = HBoxContainer.new()
	_enemy_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_status.add_theme_constant_override("separation", 10)
	status.add_child(_enemy_status)
	_enemy_value = _label(_enemy_status, "", 15)
	_enemy_value.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_enemy_hp = ProgressBar.new()
	_enemy_hp.show_percentage = false
	_enemy_hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enemy_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_enemy_hp.custom_minimum_size = Vector2(110, 14)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("381f25")
	track.border_color = Color("bd8756")
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("ed5140")
	fill.set_corner_radius_all(3)
	_enemy_hp.add_theme_stylebox_override("background", track)
	_enemy_hp.add_theme_stylebox_override("fill", fill)
	_enemy_status.add_child(_enemy_hp)
	var bottom := _panel(hud, false)
	_info = _label(bottom, "", 15)
	_info.hide()
	_line = _label(bottom, "", 17)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	bottom.add_child(actions)
	_action = _button(actions, "开始交战", _advance)
	_button(actions, "重试  F5", _retry)
	_button(actions, "图鉴  B", _library)
	_pause_button = _button(actions, "暂停  Esc", _pause)
	layer.add_child(_codex)
	_codex.back_requested.connect(func():
		_codex.hide()
		get_tree().paused = _was_paused)

func load_trial(index: int) -> void:
	get_tree().paused = false
	_pause_button.text = "暂停  Esc"
	selected = clampi(index, 0, _catalog.IDS.size() - 1)
	_tabs[selected].button_pressed = true
	_started = false
	_ended = false
	_voice_time = 0
	coins = 0
	# The player spawns bolts and fields as siblings. Dispose of the entire trial's effects.
	if is_instance_valid(_party):
		_party.process_mode = PROCESS_MODE_DISABLED
		player.collision_layer = 0
		_party.queue_free()
	_party = Node3D.new()
	arena.add_child(_party)
	player = preload("res://scenes/player/Player.tscn").instantiate()
	player.set_script(preload("res://addons/ziyuan_level05/lab_player.gd"))
	player.position = _player_spawn
	_party.add_child(player)
	player.died.connect(_lost)
	var id: String = _catalog.IDS[selected]
	encounter.spawn_roster(player, [{"id":id, "position":Vector3(0, 0.05, -3.0)}], _prefix + id)
	actor = encounter.actors[0]
	arena.focus_height = 1.95 if actor.is_boss() else 0.9
	actor.hp_changed.connect(_update_enemy_hp)
	_update_enemy_hp(actor.hp, actor.max_hp)
	actor.state_changed.connect(func(title: String): _state.text = title)
	actor.attack_resolved.connect(func(_id: String, _move: String): _state.text = "收招")
	_action.text = "开战  Enter"
	_action.show()
	_state.text = "待战"
	_line.text = _hints[selected] + "    %s 移动  ·  %s 攻击  ·  %s 闪避  ·  %s 技能" % [InputKeys.caps("W A S D"),InputKeys.key("attack"),InputKeys.key("dodge"),InputKeys.key("character_skill")]
	arena.follow(player.position, actor.position)

func _update_enemy_hp(current: int, maximum: int) -> void:
	_enemy_status.visible = current > 0
	_enemy_value.text = "%s  %d / %d" % [actor.definition.name, current, maximum]
	_enemy_hp.max_value = maximum
	_enemy_hp.value = current

func _advance() -> void:
	if get_tree().paused: return
	if _ended:
		load_trial((selected + 1) % 4 if coins > 0 else selected)
		return
	if _started: return
	_started = true
	_action.hide()
	_state.text = "交战中"
	encounter.set_encounter_active(true)

func _retry() -> void:
	load_trial(selected)
	_advance()

func _pause() -> void:
	get_tree().paused = not get_tree().paused
	_pause_button.text = "继续  Esc" if get_tree().paused else "暂停  Esc"

func _library() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	var id: String = _catalog.IDS[selected]
	_codex.present(known, id, false, {})
	_codex.select_enemy.call_deferred(id)

func _say(speaker: String, line: String) -> void:
	_line.text = speaker + "「" + line + "」"
	_voice_time = 4.0

func _won() -> void:
	_ended = true
	_state.text = "已击败"
	_action.text = "下一场  Enter" if selected != 3 else "首场  Enter"
	_action.show()
	if actor.enemy_id not in known: known.append(actor.enemy_id)
	if actor.is_boss():
		_finish_boss()
	else:
		_line.text = "击败%s  ·  试炼金币 +%d  ·  按 B 查看图鉴" % [actor.definition.name, coins]

func _finish_boss() -> void: pass
func _after_boss_line() -> void: pass

func _lost() -> void:
	_ended = true
	encounter.set_encounter_active(false)
	_state.text = "挑战失败"
	_action.text = "返回待战"
	_action.show()
	_line.text = _hints[selected]

func _process(delta: float) -> void:
	if get_tree().paused or not is_instance_valid(player): return
	var focus := actor.position if is_instance_valid(actor) else player.position
	arena.follow(player.position, focus)
	_stats.text = "生命 %d / %d     火种 %d / %d     试炼金币 %d" % [player.hp, player.max_hp, player.energy, player.max_energy, coins]
	if not _ended and _started and actor.phase == actor.Phase.IDLE: _state.text = "交战中"
	if _voice_time <= 0: return
	_voice_time -= delta
	if _voice_time <= 0 and not _ended:
		_line.text = _hints[selected]
	elif _voice_time <= 0 and coins > 0 and selected == 3:
		_after_boss_line()

# Reserve the four trial tabs before ItemInventory handles 4 as a potion shortcut.
func _input(event: InputEvent) -> void:
	if _codex.visible or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
		get_viewport().set_input_as_handled()
		load_trial(event.keycode - KEY_1)

func _unhandled_input(event: InputEvent) -> void:
	if _codex.visible or not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_ENTER: _advance()
		KEY_F5: _retry()
		KEY_ESCAPE: _pause()
		KEY_B: _library()
