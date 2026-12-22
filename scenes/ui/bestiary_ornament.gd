extends Control
## Engraved folio rules and an astronomical study plate, drawn at native resolution.
@export var study_plate := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var gold := Color("a5874e")
	gold.a = 0.32
	var r := Rect2(Vector2(10,10), size - Vector2(20,20))
	draw_rect(r, gold, false, 1)
	for point in [Vector2(16,16),Vector2(size.x-16,16),Vector2(16,size.y-16),size-Vector2(16,16)]:
		draw_circle(point, 3, gold, false, 1)
	if study_plate:
		var center := size * Vector2(0.5,0.48)
		var radius := minf(size.x * 0.41, size.y * 0.42)
		for ratio in [1.0,0.94,0.72]: draw_arc(center,radius*ratio,0,TAU,128,gold,1,true)
		for i in 48:
			var direction := Vector2.from_angle(i * TAU / 48)
			draw_line(center+direction*radius*(0.87 if i%4==0 else 0.92),center+direction*radius,gold,1,true)
		draw_line(center-Vector2(radius,0),center+Vector2(radius,0),Color(0.65,0.53,0.3,0.13))
		draw_line(center-Vector2(0,radius),center+Vector2(0,radius),Color(0.65,0.53,0.3,0.13))
	else:
		for y in range(70, int(size.y-30), 13):
			draw_line(Vector2(24,y),Vector2(size.x-24,y),Color(0.65,0.53,0.3,0.018),1)
