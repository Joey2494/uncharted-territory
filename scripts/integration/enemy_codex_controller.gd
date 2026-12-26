extends Node
## Only combat deaths unlock entries. Notifications never pause the world.
const Catalog = preload("res://data/enemy_codex.gd")
const Profile = preload("res://scripts/integration/player_profile.gd")
const SCREEN = preload("res://scenes/ui/EnemyCodex.tscn")
const UNLOCK_CARD = preload("res://scenes/ui/enemy_codex_unlock_card.gd")
const CREATURE_PROJECTILE = preload("res://scenes/skills/creature_projectile.gd")
@onready var host := get_parent()
var screen: Control
var unlock_card: PanelContainer
var _world: Node3D
var _pending: Array[String] = []
var _practice_known: Array[String] = []
var _snapshots: Dictionary = {}
var _return_state: Variant
var _previous_pause := false
var _previous_focus: WeakRef
var _auto_popup := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_world = host._dungeon
	_practice_known = Profile.discovered_enemies.duplicate()
	_auto_popup = "--no-bestiary-popup" not in OS.get_cmdline_user_args()
	var layer := CanvasLayer.new()
	layer.name = "EnemyCodexLayer"
	layer.layer = 50
	add_child(layer)
	screen = SCREEN.instantiate()
	layer.add_child(screen)
	screen.back_requested.connect(close)
	screen.retry_save_requested.connect(retry_save)
	unlock_card = UNLOCK_CARD.new()
	layer.add_child(unlock_card)
	host.get_node("MenuNavigation").bestiary = screen
	host._commerce.pause_menu.get_node("%EnemyCodexButton").pressed.connect(open_library)
	for actor in _world.find_children("*", "CharacterBody3D", true, false): record_actor(actor)
	get_tree().node_added.connect(_on_node_added)

func get_known() -> Array[String]:
	return _practice_known.duplicate() if host.practice_run else Profile.discovered_enemies.duplicate()

func is_open() -> bool:
	return is_instance_valid(screen) and screen.visible

func _can_record() -> bool:
	return not host._transition_queued and host._run_state == host.RunState.PLAYING and not host._player.is_dead()

func record_actor(actor: Node) -> void:
	# Watching a dormant actor or a summon grants no discovery by itself.
	if not is_instance_valid(actor) or not _world.is_ancestor_of(actor): return
	if not actor.is_node_ready() or actor.is_queued_for_deletion(): return
	if actor.has_method("is_dead") and actor.is_dead(): return
	var id := Catalog.identify(actor)
	if not actor.has_signal("died"): return
	# Broodlings are configured just after add_child; identify them at death.
	if id.is_empty() and actor.get_script() != CREATURE_PROJECTILE: return
	var callback := _on_actor_defeated.bind(actor)
	if not actor.is_connected("died", callback): actor.connect("died", callback)

func _on_actor_defeated(actor: Node) -> void:
	if not _can_record() or not is_instance_valid(actor) or not _world.is_ancestor_of(actor): return
	if not actor.has_method("is_dead") or not actor.is_dead(): return
	# Cleanup/decoy dissolution is not a kill, even when it emits died.
	if actor.get("hp") != null and actor.hp > 0: return
	var id := Catalog.identify(actor)
	if id.is_empty(): return
	if not actor.has_meta("drop_rolled") and actor != host._boss and not actor.is_in_group("bosses") and not actor.is_in_group("summoned_units") and not actor.get_meta("is_summoned",false) and id != "broodling" and not (actor.has_method("is_boss") and actor.is_boss()):
		actor.set_meta("drop_rolled",true)
		if randf() < 0.15:
			var at: Vector3 = actor.global_position
			at.y = 0.32
			for prop in get_tree().get_nodes_in_group("world_interactables"):
				if not prop is Node3D or not _world.is_ancestor_of(prop): continue
				if prop.global_position.distance_to(at) < 2.8:
					var destination: Vector3 = host._player.global_position
					destination.y = at.y
					var direction: Vector3 = (destination-prop.global_position).normalized()
					var alternative: Vector3 = prop.global_position + direction*3.2
					alternative.y = at.y
					var ray := PhysicsRayQueryParameters3D.create(at,alternative,1)
					if _world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): at = alternative
			preload("res://data/reward_balance.gd").spawn.call_deferred(_world,"mana:"+str(actor.get_instance_id()),{"items":{preload("res://data/item_catalog.gd").ENERGY_POTION:1}},at)
	var numbers := Catalog.stats(id).duplicate()
	if actor.get("max_hp") != null: numbers.hp = actor.max_hp
	if actor.get("move_speed") != null: numbers.speed = actor.move_speed
	if actor.get("damage_override") != null and actor.damage_override > 0: numbers.damage = actor.damage_override
	if id == "broodling" and actor.get("_speed") != null: numbers.speed = actor._speed
	_snapshots[id] = numbers
	if id in get_known(): return
	if host.practice_run: _practice_known.append(id)
	else: Profile.discover_enemy(id)
	if _auto_popup and id not in _pending: _pending.append(id)

func _on_node_added(node: Node) -> void:
	if node is CharacterBody3D and _world.is_ancestor_of(node):
		# Connect before the first physics tick, including short-lived summons.
		node.ready.connect(record_actor.bind(node), CONNECT_ONE_SHOT)

func _process(delta: float) -> void:
	if unlock_card.current_id.is_empty() and _pending.is_empty(): return
	# The entry is saved on death. Keep its large model card off the arena
	# until the last attacker and the post-battle story are both finished.
	if host._items.in_combat() or (is_instance_valid(host._story) and not host._story._battle_page.is_empty()):
		unlock_card.hide()
		return
	var navigation := host.get_node("MenuNavigation")
	var can_notify: bool = _can_record() and not get_tree().paused and not is_open() \
		and not host._is_dungeon_modal_open() and host._commerce.view == host._commerce.View.NONE \
		and not navigation.settings_screen.visible and not navigation.load_error.visible
	unlock_card.visible = can_notify and not unlock_card.current_id.is_empty()
	if not can_notify: return
	unlock_card.advance(delta)
	if unlock_card.current_id.is_empty() and not _pending.is_empty():
		unlock_card.present(_pending.pop_front())

func open_library() -> bool:
	if is_open() or host._transition_queued or host._player.is_dead(): return false
	if host._run_state not in [host.RunState.MENU, host.RunState.PLAYING, host.RunState.PAUSED]: return false
	if host._is_dungeon_modal_open() or host._commerce.view not in [host._commerce.View.NONE, host._commerce.View.PAUSE]: return false
	var navigation := host.get_node("MenuNavigation")
	if navigation.settings_screen.visible or navigation.load_error.visible: return false
	if host._run_state == host.RunState.MENU and not host._start_screen.visible: return false
	return _open()

func _open() -> bool:
	if is_open(): return false
	_return_state = host._run_state
	_previous_pause = get_tree().paused
	var focus := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	host._run_state = host.RunState.CODEX
	get_tree().paused = true
	host._refresh_overlay()
	unlock_card.hide()
	var known := get_known()
	var id: String = known[0] if not known.is_empty() else Catalog.IDS[0]
	screen.present(known, id, Profile.bestiary_unsaved and not host.practice_run, _snapshots)
	return true

func close() -> void:
	if not is_open(): return
	screen.hide()
	host._run_state = _return_state
	get_tree().paused = _previous_pause
	host._refresh_overlay()
	var focus: Control = _previous_focus.get_ref() if _previous_focus != null else null
	if is_instance_valid(focus) and focus.is_visible_in_tree(): focus.grab_focus.call_deferred()

func retry_save() -> void:
	if host.practice_run or not is_open(): return
	Profile.save()
	screen.present(get_known(), screen.selected_id, Profile.bestiary_unsaved, _snapshots)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo() \
		and (event.physical_keycode if event.physical_keycode != 0 else event.keycode) == KEY_B:
		if open_library(): get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if is_open(): get_tree().paused = _previous_pause
