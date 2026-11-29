extends Node3D
## Guns carried on foot: the arsenal (`GUNS`), the gun in the player's hand, drawing and
## holstering, aiming, the trigger and reloading. One node, `world.foot`. The rounds themselves
## are weapons.gd's (a Mount on the player, team 0; ballistics under the same id in its WEAPONS
## table), so they stop with a spark on anything solid and only ever damage what combat.gd lists
## as a target: the street machines of strays.gd. The city, its traffic and its people are never hit.
##
## What is owned and which gun is carried are `Game.guns` (saved); buying and choosing happen on
## the phone's ARMS app through `Game.buy_gun` / `Game.hold_gun`. All guns are invented designs
## with invented names.
##
## GUNS: id -> label, maker (invented), price (cr; 0 is free), blurb, mag (rounds), reload (s),
## two_hands, zoom (camera fov while aiming, degrees).

const GUNS := {
	"wren": {"label": "WREN 9", "maker": "OSSEL & DRAY", "price": 0, "blurb": "Courier-issue sidearm. Light, honest, slow.",
		"mag": 12, "reload": 1.1, "two_hands": false, "zoom": 55.0},
	"moth": {"label": "MOTH", "maker": "TALLOW FORGE", "price": 450, "blurb": "Machine pistol. Fast and loose.",
		"mag": 30, "reload": 1.6, "two_hands": false, "zoom": 55.0},
	"bellows": {"label": "BELLOWS", "maker": "KILN STREET", "price": 700, "blurb": "Scattergun. Seven pellets, short reach.",
		"mag": 5, "reload": 2.3, "two_hands": true, "zoom": 58.0},
	"lantern": {"label": "LANTERN", "maker": "OSSEL & DRAY", "price": 900, "blurb": "Carbine. Steady out to the next block.",
		"mag": 20, "reload": 1.9, "two_hands": true, "zoom": 45.0},
	"needle": {"label": "NEEDLE", "maker": "VANTA RAIL", "price": 1600, "blurb": "Rail rifle. One round, one machine.",
		"mag": 4, "reload": 2.6, "two_hands": true, "zoom": 28.0},
}
const ORDER := ["wren", "moth", "bellows", "lantern", "needle"]   # shop and cycling order

var w                 # the world
var drawn := false    # the carried gun is out


func setup(world) -> void:
	w = world


## HUD line while a gun is out ("WREN 9  12/12"), else "".
func hint() -> String:
	return ""
