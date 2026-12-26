extends "res://tests/dungeon/test_depths_campaign.gd"
## 在正式回音洞固定影主的站位与出招时机，保留玩家施法、物理碰撞与受伤判定。
const Echo = preload("res://scenes/dungeon/level07/shadow_echo.gd")
const Cave = preload("res://scenes/dungeon/level07/night_walkways.gd")
const Battle = preload("res://tests/dungeon/battle_reader_check.gd")
const LEVEL := "res://scenes/dungeon/Level07Run.tscn"
var elder: Node
var conflict: RefCounted
var skill: Node
var weapon: Node
var released: Array[String] = []
var center := Cave.point("F",24.,0.)

func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://echo-profile-"+token+".cfg"
	Progress.override_path = "user://echo-campaign-"+token+".cfg"
	Profile.ensure_loaded()
	for id in ["astra","iron","knight","lan"]:
		if not id in Profile.unlocked: Profile.unlocked.append(id)
		await enter_cave(id)
		if failures: break
		match id:
			"astra": await imprint()
			"iron": await counter()
			_: await support()
		if failures: break
	await cleanup()

func enter_cave(id: String) -> void:
	check(Profile.set_selected_character(id),"选角 "+id)
	change_scene_to_file(LEVEL)
	if not await arrive(LEVEL): return
	current_scene._on_run_started()
	bind_run()
	await frames(5)
	player._invulnerability_remaining = 0.
	check(player.character_id==id and not player.is_invulnerable(),"关闭流程测试保护 "+id)
	conflict=world.conflict
	skill=player.get_node("CharacterAbility")
	weapon=player.get_node("WeaponLoadout")
	released.clear()
	skill.attack_released.connect(func(kind: String): released.append(kind))
	stand(Vector2.DOWN*(1.86 if id=="iron" else 6.))
	conflict.steal()
	elder=conflict.rivals.front()
	elder.set_physics_process(false)
	for unit in conflict.rivals.duplicate():
		if unit!=elder: check(unit.take_damage(999),"回放测试单独保留影主")
	await frames(4)
	for i in 90:
		if not player.has_meta("arrival_protection"): break
		await frames(1)
	check(elder.is_encounter_active() and elder.hp==18 and world.current=="F","正式 F 影主回音洞")
	check(conflict.last_strike.is_empty(),"开场没有攻击记录")

func stand(offset: Vector2) -> void:
	player.position=world.pos(center+offset,.05)
	player.visuals.look_at(world.pos(center,player.visuals.global_position.y))

func health() -> int:
	return player.hp+player.shield

func borrow(expected: String, shoot_during_windup := false) -> void:
	elder._reset_attack()
	elder._cooldown=0.
	check(elder.perform_attack("steal"),"影主蓄力借影")
	if shoot_during_windup:
		check(weapon.try_attack() and conflict.last_strike==Echo.BOLT,"蓄势中改用普攻")
	elder._physics_process(elder._remaining)
	check(conflict.echo>0. and conflict.mirror.visible and conflict.mirror.kind==expected,"回放锁定 "+expected)
	var warning:Label=host.get_node("QuestGuidance")._aux
	var title:String={Echo.GRAVITY:"借影还印",Echo.COUNTER:"借影反击",Echo.BOLT:"借影还弹",Echo.SLASH:"借影还斩"}[expected]
	check(warning.is_visible_in_tree() and warning.text.begins_with(title),"战斗提示栏立即显示本次预警 "+title)

func imprint() -> void:
	check(skill.try_activate(true),"按住 L 瞄准")
	await frames(4)
	check(conflict.last_strike.is_empty(),"瞄准不算出手")
	skill.release_activation()
	await frames(80)
	print("ECHO Astra hp=",elder.hp," last=",conflict.last_strike)
	check(elder.hp==17 and released==[Echo.GRAVITY],"引力场作为第一击确实命中影主")
	var before := health()
	borrow(Echo.GRAVITY)
	await frames(16)
	await capture("影主-引力印记")
	check(health()==before and conflict.mirror.field.is_visible_in_tree(),"紫环预警时不扣血")
	check(get_nodes_in_group("l7_echoes").size()==1,"技能保留收影演出")
	check(weapon.try_attack() and conflict.last_strike==Echo.BOLT,"引力场存续时普攻")
	await frames(20)
	check(get_nodes_in_group("l7_echoes").is_empty() and health()==before,"技能回放不再额外发射回程弹")
	await frames(30)
	check(health()==before-1 and conflict.echo==0.,"站在紫环中只受一次范围伤害")
	await frames(70)
	check(released==[Echo.GRAVITY] and conflict.last_strike==Echo.BOLT,"引力场后续三段伤害不抢回普攻记录")
	check(get_nodes_in_group("gravity_fields").is_empty(),"等待场地消散")
	borrow(Echo.BOLT)
	check(not elder.skill_echo and not conflict.mirror.field.visible,"下一次借影切回普攻弹道")
	await walk(center.x-2.,center.y+6.)
	await frames(42)
	check(health()==before-1,"普攻弹道可以横向躲避")
	check(not skill.try_activate(),"冷却中不可再次释放")
	skill.cooldown_remaining=0.
	check(skill.try_activate() and player.try_dodge(),"凝聚时闪避撤销引力场")
	await frames(68)
	check(conflict.last_strike==Echo.BOLT and released.size()==1,"取消施法保留上一击")

	stand(Vector2.DOWN*6.)
	await frames(3)
	var hp_before: int = elder.hp
	check(weapon.try_attack(),"再次使用练习魔杖")
	await frames(38)
	check(elder.hp<hp_before and conflict.last_strike==Echo.BOLT,"普攻先命中")
	check(skill.try_activate(),"普攻后施放引力场")
	await frames(80)
	check(conflict.last_strike==Echo.GRAVITY and released.size()==2,"后发引力场覆盖普攻")
	before=health()
	borrow(Echo.GRAVITY,true)
	var mark: Vector2=conflict.mirror.target
	await walk(mark.x-3.1,mark.y)
	await frames(58)
	check(world.here().distance_to(mark)>2.5 and health()==before,"借影落点不追人，步行离开紫环不扣血")
	check(not conflict.mirror.visible and get_nodes_in_group("l7_echoes").is_empty(),"引力场与回程弹均无残留")
	# 用真实石柱遮断施法起点，验放置失败不会误发进攻信号。
	skill.cooldown_remaining=0.
	player.set_physics_process(false)
	stand(Vector2.RIGHT*3.45)
	await frames(3)
	check(skill.try_activate(),"柱内起手")
	await frames(18)
	check(released.size()==2 and skill.cooldown_remaining<=1. and conflict.last_strike==Echo.BOLT,"无效落点不占用回放")
	player.set_physics_process(true)

func counter() -> void:
	check(skill.try_activate(),"举盾")
	await frames(4)
	check(conflict.last_strike.is_empty(),"举盾不是反击")
	skill.release_activation()
	print("ECHO Iron hp=",elder.hp," last=",conflict.last_strike)
	check(elder.hp==16 and released==[Echo.COUNTER],"主动收盾真实命中")
	var before := health()
	borrow(Echo.COUNTER)
	await frames(18)
	await capture("影主-盾击")
	check(conflict.mirror.fan.is_visible_in_tree() and health()==before,"盾面预警时不扣血")
	check(not conflict.mirror.hits(center+Vector2.RIGHT) and not conflict.mirror.hits(center+Vector2.DOWN*2.6),"侧面及扇形外安全")
	await frames(49)
	check(health()==before-1,"正面只受一次反击伤害")
	await frames(30)
	before=health()
	borrow(Echo.COUNTER)
	await walk(center.x-2.6,center.y+.2)
	await frames(55)
	check(health()==before,"绕出盾击扇面无伤")

	# 借影时双方隔着回音洞东侧真石柱，虽在扇形内也不能穿墙。
	elder.position=world.pos(center+Vector2.RIGHT*2.3,.04)
	stand(Vector2.RIGHT*4.56)
	await frames(3)
	borrow(Echo.COUNTER)
	check(not conflict.mirror.hits(world.here()),"石柱阻挡反击")
	await frames(60)
	check(health()==before,"柱后不受伤")
	elder.position=world.pos(center,.04)
	stand(Vector2.DOWN*1.86)
	await frames(4)
	check(weapon.try_attack(),"举盾前挥剑")
	await frames(40)
	skill.cooldown_remaining=0.
	check(skill.try_activate() and player.try_dodge(),"闪避取消举盾")
	await frames(36)
	check(conflict.last_strike==Echo.SLASH and released.size()==1,"取消举盾不产生反击")
	stand(Vector2.DOWN*1.86)
	skill.cooldown_remaining=0.
	check(skill.try_activate(),"等待举盾自然结束")
	await frames(246)
	check(conflict.last_strike==Echo.COUNTER and released.size()==2,"举盾到期只反击一次")
	borrow(Echo.COUNTER)
	await frames(6)
	check(elder.take_damage(100),"回放途中击败影主")
	check(not conflict.mirror.visible and conflict.echo==0. and not world.route.opened("FB"),"清除回放，仍须读完战后手记")
	await Battle.confirm(self,host)
	await frames(58)
	check(health()==before and world.route.opened("FB") and get_nodes_in_group("l7_echoes").is_empty(),"胜后无残留伤害，阅读后放行")

func support() -> void:
	var expected := Echo.SLASH if player.character_id=="knight" else Echo.BOLT
	check(weapon.try_attack(),"常规武器起手 "+player.character_id)
	await frames(38)
	if player.character_id=="knight": player.spend_energy(10.)
	check(skill.try_activate() and released.is_empty() and conflict.last_strike==expected,"补给与专注均不覆盖武器记录")
	borrow(expected)
	check(not elder.skill_echo and conflict.mirror.circle.visible,"普通攻击保留原回放")
	# 正式战役带 WeaponLoadout，K 是补给键，旧版震击不能越过武器系统出手。
	check(not player.get_node("EnergyShock").try_cast() and conflict.last_strike==expected,"失败的施法不更新记录")
	check(weapon.try_switch(),"切到远程副武器")
	await frames(14)
	check(weapon.try_attack() and conflict.last_strike==Echo.BOLT,"副武器弹道正常记录")
	check(conflict.mirror.kind==expected,"回放中不得换招")
	await frames(60)
