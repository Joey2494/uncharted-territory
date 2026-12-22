@tool
extends Node3D
## First-level-only fixed frames and moving secret-door skin; no physics or progression edits.
const FINISH := preload("res://scenes/dungeon/castle_stone_finish.gd")
var _stone := FINISH.new()

func _ready() -> void: _finish.call_deferred()

func _finish() -> void:
	var world := get_parent()
	var regions := world.get_node("Regions").get_children()
	for region in regions:
		if region.has_method("resolve_wall_junctions"): region.resolve_wall_junctions(regions)
	for frame in world.get_node("Doorways").get_children():
		if frame.has_node("CastleStoneFinish"): continue
		var art := Node3D.new()
		art.name = "CastleStoneFinish"
		frame.add_child(art)
		for key in ["LeftPillar","RightPillar","Lintel"]:
			var source := frame.get_node_or_null(key) as MeshInstance3D
			if source == null or not source.visible: continue
			var size: Vector3 = source.mesh.size
			if key == "Lintel":
				# Bronze plaques sit above the stone surface, never in the same depth plane.
				_stone.courses(art,source.position,size-Vector3(0,0,0.012),"LintelStone")
				for x in [-1,1]:
					_stone.box(art,"BronzeSeal"+str(x),source.position+Vector3(x*2.6,0,0),Vector3(0.14,0.16,size.z),Color("665336"))
			else: _stone.fit(art,_stone.PILLAR,key+"Stone",source.position,size-Vector3(0.012,0.012,0.012))
			source.hide()
		# The exit already has native stone pillars. Only its plain beam needs courses.
		for path in ["Geometry/Lintel","FrameModel/Geometry/Lintel"]:
			var beam := frame.get_node_or_null(path) as MeshInstance3D
			if beam != null and beam.visible:
				var local: Transform3D = frame.global_transform.affine_inverse()*beam.global_transform
				_stone.courses(art,local.origin,beam.mesh.size,"ExitLintelStone")
				beam.hide()
	var door: MeshInstance3D = world.get_node("RunePuzzle/HiddenDoor/MeshInstance3D")
	if not door.has_node("CastleStoneFinish"):
		# Layers hide only the original mesh, keeping its animated transform and children active.
		var art := Node3D.new()
		art.name = "CastleStoneFinish"
		door.add_child(art)
		_stone.fit(art,_stone.WALL,"SealedStoneDoor",Vector3.ZERO,door.mesh.size-Vector3(0.012,0,0.012))
		door.layers = 0
	preload("res://scenes/dungeon/royal_court.gd").new().apply(world)
