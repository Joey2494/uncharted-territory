extends RefCounted
## 由两条战役测试共用，路线中所有移动和机关都经过玩家移动、E 键和真实选择面板。
const Path = preload("res://scenes/dungeon/level07/night_walkways.gd")
const Battle = preload("res://tests/dungeon/battle_reader_check.gd")
var t: SceneTree
var world: Node
var host: Node
var player: CharacterBody3D
var difficult := false
var failures: int:
	get: return t.failures

func walk(x: float,y: float) -> void:
	await t.walk(x,y)

func go(p: Vector2) -> void:
	await walk(p.x,p.y)

func at(id: String) -> void:
	var p: Vector3=world.fixtures[id].position
	await walk(p.x,p.z)

func use() -> void:
	if not failures: await t.use()

func touch(id: String) -> void:
	await at(id)
	await use()

func close_page(id: String) -> void:
	if not failures: await t.close_page(id)

func frames(n: int) -> void:
	await t.frames(n)

func check(ok: bool,label: String) -> void:
	t.check(ok,label)

func capture(name: String) -> void:
	await t.capture(name)

func choose(i: int) -> void:
	var panel: Node=host._story.panel
	check(is_instance_valid(panel) and t.paused,"选择面板暂停战役")
	if failures: return
	panel.buttons[i].pressed.emit()
	await frames(4)

func exercise(tree: SceneTree) -> void:
	t=tree
	host=t.host
	world=t.world
	player=t.player
	difficult=player.character_id!="lan"
	check(host._story.has_evidence("field_note_7"),"第七关手记")
	await capture("7-起点")
	await t.map_check(7)
	await first()
	if not failures: await second()
	if not failures: await bridge()
	if not failures: await rest()
	if not failures: await shelter()
	if not failures: await balance()
	if not failures: await finale()
	if failures:
		print("NIGHT FAILED step=",world.step," room=",world.current," player=",player.position," reading=",host._story._reading_site)

func clear_wave() -> void:
	check(world.conflict.rivals.size()==2,"一波无面影")
	for enemy in world.conflict.rivals.duplicate():
		check(enemy.take_damage(99),"击退无面影")
	await frames(4)

func first() -> void:
	await touch("first")
	await close_page("runes")
	await capture("7-卡榫")
	if failures: return
	if difficult:
		await touch("peg4")
		await use()
		check(world.rings.misses==2 and not world.in_combat(),"前两次出错只作警告")
		await use()
		check(world.rings.wounded and world.in_combat(),"三次才伤甲")
		await clear_wave()
	for i in 5:
		await touch("peg"+str(i))
		check(world.rings.taken==i+1,"卡榫 "+str(i))
		if failures: return
	await close_page("first_keeper")
	check(world.route.opened("AF") and not world.route.opened("FB"),"回音洞入口开放，出口仍封闭")
	var before: Dictionary={}
	for mesh in player.get_node("Visuals").find_children("*","GeometryInstance3D",true,false):
		if mesh.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: before[mesh]=mesh.cast_shadow
	await go(Path.link("AF",12.2))
	await go(Path.link("AF",20.8))
	check(not before.is_empty() and before.keys().all(func(n): return n.cast_shadow==0),"影主确实收走投影")
	check(world.in_combat() and not world.route.opened("AF"),"影主夺影封门")
	if failures: return
	await capture("7-影主")
	var echo: CharacterBody3D=world.conflict.rivals.front()
	if "--weapons" in OS.get_cmdline_user_args(): await fight(echo,true)
	else: check(echo.take_damage(100),"取回影子")
	check(not world.route.opened("FB"),"读完影主战后记录才开门")
	await Battle.confirm(t,host)
	check(world.route.opened("FB"),"回音洞出口解锁")
	await frames(3)
	check(before.keys().all(func(n): return not is_instance_valid(n) or n.cast_shadow==before[n]),"投影随影主击败归还")

func fight(unit: Node3D,imitator: bool) -> void:
	var loadout: Node=player.get_node("WeaponLoadout")
	var borrowed:=false
	var swings:=0
	for i in 1800:
		if unit.is_dead(): break
		t._release()
		var offset:=Vector2(unit.position.x,unit.position.z)-Vector2(player.position.x,player.position.z)
		var motion:=offset.normalized()
		var ranged: bool=not loadout.current().melee
		if offset.length()>(3.1 if ranged else 1.36):
			if absf(motion.x)>.03: Input.action_press(&"move_right" if motion.x>0. else &"move_left",absf(motion.x))
			if absf(motion.y)>.03: Input.action_press(&"move_backward" if motion.y>0. else &"move_forward",absf(motion.y))
		if ranged and loadout.slots[loadout.active].ammo<=0:
			if loadout.reserve_ammo()>0: loadout.try_reload()
			else: loadout.try_switch()
		elif loadout.try_attack(): swings+=1
		borrowed=borrowed or world.conflict.echo>0.
		await t.physics_frame
	t._release()
	print("NIGHT_WEAPON ",unit.enemy_id," swings=",swings," borrowed=",borrowed," hp=",unit.hp)
	check(unit.is_dead() and swings>0,"实际武器击退 "+unit.enemy_id)
	if imitator: check(borrowed,"影主回放最近一次武器攻击")

func second() -> void:
	await go(Path.point("F",20.8,5.6))
	await go(Path.link("FB",12.))
	await walk(0,-5.7)
	check(world.eater.lure,"噬光者奔向第二灯")
	await capture("7-护灯")
	if failures: return
	if difficult:
		await frames(285)
		check(not world.lamps[1].visible and not world.eater.lure,"未拦住，灯熄灭")
	else:
		check(world.lamps[1].visible and world.eater.lure,"提前拦截")
	if "--weapons" in OS.get_cmdline_user_args(): await fight(world.eater,false)
	else: check(world.eater.take_damage(100),"击退干扰")
	await Battle.confirm(t,host)
	await touch("second")
	await close_page("night_accord")
	await capture("7-接线")
	if difficult:
		await touch("cast")
		check(world.rings.shadow_word.text=="牢" and not world.in_combat(),"单侧成牢，自动复位不刷敌")
	await touch("mirror1")
	await touch("cast")
	await close_page("second_keeper")
	check(world.lamps[1].visible and world.rings.ring and world.rings.has_shadow,"二灯修复，散光环收回，影子可投影")

func bridge() -> void:
	await walk(3.5,-8.4)
	await go(Path.link("BE",12.1))
	await go(Path.link("BE",20.1))
	await close_page("one_shadow")
	check(not world.route.opened("BE") and not world.route.opened("mid"),"陪甲在岸边，不能把甲独自留下")
	if failures: return
	await go(Path.point("E",22.5,-6.2))
	await use()
	check(world.escort.stage==world.escort.Stage.PROJECT,"偏离桥心无法放行")
	await go(Path.point("E",23.5,-6.2))
	await capture("7-投影")
	await use()
	await frames(310)
	check(world.escort.stage==world.escort.Stage.MATCH and not world.route.opened("mid"),"乙自己先过，桥上只有一道影子")
	await go(Path.point("E",21.5,-6.2))
	var pace: float=player.walk_speed
	await use()
	check(world.route.opened("mid") and world.escort.carried==difficult,"正确选择叠影过桥姿态")
	check((player.walk_speed<pace)==difficult,"只在背负甲时减速")
	await go(Path.point("E",22.5,0))
	await capture("7-叠影")
	await go(Path.point("E",22.5,5.6))
	check(is_equal_approx(player.walk_speed,pace) and world.route.opened("EC"),"抵岸后移速恢复，开放通路")
	await go(Path.link("EC",12.4))

func rest() -> void:
	await walk(11.9,1.9)
	await walk(8,4)
	await use()
	await close_page("lan_reunion" if player.character_id=="lan" else "unsent_letter")
	await close_page("quiet_fire")
	if failures: return
	await capture("7-月帘")
	await walk(6.3,4)
	await use()
	await frames(150)
	check(world.shut and not world.seen and world.resting==0,"只移帘不休眠")
	await walk(9,0)
	await use()
	await frames(31)
	check(not world.shut,"可移回原位")
	await walk(6.2,4)
	await use()
	await walk(4.9,4)
	check(world.seen and world.resting==0,"碎火认主")
	await capture("7-靠近")
	await walk(4,7)
	await frames(42)
	var partial: float = world.resting
	check(partial>0 and partial<2 and not world.can_use("fire"),"提前无法取火")
	await walk(4,4)
	await frames(12)
	var held: float = world.resting
	await walk(4,6)
	await frames(30)
	check(world.resting==held,"边缘不会反复吸引")
	await walk(4,7)
	await frames(128)
	check(world.can_use("fire"),"退开合环")
	await capture("7-安眠")
	await walk(4,4)
	await use()
	await close_page("sky_signal")
	if failures: return

	await touch("table")
	check(world.step==world.Step.REFUGE and not world.route.summit,"没有守名册不能配平")

func shelter() -> void:
	await go(Path.link("CG",12.))
	await go(Path.link("CG",20.))
	await touch("orb1")
	if difficult:
		await choose(1)
		check(world.refuge.saved.is_empty(),"矿号不能代替姓名")
		await use()
	await choose(0)
	await capture("7-守名册")
	if failures: return
	for i in [3,5,8]: await touch("orb"+str(i))
	await close_page("night_ledger")
	check(world.refuge.book and world.step==world.Step.TUNE and world.refuge.farewells.is_empty(),"四个月牙解锁联调，不要求圆点送别")
	if difficult:
		for i in [0,2,4,6,7]:
			await touch("orb"+str(i))
			await touch("farewell")
		await close_page("xiaoman_complete")
		check(world.refuge.farewells.size()==5,"完整读信，五人逐一送别")
	if failures: return
	await go(Path.point("G",20.,0.))
	await go(Path.link("CG",12.))

func tune(values: Array) -> void:
	for i in 3:
		var turns: int=(values[i]-world.rings.dials[i]+6)%6
		if turns==0: continue
		await at("dial"+str(i))
		for j in turns: await use()
	check(world.rings.dials==values,"实物预览 "+str(values))

func balance() -> void:
	var solutions: Array=[]
	var rings: RefCounted=world.rings
	check(rings.dials==[6,6,6] and rings.streak==0,"初始旧制六档")
	await touch("dialLocal2")
	check(rings.dials==[6,6,1] and rings.streak==0,"现场调节与联调台共用刻度")
	for i in 5: await use()
	check(rings.dials==[6,6,6] and rings.streak==0,"转回旧制不误判惩罚")
	for a in range(1,7):
		for b in range(1,7):
			for c in range(1,7):
				rings.dials=[a,b,c]
				if rings.diagnose()=="": solutions.append([a,b,c])
	check(solutions==[[3,3,4]],"216 种刻度只有一种正解")
	if difficult:
		await touch("table")
		await use()
		check(rings.streak==2 and not world.in_combat(),"双超限每次只计一次")
		await tune([2,3,3])
		check(rings.streak==2,"转动刻盘不影响连续计数")
		await touch("table")
		check(rings.warning=="过暗" and rings.streak==0,"过暗优先，打断连续过亮")
		await tune([3,2,4])
		await touch("table")
		check(rings.warning=="二三","3-2-4 指向二三灯路")
		await tune([3,4,3])
		await touch("table")
		check(rings.warning=="小满","3-4-3 提醒小满")
		await tune([5,3,3])
		await touch("table")
		await use()
		await use()
		await clear_wave()
		check(rings.streak==0 and not world.route.summit,"第三次才刷影，刷后清零")
	if failures: return
	await tune([3,3,4])
	await capture("7-配平")
	await touch("table")
	check(world.route.summit and not world.route.stripes[0].visible,"配平只开夜心入口")
	await walk(5,4)
	await walk(2,1.25)
	check(world.boss.is_encounter_active() and host._boss_bar.visible and world.route.stripes[0].visible,"踏入夜心才开三条近路")

func attack(pressed: bool) -> void:
	var event:=InputEventAction.new()
	event.action=&"attack"
	event.pressed=pressed
	t.root.push_input(event)
	await frames(2)

func finale() -> void:
	await capture("7-晦")
	world.boss.take_damage(999)
	check(world.boss.shield and not world.boss.take_damage(999),"强攻无法跳过抢光")
	await t.revival()
	await touch("relight2")
	await touch("relight1")
	check(world.boss.shield,"只点两灯仍有护盾")
	await touch("relight0")
	await choose(1 if difficult else 0)
	await frames(78)
	check(not world.boss.shield and world.rings.angry==difficult,"复活后可重燃，聚光会狂暴")
	if failures: return
	Input.action_press(&"attack")
	world.boss.take_damage(999)
	await Battle.confirm(t,host)
	await frames(4)
	check(not world.boss.take_damage(999) and not world.is_completion_ready(),"破壳后无敌且不结算")
	check(world.conflict.chases==0,"按住攻击跨对白不追击")
	Input.action_release(&"attack")
	await frames(4)
	if difficult:
		await attack(true)
		check(world.conflict.chases==1 and world.step==world.Step.THIN,"第一次追击只起薄壳")
		if failures: return
		await attack(false)
		var shell: Node=world.conflict.shell
		check(shell.take_damage(999) and not shell.take_damage(999),"多段伤害只破薄壳一次")
		await Battle.confirm(t,host)
		await frames(4)
		await attack(true)
		await attack(false)
		await attack(true)
		await attack(false)
		check(world.conflict.chases==2 and world.conflict.blocked and world.step==world.Step.PIPE,"小满挡住第二次追击，不再聚壳")
	await walk(0,0)
	await use()
	await close_page("broken_pipe")
	check(not world.is_exit_open(),"出示断管后仍需归还半颗火种")
	await capture("7-归还名字")
	await use()
	var connection: Node = world.get_node("FireNightConnection")
	check(connection.playing and not world.is_exit_open(), "片尾演出时出口保持关闭")
	if connection.playing: await connection.finished
	await close_page("new_pact")
	await close_page("sunrise")
	await frames(15)
	check(host.get_run_state()==host.RunState.VICTORY,"日夜新约后才结算")
	check(not host.advance_to_next_level(),"最终关无虚构下关")
	check(host.get_node("MenuNavigation").progress.is_completed(&"level7"),"写入第七关通关")
	await capture("7-结算")
