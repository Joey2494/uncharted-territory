extends CharacterBody3D
## 王冠是可攻击的独立目标，血量和击破事件仍归战役首领管理。
const Art = preload("res://addons/ziyuan_level05/art.gd")
var king: CharacterBody3D
var boss_name := "日蚀王冠"
var label: Label3D
var invalid: Label3D
var fade: Tween
var hp: int:
	get: return king.hp
var max_hp: int:
	get: return king.max_hp

func setup(actor: CharacterBody3D) -> void:
	king = actor
	name = "CrownTarget"
	collision_layer = 0
	collision_mask = 0
	position = Vector3(1.75,0,1.68)
	king.add_child(self)
	add_to_group("crown_weakpoint")
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.94
	capsule.radius = .68
	shape.shape = capsule
	shape.position.y = 1.03
	add_child(shape)
	# 冠冕脱离王座，吸光、破裂和击碎都作用于这同一顶王冠。
	var crown: Node3D = king._visual.crown
	crown.reparent(self,false)
	crown.position = Vector3.UP*.93
	crown.scale = Vector3.ONE*1.1
	crown.rotation.y = PI
	var rim := Art.material(Color("ffc654"),false,true)
	rim.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.emission_energy_multiplier = .16
	for piece: MeshInstance3D in crown.find_children("*","MeshInstance3D",true,false):
		if piece.mesh is CylinderMesh or piece.mesh is TorusMesh: piece.material_override = rim
	Art.ring(self,Vector3.UP*.08,.72,.045,rim)
	var frame := Node3D.new()
	add_child(frame)
	frame.position.y = 1.24
	for side in [-1,1]:
		for edge in [-1,1]:
			var corner:=Vector3(.84*side,.70*edge,0)
			Art.box(frame,corner-Vector3(.15*side,0,0),Vector3(.34,.05,.052),rim)
			Art.box(frame,corner-Vector3(0,.15*edge,0),Vector3(.05,.34,.052),rim)
	var camera := get_viewport().get_camera_3d()
	if camera: frame.global_basis = camera.global_basis
	label = _caption(self,2.28,Color("ffdf84"))
	label.text = "◆ 攻击王冠"
	invalid = _caption(king,2.65,Color("f4e7c8"))
	invalid.text = "无效"
	invalid.hide()
	king.battle_started.connect(func():
		collision_layer=4
		show())
	king.died.connect(disable)
	hide()

func _caption(parent: Node3D, y: float, color: Color) -> Label3D:
	var text := Label3D.new()
	text.font = preload("res://scenes/ui/dungeon_font.tres")
	text.font_size = 38
	text.pixel_size = .009
	text.outline_size = 10
	text.modulate = color
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.no_depth_test = true
	text.position.y = y
	parent.add_child(text)
	return text

func reject_body_hit() -> void:
	if fade and fade.is_running(): return
	invalid.position.y = 2.65
	invalid.modulate.a = 1.
	invalid.show()
	fade = create_tween()
	fade.tween_property(invalid,"position:y",3.36,.52)
	fade.parallel().tween_property(invalid,"modulate:a",0.,.3).set_delay(.22)
	fade.tween_callback(invalid.hide)

func disable() -> void:
	collision_layer = 0
	invalid.hide()
	hide()

func is_encounter_active() -> bool: return visible and king.is_encounter_active()
func is_boss() -> bool: return true
func is_dead() -> bool: return king.is_dead()
func take_direct_damage(amount: int, _from: Vector3) -> bool: return take_damage(amount)
func take_damage(amount: int) -> bool:
	if not is_encounter_active() or amount<=0: return false
	return king.hit_crown(amount)
