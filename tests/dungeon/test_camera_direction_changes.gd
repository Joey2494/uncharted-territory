extends SceneTree
## 在固定物理步长下用真实角色速度驱动正式镜头，测量碎步和急转的画面位移。
const CAMERA := preload("res://scenes/dungeon/fixed_follow_camera.gd")
const STEP := 1.0 / 60.0
var player := CharacterBody3D.new()
var camera := CAMERA.new()

func _initialize() -> void:
	run.call_deferred()

func step_motion(speed: float) -> void:
	await physics_frame
	player.velocity = Vector3.RIGHT * speed
	player.move_and_slide()
	camera._process(STEP)

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	player.name = "Player"
	world.add_child(player)
	world.add_child(camera)
	camera.set_process(false)
	var eye_height := camera.global_position.y
	var tap_min := camera.global_position.x
	var tap_max := tap_min
	for tick in 48:
		await step_motion(5.0 if tick % 4 < 2 else -5.0)
		tap_min = minf(tap_min, camera.global_position.x)
		tap_max = maxf(tap_max, camera.global_position.x)

	for tick in 80:
		await step_motion(5.0)
	var steady_lead := camera._focus.x - player.position.x
	var prior_speed := 5.0
	var peak_speed_change := 0.0
	for tick in 60:
		var prior_x := camera.global_position.x
		await step_motion(-5.0)
		var speed := (camera.global_position.x - prior_x) / STEP
		peak_speed_change = maxf(peak_speed_change, absf(speed - prior_speed))
		prior_speed = speed
	var reversed_lead := player.position.x - camera._focus.x
	for tick in 90:
		await step_motion(0.0)
	var rest_error := absf(camera._focus.x - player.position.x)
	var tap_swing := tap_max - tap_min
	print("CAMERA_DIRECTION_CHANGES tap_swing=%.4f peak_speed_change=%.4f lead=%.3f reversed_lead=%.3f rest_error=%.4f" % [tap_swing,peak_speed_change,steady_lead,reversed_lead,rest_error])
	var ok := tap_swing < 0.19 and peak_speed_change < 4.0
	ok = ok and steady_lead > 0.2 and reversed_lead > 0.2 and rest_error < 0.02
	ok = ok and is_equal_approx(camera.global_position.y,eye_height) and is_equal_approx(camera._distance,15.0)
	world.queue_free()
	await process_frame
	quit(0 if ok else 1)
