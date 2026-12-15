extends "res://scenes/dungeon/enemy_trial.gd"

const Catalog = preload("catalog.gd")
const HINTS := [
	"走近投料台，留意工匠压低的料斗。",
	"缩爪后直线翻滚。横移躲开，别踩余火。",
	"躲过冲撞或第二拳，在收招时打出双倍伤害。",
	"立柱可挡黑火。紫焰落空后会沿原路返回。",
]

func _init() -> void:
	_catalog = Catalog
	_hints = HINTS
	_title = "深渊兵工厂"
	_prefix = "l6:trial:"
	arena = preload("arena.gd").new()
	encounter = preload("encounter.gd").new()

func _finish_boss() -> void:
	_state.text = "停炉"
	_say("守灯者", Catalog.DIALOGUE.keeper)

func _after_boss_line() -> void:
	_line.text = "白鸦「" + Catalog.DIALOGUE.raven + "」"
