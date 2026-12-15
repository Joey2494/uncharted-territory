extends Node3D
## A model-only rig for combat, cards and the gallery. No hitboxes or timers in previews.
const Art = preload("art.gd")
var enemy_id := "faceless_shade"
var preview_motion := false
var body: Node3D
var _art := Art.new()
var _clock := 0.0
var _stride := 0.0
var _wounded := false

func _ready() -> void:
	body = Art.joint(self, "Body", Vector3.ZERO)
	match enemy_id:
		"faceless_shade": _art.shade(body)
		"light_devourer": _art.devourer(body)
		"shadow_elder": _art.elder(body)
		"hui": _art.hui(body)
	pose(0, 0, 0, 0)
	set_process(preview_motion)

func _process(delta: float) -> void:
	pose(0, 0, 0, delta)

func pose(phase: int, t: float, speed: float, delta: float, move := "") -> void:
	_clock += delta
	_stride += speed * delta * 3.4
	var breath := sin(_clock * 2.6)
	var wind := smoothstep(0.0, 0.8, t) if phase == 1 else 0.0
	var release := sin(t * PI) if phase == 2 else 0.0
	var recovery := 1.0 - smoothstep(0.0, 0.85, t) if phase == 3 else 0.0
	var reach := (1.0 - smoothstep(0.0, 0.35, t)) if phase == 2 else 0.0
	var gather := wind + reach
	var swing := (1.0 - reach) if phase == 2 else recovery
	_art.frost.set_shader_parameter("pulse", gather + release)
	_art.iris.set_shader_parameter("pulse", gather * 0.9 + release * 0.35)
	match enemy_id:
		"faceless_shade":
			var walk := sin(_stride) * minf(1, speed / 3)
			body.position.y = 0.87 + absf(walk) * 0.055 - 0.12 * gather
			body.rotation.x = -0.1 + 0.32 * gather - 0.54 * swing
			$Body/Face.rotation.z = breath * 0.13 + gather * 0.42
			$Body/Face/Jaw.position.y = -0.205 - gather * 0.26
			$Body/FootL.rotation.x = walk * 0.62
			$Body/FootR.rotation.x = -walk * 0.62
			$Body/HandL.rotation.x = 0.09 - walk * 0.38 + swing * 1.47
			$Body/HandR.rotation.x = 0.09 + walk * 0.38 + swing * 1.47
			$Body/HandL.rotation.z = -gather * 0.84
			$Body/HandR.rotation.z = gather * 0.84
		"light_devourer":
			var fold := gather + release * 0.38
			var flap := sin(_clock * 8) * 0.49 * (1.0-fold) + fold * 1.28
			body.position.y = 1.35 + 0.106 * breath + gather * 0.34 - release * 0.36
			body.rotation.x = -0.19 + wind * 0.29 - release * (1.07 if move == "dive" else 0.48)
			$Body/WingL.rotation.y = -flap
			$Body/WingR.rotation.y = flap
			$Body/WingL.rotation.z = -0.1 * breath + release * 0.51
			$Body/WingR.rotation.z = -$Body/WingL.rotation.z
		"shadow_elder":
			body.position.y = 1.55 + 0.09 * breath + gather * 0.12
			$Body/Hood.rotation.x = -0.11 + 0.23 * gather - 0.3 * swing
			var raise := 0.09 * breath + gather * 0.77 - swing * 0.39
			$Body/SleeveL.rotation.z = -raise
			$Body/SleeveR.rotation.z = raise
			$Body/SleeveL.rotation.y = -swing * 0.92
			$Body/SleeveR.rotation.y = swing * 0.92
		"hui":
			body.position.y = 0.13 + 0.072 * breath + 0.14 * gather
			$Body/Sky.rotation.z = _clock * (0.15 if _wounded else 0.075)
			# Lift the mask towards the overhead combat camera, even during the downswing.
			$Body/Crown.rotation.x = 0.22 + gather * 0.23 - swing * 0.23
			$Body/Crown.rotation.y = (gather - swing) * 0.78 if move == "crescent" else 0.12 * breath
			var spread := gather * 0.81 - 0.38 * swing + 0.074 * breath + (0.24 if _wounded else 0.0)
			$Body/MantleL.rotation.z = -spread
			$Body/MantleR.rotation.z = spread
			$Body/Heart.scale = Vector3.ONE * (1.0 + 0.13 * breath + release * 0.25)
			var gap := 0.42 if _wounded else 0.0
			$Body/ShellL.position.x = -gap - 0.16 * gather
			$Body/ShellR.position.x = -$Body/ShellL.position.x

func wound() -> void:
	_wounded = true
	$Body/FissureL.show()
	$Body/FissureR.show()
	_art.plume.set_shader_parameter("rim", Color("c69aff"))
	_art.dusk.set_shader_parameter("rim", Color("9265e7"))

func fall() -> void:
	var tween := create_tween().set_parallel()
	if enemy_id != "hui":
		tween.tween_property(body, "scale", Vector3(0.04,0.09,0.04), 0.61)
		tween.tween_property(body, "position:y", 0.09, 0.65)
		return
	# The shell yields, not the life behind it.
	for node in [$Body/ShellL, $Body/ShellR, $Body/FissureL, $Body/FissureR]:
		node.hide()
	_art.plume.set_shader_parameter("rim", Color("7fe7eb"))
	_art.dusk.set_shader_parameter("rim", Color("5baad0"))
	tween.tween_property($Body/Crown, "rotation:x", -0.58, 1.1)
	tween.tween_property($Body/Heart, "scale", Vector3.ONE * 1.55, 1.4)
	tween.tween_property($Body/MantleL, "rotation:z", 0.48, 1.2)
	tween.tween_property($Body/MantleR, "rotation:z", -0.48, 1.2)
	for i in 18:
		var at := Vector3(0,1.51,-1.16)
		var mote := Art.spark(body, at, 0.093, _art.moon)
		var drift := mote.create_tween()
		drift.tween_interval(i * 0.095)
		drift.tween_property(mote, "position", at + Vector3(2.9*sin(i*2.4), 2.8+cos(i), -1.8), 2.1)
		drift.parallel().tween_property(mote, "scale", Vector3.ONE * 0.02, 2.1)
		drift.tween_callback(mote.queue_free)
