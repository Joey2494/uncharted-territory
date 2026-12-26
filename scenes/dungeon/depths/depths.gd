extends Node3D
## 夜炉和夜之层共享正式战役、地图与交互协议。坐标用 X、Z 表示。
signal room_changed(room_name: String, visited_count: int)
signal progression_feedback(message: String)
signal exit_reached
signal exit_unlocked
signal exit_opening_started

const Art = preload("res://addons/ziyuan_level05/art.gd")
const Items = preload("res://data/item_catalog.gd")
const Fixture = preload("res://scenes/dungeon/depths/fixture.gd")
const Enemy = preload("res://scenes/dungeon/depths/night_actor.gd")
const FIRE := Color("#ff893f")
const GOLD := Color("#ffcf7b")
const BLUE := Color("#69f5ee")
const INK := Color("#202337")
const EDGE := Color("#596478")
const BRASS := Color("#b57946")
const WOUND := Color("#e04485")
@onready var player: CharacterBody3D = $Player
@onready var hall: Node3D = $Architecture
var death_is_recoverable := true
var story: Node
var boss: CharacterBody3D
var active := false
var finished := false
var door_open := false
var names := {}
var zones := {}
var fixtures := {}
var visited := {}
var current := ""
var elapsed := 0.0
var actors: Array[CharacterBody3D] = []
var materials := {}
var burn_delay := 0.0

func pos(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x, height, p.y)

func here() -> Vector2:
	return Vector2(player.position.x, player.position.z)

func mat(color: Color, glow := false) -> StandardMaterial3D:
	var key := color.to_html() + str(glow)
	if not materials.has(key):
		materials[key] = Art.material(color, false, glow)
	return materials[key]

func group_at(p: Vector2, h := 0.0) -> Node3D:
	var n := Node3D.new()
	hall.add_child(n)
	n.position = pos(p,h)
	return n

func shape_at(p: Vector2, size: Vector3, y: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	hall.add_child(body)
	body.position = pos(p,y)
	return body

func slab(p: Vector2, size: Vector2, h: float, color: Color, y := 0.0) -> StaticBody3D:
	var body := shape_at(p, pos(size,h), y + h/2)
	Art.box(body,Vector3.ZERO,pos(size,h),mat(color))
	return body

func strip(a: Vector2,b: Vector2,width: float,color: Color,y := 0.044,glow := true) -> MeshInstance3D:
	var mesh := Art.box(hall,pos((a+b)/2,y),Vector3(a.distance_to(b),0.022,width),mat(color,glow))
	mesh.rotation.y = -(b-a).angle()
	return mesh

func trace(line: Node3D,a: Vector3,b: Vector3,thickness := 0.048) -> void:
	line.visible = a.distance_to(b) > 0.05
	if not line.visible: return
	line.position = (a+b)/2
	line.look_at(b,Vector3.RIGHT if absf((b-a).normalized().y) > 0.99 else Vector3.UP)
	line.scale = Vector3(thickness,thickness,a.distance_to(b))

func sign_at(text: String,p: Vector2,h := 1.9,color := GOLD) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = preload("res://scenes/ui/dungeon_font.tres")
	label.font_size = 40
	label.pixel_size = 0.009
	label.outline_size = 9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	hall.add_child(label)
	label.position = pos(p,h)
	return label

func light(parent: Node3D,at: Vector3,color: Color,radius: float,power := 1.6) -> OmniLight3D:
	var source := OmniLight3D.new()
	source.light_color = color
	source.light_energy = power
	source.omni_range = radius
	parent.add_child(source)
	source.position = at
	return source

func mote(p: Vector2,color := BLUE) -> Node3D:
	var n := group_at(p,1.08)
	Art.ellipsoid(n,Vector3.ZERO,Vector3(0.45,0.65,0.45),mat(color,true))
	for i in 3:
		var ring := Art.ring(n,Vector3.ZERO,0.46+i*0.055,0.018,mat(color,true))
		ring.rotation = Vector3(0.65,i*TAU/3,0.0)
	light(n,Vector3.ZERO,color,3.4,2.3)
	return n

func lantern(p: Vector2,color: Color,radius := 1.35) -> Node3D:
	var base := group_at(p)
	Art.rod(base,Vector3.ZERO,Vector3.UP*0.35,0.66,mat(EDGE),0.78)
	Art.rod(base,Vector3.UP*0.32,Vector3.UP*0.96,0.31,mat(INK),0.75)
	Art.rod(base,Vector3.UP*0.96,Vector3.UP*1.1,0.35,mat(BRASS),1.5)
	for i in 4:
		var v := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)*0.43
		Art.rod(base,v+Vector3.UP,v*0.85+Vector3.UP*1.84,0.044,mat(BRASS))
	Art.ring(base,Vector3.UP*1.81,0.36,0.05,mat(BRASS))
	var flame := group_at(p)
	Art.ellipsoid(flame,Vector3.UP*1.43,Vector3(0.5,0.86,0.5),mat(color,true))
	Art.ring(flame,Vector3.UP*0.075,radius,0.027,mat(color,true))
	light(flame,Vector3.UP*1.52,color,radius+2.7,2.6)
	return flame

func station(id: String,p: Vector2,title: String,radius := 1.9) -> Node3D:
	var target := Fixture.new()
	target.id = id
	target.title = title
	target.world = self
	target.position = pos(p)
	target.radius = radius
	target.name = id
	$Stations.add_child(target)
	fixtures[id] = target
	target.beacon = Art.ring(target, Vector3.UP*0.09,0.88,0.047,mat(GOLD,true))
	target.beacon.hide()
	return target

func enemy(id: String,title: String,p: Vector2,health: int,chief := false) -> CharacterBody3D:
	var unit := Enemy.new()
	unit.enemy_id = id
	unit.boss_name = title
	unit.max_hp = health
	unit.chief = chief
	unit.world = self
	unit.position = pos(p)
	$Combat.add_child(unit)
	actors.append(unit)
	if chief: boss = unit
	return unit

func in_combat() -> bool:
	return actors.any(func(e): return e.is_encounter_active())

func burn() -> void:
	if player.has_meta("arrival_protection"): return
	if burn_delay <= 0.0 and player.take_damage(1):
		burn_delay = 1.3

func read(id: String) -> void:
	if story == null: return
	if not story.records.has(id): story.add_page(id,"paper")
	story.inspect(id)

func begin_run() -> bool:
	if active or finished: return false
	active = true
	player.get_node("ItemInventory").grant_reward("depths:" + boss.enemy_id,{Items.REVIVAL_CARD:1,Items.HEALTH_POTION:2,Items.ENERGY_POTION:1},0)
	return true

func stop_run() -> void: active = false
func is_run_active() -> bool: return active and not finished
func get_campaign_boss() -> CharacterBody3D: return boss
func is_completion_ready() -> bool: return door_open and boss.is_dead()
func unlock_exit() -> bool: return is_completion_ready()
func is_exit_open() -> bool: return door_open
func is_exit_opening() -> bool: return false
func is_player_in_exit_area() -> bool: return finished
func get_room_count() -> int: return names.size()
func get_visited_count() -> int: return visited.size()
func get_current_room_id() -> StringName: return StringName(current)
func is_camera_target_relevant(actor: Node3D, _target: Node3D) -> bool:
	return actor in actors and actor.is_encounter_active()

func open_exit() -> void:
	if door_open or not boss.is_dead(): return
	exit_opening_started.emit()
	door_open = true
	exit_unlocked.emit()

func finish() -> void:
	if finished or not is_completion_ready() or player.is_dead(): return
	finished = true
	exit_reached.emit()

func zone_at(p: Vector2) -> String:
	for id: String in zones:
		if zones[id].has_point(p): return id
	return ""

func _physics_process(delta: float) -> void:
	if not is_run_active() or player.is_dead(): return
	elapsed += delta
	burn_delay -= delta
	var id := zone_at(here())
	if id != "" and id != current:
		current = id
		visited[id] = true
		room_changed.emit(names[id],visited.size())
	advance(delta)
	for key: String in fixtures: fixtures[key].beacon.visible = can_use(key)

func can_use(_id: String) -> bool: return false
func advance(_delta: float) -> void: pass
func protected_at(_p: Vector2) -> bool: return false
func half_phase() -> void: pass
func actor_down(_actor: CharacterBody3D) -> void: pass

func task(id: String,title: String,hint: String,done: bool,p: Vector2,place: String) -> Dictionary:
	return {"id":id,"title":title,"target":title,"detail":hint,"done":done,"count":int(done),"total":1,"point":p,"place":place}

func get_hud_objective() -> Dictionary:
	return {"title":"","category":"当前任务","progress":"","is_optional":false,"completed":[]}

func get_map_snapshot(status: Dictionary) -> Dictionary:
	var rooms: Array[Dictionary] = []
	var devices: Array[Dictionary] = []
	var enemies: Array[Dictionary] = []
	var target := {}
	var bounds: Rect2 = zones.values()[0]
	for id: String in zones:
		var r: Rect2 = zones[id]
		bounds = bounds.merge(r)
		rooms.append({"id":id,"name":names[id],"bounds":r,"polygon":PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),"visited":visited.has(id),"optional":false,"done":visited.has(id) and id != current,"zone":""})
	for unit in actors:
		if unit.is_encounter_active():
			enemies.append({"point":Vector2(unit.position.x,unit.position.z),"name":unit.boss_name})
	for key: String in fixtures:
		var f: Node3D = fixtures[key]
		if can_use(key): devices.append({"name":f.title,"point":Vector2(f.position.x,f.position.z),"available":true})
	if not status.is_empty() and not status.complete:
		var t: Dictionary = status.tasks[status.current]
		target = {"id":t.id,"name":t.place,"point":t.point,"action":t.title,"quantity":"%d/%d" % [t.count,t.total]}
	return {"rooms":rooms,"paths":[],"locks":[],"devices":devices,"enemies":enemies,"target":target,
		"bounds":bounds.grow(2.0),"observatory":true,"location":names.get(current,"入口"),"player":here()}
