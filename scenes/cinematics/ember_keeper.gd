extends Node3D
## The seated keeper in the village square. Eyes, hands and hair are modeled parts.

const MESHES := preload("res://scenes/cinematics/keeper_mesh.gd")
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
	_skin(&"cloak", Color("394051"), true)
	_skin(&"tunic", Color("444451"), true)
	_skin(&"scarf", Color("8f3830"), true)
	_skin(&"hem", Color("662d28"), true)
	_skin(&"skin", Color("b78064"))
	_skin(&"cheek", Color("99624e"))
	_skin(&"crease", Color("824c38"))
	_skin(&"silver", Color("d9d2bb"))
	_skin(&"hair", Color("b2b0a6"))
	_skin(&"ash", Color("88888a"))
	_skin(&"shadow", Color("362327"))
	_skin(&"eyes", Color("241f1b"))
	_skin(&"boots", Color("44332d"))
	_skin(&"leather", Color("643f30"))
	_skin(&"sole", Color("251f20"))
	_skin(&"trim", Color("a77c48"))
	_skin(&"brass", Color("c6904c"))
	_ink[&"brass"].metallic = .48
	_ink[&"brass"].roughness = .5
	_skin(&"amber", Color("f19638"))
	_body._materials = _ink
	_make_pose()


var _lids: Array[MeshInstance3D]=[]
var _rest_lids: Array[float]=[]

static func blink_at(time: float) -> float:
	var closed:=0.
	for onset: float in [6.53,9.85,13.86,17.7]:
		closed=maxf(closed,smoothstep(onset,onset+.08,time)*(1.-smoothstep(onset+.08,onset+.23,time)))
	return closed

static func syllable(time: float, speaking: float) -> float:
	var stress:=.72+.28*sin(time*4.73)
	return pow(.5+.5*sin(time*18.1+sin(time*5.3)),2.)*speaking*stress

func present(time: float, speaking := 0.0) -> void:
	var breath := sin(time * 1.96)
	var jaw:=syllable(time,speaking)
	var aperture:=1.-.91*blink_at(time)
	for i in _lids.size(): _lids[i].scale.y=_rest_lids[i]*aperture
	_chest.position.y = breath * 0.009
	_head.rotation = Vector3(0.145 + sin(time * 1.1) * 0.027, -0.16 + sin(time * 0.66) * 0.046, -0.063)
	_head.rotation.x += sin(time * 3.7) * speaking * 0.027
	_mouth.scale.y = 0.012 + jaw * 0.032
	_hand.position = Vector3(-0.668, 0.958 + breath * 0.016 + smoothstep(10.0, 15.8, time) * 0.022, 0.332)
	_pose_offering_arm(time)


func tend_lamp(time: float, offer: float, speaking: float) -> Vector3:
	present(time, speaking)
	var extension := offer * (1.0 - smoothstep(10.84, 12.30, time))
	_hand.position += Vector3(-0.125, 0.035, 0.056) * extension
	_pose_offering_arm(time)
	_head.rotation.y = lerpf(-0.27, -0.72, offer)
	_head.rotation.x += (1.0 - offer) * 0.13
	var glance:=sin(PI*smoothstep(9.1,11.65,time))
	_head.rotation.x+=.13*glance+.065*offer*sin(PI*smoothstep(12.8,14.9,time))
	_head.rotation.y+=.19*offer-.06*glance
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
	_body.robe()
	_body.mount(self)
	_body.mantle()
	_body.mount(_chest)
	_ovoid(_chest, Vector3(0.358, 1.02, 0.008), Vector3(0.31, 0.442, 0.35), &"cloak",
		Vector3(-0.27, 0.11, 0.32))
	_ovoid(_chest, Vector3(0.335, 0.823, 0.259), Vector3(0.24, 0.24, 0.45), &"cloak",
		Vector3(-0.13, -0.21, 0.15))
	_ovoid(_chest, Vector3(0.273, 0.787, 0.464), Vector3(0.171, 0.097, 0.182), &"skin", Vector3(0.0, 0.31, 0.15))
	for finger in 4:
		var length := .129 - .012 * absf(finger - 1.5)
		_ovoid(_chest, Vector3(.198 + finger*.038, .759, .546 - finger*.009),
			Vector3(.04,.046,length), &"skin", Vector3(.29,-.32,0))
	_ovoid(_chest, Vector3(.192,.783,.472),Vector3(.058,.057,.12),&"skin",Vector3(.19,-.66,0))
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
	_cuff(_forearm)
	_make_head()
	present(0.0)


func _make_head() -> void:
	_head = Node3D.new()
	_head.name = "HoodedHead"
	_head.position = Vector3(0, 1.598, 0.07)
	add_child(_head)
	_body.face()
	_body.mount(_head)
	for side: float in [-1., 1.]:
		var tilt := Vector3(0, side * .27, -side * .055)
		_ovoid(_head, Vector3(side * .103, .013, .263), Vector3(.099, .039, .025), &"shadow", tilt)
		_ovoid(_head, Vector3(side * .099, .011, .277), Vector3(.052, .042, .019), &"eyes", tilt)
		_ovoid(_head, Vector3(side * .096, .02, .289), Vector3(.012, .01, .009), &"silver", tilt)
	_mouth = _ovoid(_head, Vector3(0, -.15, .316), Vector3(.112, .012, .025), &"shadow")


func _cuff(sleeve: MeshInstance3D) -> void:
	for i in 3:
		var ring := CylinderMesh.new()
		ring.radial_segments = 12
		ring.top_radius = .431 - .044 * i
		ring.bottom_radius = ring.top_radius + (.084 if i == 0 else .007)
		ring.height = .153 if i == 0 else .024
		var band := MeshInstance3D.new()
		band.mesh = ring
		band.position.y = [.267,.208,.324][i]
		band.material_override = _ink[&"leather" if i == 0 else &"trim"]
		sleeve.add_child(band)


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
	if parent==_head and material in [&"eyes",&"shadow",&"silver"] and at.y>0.:
		_lids.append(volume)
		_rest_lids.append(size.y)
	return volume
