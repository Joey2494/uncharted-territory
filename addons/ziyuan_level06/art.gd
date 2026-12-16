extends "res://addons/ziyuan_level05/art.gd"
## All joints face -Z. Keep the palette local to each rig so its embers can cool independently.
var iron := material(Color("58616a"), true)
var edge := material(Color("959892"), true)
var ash := material(Color("85867d"))
var brass := material(Color("858071"), true)
var soot := material(Color("454b51"))
var hide_red := material(Color("55352f"))
var heat := material(Color("e3ac56"), false, true)
var gold := material(Color("d8b578"), false, true)
var void_ink := material(Color("06040e"))

static func joint(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	node.position = at
	return node

# Uneven, flat-shaded clinker and hammered plate. The ridge is offset towards the front.
static func facet(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rim := [Vector3(-0.46, 0.22, -0.32), Vector3(-0.22, 0.44, 0.24),
		Vector3(0.35, 0.27, 0.43), Vector3(0.5, -0.2, 0.14),
		Vector3(0.16, -0.48, -0.34), Vector3(-0.34, -0.33, -0.26)]
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		for vertex: Vector3 in [a, b, Vector3(0.08, 0.08, -0.59), b, a, Vector3(-0.12, -0.19, 0.52)]:
			tool.add_vertex(vertex * size)
	tool.generate_normals()
	return mesh(parent, tool.commit(), at, mat)

func legs(root: Node3D, heavy: bool) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var s := 1.2 if heavy else 1.0
	for side: float in [-1, 1]:
		var leg := joint(root, "LegL" if side < 0 else "LegR", Vector3(side * 0.19, 0.82, 0) * s)
		leg.scale = Vector3.ONE * s
		result.append(leg)
		rod(leg, Vector3.ZERO, Vector3(0, -0.7, 0), 0.135, soot, 0.8)
		rod(leg, Vector3(0, -0.66, 0), Vector3(0, -0.36, -0.035), 0.13, iron, 1.25)
		ring(leg, Vector3(0, -0.42, -0.03), 0.145, 0.022, brass)
		box(leg, Vector3(0, -0.72, -0.075), Vector3(0.28, 0.18, 0.44), iron)
		if heavy:
			facet(leg, Vector3(0, -0.32, -0.155), Vector3(0.38, 0.42, 0.25), edge)
			box(leg, Vector3(0, -0.7, -0.27), Vector3(0.29, 0.13, 0.13), brass)
	return result

func smith(body: Node3D) -> void:
	rod(body, Vector3.ZERO, Vector3(0, 0.64, 0), 0.27, ash, 1.34)
	cloth(body, Vector3(0, 0.46, 0), 0.31, 0.42, 0.82, hide_red)
	box(body, Vector3(0, 0.08, -0.286), Vector3(0.51, 0.84, 0.065), soot)
	for s: float in [-1, 1]:
		rod(body, Vector3(s * 0.22, 0.46, -0.32), Vector3(s * 0.19, 0.71, 0.14), 0.047, brass)
		ellipsoid(body, Vector3(s * 0.185, 0.39, -0.327), Vector3.ONE * 0.072, brass)
	ring(body, Vector3(0, 0.07, 0), 0.37, 0.041, brass).scale.z = 0.9
	box(body, Vector3(0, 0.07, -0.34), Vector3(0.16, 0.11, 0.05), brass)
	# Open ore basket and projecting coals.
	var hod := joint(body, "Hod", Vector3(0, 0.23, 0.33))
	hod.rotation.x = 0.32
	rod(hod, Vector3.ZERO, Vector3.UP * 0.67, 0.235, iron, 1.42)
	for y: float in [0.12, 0.64]:
		ring(hod, Vector3.UP * y, 0.237 + y * 0.15, 0.032, brass)
	for i in 6:
		facet(hod, Vector3(0.18 * cos(i), 0.73 + 0.07 * sin(i * 4), 0.18 * sin(i)), Vector3(0.24, 0.29, 0.23), heat if i % 3 == 0 else soot)
	var mask := joint(body, "Mask", Vector3(0, 0.87, -0.17))
	rod(mask, Vector3.DOWN * 0.24, Vector3.UP * 0.19, 0.182, iron, 1.37)
	rod(mask, Vector3.UP * 0.14, Vector3.UP * 0.2, 0.345, brass, 0.96)
	rod(mask, Vector3.UP * 0.2, Vector3.UP * 0.29, 0.247, ash, 0.75)
	box(mask, Vector3(0, -0.012, -0.204), Vector3(0.36, 0.32, 0.088), brass)
	box(mask, Vector3(0, 0.045, -0.25), Vector3(0.32, 0.107, 0.04), soot)
	box(mask, Vector3(0, 0.046, -0.274), Vector3(0.23, 0.032, 0.014), gold)
	for x in range(-1, 2):
		box(mask, Vector3(x * 0.076, -0.097, -0.251), Vector3(0.035, 0.1, 0.015), soot)
	var arms := joint(body, "Arms", Vector3(0, 0.55, 0))
	for s: float in [-1, 1]:
		var hand := Vector3(s * 0.36, -0.61, -0.34)
		rod(arms, Vector3(s * 0.34, 0, 0), Vector3(s * 0.48, -0.38, 0), 0.143, hide_red, 0.8)
		rod(arms, Vector3(s * 0.48, -0.38, 0), hand, 0.123, iron)
		ellipsoid(arms, hand, Vector3.ONE * 0.255, ash)
	rod(arms, Vector3(-0.52, -0.62, -0.37), Vector3(0.52, -0.62, -0.37), 0.048, brass)
	var tray := joint(arms, "FeedTray", Vector3(0, -0.7, -0.72))
	box(tray, Vector3.ZERO, Vector3(0.76, 0.08, 0.75), edge)
	for s: float in [-1, 1]:
		box(tray, Vector3(s * 0.364, 0.1, 0), Vector3(0.053, 0.22, 0.75), iron)
	for i in 5:
		facet(tray, Vector3(cos(i * 1.8) * 0.2, 0.1, sin(i * 1.8) * 0.2), Vector3(0.28, 0.26, 0.25), heat if i % 2 else soot)

func beast(body: Node3D) -> void:
	ellipsoid(body, Vector3.ZERO, Vector3(1.36, 1.25, 1.46), heat)
	# Staggered segmented carapace wraps around the rolling axis.
	for row in range(-1, 2):
		for i in 9:
			var angle := TAU * i / 9.0 + 0.23 * row
			var plate := joint(body, "Scute", Vector3(row * 0.435, 0, 0))
			plate.rotation.x = angle
			var r := 0.64 if row == 0 else 0.48
			var shard := facet(plate, Vector3(row * 0.025, 0, -r), Vector3(0.69, 0.63, 0.44), ash if (i + row) % 4 == 0 else iron)
			shard.rotation.y = -row * 0.77
	for s: float in [-1, 1]:
		facet(body, Vector3(s * 0.66, 0, 0), Vector3(0.4, 0.8, 0.8), soot)
		for i in 3:
			rod(body, Vector3(s * 0.43, 0.42, -0.38 + i * 0.34), Vector3(s * 0.57, 0.85, -0.13 + i * 0.34), 0.14, soot, 0.04)
	var limbs := joint(body, "Limbs", Vector3.ZERO)
	for s: float in [-1, 1]:
		for z: float in [-0.5, 0.48]:
			var foot := Vector3(s * 0.72, -0.61, z)
			rod(limbs, Vector3(s * 0.43, -0.06, z), foot, 0.155, heat)
			facet(limbs, foot + Vector3.UP * 0.11, Vector3(0.55, 0.57, 0.59), iron)
			for j in 3:
				rod(limbs, foot + Vector3((j - 1) * 0.112, 0, -0.12), foot + Vector3((j - 1) * 0.14, -0.07, -0.4), 0.09, brass, 0.02)
	var head := joint(limbs, "Head", Vector3(0, -0.14, -0.71))
	facet(head, Vector3.ZERO, Vector3(1.12, 0.89, 0.85), soot)
	for s: float in [-1, 1]:
		facet(head, Vector3(s * 0.34, 0.21, -0.1), Vector3(0.63, 0.47, 0.58), ash)
		ellipsoid(head, Vector3(s * 0.235, 0.012, -0.345), Vector3(0.27, 0.11, 0.12), gold).rotation.z = s * 0.35
		rod(head, Vector3(s * 0.34, -0.28, -0.26), Vector3(s * 0.47, 0.12, -0.62), 0.12, brass, 0.0)
	box(head, Vector3(0, -0.178, -0.38), Vector3(0.51, 0.055, 0.05), heat)
	facet(head, Vector3(0, -0.27, -0.25), Vector3(0.72, 0.21, 0.55), iron)

func knight(body: Node3D) -> void:
	rod(body, Vector3.ZERO, Vector3(0, 0.83, 0), 0.33, soot, 1.6)
	cloth(body, Vector3.UP * 0.22, 0.36, 0.58, 0.63, hide_red)
	for i in 3:
		rod(body, Vector3.UP * (0.05 + 0.14 * i), Vector3.UP * (0.19 + 0.14 * i), 0.455 - 0.02 * i, iron, 0.88)
		ring(body, Vector3.UP * (0.05 + 0.14 * i), 0.449 - 0.02 * i, 0.02, brass)
	facet(body, Vector3(0, 0.65, -0.07), Vector3(1.27, 0.92, 0.87), edge)
	for s: float in [-1, 1]:
		for i in 3:
			var rib := box(body, Vector3(s * 0.218, 0.48 + i * 0.13, -0.45), Vector3(0.43, 0.112, 0.105), iron)
			rib.rotation.z = s * 0.38
			rib.rotation.y = s * 0.32
		rod(body, Vector3(s * 0.04, 0.48, -0.52), Vector3(s * 0.33, 0.86, -0.435), 0.029, heat)
	ring(body, Vector3(0, 0.94, 0), 0.4, 0.064, brass)
	var helm := joint(body, "Helm", Vector3(0, 1.18, -0.095))
	rod(helm, Vector3.DOWN * 0.26, Vector3.UP * 0.19, 0.265, iron, 1.06)
	rod(helm, Vector3.UP * 0.18, Vector3.UP * 0.32, 0.29, edge, 0.36)
	box(helm, Vector3(0, 0.03, -0.267), Vector3(0.485, 0.068, 0.075), gold)
	box(helm, Vector3(0, -0.044, -0.3), Vector3(0.071, 0.35, 0.049), brass)
	for s: float in [-1, 1]:
		rod(helm, Vector3(s * 0.255, 0, 0), Vector3(s * 0.39, 0.5, 0.14), 0.077, brass, 0.3)
		var arm := joint(body, "Left" if s < 0 else "Right", Vector3(s * 0.635, 0.84, 0))
		rod(arm, Vector3.ZERO, Vector3.DOWN * 0.9, 0.17, hide_red)
		ellipsoid(arm, Vector3.ZERO, Vector3(0.71, 0.63, 0.77), iron)
		for j in 2:
			rod(arm, Vector3.UP * (-0.17 + j * 0.17), Vector3.UP * (j * 0.17), 0.396, edge if j else brass, 0.85)
		for j in 3:
			rod(arm, Vector3((j - 1) * 0.18, 0.18, 0), Vector3((j - 1) * 0.19 + s * 0.09, 0.41 + j * 0.09, 0.08), 0.084, soot, 0.45)
		rod(arm, Vector3(0, -0.97, 0), Vector3.DOWN * 0.42, 0.294, iron, 0.74)
		for y: float in [-0.92, -0.52]:
			ring(arm, Vector3.UP * y, 0.27, 0.042, brass)
		for j in 3:
			box(arm, Vector3((j - 1) * 0.114, -0.72, -0.247), Vector3(0.043, 0.26, 0.056), heat)
			box(arm, Vector3((j - 1) * 0.148, -1.05, -0.063), Vector3(0.134, 0.235, 0.36), edge)

func furnace(body: Node3D, base: Node3D) -> void:
	rod(base, Vector3.ZERO, Vector3.UP * 0.49, 1.53, iron, 0.94)
	for y: float in [0.08, 0.4]:
		ring(base, Vector3.UP * y, 1.47, 0.065, brass)
	for i in 12:
		var foot := joint(base, "Anchor", Vector3.ZERO)
		foot.rotation.y = i * TAU / 12
		box(foot, Vector3(0, 0.25, -1.46), Vector3(0.37, 0.49, 0.35), ash).rotation.x = 0.24
		box(foot, Vector3(0, 0.31, -1.67), Vector3(0.18, 0.12, 0.04), heat)
	rod(body, Vector3.UP * 0.42, Vector3.UP * 2.9, 1.19, iron, 0.92)
	rod(body, Vector3.UP * 2.9, Vector3.UP * 3.39, 1.13, ash, 0.68)
	for y: float in [0.64, 2.9, 3.38]:
		ring(body, Vector3.UP * y, 0.79 if y > 3 else 1.15, 0.074, brass)
	for i in 12:
		var vent := joint(body, "Vent", Vector3.ZERO)
		vent.rotation.y = i * TAU / 12
		box(vent, Vector3(0, 3.125, -0.957), Vector3(0.2, 0.44, 0.045), heat).rotation.x = 0.62
	for s: float in [-1, 1]:
		for j in 3:
			var pipe := Vector3(s * (1.35 - 0.32 * j), 0, -0.21 + j * 0.49)
			var h := 3.2 + 0.49 * j
			rod(body, pipe + Vector3.UP * 0.55, pipe + Vector3.UP * h, 0.245, iron, 0.87)
			for y: float in [0.85, 2.45, h - 0.15]:
				ring(body, pipe + Vector3.UP * y, 0.241, 0.045, brass)
			rod(body, pipe + Vector3.UP * h, pipe + Vector3.UP * (h + 0.04), 0.174, heat)
		for i in 3:
			var start := Vector3(s * 1.29, 1.05 + i * 0.41, -0.4)
			var elbow := start + Vector3(s * 0.24, 0.16, -0.35)
			rod(body, start, elbow, 0.124, edge)
			rod(body, elbow, elbow + Vector3(-s * 0.58, 0.1, -0.38), 0.124, brass)
	var mouth := joint(body, "Mouth", Vector3(0, 1.8, -1.1))
	rod(mouth, Vector3.BACK * 0.52, Vector3.FORWARD * 0.18, 1.16, soot, 0.94)
	ring(mouth, Vector3.FORWARD * 0.19, 1.06, 0.093, brass).rotation.x = PI / 2
	ring(mouth, Vector3.FORWARD * 0.2, 0.91, 0.047, heat).rotation.x = PI / 2
	var eye := joint(mouth, "Eye", Vector3.FORWARD * 0.24)
	ellipsoid(eye, Vector3.ZERO, Vector3(1.78, 1.78, 0.14), void_ink)
	ellipsoid(eye, Vector3.FORWARD * 0.09, Vector3(1.45, 0.77, 0.16), heat)
	var iris := joint(eye, "Iris", Vector3.ZERO)
	ellipsoid(iris, Vector3.FORWARD * 0.16, Vector3(0.68, 0.68, 0.14), gold)
	ellipsoid(iris, Vector3.FORWARD * 0.24, Vector3(0.18, 0.67, 0.075), void_ink)
	eye.hide()
	var grate := joint(mouth, "Grate", Vector3.FORWARD * 0.235)
	ellipsoid(grate, Vector3.ZERO, Vector3(1.79, 1.79, 0.08), heat)
	for i in range(-3, 4):
		box(grate, Vector3(i * 0.24, 0, -0.062), Vector3(0.127, sqrt(0.8 - i * i * 0.0576) * 2, 0.084), soot)
	for s: float in [-1, 1]:
		var shell := joint(mouth, "ShellL" if s < 0 else "ShellR", Vector3.ZERO)
		for i in 8:
			var angle := (i + 0.5) * PI / 8
			var rib := joint(shell, "Rib", Vector3.ZERO)
			rib.rotation.z = -s * angle
			box(rib, Vector3(0, 1.11, -0.28), Vector3(0.41, 0.29, 0.18), iron)
			ellipsoid(rib, Vector3(0, 1.11, -0.38), Vector3.ONE * 0.117, edge)
			rod(rib, Vector3(0, 0.99, -0.32), Vector3(0, 0.63 if i % 2 else 0.78, -0.39), 0.12, brass, 0.025)
		box(shell, Vector3(s * 0.215, 0, -0.36), Vector3(0.35, 1.75, 0.13), iron)
		for j in 4:
			box(shell, Vector3(s * 0.22, -0.36 + j * 0.24, -0.434), Vector3(0.23, 0.063, 0.025), gold)

static var _surface_noise: NoiseTexture2D
static var _normal_noise: NoiseTexture2D
static func material(color: Color,metal:=false,glow:=false) -> StandardMaterial3D:
	var result:=preload("res://addons/ziyuan_level05/art.gd").material(color,metal,glow)
	if glow or color.a<1.0: return result
	if _surface_noise==null:
		var noise:=FastNoiseLite.new()
		noise.seed=6017
		noise.frequency=.045
		noise.fractal_octaves=4
		_surface_noise=NoiseTexture2D.new()
		_surface_noise.width=512
		_surface_noise.height=512
		_surface_noise.noise=noise
		_surface_noise.seamless=true
		var ramp:=Gradient.new()
		ramp.set_color(0,Color(.91,.91,.91))
		ramp.set_color(1,Color(.97,.97,.97))
		_surface_noise.color_ramp=ramp
		_normal_noise=NoiseTexture2D.new()
		_normal_noise.width=512
		_normal_noise.height=512
		_normal_noise.noise=noise
		_normal_noise.seamless=true
		_normal_noise.as_normal_map=true
		_normal_noise.bump_strength=.08
	result.albedo_texture=_surface_noise
	result.roughness_texture=_surface_noise
	result.roughness=.7 if metal else .91
	result.normal_enabled=true
	result.normal_texture=_normal_noise
	result.normal_scale=.12
	result.uv1_triplanar=true
	result.uv1_scale=Vector3.ONE*1.7
	return result
