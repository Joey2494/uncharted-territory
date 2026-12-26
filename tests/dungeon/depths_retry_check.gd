extends RefCounted
## 在正式战役中连续两次选择返回检查点，然后步行回到同一阶段。
static func repeat(t:SceneTree) -> void:
	var host:Node=t.host
	var world:Node=t.world
	var player:CharacterBody3D=t.player
	var boss:Node=host._boss
	var gold:int=host._items.gold
	var cards:int=host._items.get_revive_card_count()
	var boss_hp:int=boss.hp
	for round_index in 2:
		for i in 90:
			if not player.has_meta("arrival_protection"): break
			await t.frames(1)
		player._invulnerability_remaining=0.
		t.check(player.take_damage(999),"触发第 %d 次死亡选择" % (round_index+1))
		await t.frames(160)
		t.check(host.get_run_state()==host.RunState.REVIVE and host._revive.panel.visible,"显示本次死亡选择")
		if t.failures: return
		host._revive.abandon_button.pressed.emit()
		t.check(host.get_run_state()==host.RunState.PLAYING and player.has_meta("arrival_protection"),"重试立即获得入场保护")
		t.check(player.hp==player.max_hp and player.energy==player.max_energy,"重试补满生命和能量")
		t.check(host._items.gold==gold and host._items.get_revive_card_count()==cards,"重试保留金币与复活卡")
		t.check(not host._boss_bar.visible and not world.in_combat(),"安全房间无战斗、首领栏收起")
		player._invulnerability_remaining=500.
		await t.frames(77)
		var back:String=world.get_current_room_id()
		t.check(host._safety.checkpoint_name.begins_with(back) and not world.in_combat(),"重试位于原安全房间 "+back+" / "+host._safety.checkpoint_name)
		t.check(not player.has_meta("arrival_protection") and player.can_process(),"保护结束后可移动")
		if t.failures: return
		match host.level_id:
			5:
				t.check(back=="N" and world.ritual.done() and world.gates.NG.is_open(),"寝殿灯阵保持完成")
				await t.walk(0,-88)
				t.check(boss.crown_target.visible and boss.boss_phase==2 and world.throne._timers.size()==2,"王冠与灯阵恢复第二阶段")
			6:
				if back=="I": await t.walk(21,0)
				await t.walk(39,0)
				t.check(world.cycle.cuts==2 and boss.phase==2,"断管进度保留")
			7:
				if back=="G":
					var path:Vector2=world.route.point("G",15.,0.)
					await t.walk(path.x,path.y)
				await t.walk(5,4)
				await t.walk(2,1.25)
				t.check(world.step==world.Step.RESCUE and boss.shield,"返回抢光阶段")
		t.check(host._boss_bar.visible and boss.is_encounter_active() and boss.hp==boss_hp,"重入时首领生命与血条一致")
		if t.failures: return
