@tool
class_name TacticsGrid
extends Node2D

## TacticsGrid — the logical + visual grid at the heart of Grid Tactics Lite.
##
## Owns the square grid, A* pathfinding, movement-range flood-fill, and the
## highlight rendering. It is decoupled from units and game rules: it only knows
## about cells, walls, and "occupants" (any object you register on a cell).
##
## Drop it in as a Node2D, set [member grid_size] and [member cell_size] in the
## inspector, and it draws a live preview right in the editor.

## Emitted when the player left-clicks any in-bounds cell (runtime only).
## [param shift] is true when Shift was held — used for waypoint routing.
signal cell_clicked(cell: Vector2i, shift: bool)
## Emitted when the mouse hovers a new in-bounds cell (runtime only).
signal cell_hovered(cell: Vector2i)
## Emitted on right-click — a request to cancel/undo the current action.
signal cancel_requested()

@export_group("Dimensions")
## Number of cells, in columns (x) and rows (y).
@export var grid_size: Vector2i = Vector2i(12, 10):
	set(value):
		grid_size = Vector2i(maxi(1, value.x), maxi(1, value.y))
		_rebuild()
		queue_redraw()
## Size of a single cell in pixels. Units fit themselves to this automatically.
@export var cell_size: int = 72:
	set(value):
		cell_size = maxi(8, value)
		_rebuild()
		queue_redraw()

@export_group("Appearance")
@export var show_grid_lines: bool = true:
	set(value):
		show_grid_lines = value
		queue_redraw()
@export var background_color: Color = Color(0.12, 0.14, 0.18, 1.0):
	set(value):
		background_color = value
		queue_redraw()
@export var checker_color: Color = Color(0.15, 0.17, 0.22, 1.0):
	set(value):
		checker_color = value
		queue_redraw()
@export var wall_color: Color = Color(0.30, 0.20, 0.22, 1.0):
	set(value):
		wall_color = value
		queue_redraw()
@export var grid_line_color: Color = Color(1, 1, 1, 0.08):
	set(value):
		grid_line_color = value
		queue_redraw()
@export var move_highlight_color: Color = Color(0.30, 0.60, 1.0, 0.20):
	set(value):
		move_highlight_color = value
		queue_redraw()
@export var move_highlight_border_color: Color = Color(0.52, 0.80, 1.0, 0.85):
	set(value):
		move_highlight_border_color = value
		queue_redraw()
@export var path_highlight_color: Color = Color(1.0, 0.83, 0.32, 0.95):
	set(value):
		path_highlight_color = value
		queue_redraw()

# ── State ─────────────────────────────────────────────────────────────────────
var _astar: AStarGrid2D = AStarGrid2D.new()
var _blocked: Dictionary = {}     # Vector2i -> true (walls)
var _occupied: Dictionary = {}    # Vector2i -> Object (units, props, ...)
var _move_cells: Dictionary = {}  # Vector2i -> true (range highlight)
var _path_cells: Array[Vector2i] = []
var _waypoint_cells: Array[Vector2i] = []
var _hovered: Vector2i = Vector2i(-1, -1)

func _ready() -> void:
	_rebuild()

# ── Build / sync ──────────────────────────────────────────────────────────────
func _rebuild() -> void:
	_astar.region = Rect2i(Vector2i.ZERO, grid_size)
	_astar.cell_size = Vector2(cell_size, cell_size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.update()
	# update() clears solids, so re-apply walls.
	for c: Vector2i in _blocked:
		if is_inside(c):
			_astar.set_point_solid(c, true)

# ── Coordinate conversion ─────────────────────────────────────────────────────
## Cell -> the local position of that cell's CENTER (units are children of the grid).
func cell_to_local(cell: Vector2i) -> Vector2:
	return Vector2(cell) * float(cell_size) + Vector2(cell_size, cell_size) * 0.5

## A local position -> the cell containing it.
func local_to_cell(local_pos: Vector2) -> Vector2i:
	return Vector2i(floori(local_pos.x / cell_size), floori(local_pos.y / cell_size))

## A global position -> the cell containing it.
func global_to_cell(global_pos: Vector2) -> Vector2i:
	return local_to_cell(to_local(global_pos))

func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size.x and cell.y < grid_size.y

# ── Walls ─────────────────────────────────────────────────────────────────────
func set_blocked(cell: Vector2i, blocked: bool = true) -> void:
	if blocked:
		_blocked[cell] = true
	else:
		_blocked.erase(cell)
	if is_inside(cell):
		_astar.set_point_solid(cell, blocked)
	queue_redraw()

func is_blocked(cell: Vector2i) -> bool:
	return _blocked.has(cell)

# ── Occupancy (units, destructibles, anything) ────────────────────────────────
func set_occupant(cell: Vector2i, who: Object) -> void:
	if who == null:
		_occupied.erase(cell)
	else:
		_occupied[cell] = who

func get_occupant(cell: Vector2i) -> Object:
	return _occupied.get(cell, null)

## A cell is walkable if it's in bounds, not a wall, and not occupied by anyone
## other than [param mover] (so a unit never blocks itself).
func is_walkable(cell: Vector2i, mover: Object = null) -> bool:
	if not is_inside(cell):
		return false
	if _blocked.has(cell):
		return false
	var occ: Object = _occupied.get(cell, null)
	return occ == null or occ == mover

# ── Queries ───────────────────────────────────────────────────────────────────
## All cells reachable from [param origin] within [param max_steps] orthogonal
## steps, accounting for walls and other occupants. Excludes the origin itself.
func get_reachable_cells(origin: Vector2i, max_steps: int, mover: Object = null) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var dist: Dictionary = {origin: 0}
	var frontier: Array[Vector2i] = [origin]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_front()
		var d: int = dist[cell]
		if d >= max_steps:
			continue
		for n: Vector2i in _orthogonal(cell):
			if dist.has(n):
				continue
			if not is_walkable(n, mover):
				continue
			dist[n] = d + 1
			frontier.push_back(n)
			result.append(n)
	return result

## Shortest orthogonal path from -> to as a list of cells (includes both ends).
## Other occupants block the path; [param mover] and [param to] never block.
## Returns [] if no path exists.
func find_path(from: Vector2i, to: Vector2i, mover: Object = null) -> Array[Vector2i]:
	if not is_inside(from) or not is_inside(to):
		return []
	# Temporarily treat occupants as solid so paths route around them.
	var temp_solid: Array[Vector2i] = []
	for cell: Vector2i in _occupied:
		var occ: Object = _occupied[cell]
		if occ == mover or cell == to or cell == from:
			continue
		if not _astar.is_point_solid(cell):
			_astar.set_point_solid(cell, true)
			temp_solid.append(cell)
	var path: Array[Vector2i] = _astar.get_id_path(from, to)
	for cell: Vector2i in temp_solid:
		_astar.set_point_solid(cell, false)
	return path

func _orthogonal(cell: Vector2i) -> Array[Vector2i]:
	return [
		cell + Vector2i.RIGHT,
		cell + Vector2i.LEFT,
		cell + Vector2i.DOWN,
		cell + Vector2i.UP,
	]

# ── Highlights ────────────────────────────────────────────────────────────────
func set_move_highlight(cells: Array[Vector2i]) -> void:
	_move_cells.clear()
	for c: Vector2i in cells:
		_move_cells[c] = true
	queue_redraw()

func set_path_highlight(cells: Array[Vector2i]) -> void:
	_path_cells = cells.duplicate()  # own our copy; callers often reuse/clear theirs
	queue_redraw()

## Mark committed waypoint cells (drawn as small diamonds along the route).
func set_waypoints(cells: Array[Vector2i]) -> void:
	_waypoint_cells = cells.duplicate()
	queue_redraw()

func clear_highlights() -> void:
	_move_cells.clear()
	_path_cells.clear()
	_waypoint_cells.clear()
	queue_redraw()

# ── Input ─────────────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := global_to_cell(get_global_mouse_position())
			if is_inside(cell):
				cell_clicked.emit(cell, mb.shift_pressed)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel_requested.emit()
	elif event is InputEventMouseMotion:
		var cell := global_to_cell(get_global_mouse_position())
		if cell != _hovered and is_inside(cell):
			_hovered = cell
			cell_hovered.emit(cell)

# ── Rendering ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	# Cell backgrounds (checkerboard + walls).
	for x: int in grid_size.x:
		for y: int in grid_size.y:
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(cell) * cell_size, Vector2(cell_size, cell_size))
			var col := background_color
			if (x + y) % 2 == 1:
				col = checker_color
			if _blocked.has(cell):
				col = wall_color
			draw_rect(rect, col, true)

	# Movement range — inset tiles with a crisp border (reads cleaner than a flat flood).
	var inset := cell_size * 0.10
	var tile := Vector2(cell_size - inset * 2.0, cell_size - inset * 2.0)
	var border_w := maxf(1.5, cell_size * 0.025)
	for cell: Vector2i in _move_cells:
		var origin := Vector2(cell) * cell_size + Vector2(inset, inset)
		draw_rect(Rect2(origin, tile), move_highlight_color, true)
		draw_rect(Rect2(origin, tile), move_highlight_border_color, false, border_w)

	# Path — a ribbon through cell centres with an arrowhead + target ring.
	if _path_cells.size() >= 2:
		var pts := PackedVector2Array()
		for cell: Vector2i in _path_cells:
			pts.append(cell_to_local(cell))
		draw_polyline(pts, path_highlight_color, maxf(3.0, cell_size * 0.13), true)
		var dest: Vector2 = pts[pts.size() - 1]
		draw_arc(dest, cell_size * 0.30, 0.0, TAU, 28, Color(path_highlight_color, 0.55), maxf(1.5, cell_size * 0.03), true)
		_draw_arrowhead(pts[pts.size() - 2], dest, cell_size * 0.34)

	# Waypoint markers — small diamonds where the player dropped a turn point.
	var r := cell_size * 0.14
	for cell: Vector2i in _waypoint_cells:
		var c := cell_to_local(cell)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0),
		]), path_highlight_color)

	# Grid lines.
	if show_grid_lines:
		var w := grid_size.x * cell_size
		var h := grid_size.y * cell_size
		for x: int in grid_size.x + 1:
			draw_line(Vector2(x * cell_size, 0), Vector2(x * cell_size, h), grid_line_color)
		for y: int in grid_size.y + 1:
			draw_line(Vector2(0, y * cell_size), Vector2(w, y * cell_size), grid_line_color)

## Draw a filled triangle arrowhead at [param to], pointing away from [param from].
func _draw_arrowhead(from: Vector2, to: Vector2, size: float) -> void:
	var dir := (to - from)
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var tip := to + dir * (size * 0.25)
	var back := to - dir * (size * 0.55)
	draw_colored_polygon(PackedVector2Array([
		tip,
		back + perp * (size * 0.5),
		back - perp * (size * 0.5),
	]), path_highlight_color)
