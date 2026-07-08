extends Node2D

var station_name: String = ""

func setup(sname: String, pos: Vector2, angle: float) -> void:
	station_name = sname
	position = pos
	rotation = angle
