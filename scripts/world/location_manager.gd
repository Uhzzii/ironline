extends Node

const LOCATION_SPACING := 3500.0
const SPAWN_CHANCE := 0.82
const TRACK_OFFSET_MIN := 160.0
const TRACK_OFFSET_MAX := 340.0
const GENERATE_AHEAD := 5000.0
const CLEANUP_BEHIND := 8000.0
# Bounding circle used by chunk_manager to keep trees/rocks clear of POIs.
const CLEAR_RADIUS := 180.0

# --- Palette colours (Train Survival – Horror Palette) ---
const _COAL         := Color(0.102, 0.110, 0.122)  # #1A1C1F
const _GUNMETAL     := Color(0.169, 0.192, 0.220)  # #2B3138
const _IRON         := Color(0.267, 0.294, 0.325)  # #444B53
const _ASH          := Color(0.439, 0.478, 0.518)  # #707A84
const _OLD_WOOD     := Color(0.314, 0.267, 0.200)  # #504433
const _RUST         := Color(0.471, 0.275, 0.200)  # #784633
const _WORN_COPPER  := Color(0.404, 0.271, 0.208)  # #674535
const _DEAD_GRASS   := Color(0.447, 0.400, 0.255)  # #726641

const _TOWN_WALLS := [
	Color(0.102, 0.110, 0.122),  # Coal
	Color(0.169, 0.192, 0.220),  # Gunmetal
	Color(0.267, 0.294, 0.325),  # Iron
	Color(0.314, 0.267, 0.200),  # Old Wood
]
const _RUST_TONES := [
	Color(0.471, 0.275, 0.200),  # Rust
	Color(0.404, 0.271, 0.208),  # Worn Copper
	Color(0.510, 0.298, 0.176),  # Bright Rust
	Color(0.365, 0.220, 0.157),  # Dark Rust
]

var _locations: Dictionary = {}
var _next_slot := 1
var _rail = null
var _world: Node2D = null

func setup(world: Node2D, rail: Node) -> void:
	_world = world
	_rail = rail

func update(train_progress: float) -> void:
	_generate_ahead(train_progress)
	_cleanup_behind(train_progress)

func _generate_ahead(train_progress: float) -> void:
	while _next_slot * LOCATION_SPACING <= train_progress + GENERATE_AHEAD:
		_try_spawn(_next_slot)
		_next_slot += 1

func _try_spawn(slot_idx: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(slot_idx * 6571 + 13)
	if rng.randf() > SPAWN_CHANCE:
		return
	var progress := slot_idx * LOCATION_SPACING
	var result: Array = _rail.get_position_and_direction(progress)
	var rail_pos: Vector2 = result[0]
	var rail_dir: Vector2 = result[1]
	var perp := rail_dir.rotated(PI / 2.0)
	var side := 1.0 if rng.randf() > 0.5 else -1.0
	var offset := rng.randf_range(TRACK_OFFSET_MIN, TRACK_OFFSET_MAX) * side
	var root := Node2D.new()
	root.position = rail_pos + perp * offset
	root.rotation = rail_dir.angle()
	match rng.randi() % 4:
		0: _build_town(root, rng)
		1: _build_graveyard(root, rng)
		2: _build_gas_station(root, rng)
		3: _build_scrap_yard(root, rng)
	_world.add_child(root)
	_locations[slot_idx] = root

func is_blocked(world_pos: Vector2) -> bool:
	for node: Node2D in _locations.values():
		if node.position.distance_squared_to(world_pos) < CLEAR_RADIUS * CLEAR_RADIUS:
			return true
	return false

func _cleanup_behind(train_progress: float) -> void:
	var cutoff := train_progress - CLEANUP_BEHIND
	for key in _locations.keys():
		if key * LOCATION_SPACING < cutoff:
			_locations[key].queue_free()
			_locations.erase(key)

# --- Helpers ---

# Tries up to 20 random positions; returns Vector2.INF if none found without overlap.
func _try_place(rng: RandomNumberGenerator, w: float, h: float,
		x_min: float, x_max: float, y_min: float, y_max: float,
		placed: Array, margin := 12.0) -> Vector2:
	for _i in 20:
		var c := Vector2(rng.randf_range(x_min, x_max), rng.randf_range(y_min, y_max))
		var check := Rect2(c.x - w * 0.5 - margin, c.y - h * 0.5 - margin,
				w + margin * 2.0, h + margin * 2.0)
		var ok := true
		for r: Rect2 in placed:
			if check.intersects(r):
				ok = false
				break
		if ok:
			return c
	return Vector2.INF

func _rect(parent: Node2D, w: float, h: float, color: Color, pos := Vector2.ZERO, rot := 0.0) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5),
		Vector2(w * 0.5, h * 0.5), Vector2(-w * 0.5, h * 0.5)
	])
	p.color = color
	p.position = pos
	p.rotation = rot
	p.z_index = -1
	parent.add_child(p)

func _poly(parent: Node2D, pts: PackedVector2Array, color: Color, pos := Vector2.ZERO, rot := 0.0) -> void:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	p.position = pos
	p.rotation = rot
	p.z_index = -1
	parent.add_child(p)

func _add_interactable(parent: Node2D, pos: Vector2, poi_type: String, display_name: String) -> void:
	var interactable := Interactable.new()
	interactable.poi_type = poi_type
	interactable.display_name = display_name
	interactable.position = pos
	parent.add_child(interactable)

# --- Location builders ---

func _build_town(root: Node2D, rng: RandomNumberGenerator) -> void:
	var placed: Array = []
	var count := rng.randi_range(4, 7)
	for i in count:
		var w := rng.randf_range(28, 68)
		var h := rng.randf_range(24, 55)
		var pos := _try_place(rng, w, h, -130, 130, -50, 70, placed)
		if pos == Vector2.INF:
			continue
		placed.append(Rect2(pos.x - w * 0.5, pos.y - h * 0.5, w, h))
		var c: Color = _TOWN_WALLS[rng.randi() % _TOWN_WALLS.size()]
		var rot := rng.randf_range(-0.1, 0.1)
		_rect(root, w, h, c, pos, rot)
		_rect(root, w + 6, 10, Color(c.r * 0.60, c.g * 0.60, c.b * 0.60),
			pos + Vector2(0, -h * 0.5 - 5).rotated(rot), rot)
		_add_interactable(root, pos, "town", "Building")

func _build_graveyard(root: Node2D, rng: RandomNumberGenerator) -> void:
	var fence := _COAL
	_rect(root, 210, 5, fence, Vector2(0, -52))
	_rect(root, 210, 5, fence, Vector2(0, 52))
	_rect(root, 5, 109, fence, Vector2(-105, 0))
	_rect(root, 5, 109, fence, Vector2(105, 0))
	var cross_color := _IRON
	var placed: Array = []
	var count := rng.randi_range(5, 9)
	for i in count:
		var pos := _try_place(rng, 14, 24, -82, 82, -38, 38, placed, 8.0)
		if pos == Vector2.INF:
			continue
		placed.append(Rect2(pos.x - 7, pos.y - 12, 14, 24))
		var tilt := rng.randf_range(-0.14, 0.14)
		_rect(root, 5, 24, cross_color, pos, tilt)
		_rect(root, 14, 5, cross_color, pos + Vector2(0, -7).rotated(tilt), tilt)
		_add_interactable(root, pos, "graveyard", "Grave")

func _build_gas_station(root: Node2D, rng: RandomNumberGenerator) -> void:
	_rect(root, 65, 48, _IRON,     Vector2(45, 10))
	_rect(root, 90, 9,  _COAL,     Vector2(-15, -10))
	_rect(root, 11, 22, _GUNMETAL, Vector2(-38, 5))
	_rect(root, 11, 22, _GUNMETAL, Vector2(-18, 5))
	_rect(root, 32, 11, _OLD_WOOD, Vector2(45, -29))
	_rect(root, 140, 6, _COAL,     Vector2(-5, 30))
	_add_interactable(root, Vector2(45, 10), "gas_station", "Gas Station")

func _build_scrap_yard(root: Node2D, rng: RandomNumberGenerator) -> void:
	_rect(root, 230, 5, _COAL, Vector2(0, -58))
	_rect(root, 230, 5, _COAL, Vector2(0, 58))
	_rect(root, 5, 121, _COAL, Vector2(-115, 0))
	_rect(root, 5, 121, _COAL, Vector2(115, 0))
	var placed: Array = []
	var count := rng.randi_range(4, 7)
	for i in count:
		var pw := rng.randf_range(20, 50)
		var ph := rng.randf_range(14, 30)
		var pos := _try_place(rng, pw, ph, -90, 90, -42, 42, placed, 8.0)
		if pos == Vector2.INF:
			continue
		placed.append(Rect2(pos.x - pw * 0.5, pos.y - ph * 0.5, pw, ph))
		var rust: Color = _RUST_TONES[rng.randi() % _RUST_TONES.size()]
		_poly(root, PackedVector2Array([
			Vector2(-pw * 0.5, ph * 0.5),
			Vector2(pw * 0.5, ph * 0.5),
			Vector2(pw * 0.35, -ph * 0.5),
			Vector2(-pw * 0.4, -ph * 0.4)
		]), rust, pos, rng.randf_range(-0.2, 0.2))
		_add_interactable(root, pos, "scrap_yard", "Scrap Pile")
