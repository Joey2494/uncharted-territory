extends SceneTree
## Run with a real display driver and isolated profile. Fresh scene per sample.
const POINTS := {2:[Vector2(0,-6),Vector2(0,-24),Vector2(23,-26)],3:[Vector2(0,24),Vector2(0,2),Vector2(-25,0)]}
func _initialize() -> void: _sample.call_deferred()

func _sample() -> void:
	if DisplayServer.get_name() == "headless":
		print("Use a real display driver to measure frame time.")
		quit(2)
		return
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1280,720)
	print("GPU ",RenderingServer.get_video_adapter_name(),"  ",Engine.get_version_info().string,"  ",root.size,"  ",root.get_node("GameSettings").data.quality)
	for level in POINTS:
		for i in 3:
			change_scene_to_file("res://scenes/dungeon/Level%02dRun.tscn" % level)
			await scene_changed
			var host := current_scene
			host._on_run_started()
			host._player._invulnerability_remaining = 1000
			if level == 2 and i == 2:
				# Walk the prerequisite state through real combat deaths and the
				# required paper. Otherwise the relay is only an inactive set.
				host._player.global_position = Vector3(0,0.05,-24)
				for n in 90: await physics_frame
				for unit in host._dungeon.get_node("Enemies").get_children():
					if str(unit.name).begins_with("Hub"): unit.take_damage(999)
				for n in 4: await process_frame
				if host._story.reader.is_open():
					await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self,host._story.reader)
			var p: Vector2 = POINTS[level][i]
			host._player.global_position = Vector3(p.x,0.05,p.y)
			for n in 100: await physics_frame
			if paused:
				print("SAMPLE blocked by story")
				quit(1)
				return
			if i == 2:
				var combat: bool = host._dungeon.is_combat_active() if host._dungeon.has_method("is_combat_active") else (host._dungeon._active_room == &"C" if level == 3 else host._dungeon.progress.get_remaining_enemies(&"l2_relay")>0 and host._dungeon._encounters[&"l2_relay"]._active)
				if not combat:
					print("SAMPLE: no active combat in ",level,"C")
					quit(1)
					return
			var samples: Array[float] = []
			var start := Time.get_ticks_usec()
			var streak := 0
			var worst := 0
			var drawn := 0
			var faces := 0
			for frame in 180:
				if frame % 15 == 0:
					Input.action_release("move_left")
					Input.action_release("move_right")
					Input.action_press("move_right" if frame % 30 == 0 else "move_left")
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				var ms := (now-start)/1000.0
				samples.append(ms)
				start = now
				drawn += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				faces += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
				streak = streak+1 if ms > 16.7 else 0
				worst = maxi(worst,streak)
			Input.action_release("move_left")
			Input.action_release("move_right")
			samples.sort()
			print("SAMPLE ",level,"ABC"[i]," p50=",snappedf(samples[89],.01)," p95=",snappedf(samples[170],.01)," longest=",worst," draws=",drawn/180," faces=",faces/180," room=",host._dungeon.get_current_room_id()," paused=",paused)
	quit()
