extends SceneTree
## 开场动画对白归属回归：旁白与烬伯对白分通道字幕、speaker 一一对应、口型同步。
const REEL := preload("res://scenes/cinematics/ObservatoryOpeningReel.tscn")
const JOURNEY := preload("res://scenes/cinematics/first_journey.gd")

const NARRATION_LINES := [
	"这个世界的太阳，不在天空。",
	"它是一盏点燃在山顶观测站里的圣灯，照耀了王国一千年。",
	"直到一百年前，熄灯之夜降临。",
	"圣灯熄灭，王国陷入了漫长的黑暗。",
	"百年后 · 瓦解的王国",
	"百年长夜，吞没了整个王国。",
	"只有一座小镇，还没有放弃最后的灯火。",
	"那里，是余烬镇。"
]
const KEEPER_LINES := [
	"燃料只够再撑几夜。",
	"拿好这张旧路线图。白鸦修补过它。",
	"山上还有火。穿过北门，去找星煤和灯机。",
	"带着火种上山，试着重新点亮圣灯。"
]

var reel: Control
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func frames(n := 4) -> void:
	for i in n: await process_frame

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	reel = REEL.instantiate()
	root.add_child(reel)
	await frames(6)
	reel.set_process(false)
	var subtitle: Label = reel.get_node("%Subtitle")
	var narration: Label = reel.get_node("%Narration")
	check(narration != null, "存在独立旁白字幕控件")
	if narration == null:
		print("OPENING_REEL: ", failures, " failures")
		quit(1)
		return

	for cue: Dictionary in reel.EMBER_CUES + reel.FIREBEARER_CUES:
		check(cue.has("text") and cue.has("subtitle"), "cue 含正文与时间窗：" + str(cue.get("text")))
		var window: Vector4 = cue.subtitle
		check(window.x < window.y and window.y < window.z and window.z < window.w,
			"字幕时间窗有序：" + str(cue.get("text")))
		check(not String(cue.text).contains("烬伯"), "说话人名不写入正文：" + str(cue.get("text")))
	for cue: Dictionary in reel.EMBER_CUES:
		check(String(cue.get("speaker", "")).is_empty(), "余烬镇段归旁白、不显示人物名：" + str(cue.get("text")))
	for cue: Dictionary in reel.FIREBEARER_CUES:
		check(String(cue.get("speaker", "")) == reel.KEEPER_NAME, "灯房对白明确归属烬伯：" + str(cue.get("text")))

	var duration: float = reel._firebearer_end() + JOURNEY.DURATION
	var seen_narration := {}
	var seen_dialogue := {}
	var obscured: Array[float] = []
	var time := 0.0
	while time <= duration:
		reel._elapsed = time
		reel._present()
		if time > 1.1 and reel._veil.color.a > 0.9:
			obscured.append(snappedf(time, 0.1))
		var narr: float = narration.modulate.a
		var dial: float = subtitle.modulate.a
		check(not (narr > 0.02 and dial > 0.02), "旁白与对白不在同一时刻显示 @%.2f" % time)
		if dial > 0.02:
			check(String(subtitle.text).begins_with("烬伯："), "对白字幕显示烬伯名称 @%.2f" % time)
			seen_dialogue[String(subtitle.text)] = true
		if narr > 0.02:
			check(not String(narration.text).contains("烬伯"), "旁白字幕不出现人物名 @%.2f" % time)
			seen_narration[String(narration.text)] = true
		time += 0.1

	check(obscured.is_empty(), "序章在首次淡入后保留画面，黑屏时间点：" + str(obscured))

	for line: String in NARRATION_LINES:
		check(seen_narration.has(line), "旁白字幕逐字保留且不署名：" + line)
	for line: String in KEEPER_LINES:
		check(seen_dialogue.has("烬伯：" + line), "烬伯对白逐字保留并署名：" + line)

	reel._switch_stage(reel.EMBER_STAGE)
	reel._present_embers(2.0)
	var ember_keeper: Node3D = reel._stage._keeper
	check(ember_keeper._mouth.scale.y <= 0.013, "旁白段烬伯闭口（口型不随旁白播放）")

	reel._switch_stage(reel.FIREBEARER_STAGE)
	var mouth_opens := false
	for i in 20:
		reel._present_firebearer(4.6 + i * 0.15)
		var lantern_keeper: Node3D = reel._stage._tower._keeper
		if lantern_keeper._mouth.scale.y > 0.014:
			mouth_opens = true
			break
	check(mouth_opens, "烬伯对白段口型随台词张合")

	print("OPENING_REEL: ", failures, " failures")
	quit(1 if failures else 0)
