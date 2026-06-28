# Grid Tactics Lite

A **plug-and-play grid tactics core for Godot 4** — square grid, A\* pathfinding,
movement-range highlighting, click-to-move, and **Shift-click waypoint routing**.
Units are **data-driven**: drop in your own sprite, pick a size, done. No C#, no
dependencies, MIT-licensed.

Built and tested on **Godot 4.6**. Ships with headless tests you can run yourself:
`godot --headless --path . -s res://demo/selftest.gd` (also `editor_test.gd`,
`interaction_test.gd`) — grid math, the no-code wiring, and the full
click→select→move loop are all asserted.

> This is the free **Lite** core. It gives you a clean, readable foundation you can
> build a Fire Emblem-like or an XCOM-like on top of. See
> [What the full version adds](#-grid-tactics-full) at the bottom.

![grid](icon.svg)

---

## 60-second quickstart

1. Copy the `addons/grid_tactics_lite/` folder into your project.
2. (Optional) Enable **Grid Tactics Lite** under *Project → Project Settings → Plugins*.
   The classes work even if you don't — `class_name` registers them globally.
3. Open `demo/demo.tscn` and press **Play**. Click a blue unit, then a highlighted
   cell to move it. Press **SPACE** to switch teams, **R** to reset.

That demo is built entirely in code in [`demo/demo.gd`](demo/demo.gd) — read it; it's
the whole integration in ~80 lines.

### Controls (the built-in TacticsController)

| Input | Action |
|---|---|
| Click a unit | Select it; its movement range lights up |
| Click a lit cell | Move there (shortest path) |
| **Shift + click** a lit cell | Drop a **waypoint** — route through it (within move range) |
| Right-click | Undo the last waypoint (or deselect) |
| Click the unit / empty space | Deselect |

The demo is **hot-seat**: press **SPACE** to switch which team you control
(`active_team`). Enemy AI and turn order are *not* in Lite — see
[the full version](#-grid-tactics-full).

---

## The three pieces

| Class | What it is | You use it by… |
|---|---|---|
| `TacticsGrid` | A `Node2D`: the grid, pathfinding, highlights. Draws a **live preview in the editor**. | Adding it to a scene, setting `grid_size` + `cell_size`. |
| `TacticsUnitData` | A `Resource`: one unit definition (team, move range, sprite, **size**). | Creating `.tres` files — no code per unit. |
| `TacticsUnit` | A `Node2D`: one piece on the board, driven by `TacticsUnitData`. | Spawning it and handing it to the controller. |
| `TacticsController` | A `Node`: the click-to-select-and-move brain. Emits signals. | Calling `setup(grid)` then `register_unit(u)`. |

### Minimal wiring (code)

```gdscript
var grid := TacticsGrid.new()
grid.grid_size = Vector2i(12, 10)
grid.cell_size = 64
add_child(grid)

var ctrl := TacticsController.new()
add_child(ctrl)
ctrl.setup(grid)

var unit := TacticsUnit.new()
unit.grid = grid
unit.data = load("res://units/my_unit.tres")
unit.cell = Vector2i(2, 3)
grid.add_child(unit)
unit.position = grid.cell_to_local(unit.cell)
ctrl.register_unit(unit)
```

### No-code setup (editor only)

You can build a whole board without writing a line — see
[`demo/demo_editor.tscn`](demo/demo_editor.tscn):

1. Add a `TacticsGrid` node; set `grid_size` + `cell_size`.
2. Add `TacticsUnit` nodes **as children of the grid**. Assign each one a **Data**
   resource and a starting **Cell** in the inspector — the unit snaps to that cell.
3. Add a `TacticsController` node; set its **Grid Path** to the grid. With
   **Auto Register Units** on (default), it finds and wires every unit under the grid.

Press Play and it works.

---

## Using your own sprites — and any size

`TacticsUnitData` is where your art lives. Set the **Sprite** field to any
`Texture2D`, then choose how it's sized with **Sprite Fit**:

| Sprite Fit | Behaviour | Use when |
|---|---|---|
| `FIT_CELL` *(default)* | Auto-scales the sprite to **`cell_fill` × cell size**. Drop in 16×16 or 512×512 art — it just fits. | You want art to follow the grid size automatically. |
| `NATIVE` | Uses the sprite's own pixel size (scale 1:1). | Your art is already authored at the right size. |
| `CUSTOM` | Uses the exact `custom_scale` you set. | You want precise manual control. |

Extra knobs: `cell_fill` (how much of the cell the sprite occupies in `FIT_CELL`,
e.g. `0.85` leaves a small margin) and `sprite_offset` (nudge in pixels — handy to
lift a tall character so its feet sit on the tile).

Change `cell_size` on the grid and call `unit.refit()` (the controller does this on
register) and every `FIT_CELL` unit rescales to match. **One number controls the
whole board's scale.** No sprite is assigned in the demo, so units fall back to a
team-colored placeholder marker — your prototype is playable before you have art.

---

## API reference (the parts you'll touch)

### TacticsGrid
- `grid_size: Vector2i`, `cell_size: int` — exported, live-editable.
- `cell_to_local(cell) -> Vector2` / `local_to_cell(pos)` / `global_to_cell(pos)` — conversions.
- `set_blocked(cell, blocked)` / `is_blocked(cell)` — walls.
- `set_occupant(cell, who)` / `get_occupant(cell)` / `is_walkable(cell, mover)` — occupancy.
- `get_reachable_cells(origin, max_steps, mover) -> Array[Vector2i]` — movement flood-fill.
- `find_path(from, to, mover) -> Array[Vector2i]` — A\* path (routes around occupants).
- `set_move_highlight(cells)` / `set_path_highlight(cells)` / `clear_highlights()`.
- **Signals:** `cell_clicked(cell)`, `cell_hovered(cell)`.

### TacticsController
- `setup(grid)`, `register_unit(unit)`, `unregister_unit(unit)`.
- `active_team: int` — only this team responds to clicks (set it to control turns).
- **Signals:** `unit_selected(unit)`, `unit_deselected(unit)`, `move_started(unit, path)`, `move_finished(unit, to_cell)`.

### TacticsUnit
- `data: TacticsUnitData`, `cell: Vector2i`, `move_speed: float`.
- `move_along(path)`, `refit()`, `set_selected(bool)`.
- **Signal:** `move_finished`.

---

## What's intentionally **not** here

Lite is a clean movement core, kept small on purpose. It does **not** include:
attacks/combat resolution, action points, turn-order management, cover/line-of-sight,
abilities, enemy AI, or hex grids. That keeps the code easy to read and adapt.

## ⭐ Grid Tactics Full

The full framework builds on this exact core and adds the hard parts:

- **Two turn systems** — initiative order (Fire Emblem-style) *and* team-phase with action points (XCOM-style).
- **Combat** — data-driven actions (move/attack/ability), hit chance, damage, cover & flanking modifiers (overridable hooks).
- **Line-of-sight & cover** — half/full cover, flanking, overwatch.
- **Enemy AI** — pluggable; ships a utility-based AI and a simple "advance & attack" AI.
- **Hex support**, more demos, and a full *"build your first battle in 15 minutes"* guide.

*Lite is genuinely useful on its own. Full is for when you're shipping a tactics game.*

---

## License

MIT — see [`addons/grid_tactics_lite/LICENSE.txt`](addons/grid_tactics_lite/LICENSE.txt).
Your own art/units remain yours. The placeholder marker is generated in code (no
third-party assets ship with this addon).

## AI Use

This asset was created by MeshLabDev with the help of an AI coding assistant (Anthropic
Claude). The product design and feature set were human-directed, and all code and
documentation were reviewed, tested, and debugged by the developer before release. No
AI-generated art, audio, 3D models, or other media are included; all screenshots and demo
media are genuine in-engine captures.
