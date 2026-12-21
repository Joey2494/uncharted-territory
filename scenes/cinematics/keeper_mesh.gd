extends "res://scenes/cinematics/royal_kingdom_meshes.gd"
## Cross sections run from crown to base. Each row defines height, lateral
## radius, depth radius, forward offset and optional horizontal offset.
func loft(key: StringName, rows: Array, sides := 12, power := 1.0) -> void:
	var previous := PackedVector3Array()
	for row: Array in rows:
		var ring := PackedVector3Array()
		var center := Vector3(row[4] if row.size() > 4 else 0., row[0], row[3])
		for i in sides:
			var a := TAU * i / sides
			var x := signf(sin(a)) * pow(absf(sin(a)), power)
			var z := signf(cos(a)) * pow(absf(cos(a)), power)
			ring.append(center + Vector3(x * row[1], 0, z * row[2]))
		for i in sides:
			var j := (i + 1) % sides
			if previous.is_empty():
				_cap(center, ring[j], ring[i], Vector3.UP, key)
			else:
				var n := (ring[i] - previous[i]).cross(previous[j] - previous[i]).normalized()
				_quad(previous[i], previous[j], ring[j], ring[i], n, key)
			if row == rows.back():
				_cap(center, ring[i], ring[j], Vector3.DOWN, key)
		previous = ring

func _cap(center: Vector3, a: Vector3, b: Vector3, normal: Vector3, key: StringName) -> void:
	var batch := _batch(_triangles, key)
	for point: Vector3 in [center,a,b]:
		batch.set_normal(normal)
		batch.set_uv(Vector2(point.x,point.z))
		batch.add_vertex(point)

func face() -> void:
	loft(&"skin", [
		[.286,.095,.109,.006],[.243,.188,.198,.015],[.155,.239,.234,.027],
		[.067,.246,.244,.036],[.015,.244,.231,.039],[-.055,.239,.24,.04],
		[-.135,.206,.215,.054],[-.201,.144,.162,.076],[-.233,.09,.111,.098]
	], 16, .84)
	loft(&"skin", [[.069,.028,.017,.268],[-.028,.032,.046,.285],
		[-.065,.048,.053,.304],[-.087,.058,.037,.308],[-.103,.034,.025,.295]],8)
	# A swept-back silver crown, bound at the nape.
	loft(&"ash", [[.34,.071,.094,-.06],[.316,.174,.18,-.052],
		[.268,.23,.244,-.045],[.184,.259,.261,-.074],[.074,.268,.246,-.091],
		[-.067,.246,.193,-.117],[-.178,.193,.142,-.131]],16)
	loft(&"hair", [[.185,.051,.057,-.389],[.156,.121,.115,-.396],
		[.079,.152,.147,-.397],[-.02,.139,.127,-.389],[-.069,.073,.073,-.381]])
	rod(Vector3(0,.071,-.301),Vector3(0,.071,-.371),.167,&"hem",14)
	rod(Vector3(0,.071,-.349),Vector3(0,.071,-.365),.17,&"brass",14)
	for side: float in [-1.,1.]:
		loft(&"skin", [[.017,.028,.044,.041,.25*side],[-.043,.048,.053,.044,.251*side],
			[-.113,.023,.033,.055,.239*side]],8)
		loft(&"hair", [[.307,.067,.085,.114,.086*side],[.265,.104,.098,.139,.123*side],
			[.207,.085,.108,.13,.172*side],[.139,.055,.089,.117,.213*side],
			[.051,.033,.062,.128,.237*side],[-.069,.018,.033,.135,.226*side]],9)
		loft(&"silver", [[.242,.031,.045,.198,.141*side],[.199,.034,.041,.197,.179*side],
			[.113,.009,.02,.18,.222*side]],7)
		loft(&"hair", [[.012,.017,.037,.129,.23*side],[-.08,.038,.077,.143,.213*side],
			[-.17,.059,.092,.148,.175*side],[-.265,.021,.045,.204,.123*side]],8)
		loft(&"silver", [[.09,.022,.015,.282,.058*side],[.067,.075,.029,.268,.103*side],
			[.044,.071,.021,.262,.132*side],[.031,.018,.012,.234,.193*side]],8)
		rod(Vector3(.074*side,-.018,.277),Vector3(.154*side,-.027,.25),.005,&"crease")
	loft(&"ash", [[-.092,.181,.068,.198],[-.165,.204,.124,.187],
		[-.252,.152,.119,.199],[-.344,.066,.068,.236],[-.374,.014,.021,.247]])
	for i in range(-2,3):
		var x := i*.064
		var rise := absf(x)*.59
		loft(&"silver" if i%2 == 0 else &"hair", [
			[-.152,.048,.039,.269-rise*.38,x],[-.213,.065,.058,.277-rise*.48,x],
			[-.301+rise*.7,.047,.052,.27-rise*.46,x*.89],
			[-.389+rise,.005,.008,.277-rise*.45,x*.76]],7)
	for side: float in [-1.,1.]:
		loft(&"silver", [[-.089,.024,.018,.31,.032*side],[-.112,.069,.043,.311,.069*side],
			[-.139,.065,.037,.308,.105*side],[-.188,.009,.012,.289,.163*side]],8)


func mantle() -> void:
	loft(&"tunic", [[1.45,.153,.143,0],[1.31,.34,.239,-.044],[1.13,.378,.279,-.032],
		[.88,.341,.279,-.019],[.766,.351,.263,.01],[.669,.433,.389,.103]])
	loft(&"leather", [[.916,.355,.287,-.012],[.819,.357,.287,.002]])
	box(Vector3(0,.871,.296),Vector3(.144,.095,.033),&"brass")
	box(Vector3(0,.871,.317),Vector3(.099,.054,.021),&"leather")
	loft(&"cloak", [[1.439,.195,.184,-.027],[1.354,.343,.251,-.073],
		[1.255,.469,.303,-.072],[1.093,.513,.322,-.054],[1.043,.521,.316,-.051]])
	loft(&"trim", [[1.093,.517,.326,-.054],[1.063,.528,.326,-.052]])
	loft(&"scarf", [[1.493,.216,.196,-.016],[1.412,.316,.248,-.027],
		[1.339,.353,.259,-.022],[1.267,.331,.258,-.011]])
	loft(&"hem", [[1.365,.344,.265,-.024],[1.315,.365,.276,-.019],
		[1.252,.343,.262,-.016],[1.213,.276,.249,.001]])
	for side: float in [-1.,1.]:
		rod(Vector3(.355*side,1.291,.12),Vector3(.219*side,1.21,.232),.018,&"trim")
		rod(Vector3(.219*side,1.21,.232),Vector3(0,1.141,.284),.018,&"trim")
		rod(Vector3(.22*side,1.07,.221),Vector3(.109*side,.919,.271),.015,&"hem")
	box(Vector3(0,1.141,.295),Vector3(.136,.136,.038),&"brass",Vector3(0,0,PI/4))
	box(Vector3(0,1.141,.322),Vector3(.093,.093,.026),&"leather",Vector3(0,0,PI/4))
	box(Vector3(0,1.141,.341),Vector3(.051,.051,.019),&"amber",Vector3(0,0,PI/4))

	# The idle hand rests across the thigh. The other hand follows the route map.
	rod(Vector3(.324,.824,.319), Vector3(.303,.811,.402), .122, &"leather",12)
	rod(Vector3(.307,.813,.387), Vector3(.303,.811,.403), .124, &"trim",12)
	loft(&"cloak", [[1.312,.343,.136,-.178],[1.126,.403,.126,-.235],
		[.88,.362,.103,-.291],[.659,.386,.069,-.341],[.519,.401,.045,-.35]])

func robe() -> void:
	loft(&"tunic", [[.812,.323,.3,.065],[.741,.401,.408,.148],
		[.668,.436,.483,.181],[.501,.448,.485,.183],[.433,.446,.457,.196]],16,.8)
	loft(&"hem", [[.499,.451,.489,.183],[.445,.451,.47,.193]],16,.8)
	loft(&"trim", [[.474,.454,.485,.188],[.458,.454,.479,.192]],16,.8)
	for side: float in [-1.,1.]:
		var x := .249*side
		loft(&"boots", [[.49,.133,.145,.421,x],[.314,.116,.118,.426,x],
			[.172,.112,.133,.449,x],[.13,.124,.228,.513,x],[.046,.134,.245,.515,x]],12,.73)
		loft(&"leather", [[.384,.139,.143,.426,x],[.319,.133,.14,.425,x]])
		loft(&"sole", [[.064,.141,.25,.515,x],[.014,.144,.252,.515,x]],12,.73)
		box(Vector3(x,.354,.57),Vector3(.057,.043,.015),&"brass")

	# Folded front of the over-robe follows the lap and turns over the knees.
	loft(&"cloak", [[.847,.112,.031,.28,-.014],[.79,.14,.122,.352,-.029],
		[.756,.158,.118,.46,-.04],[.69,.173,.076,.594,-.048],
		[.626,.177,.039,.655,-.053],[.473,.172,.034,.658,-.073],
		[.39,.098,.028,.661,-.094],[.353,.024,.021,.662,-.108]],12,.65)
	for side: float in [-1.,1.]:
		var hem := [Vector3(-.014+side*.099,.84,.311),Vector3(-.039+side*.133,.759,.565),
			Vector3(-.052+side*.146,.64,.686),Vector3(-.072+side*.143,.482,.688),
			Vector3(-.107,.377,.686)]
		for i in hem.size()-1:
			rod(hem[i],hem[i+1],.009,&"trim")
	box(Vector3(-.071,.503,.694),Vector3(.061,.061,.013),&"trim", Vector3(0,0,PI/4))
