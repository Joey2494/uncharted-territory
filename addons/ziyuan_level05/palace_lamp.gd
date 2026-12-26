extends Node3D
signal light_changed(charge: float)
const Art = preload("art.gd")
@export_range(0, 1, 0.05) var charge := 1.0
var _flame: MeshInstance3D
var _light: OmniLight3D
const WARN_SECONDS := 3.0
var lifetime := 0.
var warning := false
var _tone: AudioStreamPlayer
var _age := 0.

func start_timer(seconds: float) -> void:
	lifetime = seconds
	if _tone == null:
		_tone = AudioStreamPlayer.new()
		_tone.stream = preload("res://assets/audio/sfx/universfield-combat-impact-352458.mp3")
		_tone.pitch_scale = .55
		_tone.volume_db = -10.
		add_child(_tone)
	_refresh()

func time_left() -> float: return charge*lifetime

func tick(delta: float) -> void:
	if lifetime <= 0. or charge <= 0.: return
	_age += delta
	charge = maxf(0., charge - delta/lifetime)
	_refresh()

func _ready() -> void:
	add_to_group("l5_lights")
	var gold := Art.material(Color("927847"), true)
	Art.rod(self, Vector3.ZERO, Vector3.UP * 1.5, 0.09, gold)
	Art.box(self, Vector3.UP * 0.08, Vector3(0.7, 0.16, 0.7), gold)
	Art.box(self, Vector3.UP * 1.55, Vector3(0.6, 0.09, 0.6), gold)
	Art.box(self, Vector3.UP * 2.15, Vector3(0.65, 0.11, 0.65), gold)
	for x in [-0.23, 0.23]:
		for z in [-0.23, 0.23]:
			Art.rod(self, Vector3(x, 1.6, z), Vector3(x, 2.1, z), 0.025, gold)
	_flame = Art.ellipsoid(self, Vector3.UP * 1.8, Vector3(0.19, 0.4, 0.19), Art.material(Color("ffe3a3"), false, true))
	_light = OmniLight3D.new()
	_light.position.y = 1.85
	_light.light_color = Color("ffe1a0")
	_light.omni_range = 4.5
	add_child(_light)
	_refresh()

func is_lit() -> bool: return charge > 0.

func drain_light(amount: float) -> void:
	if not can_process() or amount <= 0: return
	# 朝贡只能把宫灯抽到预警线，最后三秒始终留给玩家补灯。
	var floor_charge := minf(charge,WARN_SECONDS/lifetime) if lifetime>0. else 0.
	# 同一次朝贡吸走相同秒数，东西灯不会因容量不同而被同时抽空。
	var loss := amount*10./lifetime if lifetime>0. else amount
	charge = maxf(floor_charge, charge - loss)
	_refresh()
	light_changed.emit(charge)

func rekindle() -> bool:
	if not can_process() or charge >= 1: return false
	charge = 1
	_refresh()
	light_changed.emit(charge)
	return true

func _refresh() -> void:
	var near_out := lifetime>0. and is_lit() and time_left()<=WARN_SECONDS+.001
	if near_out and not warning and _tone: _tone.play()
	warning = near_out
	var pulse := .42+.32*sin(12.*_age) if warning else 1.
	if _flame != null:
		_flame.visible = is_lit()
		_flame.scale = Vector3.ONE*pulse
	if _light != null:
		_light.light_energy = (1.55*pulse if is_lit() else 0.) if lifetime>0. else charge*.95
