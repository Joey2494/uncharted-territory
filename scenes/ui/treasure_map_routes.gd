extends Control
## Routes only. All buildings are part of the uniformly engraved parchment artwork.
const PATHS := [
	[Vector2(.20,.35),Vector2(.31,.35),Vector2(.36,.30),Vector2(.37,.235),Vector2(.49,.215)],
	[Vector2(.49,.215),Vector2(.61,.235),Vector2(.65,.30),Vector2(.69,.345),Vector2(.79,.34)],
	[Vector2(.79,.34),Vector2(.94,.36),Vector2(.96,.47),Vector2(.945,.59),Vector2(.90,.675),Vector2(.80,.68)],
	[Vector2(.80,.68),Vector2(.68,.68),Vector2(.67,.61),Vector2(.56,.572)],
	[Vector2(.56,.572),Vector2(.42,.59),Vector2(.345,.62),Vector2(.33,.65),Vector2(.27,.665),Vector2(.17,.66)],
	[Vector2(.17,.66),Vector2(.07,.685),Vector2(.075,.81),Vector2(.19,.875),Vector2(.30,.915),Vector2(.48,.895)]
]
var revealed := PackedFloat32Array([1,0,0,0,0,0,0])
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
func set_reveal(value: PackedFloat32Array) -> void:
	revealed=value.duplicate()
	queue_redraw()
func _draw() -> void:
	var scale_factor:=size.x/1536.
	for index in PATHS.size():
		var visibility:=minf(revealed[index],revealed[index+1])
		if visibility<=.01: continue
		var points: Array=PATHS[index]
		var ink:=Color("624323",visibility*.86)
		var distance:=0.
		var tick:=0.
		for segment in points.size()-1:
			var a: Vector2=points[segment]
			var b: Vector2=points[segment+1]
			for step in 20:
				var p: Vector2=a.cubic_interpolate(b,points[maxi(0,segment-1)],points[mini(points.size()-1,segment+2)],step/20.)*size
				var q: Vector2=a.cubic_interpolate(b,points[maxi(0,segment-1)],points[mini(points.size()-1,segment+2)],(step+1)/20.)*size
				var length:=p.distance_to(q)
				if fmod(distance,maxf(4.,14.*scale_factor))<maxf(2.,8.*scale_factor):
					draw_line(p,q,ink,maxf(.65,1.45*scale_factor),true)
				if distance-tick>maxf(12.,33.*scale_factor):
					tick=distance
					var cross: Vector2=(q-p).normalized().orthogonal()*maxf(1.5,3.*scale_factor)
					draw_line(p-cross,p+cross,ink,maxf(.65,1.1*scale_factor),true)
				distance+=length
