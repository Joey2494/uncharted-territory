extends RefCounted
## 地印只在有效按键时推进。锁定后灯栓读取与残影记录相互独立。
const LEFT := [1,4,7]
const RIGHT := [3,9]
const DARK := [2,5,6,8]
var lit := {}
var pressed := {}
var beats: Array[int] = []
var echo := 0

func locked() -> bool: return lit.size() == 5
func done() -> bool: return pressed.size() == DARK.size()

func imprint(id:int) -> String:
	if done() or id < 1 or id > 9: return ""
	if locked():
		if id not in DARK: return "那是给外人看的亮灯。试试暗处的铜栓。"
		if pressed.has(id): return "这道栓已经压下。"
		pressed[id] = true
		return "铁函开启 · 安神灯阵已记入手记" if done() else "熄火栓 · %d / 4" % pressed.size()
	if id == 5:
		beats.clear()
		lit.clear()
		echo = 0
		return "「别看正中。」· 灯影已经散去，重新刻印。"
	echo = beats[-2] if beats.size() >= 2 else 0
	beats.append(id)
	if (id in LEFT and echo in RIGHT) or (id in RIGHT and echo in LEFT):
		lit[id] = true
		lit[echo] = true
		if locked(): return "五灯已定 ·「把暗着的四盏灯按下去。」"
		return "两侧相应 · 点亮 %d / 5" % lit.size()
	if id in DARK or echo in DARK: return "空印也走一拍，但不传火。对照灯谱里该亮的两侧。"
	if echo == 0: return "留影 %d / 2 · 第三拍开始，影子会回到两拍前。" % beats.size()
	return "两人站在同一侧了。下一拍影子在 %d。" % beats[-2]
