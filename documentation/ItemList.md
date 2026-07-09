# Item List — Loot Pool Design

Design reference for filling in the empty pools in `scripts/loot/loot_table.gd`
(`"town"`, `"graveyard"`, `"gas_station"`, `"scrap_yard"`). **Not yet wired into
code** — this document proposes entries in the exact shape `LootTable.POOLS`
already expects, so they can be pasted in directly when the items are ready to
go live:

```gdscript
{"name": String, "weight": int, "min": int, "max": int, "value": int}
```

`weight` sets pull chance within its pool (`LootTable._weighted_pick`), `min`/
`max` is the quantity roll, `value` is the flat per-item worth for the
not-yet-built trading/economy system (see SUMMARY.md → Planned Next Systems).
Tier labels below (Common/Uncommon/Rare) aren't a data field — they're just a
reading aid derived from `weight`, the same spread the existing `"rock"` pool
uses (Stone common, Coal uncommon, Gold rare).

None of the systems these items hook into — a train fuel gauge, `TrainCar`
repair, player healing consumables, weapon sharpening/crafting — exist in code
yet. Each item below is designed to slot into one of those planned systems
(SUMMARY.md's Train Repair / Multi-Car and Train/Player Upgrades sections)
without needing new fields on the loot data itself; `value` and quantity
already carry enough information for a repair system to consume "X Twisted
Rail Plate = Y HP restored," for instance.

---

## Universal Pool

Mundane, setting-wide finds — not tied to any one POI's theme, so they're
meant to be layered into *every* pool (`town`, `graveyard`, `gas_station`,
`scrap_yard`, and even `rock`) rather than becoming a fifth `LootTable.POOLS`
key of their own. That keeps every container feeling like it could plausibly
hold "everyday debris" on top of its themed loot, the same way a real
abandoned building has both defining and generic contents.

| Item | Tier | Weight | Qty | Value | Flavor / Function |
|---|---|---|---|---|---|
| Rail Scrip | Common | 10 | 2–6 | 1 | Paper currency stamped by a rail authority nobody's heard from in years. Still spends fine wherever someone's still buying. Baseline currency for a future economy. |
| Rusted Nails | Common | 9 | 1–5 | 1 | Bent, salvaged, still holds wood together. Generic crafting/repair scrap. |
| Candle Stub | Common | 9 | 1–2 | 2 | A hand-light for the dark between the train's beams — a nod to Candle, the train's own light tint. |
| Tattered Cloth | Common | 8 | 1–3 | 1 | Torn from curtains, clothes, anything. Precursor material for bandages. |
| Iron Washer | Common | 8 | 1–4 | 1 | Small fastener, fits half the machinery left standing. |
| Bandage Roll | Common | 8 | 1–2 | 3 | Stained but sealed. Healing consumable — spends against `Character.health`. |
| Glass Shard | Common | 7 | 1–3 | 1 | Broken bottle or window pane, edge still sharp enough to matter. |
| Matchbook | Common | 7 | 1–2 | 2 | A few strikes left. Lights the things Candle Stubs can't reach fast enough. |
| Length of Rope | Uncommon | 6 | 1–2 | 3 | Frayed but load-bearing. General utility. |
| Empty Fuel Tin | Uncommon | 6 | 1–2 | 2 | Drained dry, but the seal still holds — worth refilling if the chance comes up. |
| Tarnished Coin | Uncommon | 5 | 1–3 | 4 | Pre-collapse currency, no rail authority stamp. Worthless to spend, valuable to sell. |
| Waterlogged Letter | Uncommon | 5 | 1 | 1 | Ink bled past reading. Pure flavor — every one found is someone's unfinished sentence. |
| Sewing Kit | Uncommon | 4 | 1 | 5 | Needle, thread, enough for a wound or a torn coat. |
| Whetstone | Rare | 3 | 1 | 7 | Wears down with use, sharpens whatever's swinging — hooks into `Character`'s melee stats once weapon upgrades exist. |
| Signal Flare | Rare | 3 | 1 | 9 | One good burn of light and smoke. Loud enough to be a bad idea most of the time. |
| Cracked Pocket Mirror | Rare | 2 | 1 | 6 | Reflection's a half-second slow. Nobody's checked why twice. |
| Bone Charm | Rare | 2 | 1 | 8 | Strung with wire, worn smooth by whoever carried it before. Feels like it's supposed to ward something off. |
| Strange Key | Rare | 1 | 1 | 12 | Fits no lock anyone's found yet. Kept anyway. |

---

## Abandoned Town — `"town"`

Domestic decay: kitchens, bedrooms, whatever people grabbed and didn't make it
out with. Leans personal and sad rather than dangerous — the graveyard and
scrap yard carry the sharper edges.

| Item | Tier | Weight | Qty | Value | Flavor / Function |
|---|---|---|---|---|---|
| Tinned Rations | Common | 9 | 1–3 | 2 | Dented can, label long gone, still sealed. Food-based healing consumable. |
| Faded Photograph | Uncommon | 7 | 1 | 2 | A family, a porch, a date on the back that doesn't match anything on the calendar anymore. |
| Pocket Watch | Uncommon | 4 | 1 | 9 | Stopped at the same time as everything else in this town. Sells well regardless. |
| Bloodstained Diary | Rare | 2 | 1 | 6 | The handwriting gets worse toward the last few pages. Lore-delivery item — hints at what actually happened here. |
| Wedding Ring | Rare | 1 | 1 | 20 | Never made it off the nightstand. The single most valuable town find. |

---

## Graveyard — `"graveyard"`

Funerary and occult-adjacent. Reads as the "unsettling" POI in the loot
spread — grave goods and things that feel like they shouldn't be disturbed.

| Item | Tier | Weight | Qty | Value | Flavor / Function |
|---|---|---|---|---|---|
| Bone Fragments | Common | 9 | 1–4 | 1 | Brittle, scattered, more of them than there should be near a marked grave. Crafting material. |
| Grave Dirt | Common | 8 | 1–3 | 1 | Turned recently, though nothing here should still need digging. Occult crafting reagent. |
| Mourning Veil | Uncommon | 6 | 1–2 | 3 | Black lace, still holds its shape. |
| Silver Locket | Uncommon | 3 | 1 | 10 | Tarnished, but real silver underneath — the metal that's supposed to matter against what's out past the train's light. |
| Cracked Headstone Shard | Rare | 1 | 1 | 16 | A chunk of stone bearing a name no station on the line keeps a record of. |

---

## Gas Station — `"gas_station"`

Fuel, road infrastructure, and the last commercial goods anyone stocked
before the roads stopped meaning anything. Directly hooks toward a future
train fuel system.

| Item | Tier | Weight | Qty | Value | Flavor / Function |
|---|---|---|---|---|---|
| Sump Oil | Common | 10 | 1–4 | 2 | Low-grade, dirty, burns anyway. Cheap engine fuel. |
| Jerky Twist | Common | 8 | 1–2 | 2 | Outlived the fridge it came from by a wide margin. Minor healing consumable. |
| Cinder Distillate | Uncommon | 7 | 1–2 | 6 | The good fuel — refined, burns clean, meant to be the premium tier of a future fuel gauge. |
| Spark Cell | Uncommon | 4 | 1 | 8 | Enough charge left to jump a stalled engine — one-shot emergency restart item. |
| Faded Road Atlas | Rare | 1 | 1 | 12 | Marks routes and stops that may or may not still be standing. Lore/map item — a hook toward future station discovery or fast travel. |

---

## Scrap Yard — `"scrap_yard"`

Repair materials and tools, scaled from "raw scrap" up to "the actual tool
needed to use it" — a deliberate ramp toward a future `TrainCar` repair
system.

| Item | Tier | Weight | Qty | Value | Flavor / Function |
|---|---|---|---|---|---|
| Twisted Rail Plate | Common | 10 | 1–3 | 2 | Sheet scrap, still rigid enough to patch a hull. Base repair material. |
| Rivet Bundle | Common | 8 | 1–4 | 1 | Fasteners enough to hold a patch job together. |
| Cracked Gear | Uncommon | 6 | 1–2 | 4 | Cannibalized off something bigger than a car engine. |
| Welding Torch Head | Rare | 2 | 1 | 10 | The actual tool required to fuse plate to hull — not consumable material, the thing that turns material into a repair. |
| Salvaged Axle | Rare | 1 | 1 | 18 | Heaviest single find in the yard, and the most valuable — a car-repair centerpiece item. |

---

## Design Notes

- **Rarity spread matches `rock`.** Every pool follows the same common/
  uncommon/rare weight banding the existing Stone/Coal/Gold entries
  established, so pulling from any POI type feels consistent.
- **Value scales with narrative weight, not just rarity.** A Wedding Ring
  (20) outvalues a Salvaged Axle (18) despite being "just" a town rare —
  sentimental/lore items are allowed to top the economy, not only mechanical
  ones.
- **Gas Station and Scrap Yard read as progression pools.** Their items scale
  from raw material → refined material → the tool that makes the material
  useful (Sump Oil → Cinder Distillate → Spark Cell; Twisted Rail Plate →
  Cracked Gear → Welding Torch Head), previewing fuel and repair systems
  before those systems exist.
- **Town and Graveyard read as flavor/lore pools.** Their rares (Bloodstained
  Diary, Cracked Headstone Shard) are intentionally light on stated mechanical
  function — they're meant to carry worldbuilding weight the way `LootTable`'s
  `value` field alone can't.
- **Universal items aren't a fifth `POOLS` key.** They're written to be
  merged into each existing pool's array (or rolled from a shared list
  alongside a POI's themed roll) rather than becoming their own `poi_type`,
  since nothing in `chunk_manager.gd`/`location_manager.gd` currently spawns a
  container with a `"universal"` type.
