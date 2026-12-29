extends SceneTree
## Ensaio de migração e convivência com a edição 1.0. Nunca usa o perfil real.
const Profile := preload("res://core/profile.gd")
const Season := preload("res://rivals/season.gd")
var checks := 0
var errors: Array = []

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		errors.append(label)
		push_error(label)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name() != "headless":
		quit(2)
		return
	var folder := "user://verifica_perfil_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(3)
		return
	var profile := Profile.new()
	profile.path = folder.path_join("copa.cfg")
	profile.legacy = folder.path_join("piloto.cfg")
	var old := ConfigFile.new()
	old.set_value("serra","recorde",119.231)
	old.set_value("audio","musica",41)
	old.set_value("video","qualidade","medium")
	_check(old.save(profile.legacy)==OK,"criando legado")
	var first_hash := FileAccess.get_sha256(profile.legacy)
	var a := {}
	profile.setup(a,false)
	_check(a.best==119.231 and a.records[0]==a.best,"recorde da Serra")
	_check(a.music==41 and a.quality=="medium","preferências")
	_check(a.cup.round==0,"Copa nova")
	a.cup = Season.restore(2,[[120.,123.,121.,124.,129.,135.]])
	a.assist=true
	profile.save(a)
	_check(not a.save_error and FileAccess.file_exists(profile.path),"primeira gravação")
	_check(FileAccess.get_sha256(profile.legacy)==first_hash,"legado preservado")
	old.set_value("serra","recorde",121.)
	old.set_value("audio","musica",88)
	_check(old.save(profile.legacy)==OK,"escrevendo pela 1.0")
	var b := {}
	profile.setup(b,false)
	_check(b.cup.round==1 and b.cup.difficulty==2 and b.cup.standings[0].points==25,"resultados recuperados")
	_check(b.best==119.231 and b.music==41 and b.assist,"perfis isolados")
	var good := FileAccess.get_sha256(profile.path)
	b.music=21
	profile.save(b)
	_check(not b.save_error and FileAccess.get_sha256(profile.path+".bak")==good,"cópia anterior")
	_check(DirAccess.remove_absolute(profile.path)==OK,"simulação de perda do arquivo principal")
	var c := {}
	profile.setup(c,false)
	_check(c.cup.round==1 and c.music==41 and c.assist,"recuperação da cópia")
	profile.save(c)
	_check(not c.save_error and FileAccess.get_sha256(profile.path+".bak")==good,"cópia preservada na restauração")
	_check(FileAccess.file_exists(profile.path) and FileAccess.get_sha256(profile.path)==good,"restauração exata")
	for name in [profile.legacy,profile.path,profile.path+".bak"]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(name)
	DirAccess.remove_absolute(folder)
	var summary := JSON.stringify({"checks":checks,"failures":errors})
	for arg in args:
		if arg.begins_with("--json="):
			var f := FileAccess.open(arg.trim_prefix("--json="),FileAccess.WRITE)
			if f:
				f.store_line(summary)
				f.close()
	print("PERFIL ",summary)
	quit(0 if errors.is_empty() else 1)