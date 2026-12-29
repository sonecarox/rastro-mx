extends SceneTree
## Verifica cada amostra PCM já decodificada pelo Godot, na fonte ou no PCK.
## O teste não precisa das gravações de origem nem do perfil do piloto.
var game
var output := ""
var record := {"checks":0, "failures":[], "samples":{}, "stages":[], "motor":[]}
var manifest: Dictionary

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy":
		quit(2)
		return
	for text in args:
		if text.begins_with("--json="):
			output=text.trim_prefix("--json=")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	record.checks+=1
	if not ok:
		record.failures.append(label)
		push_error(label)

func _clip(key: String, player, item: Dictionary) -> void:
	var stream: AudioStreamWAV = player.stream
	var audio := stream.data
	var expected := int(item.frames)
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(audio)
	var digest := hash_ctx.finish().hex_encode()
	check(player.bus==(&"Music" if key=="music" else &"Effects"),"Canal de "+key)
	check(stream.format==AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate==48000,"Formato de "+key)
	check(stream.stereo==(int(item.channels)==2) and audio.size()==expected*2*int(item.channels),"Duração e canais de "+key)
	check(digest==item.pcmSha256,"Origem do PCM de "+key)
	check((stream.loop_mode==AudioStreamWAV.LOOP_FORWARD)==bool(item.loop),"Modo de repetição de "+key)
	if item.loop:
		check(stream.loop_begin==0 and stream.loop_end==expected,"Limites completos de "+key)
	if key!="music":
		check(not item.sources.is_empty(),"Lista de fontes de "+key)
		for id in item.sources:
			check(manifest.sources.has(id) and manifest.sources[id].sha256.length()==64,"Fonte "+str(id)+" em "+key)
	record.samples[key]={"pcmSha256":digest,"frames":expected,"loop":item.loop,"channels":item.channels}

func _run() -> void:
	manifest=JSON.parse_string(FileAccess.get_file_as_string("res://data/sound-assets.json"))
	check(manifest.provider=="ElevenLabs" and manifest.effectModel=="eleven_text_to_sound_v3","Catálogo de efeitos")
	check(manifest.music.model=="elevenlabs_music_v2_5" and manifest.music.jobId=="87d2f0ba-a8e1-4076-9887-64f9f6211e87","Faixa original")
	check(manifest.effects.size()==27 and int(manifest.costs.newCredits)==0,"Quantidade e custo")
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	var mix=game.audio
	var sfx: Dictionary=mix.voices.duplicate()
	sfx["hover"]=game.hud._hover_sound
	sfx["select"]=game.hud._select_sound
	check(sfx.size()==manifest.effects.size(),"Correspondência de efeitos")
	for key in sfx:
		check(manifest.effects.has(key),"Cadastro de "+key)
		_clip(key,sfx[key],manifest.effects[key])
	_clip("music",mix.score,manifest.music.runtime)
	var channels: Array[Node] = game.find_children("*","AudioStreamPlayer",true,false)
	var spatial: Array[Node] = game.find_children("*","AudioStreamPlayer3D",true,false)
	check(channels.size()==28 and spatial.size()==5,"Todos os leitores de áudio cadastrados")
	for p in channels:
		check(p==mix.score or sfx.values().has(p),"Leitor conhecido "+str(p.name))
	for p in spatial:
		check(p.stream==sfx.mid.stream and p.bus==&"Effects","Motor espacial "+str(p.name))
	check(game.find_children("*","AudioStreamPlayer2D",true,false).is_empty(),"Sem outros leitores")
	record.players=channels.size()+spatial.size()
	game.hud._tick()
	check(sfx.hover.playing,"Navegação audível")
	game.hud._tick(true)
	check(sfx.select.playing,"Confirmação audível")
	var v: Dictionary=game.v.duplicate(true)
	v.muted=false
	v.effects=100
	v.music=65
	v.phase="running"
	v.grid=false
	v.coast=1.0
	v.ride.speed=16.
	v.input.gas=.8
	for index in 4:
		v.stage=index
		for i in 38:
			mix.update_view(v,1./60.)
		for j in 4:
			var player=sfx[mix.AMBIENCE[j]]
			check(player.playing==(index==j),"Ambiente da etapa %d / %d"%[index,j])
		check(sfx.drops.playing==(index==0),"Gotas apenas na Serra")
		var active=sfx[mix.AMBIENCE[index]]
		check(active.volume_linear>.07,"Volume do ambiente de "+mix.AMBIENCE[index])
		record.stages.append({"index":index,"active":mix.AMBIENCE[index],"gain":active.volume_linear})
	for rpm in [2050.,3840.,9600.,13200.]:
		v.ride.rpm=rpm
		for i in 40:
			mix.update_view(v,1./60.)
		var id: String="idle" if rpm<2800 else ("mid" if rpm<6000 else "high")
		var hz: float=sfx[id].pitch_scale*manifest.effects[id].pulsesPerSecond
		check(absf(hz*120./rpm-1.)<.025,"Cadência a %.0f RPM"%rpm)
		check(sfx[id].volume_linear>.32,"Camada dominante "+id)
		record.motor.append({"rpm":rpm,"dominant":id,"hz":hz,"pitch":sfx[id].pitch_scale})
	v.stage=0
	v.ride.airborne=false
	v.ride.surface="soil"
	mix.update_view(v,.1)
	for key in ["dirt","gravel","mud"]:
		v.ride.surface="soil" if key=="dirt" else key
		for i in 10:
			mix.update_view(v,.015)
		check(sfx[key].volume_linear>.095,"Piso "+key)
	v.ride.surface="water"
	mix.update_view(v,.05)
	check(mix.hits.splash>0,"Poça")
	v.ride.slip=.84
	for i in 8:
		mix.update_view(v,.021)
	check(sfx.skid.volume_linear>.21,"Derrapagem")
	v.ride.airborne=true
	for i in 18:
		mix.update_view(v,.018)
	check(sfx.skid.volume_linear<.002 and sfx.grit.volume_linear<.002,"Pneu fora do chão")
	v.ride.airborne=false
	mix.update_view(v,.018)
	check(mix.hits.landing>0,"Recepção")
	v.phase="crash"
	mix.update_view(v,.018)
	check(mix.hits.crash==1 and sfx.crash.playing,"Queda")
	v.phase="compare"
	mix.update_view(v,.018)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")) and mix.score.playing,"Som da Oficina")
	mix.focus_change(false)
	mix.update_view(v,.018)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"Silenciar fora de foco")
	mix.focus_change(true)
	v.phase="menu"
	mix.update_view(v,.018)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")),"Restaurar o foco")
	mix.finish()
	for p in channels:
		p.stop()
	for i in 10:
		await process_frame
	if not output.is_empty():
		var f:=FileAccess.open(output,FileAccess.WRITE)
		f.store_string(JSON.stringify(record,"  ")+"\n")
		f.close()
	print("ELEVEN ",record.checks," verificações | ",record.samples.size()," PCM | ",record.players," leitores | falhas ",record.failures.size())
	quit(0 if record.failures.is_empty() else 1)

