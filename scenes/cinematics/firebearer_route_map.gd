extends Node3D
## Folded parchment with a hand-marked path and a stitched repair.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")


func _ready() -> void:
	var map := MESHES.new()
	map.stone(&"parchment", Color("ab8b55"), 1.15)
	map.stone(&"patch", Color("c8a970"), 1.01)
	map.solid(&"ink", Color("422d24"))
	map.solid(&"thread", Color("76624a"))
	for page in 3:
		map.box(Vector3((page - 1) * 0.226, 0.0, 0.0), Vector3(0.229, 0.014, 0.48), &"parchment",
			Vector3(0.0, sin(page * 6.0) * 0.030, (page - 1) * 0.037))
	map.box(Vector3(0.21, 0.013, 0.11), Vector3(0.24, 0.014, 0.175), &"patch", Vector3(0, -0.17, 0))
	for i in 6:
		var start := Vector3(0.112 + i * 0.028, 0.025, 0.044 + i * 0.005)
		map.rod(start, start + Vector3(0.012, 0, -0.033), 0.0034, &"thread", 4)
	var route: Array[Vector3] = [
		Vector3(-0.25, 0.015, 0.156), Vector3(-0.18, 0.015, 0.089), Vector3(-0.11, 0.015, 0.113),
		Vector3(0.036, 0.015, 0.019), Vector3(0.13, 0.015, -0.045), Vector3(0.074, 0.015, -0.11),
		Vector3(0.19, 0.015, -0.17)
	]
	for i in route.size() - 1:
		var start := route[i]
		var finish := route[i + 1]
		map.rod(start, start.lerp(finish, 0.44), 0.0045, &"ink", 4)
		map.rod(start.lerp(finish, 0.57), finish, 0.0045, &"ink", 4)
	for peak in 3:
		var at := Vector3(-0.235 + peak * 0.075, 0.016, -0.097 + sin(peak * 2.31) * 0.019)
		map.rod(at, at + Vector3(0.027, 0, -0.063), 0.0046, &"ink", 4)
		map.rod(at + Vector3(0.027, 0, -0.063), at + Vector3(0.060, 0, 0.0), 0.0046, &"ink", 4)
	map.mount(self)
