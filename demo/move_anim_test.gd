extends SceneTree

## Regression guard for the "rubber-band / teleport then move" bug: a unit must
## animate FROM its start, never snap to the destination first.
##   godot --headless --path <project> -s res://demo/move_anim_test.gd

var _done := false

func _init() -> void:
	var fails := 0
	var root: Node = load("res://demo/demo_editor.tscn").instantiate()
	get_root().add_child(root)
	await process_frame
	await process_frame

	var grid: TacticsGrid = root.get_node("TacticsGrid")
	var marine: TacticsUnit = grid.get_node("Unit1")
	var start_pos := marine.position
	var dest_cell := Vector2i(marine.cell.x + 3, marine.cell.y)
	var dest_pos := grid.cell_to_local(dest_cell)
	var path := grid.find_path(marine.cell, dest_cell, marine)

	marine.move_finished.connect(func() -> void: _done = true)
	marine.move_along(path)

	# After one frame the unit should be NEAR the start, NOT teleported to the end.
	await process_frame
	var d_start := marine.position.distance_to(start_pos)
	var d_dest := marine.position.distance_to(dest_pos)
	fails += _check("does not teleport to destination first (d_start=%.0f < d_dest=%.0f)" % [d_start, d_dest],
		d_start < d_dest and d_start < grid.cell_size * 0.5)

	var t := 0.0
	while not _done and t < 3.0:
		await process_frame
		t += get_root().get_process_delta_time()

	fails += _check("arrives at destination centre", marine.position.is_equal_approx(dest_pos))
	fails += _check("cell updated to destination", marine.cell == dest_cell)

	root.free()
	print("\n==== MOVE-ANIM TEST: %s ====" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)

func _check(label: String, cond: bool) -> int:
	print(("  PASS  " if cond else "  FAIL  "), label)
	return 0 if cond else 1
