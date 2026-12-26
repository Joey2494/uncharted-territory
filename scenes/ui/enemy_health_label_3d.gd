extends Label3D
## Billboard bar. Ordinary: aggro or recent hit; elite: active encounter. Never draw through walls.
@export var hide_when_empty := true
@export var elite := false
@export var show_before_aggro := false
@export_range(3, 16) var fill_height := 3
@export var fit_visual_size := true
@export var minimum_width := 40.0
@export var maximum_width := 108.0
var _body_width := 1.2
var _source: WeakRef
var _bar: Control
var _top: Control
var _caption := ""
const Codex = preload("res://data/enemy_codex.gd")
var _current := 0
var _maximum := 1
var _recent := 0.0
static var _bars: Array[WeakRef] = []

class BarPaint extends Control:
	var caption := ""
	var ratio := 1.0
	var current := 0
	var maximum := 1
	var elite := false
	func _draw() -> void:
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color("111519")
		frame.border_color = Color("d9b66a") if elite else Color("bdc3c7")
		frame.set_border_width_all(1)
		frame.set_corner_radius_all(2)
		draw_style_box(frame, Rect2(Vector2(0, 12), Vector2(size.x, size.y - 12)))
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("ed3e38")
		fill.set_corner_radius_all(1)
		if ratio > 0: draw_style_box(fill, Rect2(Vector2(1, 13), Vector2((size.x - 2) * ratio, size.y - 14)))
		var value := caption+"  "+get_hp_text()
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string_outline(font, Vector2((size.x - width) * 0.5, 10), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 1, Color.BLACK)
		draw_string(font, Vector2((size.x - width) * 0.5, 10), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

	func get_hp_text() -> String:
		return ("◆ " if elite else "") + "♥ %d/%d" % [current, maximum]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	text = ""
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_bar = BarPaint.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size = Vector2(84, 18) if elite else Vector2(72, 17)
	layer.add_child(_bar)
	_top = BarPaint.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.size = Vector2(214,21)
	_top.hide()
	layer.add_child(_top)
	_bars.append(weakref(self))
	update_hp(_current, _maximum)

var _combat_status := ""

func set_combat_status(value: String) -> void:
	if value == _combat_status: return
	_combat_status = value
	update_hp(_current, _maximum)

func update_hp(current: int, maximum: int) -> void:
	if current < _current: _recent = 3.0
	_current = clampi(current, 0, maxi(0, maximum))
	_maximum = maximum
	var ratio := float(_current) / maxi(1, maximum)
	text = ""
	if is_instance_valid(_bar):
		_bar.caption = _caption
		_top.caption = _caption if _combat_status.is_empty() else _caption + " · " + _combat_status
		_top.ratio = ratio
		_top.current = _current
		_top.maximum = _maximum
		_top.elite = true
		_top.queue_redraw()
		_bar.ratio = ratio
		_bar.current = _current
		_bar.maximum = maxi(0, maximum)
		_bar.elite = elite
		_bar.size = Vector2(clampf(_bar.size.x, minimum_width, maximum_width), 14 + fill_height + int(elite))
		if _current == 0: _bar.hide()
		_bar.queue_redraw()
	visible = _current > 0 and maximum > 0

func _process(delta: float) -> void:
	_recent = maxf(0, _recent - delta)
	var source = _source.get_ref() if _source != null else null
	# Keep stable labels on the canvas. Hiding and showing them every tick
	# invalidates text layout and redraws all glyphs during a moving fight.
	if not is_instance_valid(source) or _current <= 0 or not source.can_process() or not source.is_visible_in_tree():
		_conceal()
		return
	var target = source.get("_target")
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(target) or target.is_dead() or camera == null \
			or not (show_before_aggro or elite or source.get("_aggro") == true or _recent > 0) \
			or camera.is_position_behind(global_position):
		_conceal()
		return
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, global_position, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_conceal()
		return
	show()
	var screen := get_viewport().get_visible_rect().size
	if elite and not source.is_in_group("bosses") and not (source.has_method("is_boss") and source.is_boss()):
		var index := 0
		for link in _bars:
			var preceding = link.get_ref()
			if preceding == self: break
			if is_instance_valid(preceding) and is_instance_valid(preceding._top) and preceding._top.visible: index += 1
		_top.position = Vector2((screen.x-_top.size.x)*0.5,34+index*23)
		_top.show()
	if fit_visual_size:
		var world_scale: Vector3 = source.global_basis.get_scale().abs()
		var right := camera.global_basis.x * _body_width * maxf(world_scale.x, world_scale.z) * 0.5
		var pixels := camera.unproject_position(global_position + right).distance_to(camera.unproject_position(global_position - right))
		_bar.size.x = clampf(pixels, minimum_width, maximum_width)
	# Keep the full bar and HP readout above the anchor, leaving a clear pixel gap.
	var gap := 5.0 if _body_width < 1.0 else 8.0
	var at := camera.unproject_position(global_position) - Vector2(_bar.size.x * 0.5, _bar.size.y + gap)
	if at.x < 0 or at.x + _bar.size.x > screen.x or at.y < 0 or at.y + _bar.size.y > screen.y:
		_bar.hide()
		return
	# Resolve nearby overhead bars in stable instance order.
	for w in _bars:
		var other = w.get_ref()
		if not is_instance_valid(other) or other == self or other.get_instance_id() > get_instance_id(): continue
		if is_instance_valid(other._bar) and other._bar.visible:
			if Rect2(at, _bar.size).grow(2).intersects(other._bar.get_global_rect()):
				at.y = other._bar.position.y - _bar.size.y - 3
	_bar.position = at
	_bar.visible = at.y >= 0

func _conceal() -> void:
	if visible: hide()
	if is_instance_valid(_bar) and _bar.visible: _bar.hide()
	if is_instance_valid(_top) and _top.visible: _top.hide()

func bind_health_source(source: Node, initial_hp: int, maximum: int) -> bool:
	unbind_health_source()
	if not is_instance_valid(source) or not source.has_signal("hp_changed"): return false
	_source = weakref(source)
	var key := Codex.identify(source)
	_caption = str(Codex.ENTRIES.get(key,{}).get("name",source.get("boss_name") if source.get("boss_name") != null else "守卫"))
	minimum_width = maxf(minimum_width,60+_caption.length()*11)
	maximum_width = maxf(maximum_width,minimum_width)
	if fit_visual_size: _fit_to_visuals(source)
	source.connect("hp_changed", update_hp)
	source.tree_exiting.connect(_on_source_exiting, CONNECT_ONE_SHOT)
	update_hp(initial_hp, maximum)
	return true

func _fit_to_visuals(source: Node) -> void:
	var visuals := source.get_node_or_null("Visuals") as Node3D
	if visuals == null or not source is Node3D: return
	var bounds := AABB()
	var found := false
	var meshes: Array[Node] = visuals.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		var box: AABB = (source.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
	if not found: return
	# Fit the actor's own model once, so idle/attack animation cannot jitter the bar.
	position = Vector3(bounds.get_center().x, bounds.end.y + 0.12, bounds.get_center().z)
	_body_width = clampf(maxf(bounds.size.x, bounds.size.z) * 0.85, 0.45, 3.5)

func unbind_health_source() -> void:
	var source = _source.get_ref() if _source != null else null
	if is_instance_valid(source):
		if source.is_connected("hp_changed", update_hp): source.disconnect("hp_changed", update_hp)
		if source.tree_exiting.is_connected(_on_source_exiting): source.tree_exiting.disconnect(_on_source_exiting)
	_source = null

func _on_source_exiting() -> void:
	unbind_health_source()
	hide()

func _exit_tree() -> void:
	unbind_health_source()
	_bars = _bars.filter(func(w: WeakRef) -> bool: return is_instance_valid(w.get_ref()) and w.get_ref() != self)
