extends SceneTree
## (sf107, Jim: "I want loadout to be totally for aesthetics") The loadout buys looks only: every
## Kestrel keeps the Pulse cannon's fire and the Standard hull's figures, and old saves' parts,
## ships and upgrades come back as shards, once.
const P = preload("res://scripts/progression.gd")
func _initialize() -> void:
 var p = P.new()
 p.path = ""
 assert(p.max_hull() == 5)
 p.credits = 10000
 # (sf131) Looks are earned (unlocks.gd), never bought with shards: granted here.
 assert(not p.buy_gear("ark") and p.credits == 10000)
 p.gear_owned.append("ark")
 assert(p.equip_gear("ark"))
 assert(p.max_hull() == 5 and p.move_speed() == 340)
 # (sf109) No weapon skins to buy: the shots come with the hull.
 assert(not p.buy_gear("ion") and not P.GEAR.has("ion") and not P.GEAR.has("starlance"))
 assert(p.weapon_mode() == "kestrel" and is_equal_approx(p.shot_interval(false),0.15))
 assert(p.equipment.utility == "none")
 assert(not P.GEAR.has("needle") and not P.GEAR.has("heavy") and not P.GEAR.has("salvage"))
 var config := ConfigFile.new()
 p.owned = ["kestrel","wren","seraph"]
 p.ship = "wren"
 p.ship_levels.kestrel.damage = 2
 p.ship_levels.wren.hull = 1
 var before: int = p.credits
 p.load_equipment(config)
 # Upgrades 360 + 100; the Wren's needle, light hull and dash drive, the Seraph's lance and Halo.
 assert(p.credits == before + 460 + 900 + 700 + 900 + 3000 + 1800)
 for id in p.gear_owned: assert(P.GEAR.has(id))
 assert(p.gear_owned.has("ark") and not p.gear_owned.has("ion"))
 assert(p.equipment.utility == "none" and p.ship == "kestrel")
 # A version-1 save holding old parts: refunded once, and its loadout falls back to stock.
 var old := ConfigFile.new()
 old.set_value("gear", "version", 1)
 old.set_value("gear", "owned", ["pulse", "standard", "salvage", "shell", "heavy"])
 old.set_value("gear", "weapon", "shell")
 old.set_value("gear", "hull", "heavy")
 old.set_value("gear", "utility", "salvage")
 var q = P.new()
 q.path = ""
 q.load_equipment(old)
 assert(q.credits == 1500 + 1000 and q.equipment.weapon == "pulse" and q.equipment.hull == "standard")
 assert(q.gear_owned == ["pulse", "standard"] and not q.migration_notice.is_empty())
 # (sf108) A version-2 save with an sf107 hull paint: refunded once, back to the Standard hull.
 # (sf109) Its Ion pod (700) too: weapon skins are gone, the shots come with the hull.
 var v2 := ConfigFile.new()
 v2.set_value("gear", "version", 2)
 v2.set_value("gear", "owned", ["pulse", "standard", "aurora", "ion"])
 v2.set_value("gear", "hull", "aurora")
 v2.set_value("gear", "weapon", "ion")
 var r2 = P.new()
 r2.path = ""
 r2.load_equipment(v2)
 assert(r2.credits == 600 + 700 and r2.equipment.hull == "standard" and r2.equipment.weapon == "pulse" and not r2.gear_owned.has("aurora") and not r2.gear_owned.has("ion"))
 p.path = "user://loadout-test-profile.cfg"
 assert(p.save_profile())
 var restored = P.new()
 restored.path = p.path
 restored.load_profile()
 assert(restored.credits == p.credits)
 assert(restored.equipment == p.equipment)
 restored.load_profile()
 assert(restored.credits == p.credits)
 DirAccess.remove_absolute(p.path)
 print("Loadout: looks only, one fire and one hull, old-part refunds and save reload passed.")
 quit()
