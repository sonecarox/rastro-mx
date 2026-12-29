@tool
extends Resource

## Offline templates and one row-major MultiMesh buffer per plant and sector.
## Keeps the complete 2 km layout reproducible, without a runtime generator.
@export var prototypes: Dictionary = {}
@export var sectors: Array[Dictionary] = []
