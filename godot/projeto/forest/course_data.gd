@tool
extends Resource
## Cache das placas e dos adereços. Recrie com res://forest/rebuild.gd
## se editar o desenho da pista ou o gerador de sinalização em trail.gd.
@export var signs: Array[ArrayMesh] = []
@export var plates: Array[ArrayMesh] = []
@export var basics: Array[ArrayMesh] = []
@export var gates: Array[Transform3D] = []
@export var prints: Array[Texture2D] = []
