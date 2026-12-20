extends Node3D
## One room owns three lamps and one wound. No global lamp lookup across rooms.
signal lamp_changed(index: int, state: int)
signal light_seized
signal veil_dispersed
const Art = preload("art.gd")
const Veil = preload("night_veil.gd")
const LIGHT_RADIUS := 2.35
const FLOOD_RADIUS := 6.45
const REACH := 2.1
const GRACE := 4.5
enum State { DARK, LIT, VEILED }
@export var anchors: Array[Vector3] = [Vector3(-5,0,0.25),Vector3(5,0,0.25),Vector3(0,0,4.9)]
var states: Array[int] = [State.LIT,State.LIT,State.LIT]
var lamps: Array[Node3D] = []
var player: Node3D
var veil: StaticBody3D
var flooding := false
var pools := false
var grace := GRACE
var active := false
var _tick := 0.0
var _clock := 0.0
var _floor := ShaderMaterial.new()
var _art := Art.new()

func _ready() -> void:
	assert(anchors.size() == 3)
	_floor.shader = preload("tide.gdshader")
	_floor.set_shader_parameter("radius", LIGHT_RADIUS)
	_floor.set_shader_parameter("flood_radius", FLOOD_RADIUS)
	var plane := PlaneMesh.new()
	plane.size = Vector2(20,18)
	Art.mesh(self, plane, Vector3.UP * 0.012, _floor)
	for i in 3:
		var stand := Art.joint(self,"AncientLamp%d" % (i+1),anchors[i])
		lamps.append(stand)
		Art.stroke(stand,[Vector3.ZERO,Vector3.UP*0.17,Vector3.UP*0.72,Vector3.UP*0.96],[0.48,0.31,0.104,0.26],_art.dusk)
		for s: float in [-1,1]:
			Art.stroke(stand,[Vector3(0,0.5,0),Vector3(s*0.39,0.99,0),Vector3(s*0.44,1.38,0),Vector3(s*0.26,1.84,0)],[0.08,0.082,0.045,0],_art.pearl)
		var flame := Art.joint(stand,"Flame",Vector3.UP*1.29)
		Art.drop(flame,Vector3.ZERO,Vector3(0.34,0.64,0.34),Art.glow("f8c767"))
		Art.spark(flame,Vector3(0,0.08,0.16),0.35,Art.glow("fff8d5"))
		for j in 4:
			Art.spark(flame,Vector3(0.28*cos(j*2),0.52+j*0.16,0.21*sin(j*2)),0.045,Art.glow("ffde95"))
	_sync()

func _sync() -> void:
	var data := PackedVector3Array()
	for i in 3:
		var lit := states[i] == State.LIT
		lamps[i].get_node("Flame").visible = lit
		data.append(Vector3(anchors[i].x,anchors[i].z,1.0 if lit else 0.0))
	_floor.set_shader_parameter("lamps",data)
	_floor.set_shader_parameter("flood",flooding and lit_count() < 3)
	_floor.set_shader_parameter("pools",pools)

func reset(target: Node3D, vulnerable_lamps := false) -> void:
	stop()
	player = target
	pools = vulnerable_lamps
	states.fill(State.LIT)
	_sync()

func stop() -> void:
	active = false
	flooding = false
	pools = false
	grace = GRACE
	_tick = 0
	if is_instance_valid(veil):
		veil.process_mode = PROCESS_MODE_DISABLED
		veil.queue_free()
	veil = null
	if states[2] == State.VEILED: states[2] = State.DARK
	if is_node_ready(): _sync()

func lit_count() -> int: return states.count(State.LIT)
func is_lit(index: int) -> bool: return index >= 0 and index < 3 and states[index] == State.LIT

func _set_lamp(index: int, state: State) -> void:
	if states[index] == state: return
	states[index] = state
	_sync()
	lamp_changed.emit(index, state)

func extinguish(index: int) -> bool:
	if not active or not is_lit(index): return false
	_set_lamp(index, State.DARK)
	return true

func seize() -> void:
	if not active or flooding: return
	flooding = true
	grace = GRACE
	_tick = 0
	_set_lamp(0, State.DARK)
	_set_lamp(1, State.DARK)
	_set_lamp(2, State.VEILED)
	veil = Veil.new()
	veil._target = player
	veil.position = anchors[2]
	veil.dispelled.connect(_dispel)
	add_child(veil)
	light_seized.emit()

func _dispel() -> void:
	veil = null
	_set_lamp(2, State.DARK)
	veil_dispersed.emit()

func relight() -> bool:
	if not active or not can_process() or not is_instance_valid(player) or player.is_dead() or is_instance_valid(veil): return false
	for i in 3:
		if states[i] == State.DARK and player.global_position.distance_to(lamps[i].global_position) <= REACH:
			var ray := PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP, lamps[i].global_position+Vector3.UP, 1)
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
			_set_lamp(i, State.LIT)
			return true
	return false

func protected_at(pos: Vector3) -> bool:
	var p := to_local(pos)
	for i in 3:
		var d := p - anchors[i]
		if is_lit(i) and Vector2(d.x,d.z).length() <= LIGHT_RADIUS: return true
	return false

func dangerous_at(pos: Vector3) -> bool:
	var p := to_local(pos)
	if absf(p.y) > 2.0 or protected_at(pos): return false
	if flooding and lit_count() < 3 and Vector2(p.x,p.z-1).length() <= FLOOD_RADIUS: return true
	if pools:
		for i in 3:
			var d := p - anchors[i]
			if not is_lit(i) and Vector2(d.x,d.z).length() <= LIGHT_RADIUS: return true
	return false

func _physics_process(delta: float) -> void:
	_clock += delta
	_floor.set_shader_parameter("clock",_clock)
	for i in 3:
		lamps[i].get_node("Flame").position.y = 1.31+0.073*sin(_clock*3.6+i)
	if not active or not is_instance_valid(player) or player.is_dead(): return
	if not dangerous_at(player.global_position):
		_tick = 0.0
		grace = minf(GRACE, grace + delta * (2.0 if protected_at(player.global_position) else 0.55))
		return
	if grace > 0:
		grace = maxf(0, grace - delta)
		return
	_tick -= delta
	if _tick <= 0:
		_tick = 1.0
		player.take_damage(2)
