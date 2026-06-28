@tool
class_name TacticsUnit
extends Node2D

## TacticsUnit - a single piece on the board, driven by a [TacticsUnitData].
##
## If the data has a [member TacticsUnitData.sprite] it is shown and sized per
## the chosen [enum TacticsUnitData.SpriteFit]. Otherwise a colored placeholder
## marker is drawn so the demo and your prototyping work with zero art.

## Emitted once the move tween started by [method move_along] completes.
signal move_finished

## The unit definition. Reassigning re-applies the sprite/size live.
@export var data: TacticsUnitData:
	set(value):
		if data and data.changed.is_connected(_apply_data):
			data.changed.disconnect(_apply_data)
		data = value
		if data:
			data.changed.connect(_apply_data)
		_apply_data()

## Pixels travelled per second when moving along a path.
@export var move_speed: float = 360.0

## Logical cell this unit stands on. Settable in the inspector - the unit snaps
## to this cell automatically once it can find its grid (a TacticsGrid ancestor).
@export var cell: Vector2i = Vector2i.ZERO:
	set(value):
		cell = value
		_reposition()

var grid: TacticsGrid          # found automatically, or set by the controller
var _sprite: Sprite2D
var _selected: bool = false
var _animating: bool = false   # suppress cell-snap while a move tween is playing

func _ready() -> void:
	if grid == null:
		grid = _find_grid()
	_ensure_sprite()
	_apply_data()
	_reposition()

## Walk up the tree to the nearest TacticsGrid ancestor (units live under a grid).
func _find_grid() -> TacticsGrid:
	var n := get_parent()
	while n != null:
		if n is TacticsGrid:
			return n
		n = n.get_parent()
	return null

## Snap this node's position to the centre of its [member cell].
## No-op during a move tween, so updating [member cell] mid-move can't teleport us.
func _reposition() -> void:
	if grid and not _animating:
		position = grid.cell_to_local(cell)

func _ensure_sprite() -> void:
	if _sprite and is_instance_valid(_sprite):
		return
	_sprite = get_node_or_null("Sprite2D")
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite2D"
		add_child(_sprite)

func _apply_data() -> void:
	_ensure_sprite()
	if data == null:
		_sprite.texture = null
		queue_redraw()
		return
	_sprite.texture = data.sprite
	_sprite.position = data.sprite_offset
	if data.sprite:
		_sprite.scale = _compute_scale()
	queue_redraw()

func _compute_scale() -> Vector2:
	var cs: float = float(grid.cell_size) if grid else 72.0
	match data.sprite_fit:
		TacticsUnitData.SpriteFit.NATIVE:
			return Vector2.ONE
		TacticsUnitData.SpriteFit.CUSTOM:
			return data.custom_scale
		_:  # FIT_CELL
			var tex_size: Vector2 = data.sprite.get_size()
			if tex_size.x <= 0 or tex_size.y <= 0:
				return Vector2.ONE
			var target: float = cs * data.cell_fill
			var factor: float = target / maxf(tex_size.x, tex_size.y)
			return Vector2(factor, factor)

## Re-fit the sprite to the current cell size (call after changing grid cell_size).
func refit() -> void:
	_apply_data()

func set_selected(value: bool) -> void:
	_selected = value
	queue_redraw()

## Animate this unit smoothly along [param path] (a list of cells, start first).
## Emits [signal move_finished] when done. Updates [member cell] to the last cell.
func move_along(path: Array[Vector2i]) -> void:
	if grid == null or path.size() <= 1:
		if not path.is_empty():
			cell = path[-1]
		move_finished.emit()
		return
	_animating = true
	var tween := create_tween()
	var from := position
	for i: int in range(1, path.size()):
		var target := grid.cell_to_local(path[i])
		tween.tween_property(self, "position", target, from.distance_to(target) / move_speed)
		from = target
	cell = path[-1]  # logical cell updates now; the snap is suppressed while animating
	tween.finished.connect(func() -> void:
		_animating = false
		move_finished.emit())

func _draw() -> void:
	# Placeholder marker when there is no sprite art.
	var col := Color(0.6, 0.6, 0.6)
	if data:
		col = data.team_color
	var r := 28.0
	if grid:
		r = grid.cell_size * 0.32
	if data == null or data.sprite == null:
		draw_circle(Vector2.ZERO, r, col)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0, 0, 0, 0.55), 3.0, true)
	# Selection ring (always drawn, around sprite or marker).
	if _selected:
		draw_arc(Vector2.ZERO, r + 6.0, 0.0, TAU, 40, Color(1, 1, 1, 0.95), 3.0, true)
