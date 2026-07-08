# Traingame — Development Summary

## What We've Built

A 2D top-down train game foundation in Godot 4.7 (GDScript). The player starts on foot near a stationary train, boards it, drives along a procedurally generated curved railroad, and can exit the train to walk around the world on foot. The world is dark — only the train emits light.

---

## Project Structure

```
scenes/
  world/World.tscn            ← main scene, root of everything
  train/Train.tscn            ← the train entity
  character/Character.tscn   ← the player character
  railroad/RailGenerator.tscn
  station/Station.tscn        ← station building scene
scripts/
  world/world.gd
  world/chunk_manager.gd      ← infinite world streaming
  world/location_manager.gd   ← procedural POI locations
  train/train.gd
  character/character.gd
  railroad/rail_generator.gd
  station/station_manager.gd  ← station streaming
  station/station.gd
  ui/pause_menu.gd            ← pause screen (self-contained)
assets/
  sprites/                    ← empty, ready for art
  sounds/                     ← empty, ready for audio
color palette.png             ← Train Survival – Horror Palette reference
```

---

## Systems

### Rail Generator (`scripts/railroad/rail_generator.gd`)

**What it does:**
Procedurally generates an infinite curved railroad path as an array of `Vector2` waypoints, 50px apart. Renders it as a `Line2D`. Generates 3,000px ahead of the train and discards points 1,500px behind it to keep memory stable.

**How the curve works:**
Each new waypoint is placed by advancing from the last point at the current heading angle. Each step, the angle shifts randomly within `±MAX_ANGLE_DELTA` (0.10 rad, ~5.7°). An `ANGLE_RETURN_STRENGTH` bias (0.03) is added each step, pulling the angle back toward 0° (rightward). This means the track wanders and curves but always trends in the same general direction — it can never spin back on itself.

**Path indexing:**
A `_path_start_distance` float tracks the absolute world-distance of `_points[0]`. When old points are discarded, this value advances instead of resetting to zero. This means the train's `progress` variable maps correctly to a point in the array via simple subtraction: `local = progress - _path_start_distance`. Progress can go negative (reverse), clamped to the first available point.

**Direction smoothing:**
`get_position_and_direction()` computes direction using a 5-segment window (`_points[idx-2]` to `_points[idx+3]`) rather than just the current segment. This central-difference tangent avoids the angle snapping you'd get from reading a single 50px segment.

---

### Train (`scripts/train/train.gd`, `scenes/train/Train.tscn`)

**What it does:**
Moves along the rail path by incrementing a `progress` float by `speed * delta` each frame, then asking the rail generator for the world position and direction at that progress value. Sets its own `position` and `rotation` directly.

**Forward and reverse:**
Speed ranges from `-MAX_REVERSE_SPEED` (−150) to `MAX_SPEED` (500). S/Down brakes through zero into reverse. Friction uses `move_toward(speed, 0.0, FRICTION * delta)` so it decelerates correctly from either direction. `progress` is clamped to `rail.get_min_progress()` each frame — without this, reversing off the start of the track accumulates a large negative progress value that the train must burn through before moving forward again.

**Rotation smoothing:**
`lerp_angle` with a factor of `10 * delta` smooths out micro-jitter from path direction changes without adding noticeable lag on curves.

**Player control gating:**
A `player_controlled: bool` flag determines whether the train reads player input. When `false`, friction decelerates it to a stop. This lets the character board and unboard cleanly without input conflicts.

**Light:**
A `PointLight2D` child (`TrainLight`) emits a warm pool of light. Its `global_rotation` is forced to 0 every frame — without this, the light texture quad rotates with the train on curves and creates a visible spinning dark square artifact. The texture is a radial `GradientTexture2D` at `texture_scale = 7.5` (1920px diameter), sized to just cover the viewport diagonal at 1080p without a hard cutoff. The gradient fades to fully transparent at 35% of the radius so there is no light leak beyond the lit zone.

Light tint is palette **Candle** (`#E2D099`, `Color(0.886, 0.816, 0.600)`). Saturated palette accent colours (e.g. Lantern Orange) must not be used as a `PointLight2D` tint — in ADD blend mode they suppress entire colour channels and wash all surface colours away. Candle is close enough to white that every surface colour reads correctly while still giving the scene a warm lantern glow.

**Why Node2D, not CharacterBody2D:**
Since the train follows a mathematically defined path, not physics simulation, there's no value in using CharacterBody2D. Position is set directly. If collision detection is needed later, an Area2D child can be added.

**Placeholder asset convention:**
The train visual is a `Polygon2D` named `Visual` — a child node with no script references. Swapping it for a `Sprite2D` requires no code changes.

---

### Character (`scripts/character/character.gd`, `scenes/character/Character.tscn`)

**What it does:**
The player character has two states managed by a simple enum:

- `ON_FOOT`: moves with WASD or arrow keys (`CharacterBody2D.move_and_slide()`), rotates to face movement direction. Press Enter/Space within 80px of the train to board.
- `DRIVING`: position and rotation are set to match the train every frame (character is invisible but present). Press Enter/Space to unboard — train stops, character appears 60px perpendicular to the train's heading.

**Why the character holds the Camera2D:**
The camera lives on the Character node, not the Train. This means the camera always follows the character — whether walking or riding. When driving, the character mirrors the train's position, so the camera effectively follows the train too. No camera swapping or remote transforms needed.

**WASD + arrow keys:**
WASD is checked with `Input.is_key_pressed(KEY_W)` etc., since the default `ui_*` actions only map arrow keys. Both work simultaneously.

**Interaction prompt:**
`get_action_prompt()` returns context-sensitive text ("Enter: board train" / "Enter: exit train") based on state and proximity, displayed in the HUD.

---

### Infinite World Streaming (`scripts/world/chunk_manager.gd`)

**What it does:**
Divides the world into a 2D grid of 512×512px chunks. Loads all chunks within a 3-chunk radius of the character, unloads chunks that fall outside a 4-chunk radius. Each frame, `update()` is called from `world.gd`.

**Deterministic seeding:**
Each chunk is seeded with `hash(Vector2i(cx, cy))` before spawning its content. The same chunk always generates the same objects — no world state needs to be stored. Revisiting an area looks identical every time.

**Why 2D grid, not 1D rail-progress chunks:**
The character can walk anywhere, not just along the rail. A grid in world space ensures content loads everywhere the player can reach, not just in a strip along the track.

**Content:**
Each chunk spawns 6–14 placeholder objects at random positions within the chunk, placed at `z_index = -1`. Colours follow the horror palette: trees Deep Pine (`#223127`), rocks Iron (`#444B53`), bushes Moss (`#455438`).

**Rail and POI clearance:**
Before placing each object, two exclusion checks run:
1. `rail_generator.get_min_distance_to_rail(pos)` — skips the position if within 80px of the rail centerline. Uses true segment-distance math (point projected onto each segment, not just nearest waypoint), so it stays accurate between the 50px waypoints.
2. `location_manager.is_blocked(pos)` — skips the position if within 180px of any active POI location center. Uses `distance_squared_to` to avoid a square root per check.

The RNG still advances for skipped candidates, so non-skipped objects in the same chunk remain deterministic.

**Cleanup:**
Chunks outside the radius have all their nodes freed with `queue_free()`. Node count stays roughly constant regardless of how far the player travels.

---

### Darkness (`scenes/world/World.tscn`, `scenes/train/Train.tscn`)

**How it works:**
A `CanvasModulate` node with `color = Color(0, 0, 0, 1)` (pure black) darkens all layer-0 content to complete black. The train's `PointLight2D` in ADD blend mode adds light back in its radius. Areas with no light contribution remain pitch black.

**Ground:**
The ground is a large static `Polygon2D` (200,000×200,000px) in the main scene at `z_index = -10`. Being on layer 0, it receives the `PointLight2D` and is illuminated within the light radius. The viewport background clear color is also set to black so nothing is visible outside the polygon's bounds.

**Why the light texture must not rotate:**
`PointLight2D` inherits its parent's rotation. When the train turns, the light quad rotates, making its square texture boundary visible as a spinning artifact. Forcing `_train_light.global_rotation = 0.0` each frame in `train._process()` fixes this.

---

### Station System (`scripts/station/station_manager.gd`, `scripts/station/station.gd`, `scenes/station/Station.tscn`)

**What it does:**
Spawns named station stops along the rail at fixed progress intervals (25,000px apart ≈ 2.5km). The first station at progress 0 is always "Ironvale Depot". Subsequent stations cycle through a list of 15 names. When the train is within 300px of a station, its name is shown in the HUD.

**Streaming:**
Stations are generated 2,000px ahead of the train and cleaned up 4,000px behind it. Uses a `_next_idx` counter so no station is ever generated twice.

**Station visual:**
Each `Station.tscn` is a `Node2D` with three child `Polygon2D` nodes — all placed in station-local space so they auto-rotate with the rail direction. Colours: platform Iron (`#444B53`), building Old Wood (`#504433`), roof Rust (`#784633`).

---

### Location Manager (`scripts/world/location_manager.gd`)

**What it does:**
Procedurally places Points of Interest (POIs) alongside the rail between stations. Every 3,500px there is a slot; each slot has an 82% chance of spawning a location. Four types exist: **Abandoned Town**, **Graveyard**, **Gas Station**, **Scrap Yard**. Locations are generated 5,000px ahead and cleaned up 8,000px behind.

**Placement:**
Each location is a `Node2D` aligned to the rail direction, offset 160–340px perpendicularly (random side). Children are built in local space, so the whole location rotates correctly with rail curves.

**No-overlap placement:**
`_try_place()` picks a random position, tests it as an AABB (with a margin) against all already-placed elements in the same location, and retries up to 20 times before skipping an element. This prevents buildings, crosses, or scrap piles from overlapping each other.

**Location types:**

| Type | Elements | Palette colours |
|------|----------|-----------------|
| **Abandoned Town** | 4–7 buildings, slight rotation, darker roof cap | Coal / Gunmetal / Iron / Old Wood (picked per building) |
| **Graveyard** | Fence border, 5–9 tilted cross graves | fence Coal, crosses Iron |
| **Gas Station** | Building, canopy, two pumps, sign, forecourt | Iron / Coal / Gunmetal / Old Wood |
| **Scrap Yard** | Fence border, 4–7 irregular piles | fence Coal, piles Rust / Worn Copper variants |

**Determinism:**
Each slot's RNG is seeded with `hash(slot_idx * 6571 + 13)` — the same location always looks the same.

**Clearance query:**
Exposes `is_blocked(world_pos: Vector2) -> bool` for the chunk manager to call. Iterates all active location nodes (typically 4–6) and returns `true` if the position is within `CLEAR_RADIUS` (180px) of any location center.

---

### World (`scripts/world/world.gd`, `scenes/world/World.tscn`)

**What it does:**
Root manager. On `_ready`, wires all systems together. Each frame: advances the rail generator, updates chunk streaming, updates station and location streaming, and refreshes the HUD.

---

### Pause Menu (`scripts/ui/pause_menu.gd`)

**What it does:**
A self-contained `CanvasLayer` (layer 10) that handles its own Escape input and manages pause state. Press Escape to open/close. No changes needed in `world.gd`.

**Pages:**
- **Main** — Resume, Options, Quit buttons
- **Options** — Fullscreen toggle (`DisplayServer.window_set_mode`) and Master Volume slider (`AudioServer.set_bus_volume_db`)

**Why `PROCESS_MODE_ALWAYS`:**
When `get_tree().paused = true` all nodes with default process mode stop. Setting the pause menu to `PROCESS_MODE_ALWAYS` ensures its `_input()` still fires while paused, allowing Escape to resume the game.

---

### HUD

Four `Label` nodes inside a `CanvasLayer` (layer 1):
- **SpeedLabel** — bottom-center, current train speed in px/s
- **DistanceLabel** — bottom-center below speed, distance traveled in meters
- **ActionLabel** — middle-right, context-sensitive prompt from `character.get_action_prompt()`
- **StationLabel** — top-left, nearby station name, blank when none is close

---

## Colour Palette

All colours follow the **Train Survival – Horror Palette** (`color palette.png` in the project root). Key colours used in code:

| Name | Hex | Use |
|------|-----|-----|
| Void Black | `#0E0E10` | Darkness / backgrounds |
| Coal | `#1A1C1F` | Fences, forecourts, dark structures |
| Gunmetal | `#2B3138` | Pumps, secondary structures |
| Iron | `#444B53` | Rocks, station platform, gas station walls |
| Old Wood | `#504433` | Station building, gas station sign |
| Rust | `#784633` | Station roof, scrap piles |
| Worn Copper | `#674535` | Scrap pile variants |
| Dead Grass | `#726641` | World ground |
| Deep Pine | `#223127` | Trees |
| Moss | `#455438` | Bushes |
| Black Steel | `#202428` | Train body |
| Candle | `#E2D099` | Train light tint (PointLight2D) |

**Rule:** Never use a saturated palette accent (e.g. Lantern Orange `#E58024`) as a `PointLight2D` colour tint. In ADD blend mode it suppresses entire colour channels, washing out every surface. Candle is the correct light tint — it is warm but close enough to white that all surface colours read correctly.

---

## Configuration

- **Resolution:** 1920×1080 default, resizable. Stretch mode `canvas_items` + `expand` scales to any aspect ratio.
- **Background clear color:** `Color(0, 0, 0, 1)` — pure black, matches the darkness system.

---

## Planned Next Systems

### POI Interactions
Each building/structure in a POI location needs a proximity interaction trigger, consistent with how train boarding works:
- Character walks within range of a building → `ActionLabel` shows a prompt (e.g. "F: Search building")
- Player presses the interaction key → opens a **Loot UI** panel for that building
- Each structure instance tracks whether it has already been looted (state cleared on despawn/respawn since POIs stream in and out)
- The interaction system should live in `character.gd` or a new `scripts/interaction/interactable.gd` component attached to each building node

### Loot UI
A `CanvasLayer` panel (similar pattern to pause menu — built in script, self-contained) that:
- Displays the contents of a container being searched
- Shows item name, quantity, and type
- Has a "Take All" button and per-item take buttons
- Closes on Escape or when the player walks away

### Loot Pool System
Each POI type should have its own weighted loot table:
- `scripts/loot/loot_table.gd` — defines item pools per location type (Abandoned Town, Graveyard, Gas Station, Scrap Yard)
- Items drawn at the time the player opens a container, not at world generation time, so the world stays stateless
- Quantities and item types are randomised from the pool using a seeded or live RNG

---

## Design Principles Applied

- **One script, one responsibility.** Rail generation, train movement, character logic, chunk streaming, and world management are all separate scripts.
- **Placeholder assets are swappable.** Every entity has a named `Visual` child node. No script references visual internals.
- **No premature systems.** Combat, resources, upgrades, biomes — none of that exists yet. The foundation is clean and ready to expand.
- **Infinite world without memory growth.** Rail path, background chunks, stations, and POI locations all use sliding window or radius-based cleanup. Memory stays stable indefinitely.
- **Deterministic world generation.** Chunk content is seeded by grid coordinate; location content is seeded by slot index. The world is reproducible without storing any state.
- **No-overlap procedural placement.** `_try_place()` in the location manager uses AABB checks with retry to prevent elements from overlapping within a location. The chunk manager additionally clears a radius around every active POI so trees and rocks never appear inside them.
- **World systems share query interfaces, not data.** The rail generator and location manager expose read-only query methods (`get_min_distance_to_rail`, `is_blocked`) rather than exposing internal arrays. Other systems stay decoupled.
