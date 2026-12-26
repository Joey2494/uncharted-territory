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
	if "--weapons" not in OS.get_cmdline_user_args():
		check(world.conflict.rivals.is_empty(),"原始独战结束后没有新增无面影")
	for enemy in world.conflict.rivals.duplicate():
		check(not host._story.reader.is_open(),"援军存活时不弹战后记录")
		if "--weapons" in OS.get_cmdline_user_args():
			if is_instance_valid(enemy) and not enemy.is_dead(): await fight(enemy,false)
		else: check(enemy.take_damage(99),"击退无面影")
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
		check(world.rings.misses==3 and world.rings.wounded and not world.in_combat(),"三次错榫保留伤甲剧情，无面影不再刷出")
		check(world.conflict.rivals.is_empty() and world.can_use("peg0"),"答错后可立即重试")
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
	check(not host._story._battle_room_is_clear("F") and not host._story._battle_room_is_clear("shell"),"影主未倒、薄壳未生成时不能提前记为清场")
	check(world.in_combat() and not world.route.opened("AF"),"影主夺影封门")
	if failures: return
	await capture("7-影主")
	var echo: CharacterBody3D=world.conflict.rivals.front()
	if "--weapons" in OS.get_cmdline_user_args(): await fight(echo,true)
	else: check(echo.take_damage(100),"取回影子")
	await clear_wave()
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
	await clear_wave()
	await Battle.confirm(t,host)
	await touch("second")
	await close_page("night_accord")
	await capture("7-接线")
	if difficult:
		await touch("cast")
		check(world.rings.shadow_word.text=="牢" and not world.in_combat(),"单侧成牢，自动复位不刷敌")
	await touch("mirror1")
	check(world.rings.thread.visible and world.rings.hook.visible and not world.rings.missing.visible,"两侧相向还差最后一点")
	await at("cast")
	check(world.rings.missing.visible,"站到对面才用影子补出约的末笔")
	await use()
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
	check(world.escort.shadow[0].visible and not world.escort.shadow[1].visible,"桥面只承载一道投影")
	check(not world.escort.natural_shadows.is_empty() and world.escort.natural_shadows.keys().all(func(n): return n.cast_shadow==0),"日光不重复投出人影")
	await capture("7-叠影")
	await go(Path.point("E",22.5,5.6))
	check(is_equal_approx(player.walk_speed,pace) and world.route.opened("EC"),"抵岸后移速恢复，开放通路")
	check(world.escort.natural_shadows.is_empty(),"离桥恢复角色的自然投影")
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
	await walk(4,6)
	await frames(35)
	check(world.resting==0. and not world.away and world.quiet.all(func(piece): return not piece.visible),"退回 2.4 以内立即清空，不能累计休火")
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
	var target: Vector2=world.refuge.target()
	check(world.refuge.MOON.all(func(i): return world.refuge.place(i).distance_to(target)>1.),"地图不标出未照亮的正确月牙")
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
	check(world.fixtures.dialLocal2.title.contains("总光 13") and world.fixtures.dialLocal2.title.contains("二三断路"),"现场预览也显示总光与断路")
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
		check(rings.ring_bands.all(func(band): return band.material_override==world.route.wound),"过亮时三座灯及联调盘都亮红环")
		await tune([2,3,3])
		check(rings.streak==2,"转动刻盘不影响连续计数")
		await touch("table")
		check(rings.warning=="过暗" and rings.streak==0,"过暗优先，打断连续过亮")
		check(rings.encroaching.size()==4 and rings.encroaching.all(func(v): return v.visible),"过暗时伤夜逼近守护的四个月牙")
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
		check(rings.streak==0 and not world.route.summit and not world.in_combat(),"第三次过亮给提示，无战斗且夜心仍锁闭")
		check(world.conflict.rivals.is_empty() and world.can_use("table"),"配平答错可继续调整")
	if failures: return
	await tune([3,3,4])
	await capture("7-配平")
	await touch("table")
	check(world.route.summit and not world.route.stripes[0].visible,"配平只开夜心入口")
	check(world.get_map_snapshot({}).paths.size()==5,"入战前没有直道标线")
	await walk(5,4)
	await walk(2,1.25)
	check(world.boss.is_encounter_active() and host._boss_bar.visible and world.route.stripes[0].visible,"踏入夜心才开三条近路")
	check(world.get_map_snapshot({}).paths.filter(func(line): return line.get("overlay",false) and line.open).size()==3,"地图实时标出三条近路")
	check(world.route.barriers.all(func(bar): return bar.get_child(0).disabled),"三条直道双向无阻")

func attack(pressed: bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_J
	event.keycode=KEY_J
	event.pressed=pressed
	t.root.push_input(event)
	await frames(2)

func hud_attack() -> void:
	var button: Button=host._hud.melee_cooldown.get_node("%ActivateButton")
	check(button.is_visible_in_tree() and not button.disabled,"鼠标普攻键可用")
	var at:=button.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=at
		event.global_position=at
		event.pressed=down
		t.root.push_input(event,true)
	await frames(2)

func finale() -> void:
	await capture("7-晦")
	world.boss.take_damage(999)
	check(world.boss.shield and not world.boss.take_damage(999),"强攻无法跳过抢光")
	await t.revival()
	if "--retry" in OS.get_cmdline_user_args():
		await preload("res://tests/dungeon/depths_retry_check.gd").repeat(t)
		if failures: return
	await touch("relight2")
	await choose(3)
	check(world.rings.called==["石生"] and not world.lamps[2].visible,"先点石生，其他三人仍在等候")
	if difficult:
		host._story.panel.decide(-1)
		await frames(3)
		check(world.can_use("relight2") and world.rings.called.size()==1,"合上守名册保留点名进度")
		await use()
	for i in [1,1,0]: await choose(i)
	check(world.rings.called==["石生","穗娘","阿照","林砚"] and world.lamps[2].visible,"按任意顺序点完四人重燃第三灯")
	check(not world.can_use("wick") and world.rings.veil.visible,"借影前真芯不可见")
	await touch("relight1")
	check(world.rings.wick_found and not world.lamps[1].visible and world.can_use("wick"),"二灯借影显芯，尚未重燃")
	await touch("wick")
	check(not world.rings.wick_found and not world.rings.veil.visible and world.lamps[1].visible,"走到真芯接回二灯")
	check(world.boss.shield,"只点两灯仍有护盾")
	await touch("relight0")
	await choose(1 if difficult else 0)
	await frames(78)
	check(not world.boss.shield and world.rings.angry==difficult,"复活后可重燃，聚光会狂暴")
	for i in 2:
		check(world.escort.figures[i].transform.is_equal_approx(world.escort.homes[i]),"两位守灯者回到自己的灯位 "+str(i))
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
		await hud_attack()
		check(world.conflict.chases==1 and world.step==world.Step.THIN,"点击 HUD 普攻，第一次追击只起薄壳")
		if failures: return
		check(not player.get_node("MeleeAttack").is_attacking(),"追击不同时挥剑")
		var shell: Node=world.conflict.shell
		check(not host._story._battle_room_is_clear("shell"),"薄壳仍有耐久时不可进入停战手记")
		check(shell.take_damage(999) and not shell.take_damage(999),"多段伤害只破薄壳一次")
		check(host._story.has_pending_battle_page(),"破壳信号先排队，释放节点后仍要完成停战阅读")
		await Battle.confirm(t,host)
		await frames(4)
		var art: Node=world.get_node("SanctumArt")
		var anchor: Vector3=art.residents[2].get_parent().global_position
		await attack(true)
		await attack(false)
		await attack(true)
		await attack(false)
		await hud_attack()
		await frames(32)
		check(world.conflict.chases==2 and world.conflict.blocked and world.step==world.Step.PIPE,"小满挡住第二次追击，不再聚壳")
		check(not player.get_node("MeleeAttack").is_attacking(),"挡击后鼠标和键盘都不再攻击")
		var xiao: Vector3=art.residents[2].global_position
		var hui: Vector3=art.accord.global_position
		var on_line:=Geometry3D.get_closest_point_to_segment(xiao,hui,player.global_position)
		check(on_line.distance_to(xiao)<.1 and hui.distance_to(xiao)>1. and xiao.distance_to(player.global_position)>.6,"小满模型站在晦与玩家之间")
		check(anchor.is_equal_approx(art.residents[2].get_parent().global_position),"第三灯的交互锚点保持原位")
	await walk(0,0)
	await use()
	await close_page("broken_pipe")
	check(not world.is_exit_open(),"出示断管后仍需归还半颗火种")
	var slot: Node=player.get_node("WeaponLoadout")
	var ammo: int=slot.slots[slot.active].ammo
	await hud_attack()
	check(slot.slots[slot.active].ammo==ammo and not player.get_node("MeleeAttack").is_attacking(),"和解期间点击普攻不耗弹也不挥剑")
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
