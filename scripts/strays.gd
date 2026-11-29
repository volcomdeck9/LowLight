extends Node3D
## Street-level machines for the guns carried on foot (foot.gd) to shoot, and the pest-control
## contract that pays for clearing them. One node, `world.strays`.
##
## `list` holds the live machines. combat.gd adds each one to the weapons' target list, so every
## entry must be a Node3D in the tree with `radius` (m), `alive`, `velocity` and
## `take_hit(damage, at, how, mount)`.

var w                     # the world
var list: Array = []      # live machines


func setup(world) -> void:
	w = world


## HUD line for an accepted pest-control contract, else "".
func hint(_player: Node3D) -> String:
	return ""
