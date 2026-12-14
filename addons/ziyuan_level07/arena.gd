extends Node3D
const Art = preload("art.gd")
var camera := Camera3D.new()
var focus_height := 0.9

func _ready() -> void:
	var art := Art.new()
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("030717")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8c9ef")
	env.ambient_light_energy = 0.59
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("d3e9ff")
	moon.light_energy = 1.22
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-47,-29,0)
	add_child(moon)
	_solid(Vector3(0,-0.25,0),Vector3(20,0.5,18))
	for s: float in [-1,1]:
		_solid(Vector3(s*9.15,1,0),Vector3(0.4,2,18))
		_solid(Vector3(0,1,s*8.22),Vector3(19,2,0.4))
		for i in 17:
			var p := Vector3(s*(9.66+0.21*cos(4*i)),0,i-8.0)
			_spire(p,1.16+0.75*sin(1.7*i),art)
		for i in 11:
			_spire(Vector3(s*(i+0.22),0,-8.8),1.71+0.63*cos(4.8*i),art)
			_spire(Vector3(s*(i+0.17),0,8.8),0.51+0.22*cos(2.5*i),art)
		for z in [-3.5,3.0]:
			var p := Vector3(s*6.7,0,z)
			_solid(p+Vector3.UP*0.87,Vector3(1.1,1.74,1.2))
			_spire(p,2.34,art)
			_spire(p+Vector3(s*0.4,0,0.25),1.35,art)
	for i in 154:
		var p := Vector3(10.5+6.7*absf(sin(i*17.1)),0.08+2.6*cos(i*0.34),sin(1.83*i)*12.0)
		p.x *= -1 if i%2 else 1
		if i%11 == 0: Art.spark(self,p,0.098,art.moon)
		else: Art.drop(self,p,Vector3.ONE*(0.018+0.012*(i%3)),art.star)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.rotation_degrees.x = -47

func _spire(p: Vector3,h: float,art: RefCounted) -> void:
	var root := Art.joint(self,"Glacier",p)
	root.rotation.y = p.x * 1.38 + p.z
	var tip := Vector3(0.26,h,0.18)
	Art.stroke(root,[Vector3.DOWN*0.13,Vector3.UP*h*0.44,tip],[0.86,0.56,0],art.dark,0.91)
	Art.stroke(root,[Vector3(-0.32,0,0.71),Vector3(0.15,h*0.43,0.53),tip],[0.06,0.032,0],art.frost)

func _solid(at: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = at
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	wall.add_child(collider)
	add_child(wall)

func follow(a: Vector3, b: Vector3) -> void:
	var size := get_viewport().get_visible_rect().size
	camera.size = maxf(19.6, 19.8 * size.y / maxf(size.x,1.0))
	var center := (a + b) * 0.5
	# Keep all three lamps in view when chasing the moth or returning to the veil.
	camera.position = Vector3(0,20.5,18) + Vector3(0,0,clampf(center.z-0.6,-1.6,1.6))
