extends RefCounted
## 旧王城与深矿沿用同一批铸铜工艺。

const STATION = preload("res://scenes/dungeon/early/station.gd")
const IRON := Color("34383e")
const BRASS := Color("936739")
const GOLD := Color("ffd687")
const GREEN := Color("8fe8c2")

static func post(parent: Node3D, pos: Vector3, title: String, action: Callable, radius := 2.15) -> Node3D:
	var node := STATION.new()
	node.label = title
	node.action = action
	node.reach = radius
	parent.add_child(node)
	node.position = pos
	return node

static func part(parent: Node3D, mesh: Mesh, pos: Vector3, tint: Color, bright: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = tint
	metal.metallic = 0.22
	metal.roughness = 0.72
	if bright > 0:
		metal.emission_enabled = true
		metal.emission = tint
		metal.emission_energy_multiplier = bright
	node.mesh = mesh
	node.material_override = metal
	node.position = pos
	parent.add_child(node)
	return node

static func bar(parent: Node3D, pos: Vector3, size: Vector3, tint: Color, bright := 0.0) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return part(parent, shape, pos, tint, bright)

static func disc(parent: Node3D, pos: Vector3, radius: float, height: float, tint: Color, bright := 0.0) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.radial_segments = 10
	shape.height = height
	return part(parent, shape, pos, tint, bright)

static func tag(parent: Node3D, pos: Vector3, title: String) -> Label3D:
	var plaque := Label3D.new()
	plaque.text = title
	plaque.position = pos
	plaque.font = preload("res://scenes/ui/dungeon_font.tres")
	plaque.font_size = 30
	plaque.pixel_size = 0.010
	plaque.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plaque.modulate = Color("fff0cb")
	plaque.outline_size = 8
	plaque.outline_modulate = Color("191514")
	plaque.visibility_range_end = 26
	parent.add_child(plaque)
	return plaque

static func solid(parent: Node3D, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	parent.add_child(body)
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = dimensions
	collider.shape = bounds
	collider.position.y = dimensions.y/2
	body.add_child(collider)

static func cabinet(parent: Node3D) -> void:
	solid(parent,Vector3(1.68,1.33,0.87))
	bar(parent, Vector3(0,0.66,0), Vector3(1.66,1.3,0.85), IRON)
	for y in [0.15,0.88,1.27]:
		bar(parent, Vector3(0,y,0), Vector3(1.73,0.08,0.9), BRASS)
	for x in [-0.68,0.68]:
		bar(parent, Vector3(x,0.66,0), Vector3(0.08,1.4,0.91), BRASS)
	for i in 3:
		disc(parent,Vector3(i*0.35-0.35,0.73,0.45),0.14,0.12,GOLD,0.45).rotation.x = PI/2

static func chime(parent: Node3D) -> void:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 16000
	var data := PackedByteArray()
	data.resize(32000)
	for n in 16000:
		var t := n / 16000.0
		var pulse := (sin(t*3660) + 0.45*sin(t*9670)) * exp(-6.7*t)
		data.encode_s16(n*2, int(11500*pulse))
	wave.data = data
	var audio := AudioStreamPlayer3D.new()
	audio.stream = wave
	parent.add_child(audio)
	var movement := parent.create_tween()
	for i in 3:
		movement.tween_callback(audio.play)
		movement.tween_interval(0.65)
	movement.tween_interval(0.4)
	movement.tween_callback(audio.queue_free)
