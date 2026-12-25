extends Node3D
## 只用统一背包的 E 入口。贴地的操作位不产生额外碰撞。
var world: Node3D
var id: String
var title: String
var radius := 1.9
var beacon: Node3D

func _ready() -> void:
	add_to_group("world_interactables")
	if id in ["heart","wick","names"] or id.begins_with("cut") or id.begins_with("relight"):
		add_to_group("combat_story_interaction")

func can_interact(actor: CharacterBody3D) -> bool:
	if not world.can_use(id) or actor != world.player or not world.is_run_active() or actor.is_dead():
		return false
	var a := actor.global_position + Vector3.UP * 0.85
	var b := global_position + Vector3.UP * 0.85
	if a.distance_to(b) > radius: return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1)).is_empty()

func get_interaction_prompt() -> String:
	return "[%s] " % preload("res://scripts/integration/game_controls.gd").key("interact") + title

func try_interact(actor: CharacterBody3D) -> bool:
	if not can_interact(actor): return false
	world.use_fixture(id)
	return true
