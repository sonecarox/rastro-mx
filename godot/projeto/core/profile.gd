extends RefCounted
## O perfil antigo da Serra é lido na primeira execução da Copa.
const Season = preload("res://rivals/season.gd")
var path := "user://copa.cfg"
var legacy := "user://piloto.cfg"
var _loaded_backup := false
var _disabled := false

func setup(v: Dictionary, qa: bool) -> void:
	_disabled = qa
	_loaded_backup = false
	if not v.has("cup"):
		Season.init_state(v)
	if qa:
		var args := OS.get_cmdline_user_args()
		if "--cup-profile-test" in args:
			path = "user://teste_copa.cfg"
		elif "--profile-test" in args:
			path = "user://teste_de_perfil.cfg"
		else:
			return
		_disabled = false
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		cfg.clear()
		_loaded_backup = cfg.load(path+".bak") == OK
		if not _loaded_backup:
			# A edição anterior regrava piloto.cfg ao sair. Use-a só como
			# ponto de partida para que as duas versões possam coexistir.
			cfg.clear()
			if qa or not FileAccess.file_exists(legacy) or cfg.load(legacy) != OK:
				return
	var old := float(cfg.get_value("serra","recorde",-1.0))
	for stage in 4:
		var best := float(cfg.get_value("recordes","pista%d" % stage,old if stage == 0 else -1.))
		v.records[stage] = best if is_finite(best) and best>0.0 else -1.0
	v.best = v.records[v.stage]
	v.difficulty = clampi(int(cfg.get_value("copa","nivel",0)),0,2)
	var level := clampi(int(cfg.get_value("copa","categoria",v.difficulty)),0,2)
	v.cup = Season.restore(level,cfg.get_value("copa","etapas",[]))
	var quality := str(cfg.get_value("video","qualidade","high"))
	if quality in ["low","medium","high"]:
		v.quality = quality
	v.assist = bool(cfg.get_value("pilotagem","freio_assistido",false))
	v.detailed = bool(cfg.get_value("video","combo",true))
	v.vsync = bool(cfg.get_value("video","vsync",true))
	v.muted = bool(cfg.get_value("audio","mudo",false))
	v.music = clampi(int(cfg.get_value("audio","musica",65)),0,100)
	v.effects = clampi(int(cfg.get_value("audio","efeitos",100)),0,100)

func save(v: Dictionary) -> void:
	if _disabled:
		return
	var cfg := ConfigFile.new()
	if v.best>0.0:
		v.records[v.stage] = v.best
	for stage in 4:
		if v.records[stage]>0.0:
			cfg.set_value("recordes","pista%d" % stage,v.records[stage])
	if v.records[0]>0.0:
		cfg.set_value("serra","recorde",v.records[0])
	var archive: Array = []
	for results: Array in v.cup.results:
		archive.append(Season.times_by_id(results))
	cfg.set_value("pilotagem","freio_assistido",v.get("assist",false))
	cfg.set_value("copa","etapas",archive)
	cfg.set_value("copa","nivel",v.difficulty)
	cfg.set_value("copa","categoria",v.cup.difficulty)
	cfg.set_value("video","qualidade",v.quality)
	cfg.set_value("video","combo",v.detailed)
	cfg.set_value("video","vsync",v.vsync)
	cfg.set_value("audio","mudo",v.muted)
	cfg.set_value("audio","musica",v.music)
	cfg.set_value("audio","efeitos",v.effects)
	# Não trunca um perfil bom se o disco ficar cheio durante a gravação.
	var result := cfg.save(path+".tmp")
	if result == OK:
		var absolute := ProjectSettings.globalize_path(path)
		if not _loaded_backup and FileAccess.file_exists(path) and not Engine.is_editor_hint() and not path.contains("teste_"):
			DirAccess.copy_absolute(absolute,absolute+".bak")
		result = DirAccess.rename_absolute(absolute+".tmp",absolute)
	if result == OK:
		_loaded_backup = false
	v.save_error = result != OK
	if result != OK:
		push_warning("Falha ao gravar progresso do piloto (%s)." % result)