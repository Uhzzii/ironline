extends Node2D

# Distance between path waypoints.
const SEGMENT_LENGTH := 50.0
# Max angle change per segment in radians (~5.7 degrees).
const MAX_ANGLE_DELTA := 0.10
# How strongly the angle is pulled back toward 0 (rightward) each step.
const ANGLE_RETURN_STRENGTH := 0.03
# Absolute max deviation from horizontal.
const MAX_ANGLE := deg_to_rad(45.0)
# How far ahead of the train to keep path generated.
const GENERATE_AHEAD := 3000.0
# How far behind the train to keep path before discarding.
const CLEANUP_BEHIND := 1500.0

var _points: Array[Vector2] = []
# World progress distance at _points[0]. Lets us discard old points
# without invalidating the train's absolute progress value.
var _path_start_distance: float = 0.0
var _current_angle: float = 0.0

@onready var _rail_line: Line2D = $RailLine

func _ready() -> void:
	_points.append(Vector2.ZERO)
	_extend_to(GENERATE_AHEAD)
	_rail_line.points = PackedVector2Array(_points)

func update_for_train(train_progress: float) -> void:
	_extend_to(train_progress + GENERATE_AHEAD)
	_cleanup_behind(train_progress - CLEANUP_BEHIND)
	_rail_line.points = PackedVector2Array(_points)

func get_position_and_direction(progress: float) -> Array:
	if _points.size() < 2:
		return [Vector2.ZERO, Vector2.RIGHT]
	var local := maxf(progress - _path_start_distance, 0.0)
	var idx := clampi(int(local / SEGMENT_LENGTH), 0, _points.size() - 2)
	var t := fmod(local, SEGMENT_LENGTH) / SEGMENT_LENGTH
	var pos := _points[idx].lerp(_points[idx + 1], t)
	# Use a wider window for direction to avoid per-segment snapping.
	var idx_back := maxi(idx - 2, 0)
	var idx_fwd := mini(idx + 3, _points.size() - 1)
	var dir := (_points[idx_fwd] - _points[idx_back]).normalized()
	return [pos, dir]

func _extend_to(target: float) -> void:
	while _path_start_distance + (_points.size() - 1) * SEGMENT_LENGTH < target:
		_generate_next_point()

func _generate_next_point() -> void:
	var bias := -_current_angle * ANGLE_RETURN_STRENGTH
	_current_angle = clampf(
		_current_angle + randf_range(-MAX_ANGLE_DELTA, MAX_ANGLE_DELTA) + bias,
		-MAX_ANGLE,
		MAX_ANGLE
	)
	var step := Vector2(cos(_current_angle), sin(_current_angle)) * SEGMENT_LENGTH
	_points.append(_points.back() + step)

func get_min_progress() -> float:
	return _path_start_distance

func get_min_distance_to_rail(world_pos: Vector2) -> float:
	if _points.size() < 2:
		return INF
	var min_dist := INF
	for i in _points.size() - 1:
		var d := _dist_to_segment(world_pos, _points[i], _points[i + 1])
		if d < min_dist:
			min_dist = d
	return min_dist

func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.dot(ab)
	if len_sq == 0.0:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _cleanup_behind(cutoff: float) -> void:
	var remove := clampi(
		int((cutoff - _path_start_distance) / SEGMENT_LENGTH),
		0,
		_points.size() - 2
	)
	if remove > 0:
		_points = _points.slice(remove)
		_path_start_distance += remove * SEGMENT_LENGTH
