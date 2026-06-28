@tool
class_name TacticsUnitData
extends Resource

## TacticsUnitData - a data-driven unit definition.
##
## Create these as .tres files in the editor (right-click -> New Resource ->
## TacticsUnitData). Assign your own [member sprite] and pick how it should be
## sized on the grid. No code changes needed to add a new unit type.

## How a unit's sprite is sized relative to the grid's cell size.
enum SpriteFit {
	FIT_CELL,  ## Auto-scale the sprite so it fills [member cell_fill] of one cell. Drop in any resolution.
	NATIVE,    ## Use the sprite's own pixel size (scale 1:1). Best with pre-sized art.
	CUSTOM,    ## Use [member custom_scale] verbatim.
}

@export var display_name: String = "Unit"

@export_group("Team")
## Units of the same team are allies. The controller only moves its active team.
@export var team: int = 0
## Used to tint the placeholder marker and the selection ring.
@export var team_color: Color = Color(0.30, 0.60, 1.0)

@export_group("Stats")
## How many orthogonal cells this unit may move per activation.
@export_range(0, 20, 1) var move_range: int = 4

@export_group("Appearance")
## Your art. Leave empty to use a generated colored placeholder marker.
@export var sprite: Texture2D
## Controls how [member sprite] is sized on the grid. See [enum SpriteFit].
@export var sprite_fit: SpriteFit = SpriteFit.FIT_CELL
## For FIT_CELL: fraction of the cell the sprite should occupy (0.85 = small margin).
@export_range(0.1, 1.0, 0.01) var cell_fill: float = 0.85
## For CUSTOM: the exact scale applied to the sprite.
@export var custom_scale: Vector2 = Vector2.ONE
## Nudge the sprite within its cell (pixels), e.g. to lift a tall sprite's feet.
@export var sprite_offset: Vector2 = Vector2.ZERO
