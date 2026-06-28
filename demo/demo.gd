extends Node2D

## Grid Tactics Lite - demo.
## Builds a grid, a few walls, two teams of placeholder units, a camera, and an
## on-screen guide entirely in code. Shows how little wiring the addon needs.
##
## Controls: click a blue unit -> its move range lights up -> click a lit cell to
## move. Press SPACE to toggle which team you control. Press R to reset.

const GRID_SIZE := Vector2i(14, 10)
const CELL_SIZE := 72

var grid: TacticsGrid
var controller: TacticsController
var _status: Label

func _ready() -> void:
	_build_grid()
	_build_controller()
	_spawn_units()
	_build_camera()
	_build_ui()

func _build_grid() -> void:
	grid = TacticsGrid.new()
	grid.grid_size = GRID_SIZE
	grid.cell_size = CELL_SIZE
	add_child(grid)
	# A few walls to make pathfinding visible.
	for c: Vector2i in [
		Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4), Vector2i(6, 5),
		Vector2i(7, 5), Vector2i(8, 5), Vector2i(9, 7), Vector2i(9, 8),
		Vector2i(3, 7), Vector2i(4, 7),
	]:
		grid.set_blocked(c, true)

func _build_controller() -> void:
	controller = TacticsController.new()
	add_child(controller)
	controller.setup(grid)
	controller.move_finished.connect(_on_move_finished)
	controller.unit_selected.connect(func(u: TacticsUnit) -> void: _set_status("Selected %s - click a highlighted cell to move." % u.data.display_name))
	controller.unit_deselected.connect(func(_u: TacticsUnit) -> void: _refresh_status())

func _spawn_units() -> void:
	var blue: TacticsUnitData = load("res://demo/units/unit.tres")
	var red: TacticsUnitData = load("res://demo/units/enemy.tres")
	for c: Vector2i in [Vector2i(1, 2), Vector2i(1, 4), Vector2i(2, 6)]:
		_spawn(blue, c)
	for c: Vector2i in [Vector2i(12, 3), Vector2i(12, 6), Vector2i(11, 8)]:
		_spawn(red, c)

func _spawn(data: TacticsUnitData, cell: Vector2i) -> void:
	var unit := TacticsUnit.new()
	unit.grid = grid
	unit.data = data
	unit.cell = cell
	grid.add_child(unit)
	unit.position = grid.cell_to_local(cell)
	controller.register_unit(unit)

func _build_camera() -> void:
	var cam := Camera2D.new()
	cam.position = Vector2(GRID_SIZE) * CELL_SIZE * 0.5
	add_child(cam)
	cam.make_current()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "  Grid Tactics Lite - demo  "
	vbox.add_child(title)
	_status = Label.new()
	vbox.add_child(_status)
	_refresh_status()

func _refresh_status() -> void:
	var team_name := "BLUE" if controller.active_team == 0 else "RED"
	_set_status("  Hot-seat: controlling %s. Click a unit -> click a lit cell. Shift+click = waypoint - right-click = undo - [SPACE] swap side - [R] reset  " % team_name)

func _set_status(text: String) -> void:
	if _status:
		_status.text = text

func _on_move_finished(unit: TacticsUnit, to_cell: Vector2i) -> void:
	_set_status("  %s moved to %s.  " % [unit.data.display_name, to_cell])

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_SPACE:
			controller.active_team = 1 - controller.active_team
			_refresh_status()
		elif key.keycode == KEY_R:
			get_tree().reload_current_scene()
