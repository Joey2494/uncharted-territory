extends Node3D
## 第五关独立白盒。两侧各自可达王座，王冠和夜炉是联调用的场景接口。

signal crown_destroyed
signal exit_reached

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const Siphon = preload("res://scenes/dungeon/level05/light_siphon.gd")
const Guard = preload("res://scenes/enemies/RuinCrawler.tscn")
const Rewards = preload("res://data/reward_balance.gd")
const GOLD := Color("#efbb70")
const BLUE := Color("#6ebdce")
const TITLES := {
	&"A": "搜救碑", &"B": "引灯庭", &"C": "西仪仗厅", &"D": "王座前厅",
	&"E": "东抽光廊", &"F": "救援龛", &"G": "王座厅", &"H": "夜炉入口",
}
const STATIONS := {
	&"memorial": Vector2(0.0, 16.1),
	&"lamp": Vector2(0.0, 6.0),
	&"east_south": Vector2(13, 8.5),
	&"east_north": Vector2(13, -8.7),
	&"east_recess": Vector2(21, 3.7),
	&"cache": Vector2(21, 1.6),
	&"west_latch": Vector2(-14, -11),
	&"throne_lever": Vector2(-2.5, -23),
	&"crown": Vector2(-2.5, -31),
}
const ACTIONS := {
	&"memorial": "读搜救碑", &"lamp": "点亮引路灯",
	&"east_south": "移动挡光闸", &"east_north": "移动挡光闸",
	&"east_recess": "从救援龛换轨",
	&"west_latch": "从前厅拉开西闸",
	&"cache": "查看救援物资", &"throne_lever": "移动王座挡闸", &"crown": "拆下王冠",
}

@onready var player: CharacterBody3D = $Player
@onready var architecture: Node3D = $Architecture
@onready var text: Label = %Text

var lamp_lit := false
var cache_opened := false
var crown_broken := false
var finished := false
var guard: CharacterBody3D
var gallery := Siphon.new()
var throne := Siphon.new()
var _entry_gates: Array[StaticBody3D] = []
var _west_gate: StaticBody3D
var _exit_gate: StaticBody3D
var _lamp: MeshInstance3D
var _crown: MeshInstance3D
var _west_started := false
var _message := "白鸦  ·  先看搜救碑。点灯后两侧都能下到王座。"

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_readout)
	_fit_readout()
	Layout.build(architecture)
	var covers := [
		Layout.solid(architecture, Vector3(-18.0, 0.66, 0.5), Vector3(2.4, 1.32, 1.0), Layout.WALL),
		Layout.solid(architecture, Vector3(-14.7, 0.66, -2.2), Vector3(1.1, 1.32, 2.2), Layout.WALL),
		Layout.solid(architecture, Vector3(-18.0, 0.66, -4.1), Vector3(2.0, 1.32, 1.0), Layout.WALL),
	]
	for cover: StaticBody3D in covers:
		Layout.block(cover, Vector3(0, 0.68, 0), Vector3(cover.get_child(0).shape.size.x, 0.06, cover.get_child(0).shape.size.z), GOLD)
	for x in [-9, 9]:
		_entry_gates.append(Layout.solid(architecture, Vector3(x, 0.9, 8.5), Vector3(0.35, 1.8, 3.0), Layout.WALL))
	_west_gate = Layout.solid(architecture, Vector3(-14, 0.9, -8), Vector3(4.0, 1.8, 0.3), Layout.WALL)
	_exit_gate = Layout.solid(architecture, Vector3(-2.5, 0.9, -34), Vector3(5.0, 1.8, 0.34), Layout.WALL)
	gallery.build(architecture, Rect2(11.15, -7.4, 7.7, 14.7), Vector2(13, 17))
	throne.build(architecture, Rect2(-9.85, -32.4, 15.7, 8.0), Vector2(2.3, -2.5))
	# 南、北两半的落石分别占住不同轨道。龛内可以安全换轨，也能看准预警直接越过抽光。
	Layout.solid(architecture, Vector3(12.85, 0.65, 5.7), Vector3(2.65, 1.3, 1.2), Layout.WALL)
	Layout.solid(architecture, Vector3(17.15, 0.65, -4.9), Vector3(2.65, 1.3, 1.3), Layout.WALL)
	for id: StringName in STATIONS:
		var at: Vector2 = STATIONS[id]
		var tint := GOLD if id in [&"memorial", &"lamp", &"crown", &"cache"] else BLUE
		Layout.block(architecture, Vector3(at.x, 0.02, at.y), Vector3(1.0, 0.04, 0.8), tint)
	var monument := Layout.solid(architecture, Vector3(1.55, 0.75, 16.1), Vector3(0.7, 1.5, 1.5), Layout.WALL)
	Layout.block(monument, Vector3(-0.36, 0.32, 0), Vector3(0.05, 0.48, 0.9), GOLD)
	_sign("搜救碑", Vector3(1.55, 1.75, 16.1), GOLD)
	var box := Layout.solid(architecture, Vector3(22.3, 0.45, 1.0), Vector3(1.7, 0.9, 1.0), Color("#7c5e49"))
	Layout.block(box, Vector3(0, 0.47, 0), Vector3(1.72, 0.05, 1.02), GOLD)
	var lamp: Vector2 = STATIONS[&"lamp"]
	Layout.solid(architecture, Vector3(lamp.x + 1.65, 0.38, lamp.y), Vector3(0.75, 0.76, 0.75), Layout.WALL)
	_lamp = Layout.block(architecture, Vector3(lamp.x + 1.65, 1.01, lamp.y), Vector3(0.43, 0.5, 0.43), GOLD, true)
	_lamp.hide()
	Layout.solid(architecture, Vector3(-2.5, 0.84, -33.2), Vector3(2.0, 1.68, 1.0), Color("#4d394d"))
	# 拆王冠后，引向夜炉的管道依然发光，玩家能从现场读出下一步。
	Layout.block(architecture, Vector3(-3.7, 0.06, -35.3), Vector3(0.22, 0.1, 7.2), GOLD, true)
	_crown = Layout.block(architecture, Vector3(-2.5, 1.8, -32.6), Vector3(1.4, 0.65, 0.85), GOLD, true)
	_sign("← 西仪仗厅 · 借掩体迎敌", Vector3(-4.6, 0.2, 7.7), GOLD)
	_sign("东抽光廊 · 跟闸影前进 →", Vector3(4.7, 0.2, 7.7), BLUE)
	_sign("救援龛 →", Vector3(17, 0.2, 2.5), BLUE)
	_sign("落石处可从龛内换轨", Vector3(21.2, 1.3, 4.55), BLUE)
	_sign("王座 ↑", Vector3(-2.5, 0.2, -15), GOLD)

func _fit_readout() -> void:
	%Readout.offset_right = minf(544.0, get_viewport().get_visible_rect().size.x - 14.0)

func _physics_process(delta: float) -> void:
	if player.is_dead():
		text.text = "倒在沉没王城。按 F6 重试白盒。"
		return
	var room := room_at_player()
	if room == &"C" and player.position.z < 6.0 and not _west_started:
		_start_west_combat()
	gallery.active = lamp_lit and not crown_broken and room in [&"E", &"F"]
	throne.active = not crown_broken and room == &"G"
	gallery.tick(delta, player)
	throne.tick(delta, player)
	if room == &"H" and crown_broken and not finished:
		finished = true
		exit_reached.emit()
		_message = "王冠碎了，仍有光向下流。白鸦  ·  它在夜炉。"
	var action := _nearby_station()
	var instruction: String = "[E] " + ACTIONS[action] if action != &"" else "WASD 移动    J 攻击    空格 闪避"
	text.text = "第五关 · 沉没王城   %s   生命 %d/%d\n%s\n%s" % [
		TITLES.get(room, "通道"), player.hp, player.max_hp, instruction, _message,
	]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_F6 and event.is_pressed() and not event.is_echo():
		if get_tree().current_scene == self:
			get_tree().reload_current_scene()
		return
	if not event.is_action_pressed(&"interact") or event.is_echo() or player.is_dead():
		return
	var action := _nearby_station()
	if action == &"":
		return
	get_viewport().set_input_as_handled()
	match action:
		&"memorial":
			_message = "碑上刻着「地面未找到生还者」。白鸦  ·  没找到。咱们去下面找。"
		&"lamp":
			lamp_lit = true
			_lamp.show()
			for gate in _entry_gates: gate.queue_free()
			_message = "挡光闸能护住脚下的蓝带。可以沿东廊的闸影过去，也可以到西厅迎敌。"
		&"east_south", &"east_north", &"east_recess":
			gallery.switch_lane()
			_message = "蓝带随闸板一起移动。橙光扫过时，站在蓝带上。"
		&"cache":
			cache_opened = true
			Rewards.spawn(self, "l5_rescue_cache", {"gold": 8, "items": {Rewards.Items.HEALTH_POTION: 1}}, Vector3(22.3, 0.34, 2.8))
			_message = "救援物资已打开。带上药剂再走。"
		&"west_latch":
			_open_west_gate()
			_message = "已从前厅拉开西闸。可以回引灯庭，西厅里仍有守卫。"
		&"throne_lever":
			throne.switch_lane()
			_message = "把闸影移到王冠脚下，再进去拆掉它。"
		&"crown":
			if not throne.is_sheltered(player.position.x):
				_message = "冠根还在吸光。到南端把挡闸移到王冠这边。"
				return
			crown_broken = true
			_crown.hide()
			_exit_gate.queue_free()
			crown_destroyed.emit()
			_message = "无光之王  ·  我怕它报复，就先下了手。……光为什么还在往下流？"

func room_at_player() -> StringName:
	var point := Vector2i(floori(player.position.x), floori(player.position.z))
	for id: StringName in Layout.ROOMS:
		if Layout.ROOMS[id].has_point(point):
			return id
	return &""

func _nearby_station() -> StringName:
	var room := room_at_player()
	var point := Vector2(player.position.x, player.position.z)
	for id: StringName in STATIONS:
		var at: Vector2 = STATIONS[id]
		if not Layout.ROOMS.has(room) or not Layout.ROOMS[room].has_point(Vector2i(at.floor())):
			continue
		if point.distance_squared_to(at) > 1.0:
			continue
		if (id == &"lamp" and lamp_lit) or (id == &"cache" and cache_opened) or (id in [&"crown", &"throne_lever"] and crown_broken):
			continue
		if id == &"west_latch" and not is_instance_valid(_west_gate):
			continue
		return id
	return &""

func _open_west_gate() -> void:
	if is_instance_valid(_west_gate):
		_west_gate.queue_free()
		_west_gate = null

func _start_west_combat() -> void:
	_west_started = true
	guard = Guard.instantiate()
	guard.name = "WestGuard"
	guard.position = Vector3(-17.6, 0.05, -1.4)
	guard.max_hp = 5
	guard.detection_range = 10.0
	guard.died.connect(func() -> void:
		_open_west_gate()
		_message = "西厅通往王座的闸已开。留意前方夜炉的引管。"
	)
	add_child(guard)
	_message = "守卫醒了。利用断墙躲远射，清场后可从西端门到王座。"

func _sign(label: String, at: Vector3, color: Color) -> void:
	var sign := Label3D.new()
	sign.text = label
	sign.position = at
	sign.font = preload("res://scenes/ui/dungeon_font.tres")
	sign.font_size = 40
	sign.pixel_size = 0.011
	sign.modulate = color
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	architecture.add_child(sign)
