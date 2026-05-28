class_name ScatterNode3D extends Node3D

var spawn_locations : Array

func _ready() -> void:
	for s in spawn_locations:
		add_child(s)
