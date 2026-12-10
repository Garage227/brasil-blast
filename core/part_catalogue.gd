extends Resource
## Every part, gun make and piece of equipment the garage knows (core/part_def.gd), in one file:
## data/parts/catalogue.tres. Parts (core/parts.gd) reads it once.

@export var parts: Array[Resource] = []
