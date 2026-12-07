extends RefCounted
## (sf148) Every hull's script (hulls/<id>.gd, each extending hull.gd), and the hull object the game
## draws with: of(equipment) (the game keeps it until the loadout's hull changes: game_base.gd
## hull_now). A hull without a script of its own gets hull.gd as it is (its colours from
## ship_art.gd, every look the default).
const Art = preload("res://scripts/ship_art.gd")
const Hull = preload("res://scripts/hulls/hull.gd")
const SCRIPTS := {
	"standard": preload("res://scripts/hulls/standard.gd"),
	"raptor": preload("res://scripts/hulls/raptor.gd"),
	"rocket": preload("res://scripts/hulls/rocket.gd"),
	"ark": preload("res://scripts/hulls/ark.gd"),
	"packrat": preload("res://scripts/hulls/packrat.gd"),
	"saucer": preload("res://scripts/hulls/saucer.gd"),
	"shark": preload("res://scripts/hulls/shark.gd"),
	"hive": preload("res://scripts/hulls/hive.gd"),
	"koi": preload("res://scripts/hulls/koi.gd"),
	"squid": preload("res://scripts/hulls/squid.gd"),
	"whale": preload("res://scripts/hulls/whale.gd"),
	"seraph": preload("res://scripts/hulls/seraph.gd"),
	"reaper": preload("res://scripts/hulls/reaper.gd"),
	"wyrm": preload("res://scripts/hulls/wyrm.gd"),
}
## The hull a loadout flies.
static func of(equipment: Dictionary) -> RefCounted:
	var id := String(equipment.get("hull", "standard"))
	var script: GDScript = SCRIPTS.get(id, Hull)
	return script.new(id, Art.paint_key(equipment))
