extends Node2D

## Renders a frame sequence of the WAYPOINT workflow for a marketing GIF:
## select -> drop waypoint 1 -> drop waypoint 2 -> move along the multi-leg route.
## Run WINDOWED:  Godot_v4.6.2 --path <project> res://tools/gif_capture.tscn
## Frames land in res://marketing/frames/ ; assemble with ffmpeg afterwards.

const W := 1280
const H := 720
const CELL := 84
const GSIZE := Vector2i(12, 8)

var grid: TacticsGrid
var hero: TacticsUnit
var _idx := 0

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(W, H))
	RenderingServer.set_default_clear_color(Color(0.07, 0.08, 0.10))
	var d := DirAccess.open("res://")
	if not d.dir_exists("marketing"):
		d.make_dir("marketing")
	if d.dir_exists("marketing/frames"):
		var old := DirAccess.open("res://marketing/frames")
		for f in old.get_files():
			old.remove(f)
	else:
		d.make_dir("marketing/frames")

	_build()
	await get_tree().process_frame
	await _drive()
	get_tree().quit()

func _build() -> void:
	grid = TacticsGrid.new()
	grid.grid_size = GSIZE
	grid.cell_size = CELL
	grid.background_color = Color(0.135, 0.145, 0.175)
	grid.checker_color = Color(0.165, 0.175, 0.205)
	grid.wall_color = Color(0.34, 0.22, 0.24)
	grid.grid_line_color = Color(1, 1, 1, 0.06)
	grid.move_highlight_color = Color(0.30, 0.62, 1.0, 0.20)
	grid.move_highlight_border_color = Color(0.55, 0.82, 1.0, 0.90)
	grid.path_highlight_color = Color(1.0, 0.83, 0.32, 0.95)
	add_child(grid)
	for c in [Vector2i(5, 4), Vector2i(6, 4), Vector2i(8, 5)]:
		grid.set_blocked(c, true)

	hero = _spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 6), 16)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(10, 1))
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(10, 6))

	var cam := Camera2D.new()
	cam.position = Vector2(GSIZE) * CELL * 0.5
	add_child(cam)
	cam.make_current()

func _spawn(color: Color, cell: Vector2i, move_range: int = 5) -> TacticsUnit:
	var data := TacticsUnitData.new()
	data.team_color = color
	data.move_range = move_range
	var u := TacticsUnit.new()
	u.grid = grid
	u.data = data
	u.cell = cell
	grid.add_child(u)
	u.position = grid.cell_to_local(cell)
	grid.set_occupant(cell, u)
	return u

func _grab() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://marketing/frames/f%03d.png" % _idx)
	_idx += 1

func _hold(frames: int) -> void:
	for _n in frames:
		await get_tree().process_frame
		await _grab()

# Stitch A* legs through a list of points into one path (drop shared junctions).
func _stitch(points: Array[Vector2i]) -> Array[Vector2i]:
	var full: Array[Vector2i] = []
	for i in range(points.size() - 1):
		var seg := grid.find_path(points[i], points[i + 1], hero)
		if i > 0:
			seg = seg.slice(1)
		full.append_array(seg)
	return full

func _drive() -> void:
	var wp1 := Vector2i(2, 2)
	var wp2 := Vector2i(7, 2)
	var dest := Vector2i(7, 5)

	# 1) Selected — full movement range.
	hero.set_selected(true)
	grid.set_move_highlight(grid.get_reachable_cells(hero.cell, hero.data.move_range, hero))
	await _hold(10)

	# 2) Drop waypoint 1 — range now measured from it; path preview to it.
	grid.set_waypoints([wp1] as Array[Vector2i])
	grid.set_path_highlight(_stitch([hero.cell, wp1]))
	var used1 := _stitch([hero.cell, wp1]).size() - 1
	grid.set_move_highlight(grid.get_reachable_cells(wp1, hero.data.move_range - used1, hero))
	await _hold(12)

	# 3) Drop waypoint 2 — route bends through both.
	grid.set_waypoints([wp1, wp2] as Array[Vector2i])
	grid.set_path_highlight(_stitch([hero.cell, wp1, wp2]))
	var used2 := _stitch([hero.cell, wp1, wp2]).size() - 1
	grid.set_move_highlight(grid.get_reachable_cells(wp2, hero.data.move_range - used2, hero))
	await _hold(12)

	# 4) Confirm the move — walk the full multi-leg route deterministically.
	var full := _stitch([hero.cell, wp1, wp2, dest])
	grid.set_move_highlight([] as Array[Vector2i])
	grid.set_path_highlight(full)
	var pts: Array[Vector2] = []
	for c: Vector2i in full:
		pts.append(grid.cell_to_local(c))
	const STEP := 16.0
	var seg := 0
	hero.position = pts[0]
	while seg < pts.size() - 1:
		var a := pts[seg]
		var b := pts[seg + 1]
		var seg_dir := b - a
		var travelled := (hero.position - a).length() + STEP
		if travelled >= seg_dir.length():
			hero.position = b
			seg += 1
		else:
			hero.position = a + seg_dir.normalized() * travelled
		await get_tree().process_frame
		await _grab()

	# 5) Settle.
	grid.clear_highlights()
	hero.set_selected(false)
	await _hold(6)
