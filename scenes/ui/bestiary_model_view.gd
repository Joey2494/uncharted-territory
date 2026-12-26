extends SubViewportContainer
## Isolated, visual-only model viewer. Never instantiate an enemy actor here.
const CATALOG := preload("res://data/enemy_codex.gd")
const DATA := preload("res://scenes/ui/bestiary_data.gd")
@export var portrait := false
var viewport: SubViewport
var pivot: Node3D
var model: Node3D
var camera: Camera3D
var _dragging := false
var _zoom := 1.0
var _front_yaw := PI

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE if portrait else Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW if portrait else Control.CURSOR_DRAG
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	pivot = Node3D.new()
	stage.add_child(pivot)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.7
	camera.position = Vector3(0, 2.7, 7)
	stage.add_child(camera)
	camera.look_at(Vector3(0, 1.3, 0))
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("a8b2c2")
	environment.environment.ambient_light_energy = 0.65
	stage.add_child(environment)
	_light(stage, Vector3(-45,-35,0), Color("ffe0ac"), 2.2)
	_light(stage, Vector3(-25,135,0), Color("8ab0c1"), 1.5)
	var pedestal := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 1.65
	disk.bottom_radius = 1.8
	disk.height = 0.14
	disk.radial_segments = 64
	pedestal.mesh = disk
	pedestal.position.y = -0.14
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("443b2a")
	brass.metallic = 0.75
	brass.roughness = 0.6
	pedestal.material_override = brass
	stage.add_child(pedestal)
	visibility_changed.connect(_set_active)
	resized.connect(_set_active)
	_set_active()

func _light(parent: Node, degrees: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = tint
	light.light_energy = energy
	parent.add_child(light)

func _set_active() -> void:
	if not is_node_ready(): return
	var active := is_visible_in_tree()
	viewport.render_target_update_mode = (SubViewport.UPDATE_ONCE if portrait else SubViewport.UPDATE_ALWAYS) if active else SubViewport.UPDATE_DISABLED
	pivot.process_mode = Node.PROCESS_MODE_INHERIT if active and not portrait else Node.PROCESS_MODE_DISABLED
	if not active: _dragging = false

func show_model(key: String, silhouette: bool) -> bool:
	for old in pivot.get_children():
		pivot.remove_child(old)
		old.queue_free()
	model = null
	var id := key.trim_prefix("campaign:")
	# KayKit rigs face +Z. Native creatures and dungeon models face -Z.
	var front := 0.0 if id in ["ruin_guard","gatekeeper"] else float(DATA.FRONT_YAWS.get(id, PI))
	_front_yaw = front + deg_to_rad(18)
	_reset_pose()
	if key.begins_with("campaign:"):
		model = CATALOG.create_model(key.trim_prefix("campaign:"))
	else:
		if not DATA.MODELS.has(key): return false
		model = DATA.MODELS[key].instantiate()
	if model == null: return false
	if model.get("preview_motion") != null: model.set("preview_motion", not portrait)
	pivot.add_child(model)
	if portrait: model.process_mode = Node.PROCESS_MODE_DISABLED
	# Fit the complete authored geometry, including weapons and limbs, to the stage.
	var meshes := model.find_children("*", "GeometryInstance3D", true, false)
	var bounds := AABB()
	var first := true
	for mesh: GeometryInstance3D in meshes:
		if mesh is MeshInstance3D and mesh.mesh == null: continue
		if not (mesh is MeshInstance3D or mesh is MultiMeshInstance3D): continue
		var box: AABB = (pivot.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if not first:
		var extent := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		var factor := 2.95 / maxf(extent, 0.1)
		model.scale *= factor
		model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
		var focus := maxf(0.5, bounds.size.y * factor * 0.45)
		camera.position = Vector3(0, focus+1.4, 7)
		camera.look_at(Vector3(0,focus,0))
	if silhouette:
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color.BLACK
		for mesh: GeometryInstance3D in meshes:
			mesh.material_override = ink
			mesh.material_overlay = null
	_set_active()
	return true

func _reset_pose() -> void:
	_zoom = 1.0
	_dragging = false
	if pivot != null: pivot.rotation.y = _front_yaw
	if camera != null: camera.size = 4.7

func _gui_input(event: InputEvent) -> void:
	if portrait: return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom = clampf(_zoom + (-0.08 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08), 0.75, 1.4)
			camera.size = 4.7 * _zoom
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_dragging = false
			return
		pivot.rotation.y += event.relative.x * 0.012
		accept_event()
