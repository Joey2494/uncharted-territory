extends RefCounted
## 回音洞、抢光与停战。薄壳是单独的受击体，不复活首领，也不重复战利品和结局演出。
const Art = preload("res://addons/ziyuan_level05/art.gd")
const Catalog = preload("res://addons/ziyuan_level07/catalog.gd")
const Path = preload("res://scenes/dungeon/level07/night_walkways.gd")
const Field = preload("res://scenes/skills/gravity_field.gd")
const Echo = preload("res://scenes/dungeon/level07/shadow_echo.gd")
const ECHO_DELAY := .88
var w: Node3D
var rivals: Array[CharacterBody3D] = []
var chases := 0
var armed := false
var shell: StaticBody3D
var saved_light := Vector2.ZERO
var last_strike := ""
var windup_strike := ""
var echo := 0.
var mirror: Echo
var slash: Node3D
var aim := Vector2.ZERO
var windup := -1.
var skip := 0.
var blocked := false
var reserves:Dictionary={"F":[],"B":[]}
var queue:Array=[]
var hidden_shadows := {}
var suspended: Array[CharacterBody3D]=[]

func suspend_echo() -> void:
	mirror.clear()
	echo=0.
	windup_strike=""
	for unit in rivals:
		unit.set_encounter_active(false)
		unit.position=unit.get_meta("home",unit.position)
		unit.hide()
		suspended.append(unit)
	rivals.clear()

class Shell extends StaticBody3D:
	signal cracked
	var hp:=3
	var label: Label3D
	func take_damage(amount: int) -> bool:
		if hp<=0 or amount<=0: return false
		hp=maxi(0,hp-amount)
		label.text="薄壳　♥ %d / 3"%hp
		if hp==0:
			set_deferred("collision_layer",0)
			label.hide()
			hide()
			cracked.emit()
			queue_free()
		return true
	func is_dead() -> bool: return hp<=0
	func is_encounter_active() -> bool: return hp>0

func setup(world: Node3D) -> void:
	w=world
	queue.append(["F","shadow_elder",Path.point("F",24.,0.),18,2])
	for p in [Vector2(27.,-6.),Vector2(27.,6.),Vector2(27.,1.)]:
		queue.append(["F","faceless_shade",Path.point("F",p.x,p.y),preload("res://scenes/enemies/enemy_motion.gd").level_hp(3,7),1])
	for p in [Vector2(-5.,-10.),Vector2(4.,-11.),Vector2(7.,-6.)]:
		queue.append(["B","faceless_shade",p,preload("res://scenes/enemies/enemy_motion.gd").level_hp(3,7),1])
	w.player.get_node("MeleeAttack").attack_started.connect(_record.bind(Echo.SLASH))
	w.player.get_node("WeaponLoadout").fired.connect(_shot)
	w.player.get_node("EnergyShock").released.connect(_shot)
	w.player.get_node("CharacterAbility").attack_released.connect(_record)
	mirror=Echo.new()
	w.add_child(mirror)
	slash=Node3D.new()
	w.add_child(slash)
	slash.hide()
	for i in 15:
		var a:=-1.12+float(i)*2.24/15.
		var prev:=Vector3.BACK.rotated(Vector3.UP,a)*2.4
		var next:=Vector3.BACK.rotated(Vector3.UP,a+2.24/15.)*2.4
		Art.rod(slash,prev,next,.095,w.route.wound)
		Art.rod(slash,prev*.92,next*.92,.047,w.route.amber)

func _shot(_projectile: Node3D) -> void:
	_record(Echo.BOLT)

func _record(id: String) -> void:
	last_strike=id

func prepare() -> void:
	for i in mini(3,queue.size()):
		var spec:Array=queue.pop_front()
		_spawn(spec[0],spec[1],spec[2],spec[3],spec[4])

func activate(room:String) -> void:
	var units:Array=reserves[room] if suspended.is_empty() else suspended
	for unit in units:
		if not is_instance_valid(unit) or unit.is_dead(): continue
		unit.show()
		unit.set_encounter_active(true)
		rivals.append(unit)
	suspended.clear()

func steal() -> void:
	w.step=w.Step.ECHO
	w.route.toggle("AF",false)
	if not suspended.is_empty():
		activate("F")
		return
	var env: Environment=w.get_node("WorldEnvironment").environment
	var sun: DirectionalLight3D=w.get_node("Sun")
	saved_light=Vector2(env.ambient_light_energy,sun.light_energy)
	env.ambient_light_energy*=.5
	sun.light_energy*=.5
	for mesh: GeometryInstance3D in w.player.get_node("Visuals").find_children("*","GeometryInstance3D",true,false):
		hidden_shadows[mesh]=mesh.cast_shadow
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	activate("F")
	w.hint("影主偷走了你的影子。它会模仿你刚才的攻击，利用石柱躲避。")

func _spawn(room:String,id: String,p: Vector2,hp: int,harm: int) -> void:
	var unit:=Catalog.create(id,w.player)
	unit.health_override=hp
	unit.damage_override=harm
	unit.reward_source_id="night:%s:%s:%d"%[id,room,reserves[room].size()]
	unit.position=w.pos(p,.04)
	unit.set_meta("home",unit.position)
	unit.hide()
	unit.enemy_died.connect(_down)
	if id=="shadow_elder":
		unit.reward_requested.connect(_reward)
		unit.attack_telegraphed.connect(_prepare_copy)
		unit.attack_started.connect(_copy)
	w.get_node("Combat").add_child(unit)
	unit.definition.reaction+=.5*reserves[room].size()
	reserves[room].append(unit)

func _reward(source: String,coins: int) -> void:
	w.player.get_node("ItemInventory").add_gold(coins,source)

func _down(unit: Node3D) -> void:
	rivals.erase(unit)
	if unit.enemy_id=="shadow_elder":
		mirror.clear()
		windup_strike=""
		echo=0.
		w.get_node("WorldEnvironment").environment.ambient_light_energy=saved_light.x
		w.get_node("Sun").light_energy=saved_light.y
		for mesh: GeometryInstance3D in hidden_shadows:
			if is_instance_valid(mesh): mesh.cast_shadow=hidden_shadows[mesh]
		hidden_shadows.clear()
	if not rivals.is_empty(): return
	if w.step==w.Step.ECHO:
		if w.story!=null: w.story.after_battle("F",_free_echo)
		else: _free_echo()
	elif w.step==w.Step.INTERCEPT and w.eater.is_dead():
		w.actor_down(w.eater)

func _free_echo() -> void:
	w.step=w.Step.NORTH
	w.route.toggle("AF",true)
	w.route.toggle("FB",true)
	w.hint("影子回到脚下。穿过另一端的门，向东去第二灯。")

func _prepare_copy(_id: String, move: String, _duration: float) -> void:
	# 预备借影时选招。此前未出手时，取蓄势结束前的最新一招。
	windup_strike = last_strike if move == "steal" else ""

func _copy(_id: String, move: String) -> void:
	if move != "steal" or rivals.is_empty(): return
	var elder := rivals[0]
	var strike := windup_strike if not windup_strike.is_empty() else last_strike
	windup_strike = ""
	elder.skill_echo = strike in [Echo.GRAVITY, Echo.COUNTER]
	if strike.is_empty(): return
	echo = ECHO_DELAY
	var origin := Vector2(elder.position.x,elder.position.z)
	w.hint(mirror.begin(strike,origin,w.here()))

func _echo_tick(p: Vector2, dt: float) -> void:
	if echo <= 0.: return
	echo = maxf(0.,echo-dt)
	mirror.animate(1.-echo/ECHO_DELAY)
	if echo > 0.: return
	var hit := mirror.hits(p)
	var origin: Vector3 = w.pos(mirror.source)
	mirror.clear()
	if hit: w.player.take_direct_damage(1,origin)

func advance(p: Vector2,dt: float) -> void:
	if w.player.has_meta("arrival_protection"): return
	match w.step:
		w.Step.SHADOW:
			var at:=Path.local("F",p)
			if at.x>19.65 and absf(at.y)<9.7: steal()
		w.Step.ECHO: _echo_tick(p,dt)
		w.Step.FIGHT,w.Step.LAST: _crescent(p,dt)
		w.Step.PIPE:
			if not blocked and not Input.is_action_pressed("attack") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				armed=true

func _crescent(p: Vector2,dt: float) -> void:
	if w.boss.is_dead(): return
	var furious: bool=w.rings.angry
	if windup<0.:
		skip-=dt
		if skip>0. or p.length()>13.: return
		aim=p.normalized() if p.length()>.05 else Vector2.DOWN
		windup=0.
		slash.show()
		slash.rotation.y=PI/2.-aim.angle()
		w.boss.state_changed.emit("弦月 · 向侧面闪避")
	windup+=dt
	var charge:=.84 if furious else 1.12
	var distance:=maxf(0.,windup-charge)*(10.5 if furious else 8.5)
	slash.position=w.pos(aim*distance,.34+.15*sin(windup*6.))
	slash.scale=Vector3.ONE*minf(1.,.42+windup)
	if windup>charge:
		var diff:=p-aim*distance
		if absf(diff.length()-2.4)<.54 and diff.normalized().dot(aim)>.4:
			w.player.take_direct_damage(2,Vector3.ZERO)
			distance=20.
	if distance>14.:
		slash.hide()
		windup=-1.
		skip=.72 if furious else 3.1

func cancel() -> void:
	slash.hide()
	windup=-1.
	skip=1.25

func truce() -> void:
	cancel()
	armed=false
	w.player.get_node("MeleeAttack").cancel_attack()
	w.player.get_node("CharacterAbility").cancel()
	w.player.get_node("WeaponLoadout").action_remaining=0.
	for n in w.get_children():
		if n.has_method("launch") or n.get_script()==Field:
			n.set_physics_process(false)
			n.queue_free()

func intercept_attack(pressed: bool) -> bool:
	if w.step not in [w.Step.PIPE,w.Step.SHARE,w.Step.DAWN,w.Step.END]: return false
	if w.step!=w.Step.PIPE or blocked or not armed or not pressed: return true
	armed=false
	chases+=1
	if chases==1:
		_arm_shell()
	else:
		blocked=true
		_interpose()
		w.hint("小满挡在晦面前。别打了，把断管和守名册给他看。")
	return true

func _interpose() -> void:
	# 胜利演出已经让晦退开、小满离开灯座。沿实际站位挡在两人之间，保留灯座锚点。
	var art: Node3D=w.get_node("SanctumArt")
	var xiao: Node3D=art.residents[2]
	var hui: Vector3=art.accord.global_position
	hui.y=w.global_position.y
	var delta: Vector3=w.player.global_position-hui
	delta.y=0.
	var toward:=delta.normalized() if delta.length()>.05 else Vector3.BACK
	var mark:=hui+toward*clampf(delta.length()*.55,.74,1.82)
	xiao.global_rotation.y=atan2(toward.x,toward.z)
	var move:=xiao.create_tween()
	move.tween_property(xiao,"global_position",mark,.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var arms: Node3D=xiao.get_node("Offering")
	move.parallel().tween_property(arms,"rotation:x",-.68,.34)
	move.tween_property(arms,"rotation:x",0.,.38).set_delay(.18)

func _arm_shell() -> void:
	w.step=w.Step.THIN
	shell=Shell.new()
	shell.collision_layer=4
	shell.collision_mask=0
	var hit:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.height=2.8
	shape.radius=1.22
	hit.shape=shape
	hit.position.y=1.4
	shell.add_child(hit)
	for i in 12:
		var v:=Vector3.BACK.rotated(Vector3.UP,i*TAU/12.)*1.38
		Art.rod(shell,v*.75,v+Vector3.UP*1.52,.19,w.route.obsidian)
		Art.rod(shell,v+Vector3.UP*1.52,v*.32+Vector3.UP*2.67,.13,w.route.wound,.21)
	shell.label=w.sign_at("薄壳　♥ 3 / 3",Vector2.ZERO,3.17,w.WOUND)
	shell.cracked.connect(_cracked)
	w.get_node("Combat").add_child(shell)
	w.hint("晦　你们从前就是这么做的。")

func _cracked() -> void:
	truce()
	if w.story!=null: w.story.after_battle("shell",_resume)
	else: _resume()

func _resume() -> void:
	w.step=w.Step.PIPE
	armed=false
