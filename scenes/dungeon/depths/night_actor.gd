extends CharacterBody3D
## 角色攻击和复活沿用原战役。警示圈锁定落点，出圈、掩体或灯下都可以避险。
signal hp_changed(current: int, maximum: int)
signal state_changed(message: String)
signal battle_started
signal died

const Art = preload("res://addons/ziyuan_level05/art.gd")
const Model = preload("res://scenes/dungeon/depths/night_model.gd")
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
var telegraph := preload("res://scenes/dungeon/depths/strike_warning.gd").new()
var _aggro := false
var recovery := 0.
var world: Node3D
var enemy_id: String
var boss_name: String
var hp: int
var max_hp: int
# Preserve actual room stats in the canonical collection's per-run snapshot.
var move_speed: float:
	get: return 0.0 if chief else (2.9 if enemy_id == "slag" else 2.35)
var damage_override: int:
	get: return 2 if chief else 1
var chief := false
var awake := false
var shield := false
var phase := 1
var model: Node3D
var label: Label3D
var warning: Node3D
var progress: Node3D
var cooldown := 0.85
var wind := 0.0
var duration := 0.0
var stun := 0.0
var slow := 0.0
var cycle := 0
var aim := Vector2.ZERO
var radius := 1.6
var flare: OmniLight3D
var home: Vector2
var lure := false
# 与兵工厂敌弹共用碰撞、遮挡和耗能规则。
var _target: CharacterBody3D
var definition := {"damage":2}
var volleys:=0

func has_live_target() -> bool:
	return is_instance_valid(_target) and not _target.is_dead() and world.is_run_active() and not shield

func strike(drain:float) -> void:
	if not has_live_target() or world.protected_at(world.here()): return
	if _target.take_direct_damage(2,global_position) and drain>0:
		_target.spend_energy(minf(_target.energy,drain))

func _fire_volley() -> void:
	_target=world.player
	var aim_offset:=aim-point()
	if aim_offset.length_squared()<.01: return
	var direction:Vector3=world.pos(aim_offset.normalized())
	for angle in [-.32,0.,.32]:
		var bolt:=preload("res://addons/ziyuan_level06/black_fire.gd").new()
		add_child(bolt)
		bolt.launch(direction.rotated(Vector3.UP,angle),true,aim_offset.length())
	volleys+=1


func _ready() -> void:
	hp = max_hp
	home = point()
	add_to_group("camera_targets")
	if chief:
		add_to_group("bosses")
		set_meta("preserves_corpse",true)
	model = Model.make(enemy_id)
	model.name="Visuals"
	add_child(model)
	var body := CollisionShape3D.new()
	body.name = "CollisionShape3D"
	var shape := CapsuleShape3D.new()
	shape.radius = 1.21 if chief else 0.52
	shape.height = 2.8 if chief else 1.6
	body.shape = shape
	body.position.y = shape.height/2
	add_child(body)
	collision_layer = 0
	collision_mask = 0
	Motion.setup(self,7 if enemy_id in ["eater","hollow"] else 6,chief)
	flare = world.light(self,Vector3.UP*1.45,world.FIRE if enemy_id in ["smelter","slag","furnace"] else world.WOUND,4,0.6)
	label = preload("res://scenes/ui/enemy_health_label_3d.tscn").instantiate()
	label.name="HealthLabel"
	label.elite=chief
	label.fill_height=7
	label.minimum_width=100.
	label.maximum_width=160.
	add_child(label)
	label.bind_health_source(self,hp,max_hp)
	label.position.y=maxf(label.position.y,3.65 if chief else 2.32)
	telegraph.setup(self)
	warning = world.group_at(home,0.13)
	var red: Material = world.mat(Color("#ff4052"),true)
	Art.ring(warning,Vector3.ZERO,1.0,0.025,red)
	progress = Art.ring(warning,Vector3.ZERO,1.0,0.018,red)
	Art.rod(warning,Vector3.ZERO,Vector3.UP*0.01,1.0,world.mat(Color(1,0.13,0.2,0.26)))
	preload("res://scenes/enemies/attack_warning.gd").soften(warning)
	warning.hide()
	hide()
	set_physics_process(false)

func point() -> Vector2: return Vector2(position.x,position.z)
func is_boss() -> bool: return chief
func is_dead() -> bool: return hp <= 0
func is_encounter_active() -> bool: return awake and not is_dead()
func is_camera_threat() -> bool: return is_encounter_active()
func apply_control(seconds: float) -> void:
	if not chief: stun = maxf(stun,seconds)
func apply_slow(seconds: float) -> void: slow = maxf(slow,seconds)
func apply_weapon_slow(seconds: float,_factor: float) -> void: apply_slow(seconds)

func wake() -> void:
	if awake or is_dead(): return
	awake = true
	_target=world.player
	_aggro=true
	set_physics_process(true)
	show()
	collision_layer = 4
	collision_mask = 3
	battle_started.emit()
	state_changed.emit("苏醒")

func rest() -> void:
	if not is_encounter_active(): return
	cancel_cast()
	recovery=0.
	velocity=Vector3.ZERO
	position=world.pos(home,.04)
	awake=false
	_aggro=false
	_target=null
	collision_layer=0
	collision_mask=0
	for node in get_children():
		if node.is_in_group("l6_projectiles"):
			node.set_physics_process(false)
			node.queue_free()
	hide()
	set_physics_process(false)

func take_damage(amount: int) -> bool:
	if not is_encounter_active() or shield or amount <= 0 or not world.is_run_active() or world.player.is_dead(): return false
	if enemy_id == "furnace" and world.has_method("furnace_locked") and world.furnace_locked(): return false
	hp = maxi(0,hp-amount)
	if chief and phase == 1 and hp <= max_hp/2:
		hp = max_hp/2
		phase = 2
		cancel_cast()
		world.half_phase()
	hp_changed.emit(hp,max_hp)
	flare.light_energy = 6.0
	if is_dead():
		cancel_cast()
		collision_layer = 0
		collision_mask = 0
		hide()
		set_physics_process(false)
		if label: label.hide()
		if not has_meta("reinforcement"): world.player.get_node("ItemInventory").add_gold(38 if chief else 10,"depths:"+enemy_id)
		world.actor_down(self)
		died.emit()
	return true

func cancel_cast() -> void:
	warning.hide()
	telegraph.clear()
	wind = 0.0
	cooldown = 1.05
	recovery = .65

func _clear_line(p: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(position+Vector3.UP*0.83,world.pos(p,0.83),1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _physics_process(delta: float) -> void:
	if not is_encounter_active() or not world.is_run_active() or world.player.is_dead() or world.player.has_meta("arrival_protection"): return
	var p: Vector2 = world.here()
	var diff := p-point()
	flare.light_energy = move_toward(flare.light_energy,0.85,delta*13)
	model.position.y = sin(world.elapsed*3.6)*0.075
	if diff.length() > 0.05 and wind <= 0: model.rotation.y = atan2(diff.x,diff.y)
	if shield: return
	stun -= delta
	slow -= delta
	if stun > 0: return
	if wind > 0:
		if not telegraph.update():
			cancel_cast()
			state_changed.emit("丢失目标")
			return
		wind -= delta
		progress.scale = Vector3.ONE*clampf(1.0-wind/duration,0.02,1)
		flare.light_energy = 2.5
		if wind <= 0:
			warning.hide()
			telegraph.clear()
			var safe:bool = world.blocks_attack(p,chief and cycle%3==0) if world.has_method("blocks_attack") else world.protected_at(p)
			if enemy_id=="furnace" and cycle%3==2:
				_fire_volley()
			elif p.distance_to(aim) <= radius and not safe and _clear_line(p):
				world.player.take_direct_damage(2 if chief else 1,position)
			cooldown = (1.55 if phase == 1 else 0.98) if chief else 1.8
			if enemy_id == "furnace" and world.has_method("relief_delay"): cooldown += world.relief_delay()
			recovery=.65
			state_changed.emit("余波")
		return
	cooldown -= delta
	recovery -= delta
	if recovery>0.: return
	var to := Vector2(0,-8)-point() if lure else diff
	velocity=Vector3.ZERO
	if not chief and to.length() > (0.7 if lure else 1.42):
		var speed := 1.55 if lure else (2.9 if enemy_id == "slag" else 2.35)
		velocity = world.pos(to.normalized()*speed*(0.45 if slow > 0 else 1.0))
		Motion.steer(self,world.pos(point()+to),delta)
		move_and_slide()
	if lure:
		if to.length() < 0.8:
			lure = false
			world.lamp_drained()
		return
	if cooldown > 0 or (not chief and diff.length() > (5.8 if enemy_id == "smelter" else 2.2)) or not _clear_line(p): return
	cycle += 1
	var surge := chief and cycle%3 == 0
	duration = 1.75 if surge else (0.97 if chief else 0.82)
	wind = duration
	aim = point() if surge else p
	radius = 6.2 if surge else (2.55 if chief else 1.45)
	if surge and world.has_method("shock_radius"):
		radius = world.shock_radius()
		duration = 2.25
		wind = duration
	warning.position = world.pos(aim,0.12)
	warning.scale = Vector3(radius,1,radius)
	progress.scale = Vector3.ONE*0.01
	if enemy_id=="furnace" and cycle%3==2:
		telegraph.begin(world.player,"reflux",world.pos((aim-point()).normalized()))
		state_changed.emit("折返紫焰 · 侧移，留意回程")
	else:
		warning.visible = preload("res://scenes/enemies/attack_warning.gd").enabled_for(self)
		if not surge: telegraph.begin(world.player,"track",Vector3.ZERO)
		state_changed.emit("环震 · 退至灯下" if surge else "避开地面红印")
