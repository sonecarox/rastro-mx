@tool
extends Resource
## Dados estáticos de uma etapa. As matrizes permanecem em memória da
## CPU até a montagem para que a preparação funcione no modo headless.

@export var families: Dictionary = {}
@export var tiles: Array[Dictionary] = []
@export var landmarks: Array[Dictionary] = []
@export var ocean_grid: Mesh
@export var waves: Texture2D
