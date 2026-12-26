extends Node
## Maps build their geometry and actors before the first door opens. Restrict
## live lights and particles to the local set without destroying room state.
var world: Node3D
var _player: Node3D
var _ambient: Array[WeakRef] = []
var _creatures: Array[WeakRef] = []
var _last := Vector3.INF
var _cells: Array[Rect2] = []
var _assigned := {}
var _sun: Array[DirectionalLight3D] = []
var _settings: RefCounted
var _delay := 0.0

func bind(map: Node3D) -> void:
	world = map
	_player = world.get_node("Player")
	_settings = get_node("/root/GameSettings").data
	_settings.changed.connect(_quality)
	for light in world.find_children("*","Light3D",true,false):
		if light is DirectionalLight3D:
			_sun.append(light)
			light.set_meta("authored_shadow",light.shadow_enabled)
		else:
			light.set_meta("authored_shadow",light.shadow_enabled)
			_ambient.append(weakref(light))
	for kind in ["GPUParticles3D","CPUParticles3D"]:
		for emitter in world.find_children("*",kind,true,false):
			_ambient.append(weakref(emitter))
	# Use the same physical rectangles as room progression. Corridor torches
	# outside those rectangles have a small local range on both approaches.
	var enemies := world.get_node_or_null("Enemies")
	if enemies:
		for enemy in enemies.get_children():
			if enemy is CharacterBody3D and enemy.has_method("is_encounter_active"):
				_creatures.append(weakref(enemy))
	for group in ["Rooms","Regions"]:
		var container := world.get_node_or_null(group)
		if not container: continue
		for area in container.get_children():
			if area.has_method("get_world_bounds"):
				_cells.append(area.get_world_bounds())
	for link in _ambient:
		var fx: Node3D = link.get_ref()
		_assigned[link] = _cell_at(fx.global_position)
	for group in ["Layout","Rooms","Regions","Stations","Barriers","CombatGates","Gates"]:
		var container := world.get_node_or_null(group)
		if not container: continue
		for node: MeshInstance3D in container.find_children("*","MeshInstance3D",true,false):
			if node.mesh == null: continue
			var bounds := node.global_transform * node.get_aabb()
			if bounds.get_longest_axis_size() > 5.0: continue
			if node.visibility_range_end == 0.0:
				node.visibility_range_end = 30
				node.visibility_range_end_margin = 2
			# Sub-pixel relief, thin floor inlays and paving never need a
			# second rendering pass as shadow casters.
			if bounds.size.y < .23 or bounds.get_longest_axis_size() < .48:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Consolidated level meshes can span several rooms. Keep their lighting,
	# but avoid re-submitting entire distant sets to the sun shadow pass.
	_quality([])
	_refresh()

func _cell_at(pos: Vector3) -> int:
	for i in _cells.size():
		if _cells[i].has_point(Vector2(pos.x,pos.z)): return i
	return -1

func _quality(_keys: Variant) -> void:
	# High keeps the sun and local shadow maps. The other presets keep
	# directional lighting and the baked shading on architectural surfaces.
	for sun in _sun:
		sun.shadow_enabled = sun.get_meta("authored_shadow") and _settings.quality == "high"
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 23.0 if _settings.quality == "medium" else 30.0
	for link in _ambient:
		var fx = link.get_ref()
		if fx is Light3D: fx.shadow_enabled = fx.get_meta("authored_shadow") and _settings.quality == "high"

func _physics_process(delta: float) -> void:
	_delay -= delta
	if _delay > 0.0: return
	_delay = 0.12
	if _last.distance_squared_to(_player.global_position) > 1.0: _refresh()

func _refresh() -> void:
	_last = _player.global_position
	var here := _cell_at(_last)
	for ref in _creatures:
		var unit: Node3D = ref.get_ref()
		if not is_instance_valid(unit): continue
		var far := unit.global_position.distance_squared_to(_last) > 18.0 * 18.0
		var distant: bool = far and not unit.is_encounter_active()
		if distant and unit.visible:
			unit.set_meta("asleep_beyond_view",true)
			unit.hide()
		elif not distant and unit.has_meta("asleep_beyond_view"):
			unit.remove_meta("asleep_beyond_view")
			unit.show()
	for link in _ambient:
		var fx = link.get_ref()
		if not is_instance_valid(fx): continue
		var area: int = _assigned[link]
		var far := _last.distance_squared_to(fx.global_position) > 16.0*16.0
		if here != -1 and area != -1 and area != here: far = true
		if far and not fx.has_meta("dormant_mode"):
			fx.set_meta("dormant_mode",[fx.visible,fx.process_mode])
			fx.hide()
			fx.process_mode = PROCESS_MODE_DISABLED
		elif not far and fx.has_meta("dormant_mode"):
			var original: Array = fx.get_meta("dormant_mode")
			fx.visible = original[0]
			fx.process_mode = original[1]
			fx.remove_meta("dormant_mode")
