extends Node3D
## The seated keeper in the village square. Eyes, hands and hood are modeled parts.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const OFFER_SHOULDER := Vector3(-0.32, 1.14, 0.03)
const UPPER_ARM_LENGTH := 0.35
const FOREARM_LENGTH := 0.34

var _body := MESHES.new()
var _head: Node3D
var _mouth: MeshInstance3D
var _hand: Node3D
var _upper_arm: MeshInstance3D
var _forearm: MeshInstance3D
var _chest: Node3D
var _ink: Dictionary[StringName, Material] = {}


func _ready() -> void:
	_skin(&"cloak", Color("3e332c"), true)
	_skin(&"hood", Color("332a26"), true)
	_skin(&"hem", Color("554436"), true)
	_skin(&"tunic", Color("483e34"), true)
	_skin(&"skin", Color("a2745d"))
	_skin(&"cheek", Color("8a5c49"))
	_skin(&"beard", Color("a49e89"))
	_skin(&"beard_shade", Color("777365"))
	_skin(&"shadow", Color("2a2826"))
	_skin(&"eyes", Color("766d59"))
	_body.weathered(&"copper", Color("80663c"), 0.0, 0.61, 0.62)
	_body.stone(&"seam", Color("544334"), 0.91)
	_body.stone(&"boots", Color("2b2420"), 1.02)
	_make_pose()


func present(time: float, speaking := 0.0) -> void:
	var breath := sin(time * 1.96)
	var syllable := pow(0.5 + 0.5 * sin(time * 18.1 + sin(time * 5.3)), 2.0) * speaking
	_chest.position.y = breath * 0.009
	_head.rotation = Vector3(0.145 + sin(time * 1.1) * 0.027, -0.16 + sin(time * 0.66) * 0.046, -0.063)
	_head.rotation.x += sin(time * 3.7) * speaking * 0.027
	_mouth.scale.y = 0.012 + syllable * 0.032
	_hand.position = Vector3(-0.668, 0.958 + breath * 0.016 + smoothstep(10.0, 15.8, time) * 0.022, 0.332)
	_pose_offering_arm(time)


func tend_lamp(time: float, offer: float, speaking: float) -> Vector3:
	present(time, speaking)
	var extension := offer * (1.0 - smoothstep(10.84, 12.30, time))
	_hand.position += Vector3(-0.125, 0.035, 0.056) * extension
	_pose_offering_arm(time)
	_head.rotation.y = lerpf(-0.27, -0.72, offer)
	_head.rotation.x += (1.0 - offer) * 0.13
	return _hand.to_global(Vector3(-0.139, 0.076, 0.025))


func _pose_offering_arm(time: float) -> void:
	var wrist := _hand.position
	var direction := (wrist - OFFER_SHOULDER).normalized()
	var span := OFFER_SHOULDER.distance_to(wrist)
	var along := (UPPER_ARM_LENGTH * UPPER_ARM_LENGTH - FOREARM_LENGTH * FOREARM_LENGTH + span * span) / (2.0 * span)
	var bend := (Vector3.DOWN - direction * direction.dot(Vector3.DOWN)).normalized()
	var elbow := OFFER_SHOULDER + direction * along + bend * sqrt(maxf(UPPER_ARM_LENGTH * UPPER_ARM_LENGTH - along * along, 0.0))
	# Overlap the sleeve ends at each joint so breathing and reaching keep a closed silhouette.
	_fit_sleeve(_upper_arm, OFFER_SHOULDER, elbow, 0.29)
	_fit_sleeve(_forearm, elbow, wrist, 0.23)
	var wrist_x := (elbow - wrist).normalized()
	var wrist_z := wrist_x.cross(Vector3.UP).normalized()
	_hand.basis = Basis(wrist_x, wrist_z.cross(wrist_x), wrist_z)
	_hand.rotate_object_local(Vector3.RIGHT, sin(time * 1.32) * 0.025)


func _fit_sleeve(sleeve: MeshInstance3D, start: Vector3, finish: Vector3, width: float) -> void:
	sleeve.position = (start + finish) * 0.5
	sleeve.basis = Basis(Quaternion(Vector3.UP, (finish - start).normalized()))
	sleeve.scale = Vector3(width, start.distance_to(finish) + 0.12, width)


func _make_pose() -> void:
	_chest = Node3D.new()
	_chest.name = "WrappedTorso"
	add_child(_chest)
	_ovoid(_chest, Vector3(0.02, 0.91, -0.10), Vector3(0.69, 0.87, 0.55), &"cloak", Vector3(0.12, 0, 0))
	_ovoid(_chest, Vector3(0.01, 1.19, -0.13), Vector3(0.83, 0.39, 0.55), &"cloak", Vector3(0.10, 0, 0.06))
	_ovoid(_chest, Vector3(0.04, 0.72, 0.12), Vector3(0.79, 0.33, 0.72), &"tunic")
	_ovoid(_chest, Vector3(0, 1.20, 0.16), Vector3(0.57, 0.27, 0.24), &"hem", Vector3(-0.18, 0, 0))
	_body.rod(Vector3(-0.24, 1.19, 0.247), Vector3(0.15, 1.14, 0.267), 0.026, &"seam")
	_body.box(Vector3(0.11, 1.153, 0.294), Vector3(0.105, 0.095, 0.038), &"copper", Vector3(0, 0.11, PI * 0.25))
	for side: float in [-1.0, 1.0]:
		_ovoid(self, Vector3(side * 0.205, 0.59, 0.284), Vector3(0.37, 0.35, 0.67), &"cloak",
			Vector3(side * 0.073, side * 0.13, 0))
		_ovoid(self, Vector3(side * 0.25, 0.318, 0.397), Vector3(0.249, 0.52, 0.26), &"tunic", Vector3(0.16, 0, 0))
		_body.box(Vector3(side * 0.265, 0.105, 0.493), Vector3(0.236, 0.18, 0.45),
			&"boots", Vector3(0.02, side * 0.16, 0))
	_ovoid(_chest, Vector3(0.358, 1.02, 0.008), Vector3(0.31, 0.442, 0.35), &"cloak",
		Vector3(-0.27, 0.11, 0.32))
	_ovoid(_chest, Vector3(0.335, 0.823, 0.259), Vector3(0.24, 0.24, 0.45), &"cloak",
		Vector3(-0.13, -0.21, 0.15))
	_ovoid(_chest, Vector3(0.273, 0.787, 0.454), Vector3(0.184, 0.113, 0.218), &"skin", Vector3(0.0, 0.31, 0.15))
	_upper_arm = _ovoid(_chest, Vector3.ZERO, Vector3.ONE, &"cloak")
	_upper_arm.name = "OfferingUpperArm"
	_forearm = _ovoid(_chest, Vector3.ZERO, Vector3.ONE, &"cloak")
	_forearm.name = "OfferingForearm"
	_hand = Node3D.new()
	_hand.name = "GuardingHand"
	_hand.position = Vector3(-0.668, 0.958, 0.332)
	_chest.add_child(_hand)
	_ovoid(_hand, Vector3(0.035, 0, 0), Vector3(0.14, 0.145, 0.17), &"hem")
	_ovoid(_hand, Vector3(-0.006, 0, 0), Vector3(0.13, 0.092, 0.12), &"skin")
	_ovoid(_hand, Vector3(-0.043, 0.008, 0.01), Vector3(0.211, 0.107, 0.159), &"skin",
		Vector3(0.033, 0.17, -0.05))
	for finger in 4:
		_ovoid(_hand, Vector3(-0.139 + absf(finger - 1.5) * 0.015, -0.012 - finger * 0.004, -0.054 + finger * 0.036),
			Vector3(0.122 - finger * 0.009, 0.046, 0.035), &"skin", Vector3(0.0, finger * 0.06, -0.24))
	_ovoid(_hand, Vector3(-0.069, -0.03, 0.073), Vector3(0.103, 0.052, 0.055), &"cheek", Vector3(0, -0.34, 0.25))
	_body.mount(self)
	_make_head()
	present(0.0)


func _make_head() -> void:
	_head = Node3D.new()
	_head.name = "HoodedHead"
	_head.position = Vector3(0, 1.48, -0.062)
	add_child(_head)
	_ovoid(_head, Vector3(-0.015, 0.105, -0.087), Vector3(0.595, 0.658, 0.57), &"hood",
		Vector3(-0.11, 0, 0.10))
	_ovoid(_head, Vector3(0.005, -0.01, 0.117), Vector3(0.382, 0.418, 0.351), &"skin")
	for side: float in [-1, 1]:
		_ovoid(_head, Vector3(side * 0.119, -0.049, 0.228), Vector3(0.123, 0.115, 0.102), &"cheek")
		_ovoid(_head, Vector3(side * 0.083, 0.026, 0.276), Vector3(0.109, 0.035, 0.039), &"shadow",
			Vector3(0, side * 0.22, side * -0.04))
		_ovoid(_head, Vector3(side * 0.082, 0.023, 0.296), Vector3(0.058, 0.014, 0.016), &"eyes")
		_ovoid(_head, Vector3(side * 0.083, 0.066, 0.279), Vector3(0.116, 0.026, 0.049), &"beard_shade",
			Vector3(0.03, side * 0.24, -side * 0.19))
		_ovoid(_head, Vector3(side * 0.166, -0.105, 0.174), Vector3(0.090, 0.151, 0.113), &"beard_shade",
			Vector3(-0.13, 0, -side * 0.23))
		_ovoid(_head, Vector3(side * 0.043, -0.112, 0.289), Vector3(0.121, 0.043, 0.072), &"beard",
			Vector3(0.06, 0.1 * side, -side * 0.28))
	_ovoid(_head, Vector3(-0.002, -0.029, 0.286), Vector3(0.085, 0.137, 0.105), &"skin",
		Vector3(-0.17, 0, 0.052))
	_ovoid(_head, Vector3(0.007, -0.068, 0.329), Vector3(0.099, 0.060, 0.077), &"skin")
	_ovoid(_head, Vector3(-0.001, -0.184, 0.213), Vector3(0.295, 0.258, 0.205), &"beard_shade")
	for i in 7:
		var x := (i - 3) * 0.039
		var taper := absf(x)
		_ovoid(_head, Vector3(x, -0.212 + taper * 0.40, 0.241 - taper * 0.32),
			Vector3(0.082, 0.231 - taper * 0.52, 0.115 - taper * 0.19),
			&"beard" if i % 3 != 0 else &"beard_shade", Vector3(-0.14, 0.09, x * 2.02))
	_mouth = _ovoid(_head, Vector3(0, -0.146, 0.288), Vector3(0.095, 0.012, 0.042), &"shadow")
	for i in 16:
		var a := lerpf(-0.48, PI + 0.48, i / 16.0)
		var b := lerpf(-0.48, PI + 0.48, (i + 1) / 16.0)
		var start := Vector3(cos(a) * 0.234, sin(a) * 0.255 + 0.019, 0.163 + sin(a * 0.65) * 0.045)
		var finish := Vector3(cos(b) * 0.234, sin(b) * 0.255 + 0.019, 0.163 + sin(b * 0.65) * 0.045)
		_body.rod(start, finish, 0.033, &"seam")
	_body.mount(_head)


func _skin(key: StringName, color: Color, wool := false) -> void:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.89 if wool else 0.72
	if wool:
		surface.albedo_texture = MESHES.GRAIN
		surface.uv1_triplanar = true
		surface.uv1_scale = Vector3(1.7, 1.7, 1.7)
	_ink[key] = surface


func _ovoid(parent: Node3D, at: Vector3, size: Vector3, material: StringName, pose := Vector3.ZERO) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 13
	shape.rings = 7
	var volume := MeshInstance3D.new()
	volume.mesh = shape
	volume.material_override = _ink[material]
	parent.add_child(volume)
	volume.position = at
	volume.scale = size
	volume.rotation = pose
	return volume
