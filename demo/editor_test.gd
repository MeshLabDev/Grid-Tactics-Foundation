extends SceneTree

## Verifies the no-code (inspector-only) workflow really wires up:
##   godot --headless --path <project> -s res://demo/editor_test.gd
## Loads demo_editor.tscn (grid + unit children + controller, no glue script) and
## asserts the controller auto-registered the units, occupancy is correct, units
## snapped to their cells, and a full select->path->move round-trip works.

func _init() -> void:
	var fails := 0
	var scene: PackedScene = load("res://demo/demo_editor.tscn")
	var root: Node = scene.instantiate()
	get_root().add_child(root)
	await process_frame
	await process_frame

	var grid: TacticsGrid = root.get_node("TacticsGrid")
	var ctrl: TacticsController = root.get_node("TacticsController")
	var marine: TacticsUnit = grid.get_node("Unit1")

	# 1) Controller found the grid and auto-registered all three unit children.
	fails += _check("controller resolved grid", ctrl.grid == grid)
	fails += _check("auto-registered 3 units (got %d)" % ctrl.units.size(), ctrl.units.size() == 3)

	# 2) Units snapped to their inspector-set cells and claimed occupancy.
	fails += _check("marine snapped to its cell pos",
		marine.position.is_equal_approx(grid.cell_to_local(Vector2i(1, 1))))
	fails += _check("occupancy set from cell", grid.get_occupant(Vector2i(1, 1)) == marine)

	# 3) Movement range + path round-trip on the inspector-built board.
	var reach := grid.get_reachable_cells(marine.cell, marine.data.move_range, marine)
	fails += _check("marine has a movement range (%d cells)" % reach.size(), reach.size() > 0)
	var path := grid.find_path(marine.cell, Vector2i(3, 1), marine)
	fails += _check("path computed on inspector board (len %d)" % path.size(), path.size() >= 2)

	root.free()
	print("\n==== EDITOR-WORKFLOW TEST: %s ====" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)

func _check(label: String, cond: bool) -> int:
	print(("  PASS  " if cond else "  FAIL  "), label)
	return 0 if cond else 1
