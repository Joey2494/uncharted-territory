extends RefCounted
## 夜班底片柜。本局的听录音位置和玩家笔记随灯台保留，录音本身不修改候选表。

const CABINETS := ["甲", "乙", "丙", "丁"]
const POSITIONS := ["甲1", "甲2", "甲5", "乙1", "乙2", "乙3", "丙3", "丙4", "丁4", "丁6"]
const TRANSCRIPTS := [
	"保管员：“只凭柜号，我不能定。但在我开口前，我就知道你也不能定。”",
	"冲洗员：“听了你这一句，我现在能定了。”",
	"保管员：“那我现在也能定了。”",
]
const RECORDINGS := [
	preload("res://assets/audio/voice/night_shift/keeper_first.wav"),
	preload("res://assets/audio/voice/night_shift/developer.wav"),
	preload("res://assets/audio/voice/night_shift/keeper_last.wav"),
]
const HINTS := [
	"先看整张柜表，找出只出现一次的槽号。哪几个柜的保管员敢说对方一定猜不到？",
	"下一位说话时，只看当时仍可能的柜位。留意他掌握的是柜号还是槽号。",
]

var found := false
var heard := -1
var hint_count := 0
var selected := -1
var selecting := false
var feedback := ""
var crossed := 0
var _history: Array[int] = []
var _voice: AudioStreamPlayer

## 位掩码只保存十个柜位的划除状态；清空也是一次可撤销的编辑。
func is_crossed(index: int) -> bool:
	return (crossed & (1 << index)) != 0

func operate(action: StringName, index: int) -> bool:
	if found:
		return false
	match action:
		&"replay":
			if index >= 0 and index < TRANSCRIPTS.size():
				heard = index
				feedback = ""
				if is_instance_valid(_voice):
					_voice.stream = RECORDINGS[index]
					_voice.play()
		&"mark_mode", &"select_mode":
			selecting = action == &"select_mode"
			feedback = ""
		&"cabinet_slot":
			if index < 0 or index >= POSITIONS.size():
				return false
			feedback = ""
			if selecting:
				if is_crossed(index):
					feedback = "这个柜位已划除。切回划除模式，再点一次即可恢复。"
				else:
					selected = index
			else:
				_history.append(crossed)
				crossed ^= 1 << index
		&"cabinet_undo":
			if not _history.is_empty():
				crossed = _history.pop_back()
			feedback = ""
		&"cabinet_clear":
			if crossed != 0:
				_history.append(crossed)
				crossed = 0
			feedback = ""
		&"cabinet_hint":
			hint_count = mini(hint_count + 1, HINTS.size())
			feedback = HINTS[hint_count - 1]
		&"cabinet_submit":
			if selected >= 0 and not is_crossed(selected):
				found = POSITIONS[selected] == "丙4"
				if found:
					if is_instance_valid(_voice):
						_voice.stop()
					return true
				feedback = "%s 的封套里没有合影原片。可以重听通话，再选一次。" % POSITIONS[selected]
	return false

## 同一列对应同一槽号，空位保留间距，方便逐列核对两位值班员掌握的信息。
func build_view(bench) -> void:
	if not is_instance_valid(_voice):
		_voice = AudioStreamPlayer.new()
		_voice.name = "NightShiftRecording"
		bench.add_child(_voice)
		bench.shade.hidden.connect(_voice.stop)
	bench.title.text = "遗失底片的柜位"
	bench.note.text = "合影原片只在下表的一格。保管员只知道柜号，冲洗员只知道槽号。两人都看过整张表，听得到之前的通话，且都说真话。"
	var subtitle: String = TRANSCRIPTS[heard] if heard >= 0 else "按顺序听三段交班通话，可随时重放。"
	bench.line.text = subtitle + ("\n" + feedback if not feedback.is_empty() else "")
	var tapes: HBoxContainer = bench._row()
	for i in TRANSCRIPTS.size():
		bench._button(tapes, ["① 保管员", "② 冲洗员", "③ 保管员"][i], &"replay", i)
	var tools: HBoxContainer = bench._row()
	var mark_button: Button = bench._button(tools, "划除 / 恢复", &"mark_mode")
	mark_button.toggle_mode = true
	mark_button.set_pressed_no_signal(not selecting)
	var select_button: Button = bench._button(tools, "选择原片", &"select_mode")
	select_button.toggle_mode = true
	select_button.set_pressed_no_signal(selecting)
	bench._button(tools, "撤销", &"cabinet_undo").disabled = _history.is_empty()
	bench._button(tools, "清空划除", &"cabinet_clear").disabled = crossed == 0
	for cabinet: String in CABINETS:
		var row: HBoxContainer = bench._row()
		for slot in range(1, 7):
			var address := cabinet + str(slot)
			var index := POSITIONS.find(address)
			if index == -1:
				var gap := Control.new()
				gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(gap)
			else:
				var mark := "× " if is_crossed(index) else ("◆ " if selected == index else "")
				bench._button(row, mark + address, &"cabinet_slot", index)
	var bottom: HBoxContainer = bench._row()
	var can_submit := selected >= 0 and not is_crossed(selected)
	var submit_label := "取出 %s 原片" % POSITIONS[selected] if can_submit else "先选择原片"
	bench._button(bottom, submit_label, &"cabinet_submit").disabled = not can_submit
	bench._button(bottom, "提示 %d/%d" % [hint_count, HINTS.size()], &"cabinet_hint")
	bench._button(bottom, "离台", &"close")
