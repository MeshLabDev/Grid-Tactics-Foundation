# Changelog

## 1.0.0 — 2026-06-27

Initial release.

- Square grid with A* pathfinding and Dijkstra movement-range flood-fill.
- Data-driven units (`TacticsUnitData`): drop in your own sprite at any size
  (`FIT_CELL` / `NATIVE` / `CUSTOM`), placeholder marker when none is set.
- Click-to-select, click-to-move with smooth tweened movement.
- **Shift-click waypoint routing** — route through points within the move budget;
  right-click undoes the last waypoint.
- No-code editor workflow *and* a clean code API; everything signal-based and decoupled.
- Inset tile highlights + a path ribbon with arrowhead and destination ring.
- Hot-seat demo (switch the controllable team with SPACE).
- Headless test suites: grid math, editor wiring, interaction loop, move animation, waypoints.
