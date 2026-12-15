extends Node3D
## Pure rig for both the actor and the collection viewer.
const Art = preload("art.gd")
@export var enemy_id := "night_smith"
var preview_motion := false
var body: Node3D
var base: Node3D
var legs: Array[Node3D] = []
var cracked := false
var _clock := 0.0
var _stride := 0.0
var _split := 0.0
var _art := Art.new()

func _ready() -> void:
	body = Art.joint(self, "Body", Vector3.ZERO)
	match enemy_id:
		"night_smith":
			legs = _art.legs(self, false)
			_art.smith(body)
		"charred_knight":
			legs = _art.legs(self, true)
			_art.knight(body)
		"slag_beast": _art.beast(body)
		"night_furnace":
			base = Art.joint(self, "Base", Vector3.ZERO)
			_art.furnace(body, base)
	pose(0, 0, 0, 0)
	set_process(preview_motion)

func _process(delta: float) -> void:
	pose(0, 0, 0, delta)

func pose(phase: int, t: float, speed: float, delta: float, move := "") -> void:
	_clock += delta
	_stride += delta * speed * 3.7
	var walking := minf(1, speed / 2.0)
	var breathe := sin(_clock * 3.4)
	var step := sin(_stride) * walking
	var wind := smoothstep(0.0, 0.95, t) if phase == 1 else 0.0
	var active := phase == 2
	var recover := 1.0 - smoothstep(0.0, 0.85, t) if phase == 3 else 0.0
	var heat := wind + (1.0 if active else recover * 0.4)
	_art.heat.emission_energy_multiplier = 1.15 + 0.15 * breathe + heat * 2.8
	for i in legs.size():
		legs[i].rotation.x = step * (0.47 if i == 0 else -0.47)
	match enemy_id:
		"night_smith":
			var feed := (sin(_clock * 3.2) + 1.0) * 0.5 if phase == 0 else 0.0
			var thrust := sin(t * PI) if active else 0.0
			var lean := smoothstep(0.0, 0.42, t) if active else recover
			if active: wind = 1.0 - lean
			body.position.y = 0.88 + 0.035 * absf(step) - wind * 0.14 + thrust * 0.12
			body.rotation.x = -0.16 - feed * 0.17 + wind * 0.39 - 0.49 * lean
			$Body/Arms.rotation.x = 0.05 + feed * 0.59 - wind * 0.44 + thrust * (1.42 if move == "scoop" else 0.97)
			$Body/Mask.rotation.x = feed * 0.3 - wind * 0.36
		"slag_beast":
			var curl := 1.0 if active else wind + recover
			body.position.y = 0.72 + 0.09 * curl + 0.036 * (breathe + absf(step))
			body.rotation.x = -t * TAU * 2 if active else wind * 0.39
			body.rotation.z = step * 0.083
			$Body/Limbs.scale = Vector3.ONE * (1.0 - 0.71 * curl)
			$Body/Limbs/Head.rotation.x = -0.14 + 0.15 * breathe
		"charred_knight":
			var ram := move == "ram"
			var hit := 1.0 if active and ram else 0.0
			body.position.y = 1.0 + 0.046 * absf(step) - 0.13 * (wind + recover)
			body.rotation.x = 0.04 * breathe - 0.46 * hit - 0.33 * recover
			body.rotation.y = (wind * 0.52 - hit * 0.58) if ram else 0.0
			for i in 2:
				var arm: Node3D = $Body/Left if i == 0 else $Body/Right
				var punch := 0.0
				if active and not ram:
					punch = sin(PI * clampf((t * 1.02 - i * 0.72) / 0.3, 0, 1))
				arm.rotation.x = 0.14 + 0.15 * step * (1 if i == 0 else -1) - wind * 0.43 + punch * 1.51 + hit * 0.97
				arm.position.z = -0.44 * punch
				arm.position.x = (-1 if i == 0 else 1) * (0.635 - 0.32 * punch)
		"night_furnace":
			if cracked: _split = move_toward(_split, 1.0, delta * 2.8)
			var open := heat * 0.18 + 0.79 * smoothstep(0.0, 1.0, _split)
			# The vents turn violet before a returning orb. The eye follows the seven shots.
			_art.heat.emission = Color("ac39ec") if move == "reflux" and (phase == 1 or active) else _art.heat.albedo_color
			var gaze := 0.0
			if move == "gaze":
				gaze = lerpf(1.0, -1.0, t) if active else wind - recover
			$Body/Mouth/Eye/Iris.position.x = gaze * 0.28
			$Body/Mouth/ShellL.position.x = -open
			$Body/Mouth/ShellR.position.x = open
			$Body/Mouth.position.z = -1.1 + wind * 0.16 - (0.22 if active else 0.0)
			$Body/Mouth/Eye.scale.y = 1.0 + 0.11 * breathe + heat * 0.15
			$Body/Mouth.rotation.z = sin(t * TAU) * 0.15 if active and move == "gaze" else 0.0
			body.position.y = 0.026 * breathe - wind * 0.13

func crack(immediate := false) -> void:
	cracked = true
	$Body/Mouth/Grate.hide()
	$Body/Mouth/Eye.show()
	if immediate:
		_split = 1.0
		pose(0, 0, 0, 0)

func fall() -> void:
	var tween := create_tween()
	if base == null:
		tween.tween_property(self, "rotation:x", -PI * 0.5, 0.4)
		return
	$Body/Mouth/Grate.hide()
	$Body/Mouth/Eye.hide()
	for mat: StandardMaterial3D in [_art.heat, _art.gold]:
		mat.emission_enabled = false
		mat.albedo_color = Color("322d39")
	tween.tween_property(body, "position:y", -0.28, 0.68)
	# Only memories escape. Leave the cold machine behind.
	for i in 12:
		var at := Vector3(sin(i * 2.4), 1.7, -1.7 + 0.32 * cos(i))
		var mote := Art.ellipsoid(body, at, Vector3(0.095, 0.21, 0.095), Art.material(Color("fff0bc"), false, true))
		var rise := mote.create_tween()
		rise.tween_property(mote, "position", at + Vector3(0.5 * cos(i), 2.4 + 0.14 * i, -0.55), 1.1 + i * 0.1)
		rise.parallel().tween_property(mote, "scale", Vector3.ONE * 0.001, 1.1 + i * 0.1)
		rise.tween_callback(mote.queue_free)
