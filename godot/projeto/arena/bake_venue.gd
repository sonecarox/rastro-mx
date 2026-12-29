extends SceneTree
## Reconstrói venue.scn quando mudam stands.gd, industry.gd, quarry.gd,
## fabric.gd ou spectators.gd. Rode bake_art.gd antes se a arte tiver mudado.
## Os dois scripts exigem GPU para preservar os dados de MultiMesh e do atlas.
## No Windows, use sem_janela.py com --audio-driver Dummy e --script.
## A etapa carrega o .scn pronto. Não é preciso reconstruí-lo para jogar.
const Stands := preload("res://arena/stands.gd")
const Quarry := preload("res://arena/quarry.gd")
const Industry := preload("res://arena/industry.gd")
var venue := Node3D.new()

func include(builder) -> void:
	builder.layout()
	venue.add_child(builder.root)
	builder.root.owner = venue
	for child in builder.root.find_children("*","",true,false):
		child.owner = venue
	print(builder.root.name," • ",builder.stats)

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Os lotes MultiMesh requerem o renderizador 3D durante o bake.")
		quit(1)
		return
	await process_frame
	venue.name = "ArenaPedreira"
	var seats := Stands.new()
	include(seats)
	include(Quarry.new())
	include(Industry.new())
	var packed := PackedScene.new()
	var res := packed.pack(venue)
	if res == OK:
		res = ResourceSaver.save(packed,"res://arena/venue.scn",ResourceSaver.FLAG_COMPRESS)
	print("Arena salva • ",error_string(res))
	venue.free()
	await process_frame
	quit(res)
