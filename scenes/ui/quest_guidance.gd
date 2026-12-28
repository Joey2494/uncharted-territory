extends Node
## Task presentation follows the live progression snapshot, including alternate routes.
const Map = preload("res://scenes/ui/quest_map_data.gd")
const Keys = preload("res://scripts/integration/game_controls.gd")
const SOLUTIONS := {
	"guard":"第十二岗的灯还没亮。先点灯，再说「灯安」。",
	"order":"对照提灯、空岗和钟声，把值房的铜轮拨到 613。",
	"l2_relay":"先击败一只母蛛，它召出的幼蛛也会随之消失。再回头对付另一只。",
	"nest":"两块残片来自母蛛，最后一块在西南角幼蛛巢。",
	"relay":"先把西边的接头对齐，再沿铜线转动中间和末端。",
	"survey":"先对齐上下两层岩纹，沿骨纹读出取样深度。",
	"dispatch":"对照三只档案匣的弧纹，调配重和天数，取 103 号单。",
	"switch":"带上 103 号单，三岔依次调成关、开、关，再核验。",
	"control":"让水位先降下来，到西边沉沙库取导体。",
	"charge":"在 F 蓄能器旁加压三次，第四拍停手，让指针自己稳在第四格。",
	"east":"将沉沙库的导体装入 D 折流导向台，先把水路引向东侧工房。",
	"west":"先回 B 退潮，再回 D 把导体改接到西侧维修井。",
	"calibrated":"依次观察三个班次的底片，叠出 298。",
	"score":"到 E 东侍从廊，沿帷布的影子走到救援龛，翻开侍从日记取得灯谱。",
	"royal_score":"让残影落后两拍，依次踩 1、4、3、9、7，接力点亮五盏灯。",
	"verdict":"到王座右侧调查地上的碎冠，听完国王和白鸦的对话。",
	"battle_G":"先亮两侧宫灯，等王冠锁定框出现后集中攻击王冠。",
	"pipes":"小满的箭头指向检修出口。水珠逆流的是回流管，随心跳震动的是主井管。",
	"cut":"先断回流，再关主井，给井下的人保留检修出口。",
	"echo":"先观察回音的落点，等影子离开后再走。",
	"signal":"等碎火静下来，回到光环中心取回它，再向黎传信。",
	"hollow":"躲进亮着的金圈避开环震，标线落地前横移。",
	"well":"从水线 12 往上数三块，撬开第九层砖，再取出灯机。",
	"echo_lesson":"先从火种走向传烛印。两拍后残影到达印记时，本体站到门灯。",
	"echo_ritual":"在宴案上刻下一拍，两拍后让真人站到对应位置。",
	"call":"短响表示数字，长鸣记作零。每组敲完各记下一个工号。",
	"wheel":"按 314、205、108、412 依次开闸。509 已划掉，跳过锈闸。",
	"vent":"按点火的相反顺序，先关北侧夜层闸，再停星煤车，最后熄灭引火槽。",
	"second":"装散光环，转两边石像，最后站在南侧让影子补上「约」的缺笔。",
	"refuge":"四团带月牙的光入龛，带圆点的光可以送别。",
	"tune":"第一、二灯各调三档，第三灯调四档。总光为十，在金台确认配平。"
}
const BRANCHES := {
	1:[["B 回廊中庭 · 第十二座岗灯","F 换岗天象","C 近卫值房 · 三轮铜锁"],["B 回廊中庭 · 第十二座岗灯","G 追踪灯芯去向","C 近卫值房 · 三轮铜锁"],["C 近卫值房 · 三轮铜锁","拓印收令人姓名","D 守门者大厅 · 交令"]],
	2:[["B 分流中庭","回看送电后的矿工记录","D 共鸣前厅 · 道岔"]],
	3:[["F 蓄能工房","H 溢流花园 · 旧图残页","B 中央潮井 · 退潮"]],
	4:[["C 分度大厅","D 配重井 · 掩体","F 折光栈道"],["F 折光栈道","G 邮轨检修台 · 补给","E 曝光记录室"],["E 曝光记录室","K 旧镜室 · 南壁铭文","E 曝光记录室"],["H 百叶试车场","L 夜班底片室 · 第四人显影","I 主穹顶"]],
	5:[["B 沉城前庭","C 翻覆宴厅 · 第十三席","D 传灯前室"],["C 翻覆宴厅","I 王令廊 · 倒悬书架","D 传灯前室"],["M 回声礼厅","L 储烬间","K 祭灯所"],["K 祭灯所","O 冠影巢","N 寝殿"]],
	6:[["C 投料台","J 渣池","I 设计图室 · 三管标注"]],
	7:[["G 静夜庇护所","送别带圆点的残影","C 第三古灯 · 联调台"]]
}
var host: Node
var panel: Control
var _last := ""
var _pending := false
var _banner: Label
var _banner_time := 0.0
var _banner_queue: Array[String] = []
var _history: VBoxContainer
var _branch_rows: Array[Dictionary] = []
var _folded := {}
var _aux: Label
var _aux_time := 0.0
var _aux_urgent := false
var _resume_time := 0.0
var _messages: Array[String] = []
var _pulse := 0.0
var _idle := 0.0
var _stage := 0
var _task := {}
var _place := ""
var _destination := ""
var _main_copy := ""
var _delay := 0.0

func _ready() -> void:
	host = get_parent()
	panel = host._hud.get_node("LevelObjective")
	_banner = Label.new()
	_banner.name = "QuestBanner"
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_theme_font_size_override("font_size",19)
	_banner.add_theme_color_override("font_color",Color("ffdf96"))
	_banner.add_theme_color_override("font_outline_color",Color("110e0a"))
	_banner.add_theme_constant_override("outline_size",5)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._hud.add_child(_banner)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("110e0ad9")
	background.set_corner_radius_all(4)
	background.set_content_margin_all(3)
	_banner.add_theme_stylebox_override("normal",background)
	_banner.size = Vector2(430,0)
	_banner.hide()
	_aux = _line(panel.get_node("Content"),13,Color("ffdb84"))
	_aux.hide()
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",10)
	panel._history_body.add_child(columns)
	panel._history_body.move_child(columns,0)
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(main)
	_line(main,13,Color("ffde88")).text = "主线"
	panel.get_node("%QuestHistory").reparent(main,false)
	panel._empty_history.reparent(main,false)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(side)
	_line(side,13,Color("88dacc")).text = "支线"
	_history = VBoxContainer.new()
	side.add_child(_history)
	_build_branches()
	panel.get_node("%QuestDetail").add_theme_font_size_override("font_size",14)
	process_priority = 20
	panel.get_node("%HistoryToggle").toggled.connect(func(expanded: bool):
		if expanded: _refresh_history(panel._snapshot))
	_refresh_history(panel._snapshot)

func _line(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _input(event: InputEvent) -> void:
	if host.get_run_state() != host.RunState.PLAYING or get_tree().paused or event.is_echo(): return
	if not event is InputEventKey or not event.pressed: return
	# M/N 打开面板时暂停阅读。回车只确认任务，不清空同屏的关卡反馈。
	if event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		_pending = false
		_banner_time = 0.0
		_banner.hide()
		panel.get_node("%QuestBadge").text = "当前目标" if not panel._snapshot.get("complete",false) else "已完成"

func notify(message: String, critical: bool, urgent := false) -> void:
	if critical:
		if message not in _banner_queue and (_banner_time <= 0 or message != _banner.text):
			_banner_queue.append(message)
	elif urgent:
		# A telegraph is valid only while its attack is being prepared.
		if _aux_time > 0.0 and not _aux_urgent:
			_messages.push_front(_aux.text)
			_resume_time = maxf(_aux_time, 2.0)
		_aux_urgent = true
		_aux.text = message
		_aux_time = clampf(message.length()*0.12,2.5,8.0)
		_aux.show()
	elif message not in _messages and (_aux_time <= 0 or _aux.text != message):
		_messages.append(message)
		_show_next()

func _show_next() -> void:
	if _aux_time > 0 or _messages.is_empty(): return
	_aux.text = _messages.pop_front()
	_aux.show()
	_aux_urgent = false
	_aux_time = _resume_time if _resume_time > 0.0 else host._hud.message_duration(_aux.text)
	_resume_time = 0.0

func _place_banner() -> void:
	var width := get_viewport().get_visible_rect().size.x
	var stats: Rect2 = host._hud.get_node("Panel").get_global_rect()
	var resources: Rect2 = host._hud.get_node("ResourcesPanel").get_global_rect()
	var centered := (width - 430.0) * 0.5
	var pos := Vector2(centered,100)
	var span := 430.0
	var factor := 1.0
	# When the two status panels crowd the center, use the space beside the quest.
	if centered < stats.end.x + 8 or centered + span > resources.position.x - 8:
		var left := maxf(panel.get_global_rect().end.x,stats.end.x) + 8
		var right := width - 88.0 # Shop shortcut and its margins.
		factor = 0.84
		span = minf(span,(right - left) / factor)
		pos.x = clampf((width - span * factor) * 0.5,left,right - span * factor)
		pos.y = resources.end.y + 6
	_banner.position = pos
	_banner.scale = Vector2.ONE * factor
	# A wrapped Label can retain the taller minimum from the previous width.
	_banner.size = Vector2(span,_banner.get_combined_minimum_size().y)

func _process(delta: float) -> void:
	if host.get_run_state() != host.RunState.PLAYING or get_tree().paused or panel._snapshot.is_empty():
		_banner.hide()
		return
	if _pulse > 0:
		_pulse = maxf(0.0,_pulse-delta)
		if _pulse <= 0: panel.set_quest_emphasis(false)
	if _aux_time > 0 and (_aux_urgent or _aux.is_visible_in_tree()):
		_aux_time = maxf(0.0,_aux_time-delta)
		if _aux_time <= 0: _aux.hide()
	_show_next()
	if _banner.is_visible_in_tree(): _banner_time = maxf(0.0,_banner_time-delta)
	if _banner_time <= 0 and not _banner_queue.is_empty():
		_banner.text = _banner_queue.pop_front()
		_banner_time = minf(7.5, host._hud.message_duration(_banner.text))
	_banner.visible = _banner_time > 0
	if _banner.visible: _place_banner()
	_idle += delta
	_delay -= delta
	if _delay > 0: return
	_delay = .12
	var status: Dictionary = panel._snapshot
	var index := mini(int(status.current)+1,status.tasks.size())
	panel.get_node("%QuestCount").text = "当前主线第 %d 步 / 共 %d 步" % [index,status.tasks.size()]
	if status.complete:
		_aux.hide()
		_pending = false
		return
	var active: Dictionary = status.get("focus",status.tasks[status.current])
	var stable_title: String = "攻击炉眼" if active.id == "furnace" and active.title.begins_with("攻击炉眼") else active.title
	var signature := "%s/%s/%s/%d" % [active.id,stable_title,active.count,status.completed.size()]
	if signature != _last:
		_last = signature
		_task = active
		_idle = 0
		_stage = 0
		_messages.clear()
		_resume_time = 0.0
		_aux_urgent = false
		_aux_time = 0.0
		_aux.hide()
		var snap := Map.read(host._dungeon,status,host.level_id)
		var target: Dictionary = snap.target
		_destination = target.get("name",host._safety.room_label)
		_place = target.get("place",_destination)
		var key: String = target.get("key",Keys.key(Map.action_for(active.title)))
		_main_copy = _place + "  [" + key + "]"
		_pending = true
		_banner_queue.clear()
		_banner_time = 0
		_banner.text = ""
		notify("任务更新 · "+ Keys.text(active.title)+"\n"+_main_copy,true)
		_pulse = 2.0
		panel.pivot_offset = Vector2.ZERO
		panel.set_quest_emphasis(true)
	if panel._history_expanded:
		_refresh_history(status)
	var detail: Label = panel.get_node("%QuestDetail")
	detail.text = _main_copy
	detail.tooltip_text = Keys.text(_task.detail)
	if _pending: panel.get_node("%QuestBadge").text = "更新 ↵"
	var stage := 3 if _idle >= 600 else (2 if _idle >= 360 else (1 if _idle >= 180 else 0))
	if stage > _stage:
		_stage = stage
		var solution := solution_for(_task)
		var hint := ["","按 %s 看菱形标记，前往%s。" % [Keys.key("open_map"),_destination],_place+" · "+Keys.text(_task.detail),solution]
		notify(hint[stage],false)

static func solution_for(task: Dictionary) -> String:
	if task.id == "royal_score" and task.title.contains("暗灯"):
		return "五灯已锁定，按任意顺序压下 2、5、6、8 号暗灯的熄火栓。"
	if task.id == "guard" and task.title.contains("巡守"):
		return "先避开两侧弩手的红线，再逐个击退巡守，取回腰牌。"
	return Keys.text(SOLUTIONS.get(task.id,task.detail))

func _fold_button(parent: Control, details: Label) -> Button:
	var button := Button.new()
	button.flat = true
	button.toggle_mode = true
	button.text = "▸"
	button.custom_minimum_size.x = 22
	button.add_theme_font_size_override("font_size",12)
	button.toggled.connect(func(expanded: bool):
		button.text = "▾" if expanded else "▸"
		details.visible = expanded)
	parent.add_child(button)
	details.hide()
	return button

func _build_branches() -> void:
	var last := ""
	for entry: Array in BRANCHES[host.level_id]:
		if entry[0] != last:
			last = entry[0]
			_line(_history,12,Color("88dacc")).text = "由「%s」分出" % last
		var row := HBoxContainer.new()
		_history.add_child(row)
		var title := _line(row,12,Color("badad0"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var detail := _line(_history,11,Color("b5c4cb"))
		detail.text = "完成后回到「%s」" % entry[2]
		var button := _fold_button(row,detail)
		button.tooltip_text = "查看返回路线"
		_branch_rows.append({"title":title,"detail":detail,"button":button,"done":null})

func _refresh_history(status: Dictionary) -> void:
	# 主线列表保留原有进度与重做标记。每一行独立展开，不因关卡快照轮询而合上。
	for i in status.get("tasks",[]).size():
		var task: Dictionary = status.tasks[i]
		if not task.done or i >= panel._history_rows.size() or _folded.has(task.id): continue
		var row: HBoxContainer = panel._history_rows[i]
		var container := row.get_parent()
		var detail := _line(container,11,Color("b5c4cb"))
		container.move_child(detail,row.get_index()+1)
		detail.text = Keys.text(task.detail)
		var button := _fold_button(row,detail)
		button.tooltip_text = "查看任务详情"
		_folded[task.id] = button

	var world: Node = host._dungeon
	var done_flags := []
	match host.level_id:
		1:
			for task in status.get("optional",[]): done_flags.append(task.done)
		2:
			var page: Dictionary = host._story.evidence.get("cave_sign",{})
			done_flags = [page.get("read",false) and str(page.get("body","")).contains("两盏灯都亮")]
		3: done_flags = [world.get_completion_snapshot().reward_claimed]
		4:
			for id in ["D","G","K","L"]: done_flags.append(world.optional_done(id))
		5: done_flags = [world.ritual.banquet,world.ritual.seal,world.trial.cache_opened,world.combat.is_clear(&"O")]
		6: done_flags = [world.cycle.cleared.has("J")]
		7: done_flags = [world.refuge.farewells.size() == 5]
	for i in _branch_rows.size():
		var widgets: Dictionary = _branch_rows[i]
		var done: bool = i < done_flags.size() and done_flags[i]
		if widgets.done == done: continue
		widgets.done = done
		widgets.title.text = ("✓ " if done else "↳ ") + BRANCHES[host.level_id][i][1]
		widgets.button.visible = done
		widgets.button.set_pressed_no_signal(false)
		widgets.button.text = "▸"
		widgets.detail.visible = not done
