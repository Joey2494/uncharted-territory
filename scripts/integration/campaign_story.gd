extends Node
## 旁白只观察正式战役事件。机关、战斗和奖励各自决定通行条件。
const RECORDS := {
	1: ["守门簿", "守门队最后一笔写得很急：我们撤到内庭。闸边的信号灯还暗着。"],
	2: ["洞窟检修牌", "西口铜牌上刻着两条线。一条去档案室，一条去前厅，另一端都接在东侧的导能核心上。"],
	3: ["维修井日志", "“先别开闸。”这行字刻在井壁的旧水痕上。上一次泄压，水曾漫到这里。"],
	4: ["观测站交班簿", "三班都交了底片，校准柜却一直封着。最后一页只写了半句：交班时，我们也看见了……"],
}

var host: Node
var world: Node
var seen := {}
var signal_lamp: MeshInstance3D
var waterline: MeshInstance3D

func bind(run: Node) -> void:
	host = run
	world = host._dungeon
	match host.level_id:
		1:
			world.room_completed.connect(_castle_cleared)
			signal_lamp = _marker(world.get_node("Gates/CourtyardGate"), Vector3(2.57, 2.4, 0), Vector3(0.35, 0.65, 0.45), Color("534836"))
		2: world.relay_powered.connect(_relay_powered)
		3:
			world.pressure_released.connect(_pressure_released)
			var station := world.get_node("Stations/release")
			_marker(station, Vector3(0, 0.4, 0.46), Vector3(0.78, 0.51, 0.025), Color("544936"))
			_marker(station, Vector3(0, 0.58, 0.48), Vector3(0.67, 0.045, 0.02), Color("dec79b"))
			waterline = _marker(station, Vector3(0, 0.58, 0.50), Vector3(0.7, 0.07, 0.025), Color("56d6da"))
		4:
			world.puzzles.progress_changed.connect(_calibration_changed)
			world.room_changed.connect(_observatory_room_changed)

func begin() -> void:
	_say("arrival", RECORDS[host.level_id][1])

func _say(id: String, text: String) -> void:
	if seen.has(id) or host.get_run_state() != host.RunState.PLAYING: return
	seen[id] = true
	host._hud.show_item_message(text, 35, RECORDS[host.level_id][0])

func _castle_cleared(id: StringName) -> void:
	if id != &"l1_crossroads" or seen.has("courtyard"): return
	var material := signal_lamp.material_override as StandardMaterial3D
	material.albedo_color = Color("ffd975")
	material.emission_enabled = true
	material.emission = Color("ffbc4d")
	_say("courtyard", "中庭侧闸的灯亮了。守门队留下的路，从这扇门往里走。")

func _relay_powered() -> void:
	_say("relay", "西口的检修灯一盏盏亮了。前厅已经通电，折回去也能查一查档案室。")

func _pressure_released() -> void:
	if seen.has("pressure"): return
	waterline.create_tween().tween_property(waterline, "position:y", 0.21, 0.85)
	_say("pressure", "水位退到旧痕下面。井底传来闸链松动的声音，回中心闸庭看看。")

func _calibration_changed() -> void:
	if world.puzzles.calibrated:
		_say("calibration", "三班的星迹终于接成一条弧。沿着这条轨迹，观测员找到了主穹顶。")

func _observatory_room_changed(_room_name: String, _visited: int) -> void:
	if world.current_room == "J" and world.puzzles.film_claimed:
		_say("portrait", "离站窗里的合影终于齐了。原来空着的位置，留给了拉快门线的那个人。")

func _marker(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	var instance := MeshInstance3D.new()
	instance.mesh = block
	instance.material_override = material
	parent.add_child(instance)
	instance.position = at
	return instance
