extends Node3D
## 曝光盘、镜文和暗房共享本局状态。面板只发操作，世界中的读数与铭文取自同一份数据。
signal progress_changed
const Keys = preload("res://scripts/integration/game_controls.gd")
const PANEL := preload("res://scenes/dungeon/level04/observatory_bench.gd")
const PHOTO := preload("res://scenes/dungeon/level04/night_shift_plates.png")
const REWARD := "level04_starlight_register"
const Rewards := preload("res://data/reward_balance.gd")
const CHART_HINT := "星图边缘盖着夜班四人的印记。"
const GOLD := Color("#ffc76a")
const CYAN := Color("#84e9db")
const BRASS := Color("#8d7150")
const BLUE := Color("#253d4d")
const PHASES := ["晨", "午", "暮"]
const HANDOVERS := ["晨交午", "午交暮", "暮交晨"]
const STAR_CELLS := [[1, 2, 5, 8], [2, 4, 5, 9], [5, 6, 8, 9]]
const TRAIL := [2, 9, 8]
const MIRRORS := [Vector2(-1.8, 2.35), Vector2(-1.8, -2.6)]
const TABLET := Vector2(-1.8, 5.6)

var level
var layout
var story: Node
var calibrated := false
var ledger_open := false
var years := [0,0,0,0]
var _ledger_lid: Node3D
var restored_plan := false
var archive_delivered := false
const LI_NOTES := "下潜队最后的灯停在工坊检修井外。白鸦折回去三次，带回了一只空灯。第十二年到今天，再没有一盏灯从井下升起。"
const LEDGER := "第 1 年送粮　　第 12 年下潜队失联\n第 40 年重铺北矿轨　　第 99 年运入最后一批铁件"
const LEDGER_CLUE := "黎的批注「账上记的不是哪一年，是熬过的年头。从下潜队失联到今年（第 99 年），从重铺矿轨到今年，各等了多少年？」"
const MIRROR_FRAGMENT := "北星折向日出 →\n暮入于……，……复明"
const MIRROR_FULL := "北星折向日出 →\n暮入于夜，息而复明"
const ASTRA_LINE := "Astra：「原来工坊和观测站，守的是同一段黑夜。」"
var mirror_read := false
var mirror_claimed := false
var film_developed := false
var film_claimed := false
var exposure := 0
var comparison_powered := false
var dusk_aligned := false
var pinned: Array[int] = []
var layered := [false,false,false]
var layered_once := false
var _paper: Node3D
var reader_page := &"plate"
var paper_phase := 0
var handover := 0
var cabinet := preload("res://scenes/dungeon/level04/night_shift_cabinet.gd").new()
var registration_click := AudioStreamPlayer.new()
var calibrated_trail := Node3D.new()
var _table_lamp: MeshInstance3D
var digits := [0, 0, 0]
var hint_depth := 0
const FILM_ATTEMPT_LIMIT := 3
const INITIAL_PLATES := [1, 0, 0]
var film_attempts := FILM_ATTEMPT_LIMIT
var plates := INITIAL_PLATES.duplicate()
var previous_plates: Array = []
var plate_zoom := -1
var display := &""
var status := ""
var bench
var phase_displays: Array[Node3D] = []
var heads: Array[Node3D] = []
var tablet_label: Label3D
var chart: Node3D
var print_sprite: Sprite3D
var window_photo: Sprite3D
var hood: Node3D
var slide_knobs: Array[Node3D] = []

func setup(host: Node3D) -> void:
	level = host
	layout = host.layout
	_build_exposure()
	_build_ledger()
	_build_mirrors()
	_build_darkroom()
	bench = PANEL.new()
	bench.instrument = self
	bench.name = "InstrumentView"
	add_child(bench)

func _center(room: StringName) -> Vector3:
	return layout.room_center(room)

func _station(id: StringName, room: StringName, x: float, z: float, label: String) -> Node3D:
	return level.add_station(id, _center(room) + Vector3(x, 0, z), label)

func _build_ledger() -> void:
	var stand := _station(&"p_ledger", &"E", 6.65, 1.6, "白鸦的账本 · 旧镜室支线")
	layout.block(stand, Vector3(0,0.72,0), Vector3(1.36,0.38,0.74), BLUE)
	_ledger_lid = Node3D.new()
	stand.add_child(_ledger_lid)
	_ledger_lid.position = Vector3(0,0.92,-0.34)
	layout.block(_ledger_lid, Vector3(0,0,0.36),Vector3(1.4,0.11,0.76), BRASS)
	for side in [-1,1]:
		var page: MeshInstance3D = layout.block(_ledger_lid, Vector3(side*0.29,0.10,0.36),Vector3(0.56,0.04,0.58),Color("f2dda7"))
		page.rotation.z = 0.14 * side
		for i in 4:
			layout.block(page, Vector3(0,0.03,-0.17+i*0.10),Vector3(0.35,0.01,0.022), BRASS)
	for i in 4:
		layout.block(stand, Vector3((i-1.5)*0.25,0.72,0.38),Vector3(0.16,0.22,0.07),GOLD,true)
	layout.caption(stand, "白鸦账本", Vector3(0,1.35,0))

func _build_exposure() -> void:
	var dial := _station(&"p_dial", &"E", -2.5, 2.6, "转动曝光轮")
	_table_lamp = layout.block(dial,Vector3(0,0.58,-0.46),Vector3(1.3,0.12,0.18),CYAN,true)
	_table_lamp.hide()
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.56
	wheel.bottom_radius = 0.56
	wheel.height = 0.19
	var hub := MeshInstance3D.new()
	hub.mesh = wheel
	hub.material_override = layout.material(BRASS)
	dial.add_child(hub)
	hub.position.y = 0.81
	for i in 3:
		var grip: MeshInstance3D = layout.block(hub, Vector3(sin(i*TAU/3)*0.47, 0.12, cos(i*TAU/3)*0.47), Vector3(0.14, 0.18, 0.14), GOLD)
		grip.rotation.y = i * TAU/3
	# 墙片、手台和纸样按同一套九宫格冲孔。镜像时缺角随底片一起移动。
	registration_click.stream = preload("res://assets/audio/sfx/item_use_0-2s.wav")
	registration_click.pitch_scale = 1.45
	registration_click.volume_db = -12
	registration_click.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(registration_click)
	var locations := [Vector3(-5.5, 0.95, -3.1), Vector3(-0.3, 0.95, -5.3), Vector3(5.2, 0.95, -4.6)]
	for slot in 3:
		var phase := 2 - slot
		var board := Node3D.new()
		add_child(board)
		board.position = _center(&"E") + locations[slot]
		board.rotation.x = -0.42
		layout.block(board, Vector3.ZERO, Vector3(2.1, 1.14, 0.15), BLUE)
		var constellation := Node3D.new()
		board.add_child(constellation)
		layout.block(constellation, Vector3(-0.82, 0.44, 0.10), Vector3(0.16, 0.05, 0.04), CYAN, true)
		for cell in range(1, 10):
			var pos := wall_cell(cell)
			var lit: bool = cell in STAR_CELLS[phase]
			var bulb: MeshInstance3D = layout.block(constellation, pos, Vector3(0.11, 0.11, 0.05), GOLD if lit else BRASS, lit)
			if lit: bulb.rotation.z = PI / 4
		if phase == 2: constellation.scale.x = -1
		phase_displays.push_front(constellation)
		constellation.visible = phase == exposure
		layout.caption(board, PHASES[phase], Vector3(0, 0.84, 0))
	var safe := _station(&"p_safe", &"E", 2.7, -2, "校准密码柜")
	hood = layout.block(safe, Vector3(0, 0.96, 0), Vector3(1.22, 0.68, 0.8), BRASS)
	for i in 3:
		layout.block(hood, Vector3((i-1)*0.29, 0, 0.43), Vector3(0.17, 0.29, 0.06), GOLD)

	# 开柜后，柜顶的投影将三个交接点连成闭合轨迹。
	safe.add_child(calibrated_trail)
	calibrated_trail.position.y = 1.9
	calibrated_trail.hide()
	for i in TRAIL.size():
		var start := wall_cell(TRAIL[i])
		var end := wall_cell(TRAIL[(i + 1) % TRAIL.size()])
		layout.block(calibrated_trail, start, Vector3.ONE * 0.12, GOLD, true)
		var ray: MeshInstance3D = layout.block(calibrated_trail, (start + end) / 2, Vector3(start.distance_to(end), 0.035, 0.045), CYAN, true)
		ray.rotation.z = atan2(end.y - start.y, end.x - start.x)

func mirror_cell(cell: int) -> int:
	return cell + 2 - 2 * ((cell - 1) % 3)

func wall_cell(cell: int) -> Vector3:
	return Vector3(((cell - 1) % 3 - 1) * 0.43, (1 - floori((cell - 1) / 3.0)) * 0.29, 0.11)

func _build_mirrors() -> void:
	var center := _center(&"K")
	# 固定镜框只承担布景和反射，不注册为交互装置。
	for i in 2:
		var station := Node3D.new()
		add_child(station)
		station.position = center + Vector3(MIRRORS[i].x, 0, MIRRORS[i].y)
		var head := Node3D.new()
		station.add_child(head)
		head.position.y = 1.16
		head.rotation.y = -PI / 4.0 if i == 0 else PI / 4.0
		layout.block(head, Vector3.ZERO, Vector3(1.2, 0.85, 0.16), BRASS)
		layout.block(head, Vector3(0, 0, 0.1), Vector3(1.03, 0.65, 0.04), CYAN, true)
		heads.append(head)
	layout.solid(self, center + Vector3(TABLET.x, 0.8, TABLET.y), Vector3(2, 1.5, 0.22), BLUE)
	tablet_label = layout.caption(self, MIRROR_FRAGMENT, center + Vector3(TABLET.x, 1.72, TABLET.y))
	# 保留两座原有的实心侧柱和碰撞，去掉光路、铜罩和操纵部件。
	layout.solid(self, center + Vector3(-6.5, 1.15, 2.35), Vector3(0.55, 0.7, 0.6), BRASS)
	layout.solid(self, center + Vector3(6.1, 1.05, -2.6), Vector3(0.64, 0.85, 0.9), BRASS)
	var slot := Node3D.new()
	add_child(slot)
	slot.position = center + Vector3(TABLET.x, 0, TABLET.y-0.45)
	layout.block(slot,Vector3(0,0.66,0.21),Vector3(1.62,0.11,0.36),BRASS)
	_paper = layout.block(slot,Vector3(0,0.72,0.22),Vector3(1.32,0.017,0.30),Color("#f0d6a0"))
	for i in 6:
		layout.block(_paper, Vector3(-0.52+i*0.20,0.014,0),Vector3(0.074,0.01,0.16),BLUE)
	_paper.hide()
	var rack := _station(&"p_chart", &"K", 4.4, 2.9, "观测星图架")
	chart = Node3D.new()
	rack.add_child(chart)
	chart.position.y = 0.91
	layout.block(chart, Vector3.ZERO, Vector3(1.5, 0.09, 0.94), BLUE)
	var seals := [GOLD, CYAN, Color("#d48e85"), Color("#bb9ce1")]
	for i in 4:
		layout.block(chart, Vector3((i-1.5)*0.29, 0.07, 0.28), Vector3(0.19, 0.06, 0.19), seals[i], true)
	for cell: int in STAR_CELLS[0]:
		var p := wall_cell(cell)
		layout.block(chart, Vector3(p.x, 0.07, -p.y-0.15), Vector3(0.09, 0.03, 0.09), GOLD, true)
	chart.hide()

func _framed_photo(parent: Node3D, offset: Vector3, frame: int, width: float) -> Sprite3D:
	var picture := Sprite3D.new()
	picture.texture = PHOTO
	picture.hframes = 4
	picture.frame = frame
	picture.pixel_size = width / (PHOTO.get_width()/4.0)
	picture.position = offset + Vector3(0, 0, 0.09)
	picture.rotation.x = -0.38
	picture.shaded = false
	parent.add_child(picture)
	var frame_mesh: MeshInstance3D = layout.block(parent, offset, Vector3(width+0.16, width*206/440+0.16, 0.09), BRASS)
	frame_mesh.rotation.x = picture.rotation.x
	return picture

func _build_darkroom() -> void:
	var entry := _station(&"p_photo", &"A", -3.3, -2, "查看值班合影")
	_framed_photo(entry, Vector3(0, 1.34, 0), 0, 2.25)
	for i in 4:
		layout.block(entry, Vector3((i-1.5)*0.36, 0.76, 0.28), Vector3(0.21, 0.26, 0.06), [GOLD, CYAN, Color("#d48e85"), Color("#bb9ce1")][i])
	var box := _station(&"p_lightbox", &"L", 0.4, 0.6, "操作冲洗灯台")
	layout.block(box, Vector3(0, 0.76, 0), Vector3(2.1, 0.18, 1.2), Color("#a5786e"))
	for i in 3:
		layout.block(box, Vector3(0, 0.87, (i-1)*0.32), Vector3(1.62, 0.04, 0.07), BLUE)
		slide_knobs.append(layout.block(box, Vector3((plates[i]-1)*0.64, 0.93, (i-1)*0.32), Vector3(0.21, 0.11, 0.15), GOLD))
	for i in 3:
		var pos := _center(&"L") + Vector3((i-1)*3.35, 1.23, -4.5)
		_framed_photo(self, pos, i, 2.76)
		layout.caption(self, ["欠曝片", "长曝片", "侧光片"][i], pos + Vector3(0, 0.97, 0))
	var reprint := _station(&"p_negative", &"L", -4.2, -1.6, "翻看显影档案")
	_framed_photo(reprint, Vector3(0, 1.22, 0), 0, 1.68)
	var tray := _station(&"p_print", &"L", 4, 1.6, "从显影盘取成片")
	print_sprite = _framed_photo(tray, Vector3(0, 0.96, 0), 3, 1.3)
	print_sprite.hide()
	var window := _station(&"p_window", &"J", -3, -1, "看档案窗")
	window_photo = _framed_photo(window, Vector3(0, 1.34, 0), 0, 2.3)

func modal_open() -> bool:
	return display != &""

## 西翼只给并排的第二盏灯供电。手动转轮和纸样一直可用。
func restore_comparison_lamp() -> void:
	comparison_powered = true
	_table_lamp.show()

func comparison_phases() -> Array[int]:
	var pair: Array[int] = []
	if comparison_powered:
		pair.assign([handover, (handover + 1) % 3])
	return pair

## 读片台、密码柜共用叠片夹。朝向沿用灯箱缺角；未翻正的暮片也会真实叠入反面孔位。
func layers_at(cell: int) -> Array[int]:
	var hits: Array[int] = []
	for i in 3:
		if not layered[i]: continue
		var hole := mirror_cell(cell) if i == 2 and not dusk_aligned else cell
		if hole in STAR_CELLS[i]: hits.append(i)
	return hits

func _flip_dusk() -> void:
	dusk_aligned = not dusk_aligned
	phase_displays[2].scale.x = 1 if dusk_aligned else -1
	if dusk_aligned: registration_click.play()

func _stack(action: StringName, index: int) -> void:
	if action == &"stack":
		reader_page = &"stack"
	elif reader_page != &"stack": return
	elif action == &"layer" and index in [0,1,2]:
		layered[index] = not layered[index]
		if layered[index]: registration_click.play()
		bench.slide_film(index, layered[index])
	elif action == &"turn_dusk":
		_flip_dusk()
	if not layered_once and dusk_aligned and not false in layered:
		layered_once = true
		if story != null:
			story.note("shift_stars","三班交接表","晨交午，午交暮，暮交晨。三张都亮的孔是划痕，只有两张重叠的才是交接星。")

func _operate_reader(action: StringName, delta: int) -> void:
	match action:
		&"turn":
			exposure = posmod(exposure + delta, 3)
			for i in 3: phase_displays[i].visible = exposure == i
			if exposure != 2 or dusk_aligned: registration_click.play()
		&"flip":
			if exposure == 2:
				_flip_dusk()
		&"pin":
			if (exposure != 2 or dusk_aligned) and exposure not in pinned:
				pinned.append(exposure)
		&"plate_view": reader_page = &"plate"
		&"paper_view":
			paper_phase = exposure
			reader_page = &"paper"
		&"paper_turn": paper_phase = posmod(paper_phase + delta, 3)
		&"sample_view": reader_page = &"sample"
		&"pair_view":
			if comparison_powered: reader_page = &"pair"
		&"pair_turn": handover = posmod(handover + delta, 3)

func available(id: StringName) -> bool:
	if modal_open(): return false
	match id:
		&"p_dial", &"p_photo", &"p_lightbox", &"p_negative", &"p_window": return true
		&"p_safe": return not calibrated
		&"p_ledger": return calibrated
		&"p_chart": return mirror_read
		&"p_print": return film_developed and not film_claimed
	return false

func interact(id: StringName) -> bool:
	if not available(id): return false
	match id:
		&"p_chart":
			_claim_chart_reward()
			_open_display(id)
		&"p_photo":
			if story != null: story.discover("mirror_log")
			_open_display(id)
		&"p_ledger":
			if story != null: story.note("crow_ledger","白鸦的账本",LEDGER + "\n\n" + LEDGER_CLUE)
			_open_display(id)
		&"p_window":
			if film_claimed and not archive_delivered:
				archive_delivered = true
				if story != null: story.note("shift_archive","值班成片 · 黎的回话","「原来你们连我也洗出来了。这张值班照，终于能把我们四个人一起留下了。」")
			_open_display(id)
		&"p_print":
			film_claimed = true
			print_sprite.hide()
			window_photo.frame = 3
			progress_changed.emit()
			# 成片先更新结局；留下的值班补给可分别拾取，满包也能完成显影。
			Rewards.spawn_task(self, "observatory_film", "l4_film", _center(&"L") + Vector3(0, 0.05, 3.7))
			level.note(Keys.text("取得值班成片，带往重燃台左侧档案窗。显影盘旁的星蓝药剂 ×1 与金币可按 E 拾取。"))
		_:
			_open_display(id)
	return true

## 奖励只入包一次；领取后查看星图不再经过背包事务。
func _claim_chart_reward() -> bool:
	if mirror_claimed: return true
	if not Rewards.grant(level.inventory, REWARD, "l4_mirror"):
		level.note("背包空间不足。星图架会为你保留奖励。")
		return false
	mirror_claimed = true
	level.note("取得强化、守护符文各一，金币 ×25。" + CHART_HINT)
	return true

func _open_display(id: StringName) -> void:
	display = id
	if id in [&"p_dial", &"p_safe"]: reader_page = &"plate"
	status = "本轮试剂用完。复位灯台可开始下一轮。" if display == &"p_lightbox" and film_attempts == 0 else ""
	plate_zoom = -1
	get_tree().paused = true
	bench.present()

## 面板键鼠操作及实物控件都调用此入口，状态随离台保留。
func operate(action: StringName, index := 0, delta := 1) -> void:
	if not modal_open(): return
	if action == &"close":
		registration_click.stop()
		display = &""
		bench.dismiss()
		get_tree().paused = false
		return
	if display in [&"p_dial",&"p_safe"] and action in [&"stack",&"layer",&"turn_dusk"]:
		_stack(action,index)
		bench.refresh()
		return
	match display:
		&"p_dial":
			_operate_reader(action, delta)
		&"p_ledger":
			if ledger_open: return
			if action == &"digit" and index >= 0 and index < 4:
				years[index] = posmod(years[index] + delta, 10)
				status = ""
			elif action == &"submit":
				if years == [8,7,5,9]:
					ledger_open = true
					_ledger_lid.create_tween().tween_property(_ledger_lid,"rotation:x",1.1,0.52)
					if story != null: story.note("sealed_century","百年封火手记",LI_NOTES)
					progress_changed.emit()
					level.note("暗格开启，通往 K 旧镜室。")
				else:
					status = "黎的批注「不是那一年，是熬过的年头。」" if years == [1,2,4,0] else "铜片弹回。分别从第 99 年往回数。"
		&"p_safe":
			match action:
				&"digit":
					if index >= 0 and index < 3: digits[index] = posmod(digits[index] + delta, 10)
					status = ""
				&"hint":
					hint_depth = mini(3, hint_depth+1)
					status = ""
				&"sample_view": reader_page = &"sample"
				&"plate_view": reader_page = &"plate"
				&"submit":
					if digits == TRAIL:
						calibrated = true
						Rewards.spawn_task(level, "observatory_calibration", "l4_calibration", _center(&"E") + Vector3(0, 0.05, 3.5))
						calibrated_trail.show()
						operate(&"close")
						hood.create_tween().tween_property(hood, "rotation:y", -1.1, 0.42)
						progress_changed.emit()
						level.note("取得交接星片，东侧白鸦账本亮起。两翼就绪，可前往 H。" if comparison_powered else "取得交接星片，东侧白鸦账本亮起。横桥已开，先过 F 清场。")
						return
					status = "校准轨迹未闭合。"
		&"p_negative":
			if action == &"cabinet" and not cabinet.found: display = &"p_cabinet"
		&"p_cabinet":
			if cabinet.operate(action, index):
				display = &"p_negative"
				if story != null: story.note("archive_guide","丙柜第四槽 · 冲洗员笔记","拍人要压暗，看镜子要多等，找袖口就让光从侧窗进来。")
		&"p_lightbox":
			if action == &"zoom":
				plate_zoom = -1 if plate_zoom == index else clampi(index, -1, 2)
			elif action == &"undo" and not film_developed and film_attempts > 0 and not previous_plates.is_empty():
				plates = previous_plates.pop_back()
				status = ""
			elif action == &"plate" and not film_developed and film_attempts > 0 and index >= 0 and index < 3:
				previous_plates.append(plates.duplicate())
				plates[index] = posmod(plates[index]+delta, 3)
				plate_zoom = -1
				status = ""
			elif action == &"film_submit" and not film_developed and film_attempts > 0:
				plate_zoom = -1
				if plates == [0, 1, 2]:
					film_developed = true
					status = "显影完成。侧门已开，可到台边取片。"
					print_sprite.show()
					progress_changed.emit()
				else:
					film_attempts -= 1
					status = "快门线仍有断口。请再检查遮片。" if film_attempts > 0 else "本轮试剂用完。复位灯台可开始下一轮。"
			elif action == &"film_reset" and film_attempts == 0 and not film_developed:
				film_attempts = FILM_ATTEMPT_LIMIT
				plates = INITIAL_PLATES.duplicate()
				previous_plates.clear()
				plate_zoom = -1
				status = "已换上试剂。可以重新试片。"
			for i in 3: slide_knobs[i].position.x = (plates[i]-1)*0.64
			if action in [&"plate",&"undo"] and not film_developed:
				bench.update_rails()
				return
	bench.refresh()

## 旧镜室只在进门时读一次，满包也能读完。符文可稍后回星图架领取。
func read_mirror() -> void:
	if mirror_read or not ledger_open or modal_open(): return
	mirror_read = true
	restored_plan = story != null and story.has_token("old_plan")
	chart.show()
	_paper.visible = restored_plan
	tablet_label.text = MIRROR_FULL if restored_plan else MIRROR_FRAGMENT
	if story != null:
		story.note("restored_plan" if restored_plan else "mirror_fragment", "旧镜室 · 南壁镜文", mirror_text())
	_claim_chart_reward()
	_open_display(&"p_chart")

func mirror_text() -> String:
	var text := CHART_HINT + "\n" + tablet_label.text
	if restored_plan: text += "\n" + ASTRA_LINE
	return text
