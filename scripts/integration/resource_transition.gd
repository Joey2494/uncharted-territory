extends RefCounted
const CACHE = preload("res://scripts/rendering/static_art_cache.gd")
const SCREEN = preload("res://scenes/ui/loading_screen.gd")
static var last_metrics := {}

static func change(tree: SceneTree, destination: String) -> Error:
	var started := Time.get_ticks_msec()
	var screen := SCREEN.new()
	screen.name = "LoadingScreen"
	tree.root.add_child(screen)
	last_metrics = {"destination":destination,"screen_setup_ms":Time.get_ticks_msec()-started}
	# Submit only after the first loading frame has had an opportunity to render.
	await screen.present()
	var resource_started := Time.get_ticks_msec()
	# Godot 4.7.2 can leak LoadTokens when its background loader runs nested preloads.
	# Load each stage after presenting the overlay so no resource worker outlives the scene tree.
	var resource := ResourceLoader.load(destination, "PackedScene")
	var scene := resource as PackedScene
	if scene == null:
		screen.queue_free()
		return ERR_CANT_OPEN if resource == null else ERR_CANT_CREATE

	# Optional art is genuine resource work. Missing bundles retain the procedural path.
	var cache_family := CACHE.family_for_scene(destination)
	var cache_path := CACHE.optional_path(destination)
	if not cache_path.is_empty():
		screen.set_progress(0.5)
		await screen.present()
		# Remember a failed optional load too, so the provider does not retry it.
		CACHE.prepared[cache_family] = ResourceLoader.load(cache_path)
	last_metrics.resource_ms = Time.get_ticks_msec()-resource_started
	screen.set_progress(1)
	# A real resource-complete frame reaches the display before blocking scene work.
	await screen.present()
	last_metrics.complete_frame_presented = 1.0 in screen.presented_ratios
	tree.paused = false
	var instantiation_started := Time.get_ticks_msec()
	var error := tree.change_scene_to_packed(scene)
	last_metrics.instantiate_ms = Time.get_ticks_msec()-instantiation_started
	if error == OK:
		var metrics: Dictionary = last_metrics
		tree.scene_changed.connect(func() -> void:
			metrics.scene_ready_ms = Time.get_ticks_msec()-instantiation_started
			screen.finish(),CONNECT_ONE_SHOT)
	else:
		CACHE.prepared.erase(cache_family)
		screen.queue_free()
	return error
