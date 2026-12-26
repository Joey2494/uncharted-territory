extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## 近距离机关共用背包的 E 键分发，墙后与门后不能隔空触发。

var label: String
var reach := 2.15
var action: Callable
var enabled := true

func _ready() -> void:
	add_to_group("world_interactables")

func can_interact(player: CharacterBody3D) -> bool:
	if not enabled or not can_process() or not is_visible_in_tree() or player.is_dead():
		return false
	var world := player.get_parent()
	if not is_in_group("combat_story_interaction") and world.has_method("is_combat_active") and world.is_combat_active():
		return false
	var start := player.global_position + Vector3.UP * 0.8
	var end := Vector3(global_position.x, start.y, global_position.z)
	if start.distance_squared_to(end) > reach * reach: return false
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, end, 1))
	return hit.is_empty() or is_ancestor_of(hit.collider)

func get_interaction_prompt() -> String:
	return "[%s] " % Keys.key("interact") + label

func try_interact(player: CharacterBody3D) -> bool:
	if not can_interact(player) or not action.is_valid(): return false
	action.call()
	return true
