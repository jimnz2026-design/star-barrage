extends SceneTree
const P = preload("res://scripts/progression.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
 if ok: print("PASS: " + message)
 else:
  failures += 1
  push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func run_checks() -> void:
 var p = P.new()
 p.path = "user://gear-progression-%d.cfg" % Time.get_ticks_usec()
 check(not p.buy_gear("ark") and not p.buy_gear("unknown") and not p.buy_gear("heavy"), "Unaffordable, unknown and retired equipment rejected")
 check(not p.equip_gear("ark"), "Unowned equipment cannot be fitted")
 p.award(2000)
 # (sf131) Looks are earned (unlocks.gd), never bought with shards: granted here.
 check(not p.buy_gear("ark") and p.credits == 2000, "Shards cannot buy a look")
 p.gear_owned.append("ark")
 check(p.equip_gear("ark") and p.max_hull() == 5 and p.move_speed() == 340, "A hull design is looks only (sf107/sf108): same HP and speed")
 for w in range(1,19): p.mark_cleared(w)
 p.mark_cleared(0)
 p.mark_cleared(19)
 p.world = 18
 p.save_profile()
 var restored = P.new()
 restored.path = p.path
 restored.load_profile()
 check(restored.credits == 2000 and restored.equipment.hull == "ark", "Equipment and wallet survive reload")
 check(restored.cleared.size() == 18 and restored.world == 18, "All eighteen completed worlds survive reload")
 var legacy := ConfigFile.new()
 legacy.set_value("pilot","credits",500)
 legacy.set_value("pilot","owned",["kestrel","wren","seraph"])
 legacy.set_value("pilot","ship","wren")
 legacy.set_value("upgrades","hull",999)
 legacy.set_value("upgrades","speed","invalid")
 legacy.set_value("pilot","cleared",[12,0,19,"7",10,10,11])
 legacy.save(p.path)
 var before := FileAccess.get_file_as_bytes(p.path)
 var migrated = P.new()
 migrated.path = p.path
 migrated.load_profile()
 check(migrated.credits == 500 + 640 + 7300 and migrated.level("hull") == 0, "Legacy hull tiers (640) and the old ships' parts (7300) refunded once")
 check(migrated.gear_owned == ["pulse", "standard"] and migrated.equipment.utility == "none" and migrated.equipment.weapon == "pulse", "Old ships leave the stock looks and no utility")
 check(migrated.cleared == [10,11,12], "Completion list validated and deduplicated")
 check(FileAccess.get_file_as_bytes(p.path + ".pre-gear.bak") == before, "Original save backed up byte for byte")
 migrated.load_profile()
 check(migrated.credits == 500 + 640 + 7300, "Reload does not refund twice")
 var corrupt := FileAccess.open(p.path,FileAccess.WRITE)
 corrupt.store_string("[broken")
 corrupt.close()
 var broken = P.new()
 broken.path = p.path
 broken.load_profile()
 broken.credits = 2000
 check(not broken.buy_gear("ark") and broken.credits == 2000 and not broken.gear_owned.has("ark"), "Failed save rolls back gear purchase")
 broken.gear_owned.append("raptor")
 check(not broken.equip_gear("raptor") and broken.equipment.hull == "standard", "Failed save rolls back equipment selection")
 DirAccess.remove_absolute(p.path)
 DirAccess.remove_absolute(p.path + ".pre-gear.bak")
 var game = load("res://scenes/main.tscn").instantiate()
 game.profile_path = ""
 root.add_child(game)
 game.set_physics_process(false)
 game.profile.credits = 3000
 game.open_hangar()
 game.hangar.select_slot("hull")
 game.profile.gear_owned.append("ark")
 game.hangar.select_part("ark")
 check(game.profile.gear_owned.has("ark") and game.profile.equipment.hull == "standard", "An earned look is not silently equipped")
 game.hangar.apply()
 game.start_game()
 check(game.profile.equipment.hull == "ark" and game.hull_hp == 100 and not game.hangar.visible, "Equipped hull flies at launch, still 100 HP")
 game.open_hangar()
 check(game.state == "playing", "Loadout cannot open during combat")
 game.queue_free()
 await process_frame
 quit(failures)
