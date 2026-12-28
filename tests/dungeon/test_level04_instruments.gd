extends SceneTree
## 三组机关的错误路径、离开重访、实物领取和输入隔离。
const MODULE := "res://scenes/dungeon/level04/observatory_puzzles.gd"
const PLAYER := preload("res://scenes/player/PlayerKnight.tscn")
const LAYOUT := preload("res://scenes/dungeon/level04/observatory_layout.gd")
var failures := 0
var checks := 0

class Host extends Node3D:
	var layout: Node3D
	var player: CharacterBody3D
	var inventory: Node
	var last_note := ""
	func note(message: String) -> void: last_note = message
	func add_station(id: StringName, pos: Vector3, _label: String) -> Node3D:
		var station := Node3D.new()
		station.name = id
		add_child(station)
		station.position = pos
		return station

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", message)

func _initialize() -> void:
	run.call_deferred()

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

## 只从玩家看到的柜表推导三次公开发言，避免改表后仍把旧答案当作唯一解。
func verify_cabinet_table(candidates: Array) -> void:
	var unique_slots: Array = []
	for cell: String in candidates:
		if candidates.filter(func(other): return other.right(1) == cell.right(1)).size() == 1:
			unique_slots.append(cell.left(1))
	var first := candidates.filter(func(cell):
		var cabinet_size := candidates.filter(func(other): return other.left(1) == cell.left(1)).size()
		return cabinet_size > 1 and not unique_slots.has(cell.left(1)))
	var second := first.filter(func(cell):
		return first.filter(func(other): return other.right(1) == cell.right(1)).size() == 1)
	var last := second.filter(func(cell):
		return second.filter(func(other): return other.left(1) == cell.left(1)).size() == 1)
	check(first == ["乙1", "乙2", "乙3", "丙3", "丙4"], "第一次发言排除甲、丁两柜")
	check(second == ["乙1", "乙2", "丙4"], "第二次发言排除槽三")
	check(last == ["丙4"], "第三次发言唯一确定丙4")
	for i in candidates.size():
		var fresh := preload("res://scenes/dungeon/level04/night_shift_cabinet.gd").new()
		fresh.operate(&"select_mode", 0)
		fresh.operate(&"cabinet_slot", i)
		check(fresh.operate(&"cabinet_submit", 0) == last.has(candidates[i]), "实物柜锁判定与通话推理一致：" + candidates[i])

func click_button(button: Button) -> void:
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

func verify_cabinet(puzzles) -> void:
	check(puzzles.interact(&"p_lightbox") and puzzles.display == &"p_lightbox" and puzzles.bench.rails.size() == 3, "未取笔记也能直接操作三道显影滑轨")
	puzzles.operate(&"close")
	check(puzzles.interact(&"p_negative") and puzzles.display == &"p_negative", "可选推理从档案台进入")
	await key(KEY_ENTER)
	check(puzzles.display == &"p_cabinet","选择查找笔记后才进入档案柜")
	var cabinet = puzzles.cabinet
	verify_cabinet_table(cabinet.POSITIONS)
	await key(KEY_ENTER)
	check(cabinet.heard == 0 and puzzles.bench.line.text.contains("保管员"), "回车查看第一句交班记录")
	for i in [2, 1, 2]:
		puzzles.operate(&"replay", i)
		check(puzzles.bench.line.text.contains(cabinet.TRANSCRIPTS[i]) and cabinet.crossed == 0, "逐句重听不会自动划除")
	await click_button(puzzles.bench.actions.get_child(2).get_child(0))
	check(cabinet.is_crossed(0), "鼠标点击甲1进行划除")
	puzzles.operate(&"cabinet_clear")
	check(cabinet.crossed == 0, "清空全部划除")
	puzzles.operate(&"cabinet_undo")
	check(cabinet.is_crossed(0), "清空操作也能撤销")
	puzzles.operate(&"cabinet_slot", 0)
	check(not cabinet.is_crossed(0), "再次点击恢复原位")
	puzzles.operate(&"cabinet_slot", 1)
	puzzles.operate(&"select_mode")
	puzzles.operate(&"cabinet_slot", 0)
	puzzles.operate(&"cabinet_submit")
	check(not cabinet.found and not puzzles.film_developed and puzzles.bench.line.text.contains("没有冲洗笔记"), "错柜保留笔记，允许立即重试")
	puzzles.operate(&"plate", 0, -1)
	check(puzzles.plates == [1, 0, 0], "查阅笔记不改动灯台")
	await key(KEY_ESCAPE)
	check(not paused and not puzzles.modal_open(), "离台恢复角色并关闭记录")
	puzzles.interact(&"p_negative")
	puzzles.operate(&"cabinet")
	check(cabinet.is_crossed(1) and cabinet.heard == 2 and cabinet.selected == 0, "重访保留划除、选择和上句字幕")
	for i in 2:
		puzzles.operate(&"cabinet_hint")
		check(puzzles.bench.line.text.contains(cabinet.HINTS[i]), "按需显示本层提示")
	puzzles.operate(&"cabinet_slot", cabinet.POSITIONS.find("丙4"))
	puzzles.operate(&"cabinet_submit")
	check(cabinet.found and not puzzles.film_developed and puzzles.display == &"p_negative" and "压暗" in puzzles.bench.line.text, "取出笔记获得曝光线索，不替玩家调整")
	puzzles.operate(&"close")
	puzzles.interact(&"p_lightbox")

func run() -> void:
	check(ResourceLoader.exists(MODULE), "独立谜题模块存在")
	if failures:
		quit(1)
		return
	var host := Host.new()
	host.layout = LAYOUT.new()
	host.player = PLAYER.instantiate()
	host.add_child(host.layout)
	host.add_child(host.player)
	root.add_child(host)
	host.inventory = host.player.get_node("ItemInventory")
	var puzzles = load(MODULE).new()
	host.add_child(puzzles)
	puzzles.setup(host)
	check(not puzzles.available(&"p_alpha"), "校准前旧镜室没有可转动的镜面")
	check(not puzzles.interact(&"p_chart") and not puzzles.modal_open(), "未解锁不能查看星图或领取奖励")
	check(puzzles.interact(&"p_dial") and paused and not host.player.can_process(), "读片时角色和战斗冻结")
	await key(KEY_ENTER)
	check(puzzles.exposure == 2, "逆转到暮片")
	check(not puzzles.dusk_aligned and puzzles.phase_displays[2].scale.x == -1, "暮片缺角初始位于右上")
	var mirrored: Array[int] = []
	for c in puzzles.STAR_CELLS[2]: mirrored.append(puzzles.mirror_cell(c))
	mirrored.sort()
	check(mirrored == [4, 5, 7, 8], "反面暮片给出不同的格位")
	puzzles.operate(&"pin")
	check(puzzles.pinned.is_empty(), "缺角不合时不能钉样")
	puzzles.operate(&"stack")
	for i in 3: puzzles.operate(&"layer",i)
	await process_frame
	check("右上" in puzzles.bench.line.text and puzzles.layers_at(9) == [1] and not puzzles.layered_once,"暮片反面叠上后，亮孔跟随翻转")
	puzzles.operate(&"turn_dusk")
	check(puzzles.layered_once and puzzles.layers_at(5)==[0,1,2], "三张底片的同位划痕可见")
	check(puzzles.layers_at(2)==[0,1] and puzzles.layers_at(9)==[1,2] and puzzles.layers_at(8)==[0,2],"叠片可亲手比出三组交接星")
	puzzles.operate(&"layer",1)
	check(puzzles.layers_at(2)==[0] and puzzles.layers_at(9)==[2] and puzzles.layers_at(8)==[0,2],"抽走午片只剩暮晨重合")
	puzzles.operate(&"layer",1)
	puzzles.operate(&"turn_dusk")
	puzzles.operate(&"plate_view")
	puzzles.operate(&"flip")
	check(puzzles.dusk_aligned and puzzles.phase_displays[2].scale.x == 1, "墙片随灯箱一起翻正")
	for i in 3:
		puzzles.operate(&"pin")
		puzzles.operate(&"turn")
	check(puzzles.pinned == [2, 0, 1], "无须西翼供电即可钉下全部三片")
	puzzles.operate(&"paper_view")
	puzzles.operate(&"paper_turn")
	check(puzzles.reader_page == &"paper" and puzzles.paper_phase == 0 and puzzles.exposure == 2, "独立翻看保存的晨片纸样")
	puzzles.operate(&"pair_view")
	check(puzzles.comparison_phases().is_empty() and puzzles.reader_page == &"paper", "无电时不能点亮双灯")
	puzzles.restore_comparison_lamp()
	puzzles.operate(&"pair_view")
	var solution: Array[int] = []
	for phase in 3:
		var pair: Array[int] = puzzles.comparison_phases()
		check(pair == [phase, (phase + 1) % 3], "双灯按交接顺序依次呈现两片")
		var candidates: Array[int] = []
		for c in puzzles.STAR_CELLS[pair[0]]:
			if c in puzzles.STAR_CELLS[pair[1]] and c not in puzzles.STAR_CELLS[(phase+2)%3]:
				candidates.append(c)
		check(candidates.size() == 1, "排除第三班后每组仅剩一个交接点")
		solution.append_array(candidates)
		puzzles.operate(&"pair_turn")
	check(solution == [2, 9, 8], "实际孔位唯一导出 298")
	await key(KEY_ESCAPE)
	check(not paused and puzzles.interact(&"p_safe"), "离台后恢复并可开柜")
	puzzles.operate(&"stack")
	check(puzzles.reader_page == &"stack" and puzzles.layers_at(9) == [1,2],"叠片夹能带到密码柜核对")
	puzzles.operate(&"plate_view")
	for i in 3: puzzles.operate(&"digit", i, 4)
	puzzles.operate(&"submit")
	check(not puzzles.calibrated and puzzles.status == "校准轨迹未闭合。", "直接数孔 444 不放行")
	puzzles.operate(&"digit", 1, -2)
	puzzles.operate(&"digit", 2, 1)
	puzzles.operate(&"submit")
	check(not puzzles.calibrated and puzzles.digits == [4, 2, 5], "旧柜码不会放行或重置拨轮")
	for i in 3: puzzles.operate(&"hint")
	check(puzzles.hint_depth == 3 and "先比较晨午" in puzzles.bench.line.text, "输错后可逐步看完三级提示")
	puzzles.operate(&"close")
	puzzles.interact(&"p_safe")
	check(puzzles.digits == [4, 2, 5] and puzzles.pinned.size() == 3, "输错、离台与重访保留拨轮及读片记录")
	for i in 3: puzzles.operate(&"digit", i, solution[i] - puzzles.digits[i])
	puzzles.operate(&"submit")
	check(puzzles.calibrated and puzzles.calibrated_trail.visible and not paused and not puzzles.available(&"p_alpha"), "298 开柜通电并显出闭合轨迹")
	check(puzzles.interact(&"p_ledger") and paused, "账本暗格面板暂停世界")
	for i in 4: puzzles.operate(&"digit",i,[1,2,4,0][i])
	puzzles.operate(&"submit")
	check(not puzzles.ledger_open and "熬过的年头" in puzzles.status, "照抄年份得到批注")
	puzzles.operate(&"close")
	check(puzzles.interact(&"p_ledger") and puzzles.years == [1,2,4,0], "错误读数保留")
	for code in [KEY_8,KEY_KP_7,KEY_5,KEY_KP_9]: await key(code)
	check(puzzles.years == [8,7,5,9], "账本接受两组数字键并依次移至下一位")
	await key(KEY_KP_ENTER)
	puzzles.operate(&"close")
	check(puzzles.ledger_open and not puzzles.mirror_read,"按年数求差，打开旧镜室")
	for id in [&"p_alpha", &"p_beta", &"p_tablet"]:
		check(not host.has_node(String(id)) and not puzzles.available(id) and not puzzles.interact(id), "没有镜面或嵌页操作")
	host.inventory.rune_count = host.inventory.Catalog.MAX_STACK
	puzzles.read_mirror()
	check(paused and puzzles.mirror_read and not puzzles.mirror_claimed and puzzles.chart.visible, "满包自动读镜文，不丢失符文")
	check(puzzles.MIRROR_FRAGMENT in puzzles.bench.note.text and host.inventory.guard_count == 0, "无旧图读残文，满包不部分发放奖励")
	puzzles.operate(&"close")
	puzzles.read_mirror()
	check(not paused and not puzzles.modal_open(), "重访不会自动打开第二次")
	host.inventory.rune_count = 0
	check(puzzles.interact(&"p_chart") and puzzles.mirror_claimed and host.inventory.rune_count == 1 and host.inventory.guard_count == 1, "首次查看星图领取两枚不同符文")
	check(paused and puzzles.display == &"p_chart" and puzzles.bench.shade.visible and puzzles.bench.note.text == puzzles.mirror_text(), "首次领取同时打开可阅读的星图提示")
	check(not puzzles.interact(&"p_chart"), "提示面板打开时不能再次交互")
	await key(KEY_ESCAPE)
	check(not paused and puzzles.available(&"p_chart"), "关闭后星图架仍可交互")
	check(puzzles.interact(&"p_chart") and host.inventory.rune_count == 1 and host.inventory.guard_count == 1, "重看提示不重复发放符文")
	puzzles.bench.first_button.pressed.emit()
	host.inventory.rune_count = host.inventory.Catalog.MAX_STACK
	host.inventory.guard_count = host.inventory.Catalog.MAX_STACK
	check(not paused and puzzles.interact(&"p_chart") and puzzles.bench.note.text == puzzles.mirror_text(), "已领取后满包仍能重看相同提示")
	check(host.inventory.rune_count == host.inventory.Catalog.MAX_STACK and host.inventory.guard_count == host.inventory.Catalog.MAX_STACK, "满包重看不改变道具数量")
	puzzles.operate(&"close")
	await verify_cabinet(puzzles)
	puzzles.operate(&"zoom", 0)
	check(puzzles.film_attempts == 3, "用放大镜不扣次数")
	puzzles.operate(&"film_submit")
	check(puzzles.film_attempts == 2, "只有错误显影才扣一次")
	puzzles.operate(&"close")
	puzzles.interact(&"p_lightbox")
	check(puzzles.film_attempts == 2, "离开后次数不会重置")
	puzzles.operate(&"film_submit")
	puzzles.operate(&"film_submit")
	check(puzzles.film_attempts == 0 and not puzzles.film_developed, "三次用完后等待手动复位")
	puzzles.operate(&"film_reset")
	check(puzzles.film_attempts == 3 and puzzles.plates == [1, 0, 0], "复位仅重开显影，可继续获取奖励")
	puzzles.bench.rails[1].grab_focus()
	await key(KEY_RIGHT)
	check(puzzles.plates[1] == 1 and puzzles.bench.rails[1].has_focus(), "键盘移动遮片后保留滑轨焦点")
	puzzles.operate(&"undo")
	check(puzzles.plates == [1, 0, 0], "可撤销一次试片操作")
	puzzles.operate(&"plate", 0, -1)
	puzzles.operate(&"plate", 1, 1)
	check(not puzzles.film_developed and not puzzles.available(&"p_print"), "缺侧光时冲洗未完成")
	puzzles.operate(&"close")
	puzzles.interact(&"p_lightbox")
	await process_frame
	# 点击最后一道实体滑轨最右边的刻度，排列和确认各有独立输入。
	var final_rail: Rect2 = puzzles.bench.rails[2].get_global_rect()
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = Vector2(final_rail.end.x - 3, final_rail.get_center().y)
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click, true)
		await process_frame
	check(puzzles.plates == [0, 1, 2] and not puzzles.film_developed and puzzles.film_attempts == 3, "调节滑轨即使全对也无需消耗次数")
	puzzles.operate(&"film_submit")
	check(puzzles.film_developed and not puzzles.film_claimed, "确认后才出现成片")
	puzzles.operate(&"close")
	check(puzzles.interact(&"p_print") and not puzzles.interact(&"p_print"), "从台边单次取片")
	check(puzzles.window_photo.frame == 3, "升降台窗换上完整四人合影")
	var drops := get_nodes_in_group("item_pickups")
	check(drops.size() == 3, "校准与显影金币、星蓝药剂各生成一次")
	for drop in drops:
		host.player.global_position = drop.global_position + Vector3.BACK * 0.6
		check(drop.try_collect(host.player) and not drop.try_collect(host.player), "值班补给实际入包且不可重复拾取")
	check(host.inventory.potion_count == 0 and host.inventory.energy_potion_count == 1 and host.inventory.gold == 60, "领取星蓝药剂与校准/星图/显影共60金币")
	host.queue_free()
	# 让声部在退出音频服务前完成回收。
	await create_timer(0.15).timeout
	print("level04 puzzle instruments: %d checks / %d failed" % [checks, failures])
	quit(1 if failures else 0)
