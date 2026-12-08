extends CanvasLayer
## 玩家头顶红蓝圆角矩形条：白色边框、深色底槽，右侧显示实时数值。
const HP_COLOR := Color("ed3e38")
const ENERGY_COLOR := Color(0.22, 0.58, 0.94, 1.0)
const SMALL_BOSS_BODY_WIDTH := 1.2
const PLAYER_WIDTH_MULTIPLIER := 1.25
const BASE_HP_HEIGHT := 8.0
const BASE_ENERGY_HEIGHT := 8.0
const HEAD_HEIGHT := 2.35
const REFERENCE_DISTANCE := 18.0
var source: CharacterBody3D
var hp_bar: ProgressBar
var energy_bar: ProgressBar
var hp_text: Label
var energy_text: Label
var _font: Font = ThemeDB.fallback_font
var _hp_ratio := 1.0
var _energy_ratio := 1.0
var _active := false
var _finished := false

func bind(player: CharacterBody3D, run_host: Node = null) -> void:
	source = player
	layer = 20
	hp_bar = _bar(HP_COLOR)
	energy_bar = _bar(ENERGY_COLOR)
	add_child(hp_bar)
	add_child(energy_bar)
	hp_text = _value_label()
	energy_text = _value_label()
	add_child(hp_text)
	add_child(energy_text)
	player.hp_changed.connect(update_hp)
	player.energy_changed.connect(update_energy)
	player.died.connect(_on_died)
	player.revived.connect(_on_revived)
	player.run_failed.connect(_on_run_finished)
	player.tree_exiting.connect(_on_run_finished)
	if run_host != null:
		run_host.connect("run_started", _on_run_started)
		run_host.connect("run_finished", _on_run_finished)
		_active = run_host.get_run_state() == run_host.RunState.PLAYING
	else:
		_active = not player.is_dead()
	update_hp(player.hp, player.max_hp)
	update_energy(player.energy, player.max_energy)
	set_process(_active)
	if _active: _position_bars()

func _on_run_started() -> void:
	_finished = false
	_restore_live_values()

func _on_died() -> void:
	_active = false
	set_process(false)
	_hide_bars()

func _on_revived() -> void:
	if _finished: return
	_restore_live_values()

func _restore_live_values() -> void:
	if not is_instance_valid(source) or source.is_dead(): return
	update_hp(source.hp, source.max_hp)
	update_energy(source.energy, source.max_energy)
	_active = true
	set_process(true)
	_position_bars()

func _on_run_finished() -> void:
	_finished = true
	_on_died()

func _bar(tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.hide()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.value = 1.0
	# Rounded outer frame and inset fill share the same one-pixel white outline.
	var background := StyleBoxFlat.new()
	background.bg_color = Color("111519")
	background.border_color = Color.WHITE
	background.set_border_width_all(1)
	background.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = tint
	fill.set_corner_radius_all(3)
	bar.set("theme_override_styles/fill", fill)
	return bar

func _value_label() -> Label:
	var label := Label.new()
	label.hide()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _font)
	label.add_theme_color_override("font_color", Color("f5eddf"))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.03, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	return label

func update_hp(current: int, maximum: int) -> void:
	_hp_ratio = clampf(float(current) / maxf(1.0, float(maximum)), 0.0, 1.0)
	if hp_bar != null: hp_bar.value = _hp_ratio
	if hp_text != null: hp_text.text = "%d/%d" % [current, maximum]

func update_energy(current: float, maximum: float) -> void:
	_energy_ratio = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	if energy_bar != null: energy_bar.value = _energy_ratio
	if energy_text != null: energy_text.text = "%s/%s" % [_number(current), _number(maximum)]

func _number(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")

func _process(_delta: float) -> void:
	_position_bars()

func _position_bars() -> void:
	if not _active:
		return
	if hp_bar == null or energy_bar == null or not is_instance_valid(source):
		_hide_bars()
		return
	var camera := get_viewport().get_camera_3d()
	var head := source.global_position + Vector3.UP * HEAD_HEIGHT
	if camera == null or camera.is_position_behind(head):
		_hide_bars()
		return
	var distance := camera.global_position.distance_to(head)
	# Use the same world-to-screen sizing as small bosses, enlarged by 25%.
	var zoom := clampf(REFERENCE_DISTANCE / maxf(distance, 6.0), 0.90, 1.15)
	var right := camera.global_basis.x * SMALL_BOSS_BODY_WIDTH * 0.5
	var projected_width := camera.unproject_position(head + right).distance_to(camera.unproject_position(head - right))
	var width := clampf(projected_width, 40.0, 108.0) * PLAYER_WIDTH_MULTIPLIER
	var hp_height := BASE_HP_HEIGHT * zoom
	var energy_height := BASE_ENERGY_HEIGHT * zoom
	var font_size := clampi(roundi(11.0 * zoom), 10, 13)
	hp_text.add_theme_font_size_override("font_size", font_size)
	energy_text.add_theme_font_size_override("font_size", font_size)
	var row_height := maxf(16.0 * zoom, _font.get_height(font_size))
	var gap := 3.0 * zoom
	var text_gap := 5.0 * zoom
	var text_width := maxf(_font.get_string_size(hp_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
		_font.get_string_size(energy_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 2.0
	hp_bar.size = Vector2(width, hp_height)
	energy_bar.size = Vector2(width, energy_height)
	var anchor := camera.unproject_position(head)
	# Center the bars on the player's head; values sit independently to the right.
	var left := anchor.x - width * 0.5
	var top := anchor.y - row_height * 2.0 - gap - 6.0 * zoom
	hp_bar.position = Vector2(left, top + (row_height - hp_height) * 0.5)
	energy_bar.position = Vector2(left, top + row_height + gap + (row_height - energy_height) * 0.5)
	hp_text.size = Vector2(text_width, row_height)
	energy_text.size = Vector2(text_width, row_height)
	hp_text.position = Vector2(left + width + text_gap, top)
	energy_text.position = Vector2(left + width + text_gap, top + row_height + gap)
	hp_bar.show()
	energy_bar.show()
	hp_text.show()
	energy_text.show()

func _hide_bars() -> void:
	if hp_bar != null: hp_bar.hide()
	if energy_bar != null: energy_bar.hide()
	if hp_text != null: hp_text.hide()
	if energy_text != null: energy_text.hide()
