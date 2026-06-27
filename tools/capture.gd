extends Node2D

## Marketing-shot generator for Grid Tactics Lite.
## Run WINDOWED (not --headless — headless can't render):
##   Godot_v4.6.2 --path <project> res://tools/capture.tscn
## Renders several PNGs into res://marketing/ then quits.

const W := 1600
const H := 900
const CELL := 84
const GSIZE := Vector2i(14, 9)

var grid: TacticsGrid
var cam: Camera2D
var overlay: CanvasLayer
var title_label: Label
var caption_label: Label
var _units: Array[TacticsUnit] = []

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(W, H))
	RenderingServer.set_default_clear_color(Color(0.07, 0.08, 0.10))
	_ensure_dir()
	_build_grid()
	_build_camera()
	_build_overlay()
	await get_tree().process_frame
	await _hero_shot()
	await _sizes_shot()
	await _core_shot()
	await _waypoint_shot()
	get_tree().quit()

func _ensure_dir() -> void:
	var d := DirAccess.open("res://")
	if d and not d.dir_exists("marketing"):
		d.make_dir("marketing")

func _build_grid() -> void:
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

func _build_camera() -> void:
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	_center_camera(true)

## Centre the grid in the frame. With a banner, nudge it into the area below it.
func _center_camera(banner: bool) -> void:
	var grid_center := Vector2(GSIZE) * CELL * 0.5
	cam.position = grid_center
	if banner:
		cam.position.y = grid_center.y - 66.0

func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	add_child(overlay)
	var bar := ColorRect.new()
	bar.color = Color(0.05, 0.06, 0.09, 0.82)
	bar.size = Vector2(W, 132)
	bar.position = Vector2(0, 0)
	bar.name = "Bar"
	overlay.add_child(bar)
	title_label = Label.new()
	title_label.position = Vector2(40, 24)
	title_label.add_theme_font_size_override("font_size", 54)
	title_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	overlay.add_child(title_label)
	caption_label = Label.new()
	caption_label.position = Vector2(42, 88)
	caption_label.add_theme_font_size_override("font_size", 26)
	caption_label.add_theme_color_override("font_color", Color(0.65, 0.80, 1.0))
	overlay.add_child(caption_label)

func _set_text(title: String, caption: String, show_bar: bool = true) -> void:
	title_label.text = title
	caption_label.text = caption
	overlay.get_node("Bar").visible = show_bar
	title_label.visible = show_bar
	caption_label.visible = show_bar

# ── Unit helpers ──────────────────────────────────────────────────────────────
func _clear() -> void:
	for u in _units:
		if is_instance_valid(u):
			grid.set_occupant(u.cell, null)
			u.free()
	_units.clear()
	for c in grid._blocked.keys():
		grid.set_blocked(c, false)
	grid.clear_highlights()

func _spawn(color: Color, cell: Vector2i, move_range: int, tex: Texture2D = null, fill: float = 0.82) -> TacticsUnit:
	var data := TacticsUnitData.new()
	data.team_color = color
	data.move_range = move_range
	data.sprite = tex
	data.cell_fill = fill
	var u := TacticsUnit.new()
	u.grid = grid
	u.data = data
	u.cell = cell
	grid.add_child(u)
	u.position = grid.cell_to_local(cell)
	grid.set_occupant(cell, u)
	_units.append(u)
	return u

func _wall(cells: Array) -> void:
	for c in cells:
		grid.set_blocked(c, true)

# Generate a simple "unit disc" texture at a given native resolution.
func _disc_tex(res: int, col: Color) -> ImageTexture:
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := res * 0.5
	var rad := res * 0.42
	var rim := maxf(2.0, res * 0.05)
	for y in res:
		for x in res:
			var d := Vector2(x - c + 0.5, y - c + 0.5).length()
			if d <= rad:
				img.set_pixel(x, y, col)
			elif d <= rad + rim:
				img.set_pixel(x, y, Color(0, 0, 0, 0.65))
	# little highlight
	var hr := res * 0.13
	for y in res:
		for x in res:
			if Vector2(x - c * 0.82, y - c * 0.7).length() <= hr:
				img.set_pixel(x, y, Color(1, 1, 1, 0.55))
	return ImageTexture.create_from_image(img)

func _save(fname: String) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "res://marketing/%s" % fname
	img.save_png(path)
	print("SAVED ", ProjectSettings.globalize_path(path))

# ── Shots ─────────────────────────────────────────────────────────────────────
func _hero_shot() -> void:
	_clear()
	_wall([Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3),
		Vector2i(4, 6), Vector2i(5, 6), Vector2i(10, 5), Vector2i(10, 6)])
	var hero := _spawn(Color(0.32, 0.62, 1.0), Vector2i(3, 4), 5)
	_spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 2), 4)
	_spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 6), 4)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(11, 3), 5)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(11, 6), 4)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(12, 1), 4)
	hero.set_selected(true)
	grid.set_move_highlight(grid.get_reachable_cells(hero.cell, hero.data.move_range, hero))
	grid.set_path_highlight(grid.find_path(hero.cell, Vector2i(6, 5), hero))
	_set_text("GRID TACTICS  ·  Lite", "A* pathfinding · movement range · click-to-move — for Godot 4")
	await _save("01_hero.png")

func _sizes_shot() -> void:
	_clear()
	_set_text("Drop in your own sprites — any size", "FIT_CELL auto-scales 48px or 256px art to the grid. One number scales the board.")
	var small := _disc_tex(48, Color(0.40, 0.80, 0.55))
	var big := _disc_tex(256, Color(0.90, 0.65, 0.30))
	# Same on-grid size despite very different source resolutions.
	_spawn(Color.WHITE, Vector2i(3, 4), 3, small, 0.82)
	_spawn(Color.WHITE, Vector2i(5, 4), 3, big, 0.82)
	# A larger-footprint sprite via higher cell_fill, and a placeholder marker.
	_spawn(Color.WHITE, Vector2i(7, 4), 3, big, 0.98)
	_spawn(Color(0.70, 0.55, 1.0), Vector2i(9, 4), 3)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(11, 4), 3)
	await _save("02_sprites_any_size.png")

func _waypoint_shot() -> void:
	_clear()
	_center_camera(true)
	_set_text("Shift-click to route your own way", "Drop waypoints; the unit paths through them, within its move range.")
	var hero := _spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 6), 14)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(11, 1), 5)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(11, 6), 5)
	hero.set_selected(true)
	var wp1 := Vector2i(2, 2)
	var wp2 := Vector2i(7, 2)
	var dest := Vector2i(7, 5)
	var full: Array[Vector2i] = grid.find_path(hero.cell, wp1, hero)
	var leg2 := grid.find_path(wp1, wp2, hero)
	if leg2.size() > 1:
		full.append_array(leg2.slice(1))
	var leg3 := grid.find_path(wp2, dest, hero)
	if leg3.size() > 1:
		full.append_array(leg3.slice(1))
	grid.set_move_highlight(grid.get_reachable_cells(dest, 2, hero))
	grid.set_path_highlight(full)
	grid.set_waypoints([Vector2i(wp1), Vector2i(wp2)] as Array[Vector2i])
	await _save("04_waypoints.png")

func _core_shot() -> void:
	_clear()
	_center_camera(false)
	_set_text("", "", false)
	_wall([Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4), Vector2i(6, 5),
		Vector2i(7, 5), Vector2i(8, 5), Vector2i(9, 7), Vector2i(3, 6), Vector2i(4, 6)])
	var u := _spawn(Color(0.32, 0.62, 1.0), Vector2i(2, 4), 6)
	_spawn(Color(1.0, 0.42, 0.36), Vector2i(11, 4), 5)
	u.set_selected(true)
	grid.set_move_highlight(grid.get_reachable_cells(u.cell, u.data.move_range, u))
	await _save("03_core_grid.png")
