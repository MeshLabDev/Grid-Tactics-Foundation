extends SceneTree

## Headless behaviour test. Run with:
##   godot --headless --path <project> -s res://demo/selftest.gd
## Verifies grid queries, walls, occupancy-aware pathfinding, and range flood-fill.

func _init() -> void:
	var fails := 0
	var grid := TacticsGrid.new()
	grid.grid_size = Vector2i(8, 8)
	grid.cell_size = 64
	grid._rebuild()

	# 1) Coordinate round-trip.
	var c := Vector2i(3, 5)
	fails += _check("cell_to_local/local_to_cell round-trip",
		grid.local_to_cell(grid.cell_to_local(c)) == c)

	# 2) Reachable count on an open grid: range 2 from center = 12 cells (diamond, excl. origin).
	var reach := grid.get_reachable_cells(Vector2i(4, 4), 2)
	fails += _check("reachable range-2 open = 12 (got %d)" % reach.size(), reach.size() == 12)

	# 3) Walls block movement range.
	for w: Vector2i in [Vector2i(4, 3), Vector2i(3, 4), Vector2i(5, 4), Vector2i(4, 5)]:
		grid.set_blocked(w, true)
	var boxed := grid.get_reachable_cells(Vector2i(4, 4), 3)
	fails += _check("fully-walled unit has 0 reachable (got %d)" % boxed.size(), boxed.size() == 0)
	for w: Vector2i in [Vector2i(4, 3), Vector2i(3, 4), Vector2i(5, 4), Vector2i(4, 5)]:
		grid.set_blocked(w, false)

	# 4) Path routes around a wall.
	grid.set_blocked(Vector2i(4, 3), true)
	var path := grid.find_path(Vector2i(4, 2), Vector2i(4, 4))
	var ok_path := path.size() >= 3 and not path.has(Vector2i(4, 3)) \
		and path[0] == Vector2i(4, 2) and path[-1] == Vector2i(4, 4)
	fails += _check("path routes around wall (len %d, avoids wall)" % path.size(), ok_path)
	grid.set_blocked(Vector2i(4, 3), false)

	# 5) Occupants block pathing but the mover doesn't block itself.
	var ally := RefCounted.new()
	grid.set_occupant(Vector2i(4, 3), ally)
	var around := grid.find_path(Vector2i(4, 2), Vector2i(4, 4))
	fails += _check("path routes around an occupant", not around.has(Vector2i(4, 3)) and around.size() >= 3)
	grid.set_occupant(Vector2i(4, 3), null)

	# 6) Out-of-bounds is not walkable.
	fails += _check("out-of-bounds not walkable", not grid.is_walkable(Vector2i(-1, 0)))

	grid.free()
	print("\n==== SELFTEST: %s ====" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)

func _check(label: String, cond: bool) -> int:
	print(("  PASS  " if cond else "  FAIL  "), label)
	return 0 if cond else 1
