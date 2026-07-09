# Traingame — Development Summary

## What We've Built

A 2D top-down train game foundation in Godot 4.7 (GDScript). The player starts on foot near a stationary train, boards it, drives along a procedurally generated curved railroad, and can exit the train to walk around the world on foot. The world is dark — only the train emits light. Enemies spawn and escalate in frequency/speed the farther the character strays from the start; the player can fight back with a short-range melee attack, and the train itself has separate, per-car health that takes hits while occupied. POI structures and rocks are lootable/breakable via a shared `Interactable` component.

---

## Project Structure

```
scenes/
  world/World.tscn            ← main scene, root of everything
  train/Train.tscn            ← the train entity
  train/TrainCar.tscn          ← per-car health + status bar (instanced under Train)
  character/Character.tscn   ← the player character
  railroad/RailGenerator.tscn
  station/Station.tscn        ← station building scene
  enemy/Enemy.tscn              ← chaser enemy
  common/HealthBar.tscn         ← shared health/status bar visual
scripts/
  world/world.gd
  world/chunk_manager.gd      ← infinite world streaming, breakable rocks
  world/location_manager.gd   ← procedural POI locations
  train/train.gd
  train/train_car.gd           ← per-car health component
  train/headlight_texture.gd  ← procedural cone-texture generator
  character/character.gd      ← movement, board/unboard, melee attack, HP
  railroad/rail_generator.gd
  station/station_manager.gd  ← station streaming
  station/station.gd
  interaction/interactable.gd ← lootable/breakable POI + rock component
  loot/loot_table.gd          ← per-POI-type loot pools ("rock" filled in; rest still empty)
  inventory/inventory.gd      ← player inventory (slot-based)
  enemy/enemy.gd               ← chaser enemy (HP, contact damage)
  enemy/enemy_spawner.gd       ← trickle + wave spawning, scales with distance
  common/health_bar.gd         ← shared health/status bar visual
  ui/pause_menu.gd            ← pause screen (self-contained)
  ui/loot_ui.gd                ← loot panel (self-contained)
  ui/hotbar_ui.gd              ← hotbar display (self-contained)
assets/
  sprites/                    ← empty, ready for art
  sounds/                     ← empty, ready for audio
documentation/
  ItemList.md                 ← loot pool design reference (rarity, lore, future-system hooks)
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
A `PointLight2D` child (`TrainLight`) emits a warm ambient pool of light around the train. Its `global_rotation` is forced to 0 every frame — without this, the light texture quad rotates with the train on curves and creates a visible spinning dark square artifact. The texture is a radial `GradientTexture2D` at `texture_scale = 4.0` (1024px diameter), fading to fully transparent at 35% of the radius so there is no light leak beyond the lit zone. This pool was deliberately shrunk from an earlier `7.5` scale (1920px) — the headlight cones below now do the job of lighting the way ahead, so the ambient pool only needs to cover the train's immediate surroundings.

Light tint is palette **Candle** (`#E2D099`, `Color(0.886, 0.816, 0.600)`). Saturated palette accent colours (e.g. Lantern Orange) must not be used as a `PointLight2D` tint — in ADD blend mode they suppress entire colour channels and wash all surface colours away. Candle is close enough to white that every surface colour reads correctly while still giving the scene a warm lantern glow.

**Headlights (`scripts/train/headlight_texture.gd`):**
Two more `PointLight2D` children, `HeadlightLeft`/`HeadlightRight`, project actual cone-shaped beams forward from the train's nose. Godot's `GradientTexture2D` only supports linear or radial fills — a radial fill on a non-square texture just produces a stretched oval, never a cone — so the cone is rasterized by hand into an `Image` at startup and both lights share the resulting `ImageTexture` (they're identical, no reason to generate it twice).

The texture's cone apex sits at its **horizontal center**, not its left edge. `PointLight2D` centers its texture on the node's position by default, so putting the apex at the node's position (texture center) means the cone opens purely into the transparent-padded right half of the texture — and the two headlight nodes sit right at the train's nose (`x = 40`) rather than floating out in front of it. Each column's cone half-width grows linearly with distance from the apex (`dx * half_angle`), and alpha fades both with distance-from-apex and proximity to the cone's edge, reaching fully transparent well inside the texture bounds so there's no visible hard edge as the lights rotate with the train (unlike `TrainLight`, these are *not* rotation-locked — they need to track the train's heading to keep pointing forward). The two lights are mounted with a slight outward splay (`rotation = ±0.08`) so they read as a pair of headlamps rather than one merged beam.

**Why Node2D, not CharacterBody2D:**
Since the train follows a mathematically defined path, not physics simulation, there's no value in using CharacterBody2D. Position is set directly. If collision detection is needed later, an Area2D child can be added.

**Placeholder asset convention:**
The train visual is a `Polygon2D` named `Visual` — a child node with no script references. Swapping it for a `Sprite2D` requires no code changes.

**Health (`scripts/train/train_car.gd`, `scenes/train/TrainCar.tscn`):**
`TrainCar` is a per-car health component, not train-specific logic bolted onto `train.gd` — one instance owns one car's health (200 HP). This is deliberate groundwork for multiple train cars later: when that exists, each car scene just instances `TrainCar.tscn` as a child and gets health for free, no changes to this script required. Right now exactly one instance is parented under `Train` (`Train.tscn`'s `Car` node), representing the locomotive. It reports its HP fraction to a child `HealthBar` (see below) every frame rather than drawing anything itself.

`Train.take_damage(amount)` forwards to its `Car` child — duck-typed exactly like `Character.take_damage()`, so anything dealing damage doesn't need to know a "car" exists underneath. `Train.is_disabled()` reports back once the car hits 0 HP; `_apply_throttle()` checks it alongside `player_controlled` and just lets friction coast the train to a stop with no acceleration available — there's no repair or multi-car system yet, so a fully-drained car currently strands the train with no way to get moving again. That's a known, accepted gap for now (see Planned Next).

**What damages it:** enemy contact damage. `Character.take_damage()` checks `state == DRIVING` first — while driving, the hit is redirected to `_train.take_damage()` instead of the player's own HP (protected inside the train, but the train isn't invincible); while on foot, damage still lands on the player as before. `Enemy` itself is unchanged — it always calls `target.take_damage()` on whatever it's chasing (the character), so this redirect lives entirely in `character.gd`. While driving, the character's own `CollisionShape2D` is disabled (`_board()`/`_unboard()`) — the train has no collider of its own, so without this, the leftover invisible capsule was the only thing physically blocking enemies, letting them reach contact range from only whichever angle its shape happened to leave open.

**Shared bar visual (`scripts/common/health_bar.gd`, `scenes/common/HealthBar.tscn`):**
`HealthBar` is a standalone reusable component — it owns no health value itself, just `set_fraction(frac)` and the drawing. Both `TrainCar` and `Enemy` instance it as a child and call `set_fraction()` whenever their HP changes, rather than each duplicating the polygon/colour-tier logic. The fill polygon's width is redrawn from the given fraction rather than scaled, so it always depletes cleanly from the left edge, and colour steps through green/amber/red (≥70% / 40–70% / below 40%) — deliberately more saturated than the palette's muted Horror/Danger accents (e.g. Toxic Green, `#8AA03D`), which read as olive/yellow-ish on their own and wash further under the world's warm lighting, making tiers hard to tell apart. A status readout prioritizes legibility over strict palette fidelity here.

An `@export var lock_upright` toggle controls attachment behaviour: `false` (the train's setting) lets the bar inherit its parent's full transform including rotation, so it reads as bolted to the car and turns with it; `true` (the enemy's setting) instead cancels rotation and recomputes position from the parent's `global_position` every frame, keeping the bar screen-upright — enemies spin quickly while chasing, so an attached bar would be unreadable, unlike the train which turns gently enough along rail curves to look natural staying rigid. `@export`ed `bar_width`/`bar_height`/`offset` let each owner size and place its own instance (train: 50×6 at -34; enemy: 24×4 at -24) without touching the shared script.

---

### Character (`scripts/character/character.gd`, `scenes/character/Character.tscn`)

**What it does:**
The player character has two states managed by a simple enum:

- `ON_FOOT`: moves with WASD or arrow keys (`CharacterBody2D.move_and_slide()`), rotates to face movement direction. Press Enter/Space within 80px of the train to board.
- `DRIVING`: position and rotation are set to match the train every frame (character is invisible but present). Press Enter/Space to unboard — train stops, character appears 60px perpendicular to the train's heading.

**Visual shape:**
The `Visual` `Polygon2D` is an asymmetric kite/arrowhead (nose point at local `+X`) rather than a plain rectangle — since `rotation` tracks movement direction (`dir.angle()`, where `Vector2.RIGHT` is angle 0), a symmetric shape gave no visual cue of which way the character was actually facing. The nose points in the same local `+X` direction the rotation math already treats as "forward," so no script changes were needed.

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

**Breakable rocks:** `_create_object()` now takes the chunk's `objects` array directly and appends to it, rather than returning a single node — a rock spawns *two* nodes (its `Polygon2D` visual plus a sibling `Interactable`, `poi_type = "rock"`, `verb = "break"`), both needing to be tracked for `_unload_chunk()`'s cleanup, while trees/bushes still only spawn one. This reuses the exact `Interactable`/`LootTable` pattern `location_manager.gd` already uses for POI structures — walk up, press Enter, roll from `LootTable`'s `"rock"` pool (Stone/Coal/Gold). Not gated behind a pickaxe yet since no tool/equip system exists to gate it with, so it works bare-handed for now; that's expected to change once a pickaxe item exists (see Planned Next). Also worth knowing: because chunk content isn't persisted (it's regenerated identically from `hash(coord)` every time a chunk reloads), a broken rock currently comes back once you leave and re-enter its chunk — there's no state to remember that it was mined.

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

### POI Interactions (`scripts/interaction/interactable.gd`)

**What it does:**
An `Interactable` component attached to lootable POI structures — every town building, graveyard grave, the gas station, every scrap pile, and now every rock — via a `_add_interactable()` helper in `location_manager.gd` (POIs) or inline in `chunk_manager.gd` (rocks). Each instance tracks its own `looted: bool` and its `poi_type` (matches a `LootTable` pool key: `"town"`, `"graveyard"`, `"gas_station"`, `"scrap_yard"`, `"rock"`).

**Discovery without coupling:**
Each `Interactable` registers itself in the `"interactable"` group on `_ready()`. `character.gd` queries `get_tree().get_nodes_in_group("interactable")` to find the nearest un-looted one within range, rather than location_manager exposing its internal node list — the same "systems share query interfaces, not data" pattern as `is_blocked()` and `get_min_distance_to_rail()`.

**Interaction flow:**
On foot, pressing Enter/Space checks train-boarding first (takes priority when both are in range), then the nearest interactable within `INTERACT_RADIUS` (70px). `get_action_prompt()` shows "Enter: search Building" / "Enter: break Rock" etc. via the interactable's own `get_prompt()` (the action word is now a settable `verb`, default `"search"`, since "search" reads oddly for a rock), blank once looted. `interact()` marks the container looted and rolls its contents from `LootTable` — loot is drawn at open-time, not at world-gen time, so the world stays stateless.

---

### Loot Table (`scripts/loot/loot_table.gd`)

**What it does:**
`LootTable.roll(poi_type: String) -> Array` is a static function returning the items found in a container of the given type. `POOLS` is a `const Dictionary` keyed by POI type. `"rock"` has its own small pool: Stone (common, low value), Coal (uncommon, mid value), Gold (rare, high value). `"town"`, `"graveyard"`, `"gas_station"`, and `"scrap_yard"` are each built as `UNIVERSAL_POOL + <themed items>` — an 18-entry `UNIVERSAL_POOL` const (generic survival finds: currency, bandages, crafting scrap, trinkets) concatenated with 5 POI-specific items per type, rather than `"universal"` being its own `poi_type`. Full design rationale (rarity tiers, lore, which future systems each item hooks into — fuel gauge, `TrainCar` repair, weapon sharpening) lives in `documentation/ItemList.md`.

**Pool entry shape:** each entry is a roll "recipe" — `{"name": String, "weight": int, "min": int, "max": int, "value": int}`. `value` is a flat per-item worth for a future trading/economy system; every entry sets it (0 if an item genuinely has none) rather than omitting it, so nothing silently lacks the field.

**Roll algorithm:** `roll()` does a single weighted pick across the pool (by `weight`), then rolls a `[min, max]` quantity for whichever entry won — a rock yields one material and some amount of it, not a mixed bag of everything in the pool. Returns `[{"name", "quantity", "value"}]` (or `[]` for an empty pool), which flows straight into `Interactable.interact()`'s result and from there into `Inventory.add_item()` unchanged.

**Why static, not a manager node:**
No state, no dependency on world/rail — it's a pure lookup, so it's a plain `static func` on a `RefCounted` class rather than another node wired through `setup()`.

---

### Loot UI (`scripts/ui/loot_ui.gd`)

**What it does:**
A self-contained `CanvasLayer`, built the same code-only way as `pause_menu.gd`. `open(interactable, character)` sets the title to the interactable's `display_name`, populates a scrollable list from `interactable.interact()`, and shows the panel.

**Why it doesn't pause the game:**
Unlike the pause menu, looting doesn't call `get_tree().paused = true`. The player can keep walking while the panel is open — that's what makes the "walked away" auto-close work at all (`_process` checks distance to the interactable every frame and calls `close()` past `WALK_AWAY_DISTANCE`, 140px).

**Escape key handoff:**
Both `loot_ui.gd` and `pause_menu.gd` listen for `ui_cancel`. Rather than relying on scene-tree node order to decide who handles Escape first (fragile), `pause_menu.gd` takes an explicit `_loot_ui` reference via `setup()` and no-ops if `_loot_ui.visible` is true, letting the loot panel's own `_input` close itself and consume the event.

**Take / Take All:**
Each item row stores its `{name, quantity, value}` dict as node metadata (`row.set_meta("item", item)`). Pressing Take calls `character.inventory.add_item(name, quantity, value)` and frees the row; Take All does the same for every row. The Take All button is hidden whenever the container has no items (and re-hidden once the last item is individually taken) — an empty box only shows "Nothing here." and a Close button.

---

### Inventory (`scripts/inventory/inventory.gd`)

**What it does:**
An 8-slot, stack-based inventory (`Inventory.slots: Array`, each entry either `null` or `{"name": String, "quantity": int, "value": int}`). `add_item(name, quantity, value := 0)` merges into a matching stack if one exists, otherwise fills the next empty slot, and fails silently if the inventory is full. `value` is stored once when a slot is first created and untouched by further stacking. Emits a `changed` signal on any mutation.

**Ownership:**
Owned directly by `character.gd` (`var inventory := Inventory.new()`) rather than living in the scene tree — it's pure data with no need for `_process` or node parenting, so `Character.tscn` didn't need any changes. `character.gd` gained a `class_name Character` so other scripts (`loot_ui.gd`) can type against it directly instead of using a loose `Node2D` reference.

---

### Hotbar UI (`scripts/ui/hotbar_ui.gd`)

**What it does:**
A `CanvasLayer` showing all 8 inventory slots along the bottom of the screen, built the same code-only way as the other UI panels. Subscribes to `inventory.changed` to stay in sync. Number keys 1–8 highlight a slot (Candle-coloured border vs. Iron for the rest) — there's no "use item" action wired up yet since no item has an effect defined.

---

### Enemies & Combat (`scripts/enemy/enemy.gd`, `scripts/enemy/enemy_spawner.gd`, `scripts/character/character.gd`)

**What it does:**
`Enemy` (`scenes/enemy/Enemy.tscn`) is a simple `CharacterBody2D` chaser: while the character is within `CHASE_RADIUS` (900px) it closes the distance via `move_and_slide()`, and once within `CONTACT_RADIUS` it deals `CONTACT_DAMAGE` (5) to the character on an 0.8s cooldown. `take_damage(amount)` subtracts HP, reports the new fraction to its `HealthBar` child, and `queue_free()`s the enemy at 0 — no loot drop yet, same "structure in place, pools empty" state `LootTable` started in. Visual is Fresh Blood (`#A72C31`, one of the palette's Horror/Danger accents) so it reads as hostile against everything else's muted tones. Its health bar uses `lock_upright = true` (see the shared `HealthBar` component under Train Health) since enemies spin quickly while chasing — an attached, rotating bar would be unreadable.

Chase speed also scales with distance: `90 + character_distance_from_origin * 0.018`, deliberately uncapped — the world is infinite, so nothing about the threat curve should top out. Early on, at 90, enemies can't catch a moving player at all (walk speed is 200); the crossover point where they start outrunning you is meant to be pushed back by future train/player upgrades (not built yet), not by a ceiling on the enemies themselves. Same "character distance, not train" rule as the spawner.

**Spawning (`enemy_spawner.gd`):**
Two independent timers, both driven from `world.gd`'s `_process` alongside the other manager `update()` calls:
- **Trickle** — spawns 1 enemy at a time. Interval starts at 14s and linearly shrinks as distance grows, down to a 3s floor (~2km in).
- **Wave** — spawns 8 enemies at once. Interval starts at 100s, floors at 25s (~4km in).

Both intervals use the same `max(MIN, BASE - distance * SCALE)` shape — frequency only increases with distance travelled, group *size* is currently fixed. Spawn points are picked on a 300–550px ring around the character, rejected and retried up to 10 times if they land too close to the rail or inside a POI — reusing `rail_generator.get_min_distance_to_rail()` and `location_manager.is_blocked()`, the same query methods `chunk_manager.gd` already relies on. A 40-enemy active cap and a 2200px despawn-radius sweep (checked every `update()`) keep node count flat if the player just stands still, the same sliding-window cleanup shape as chunks/stations/locations.

**Why "distance" means the character, not the train:** every distance-based scaling value in this system — spawn frequency here, chase speed below — is computed from the *character's* straight-line distance from the world origin (`character.global_position.length()`), never `train.progress`. Early on this used `train.progress`, which let a player park the train and wander on foot indefinitely without difficulty ever rising, since the train's own progress stays put while stationary. Enemies deliberately scale off whatever the character (their chase target) is doing instead.

**Why the spawn ring is this close:** the world is dark — only the train's `PointLight2D`s illuminate anything, and the character carries no light of its own (see Darkness, below). A spawn distance chosen against the camera frustum (as in a normally-lit game) puts enemies well outside any light the player could actually see them in. 300–550px keeps them close enough to plausibly enter the train's light or be noticed on approach, at the cost of less "off-screen" surprise than a fully-lit game would allow.

**Why not seeded like the rest of the world:**
Chunk/station/location content is deterministic so revisiting an area looks the same every time. Enemies are transient combat entities, not persistent world geometry, so the spawner deliberately uses a plain, non-deterministic `RandomNumberGenerator` — the one intentional exception to the project's determinism rule.

**Melee attack (`character.gd`):**
The `"attack"` input action (left mouse button + `F`) is registered in code in `character._ready()` via `InputMap.add_action()`/`action_add_event()`, rather than hand-written into `project.godot`'s serialized `[input]` block — there's no editor session in this workflow to validate that resource syntax against, and code is just as easy to read and change. On press (only while `ON_FOOT`, gated the same way board/interact input already is), it damages every member of the `"enemy"` group within `attack_range` **and** within a `attack_angle_degrees`-wide cone centered on facing direction (`Vector2.RIGHT.rotated(rotation)`, checked via `Vector2.angle_to()`) — a swing/thrust, not an omnidirectional pulse.

**Weapon seam:** there's no weapon system yet, but the attack stats aren't hardcoded consts used directly — `character.gd` has an `equipped_weapon_type` (`WeaponType.UNARMED/MELEE/RANGED`) and mutable `attack_range`/`attack_damage`/`attack_cooldown_duration`/`attack_angle_degrees` vars, defaulted from `FIST_RANGE`/`FIST_DAMAGE`/`FIST_COOLDOWN`/`FIST_ANGLE_DEGREES` (55px / 8 / 0.45s / 150°). A future "equip weapon" action is meant to just overwrite those vars and call `_update_range_indicator()` again — nothing else in the attack/indicator code should need to change.

**Reach indicator:** a translucent red `AttackRangeIndicator` `Polygon2D` — a filled pie-slice built by `_build_cone_polygon(attack_range, attack_angle_degrees)`, matching the actual hit-check shape rather than a plain circle — is only visible while `ON_FOOT` and `equipped_weapon_type != WeaponType.RANGED` — a ranged weapon wouldn't have a fixed melee reach worth advertising. Being a child of `Character`, it inherits the character's rotation automatically (apex at local origin, arc centered on local `+X`/"forward"), so it always points the same way the cone check does without any extra rotation math. It's rebuilt/re-shown from `_update_range_indicator()`, called once in `_ready()` and again in `_board()`/`_unboard()` to track the ON_FOOT-only visibility rule.

**Player HP:**
`character.health` (max 100) takes enemy contact damage via `take_damage(amount)` — the same duck-typed method name `Enemy` calls on whatever target it's given, so neither script needs to know the other's class. At 0 HP, `_respawn()` resets HP to max and repositions the character beside the train, reusing the same perpendicular-offset placement `_unboard()` already computes. This is a soft "defeat" only — no game-over screen or penalty yet.

---

### World (`scripts/world/world.gd`, `scenes/world/World.tscn`)

**What it does:**
Root manager. On `_ready`, wires all systems together (including `enemy_spawner.setup()`). Each frame: advances the rail generator, updates chunk streaming, updates station/location streaming, updates the enemy spawner, and refreshes the HUD (speed, distance, action prompt, station name, and the character's health).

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

Five `Label` nodes inside a `CanvasLayer` (layer 1):
- **SpeedLabel** — bottom-center, current train speed in px/s
- **DistanceLabel** — bottom-center below speed, distance traveled in meters
- **ActionLabel** — middle-right, context-sensitive prompt from `character.get_action_prompt()`
- **StationLabel** — top-left, nearby station name, blank when none is close
- **HealthLabel** — top-left below StationLabel, `character.health`/`character.MAX_HEALTH` as plain text (the train's own health is shown separately, in-world, via the `HealthBar` floating above it — see Train Health)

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
| Fresh Blood | `#A72C31` | Enemy visual |

Health/status bars (train car, enemies) deliberately use hand-picked, more-saturated green/amber/red rather than a palette accent — see Train Health for why.

**Rule:** Never use a saturated palette accent (e.g. Lantern Orange `#E58024`) as a `PointLight2D` colour tint. In ADD blend mode it suppresses entire colour channels, washing out every surface. Candle is the correct light tint — it is warm but close enough to white that all surface colours read correctly.

---

## Configuration

- **Resolution:** 1920×1080 default, resizable. Stretch mode `canvas_items` + `expand` scales to any aspect ratio.
- **Background clear color:** `Color(0, 0, 0, 1)` — pure black, matches the darkness system.

---

## Planned Next Systems

### Loot Items
All five `LootTable.POOLS` pools now have real entries — `"rock"` (Stone/Coal/Gold) plus `"town"`/`"graveyard"`/`"gas_station"`/`"scrap_yard"`, each an 18-item `UNIVERSAL_POOL` merged with 5 POI-specific items (see `documentation/ItemList.md`). Still open: no item-type enum/icons (see Item Definitions below), and several items (Cinder Distillate, Spark Cell, Welding Torch Head, Whetstone, etc.) are designed against systems — fuel, `TrainCar` repair, weapon sharpening — that don't exist yet, so they currently behave like any other inert inventory stack.

### Rock Breaking / Pickaxe Gate
Rocks are breakable bare-handed right now — there's no tool/equip system yet, so nothing gates the interaction behind a future pickaxe item the way the concept implies it should. Once weapons/tools are equippable (see the `equipped_weapon_type` seam on `Character`), `Interactable`/`chunk_manager.gd` will need an actual requirement check. Also: broken rocks aren't remembered — chunk content regenerates identically from its seed every time a chunk reloads, so a mined rock reappears once you leave and come back. Solving that needs some form of persistent per-chunk state, which doesn't exist anywhere yet.

### Hotbar "Use" Actions
The hotbar can select a slot (number keys 1–8) but nothing happens on use — no item has an effect defined yet. Needs an item-effect dispatch once item types exist.

### Item Definitions
Items now carry `{name, quantity, value}` — still no icons, no item-type enum, no stacking limits per type. `value` isn't consumed anywhere yet (no trading/economy system exists), it's just plumbed through end-to-end for when one does. Worth introducing a small `ItemDef` resource/dictionary once more item fields pile up, rather than continuing to pass around bare dictionaries.

### Enemy Loot & Difficulty Scaling
Enemies currently drop nothing on death (`LootTable` has no `"enemy"` pool yet). Spawn frequency and chase speed scale with character distance (both uncapped, since the world is infinite), but HP, contact damage, and wave size are still flat regardless of distance.

### Train/Player Upgrades
Nothing upgradable exists yet — `Train.MAX_SPEED`, `Character.MAX_HEALTH`, `TrainCar.MAX_HEALTH`, etc. are all fixed constants. Since enemy speed has no ceiling, the intended long-term balance is that staying ahead of the escalating threat comes from upgrading these stats (a system from CLAUDE.md's "Long-Term Direction"), not from the danger itself topping out. No upgrade system, currency, or UI for it exists yet.

### Train Repair / Multi-Car
A `TrainCar` with 0 HP permanently disables the train (no acceleration, coasts to a stop) with no way to recover — there's no repair mechanic yet, and today's single-car train is the only way to move at all, so this is a real soft-lock risk, not just a cosmetic gap. Worth prioritizing once repair (or a second car acting as a spare) exists. Multiple train cars themselves also aren't implemented — `TrainCar` was built as a standalone component specifically so adding them later doesn't require revisiting the health system itself.

---

## Design Principles Applied

- **One script, one responsibility.** Rail generation, train movement, character logic, chunk streaming, and world management are all separate scripts.
- **Placeholder assets are swappable.** Every entity has a named `Visual` child node. No script references visual internals.
- **Build combat/resource systems incrementally, ahead of what unlocks them.** Melee combat, enemies, and breakable rocks now exist even though the systems that gate/extend them (a weapon-equip system, a pickaxe requirement, upgrades) don't yet — each was built with an explicit seam for that later work (`equipped_weapon_type` on `Character`, the rock interaction noted as "not gated yet") rather than waiting to build everything at once. Biomes, trading, and save/meta-progression genuinely don't exist yet.
- **Infinite world without memory growth.** Rail path, background chunks, stations, POI locations, and now enemies all use sliding window or radius-based cleanup. Memory stays stable indefinitely.
- **Deterministic world generation, with one deliberate exception.** Chunk content is seeded by grid coordinate; location content is seeded by slot index; both reproduce identically without stored state. Enemies are the one exception — they're transient combat entities, not persistent geometry, so `enemy_spawner.gd` uses a plain non-deterministic RNG on purpose.
- **No-overlap procedural placement.** `_try_place()` in the location manager uses AABB checks with retry to prevent elements from overlapping within a location. The chunk manager additionally clears a radius around every active POI so trees and rocks never appear inside them.
- **World systems share query interfaces, not data.** The rail generator and location manager expose read-only query methods (`get_min_distance_to_rail`, `is_blocked`) rather than exposing internal arrays. Other systems stay decoupled — enemies and combat damage follow the same rule via duck-typed `take_damage()` methods and the `"enemy"`/`"interactable"` groups.
- **Reusable components over one-off code.** `HealthBar` is written once and shared by `TrainCar` and `Enemy`; `TrainCar` itself is built as a standalone per-instance component specifically so future multi-car support won't need to revisit the health system.
