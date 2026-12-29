extends RefCounted
## Tipografia e ilustração da Copa. O HUD cuida dos controles e do foco.
const RaceSkin := preload("res://ui/race_skin.gd")
const Season := preload("res://rivals/season.gd")
const Atlas := preload("res://ui/atlas.gd")
const CREAM := RaceSkin.CREAM
const ORANGE := RaceSkin.ORANGE
const LIGHT := RaceSkin.BRIGHT
const PALE := RaceSkin.MUTED
const RULE := RaceSkin.RULE
const INK := RaceSkin.INK
const WHOLE := Rect2(0,0,1920,1080)
const GOLD := Color("#ffbf42")
const ZERO := Color("#09090600")
var p: RaceSkin
var atlas := Atlas.new()

func _init(paint: RaceSkin) -> void:
	p = paint

func _scrim(c: CanvasItem, wide := 1110., weight := .98) -> void:
	RaceSkin.gradient(c,Rect2(0,0,wide,1080),Color(.026,.035,.038,weight),ZERO)
	RaceSkin.gradient(c,Rect2(0,0,wide*.76,1080),Color(.018,.021,.023,weight*.56),ZERO)
	RaceSkin.gradient(c,Rect2(0,770,1920,310),ZERO,Color("#050608de"),false)
	RaceSkin.gradient(c,Rect2(0,0,1920,215),Color("#04040445"),ZERO,false)

func _footer(c: CanvasItem,v: Dictionary,main := false) -> void:
	var y: float = 1006.
	var x := 108.
	var pad: bool = v.gamepad
	for hint in ([["D-PAD","Escolher"],["A","Confirmar"]] if pad else [["↑","↓","Escolher"],["Enter","Confirmar"]]):
		for j in range(hint.size()-1):
			x += p.keycap(c,Vector2(x,y),hint[j],false,17)+5.
		p.write(c,Vector2(x+8,y),hint.back(),p.bold,21)
		x += p.width(hint.back(),p.bold,21)+50.
	if not main:
		var w := p.keycap(c,Vector2(x,y),"B" if pad else "Esc",false,17)
		p.write(c,Vector2(x+w+12.,y),"Voltar",p.bold,21)
	elif v.muted:
		p.symbol(c,"muted",Vector2(x+11.,y),26,LIGHT)
		p.write(c,Vector2(x+36.,y),"Sem som",p.bold,20,LIGHT)
	if v.save_error:
		p.write(c,Vector2(1810,y),"Não foi possível salvar o progresso",p.bold,23,Color("#ffb15e"),1.)

func _heading(c: CanvasItem,title: String,kicker: String) -> void:
	p.kicker(c,Vector2(112,110),kicker,19)
	var size := mini(108,floori(1460.*106./maxf(1.,p.width(title,p.display,106))))
	p.write(c,Vector2(100,194),title,p.display,size)

func _home(c: CanvasItem,v: Dictionary) -> void:
	_scrim(c,1050.,.98)
	p.lettering(c,Vector2(103,141),651.,-.045)
	p.divider(c,122.,590.,609.)
	p.divider(c,108.,720.,947.,.35)
	_footer(c,v,true)
	# A localização identifica a pista real ao fundo.
	if not v.save_error:
		var tag: String = Season.TITLES[v.stage].to_upper()
		var width := p.width(tag,p.tracking,17)
		p.symbol(c,"pin",Vector2(1787.-width,1006),23,LIGHT)
		p.write(c,Vector2(1811,1006),tag,p.tracking,17,CREAM,1.)

func _course_info(c: CanvasItem,v: Dictionary,index: int,cup: bool) -> void:
	var distance := ("%.1f" % (Season.DISTANCE[index]/1000.)).replace(".",",")
	var edge := 1814.
	var line := "%s KM     /     %d SALTOS     /     %s" % [distance,Season.JUMPS[index],Season.CONDITIONS[index].to_upper()]
	RaceSkin.gradient(c,Rect2(0,572,1920,508),ZERO,Color("#080605c9"),false)
	RaceSkin.gradient(c,Rect2(0,0,1920,359),Color("#00000027"),ZERO,false)
	atlas.outline(c,Vector2(1689,179),index)
	if cup:
		var label := ("ETAPA  %02d  /  04" % (index+1)) if v.cup.round < 4 else "ETAPA FINAL"
		if v.cup.round>0:
			var rank := Season.position(v.cup.standings)
			var score: int = v.cup.standings[rank-1].points
			label += "     •     %dº NA COPA     %d PTS" % [rank,score]
		p.write(c,Vector2(edge,740),label,p.tracking,19,CREAM,1.)
	elif v.records[index]>0:
		p.write(c,Vector2(edge,740),"RECORDE    "+RaceSkin.clock(v.records[index]),p.mono,22,CREAM,1.)
	p.write(c,Vector2(edge,826),Season.TITLES[index].to_upper(),p.display,91,CREAM,1.)
	p.write(c,Vector2(edge,916),line,p.tracking,18,CREAM,1.)

func _circuits(c: CanvasItem,v: Dictionary,index: int,mode: String) -> void:
	atlas.background(c,index)
	_scrim(c,1160.)
	_course_info(c,v,index,false)
	_heading(c,"CORRIDA RÁPIDA" if mode == "quick" else "CONTRARRELÓGIO","Escolha a pista")
	p.divider(c,108.,735.,285.)
	p.divider(c,108.,735.,699.)
	_footer(c,v)

func _cup(c: CanvasItem,v: Dictionary,reset: bool = false) -> void:
	var current := 0 if reset else int(v.cup.round)
	var index := mini(3,current)
	atlas.background(c,index)
	_scrim(c,1190.)
	if not reset:
		_course_info(c,v,index,true)
	if reset:
		c.draw_rect(WHOLE,Color("#0c0e0fad"))
		_heading(c,"NOVA COPA","Campeonato")
		p.write(c,Vector2(111,341),"Zerar a classificação atual?",p.display,54)
		p.write(c,Vector2(111,416),"Ao começar, você apaga os resultados da Copa atual.",p.body,27)
		p.write(c,Vector2(111,456),"Seus recordes pessoais ficam guardados.",p.body,27)
		_footer(c,v)
		return
	_heading(c,"COPA RASTRO","Campeonato")
	var level: int = v.cup.difficulty if current>0 else v.difficulty
	var brief := "4 ETAPAS    /    6 PILOTOS    /    " + (str(Season.LEVELS[level]).to_upper() if current>0 else "7,4 KM")
	p.write(c,Vector2(110,294),brief,p.tracking,18)
	p.divider(c,110.,707.,336.)
	for i in 4:
		var y: float = 392.+i*63.
		var hot := i == current
		var color := LIGHT if hot else (CREAM if i<current else Color("#dfded8"))
		if i<current:
			p.symbol(c,"check",Vector2(130,y),27,LIGHT)
			var pos := Season.position(v.cup.results[i])
			p.write(c,Vector2(634,y),"%dº    +%d" % [pos,Season.POINTS[pos-1]],p.mono,21,CREAM,1.)
		else:
			p.write(c,Vector2(130,y),"%02d" % [i+1],p.mono,20,color,.5)
			if hot:
				p.symbol(c,"flag",Vector2(614,y),32,color)
		p.write(c,Vector2(176,y-2.),Season.TITLES[i].to_upper(),p.display,39,color)
	p.divider(c,110.,710.,636.)
	_footer(c,v)

func _paused(c: CanvasItem,v: Dictionary) -> void:
	_scrim(c,1360.)
	c.draw_rect(WHOLE,Color("#04060833"))
	_heading(c,"EM PAUSA",Season.TITLES[v.stage])
	var desc := "Contrarrelógio"
	if v.grid:
		desc = "Copa Rastro   /   Etapa %d de 4" % [v.stage+1] if v.championship else "Corrida rápida"
	p.write(c,Vector2(110,290),desc.to_upper(),p.tracking,18)
	_footer(c,v)
	var x := 1812.
	p.write(c,Vector2(x,900),RaceSkin.clock(v.elapsed),p.display,70,CREAM,1.)
	var progress := "POSTO %02d / 12" % mini(12,v.checkpoint+1)
	if v.grid:
		progress = "%dº DE 6     /     " % v.position + progress
	p.write(c,Vector2(x,969),progress,p.tracking,20,CREAM,1.)

func _rank_name(c: CanvasItem,x: float,y: float,row: Dictionary,i: int,dense := false) -> void:
	var player: bool = row.id == 0
	var ink := INK if player else CREAM
	p.write(c,Vector2(x,y),"%d" % (i+1),p.display,44,ink,.5,false)
	p.plate(c,Rect2(x+49.,y-19.,67.,38.),INK if player else row.color,8.)
	p.write(c,Vector2(x+82.,y-1.),str(row.number),p.display,29,CREAM if player else INK,.5,false)
	p.write(c,Vector2(x+142.,y-1.),row.name.to_upper(),p.display,35 if dense else 39,ink,0,false)

func _standings(c: CanvasItem,v: Dictionary) -> void:
	var cup: Dictionary = v.cup
	var final: bool = cup.round==4
	_scrim(c,1680.)
	c.draw_rect(WHOLE,Color("#080c0fcc"))
	_heading(c,"CLASSIFICAÇÃO FINAL" if final else "CLASSIFICAÇÃO GERAL","Copa Rastro")
	p.write(c,Vector2(1810,191),"%d / 4   ETAPAS" % cup.round,p.tracking,20,CREAM,1.)
	p.write(c,Vector2(129,302),"POS.",p.mono,18,PALE,.5)
	p.write(c,Vector2(270,302),"PILOTO",p.tracking,18,PALE)
	for i in 4:
		p.write(c,Vector2(713.+i*157.,302),Season.NICKNAMES[i],p.tracking,17,PALE,.5)
	p.write(c,Vector2(1380,302),"VITÓRIAS",p.tracking,17,PALE,.5)
	p.write(c,Vector2(1615,302),"TEMPO",p.tracking,17,PALE,1.)
	p.write(c,Vector2(1800,302),"PONTOS",p.tracking,17,PALE,1.)
	for i in cup.standings.size():
		var row: Dictionary = cup.standings[i]
		var selected: bool = row.id==0
		var ink := INK if selected else CREAM
		var y: float = 373.+79.*i
		c.draw_line(Vector2(106,y-39.),Vector2(1813,y-39.),RULE,1.)
		if selected:
			p.plate(c,Rect2(85.,y-37.,1750.,74.),ORANGE,17.,true)
		_rank_name(c,129.,y,row,i)
		for n in 4:
			var pts := "—"
			if n<cup.round:
				for item: Dictionary in cup.results[n]:
					if item.id == row.id:
						pts = str(item.points)
						break
			p.write(c,Vector2(713.+157.*n,y),pts,p.mono,23,ink,.5,false)
		p.write(c,Vector2(1380,y),str(row.wins),p.mono,25,ink,.5,false)
		p.write(c,Vector2(1615,y),RaceSkin.clock(row.time),p.mono,23,ink,1.,false)
		p.write(c,Vector2(1800,y-1.),str(row.points),p.display,45,ink,1.,false)
	c.draw_line(Vector2(106,809),Vector2(1813,809),RULE,1.)
	p.write(c,Vector2(1808,869),"Em caso de empate, valem as vitórias e depois o menor tempo total.",p.body,22,PALE,1.)
	_footer(c,v)

func _stage_table(c: CanvasItem,v: Dictionary) -> void:
	var x := 908.
	var w := 906.
	p.write(c,Vector2(x,205),"RESULTADO DA ETAPA" if v.championship else "CLASSIFICAÇÃO",p.display,49)
	p.write(c,Vector2(x+18,299),"POS.",p.mono,18,PALE,.5)
	p.write(c,Vector2(x+159,299),"PILOTO",p.tracking,18,PALE)
	p.write(c,Vector2(x+w-207,299),"TEMPO",p.tracking,18,PALE,1.)
	p.write(c,Vector2(x+w-24,299),"PONTOS" if v.championship else "DIFERENÇA",p.tracking,17,PALE,1.)
	for i in v.results.size():
		var row: Dictionary = v.results[i]
		var selected: bool = row.id==0
		var ink := INK if selected else CREAM
		var y: float = 377.+84.*i
		c.draw_line(Vector2(x-8.,y-42.),Vector2(x+w,y-42.),RULE,1.2)
		if selected:
			p.plate(c,Rect2(x-25.,y-39.,w+43.,78.),ORANGE,16.,true)
		_rank_name(c,x+18.,y,row,i,true)
		p.write(c,Vector2(x+w-207.,y),RaceSkin.clock(row.time),p.mono,24,ink,1.,false)
		if v.championship:
			p.write(c,Vector2(x+w-24.,y-1.),"+%d" % row.points,p.display,38,ink,1.,false)
		else:
			var diff := "—" if i==0 else ("+%.3f s" % (row.time-v.results[0].time)).replace(".",",")
			p.write(c,Vector2(x+w-24.,y),diff,p.mono,22,ink,1.,false)
	c.draw_line(Vector2(x-8.,839.),Vector2(x+w,839.),RULE,1.2)

func _sectors(c: CanvasItem,v: Dictionary) -> void:
	var best := INF
	for split: float in v.splits:
		best = minf(best,split)
	p.write(c,Vector2(1247,197),"TEMPOS POR SETOR",p.display,49)
	for i in v.splits.size():
		var y: float = 280.+46.*i
		var fastest := is_equal_approx(v.splits[i],best)
		var color := LIGHT if fastest else CREAM
		p.write(c,Vector2(1252,y),"SETOR  %02d" % (i+1),p.mono,20,color)
		p.write(c,Vector2(1803,y),RaceSkin.clock(v.splits[i]),p.mono,23,color,1.)
		if fastest:
			p.symbol(c,"timer",Vector2(1613,y),25,LIGHT)
		c.draw_line(Vector2(1250,y+23),Vector2(1805,y+23),RULE,1.)

func _finish(c: CanvasItem,v: Dictionary) -> void:
	_scrim(c,1650.)
	c.draw_rect(WHOLE,Color("#080b0d75"))
	RaceSkin.gradient(c,Rect2(711,0,1209,1080),ZERO,Color("#050708e8"))
	var label: String = Season.TITLES[v.stage]
	if v.championship:
		label = "Etapa %02d   /   " % [v.stage+1] + label
	p.kicker(c,Vector2(110,163),label,18)
	var outcome := "CHEGADA"
	if v.grid:
		outcome = "VITÓRIA" if v.position == 1 else "%dº LUGAR" % v.position
	p.write(c,Vector2(93,291),outcome,p.display,146)
	p.write(c,Vector2(102,439),RaceSkin.clock(v.elapsed),p.display,109,LIGHT)
	var record := "NOVO RECORDE PESSOAL" if v.newBest else "RECORDE  "+RaceSkin.clock(v.best)
	p.symbol(c,"trophy",Vector2(128,541),30,GOLD)
	p.write(c,Vector2(161,541),record,p.mono,21)
	if v.grid:
		_stage_table(c,v)
		if v.championship:
			var pos := Season.position(v.cup.standings)
			var points: int = v.cup.standings[pos-1].points
			p.write(c,Vector2(111,597),"%dº NA COPA   /   %d PTS" % [pos,points],p.tracking,18)
	else:
		_sectors(c,v)
	_footer(c,v)

func _podium(c: CanvasItem,v: Dictionary) -> void:
	var rank := Season.position(v.cup.standings)
	var pilot: Dictionary = v.cup.standings[rank-1]
	var title := "CAMPEÃO!" if rank == 1 else "%dº LUGAR" % rank
	_scrim(c,916.)
	p.kicker(c,Vector2(108,159),"Copa Rastro",21)
	p.write(c,Vector2(98,273),title,p.display,124,GOLD if rank==1 else CREAM)
	p.write(c,Vector2(108,395),"%d PONTOS" % pilot.points,p.display,71)
	var wins := "1 VITÓRIA" if pilot.wins==1 else "%d VITÓRIAS" % pilot.wins
	p.write(c,Vector2(110,478),wins+"    /    "+RaceSkin.clock(pilot.time),p.mono,22)
	p.divider(c,109.,605.,539.)
	p.write(c,Vector2(110,593),"ETAPA FINAL    /    %dº    +%d PTS" % [v.position,Season.POINTS[v.position-1]],p.mono,20)
	_footer(c,v)

func _quit(c: CanvasItem,v: Dictionary) -> void:
	_scrim(c,1610.)
	c.draw_rect(WHOLE,Color("#09080955"))
	_heading(c,"SAIR DO JOGO?","Rastro MX")
	p.write(c,Vector2(110,307),"Seu progresso fica salvo neste computador.",p.body,27)
	_footer(c,v)

func paint_page(c: CanvasItem,v: Dictionary,page: String,index: int,mode: String) -> void:
	match page:
		"menu": _home(c,v)
		"cup": _cup(c,v)
		"reset_cup": _cup(c,v,true)
		"circuits": _circuits(c,v,index,mode)
		"standings": _standings(c,v)
		"paused": _paused(c,v)
		"finish":
			if v.championship and v.cup.round==4 and v.get("podium",false):
				_podium(c,v)
			else:
				_finish(c,v)
		"quit": _quit(c,v)