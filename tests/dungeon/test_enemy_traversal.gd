extends SceneTree
## Recreate a seal closing during pursuit, then follow the same route after it opens.
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Gate = preload("res://scenes/dungeon/components/ProgressionGate.tscn")
var actor := CharacterBody3D.new()
var gate := Gate.instantiate()
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	body.position = at
	body.add_child(col)
	root.add_child(body)
	return body

func tick(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	var floor_body := box(Vector3.DOWN*0.5,Vector3(40,1,40))
	var col := CollisionShape3D.new()
	col.shape = CapsuleShape3D.new()
	col.shape.height = 1.6
	col.shape.radius = 0.45
	col.position.y = 0.8
	actor.add_child(col)
	actor.collision_layer = 4
	actor.position=Vector3(0,0.02,2)
	root.add_child(actor)
	Motion.setup(actor,1)
	gate.initially_open = true
	gate.opening_duration = 0.05
	root.add_child(gate)
	await tick(5)
	for angle in [0.0,0.65,PI/2]:
		gate.rotation.y = angle
		for side in [1.0,-1.0]:
			var normal: Vector3 = gate.global_basis.z*side
			actor.position = normal*0.04 + Vector3.UP*0.02
			await tick(20)
			expect(gate.is_open(),"通道可进入")
			expect(gate.set_combat_locked(true),"动态封门")
			await tick(20)
			expect(actor.position.dot(normal)>0.65,"封门时从进入侧脱困 %s %s %s" % [angle,side,actor.position])
			expect(actor.test_move(actor.transform,-normal*2.0),"关闭时不可越门")
			expect(gate.set_combat_locked(false),"解除封场")
			await tick(10)
			expect(gate.is_open() and not actor.test_move(actor.transform,-normal*2.0),"升起后正常通行")
	gate.queue_free()
	await tick(3)
	for angle in [0.0,0.66,-0.66]:
		var wall := box(Vector3(0,1,0),Vector3(8,2,0.38))
		wall.rotation.y = angle
		var start := wall.global_basis.z*3.3
		actor.position = start+Vector3.UP*0.02
		await tick(16)
		var peak := 0.0
		var goal := -start
		for i in 600:
			var delta := (goal-actor.position)*Vector3(1,0,1)
			if delta.length()<0.5: break
			actor.velocity = delta.normalized()*3.4
			Motion.steer(actor,goal,1.0/60.0)
			actor.move_and_slide()
			peak = maxf(peak,absf(wall.to_local(actor.position).x))
			await physics_frame
		expect(peak>4.0 and actor.position.distance_to(goal)<0.55,"持续追击绕过墙端 %s %s peak=%s" % [angle,actor.position,peak])
		wall.queue_free()
		await tick(2)
	var rock := box(Vector3(0,0.17,0),Vector3(0.66,0.34,0.83))
	actor.position=Vector3.UP*0.02
	await tick(24)
	expect(actor.position.length()>0.45 and actor.position.y<0.1,"低石块重叠后从侧面离开")
	actor.queue_free()
	rock.queue_free()
	floor_body.queue_free()
	await tick(4)
	print("ENEMY_TRAVERSAL ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
