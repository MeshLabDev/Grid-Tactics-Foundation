extends SceneTree

## Verifies Shift-click waypoint routing:
##   godot --headless --path <project> -s res://demo/waypoint_test.gd
## Drops two waypoints, confirms budget bookkeeping, then moves through them.

var _moved := false
var _move_path: Array[Vector2i] = []

func _init() -> void:
	var fails := 0
	var root: Node = load("res://demo/demo_editor.tscn").instantiate()
	get_root().add_child(root)
	await process_frame
	await process_frame

	var grid: TacticsGrid = root.get_node("TacticsGrid")
	var ctrl: TacticsController = root.get_node("TacticsController")
	var marine: TacticsUnit = grid.get_node("Unit1")  # at (1,1), move_range 4
	var start := marine.cell
	ctrl.move_started.connect(func(_u: TacticsUnit, p: Array[Vector2i]) -> void: _move_path = p)
	ctrl.move_finished.connect(func(_u: TacticsUnit, _c: Vector2i) -> void: _moved = true)

	# Select and record the full movement range.
	grid.cell_clicked.emit(start, false)
	await process_frame
	var full_range := grid._move_cells.size()

	# Shift-click a reachable waypoint two cells down.
	var wp := Vector2i(start.x, start.y + 2)
	grid.cell_clicked.emit(wp, true)  # shift
	await process_frame
	fails += _check("waypoint committed", ctrl._waypoints.size() == 1 and ctrl._waypoints[0] == wp)
	fails += _check("range shrank to remaining budget (%d -> %d)" % [full_range, grid._move_cells.size()],
		grid._move_cells.size() > 0 and grid._move_cells.size() < full_range)

	# Shift-click beyond the budget should be rejected (range 4, this needs 6).
	grid.cell_clicked.emit(Vector2i(start.x + 4, start.y + 2), true)
	await process_frame
	fails += _check("over-budget waypoint rejected", ctrl._waypoints.size() == 1)

	# Normal-click the final cell (2 more cells, total 4 = budget) -> move.
	var dest := Vector2i(wp.x + 2, wp.y)
	grid.cell_clicked.emit(dest, false)
	var t := 0.0
	while not _moved and t < 3.0:
		await process_frame
		t += get_root().get_process_delta_time()

	fails += _check("moved through the waypoint", _move_path.has(wp))
	fails += _check("path starts at origin, ends at dest",
		_move_path.size() >= 2 and _move_path[0] == start and _move_path[-1] == dest)
	fails += _check("route length within move budget", _move_path.size() - 1 <= marine.data.move_range)
	fails += _check("unit ended on destination", marine.cell == dest)

	root.free()
	print("\n==== WAYPOINT TEST: %s ====" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)

func _check(label: String, cond: bool) -> int:
	print(("  PASS  " if cond else "  FAIL  "), label)
	return 0 if cond else 1
