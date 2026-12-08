extends Control
## 在读物纸面上画出被刮去的字：半透明刮痕底 + 交叉划痕，不靠正文说明。
var target: Label
var paper := Color("#f0e2c3")
var font: Font

func configure(label: Label, base: Color, fnt: Font) -> void:
	target = label
	paper = base
	font = fnt
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(target) or target.text.is_empty() or font == null: return
	var first_line := String(target.text.split("\n", false)[0])
	var width := font.get_string_size(first_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	if width <= 1.0: return
	var origin: Vector2 = get_global_transform().affine_inverse() * target.get_global_rect().position
	var band := Rect2(origin + Vector2(-4, 1), Vector2(width + 8, 25))
	draw_rect(band, Color(paper.r, paper.g, paper.b, 0.42), true)
	var scratch := Color(paper).darkened(0.52)
	for i in 5:
		var y := band.position.y + 3.5 + float(i) * 4.2
		var wobble := float(i % 2) * 2.0 - 1.0
		draw_line(
			Vector2(band.position.x + 2.0 + wobble, y),
			Vector2(band.end.x - 3.0 - wobble, y + wobble),
			scratch,
			1.2,
			true
		)
	for i in 3:
		var x := band.position.x + width * (0.22 + 0.28 * float(i))
		draw_line(
			Vector2(x, band.position.y + 2.0),
			Vector2(x + 3.0, band.end.y - 2.0),
			Color(scratch.r, scratch.g, scratch.b, 0.55),
			1.0,
			true
		)
