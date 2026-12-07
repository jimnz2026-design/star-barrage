extends RefCounted
## (sf152, Jim: "Create a testing tool where all achievements are unlocked and has max amount of
## shards") SETTINGS > TESTING TOOLS > TEST PILOT.
##   ON:  the pilot's save is first copied aside (pilot.cfg.testbak, next to it), then every look an
##        achievement wins (unlocks.gd GOALS: the hulls and the companions) is owned and the shards
##        are filled to the most a save keeps (MAX_SHARDS).
##   OFF: the copied save is put back and read again, so the pilot is exactly as before: whatever
##        was earned, bought or spent as the test pilot is gone.
## While the copy is there the tool is ON, across restarts. (An in-memory pilot with no save file,
## as in the tests, just gets everything; there is nothing to put back.)
const Unlocks = preload("res://scripts/unlocks.gd")
## The most shards a save keeps (progression.gd load_profile clamps to it).
const MAX_SHARDS := 999999999
const SUFFIX := ".testbak"

static func backup_path(p) -> String:
	return String(p.path) + SUFFIX

## Is the test pilot flying (the real save set aside)?
static func on(p) -> bool:
	return not String(p.path).is_empty() and FileAccess.file_exists(backup_path(p))

## Sets the real save aside, then owns every achievement's look and fills the shards. False (and
## nothing changed) when the save can't be written or copied.
static func enable(p) -> bool:
	if on(p): return true
	if not String(p.path).is_empty():
		if not p.save_error.is_empty() or not p.save_profile(): return false
		var bytes := FileAccess.get_file_as_bytes(p.path)
		if bytes.is_empty(): return false
		var out := FileAccess.open(backup_path(p), FileAccess.WRITE)
		if out == null: return false
		out.store_buffer(bytes)
		out.close()
	unlock_all(p)
	p.credits = MAX_SHARDS
	p.save_profile()
	return true

## Every look an achievement wins, owned (the same as unlocks.gd grant for a supporter).
static func unlock_all(p) -> void:
	for id in Unlocks.GOALS:
		if Unlocks.owned(p, id): continue
		if id == "manta": p.manta_owned = true
		elif p.GEAR.has(id): p.gear_owned.append(id)
		elif p.COMPANION_INFO.has(id): p.companions_owned.append(id)

## Puts the real save back and reads it again into `p` (every field, as a fresh pilot loads it).
## False (and the test pilot left on) when the copy can't be read or written back.
static func disable(p) -> bool:
	if not on(p): return true
	var bytes := FileAccess.get_file_as_bytes(backup_path(p))
	if bytes.is_empty(): return false
	var out := FileAccess.open(p.path, FileAccess.WRITE)
	if out == null: return false
	out.store_buffer(bytes)
	out.close()
	var fresh = p.get_script().new()
	fresh.path = p.path
	fresh.load_profile()
	for prop in fresh.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: p.set(prop.name, fresh.get(prop.name))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path(p)))
	return true
