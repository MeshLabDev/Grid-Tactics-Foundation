extends Node2D

## Renders a 1920x1080 "featured carousel" banner: a rich board showing the
## standout (waypoint routing) + movement range, with a title/tagline strip.
## Run WINDOWED:  Godot_v4.6.2 --path <project> res://tools/featured.tscn

const W := 1920
const H := 1080
const CELL := 108
const GSIZE := Vector2i(16, 9)

var grid: TacticsGrid

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(W, H))
	# Render 1:1 (the project uses canvas_items stretch, which would zoom/offset us).
	var root := get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	RenderingServer.set_default_clear_color(Color(0.06, 0.07, 0.09))
	var d := DirAccess.open("res://")
	if not d.dir_exists("marketing"):
		d.make_dir("marketing")
	_build()
	await get_tree().process_frame
	await _shot()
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
	for c in [Vector2i(7, 5), Vector2i(8, 5), Vector2i(12, 6), Vector2i(12, 7), Vector2i(6, 7)]:
		grid.set_blocked(c, true)

	var hero := _spawn(Color(0.32, 0.62, 1.0), Vector2i(3, 5), 6)
	_spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 3))
	_spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 7))
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(14, 2))
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(14, 6))
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(13, 8))
	hero.set_selected(true)

	grid.set_move_highlight(grid.get_reachable_cells(hero.cell, hero.data.move_range, hero))
	var wp1 := Vector2i(3, 2)
	var wp2 := Vector2i(10, 2)
	var dest := Vector2i(10, 5)
	var full: Array[Vector2i] = grid.find_path(hero.cell, wp1, hero)
	var l2 := grid.find_path(wp1, wp2, hero)
	if l2.size() > 1:
		full.append_array(l2.slice(1))
	var l3 := grid.find_path(wp2, dest, hero)
	if l3.size() > 1:
		full.append_array(l3.slice(1))
	grid.set_path_highlight(full)
	grid.set_waypoints([wp1, wp2] as Array[Vector2i])

	var cam := Camera2D.new()
	cam.position = Vector2(GSIZE) * CELL * 0.5
	cam.position.y -= 64  # lift the board so the title strip has clear space
	add_child(cam)
	cam.make_current()

	# Title / tagline strip
	var layer := CanvasLayer.new()
	add_child(layer)
	var scrim := ColorRect.new()
	scrim.color = Color(0.04, 0.05, 0.07, 0.80)
	scrim.size = Vector2(W, 196)
	scrim.position = Vector2(0, H - 196)
	layer.add_child(scrim)
	var accent := ColorRect.new()
	accent.color = Color(1.0, 0.83, 0.32, 0.9)
	accent.size = Vector2(W, 4)
	accent.position = Vector2(0, H - 196)
	layer.add_child(accent)
	var title := Label.new()
	title.text = "GRID TACTICS LITE"
	title.position = Vector2(60, H - 168)
	title.add_theme_font_size_override("font_size", 82)
	title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	layer.add_child(title)
	var tag := Label.new()
	tag.text = "Turn-based grid framework for Godot 4    ·    A* pathfinding    ·    waypoint routing    ·    bring your own sprites"
	tag.position = Vector2(64, H - 64)
	tag.add_theme_font_size_override("font_size", 33)
	tag.add_theme_color_override("font_color", Color(0.64, 0.81, 1.0))
	layer.add_child(tag)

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

func _shot() -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://marketing/featured.png")
	print("SAVED featured.png")
