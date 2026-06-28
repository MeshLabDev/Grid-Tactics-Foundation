extends SceneTree

## Exercises the real click->select->move signal path (the interactive loop), which
## the pure-logic selftest doesn't cover. Simulates clicks by emitting the grid's
## cell_clicked signal, then awaits the controller's move animation to finish.
##   godot --headless --path <project> -s res://demo/interaction_test.gd

var _moved := false
var _moved_unit: TacticsUnit = null
var _moved_to: Vector2i

func _init() -> void:
	var fails := 0
	var root: Node = load("res://demo/demo_editor.tscn").instantiate()
	get_root().add_child(root)
	await process_frame
	await process_frame

	var grid: TacticsGrid = root.get_node("TacticsGrid")
	var ctrl: TacticsController = root.get_node("TacticsController")
	var marine: TacticsUnit = grid.get_node("Unit1")
	ctrl.move_finished.connect(func(u: TacticsUnit, c: Vector2i) -> void:
		_moved = true; _moved_unit = u; _moved_to = c)

	var start := marine.cell

	# 1) Click the marine -> it should select and show a movement range.
	grid.cell_clicked.emit(marine.cell, false)
	await process_frame
	fails += _check("clicking a unit selects it", ctrl.selected == marine)
	fails += _check("selection shows a move range", grid._move_cells.size() > 0)

	# 2) Click a reachable cell -> it should move there.
	var target := Vector2i(start.x + 2, start.y)  # two cells right, open ground
	fails += _check("target is in range", grid._move_cells.has(target))
	grid.cell_clicked.emit(target, false)

	# Wait for the move animation (with a safety timeout).
	var t := 0.0
	while not _moved and t < 3.0:
		await process_frame
		t += get_root().get_process_delta_time()

	fails += _check("move_finished fired", _moved)
	fails += _check("unit ended on target cell", marine.cell == target)
	fails += _check("occupancy followed the unit",
		grid.get_occupant(target) == marine and grid.get_occupant(start) == null)
	fails += _check("deselected after move", ctrl.selected == null)

	root.free()
	print("\n==== INTERACTION TEST: %s ====" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)

func _check(label: String, cond: bool) -> int:
	print(("  PASS  " if cond else "  FAIL  "), label)
	return 0 if cond else 1
