extends SceneTree
## 窄屏中守卫反复失去目标时，保留战斗构图短暂跨过间隙。

const CAMERA := preload("res://scenes/dungeon/fixed_follow_camera.gd")
const STEP := 1.0 / 60.0

class Threat extends Node3D:
	var active := true
	func is_camera_threat() -> bool:
		return active

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var all_ok := true
	for size in [Vector2i(1280, 720), Vector2i(720, 720), Vector2i(480, 800)]:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var world := Node3D.new()
		viewport.add_child(world)
		var player := CharacterBody3D.new()
		player.name = "Player"
		world.add_child(player)
		var camera := CAMERA.new()
		world.add_child(camera)
		camera.set_process(false)
		var enemy := Threat.new()
		enemy.position = Vector3(10, 0, -2.5)
		world.add_child(enemy)
		enemy.add_to_group("camera_targets")
		for tick in 120: camera._process(STEP)
		var maximum := camera.fov
		var minimum := maximum
		var attack_visible := true
		for tick in 96:
			enemy.active = tick % 16 >= 8
			camera._process(STEP)
			var point := enemy.global_position + Vector3.UP
			attack_visible = attack_visible and (not enemy.active or camera.is_position_in_frustum(point))
			maximum = maxf(maximum, camera.fov)
			minimum = minf(minimum, camera.fov)
		enemy.active = false
		for tick in 200: camera._process(STEP)
		var drift := maximum - minimum
		all_ok = all_ok and drift < 1.25 and attack_visible and absf(camera.fov - 60.0) < 0.15
		print("CAMERA_THREAT %s fov_variation=%.2f cleared_fov=%.2f attack_visible=%s" % [size, drift, camera.fov, attack_visible])
		viewport.queue_free()
		await process_frame
	quit(0 if all_ok else 1)
