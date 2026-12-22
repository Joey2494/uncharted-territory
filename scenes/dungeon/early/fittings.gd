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

static func cabinet(parent: Node3D, lock_wheels := true) -> void:
	solid(parent,Vector3(1.68,1.33,0.87))
	bar(parent, Vector3(0,0.66,0), Vector3(1.66,1.3,0.85), IRON)
	for y in [0.15,0.88,1.27]:
		bar(parent, Vector3(0,y,0), Vector3(1.73,0.08,0.9), BRASS)
	for x in [-0.68,0.68]:
		bar(parent, Vector3(x,0.66,0), Vector3(0.08,1.4,0.91), BRASS)
	if lock_wheels:
		for i in 3:
			disc(parent,Vector3(i*0.35-0.35,0.73,0.45),0.14,0.12,GOLD,0.45).rotation.x = PI/2
		var lid := Node3D.new()
		lid.name = "IronLid"
		parent.add_child(lid)
		lid.position = Vector3(0,1.30,-.43)
		bar(lid,Vector3(0,.04,.43),Vector3(1.72,.09,.87),IRON)
		for dx in [-.68,.68]:
			bar(lid,Vector3(dx,.07,.43),Vector3(.10,.09,.89),BRASS)
	else:
		# 样本库匣面只有抽屉与合纹槽，和三轮铜锁分开。
		bar(parent,Vector3(0,1.32,0),Vector3(1.80,.08,1.12),IRON)
		for y in [.34,.68]:
			bar(parent,Vector3(0,y,.45),Vector3(1.19,.29,.054),Color("604931"))
			bar(parent,Vector3(0,y,.51),Vector3(.42,.065,.075),GOLD)

## 蓝焰石灯和沿墙报岗的铜灯外形不同。数字只标记行进位置，不改变复活点。
static func way_lamp(parent: Node3D, pos: Vector3, number: int) -> void:
	var lamp := Node3D.new()
	lamp.name = "Landmark" + str(number)
	parent.add_child(lamp)
	lamp.position = pos
	solid(lamp,Vector3(.70,1.15,.70))
	disc(lamp,Vector3.UP*.13,.57,.26,IRON)
	disc(lamp,Vector3.UP*.52,.31,.72,BRASS)
	disc(lamp,Vector3.UP*.92,.60,.19,IRON)
	disc(lamp,Vector3.UP*1.025,.49,.045,GREEN,1.35)
	for i in 4:
		var side := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2+.78)
		var claw := bar(lamp,side*.45+Vector3.UP*1.13,Vector3(.085,.42,.085),BRASS)
		claw.rotation.y = -i*PI/2
	var ember := disc(lamp,Vector3.UP*1.34,.17,.52,GREEN,1.5)
	(ember.mesh as CylinderMesh).top_radius = .023
	var light := OmniLight3D.new()
	lamp.add_child(light)
	light.position = Vector3.UP*1.54
	light.light_color = GREEN
	light.light_energy = 1.7
	light.omni_range = 3.4
	var pulse := ember.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(ember,"scale:y",1.18,.76)
	pulse.tween_property(ember,"scale:y",.85,.94)
	var label := tag(lamp,Vector3.UP*2.06,"灯台  "+"①②③④⑤⑥"[number-1])
	label.modulate = GREEN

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
