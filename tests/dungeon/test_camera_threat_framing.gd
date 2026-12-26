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
		var warnings := 0
		var visible_attacks := 0
		var ticks := 18000 if size.x > size.y else 96
		for tick in ticks:
			enemy.active = tick % 16 >= 8
			camera._process(STEP)
			var point := enemy.global_position + Vector3.UP
			var in_view := camera.is_position_in_frustum(point)
			if enemy.active and in_view: visible_attacks += 1
			var arrow := not camera._edge_markers.is_empty() and camera._edge_markers[0].visible
			# An artificial stationary attacker 10 m away cannot fit the portrait
			# frustum. Verify the visible warning and its immediate cancellation.
			if arrow:
				warnings += 1
				var label: Label = camera._edge_markers[0]
				all_ok = all_ok and label.text == "▶" and Rect2(Vector2.ZERO,Vector2(size)).encloses(label.get_rect())
			all_ok = all_ok and arrow == (enemy.active and not in_view) and camera._distance == 15.0
			attack_visible = attack_visible and (not enemy.active or in_view or arrow)
			maximum = maxf(maximum, camera.fov)
			minimum = minf(minimum, camera.fov)
		# Square view pans far enough to bring the target into the frame.
		# Check both transitions and account for every active frame once.
		all_ok = all_ok and warnings + visible_attacks == ticks / 2
		if size.x > size.y:
			all_ok = all_ok and warnings == 0
		elif size.x == size.y:
			all_ok = all_ok and warnings > 0 and visible_attacks > 0
		else:
			all_ok = all_ok and warnings == 48
		enemy.position = Vector3(4,0,-2.5)
		enemy.active = true
		for tick in 60:
			camera._process(STEP)
			all_ok = all_ok and camera.is_position_in_frustum(enemy.global_position + Vector3.UP)
		enemy.active = false
		for tick in 200: camera._process(STEP)
		var drift := maximum - minimum
		all_ok = all_ok and drift < 1.25 and attack_visible and absf(camera.fov - 60.0) < 0.15
		print("CAMERA_THREAT %s frames=%d fov_variation=%.2f cleared_fov=%.2f attack_visible=%s arrows=%d in_view=%d ok=%s" % [size, ticks, drift, camera.fov, attack_visible, warnings, visible_attacks, all_ok])
		viewport.queue_free()
		await process_frame
	quit(0 if all_ok else 1)
