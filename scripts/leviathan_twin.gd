extends Node2D
## Ambush partner. Its lane follows its own rig and it has no vulnerable plates.
const Rig = preload("res://scripts/leviathan_rig.gd")
var leviathan: RefCounted
var core_flash := 0.0

func _draw() -> void:
	if leviathan != null: Rig.draw(self, leviathan, 0.0)
