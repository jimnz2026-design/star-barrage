extends "res://scripts/hulls/hull.gd"
## (sf148) Standard hull: its colours are its rows in ship_art.gd (PAINTS, ARSENAL); here, what it carries
## that looks its own.
func setup() -> void:
	# Its family (hull.gd motif), the shapes its skills take (skills/motif_art.gd) and its ARMORY
	# shield: a dome of hexagonal panels (shield_art.gd).
	motif = "hex"
