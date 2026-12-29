extends SceneTree
## Textura de tinta aplicada à seleção, ao título e às faixas de resultado.
## Recriação opcional com Godot --headless --script ..\tools\tinta.gd
func _initialize() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7827
	var rough := FastNoiseLite.new()
	rough.seed = 383
	rough.frequency = .027
	rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rough.fractal_octaves = 5
	var page := Image.create(1280,260,false,Image.FORMAT_RGBA8)
	for j in range(260):
		var bristles := random.randfn() * 24.
		var stroke := random.randf()
		var end := 1090. + bristles + rough.get_noise_1d(j*3.3)*95. + .2*(j-100)
		var start := 0. + bristles*.25 - .191*(j-240) + rough.get_noise_1d(j*4.1)*20.
		for x in range(1280):
			var y := j-.012*(670.-x)
			var canvas := rough.get_noise_2d(x*5.,y*7.)
			var broad := rough.get_noise_2d(x*.32,y*5.1)
			var coarse := rough.get_noise_2d(x*.11,y*.83)
			var edge := minf(y-31.+coarse*18.+canvas*4.,228.-y+broad*7.+coarse*5.+canvas*4.)
			var ends := minf((x-start)*1.8,(end-x)*.27+15.*broad)
			var limit := minf(edge,ends)
			var a := smoothstep(-2.,2.,limit)
			if limit<1.0 and limit>-19.0 and broad+canvas*.61 > .33 and stroke<.92:
				a = maxf(a,smoothstep(-19.,0.,limit)*.95)
			if limit<0. and limit>-35.0 and random.randf() < .07:
				a = random.randf()
			if x > 770. and y>31. and y<228.:
				a *= 1.-smoothstep(710.,1245.,x)*smoothstep(.44,1.,stroke+broad*.35)
			var fleck := random.randf()
			if fleck < .014 or (canvas>.42 and fleck<.22):
				a *= random.randf()
			var hue := clampf(.995+.047*broad+.032*canvas-.03*random.randf(),.82,1.)
			page.set_pixel(x,j,Color(hue,hue,hue,a))
	# Pequenas lascas no ponto em que a tinta se desprende do pincel.
	for i in 1300:
		var x := random.randi_range(0,1279)
		var y := random.randi_range(0,259)
		var wide := random.randi_range(1,16) if x>900 else random.randi_range(1,7)
		if x>1070 and random.randf()<.38:
			page.fill_rect(Rect2i(x,y,wide,random.randi_range(1,3)),Color(1.,1.,1.,random.randf()))
		elif random.randf()<.62:
			page.fill_rect(Rect2i(x,y,wide,random.randi_range(1,3)),Color(1.,1.,1.,random.randf_range(.1,.94)))
	page.fix_alpha_edges()
	var e := page.save_png("res://ui/tinta.png")
	print("Tinta ",e)
	quit(e)