extends RefCounted
## Non-interactive typography and painted surfaces. Buttons are native Controls.
const RaceSkin = preload("res://ui/race_skin.gd")
const CREAM = RaceSkin.CREAM
const ORANGE = RaceSkin.ORANGE
const LIGHT = RaceSkin.BRIGHT
const PALE = RaceSkin.MUTED
const RULE = RaceSkin.RULE
const WHOLE := Rect2(0,0,1920,1080)
const MODEL_LABELS := {
	"bike":"moto","glove":"luvas","pine":"pinheiros","fern":"samambaias",
	"rock":"rochas","log":"troncos","gate":"arcos",
}
const KEYS := [
	["Acelerar","W / ↑","RT"],
	["Frear","S / ↓","LT"],
	["Virar","A D / ← →","Analógico E"],
	["Freio traseiro","Espaço","A / ×"],
	["Voltar ao posto","R","X / □"],
	["Reiniciar prova","T","Back"],
	["Alternar modelos","B","Y / △"],
	["Pausar e retomar","Esc","Start"],
	["Freio assistido","F","LB"],
	["Navegar pelo HUD","Tab","RB"],
]
var p: RaceSkin
var _km := ""
var _checkpoints := 0
var _created := ""
var _version := ""
var _credits := ""

func _init(paint: RaceSkin,track) -> void:
	p = paint
	_km = ("%.1f" % (track.length / 1000.0)).replace(".",",") + " KM"
	_checkpoints = track.checkpoints.size()
	var source: String = FileAccess.get_file_as_string("res://data/comparison-benchmark.json")
	var data: Dictionary = JSON.parse_string(source)
	var labels := PackedStringArray()
	for key: String in data.get("tripoAssets",[]):
		if MODEL_LABELS.has(key):
			labels.append(MODEL_LABELS[key])
	_created = "Nenhum modelo do Studio disponível."
	if not labels.is_empty():
		var last := labels[labels.size()-1]
		labels.remove_at(labels.size()-1)
		var items := ", ".join(labels) + " e " + last if labels.size() else last
		_created = "O modo detalhado inclui " + items + "."
	_version = data.get("tripo",{}).get("model","")
	_credits = str(int(data.totalCredits)) if data.get("totalCredits") != null else "Não informado"

func paint_drawer(c: CanvasItem,page: String,v: Dictionary) -> void:
	c.draw_rect(WHOLE,Color("#070d105c"))
	RaceSkin.gradient(c,Rect2(1190,0,72,1080),Color("#050a0f00"),Color("#050a0f4a"))
	RaceSkin.gradient(c,Rect2(1262,0,658,1080),Color("#202a2bf9"),Color("#0c1416f9"),false)
	# Fine diagonal ribs on the equipment panel, clipped at the vertical edges.
	for x in range(1262,2190,9):
		var start := Vector2(mini(x,1920),maxi(0,(x-1920)*4))
		var end := Vector2(maxi(x-270,1262),mini(1080,(x-1262)*4))
		c.draw_line(start,end,Color("#04070816"),2,true)
	c.draw_line(Vector2(1262,0),Vector2(1262,1080),RULE,2)
	if page == "settings":
		_settings(c,v)
	elif page == "assets":
		_assets(c)

func _settings(c: CanvasItem,v: Dictionary) -> void:
	p.kicker(c,Vector2(1320,76),"Rastro MX",17)
	p.write(c,Vector2(1318,150),"AJUSTES",p.display,75)
	p.write(c,Vector2(1320,227),"QUALIDADE GRÁFICA",p.tracking,17,PALE)
	_volume(c,455,"music","Música",v.music)
	_volume(c,521,"wheels","Efeitos",v.effects)
	p.write(c,Vector2(1320,712),"CONTROLES",p.tracking,17,PALE)
	p.write(c,Vector2(1861,712),"F11   /   TELA CHEIA",p.mono,16,PALE,1)
	p.write(c,Vector2(1320,750),"Ação",p.bold,21,LIGHT)
	p.write(c,Vector2(1555,750),"Teclado",p.bold,21,LIGHT)
	p.write(c,Vector2(1861,750),"Controle",p.bold,21,LIGHT,1)
	for i in KEYS.size():
		var row: Array = KEYS[i]
		var y := 783.0 + 27.0 * i
		p.write(c,Vector2(1320,y),row[0],p.body,19)
		p.write(c,Vector2(1555,y),row[1],p.mono,17)
		p.write(c,Vector2(1861,y),row[2],p.mono,17,CREAM,1)
		c.draw_line(Vector2(1320,y+14),Vector2(1861,y+14),RULE,1.0)


func _volume(c: CanvasItem,y: float,glyph: String,caption: String,value: float) -> void:
	p.symbol(c,glyph,Vector2(1338,y),27)
	p.write(c,Vector2(1373,y),caption,p.bold,23)
	p.write(c,Vector2(1860,y),"%d%%" % roundi(value),p.mono,20,LIGHT,1)

func _assets(c: CanvasItem) -> void:
	p.kicker(c,Vector2(1320,76),"Oficina",17)
	p.write(c,Vector2(1318,150),"MODELOS 3D",p.display,75)
	p.write(c,Vector2(1320,227),"VISUAL DA PROVA",p.tracking,17,PALE)
	p.write(c,Vector2(1320,388),"PRODUÇÃO",p.tracking,17,PALE)
	p.write(c,Vector2(1320,443),"ASTRA",p.display,33)
	p.paragraph(c,Vector2(1320,486),"Pista, vegetação complementar, física, chuva, instrumentos, mangas, interface e moto nativa.",531)
	p.write(c,Vector2(1320,603),"TRIPO 3D STUDIO",p.display,33)
	p.paragraph(c,Vector2(1320,647),_created,531)
	if not _version.is_empty():
		p.write(c,Vector2(1320,717),"Moto · " + _version,p.mono,17,LIGHT)
	c.draw_line(Vector2(1320,753),Vector2(1861,753),RULE,1.4)
	p.write(c,Vector2(1320,787),"Créditos do Tripo",p.bold,23)
	p.write(c,Vector2(1860,787),_credits,p.mono,25,LIGHT,1)
	p.write(c,Vector2(1320,861),"ÁUDIO  /  ELEVENLABS",p.display,32)
	p.write(c,Vector2(1320,902),"Serra da Neblina · Music v2.5 via Higgsfield",p.body,21,PALE)
	p.write(c,Vector2(1320,934),"27 efeitos · Sound Effects v3",p.body,21,PALE)
