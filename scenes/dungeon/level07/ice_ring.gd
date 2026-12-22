extends RefCounted
const Art = preload("res://addons/ziyuan_level05/art.gd")
const ICE := Color("#375377")
const BASALT := Color("#16253d")
const PALE := Color("#99b9d3")
const OUTCROPS: Array[Vector2] = [Vector2(-10.3,-4.3),Vector2(-8.9,-5.66),Vector2(6.0,-6.5),Vector2(7.5,-5.95),Vector2(-2.8,11.5),Vector2(-0.8,11.82)]
var w: Node3D
var rng := RandomNumberGenerator.new()

func build(world: Node3D) -> void:
	w = world
	rng.seed = 7401
	var env: Environment = w.get_node("WorldEnvironment").environment.duplicate()
	w.get_node("WorldEnvironment").environment = env
	env.background_color = Color("#070f23")
	env.ambient_light_color = Color("#90a3cf")
	env.ambient_light_energy = 0.42
	env.fog_light_color = Color("#243d64")
	env.fog_density = 0.011
	w.get_node("Sun").light_energy = 0.46
	var floor_body := StaticBody3D.new()
	w.hall.add_child(floor_body)
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 17.2
	s.height = 0.8
	c.shape = s
	floor_body.add_child(c)
	floor_body.position.y = -0.4
	Art.rod(w.hall,Vector3.DOWN*1.4,Vector3.ZERO,18.0,w.mat(BASALT))
	for i in 36:
		var dir := Vector2.RIGHT.rotated(TAU*i/36)
		var side := dir.orthogonal()
		# 两岸各开两座桥口，第三灯南侧另开庇护所。护栏与槽口宽度匹配。
		if i not in [19,23,31,35,5]:
			var edge: StaticBody3D = w.slab(dir*16.25,Vector2(0.55,3.05),0.7,ICE)
			edge.rotation.y = -dir.angle()
			for j in 2:
				var p := dir*rng.randf_range(16.85,20.55)+side*rng.randf_range(-1.25,1.25)
				var h := rng.randf_range(1.45,6.9) if dir.y < 0.35 else rng.randf_range(0.8,2.45)
				if w.route.is_throat(p): continue
				shard(p,h,rng.randf_range(0.58,1.65),-2.2)
		var bend := dir*rng.randf_range(11.6,14.9)+side*rng.randf_range(-0.67,0.67)
		w.strip(dir*15.95,bend,0.049,ICE,0.016,false)
		w.strip(bend,dir*rng.randf_range(8.1,9.5),0.023,ICE,0.016,false)
		Art.rod(w.hall,w.pos(dir*6.73,0.06),w.pos(dir*(6.42 if i%3 else 6.17),0.06),0.031,w.mat(PALE))
	for i in 130:
		var point := Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(2,16)
		Art.ellipsoid(w.hall,w.pos(point,0.038),Vector3.ONE*rng.randf_range(0.025,0.077),w.mat(PALE,true))
	for r in [1.45,1.68,2.62,6.8,6.96,15.4]:
		Art.ring(w.hall,Vector3.UP*0.041,r,0.03,w.mat(ICE))
	for p in OUTCROPS:
		w.shape_at(p,Vector3(1.62,1.15,1.57),0.57)
		for i in 3:
			shard(p+Vector2(i*0.48-0.47,rng.randf_range(-0.31,0.31)),rng.randf_range(0.87,1.72),0.58,0.0)
	for i in 3:
		var p: Vector2 = w.LAMPS[i]
		for r in [0.97,1.1,2.25]:
			Art.ring(w.hall,w.pos(p,0.054),r,0.03,w.mat(PALE))
		for j in i+1:
			var dir := Vector2.UP.rotated(0.42*(j-i*0.5))
			Art.rod(w.hall,w.pos(p+dir*0.68),w.pos(p+dir*1.08,2.37),0.13,w.mat(w.BRASS),0.35)
		w.lamps.append(w.lantern(p,w.GOLD,2.25))
		w.lamps[i].hide()
	keeper(Vector2(-9.7,3.2),Color("#6b77b4"))
	keeper(Vector2(-1.6,-9.3),Color("#277f93"))
	keeper(w.XIAOMAN_START,Color("#c65544"))
	for i in 9:
		var a := TAU*i/9
		var dir := Vector2.RIGHT.rotated(a)
		var p: Vector2 = w.NEST+dir*2.4
		if i in [0,4,5]: continue
		Art.rod(w.hall,w.pos(p),w.pos(p,0.74),0.037,w.mat(PALE))
		var cloth := Art.box(w.hall,w.pos(p,0.51),Vector3(0.42,0.42,0.024),w.mat(Color("#cbb795")))
		cloth.rotation.y = -a+PI/2
		Art.rod(w.hall,w.pos(p-dir*0.026,0.33),w.pos(p-dir*0.026,0.64),0.027,w.mat(BASALT))
	var scar: Node3D = w.group_at(w.RIFT)
	Art.rod(scar,Vector3.ZERO,Vector3.UP*0.08,1.34,w.mat(Color("#300f36")))
	for i in 11:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/11)
		Art.rod(scar,dir*1.31,dir*1.12+Vector3.UP*(0.54+0.41*sin(i*2.7)),0.15,w.mat(w.WOUND,true),0.03)
	w.light(scar,Vector3.UP,w.WOUND,4.1,2.2)
	w.curtain = w.group_at(w.PANEL)
	for i in 7:
		var dx := i*0.39-1.17
		Art.box(w.curtain,Vector3(0.08*cos(i*PI),1.44,dx),Vector3(0.08,2.1+0.28*cos(i),0.405),w.mat(Color("#53749f") if i%2 else Color("#6994b6")))
		Art.box(w.curtain,Vector3(0.08*cos(i*PI),0.66,dx),Vector3(0.12,0.085,0.41),w.mat(w.GOLD,true))
	Art.rod(w.curtain,Vector3(0,2.57,-1.61),Vector3(0,2.57,1.61),0.085,w.mat(w.BRASS))
	Art.ring(w.curtain,Vector3(0,1.73,0),0.54,0.069,w.mat(w.GOLD,true)).rotation.z = PI/2
	for k in [-1,1]:
		var off := Vector2(k*0.2,k*0.15)
		w.strip(w.PANEL+off,w.SHIELD+off,0.067,w.BRASS,0.066,false)
	for p in [w.PANEL,w.SHIELD]:
		Art.ring(w.hall,w.pos(p,0.06),0.7,0.065,w.mat(w.BRASS))
	w.collector = w.group_at(w.LAMPS[0])
	for i in 3:
		Art.ring(w.collector,Vector3.UP*1.35,0.77+0.12*i,0.057,w.mat(w.BRASS)).rotation = Vector3(1.13,0.48*i,0)
	Art.rod(w.collector,Vector3.UP*1.5,Vector3(-4,0.1,-3),0.048,w.mat(w.WOUND,true))
	w.sign_at("一灯 · 守名人",w.LAMPS[0],2.86)
	w.sign_at("二灯 · 接线人",w.LAMPS[1],2.96)
	w.sign_at("三灯 · 小满",w.LAMPS[2],2.95)

func shard(p: Vector2,h: float,r: float,base: float) -> void:
	var tint := ICE.lerp(BASALT,rng.randf())
	var tip: Vector3 = w.pos(p+Vector2(rng.randf_range(-0.6,0.6),-0.23),h)
	Art.rod(w.hall,w.pos(p,base),tip,r,w.mat(tint),0.1)
	Art.rod(w.hall,w.pos(p,base)+Vector3.BACK*r*0.93,tip,0.028,w.mat(Color("#517b95"),true),0.6)

func keeper(p: Vector2,tint: Color) -> void:
	var n: Node3D = w.group_at(p)
	n.rotation.y = -p.angle()-PI/2
	Art.cloth(n,Vector3.UP*1.44,0.31,0.63,1.39,w.mat(tint))
	Art.ellipsoid(n,Vector3.UP*1.65,Vector3(0.78,0.88,0.78),w.mat(tint))
	Art.ellipsoid(n,Vector3(0,1.64,0.22),Vector3(0.59,0.6,0.47),w.mat(BASALT))
	for side in [-1,1]:
		Art.ellipsoid(n,Vector3(0.103*side,1.66,0.44),Vector3(0.049,0.11,0.05),w.mat(w.GOLD,true))
		Art.rod(n,Vector3(side*0.36,1.3,0),Vector3(side*0.28,0.97,0.38),0.14,w.mat(tint))
	Art.ring(n,Vector3.UP*1.36,0.35,0.05,w.mat(w.BRASS))
	Art.ellipsoid(n,Vector3(0,1.1,0.45),Vector3.ONE*0.34,w.mat(w.GOLD,true))
