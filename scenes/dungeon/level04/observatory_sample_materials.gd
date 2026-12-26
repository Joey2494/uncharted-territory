extends RefCounted
## Shared, deterministic surface maps. Relief never comes from stains or paint.
## BaseMaterial3D is retained so the existing camera can fade each occluder.
var _cache := {}
var _maps := {}

func material(kind: String, tint := Color.WHITE, double_sided := false) -> StandardMaterial3D:
	var key := kind+str(tint)+str(double_sided)
	if _cache.has(key): return _cache[key]
	var metal := kind in ["iron","brass","edge","copper"]
	var palette := {
		"stone":Color("858a80"), "damp":Color("556366"), "masonry":Color("747e7f"),
		"iron":Color("495358"), "brass":Color("ae905d"),
		"edge":Color("c5ad77"), "copper":Color("526e66")
	}
	var maps: Array = _surface_maps("ferrous" if kind == "iron" else "metal" if metal else "masonry" if kind == "masonry" else "mineral")
	var result := StandardMaterial3D.new()
	if double_sided: result.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.resource_name = "ObservatorySample_"+kind
	result.albedo_color = palette[kind]*tint
	result.albedo_texture = maps[0]
	result.normal_enabled = true
	result.normal_texture = maps[1]
	result.normal_scale = 0.18 if metal else 0.42
	result.roughness_texture = maps[2]
	result.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	result.roughness = {"stone":0.96,"damp":0.80,"masonry":0.96,"iron":0.87,"brass":0.70,"edge":0.43,"copper":0.94}[kind]
	result.metallic = {"stone":0.0,"damp":0.0,"masonry":0.0,"iron":0.82,"brass":0.83,"edge":0.90,"copper":0.28}[kind]
	if metal:
		result.metallic_texture = maps[3]
		result.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	result.uv1_triplanar = true
	result.uv1_world_triplanar = true
	result.uv1_scale = Vector3.ONE*(1.7 if metal else 0.65)
	if kind == "masonry": result.uv1_scale = Vector3(0.25,0.40,0.25)
	_cache[key] = result
	return result

func _surface_maps(kind: String) -> Array:
	if _maps.has(kind): return _maps[kind]
	const SIZE := 192
	var colour := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var relief := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var rough := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var metallic := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var grain := FastNoiseLite.new()
	grain.seed = 2604
	grain.frequency = 0.18
	grain.fractal_octaves = 3
	var weather := FastNoiseLite.new()
	weather.seed = 2611
	weather.frequency = 0.035
	var metal := kind in ["metal","ferrous"]
	for y in SIZE:
		for x in SIZE:
			# Periodic blending avoids a hard join in world-space triplanar tiles.
			var micro := _tile_noise(grain,x,y,SIZE)*0.5+0.5
			var stain := _tile_noise(weather,x,y,SIZE)*0.5+0.5
			var brushing := sin(float(y)*2.7+micro*0.8)*0.5+0.5
			var value := 0.79+micro*0.13+stain*0.08
			if metal: value = 0.76+stain*0.17+brushing*0.07
			var ink := Color(value,value,value)
			var height := micro*0.30 if not metal else brushing*0.035+micro*0.045
			var r := 0.80+stain*0.18 if not metal else 0.65+stain*0.30
			var conductivity := 1.0
			if metal:
				var oxide := smoothstep(0.57,0.75,stain)*smoothstep(0.36,0.62,micro)
				ink = ink.lerp(Color("675044") if kind == "ferrous" else Color("506d62"),oxide*0.67)
				r = lerpf(r,0.99,oxide)
				conductivity = 1.0-oxide*0.83
			if kind == "masonry":
				var row := floorf(float(y)*4.0/SIZE)
				var u := fposmod(float(x)*4.0/SIZE+fmod(row,2.0)*0.5,1.0)
				var v := fposmod(float(y)*4.0/SIZE,1.0)
				var joint := smoothstep(0.012,0.055,minf(minf(u,1-u),minf(v,1-v)))
				var block := floorf(float(x)*4.0/SIZE+fmod(row,2.0)*0.5)
				var variation := 0.88+0.12*sin(block*7.4+row*3.1)
				ink *= variation*(0.61+0.39*joint)
				height = joint*0.36+micro*0.12
			colour.set_pixel(x,y,ink)
			relief.set_pixel(x,y,Color(height,height,height))
			rough.set_pixel(x,y,Color(r,r,r))
			metallic.set_pixel(x,y,Color(conductivity,conductivity,conductivity))
	# No colour, patina or wear mask is fed into the normal map.
	relief.bump_map_to_normal_map(1.0)
	for bitmap: Image in [colour,relief,rough,metallic]: bitmap.generate_mipmaps()
	var result := [ImageTexture.create_from_image(colour),ImageTexture.create_from_image(relief),ImageTexture.create_from_image(rough),ImageTexture.create_from_image(metallic)]
	_maps[kind] = result
	return result

func _tile_noise(noise: FastNoiseLite, x: int, y: int, size: int) -> float:
	var u := float(x)/size
	var v := float(y)/size
	return lerpf(lerpf(noise.get_noise_2d(x,y),noise.get_noise_2d(x-size,y),u),lerpf(noise.get_noise_2d(x,y-size),noise.get_noise_2d(x-size,y-size),u),v)
