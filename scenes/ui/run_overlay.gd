extends Control
const InputKeys = preload("res://scripts/integration/game_controls.gd")
## 第一关暂停与指引界面。关卡状态及 SceneTree 暂停由 Main 管理。

signal resume_requested
signal restart_requested
signal shop_requested
signal backpack_requested

@onready var _modal: Control = $Modal
@onready var _resume: Button = %ResumeButton
@onready var _restart: Button = %RestartButton
@onready var _notice: Label = %Notice


func _ready() -> void:
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_restart.pressed.connect(func() -> void: restart_requested.emit())
	%ShopButton.pressed.connect(func() -> void: shop_requested.emit())
	%BackpackButton.pressed.connect(func() -> void: backpack_requested.emit())
	$VersionFooter.text = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	if $VersionFooter.text.is_empty():
		$VersionFooter.text = "开发版"


## 显示可用入口，并仅在进入模态面板时将键盘焦点移到继续按钮。
func update_view(_playing: bool, paused: bool, guide: bool) -> void:
	_modal.visible = paused or guide
	_notice.hide()
	_restart.visible = paused
	%ShopButton.visible = paused
	%BackpackButton.visible = paused
	%Title.text = "探索指引" if guide else "探索已暂停"
	%Body.text = (
		"%s 移动，按 %s 闪避。\n按 %s 攻击，按 %s 切换武器，按 %s 充能或换弹，按 %s 使用专属技能。\n\n按 %s 交互，按 %s 使用生命药剂，按 %s 使用强化符文，按 %s 激活守护。\n按 %s 查看地图，按 %s 查阅手记，按 %s 进入商店。\n\n清场后读完新出现的纸页，再通过房门。生命耗尽时，可从本关最近的存档点重试。" % [
			InputKeys.caps("W A S D"),InputKeys.key("dodge"),InputKeys.key("attack"),InputKeys.key("switch_weapon"),InputKeys.key("reload_weapon"),InputKeys.key("character_skill"),
			InputKeys.key("interact"),InputKeys.key("use_health_potion"),InputKeys.key("use_attack_rune"),InputKeys.key("use_guard_rune"),InputKeys.key("open_map"),InputKeys.key("open_journal"),InputKeys.key("open_shop")]
		if guide else "继续当前探索，或从入口重新开始。"
	)
	if _modal.visible:
		_resume.grab_focus()


## 切换失败时保留暂停界面，供玩家继续或重试。
func show_error(message: String) -> void:
	_notice.text = message
	_notice.show()
