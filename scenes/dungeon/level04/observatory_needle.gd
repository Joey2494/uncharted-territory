extends Node3D
## J 升降台的机械终点。轨舌先接通，针尖再收回，最后补齐观景窗上的岸线。
signal folded

var is_folding := false
var is_folded := false
var _track: Node3D
var _pivot: Node3D
var _lamp: Node3D
var _last_cliff: Node3D
var _motion: Tween

func build(layout: Node3D, console: Node3D) -> void:
	position = layout.room_center("J") + Vector3(0,0,-1.8)
	for side in [-1,1]:
		layout.block(self,Vector3(side*0.76,0.055,-0.22),Vector3(0.09,0.06,2.7),Color("#ae9463"))
	_track = layout.block(self,Vector3(0,0.10,0.75),Vector3(1.63,0.08,0.26),Color("#d2a759"))
	_pivot = Node3D.new()
	console.add_child(_pivot)
	_pivot.position = Vector3(0,0.65,0)
	var point := CylinderMesh.new()
	point.radial_segments = 6
	point.top_radius = 0.0
	point.bottom_radius = 0.14
	point.height = 0.98
	var pointer := MeshInstance3D.new()
	pointer.mesh = point
	pointer.material_override = layout.material(Color("#e2c897"),true)
	_pivot.add_child(pointer)
	pointer.position.y = 0.48
	_lamp = layout.block(console,Vector3(0,0.72,0),Vector3(0.32,0.22,0.32),Color("#86e0e6"),true)
	# 观景窗位于台面北侧，镜座和缺口在同一屏。只用原场景材质与照明。
	var sky := Color("#abcfd2")
	var sea := Color("#4c8690")
	var shore := Color("#48686f")
	layout.block(self,Vector3(0,1.54,-2.55),Vector3(4.4,1.48,0.13),Color("#826a4b"))
	layout.block(self,Vector3(0,1.56,-2.46),Vector3(4.16,1.25,0.035),sky)
	layout.block(self,Vector3(0,1.12,-2.41),Vector3(4.16,0.36,0.035),sea)
	layout.block(self,Vector3(-1.33,1.36,-2.39),Vector3(1.50,0.26,0.035),shore)
	layout.block(self,Vector3(1.18,1.34,-2.39),Vector3(1.80,0.22,0.035),shore)
	_last_cliff = layout.block(self,Vector3(-0.15,1.36,-2.39),Vector3(0.88,0.26,0.035),shore)
	_last_cliff.scale.y = 0.001

func fold() -> void:
	if is_folded: return
	if is_folding:
		_finish()
		return
	is_folding = true
	_motion = create_tween()
	_motion.tween_property(_track,"position:z",0.10,0.32)
	_motion.tween_property(_pivot,"rotation:z",-1.52,0.48)
	_motion.tween_callback(_lamp.hide)
	_motion.tween_property(_last_cliff,"scale:y",1.0,0.42)
	_motion.tween_interval(0.30)
	_motion.tween_callback(_finish)

func _finish() -> void:
	if is_folded: return
	is_folded = true
	is_folding = false
	if _motion: _motion.kill()
	_track.position.z = 0.10
	_pivot.rotation.z = -1.52
	_lamp.hide()
	_last_cliff.scale.y = 1.0
	folded.emit()
