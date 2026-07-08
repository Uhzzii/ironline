extends Node

const STATION_SCENE := preload("res://scenes/station/Station.tscn")

const STATION_SPACING := 25000.0
const ARRIVE_DISTANCE := 300.0
const GENERATE_AHEAD := 2000.0
const CLEANUP_BEHIND := 4000.0

const STATION_NAMES := [
	"Ashford", "Ironholm", "Dustfield", "Greywatch", "Coppervale",
	"Mirepoint", "Blackwater", "Coldridge", "Thornhaven", "Ember Crossing",
	"Saltwick", "Dunmere", "Ravenscar", "Hollowood", "Cinderpass"
]

var _stations: Dictionary = {}
var _next_idx := 0
var _rail = null
var _world: Node2D = null

func setup(world: Node2D, rail: Node) -> void:
	_world = world
	_rail = rail

func update(train_progress: float) -> String:
	_generate_ahead(train_progress)
	_cleanup_behind(train_progress)
	return _nearby_station_name(train_progress)

func _generate_ahead(train_progress: float) -> void:
	while _next_idx * STATION_SPACING <= train_progress + GENERATE_AHEAD:
		_spawn_station(_next_idx)
		_next_idx += 1

func _spawn_station(idx: int) -> void:
	var progress := idx * STATION_SPACING
	var result: Array = _rail.get_position_and_direction(progress)
	var rail_pos: Vector2 = result[0]
	var rail_angle: float = (result[1] as Vector2).angle()
	var sname: String = "Ironvale Depot" if idx == 0 else STATION_NAMES[(idx - 1) % STATION_NAMES.size()]
	var station := STATION_SCENE.instantiate()
	station.setup(sname, rail_pos, rail_angle)
	_world.add_child(station)
	_stations[progress] = {"node": station, "name": sname}

func _cleanup_behind(train_progress: float) -> void:
	for key in _stations.keys():
		if key < train_progress - CLEANUP_BEHIND:
			_stations[key]["node"].queue_free()
			_stations.erase(key)

func _nearby_station_name(train_progress: float) -> String:
	for key in _stations:
		if absf(key - train_progress) <= ARRIVE_DISTANCE:
			return _stations[key]["name"]
	return ""
