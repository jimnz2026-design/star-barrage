extends SceneTree
## (sf131) Hulls and companions are earned by goals or the supporter pack, never bought with shards
## (unlocks.gd, store.gd); shards buy only the ARMORY, and pay much less (tuning.gd).
const P = preload("res://scripts/progression.gd")
const Unlocks = preload("res://scripts/unlocks.gd")
const Store = preload("res://scripts/store.gd")
const T = preload("res://scripts/tuning.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func fresh_profile() -> RefCounted:
	var p = P.new()
	p.path = "user://unlocks-test-%d.cfg" % randi()
	return p

func run_checks() -> void:
	Store.save_path = "user://unlocks-test-supporter-%d.cfg" % randi()
	Store.reset_cache()
	# --- Every look but the stock ones has a goal; the stock ones are free.
	var all_have := true
	for id in P.GEAR:
		if P.GEAR[id].slot == "hull" and id not in ["standard", "wayfarer"] and not Unlocks.earned(id): all_have = false
	for id in P.COMPANIONS:
		if id != "wingman" and not Unlocks.earned(id): all_have = false
	check(all_have and not Unlocks.earned("standard") and not Unlocks.earned("wingman"), "Achievement looks have goals; the stock hull and Wingman are free")
	var texts := true
	for id in Unlocks.GOALS:
		if Unlocks.text(id).is_empty() or Unlocks.tag(id).is_empty(): texts = false
	check(texts, "Every goal has its words and a short tag")
	# --- Shards no longer buy looks.
	var p = fresh_profile()
	p.credits = 99999
	check(not p.buy_gear("raptor") and not p.buy_companion("puffling") and not p.buy_manta() and p.credits == 99999, "Shards cannot buy a hull, a companion or the manta (nothing spent)")
	check(p.purchase_item("shield") and p.credits == 99999 - 80, "…the ARMORY still sells for shards")
	var freighter = fresh_profile()
	freighter.credits = 1250
	check(freighter.buy_gear("wayfarer") and freighter.credits == 0 and freighter.gear_owned.has("wayfarer"), "Wayfarer is the hull bought with shards")
	# --- Goals: worlds cleared.
	p = fresh_profile()
	check(Unlocks.grant(p).is_empty(), "A new pilot has nothing to unlock yet")
	p.mark_level(1, 1)
	p.mark_level(2, 1)
	var got: Array = Unlocks.grant(p)
	check(got.has("raptor") and got.has("rocket") and not got.has("ark") and p.gear_owned.has("raptor"), "Two worlds cleared: the Raptor and the Retro rocket (%s)" % [got])
	check(Unlocks.grant(p).is_empty(), "…granted once")
	check(Unlocks.progress(p, "ark") == [2, 3] and Unlocks.text_with_progress(p, "ark") == "Clear 3 worlds  ·  2/3", "Progress toward the next: %s" % Unlocks.text_with_progress(p, "ark"))
	# A planet: every world on it (Khepri: 1, 5, 13).
	p.mark_level(5, 1)
	p.mark_level(13, 1)
	got = Unlocks.grant(p)
	check(got.has("saucer") and got.has("packrat") and got.has("ark"), "Every world on a planet: the Saucer (%s)" % [got])
	# Levels.
	p.mark_level(1, 2)
	got = Unlocks.grant(p)
	check(got == ["koi"], "A world on VETERAN: the Star koi (%s)" % [got])
	p.mark_level(1, 3)
	got = Unlocks.grant(p)
	check(got == ["seraph"], "A world on ELITE: the Crystal seraph (%s)" % [got])
	# The tower, the daily streak, the Boss Rush.
	p.tower_best = 5
	got = Unlocks.grant(p)
	check(got.has("shark") and got.has("jellybell") and not got.has("widow"), "Boss Tower floor 5: the Sky shark and the Jellybell (%s)" % [got])
	p.daily_streak = 3
	got = Unlocks.grant(p)
	check(got.has("puffling") and got.has("twinkle"), "Three daily runs in a row: the Puffling and Twinkle (%s)" % [got])
	p.daily_streak = 0
	check(p.companion_owned("twinkle"), "…and a lapsed streak takes nothing back")
	p.rush_paid = 2900
	check(Unlocks.grant(p) == ["maw"], "A weekly Boss Rush beaten: the Maw")
	# The manta: World 3.
	var q = fresh_profile()
	q.mark_level(3, 1)
	check(q.manta_unlocked() and Unlocks.owned(q, "manta"), "The void manta: World 3 cleared")
	# Every world: the Ember wyrm.
	var r = fresh_profile()
	for w in range(1, P.WORLD_COUNT + 1): r.mark_level(w, 1)
	got = Unlocks.grant(r)
	check(got.has("wyrm") and got.has("squid") and got.has("skullwisp") and got.has("whale"), "Every world cleared: the Ember wyrm and the rest of the world goals")
	# --- The supporter pack unlocks every look.
	var s = fresh_profile()
	Store.set_supporter(true)
	got = Unlocks.grant(s)
	var everything := true
	for id in Unlocks.GOALS:
		if not Unlocks.owned(s, id): everything = false
	check(everything and got.size() == Unlocks.GOALS.size(), "The supporter pack unlocks every hull and companion (%d)" % got.size())
	Store.reset_cache()
	check(Store.is_supporter(), "…and is remembered (its own file)")
	Store.set_supporter(false)
	# --- No billing in this build: the store says so and never unlocks anything by itself.
	var st = Store.new()
	root.add_child(st)
	await process_frame
	check(not st.available() and st.status == "unavailable" and not st.buy() and not Store.is_supporter(), "Without Google Play Billing the store is unavailable and the support button unlocks nothing")
	st.queue_free()
	# --- In the game: a world won grants its looks and shows them on the results panel.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	check(game.store != null and game.hangar.store == game.store, "The game has its store, and the loadout knows it")
	game.set_world(1)
	game.start_game()
	game.stage = 5
	game.player = Vector2(300, 360)
	var b = game.spawn("boss", Vector2(900, 360))
	game.boss = b
	game.boss_spawned = true
	b.super_count = 1
	for i in range(60 * 6):
		game.update_enemies(1.0/60)
		if b.boss_arrived(): break
	game.hurt_enemy(b, 99999)
	var goal: Dictionary = game.results_goal()
	check(game.state == "won" and game.profile.gear_owned.has("raptor") and goal.has("fresh") and goal.id == "raptor", "Winning a world grants its look and the results panel shows it (%s)" % [goal])
	game.fresh_unlocks.clear()
	goal = game.results_goal()
	check(not goal.has("fresh") and goal.has("text") and int(goal.need) >= 1, "Otherwise the panel names the next look to earn (%s)" % [goal])
	# --- The loadout: a locked look shows its goal; LOCKED cannot be pressed; SUPPORT is there.
	game.open_hangar()
	var h = game.hangar
	h.slot = "hull"
	h.selection = "wyrm"
	h.refresh()
	var locked_btn = null
	var support_btn = null
	for c in h.controls:
		if c.text == "LOCKED" or c.text == "UNLOCK": locked_btn = c
		if String(c.text).begins_with("SUPPORT"): support_btn = c
	# (sf168) A look a run can win reads UNLOCK and flies there; otherwise LOCKED and disabled.
	check(locked_btn != null and (locked_btn.disabled or locked_btn.text == "UNLOCK"), "A locked look's button reads LOCKED (disabled) or UNLOCK (flies to its goal)")
	check(support_btn == null and not Store.is_supporter(), "Hangar hides purchases when billing is unavailable")
	game.queue_free()
	await process_frame
	# --- Shards: fractions add up; swarm kills pay a share.
	var g2 = load("res://scenes/main.tscn").instantiate()
	g2.profile_path = ""
	root.add_child(g2)
	g2.set_physics_process(false)
	await process_frame
	g2.start_game()
	g2.salvage = 0
	g2.salvage_frac = 0.0
	for i in range(8): g2.drop_shard(Vector2(-200, 0), T.SHARDS_FODDER)
	check(g2.salvage == int(8 * T.SHARDS_FODDER), "Fodder pays a quarter shard each; they add up (%d)" % g2.salvage)
	g2.salvage = 0
	g2.salvage_frac = 0.0
	g2.barrage = 1.0
	for i in range(100): g2.drop_shard(Vector2(-200, 0), T.SHARDS_MEDIUM)
	g2.barrage = -1.0
	check(g2.salvage == int(100 * T.SHARDS_MEDIUM * T.SWARM_SHARD_MULT), "Swarm kills pay a share (%d for 100 mediums)" % g2.salvage)
	check(T.SHARDS_BOSS < T.SHARDS_FINAL_BOSS and T.SHARDS_FINAL_BOSS <= 150, "Bosses pay %d (the final boss %d)" % [T.SHARDS_BOSS, T.SHARDS_FINAL_BOSS])
	g2.queue_free()
	await process_frame
	print("Unlock checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)
