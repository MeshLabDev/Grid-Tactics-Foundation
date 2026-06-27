class_name TacticsController
extends Node

## TacticsController — the plug-and-play brain of Grid Tactics Lite.
##
## Wires a [TacticsGrid] to a set of [TacticsUnit]s: click a unit to select it
## and show its movement range, click a highlighted cell to move there, click it
## again (or empty space) to deselect. Everything is emitted as a signal so your
## game can react without touching this script.
##
## Waypoint routing: hold Shift and click reachable cells to drop turn points —
## the unit will route through them (total length stays within its move range).
## A normal click finishes the move; right-click undoes the last waypoint (or
## deselects if there are none).
##
## Minimal setup (code):
## [codeblock]
## var ctrl := TacticsController.new()
## add_child(ctrl)
## ctrl.setup(my_grid)
## ctrl.register_unit(my_unit)   # for each unit
## [/codeblock]

signal unit_selected(unit: TacticsUnit)
signal unit_deselected(unit: TacticsUnit)
signal move_started(unit: TacticsUnit, path: Array[Vector2i])
signal move_finished(unit: TacticsUnit, to_cell: Vector2i)

## Optional: assign a TacticsGrid here in the inspector instead of calling setup().
@export var grid_path: NodePath
## If true, auto-register every TacticsUnit found under the grid on ready, so a
## fully no-code editor setup (grid + unit children + this controller) just works.
@export var auto_register_units: bool = true
## Only units on this team respond to clicks. Change it to swap whose turn it is.
@export var active_team: int = 0
## Show a live path preview from the selected unit to the hovered cell.
@export var preview_path_on_hover: bool = true

var grid: TacticsGrid
var units: Array[TacticsUnit] = []
var selected: TacticsUnit = null

var _waypoints: Array[Vector2i] = []  # committed turn points for the selected unit
var _busy: bool = false               # true while a move animation is playing

func _ready() -> void:
	if grid == null and not grid_path.is_empty():
		setup(get_node(grid_path))
	if grid and auto_register_units:
		for u: TacticsUnit in _find_units(grid):
			register_unit(u)

## Recursively collect every TacticsUnit under [param root].
func _find_units(root: Node) -> Array[TacticsUnit]:
	var found: Array[TacticsUnit] = []
	for child: Node in root.get_children():
		if child is TacticsUnit:
			found.append(child)
		found.append_array(_find_units(child))
	return found

## Connect this controller to a grid. Safe to call once after both exist.
func setup(target_grid: TacticsGrid) -> void:
	grid = target_grid
	if not grid.cell_clicked.is_connected(_on_cell_clicked):
		grid.cell_clicked.connect(_on_cell_clicked)
	if not grid.cell_hovered.is_connected(_on_cell_hovered):
		grid.cell_hovered.connect(_on_cell_hovered)
	if not grid.cancel_requested.is_connected(_on_cancel):
		grid.cancel_requested.connect(_on_cancel)

## Register a unit so the controller manages its selection, range, and occupancy.
func register_unit(unit: TacticsUnit) -> void:
	if unit in units:
		return
	units.append(unit)
	unit.grid = grid
	unit.refit()
	grid.set_occupant(unit.cell, unit)

## Remove a unit (e.g. on death) and free its cell.
func unregister_unit(unit: TacticsUnit) -> void:
	units.erase(unit)
	if grid.get_occupant(unit.cell) == unit:
		grid.set_occupant(unit.cell, null)
	if selected == unit:
		_deselect()

# ── Input handling ────────────────────────────────────────────────────────────
func _on_cell_clicked(cell: Vector2i, shift: bool) -> void:
	if _busy:
		return
	var clicked_unit := grid.get_occupant(cell) as TacticsUnit

	if selected == null:
		if clicked_unit and clicked_unit.data and clicked_unit.data.team == active_team:
			_select(clicked_unit)
		return

	# Shift+click drops a waypoint instead of moving.
	if shift:
		_try_add_waypoint(cell)
		return

	if clicked_unit == selected and _waypoints.is_empty():
		_deselect()
	elif clicked_unit and clicked_unit.data and clicked_unit.data.team == active_team:
		_select(clicked_unit)  # switch selection
	elif grid.is_walkable(cell, selected):
		var full := _route_through(cell)
		if full.size() > 1 and full.size() - 1 <= selected.data.move_range:
			_do_move(selected, full)
		else:
			_deselect()
	else:
		_deselect()

func _on_cancel() -> void:
	if _busy or selected == null:
		return
	if not _waypoints.is_empty():
		_waypoints.pop_back()  # undo last waypoint
		_refresh_highlights()
	else:
		_deselect()

func _on_cell_hovered(cell: Vector2i) -> void:
	if _busy or selected == null or not preview_path_on_hover:
		return
	if grid._move_cells.has(cell):
		grid.set_path_highlight(_route_through(cell))
	else:
		grid.set_path_highlight(_committed_path())

# ── Selection / movement ──────────────────────────────────────────────────────
func _select(unit: TacticsUnit) -> void:
	if selected and selected != unit:
		selected.set_selected(false)
	selected = unit
	unit.set_selected(true)
	_waypoints.clear()
	_refresh_highlights()
	unit_selected.emit(unit)

func _deselect() -> void:
	var was := selected
	if selected:
		selected.set_selected(false)
	selected = null
	_waypoints.clear()
	grid.clear_highlights()
	if was:
		unit_deselected.emit(was)

func _do_move(unit: TacticsUnit, path: Array[Vector2i]) -> void:
	_busy = true
	unit.set_selected(false)
	grid.set_occupant(unit.cell, null)
	grid.clear_highlights()
	_waypoints.clear()
	move_started.emit(unit, path)
	unit.move_along(path)
	await unit.move_finished
	grid.set_occupant(unit.cell, unit)
	_busy = false
	selected = null
	unit_deselected.emit(unit)
	move_finished.emit(unit, unit.cell)

# ── Waypoint routing ──────────────────────────────────────────────────────────
## The fixed points the route must pass through: the unit's cell, then waypoints.
func _route_points() -> Array[Vector2i]:
	var pts: Array[Vector2i] = [selected.cell]
	pts.append_array(_waypoints)
	return pts

## Stitch A* paths through a list of points into one cell list (no duplicates).
## Returns [] if any leg is unreachable.
func _stitch(points: Array[Vector2i]) -> Array[Vector2i]:
	var full: Array[Vector2i] = []
	for i: int in range(points.size() - 1):
		var seg := grid.find_path(points[i], points[i + 1], selected)
		if seg.is_empty():
			return [] as Array[Vector2i]
		if i > 0:
			seg = seg.slice(1)  # drop the shared junction cell
		full.append_array(seg)
	return full

func _committed_path() -> Array[Vector2i]:
	return _stitch(_route_points())

func _committed_steps() -> int:
	return maxi(0, _committed_path().size() - 1)

## Full route from the unit through every committed waypoint and on to [param end].
func _route_through(end_cell: Vector2i) -> Array[Vector2i]:
	var pts := _route_points()
	pts.append(end_cell)
	return _stitch(pts)

func _try_add_waypoint(cell: Vector2i) -> void:
	var last: Vector2i = _route_points()[-1]
	if cell == last:
		return
	var remaining := selected.data.move_range - _committed_steps()
	if remaining <= 0:
		return
	if not grid.get_reachable_cells(last, remaining, selected).has(cell):
		return  # not reachable within the remaining move budget
	_waypoints.append(cell)
	_refresh_highlights()

## Re-paint range (from the last route point, within remaining budget), the
## committed path, and the waypoint markers.
func _refresh_highlights() -> void:
	var last: Vector2i = _route_points()[-1]
	var remaining := maxi(0, selected.data.move_range - _committed_steps())
	grid.set_move_highlight(grid.get_reachable_cells(last, remaining, selected))
	grid.set_path_highlight(_committed_path())
	grid.set_waypoints(_waypoints)
