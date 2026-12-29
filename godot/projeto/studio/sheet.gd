extends Control

const RaceSkin := preload("res://ui/race_skin.gd")
const BOX := Rect2(178,70,1564,944)
const CREAM := RaceSkin.CREAM
const MUTED := RaceSkin.MUTED
const ORANGE := RaceSkin.ORANGE
var _p: RaceSkin
var _rows: Array = []
var _notes: Array = []

static func number(n: float) -> String:
	var digits := str(int(n))
	var index := digits.length()-3
	while index > 0:
		digits = digits.insert(index,".")
		index -= 3
	return digits

static func timing(milliseconds: float) -> String:
	if milliseconds < 1000:
		return ("%.1f ms" % milliseconds).replace(".",",")
	var seconds := ("%.3f" % (milliseconds/1000.0)).replace(".",",")
	return seconds+" s"

static func _dimensions(stats: Dictionary) -> String:
	var s: Vector3 = stats.size
	return ("%.3f × %.3f × %.3f m" % [s.z,s.y,s.x]).replace(".",",")

func setup(p: RaceSkin, data: Dictionary, a: Dictionary, b: Dictionary) -> void:
	_p = p
	var left: Dictionary = data.tripo
	var right: Dictionary = data.native
	_rows = [
		["Geometria","%d malhas  •  %d materiais" % [a.parts,a.materials],"%d malhas  •  %d materiais" % [b.parts,b.materials]],
		["Texturas PBR",a.maps.capitalize().replace(", ", " · "), b.maps.capitalize().replace(", "," · ")],
		["Comprimento × altura × largura",_dimensions(a),_dimensions(b)],
		["Mecânica","Corrente e balança com curso visual limitado","Rodas, garfo e suspensão articulados"],
		["Triângulos do GLB",number(left.triangles),number(right.triangles)],
		["Tempo da etapa medida",timing(left.elapsedMs)+"  •  geração e segmentação",timing(right.elapsedMs)+"  •  construção e exportação"],
		["Créditos do Tripo",str(int(left.credits)),str(int(right.credits))],
		["Custo em moeda","Não informado","Não informado"]
	]
	_notes = [
		"Tripo "+left.model+"   •   A geração levou "+timing(left.generationMs)+" e produziu "+number(left.rawTriangles)+" triângulos. A segmentação levou "+timing(left.segmentationMs)+" e a exportação levou mais "+timing(left.exportMs)+".",
		"Astra 6.3 identifica a moto construída em código com Three.js. A variante exata do modelo de linguagem não foi confirmada. O desenvolvimento e a revisão levaram "+timing(right.reviewedBuildMs)+".",
		"Os tempos medem etapas diferentes da produção original. Ambas as motos usam a mesma imagem. Só o controle também recebeu a descrição em texto. Nesta oficina, o Godot carrega os dois arquivos localmente."
	]

func _draw() -> void:
	if _p == null:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("020609cf"))
	_p.gradient(self,BOX,Color("1c2224"),Color("101416"),false)
	draw_rect(BOX,Color("ffffff42"),false,1.5)
	draw_rect(Rect2(BOX.position.x,BOX.position.y,BOX.size.x,4),ORANGE)
	_p.write(self,Vector2(217,139),"FICHA TÉCNICA",_p.display,59)
	var columns := [218.0,648.0,1190.0]
	for col in 3:
		_p.write(self,Vector2(columns[col],219),["MX 250   /   Nº 27","TRIPO P2.0","ASTRA 6.3"][col],_p.tracking,20,ORANGE)
	for i in _rows.size():
		var y := 265.0+i*50.0
		draw_line(Vector2(217,y-23),Vector2(1703,y-23),RaceSkin.RULE,1.0)
		for col in 3:
			var text: String = _rows[i][col]
			_p.write(self,Vector2(columns[col],y),text,_p.bold if col==0 else _p.body,21,MUTED if col==0 else CREAM,0.0,false)
	draw_line(Vector2(217,640),Vector2(1703,640),RaceSkin.RULE,1.0)
	for i in _notes.size():
		_p.paragraph(self,Vector2(218,681+81*i),_notes[i],1460,21)