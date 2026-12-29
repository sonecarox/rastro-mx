extends SceneTree
## Execute após gerar as malhas do circuito. O jogo só carrega os dois
## recursos resultantes e não precisa reconstruir os lotes ao iniciar.
const Circuit = preload("res://track/circuit.gd")
const Scatter = preload("res://forest/scatter_cup.gd")
func _initialize() -> void:
	quit(0 if run() else 1)

func run() -> bool:
	var args := OS.get_cmdline_user_args()
	for stage: int in [1,2]:
		if (args.has("1") or args.has("2")) and not args.has(str(stage)):
			continue
		var start := Time.get_ticks_msec()
		var landscape := Scatter.new()
		if not landscape.build(Circuit.new(stage)):
			return false
		var path := "res://forest/landscape_%d.res" % stage
		var status := ResourceSaver.save(landscape.data,path,ResourceSaver.FLAG_COMPRESS)
		if status != OK:
			push_error(error_string(status))
			return false
		print(path," · ",landscape.data.landmarks.size()," conjuntos · ",landscape.counts," · ",Time.get_ticks_msec()-start," ms")
	return true
