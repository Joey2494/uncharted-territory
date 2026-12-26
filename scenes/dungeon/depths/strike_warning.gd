extends RefCounted
## 共用瞄准线和脚下标记。近战、突进、投射物分别按实际攻击宽度绘制。
const Warning = preload("res://scenes/enemies/attack_warning.gd")
const Art = preload("res://addons/ziyuan_level05/art.gd")
var zone: MeshInstance3D
var _sides: Array[MeshInstance3D]=[]
var marker: Node3D
var _beam: MeshInstance3D
var _source: Node3D
var _target: Node3D
var tracking := false

func setup(unit: Node3D) -> void:
	_source=unit
	zone=Warning.make(unit)
	if unit.enemy_id=="furnace":
		for side in 2: _sides.append(Warning.make(unit))
	marker=Node3D.new()
	marker.name="TrackedTarget"
	unit.add_child(marker)
	marker.top_level=true
	var red:=Warning.faint_material()
	Art.ring(marker,Vector3.ZERO,.59,.047,red)
	_beam=Art.box(marker,Vector3.ZERO,Vector3.ONE,red)
	marker.hide()

func begin(target: Node3D,move:String,direction:Vector3,second:bool=false) -> void:
	_target=target
	var origin:=_source.global_position
	var distance:=((target.global_position-origin)*Vector3(1,0,1)).length()
	var length:=0.
	var width:=.35
	var angle:=0.
	match move:
		"snuff": length=2.2; width=.60
		"wick": length=22.5; width=.28
		"sabre": length=2.56; angle=146.
		"thrust": length=4.72; width=.36
		"pounce": length=6.27; width=.80
		"shards": length=27.; angle=28.
		"decree": length=25.5; angle=50. if second else 25.
		"tribute":
			if second: length=25.5; angle=15.
		"sceptre": length=2.88; width=.36
		"eclipse":
			if _source.enemy_id=="lightless_king": length=9.2; width=.72
			else: length=1.7; angle=360.
		"lunge": length=5.33; width=.59
		"roll": length=9.56; width=.96
		"ram": length=6.14; width=.81
		"scoop": length=1.73; width=.72
		"press": length=2.25; width=.82
		"breath": length=21.; angle=65. if second else 33.
		"reflux": length=clampf(distance+1.45,4.,10.5); width=.70
		"gaze": length=21.; angle=77.
		"bite": length=1.54; width=.64
		"rend": length=4.13; width=.78
		"dive": length=7.1; width=.78
		"steal": length=distance+.36; width=.72
		"fold": length=18.; width=4.1
		"crescent": length=18.; angle=96.
		"constellation": length=18.; angle=66.
		"undertow": length=18.; width=5.8
	if length>0.:
		if angle>0.: Warning.show_sector(zone,origin,direction,length,angle)
		else: Warning.show_lane(zone,origin,direction,length,width)
		if move=="reflux":
			for i in _sides.size():
				Warning.show_lane(_sides[i],origin,direction.rotated(Vector3.UP,(2*i-1)*.32),length,width)
	if move in ["track","pounce","thrust","roll","dive","steal","reflux","gaze","lunge","ram","rend"]:
		tracking=true
		update()

func update() -> bool:
	if not tracking: return true
	var start:=_source.global_position
	var end:=_target.global_position
	var eye:=start+Vector3.UP*.84
	var ray:=PhysicsRayQueryParameters3D.create(eye,Vector3(end.x,eye.y,end.z),1)
	if not _source.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		clear()
		return false
	marker.visible = Warning.enabled_for(_source)
	marker.global_position=end+Vector3.UP*.11
	var offset:=(start-end)*Vector3(1,0,1)
	_beam.position=offset*.5
	_beam.rotation.y=atan2(offset.x,offset.z)
	_beam.scale=Vector3(.053,.024,maxf(.01,offset.length()))
	return true

func clear() -> void:
	tracking=false
	if marker: marker.hide()
	if zone: zone.hide()
	for side in _sides: side.hide()
