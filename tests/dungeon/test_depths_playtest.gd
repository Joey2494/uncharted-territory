extends SceneTree
## 反馈修复的专门回归。使用真实地图、阻挡层、近战命中与战役中的敌人。
var count:=0
var failures:=0

func _initialize() -> void: run.call_deferred()

func check(ok:bool,title:String) -> void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",title)

func frames(n:int) -> void:
	for i in n: await physics_frame

func fixture(level:int) -> Node3D:
	var path:="res://scenes/dungeon/level0%d/Level0%dWorld.tscn"%[level,level]
	var world:=load(path).instantiate() as Node3D
	root.add_child(world)
	world.player.set_physics_process(false)
	world.set_physics_process(false)
	world.active=true
	await frames(10)
	return world

func run() -> void:
	await palace()
	var lit: int = await throne_time(true)
	var dark: int = await throne_time(false)
	print("THRONE_TIME relight=",lit," no_relight=",dark," seconds")
	check(lit>0 and dark>=3*lit,"同速出手，忽略宫灯耗时至少三倍")
	await foundry()
	await night()
	root.get_node("MusicManager").stop_music()
	print("DEPTHS_PLAYTEST ",count," checks / ",failures," failures")
	quit(1 if failures else 0)

func palace() -> void:
	var world:Node3D=await fixture(5)
	var player:CharacterBody3D=world.player
	for key in ["North","South"]:
		var rail:=world.get_node("Architecture/CurtainRail"+key)
		check(rail.get_child_count()==8 and rail.mesh.size.x>=11.6,"帷架两侧入墙，含斜撑、箍和托座")
		check(rail.find_children("*","CollisionObject3D",true,false).is_empty(),"吊架不影响行走")
	var cabinet:Node3D=world.get_node("Architecture/InvertedBookshelf")
	var center:=cabinet.global_position
	var space:=player.get_world_3d().direct_space_state
	for i in 8:
		var point:=center+Vector3.RIGHT.rotated(Vector3.UP,i*PI/4.)*2.8
		var result:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point,center,1))
		check(not result.is_empty() and result.collider==cabinet,"书架阻挡方向 "+str(i))
	player.position=Vector3(-15.4,.05,-13.)
	check(world.stations.shelf.can_interact(player),"站在柜外能按交互键选层")
	player.position=Vector3(-15.4,.05,-14.8)
	check(not world.stations.shelf.can_interact(player),"无法从背面取书")
	for room in [&"B",&"C",&"K",&"O"]:
		var units:Array=world.combat._encounters[room].actors
		check(units.size()==4 and units.any(func(u):return u.enemy_id!=units.front().enemy_id),"王城混合守卫 "+String(room))
		check(units.all(func(u):return not u.can_process() and u.collision_layer==0),"未入场不阻路也不出手")
	player.position=Vector3(0,.05,13.)
	world.combat.update(&"B",Vector2(0.,13.))
	check(not world.has_station_action(&"lamp") and not world.perform_control(&"lamp"),"交战不能提前点前庭灯")
	var back:Vector3=world.retry_checkpoint(Vector3(0,.05,25.))
	check(not world.in_combat() and back.z>19. and not world.gates.AB._combat_locked,"退出敌阵并解除返程封锁")
	world.combat.update(&"G",Vector2(0.,-89.))
	var actor:Node=world.combat.boss
	actor.set_physics_process(false)
	var target:CharacterBody3D=actor.crown_target
	check(target.collision_layer==4 and target.visible and target.is_in_group("crown_weakpoint"),"独立王冠受击实体")
	var hp:int=actor.hp
	check(not actor.take_damage(99) and actor.hp==hp and target.invalid.visible,"本体无效提示")
	player.global_position=target.global_position+Vector3.BACK*1.53
	player.visuals.rotation.y=0
	var sword:Node=player.get_node("MeleeAttack")
	sword.global_rotation=Vector3.ZERO
	await frames(3)
	check(sword.try_melee_attack(),"角色发起近战")
	await frames(32)
	check(actor.hp<hp,"真实近战可以命中王冠")
	hp=actor.hp
	check(target.take_damage(3) and hp-actor.hp==6,"双灯伤害乘二")
	var left:Node=world.lamps.king_left
	var right:Node=world.lamps.king_right
	world.throne.advance(7.9)
	var initial:float=left.charge
	actor._siphon_lamps()
	check(is_equal_approx(left.charge,initial),"双灯启动后八秒内不吸光")
	world.throne.advance(.11)
	actor._siphon_lamps()
	check(left.warning and left.time_left()>=2.99 and not right.warning and right.time_left()>3.,"独立时间且朝贡保留预警")
	world.throne.advance(.1)
	check(world.throne._halos[0].visible and left._flame.scale.x<1.,"西灯闪烁和边缘提示")
	world.throne.advance(3.)
	check(not left.is_lit() and right.is_lit() and world.throne._halos[1].visible,"两盏灯分别熄灭")
	world.throne.advance(1.)
	check(world.throne.is_dark(),"双灯熄灭")
	hp=actor.hp
	for i in 10: target.take_damage(1)
	check(hp-actor.hp==1,"全灭累计十次一点伤害仅扣一血")
	actor._cooldown=0.
	actor.perform_attack("decree")
	var dark:=period(actor)
	actor.phase=actor.Phase.IDLE
	actor._cooldown=0.
	world.perform_control(&"king_left")
	world.perform_control(&"king_right")
	actor.perform_attack("decree")
	check(is_equal_approx(period(actor)/dark,1.5),"黑暗时王令出招频率提高五成")
	check(world.throne.protection==8. and world.throne_lamps_lit(),"战时补灯恢复保护")
	actor.boss_phase=2
	actor._release()
	check(get_nodes_in_group("l5_projectiles").size()==3,"王令首帧只发中间三弹")
	actor._active_tick(0.,.016)
	check(get_nodes_in_group("l5_projectiles").size()==5,"王令下一帧补齐外侧两弹")
	world.retry_checkpoint(Vector3(0,.06,-67.))
	check(not world.in_combat() and not target.visible and target.collision_layer==0,"王座重试时王冠与首领均休眠")
	world.queue_free()
	await frames(3)

# Isolate the lamp decision from movement skill. Both trials start with
# full lamps. Every second costs one action, even a repair or a refill.
func throne_time(relight:bool) -> int:
	var world:Node3D=await fixture(5)
	world.combat.update(&"G",Vector2(0.,-89.))
	var actor:Node=world.combat.boss
	actor.set_physics_process(false)
	world.ritual.set_physics_process(false)
	var elapsed:=0
	var repairs:=0
	var refills:=0
	while not actor.is_dead() and elapsed<600:
		elapsed+=1
		world.throne.advance(1.)
		world.ritual._physics_process(1.)
		if elapsed%9==0: actor._siphon_lamps()
		if not world.ritual.faults.is_empty():
			var target:=StringName("ward"+str(world.ritual.faults[0]))
			if not world.perform_control(target): break
			repairs+=1
			continue
		if relight:
			var filled:=false
			for key in [&"king_left",&"king_right"]:
				if world.lamps[key].warning or not world.lamps[key].is_lit():
					filled=world.perform_control(key)
					if filled:
						refills+=1
						break
			if filled: continue
		actor.crown_target.take_damage(2)
	check(actor.is_dead() and repairs>0 and (refills>0)==relight,"真实破冠并处理二阶段灯阵 "+str(relight))
	world.queue_free()
	await frames(3)
	return elapsed

func period(actor:Node) -> float:
	return actor._move.windup+actor._move.active+actor._move.recovery+actor._move.pause

func cover_test(world:Node3D,unit:Node,point:Vector2) -> void:
	unit.wake()
	unit.set_physics_process(false)
	var player:CharacterBody3D=world.player
	player.position=world.pos(point,.04)
	unit.position=player.position+Vector3.BACK*2.05
	unit.cooldown=0.
	unit.lure=false
	await frames(2)
	unit._physics_process(.01)
	check(unit.wind>=.8 and unit.warning.visible and unit.telegraph.marker.visible,"定位有预警和脚下标记 "+unit.enemy_id)
	var wall:StaticBody3D=world.shape_at(point+Vector2.DOWN,Vector3(1.6,2,.16),1.)
	await frames(2)
	unit._physics_process(.03)
	check(unit.wind==0. and not unit.warning.visible and not unit.telegraph.marker.visible,"掩体打断定位 "+unit.enemy_id)
	wall.queue_free()

func foundry() -> void:
	var world:Node3D=await fixture(6)
	for id in ["G","J"]:
		var enc:Node=world.cycle.encounters[id]
		check(enc.actors.size()==4 and enc.actors[0].enemy_id!=enc.actors[1].enemy_id,"兵工厂混编 "+id)
	world.cycle.core=true
	world.player.position=Vector3(15,.05,-3)
	world.advance(.01)
	check(world.in_combat() and not world.can_use("ledger"),"战时禁止查账")
	var worker:Node=world.actors[0]
	check(worker.label.name==&"HealthLabel" and worker.label._maximum==worker.max_hp and worker.label._current==worker.hp,"铸夜工使用共用血条")
	worker.take_damage(1)
	check(worker.label._current==worker.hp and worker.label._maximum==worker.max_hp,"血条订阅实际生命变动")
	await cover_test(world,world.actors[1],Vector2(21,-3))
	var back:Vector3=world.retry_checkpoint(Vector3(-17,.06,-11.))
	check(not world.in_combat() and not world.feeding and world.lock_c.position.y<0. and back.x<0.,"投料台重试保留阀芯和通路")
	var furnace:Node=world.boss
	world.player.position=Vector3(39,.04,0)
	furnace.wake()
	furnace.set_physics_process(false)
	furnace.cooldown=0.
	furnace.cycle=1
	furnace._physics_process(.01)
	var lanes:Array=furnace.telegraph._sides.duplicate()
	lanes.append(furnace.telegraph.zone)
	check(lanes.size()==3 and lanes.all(func(n):return n.visible and is_equal_approx(n.scale.z,9.45)),"折返紫焰三束各自预告真实行程")
	check(furnace.wind>=.8 and not furnace.warning.visible and furnace.telegraph.marker.visible,"折返瞄准期间没有错误的圆形范围")
	furnace.rest()
	check(lanes.all(func(n):return not n.visible) and not furnace.telegraph.marker.visible,"退战清掉三束预警与锁定")
	world.queue_free()
	await frames(3)

func night() -> void:
	var world:Node3D=await fixture(7)
	check(world.conflict.reserves.F.size()==4 and world.conflict.reserves.B.size()==3,"影主和噬光者房间都已预载")
	world.step=world.Step.INTERCEPT
	world.conflict.activate("B")
	await cover_test(world,world.eater,Vector2(0,-6.))
	world.retry_checkpoint(world.pos(world.route.point("F",22.,5.6),.04))
	check(not world.in_combat() and world.route.opened("FB") and world.step==world.Step.NORTH,"二灯战重试可重新进入")
	world.player.position=world.pos(Vector2(0,-6.),.04)
	world.advance(.01)
	check(world.in_combat() and world.conflict.rivals.size()==3 and world.eater.awake,"重新入战仅唤醒剩余敌人")
	world.queue_free()
	await frames(3)
