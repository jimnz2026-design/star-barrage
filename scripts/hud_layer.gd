extends Node2D
## The top and bottom HUD bars (sf77), drawn on their own layer and redrawn only when something
## they show changes (hull, score, weapons, sector, XP, skills), instead of every frame: they
## cost about as much to build as a boss's whole drawing did. The game draws them
## (draw_hud_layer) and asks for a redraw when their values change.
var game: Node2D

func _draw() -> void:
	if game != null: game.draw_hud_layer(self)
