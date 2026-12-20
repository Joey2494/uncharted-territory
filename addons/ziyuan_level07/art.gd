extends RefCounted
## Layered night forms with subdued mineral and woven surfaces. Local -Z is the face.
const SILK = preload("silk.gdshader")
var dark := wash("101b2b", "526875", 0.55)
var dusk := wash("182538", "778e9b", 0.64)
var plume := wash("1c2b3b", "728995", 0.66, 0.08)
var veil := wash("1b2e40", "6f9baa", 0.60, 0.12)
var pearl := wash("77858e", "b9c4c3", 0.74)
var frost := wash("345a6d", "8bb1bb", 0.80)
var iris := wash("3a4058", "aaa6ba", 0.65)
var moon := glow("b2d0d0")
var star := glow("7194aa")
var lilac := glow("aba9c0")
var abyss := glow("121b28")

static func wash(ink: String, rim: String, shine: float, flutter := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SILK
	mat.set_shader_parameter("ink", Color(ink))
	mat.set_shader_parameter("rim", Color(rim))
	mat.set_shader_parameter("sheen", shine)
	mat.set_shader_parameter("flutter", flutter)
	return mat

static func glow(color: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

static func joint(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = at
	parent.add_child(node)
	return node

static func mesh(parent: Node3D, geometry: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = geometry
	node.position = at
	node.material_override = mat
	parent.add_child(node)
	return node

static func drop(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 16
	ball.rings = 9
	var view := mesh(parent, ball, at, mat)
	view.scale = size
	return view

static func spark(parent: Node3D, at: Vector3, size: float, mat: Material) -> Node3D:
	var node := joint(parent, "Star", at)
	for i in 2:
		var gem := PrismMesh.new()
		gem.size = Vector3(size * 0.54, size, size * 0.45)
		mesh(node, gem, Vector3.UP * size * (0.5 if i == 0 else -0.5), mat).rotation.z = i * PI
	drop(node, Vector3.ZERO, Vector3(1.48, 0.19, 0.22) * size, mat)
	return node

# Catmull-Rom centerline, parallel-transported cross sections. Flat sections form fins.
static func stroke(parent: Node3D, knots: Array, radii: Array, mat: Material, depth := 1.0) -> MeshInstance3D:
	var centers: Array[Vector3] = []
	var widths: Array[float] = []
	var last := knots.size() - 1
	for i in last:
		var a: Vector3 = knots[i]
		var b: Vector3 = knots[i + 1]
		for j in 4:
			var t := j * 0.25
			centers.append(a.cubic_interpolate(b, knots[maxi(0, i-1)], knots[mini(last, i+2)], t))
			widths.append(lerpf(radii[i], radii[i+1], t))
	centers.append(knots[last])
	widths.append(radii[last])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3.BACK
	const SIDES := 10
	for i in centers.size():
		var tangent := (centers[mini(i+1, centers.size()-1)] - centers[maxi(0, i-1)]).normalized()
		if absf(normal.dot(tangent)) > 0.998: normal = Vector3.UP if absf(tangent.y) < 0.99 else Vector3.RIGHT
		var lateral := tangent.cross(normal).normalized()
		normal = lateral.cross(tangent).normalized()
		for j in SIDES:
			var angle := TAU * j / SIDES
			var u := lateral * cos(angle)
			var v := normal * sin(angle)
			surface.set_normal((u + v / depth).normalized())
			surface.set_uv(Vector2(float(j) / SIDES, float(i) / (centers.size()-1)))
			surface.add_vertex(centers[i] + maxf(0.001, widths[i]) * (u + v * depth))
			if i == 0: continue
			var k := i * SIDES + j
			var next := i * SIDES + (j+1) % SIDES
			for index in [k - SIDES, k, next, next, next - SIDES, k - SIDES]:
				surface.add_index(index)
	var view := mesh(parent, surface.commit(), Vector3.ZERO, mat)
	view.extra_cull_margin = 0.24
	return view

static func arc(parent: Node3D, center: Vector3, radius: float, start: float, end: float, width: float, mat: Material) -> Node3D:
	var points := []
	var sizes := []
	for i in 17:
		var angle := lerpf(start, end, i / 16.0)
		points.append(center + Vector3(cos(angle), sin(angle), 0) * radius)
		sizes.append(width * sin(PI * i / 16))
	return stroke(parent, points, sizes, mat, 0.6)

func shade(body: Node3D) -> void:
	stroke(body, [Vector3(0,-0.21,0), Vector3.ZERO, Vector3(0,0.45,0.07), Vector3(0,0.7,-0.05), Vector3(0,0.92,-0.29)], [0,0.18,0.16,0.3,0.1], dark, 0.79)
	var head := joint(body, "Face", Vector3(0,0.99,-0.31))
	drop(head, Vector3.ZERO, Vector3(0.52,0.64,0.46), dusk)
	# Unbroken blank face. The only opening is a separate jaw below it.
	drop(head, Vector3(0,-0.015,-0.112), Vector3(0.42,0.56,0.255), pearl)
	var jaw := joint(head, "Jaw", Vector3(0,-0.205,-0.04))
	drop(jaw, Vector3(0,-0.042,-0.105), Vector3(0.41,0.19,0.29), abyss)
	for i in 6:
		stroke(jaw, [Vector3((i-2.5)*0.056,-0.086,-0.19), Vector3((i-2.5)*0.05,0.045,-0.2)], [0.03,0], moon)
	for s: float in [-1,1]:
		var leg := joint(body, "FootL" if s < 0 else "FootR", Vector3(s*0.14,0,0))
		stroke(leg, [Vector3.ZERO,Vector3(s*0.08,-0.37,-0.12),Vector3(s*0.09,-0.75,0.04),Vector3(s*0.1,-0.83,-0.22)], [0.14,0.115,0.066,0], dark)
		var arm := joint(body,"HandL" if s < 0 else "HandR",Vector3(s*0.26,0.64,0))
		stroke(arm,[Vector3.ZERO,Vector3(s*0.28,-0.35,0.1),Vector3(s*0.31,-0.7,-0.14),Vector3(s*0.26,-0.97,-0.34)], [0.15,0.085,0.108,0.054], dusk)
		for i in 4:
			var x := s * (0.19 + i * 0.052)
			stroke(arm, [Vector3(s*0.26,-0.9,-0.3),Vector3(x,-1.06,-0.42),Vector3(x-s*0.085,-1.21+i*0.05,-0.51)], [0.054,0.036,0], frost)
		for i in 3:
			stroke(body, [Vector3(0,0.42-i*0.1,-0.15),Vector3(s*0.16,0.5-i*0.1,-0.076),Vector3(s*0.18,0.58-i*0.1,0)], [0.007,0.025,0], star)
			stroke(body, [Vector3(s*0.09,0.65,0.09),Vector3(s*(0.31+i*0.09),0.86-i*0.18,0.34),Vector3(s*(0.49+i*0.1),0.65-i*0.21,0.66),Vector3(s*(0.51+i*0.11),1.03-i*0.28,0.96)], [0.07,0.12,0.05,0], veil,0.31)
	spark(body, Vector3(0,0.48,-0.156),0.107,moon)

func devourer(body: Node3D) -> void:
	# Swallowtail wings, scalloped lower lobes, eye spots and threadlike tails.
	drop(body,Vector3.ZERO,Vector3(0.54,0.97,0.6),dark)
	drop(body,Vector3(0,0.09,-0.22),Vector3(0.42,0.56,0.19),iris)
	drop(body,Vector3(0,0.09,-0.3),Vector3(0.29,0.38,0.11),abyss)
	spark(body,Vector3(0,0.1,-0.37),0.112,moon)
	for s: float in [-1,1]:
		var wing := joint(body, "WingL" if s < 0 else "WingR", Vector3(s*0.15,0,0))
		for i in 5:
			var p := Vector3(s*(1.63-i*0.12),1.02-i*0.32,0.13+0.05*i)
			var middle := Vector3(p.x*0.68,p.y*0.59-0.12,0.02)
			stroke(wing, [Vector3.ZERO,middle*0.62,middle,p], [0.047,0.26,0.24,0], dusk if i % 2 == 0 else dark,0.25)
			stroke(wing, [Vector3(0,0,-0.07),middle+Vector3(0,0,-0.08),p], [0.014,0.022,0], frost)
		stroke(wing,[Vector3.ZERO,Vector3(s*0.5,0.56,0),Vector3(s*1.13,0.78,0),Vector3(s*1.7,1.06,0.18)], [0.09,0.19,0.125,0], frost,0.35)
		var spot := Vector3(s*0.89,0.23,-0.109)
		drop(wing,spot,Vector3(0.51,0.51,0.115),iris)
		drop(wing,spot+Vector3.FORWARD*0.05,Vector3(0.41,0.43,0.09),abyss)
		arc(wing,spot+Vector3.FORWARD*0.11,0.133,-2.9,1.4,0.037,lilac)
		spark(wing,spot+Vector3.FORWARD*0.13,0.068,moon)
		for i in 4:
			drop(wing, Vector3(s*(1.34-0.071*i),0.56-i*0.188,0.016),Vector3.ONE*0.065,moon)
		stroke(wing,[Vector3(0,-0.18,0),Vector3(s*0.55,-0.41,0.12),Vector3(s*0.87,-0.69,0.22),Vector3(s*0.68,-1.1,0.36),Vector3(s*0.96,-1.25,0.59)], [0.076,0.32,0.12,0.055,0],plume,0.24)
		stroke(body,[Vector3(s*0.1,0.3,0),Vector3(s*0.15,0.66,-0.15),Vector3(s*0.43,0.9,-0.12),Vector3(s*0.56,0.87,-0.08)], [0.038,0.024,0.019,0],pearl)
		spark(body,Vector3(s*0.52,0.89,-0.08),0.081,lilac)
		stroke(body,[Vector3(s*0.12,-0.19,-0.12),Vector3(s*0.15,-0.52,-0.35),Vector3(s*0.09,-0.78,-0.52),Vector3(0,-0.91,-0.5)], [0.043,0.042,0.021,0],frost)

func elder(body: Node3D) -> void:
	stroke(body, [Vector3(0,-1.32,0.12),Vector3(0,-0.8,0.13),Vector3.ZERO,Vector3(0,0.62,0),Vector3(0,0.94,-0.19)], [0.01,0.61,0.36,0.53,0.18], dark,0.72)
	for i in 11:
		var a := TAU*i/11.0
		var d := Vector3(cos(a),0,sin(a))
		stroke(body, [Vector3(0,0.48,0),d*0.42+Vector3.UP*0.12,d*0.54+Vector3.DOWN*0.64,d*0.76+Vector3(0.24,-1.25+0.2*sin(3*a),0.12)], [0.21,0.175,0.225,0], veil if i%2 else plume,0.4)
	var hood := joint(body,"Hood",Vector3(0,0.84,-0.18))
	drop(hood,Vector3.ZERO,Vector3(0.92,1.05,0.88),dusk)
	drop(hood,Vector3(0,-0.035,-0.26),Vector3(0.71,0.81,0.55),abyss)
	arc(hood,Vector3(0,0.12,0.23),0.84,0.23,PI-0.23,0.129,iris)
	arc(hood,Vector3(0,0.12,0.22),0.76,0.18,PI-0.18,0.014,lilac)
	spark(hood,Vector3(0,0.88,0.02),0.19,moon)
	for i in range(-3,4):
		var x := i*0.058
		stroke(hood,[Vector3(x,-0.14,-0.49),Vector3(x*1.22,-0.38,-0.52),Vector3(x*0.81,-0.64,-0.61),Vector3(x*0.2+0.08,-1.11+absf(x)*2,-0.73)], [0.046,0.068,0.039,0],pearl if i%2 else frost,0.62)
	for s: float in [-1,1]:
		stroke(hood,[Vector3(s*0.02,0.01,-0.545),Vector3(s*0.115,0.05,-0.54),Vector3(s*0.26,0.09,-0.48)],[0.008,0.031,0],moon)
		stroke(hood,[Vector3(0,0.41,-0.36),Vector3(s*0.32,0.21,-0.38),Vector3(s*0.44,-0.24,-0.21),Vector3(s*0.7,-0.55,-0.05)],[0.058,0.108,0.09,0],iris)
		var arm := joint(body,"SleeveL" if s < 0 else "SleeveR",Vector3(s*0.37,0.52,0))
		stroke(arm,[Vector3.ZERO,Vector3(s*0.47,-0.21,-0.04),Vector3(s*0.76,-0.12,-0.31),Vector3(s*0.82,0,-0.41)],[0.19,0.26,0.34,0.1],dusk)
		for i in 4:
			var offset := Vector3(s*(0.45+i*0.14),-0.15,i*-0.095)
			stroke(arm,[offset,offset+Vector3(0,-0.41,0),offset+Vector3(s*0.18,-0.8,0.16),offset+Vector3(-s*0.05,-1.5+i*0.155,0.32)],[0.09,0.18,0.12,0],plume if i%2 else veil,0.31)
			var finger := Vector3(s*(0.72+i*0.076),0.22,-0.49)
			stroke(arm, [Vector3(s*0.82,-0.06,-0.41),finger,finger+Vector3(-s*0.04,0.18-i*0.019,-0.13)], [0.064,0.037,0],pearl)
		spark(arm,Vector3(s*0.84,0.58,-0.53),0.145,lilac)
		for i in 3:
			var origin := Vector3(s*(0.76+0.25*i),0.91+0.17*i,0.25)
			stroke(body, [origin,origin+Vector3(s*0.14,0.24,0),origin+Vector3(s*0.21,0.43,-0.13)], [0,0.095,0],iris,0.47)
			drop(body,origin+Vector3.DOWN*0.09,Vector3.ONE*0.08,star)

func hui(body: Node3D) -> void:
	# A suspended stag, a night sky carried between its branches.
	var halo := joint(body,"Sky",Vector3(0,2.78,0.42))
	drop(halo,Vector3.ZERO,Vector3(2.61,2.61,0.24),abyss)
	for i in 3:
		arc(halo,Vector3.ZERO,1.35,i*TAU/3.0+0.06,(i+1)*TAU/3.0-0.06,0.043,frost)
	for i in 27:
		var a := i * 2.4
		var r := 0.36 + i % 8 * 0.13
		var pos := Vector3(cos(a)*r,sin(a)*r,-0.17)
		if i%5 == 0: spark(halo,pos,0.085,moon)
		else: drop(halo,pos,Vector3.ONE*0.045,star)
	stroke(body,[Vector3(0,0.14,0.3),Vector3(0,1.12,0.4),Vector3(0,1.9,0),Vector3(0,2.87,-0.23)], [0,0.58,0.76,0.42],dusk)
	for i in 9:
		var x := (i-4)*0.138
		stroke(body,[Vector3(x,1.92,-0.13),Vector3(x*1.1,1.22,-0.33),Vector3(x*1.36,0.59,-0.25),Vector3(x*1.48+0.24,0.08+absf(x)*0.58,0.1)], [0.12,0.24,0.14,0], veil if i%2 else plume,0.44)
	var heart := joint(body,"Heart",Vector3(0,1.5,-0.81))
	drop(heart,Vector3.ZERO,Vector3(0.49,0.73,0.29),iris)
	spark(heart,Vector3.FORWARD*0.14,0.31,moon)
	var skull := joint(body,"Crown",Vector3(0,2.63,-0.67))
	stroke(skull,[Vector3(0,0.68,0.22),Vector3(0,0.21,0),Vector3(0,-0.14,-0.22),Vector3(0,-0.48,-0.48),Vector3(0,-0.61,-0.54)], [0.08,0.58,0.45,0.24,0.01],dark,0.84)
	spark(skull,Vector3(0,0.24,-0.52),0.19,moon)
	for s: float in [-1,1]:
		var branch := joint(skull,"BoughL" if s < 0 else "BoughR",Vector3(s*0.32,0.28,0))
		stroke(branch,[Vector3.ZERO,Vector3(s*0.46,0.38,0.09),Vector3(s*1.15,0.57,0.13),Vector3(s*1.72,1.01,0.18),Vector3(s*1.88,1.5,0.09)], [0.18,0.14,0.1,0.066,0],pearl)
		for i in 4:
			var at := Vector3(s*(0.37+i*0.37),0.34+i*0.157,0.085)
			var tip := at+Vector3(s*(0.02+i*0.08),0.98-i*0.1,-0.18)
			stroke(branch, [at,at+Vector3(s*0.24,0.34,0),tip], [0.094,0.058,0],frost if i%2 else pearl)
			stroke(branch, [at+Vector3(s*0.23,0.31,0),at+Vector3(s*0.48,0.53,-0.03),at+Vector3(s*0.51,0.76,-0.08)], [0.049,0.029,0],pearl)
			spark(branch,tip,0.068+0.016*i,moon)
		stroke(skull,[Vector3(s*0.3,0.11,0),Vector3(s*0.92,0.14,0.04),Vector3(s*1.32,0.38,0.15)], [0.11,0.21,0],frost,0.39)
		stroke(skull,[Vector3(s*0.033,0.51,-0.32),Vector3(s*0.39,0.31,-0.33),Vector3(s*0.45,0.01,-0.31),Vector3(s*0.16,-0.52,-0.61)], [0.047,0.129,0.064,0],pearl)
		stroke(skull,[Vector3(s*0.065,-0.127,-0.65),Vector3(s*0.24,-0.025,-0.59),Vector3(s*0.41,0.042,-0.48)],[0,0.071,0],moon).name="EyeL" if s<0. else "EyeR"
		var mantle := joint(body,"MantleL" if s < 0 else "MantleR",Vector3(s*0.45,2.06,-0.02))
		for j in 6:
			var reach := 2.48-j*0.24
			var tail := Vector3(s*reach,0.36-j*0.38,0.17+j*0.092)
			var elbow := Vector3(s*reach*0.6,-0.24-j*0.14,-0.02)
			stroke(mantle,[Vector3.ZERO,elbow*0.5+Vector3.UP*0.085,elbow,tail],[0.21,0.37,0.24,0],plume if j%2 else dusk,0.41)
			stroke(mantle,[Vector3(0,0,-0.2),elbow+Vector3.FORWARD*0.13,tail],[0.035,0.024,0],frost,0.45)
			spark(mantle,tail,0.074,star)
		for j in 3:
			var pos := Vector3(s*(0.32+j*0.14),1.86-j*0.21,-0.65)
			stroke(body,[pos, pos+Vector3(s*0.53,0.18,0.2),pos+Vector3(s*0.78,0.49,0.3)],[0.03,0.14,0],iris,0.4)
		var shell := joint(body,"ShellL" if s < 0 else "ShellR",Vector3.ZERO)
		stroke(shell,[Vector3(0,2,-0.7),Vector3(s*0.18,1.56,-0.94),Vector3(s*0.12,1.22,-0.9),Vector3(0,0.67,-0.54)], [0.09,0.24,0.17,0],dark,0.68)
		stroke(shell,[Vector3(s*0.04,1.91,-1),Vector3(s*0.27,1.55,-1.088),Vector3(s*0.09,1.27,-1.026),Vector3(0,0.83,-0.68)], [0.02,0.051,0.025,0],lilac)
		var scar := joint(body,"FissureL" if s < 0 else "FissureR",Vector3.ZERO)
		for j in 5:
			var p := Vector3(s*(0.72+j*0.37),2.05-j*0.28,-0.49)
			stroke(scar,[p,p+Vector3(s*0.1,0.28,0),p+Vector3(s*0.43,0.62,0)],[0.018,0.112,0],iris,0.4)
			spark(scar,p,0.094,lilac)
		scar.hide()
