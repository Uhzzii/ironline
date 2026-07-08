extends Node

const CHUNK_SIZE := 512.0
const LOAD_RADIUS := 3
const MIN_OBJECTS := 6
const MAX_OBJECTS := 14
const RAIL_CLEAR_RADIUS := 80.0

var _loaded_chunks: Dictionary = {}
var _world: Node2D = null
var _tracked: Node2D = null
var _rail = null
var _locations = null

func setup(world: Node2D, tracked: Node2D, rail: Node, locations: Node) -> void:
	_world = world
	_tracked = tracked
	_rail = rail
	_locations = locations

func update() -> void:
	var center := _to_chunk_coords(_tracked.global_position)
	_load_around(center)
	_unload_distant(center)

func _to_chunk_coords(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK_SIZE), floori(pos.y / CHUNK_SIZE))

func _load_around(center: Vector2i) -> void:
	for x in range(center.x - LOAD_RADIUS, center.x + LOAD_RADIUS + 1):
		for y in range(center.y - LOAD_RADIUS, center.y + LOAD_RADIUS + 1):
			var coord := Vector2i(x, y)
			if not _loaded_chunks.has(coord):
				_load_chunk(coord)

func _unload_distant(center: Vector2i) -> void:
	for coord in _loaded_chunks.keys():
		if abs(coord.x - center.x) > LOAD_RADIUS + 1 or abs(coord.y - center.y) > LOAD_RADIUS + 1:
			_unload_chunk(coord)

func _load_chunk(coord: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	# Deterministic seed so the same chunk always generates identical content.
	rng.seed = hash(coord)
	var objects := []
	var origin := Vector2(coord.x * CHUNK_SIZE, coord.y * CHUNK_SIZE)
	for i in rng.randi_range(MIN_OBJECTS, MAX_OBJECTS):
		var pos := origin + Vector2(rng.randf() * CHUNK_SIZE, rng.randf() * CHUNK_SIZE)
		if _rail != null and _rail.get_min_distance_to_rail(pos) < RAIL_CLEAR_RADIUS:
			continue
		if _locations != null and _locations.is_blocked(pos):
			continue
		_create_object(pos, rng, objects)
	_loaded_chunks[coord] = objects

func _unload_chunk(coord: Vector2i) -> void:
	for obj in _loaded_chunks[coord]:
		obj.queue_free()
	_loaded_chunks.erase(coord)

# Appends whatever nodes this spot spawns to `objects` (1 for a plain tree
# or bush, 2 for a rock — visual + its Interactable) rather than returning a
# single node, since a rock needs both tracked for chunk unload cleanup.
func _create_object(pos: Vector2, rng: RandomNumberGenerator, objects: Array) -> void:
	var obj := Polygon2D.new()
	obj.z_index = -1
	var is_rock := false
	match rng.randi() % 3:
		0:  # tree — Deep Pine
			obj.polygon = PackedVector2Array([Vector2(0, -22), Vector2(14, 8), Vector2(-14, 8)])
			obj.color = Color(0.133, 0.192, 0.153)
		1:  # rock — Iron
			obj.polygon = PackedVector2Array([Vector2(0, -11), Vector2(11, -3), Vector2(9, 10), Vector2(-9, 10), Vector2(-11, -3)])
			obj.color = Color(0.267, 0.294, 0.325)
			is_rock = true
		2:  # bush — Moss
			obj.polygon = PackedVector2Array([Vector2(0, -9), Vector2(9, 1), Vector2(6, 9), Vector2(-6, 9), Vector2(-9, 1)])
			obj.color = Color(0.271, 0.329, 0.220)
	obj.position = pos
	_world.add_child(obj)
	objects.append(obj)

	# Breakable, same Interactable/LootTable pattern location_manager.gd uses
	# for POI structures — walk up, press Enter, roll from LootTable's
	# "rock" pool. Not gated behind a pickaxe yet (nothing to gate with,
	# there's no tool/equip system), so this works bare-handed for now.
	if is_rock:
		var interactable := Interactable.new()
		interactable.poi_type = "rock"
		interactable.display_name = "Rock"
		interactable.verb = "break"
		interactable.position = pos
		_world.add_child(interactable)
		objects.append(interactable)
