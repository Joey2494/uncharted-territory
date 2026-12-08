extends Node3D
## An isolated, playable enemy trial, not the unfinished fifth campaign map.
const Catalog = preload("catalog.gd")
const Art = preload("art.gd")
const Encounter = preload("encounter.gd")
const Lamp = preload("palace_lamp.gd")
const FONT = preload("res://scenes/ui/dungeon_font.tres")
var player: CharacterBody3D
var encounter: Node3D
var arena: Node3D
var camera: Camera3D
var lamps: Array[Node3D] = []
var selected := 0
var _generation := 0
var _pending := 0
var _claimed: Dictionary = {}
var _title: Label
var _stats: Label
var _dialogue: Label
var _hp: ProgressBar
var _energy: ProgressBar
var _boss_hp: ProgressBar
var _state: Label
var _selectors: Array[Button] = []
var _pause_button: Button
var _start_button: Button
var _next_button: Button
var _boss: Node3D
var _ended := false
var _dialogue_age := 0.0
var _capture := false
var _tabs: GridContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	arena = Node3D.new()
	arena.name = "Arena"
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)
	_build_arena()
	_build_ui()
	encounter = Encounter.new()
	encounter.name = "Encounter"
	arena.add_child(encounter)
	encounter.reward_requested.connect(_reward)
	encounter.dialogue_requested.connect(_say)
	encounter.encounter_cleared.connect(_clear)
	encounter.crown_shattered.connect(_crown_broken)
	var args := OS.get_cmdline_user_args()
	_capture = "--l5-gallery" in args
	if _capture:
		_show_gallery()
	else:
		load_trial(0)

func _build_arena() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("101714")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("d3dcce")
	settings.ambient_light_energy = 0.46
	environment.environment = settings
	arena.add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, -26, 0)
	key.light_color = Color("f5e1b4")
	key.light_energy = 0.85
	key.shadow_enabled = true
	arena.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-35, 155, 0)
	rim.light_color = Color("90c5bc")
	rim.light_energy = 0.32
	arena.add_child(rim)
	var stone := Art.material(Color("293d3b"))
	var gold := Art.material(Color("927847"), true)
	var bone := Art.material(Color("bebda7"))
	_solid(Vector3(0, -0.3, 0), Vector3(24, 0.6, 20), stone)
	var tiles := MultiMeshInstance3D.new()
	var tile := BoxMesh.new()
	tile.size = Vector3(0.97, 0.06, 0.97)
	tile.material = stone
	tiles.multimesh = MultiMesh.new()
	tiles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	tiles.multimesh.use_colors = true
	tiles.multimesh.mesh = tile
	tiles.multimesh.instance_count = 24 * 20
	for x in 24:
		for z in 20:
			var i := x * 20 + z
			tiles.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x - 11.5, 0.015, z - 9.5)))
			tiles.multimesh.set_instance_color(i, Color("c2d0cd") if (x + z) % 4 else Color("7c9f98"))
	arena.add_child(tiles)
	Art.box(arena, Vector3(0, 0.06, -2.5), Vector3(2.7, 0.035, 13), Art.material(Color("552c36")))
	for side in [-1, 1]:
		Art.box(arena, Vector3(side * 1.4, 0.09, -2.5), Vector3(0.035, 0.02, 13), gold)
		_solid(Vector3(side * 12.25, 0.8, 0), Vector3(0.5, 1.6, 21), stone)
	_solid(Vector3(0, 0.8, -10.25), Vector3(24, 1.6, 0.5), stone)
	_solid(Vector3(0, 0.5, 10.25), Vector3(24, 1, 0.5), stone)
	for x in [-8.0, 8.0]:
		for z in [-6.0, 3.0]:
			_solid(Vector3(x, 0.8, z), Vector3(1.05, 1.6, 1.05), bone)
			Art.box(arena, Vector3(x, 1.65, z), Vector3(1.24, 0.16, 1.24), gold)
	for x in [-10.0, -5.0, 5.0, 10.0]:
		Art.rod(arena, Vector3(x, 0, -9), Vector3(x + 0.1, 4.5, -9), 0.33, bone)
		Art.box(arena, Vector3(x, 4.5, -9), Vector3(0.9, 0.22, 0.9), gold)
	for x in [-5.0, 5.0]:
		var lamp := Lamp.new()
		arena.add_child(lamp)
		lamp.position = Vector3(x, 0, -1.0)
		lamps.append(lamp)
	camera = Camera3D.new()
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.5
	arena.add_child(camera)
	camera.position = Vector3(0, 19, 20)
	camera.look_at(Vector3(0, 0, -1))

func _solid(at: Vector3, size: Vector3, mat: Material) -> void:
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	arena.add_child(solid)
	solid.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	solid.add_child(collider)
	Art.box(solid, Vector3.ZERO, size, mat)

func _label(parent: Node, text: String, size := 16) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("e1e6d9"))
	parent.add_child(label)
	return label

func _bar(parent: Node, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(70, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var background := StyleBoxFlat.new()
	background.bg_color = Color("202e28")
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 34
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(callback)
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var top := VBoxContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_top = 14
	top.offset_right = -18
	top.add_theme_constant_override("separation", 6)
	var heading := HBoxContainer.new()
	top.add_child(heading)
	_title = _label(heading, "沉没王城", 20)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state = _label(heading, "待战", 15)
	var tabs := GridContainer.new()
	tabs.columns = 4
	_tabs = tabs
	tabs.add_theme_constant_override("separation", 4)
	top.add_child(tabs)
	var group := ButtonGroup.new()
	for i in 4:
		var button := _button(tabs, Catalog.ENEMIES[Catalog.IDS[i]].name, load_trial.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		_selectors.append(button)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	top.add_child(stats)
	_label(stats, "生命", 14)
	_hp = _bar(stats, Color("c85461"))
	_label(stats, "火种", 14)
	_energy = _bar(stats, Color("73bcae"))
	_stats = _label(top, "", 13)
	_boss_hp = _bar(top, Color("c39b57"))
	_boss_hp.hide()
	var footer := VBoxContainer.new()
	root.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 18
	footer.offset_right = -18
	footer.offset_top = -126
	footer.offset_bottom = -14
	_dialogue = _label(footer, "", 16)
	_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue.custom_minimum_size.y = 68
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	footer.add_child(actions)
	_start_button = _button(actions, "开始交战", _begin)
	_button(actions, "重新挑战", _retry)
	_pause_button = _button(actions, "暂停", _pause)
	_next_button = _button(actions, "下一场", _next)
	_next_button.hide()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_button(actions, "补火", _rekindle).tooltip_text = "重燃身旁的宫灯"
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	_tabs.columns = 2 if get_viewport().get_visible_rect().size.x < 560 else 4

func load_trial(index: int) -> void:
	get_tree().paused = false
	_pause_button.text = "暂停"
	selected = clampi(index, 0, 3)
	_generation += 1
	_ended = false
	_pending = 0
	_boss = null
	encounter.clear_encounter()
	if is_instance_valid(player):
		player.set_process_unhandled_input(false)
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.collision_layer = 0
		player.queue_free()
	player = preload("res://scenes/player/Player.tscn").instantiate()
	player.set_script(preload("lab_player.gd"))
	arena.add_child(player)
	player.position = Vector3(0, 0.05, 5)
	player.died.connect(_player_died)
	for lamp in lamps: lamp.rekindle()
	var id: String = Catalog.IDS[selected]
	var roster: Array = [{"id": id, "position": Vector3(0, 0.05, -4)}]
	if id == "headless_guard": roster = [{"id": id, "position": Vector3(-1, 0.05, -4)}, {"id": id, "position": Vector3(1, 0.05, -4)}]
	encounter.spawn_roster(player, roster, "l5:lab:%d" % _generation)
	_boss_hp.visible = id == "lightless_king"
	if id == "lightless_king":
		_boss = encounter.actors[0]
		# The trial already has a fixed boss bar; avoid overlapping it with a projected duplicate.
		var health := _boss.get_node("HealthLabel")
		health.set_process(false)
		health._bar.hide()
	_title.text = "沉没王城 · " + Catalog.ENEMIES[id].name
	for i in 4: _selectors[i].button_pressed = i == selected
	_state.text = "待战"
	_dialogue.text = ""
	_start_button.show()
	_next_button.hide()

func _begin() -> void:
	if _ended or _capture: return
	encounter.set_encounter_active(true)
	_state.text = "交战中"
	_start_button.hide()

func _retry() -> void:
	load_trial(selected)
	_begin()

func _next() -> void:
	if _ended and selected < 3: load_trial(selected + 1)

func _pause() -> void:
	get_tree().paused = not get_tree().paused
	_pause_button.text = "继续" if get_tree().paused else "暂停"

func _rekindle() -> void:
	if not is_instance_valid(player) or player.is_dead() or get_tree().paused: return
	for lamp in lamps:
		if player.global_position.distance_to(lamp.global_position) < 2.2:
			lamp.rekindle()

func _say(speaker: String, text: String) -> void:
	_dialogue.text = speaker + "：" + text
	_dialogue_age = 8.0

func _reward(id: String, coins: int) -> void:
	if _claimed.has(id): return
	_claimed[id] = true
	_pending += coins

func _clear() -> void:
	_ended = true
	_state.text = "冠碎" if selected == 3 else "已清理"
	_next_button.visible = selected < 3

func _crown_broken(_at: Vector3) -> void:
	for lamp in lamps: lamp.rekindle()
	# Stage only; the campaign host decides when to open the furnace route.

func _player_died() -> void:
	_ended = true
	encounter.set_encounter_active(false)
	_state.text = "火种未熄"
	_say("拾火者", "火种还记得你。回灯台，喘口气，再出发。")

func _process(delta: float) -> void:
	if not is_instance_valid(player): return
	_hp.max_value = player.max_hp
	_hp.value = player.hp
	_energy.max_value = player.max_energy
	_energy.value = player.energy
	_stats.text = "%d/%d  ·  %d 火烬" % [player.hp, player.max_hp, _pending]
	if is_instance_valid(_boss):
		_boss_hp.max_value = _boss.max_hp
		_boss_hp.value = _boss.hp
	if not get_tree().paused:
		_dialogue_age = maxf(0, _dialogue_age - delta)
		if _dialogue_age == 0 and not _ended: _dialogue.text = ""

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4: load_trial(event.keycode - KEY_1)
		elif event.keycode == KEY_F5: _retry()
		elif event.keycode == KEY_ESCAPE: _pause()
		elif event.keycode == KEY_ENTER: _begin()
	if event.is_action_pressed("interact"): _rekindle()

func _show_gallery() -> void:
	_title.text = "沉没王城 · 敌人造型"
	_state.text = "第五关"
	camera.position = Vector3(0, 8, 17)
	camera.size = 14.6
	camera.look_at(Vector3(0, 1.1, -2))
	for lamp in lamps: lamp.hide()
	for i in 4:
		var model := preload("visual.gd").new()
		model.name = "Gallery_" + Catalog.IDS[i]
		model.enemy_id = Catalog.IDS[i]
		arena.add_child(model)
		model.position = Vector3((i - 1.5) * 3.1, 0.07, -2)
		model.rotation.y = PI + 0.13
		model.pose(0, 0, 0, 0)
		var label := Label3D.new()
		label.name = "GalleryLabel_" + Catalog.IDS[i]
		label.font = FONT
		label.text = Catalog.ENEMIES[Catalog.IDS[i]].name
		label.font_size = 30
		label.pixel_size = 0.009
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		arena.add_child(label)
		label.position = Vector3((i - 1.5) * 3.1, 0.5, -0.3)
	_start_button.hide()
