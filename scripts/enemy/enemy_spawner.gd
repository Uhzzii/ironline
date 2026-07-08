extends Node

## Spawns enemies around the character: a constant trickle of single spawns,
## plus periodic large waves. Both timers speed up the farther the CHARACTER
## has strayed from the start (not the train) — using train.progress would
## let a player leave the train parked and wander on foot forever without
## the difficulty ever rising, since the train's own progress would stay put.

const ENEMY_SCENE := preload("res://scenes/enemy/Enemy.tscn")

# Trickle: small, frequent spawns.
const TRICKLE_COUNT := 1
const TRICKLE_BASE := 14.0
const TRICKLE_MIN := 3.0
const TRICKLE_SCALE := 0.00055  # interval seconds shed per unit of progress

# Waves: large, rarer bursts.
const WAVE_COUNT := 8
const WAVE_BASE := 100.0
const WAVE_MIN := 25.0
const WAVE_SCALE := 0.001875

## Tuned against the darkness system, not the camera frustum: the world is
## pitch black outside the train's light (~180px ambient pool, a few hundred
## px down the headlight cones) and the character carries no light of its
## own, so anything spawned much farther than this is simply invisible.
const SPAWN_DIST_MIN := 300.0
const SPAWN_DIST_MAX := 550.0
const RAIL_CLEAR_RADIUS := 60.0
const DESPAWN_RADIUS := 2200.0
const MAX_ACTIVE_ENEMIES := 40

var _world: Node2D = null
var _character: Node2D = null
var _rail = null
var _locations = null

var _trickle_timer := TRICKLE_BASE
var _wave_timer := WAVE_BASE

# Not seeded like the rest of the world's geometry — enemies are transient
# entities, not part of the deterministic "revisit and see the same thing"
# world, so a plain (non-deterministic) RNG is the right call here.
var _rng := RandomNumberGenerator.new()

func setup(world: Node2D, character: Node2D, rail: Node, locations: Node) -> void:
	_world = world
	_character = character
	_rail = rail
	_locations = locations
	_rng.randomize()

func update(delta: float) -> void:
	# Straight-line distance from the world origin — a simple stand-in for
	# "how far the character has travelled from the start," independent of
	# wherever the train happens to be.
	var distance: float = _character.global_position.length()

	_trickle_timer -= delta
	if _trickle_timer <= 0.0:
		_spawn_group(TRICKLE_COUNT)
		_trickle_timer = maxf(TRICKLE_BASE - distance * TRICKLE_SCALE, TRICKLE_MIN)

	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_spawn_group(WAVE_COUNT)
		_wave_timer = maxf(WAVE_BASE - distance * WAVE_SCALE, WAVE_MIN)

	_despawn_far()

func _spawn_group(count: int) -> void:
	if get_tree().get_nodes_in_group("enemy").size() >= MAX_ACTIVE_ENEMIES:
		return
	for _i in count:
		var pos := _pick_spawn_pos()
		if pos == Vector2.INF:
			continue
		var enemy := ENEMY_SCENE.instantiate() as Enemy
		enemy.position = pos
		_world.add_child(enemy)
		enemy.setup(_character)

func _pick_spawn_pos() -> Vector2:
	for _i in 10:
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(SPAWN_DIST_MIN, SPAWN_DIST_MAX)
		var pos: Vector2 = _character.global_position + Vector2.RIGHT.rotated(angle) * dist
		if _rail != null and _rail.get_min_distance_to_rail(pos) < RAIL_CLEAR_RADIUS:
			continue
		if _locations != null and _locations.is_blocked(pos):
			continue
		return pos
	return Vector2.INF

func _despawn_far() -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy and enemy.global_position.distance_to(_character.global_position) > DESPAWN_RADIUS:
			enemy.queue_free()
