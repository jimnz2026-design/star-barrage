extends SceneTree
## World 12 (The White Steppe): its creatures and Rimetusk, the ice mammoth (the walk-in entrance,
## its crystal (open all fight; crusted over for its super), the core beam for camping its line (its own frost lance until sf76), its shaggy armour, the charge and its stuck tusks, the
## frost spray, the quake's spikes and icicles, the inhale's pull and frost cone, the stampede,
## the STAMPEDE super attack: its herd of ice mammoths, Grimfrost riding it; the final form).
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func shoot_at(game, boss, at: Vector2, lead: float = 30.0) -> int:
	var hp: int = boss.hp
	game.bullets = game.bullets.filter(func(x): return not x.friendly)
	game.fire(at - Vector2(lead, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return hp - boss.hp
func fresh_boss(game, sector: int):
	game.start_game()
	game.stage = sector
	game.player = Vector2(300, 400)
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.boss_spawned = true
	for i in range(60 * 12):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if b.mammoth.phase == "idle": break
	game.bullets.clear()
	return b
## Makes `attack` its next attack and runs frames until `each` returns true.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.mammoth
	rig.begin("idle")
	rig.timer = 0.0
	for i in range(12):
		rig.attack_index = i
		var pick: String = rig.next_attack()
		rig.attack_index = i
		if pick == attack: break
	for f in range(frames):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if each.call(f): break

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(11)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 12 and game.backdrop.world == 12, "World select reaches World 12, The White Steppe")
	game._input(right)
	check(game.world == 13, "…then World 13, The Thorn Garden (sf105)")
	game.set_world(12)
	game.start_game()
	check(game.monster("scout") == "owl" and game.monster("jelly") == "hailcloud" and game.monster("sentry") == "boar", "White Steppe roles: Snow owl, Hail cloud, Tusk boar")
	check(game.stage_name(1) == "SNOWBLIND FLATS" and game.stage_name(5) == "MAMMOTH HOLLOW", "White Steppe sectors are named")
	# --- Creatures.
	game.player = Vector2(300, 420)
	var owl = game.spawn("owl", Vector2(1000, 200))
	var start_y: float = owl.position.y
	for i in range(150): game.update_enemies(1.0/60)
	check(owl.position.x < 700 and absf(owl.position.y - 420.0) < absf(start_y - 420.0) - 80.0, "Snow owls glide in, then swoop to the ship's height")
	game.bullets.clear()
	var cloud = game.spawn("hailcloud", Vector2(1000, 200))
	cloud.cooldown = 0.0
	game.update_enemies(1.0/60)
	var hail: Array = game.bullets.filter(func(b): return b.get("hail", false))
	check(hail.size() == 5, "A Hail cloud casts five hailstones")
	check(hail.size() == 5 and hail.all(func(h): return h.v.normalized().dot(h.p.direction_to(game.player)) > 0.96) and hail[2].v.normalized().dot(hail[2].p.direction_to(game.player)) > 0.999, "The hail fan is centred on the pilot")
	game.bullets.clear()
	var boar = game.spawn("boar", Vector2(1000, 300))
	check(boar.position.y > 560.0, "Tusk boars run along the ground")
	boar.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var shards: Array = game.bullets.filter(func(b): return b.get("iceshard", false))
	check(shards.size() == 3, "A Tusk boar stops, tosses its head and flings three ice shards")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("hailcloud", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("boar", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("owl", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Hail clouds and Tusk boars drop power-ups; owls add shards to the salvage tally")
	# --- Rimetusk: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.mammoth
	check(boss.species == "mammoth" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[11]) and game.boss_name() == "RIMETUSK", "The boss is Rimetusk (100 base HP × the sector multiplier)")
	check(boss.view3d != null and boss.view3d.get_parent() == boss, "It is rendered in 3D")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.pos.x > 600.0, "Entrance: it walks in from the right")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var trumpet := false
	var moved_legs := false
	var foot0: float = rig.foot_up[0]
	for i in range(60 * 12):
		if not rig.active(): game.player = boss.position + rig.body_point(Vector3(0, 240, 0))
		game.update_enemies(1.0/60)
		if not rig.active() and game.hull_hp != hull: harmless = false
		if rig.events.has("trumpet"): trumpet = true
		if absf(rig.foot_up[0] - foot0) > 5.0: moved_legs = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: walking into it does no damage")
	check(trumpet and moved_legs and rig.phase == "idle", "Entrance: it walks in on its four legs and trumpets")
	game.player = Vector2(300, 400)
	game.invincible = 999
	# --- The crystal (open all fight) and its armour.
	for i in range(30):
		game.update_enemies(1.0/60)
	check(boss.weak_open() and shoot_at(game, boss, boss.eye_position(), 6.0) >= 1, "Its crystal is open from the start, and a shot on it hurts")
	var body_at: Vector2 = boss.position + rig.body_point(Vector3(20, 240, 0))
	var hp0: int = boss.hp
	game.bullets.clear()
	game.fire(body_at - Vector2(40, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(boss.hp == hp0 and game.bullets.filter(func(x): return x.friendly).is_empty(), "Its shaggy armour stops shots without harm")
	# --- Charge: a band to where its tusks will stop (on the ship's spot); stuck; crystal open.
	game.player = Vector2(250, 540)
	var ch := {"band": 0, "covers": false, "stop_x": 0.0, "stuck": false, "open": false, "dmg": 0, "home": false, "high_safe": true}
	run_attack(game, boss, "charge", 60 * 10, func(f):
		if rig.band_on and rig.phase == "charge_tell":
			ch.band += 1
			if (rig.band as Rect2).has_point(Vector2(250, 540) - boss.position): ch.covers = true
		if rig.phase == "charge":
			if rig.hurts(Vector2(250, 130) - boss.position, 0.0): ch.high_safe = false
		if rig.phase == "stuck" and not ch.stuck:
			ch.stuck = true
			ch.stop_x = rig.tusk_tip().x + boss.position.x
		if rig.phase == "stuck" and not ch.open:
			ch.open = boss.weak_open()
			ch.dmg = shoot_at(game, boss, boss.eye_position(), 6.0)
		return rig.phase == "recover")
	check(ch.band > 30 and ch.covers, "Charge: a band is marked first, over the ship's spot")
	check(ch.stuck and absf(ch.stop_x - 250.0) < 40.0, "Charge: its tusks stop on the ship's spot (%.0f)" % ch.stop_x)
	check(ch.high_safe, "Charge: above the band is safe")
	check(ch.open and ch.dmg >= 1, "Charge: stuck in the ice, its crystal takes damage (%d)" % ch.dmg)
	check(absf(rig.pos.x - rig.HOME_X) < 2.0 and boss.weak_open(), "Charge: then it backs off home, its crystal still open")
	# --- Spray: a previewed sweep, then pulses of frost pellets.
	game.player = Vector2(300, 400)
	game.bullets.clear()
	var sp := {"tell": 0, "pulses": 0, "pellets": 0, "lane": 0}
	run_attack(game, boss, "spray", 60 * 6, func(f):
		if rig.phase == "spray_tell": sp.tell += 1
		if rig.events.has("pulse"): sp.pulses += 1
		sp.pellets = maxi(sp.pellets, game.bullets.filter(func(x): return x.get("frostbit", false)).size())
		var ly: float = boss.position.y + rig.lane_y
		sp.lane = maxi(sp.lane, game.bullets.filter(func(x): return x.get("frostbit", false) and absf((x.v as Vector2).y) < 1.0 and absf((x.p as Vector2).y - ly) < 40.0).size())
		return rig.phase == "recover")
	check(sp.tell > 30, "Spray: the sweep is previewed first")
	check(sp.pulses == 7 and sp.pellets >= 12, "Spray: seven pulses of frost pellets (%d pulses, %d pellets in the air)" % [sp.pulses, sp.pellets])
	check(sp.lane >= 6, "Spray: shards also fly straight down its crystal's line (%d)" % sp.lane)
	# --- Camping (sf76): its own frost lance gave way to the shared core beam (tests/open_core.gd and
	# tests/core_beam.gd): lined up with its crystal, it never enters its old lance, and the game's
	# beam answers instead, in frost.
	game.bullets.clear()
	rig.begin("idle")
	rig.timer = -99.0
	rig.camp = 0.0
	game.core_align = 0.0
	game.core_cooldown = 0.0
	game.core_beam = {}
	var ln := {"own": false, "beam": -1, "style": ""}
	var line_at: Vector2 = boss.position + Vector2(-300.0, rig.core_point().y)
	for f in range(60 * 5):
		game.invincible = 999
		boss.hp = boss.max_hp
		game.player = line_at
		game.fire(line_at + Vector2(20, 0), Vector2(900, 0), true)
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if rig.phase == "lance_tell": ln.own = true
		if ln.beam < 0 and not game.core_beam.is_empty():
			ln.beam = f
			ln.style = String(game.core_beam.style)
	check(not ln.own and not rig.own_lance, "Camping: its old frost lance is off")
	check(ln.beam >= 60 * 2.95 and ln.style == "tusk", "Camping: 3 s lined up with its crystal and it charges its ivory tusk (%.2f s)" % (ln.beam / 60.0))
	game.core_beam = {}
	rig.begin("idle")
	rig.timer = 0.0
	# --- Quake (sector 2): a crack marked, then spikes racing away along the ground.
	var b2 = fresh_boss(game, 2)
	var r2 = b2.mammoth
	var qk := {"crack": false, "reared": 0.0, "spikes": 0, "low_hurts": false, "high_safe": true, "first_x": 0.0, "open": false}
	run_attack(game, b2, "quake", 60 * 6, func(f):
		if r2.crack_on: qk.crack = true
		qk.reared = maxf(qk.reared, r2.rear)
		if r2.spikes.size() > 0 and qk.spikes == 0: qk.first_x = float(r2.spikes[0].x)
		qk.spikes = maxi(qk.spikes, r2.spikes.size())
		if r2.core_open(): qk.open = true
		for s in r2.spikes:
			if r2.spike_height(s) > 50.0 and float(s.x) < -100.0:
				if r2.hurts(Vector2(float(s.x), r2.FLOOR - 20.0), 0.0): qk.low_hurts = true
				if r2.hurts(Vector2(float(s.x), r2.FLOOR - 230.0), 0.0): qk.high_safe = false
		return r2.phase == "recover")
	check(qk.crack and qk.reared > 0.35, "Quake: it rears up while a crack glows along the ground")
	check(qk.spikes >= 8 and qk.first_x > -100.0, "Quake: ice spikes burst from the ground, racing away from it (%d)" % qk.spikes)
	check(qk.low_hurts and qk.high_safe, "Quake: the spikes hurt low down; above them is safe")
	check(qk.open, "Quake: its crystal stays open")
	# --- Inhale (sector 3): the ship is pulled in, its crystal open; then a marked frost cone.
	var b3 = fresh_boss(game, 3)
	var r3 = b3.mammoth
	game.player = Vector2(200, 250)
	var ih := {"pulled": false, "open": false, "cone": false, "blast_in": false, "blast_out_safe": true, "start": 0.0}
	ih.start = game.player.distance_to(b3.position + r3.trunk_tip())
	run_attack(game, b3, "inhale", 60 * 6, func(f):
		if r3.phase == "inhale" and r3.pull.length() > 50.0: ih.pulled = true
		if r3.phase == "inhale" and b3.weak_open(): ih.open = true
		if r3.cone_on: ih.cone = true
		if r3.blast_t > 0.0:
			var d: Vector2 = r3.cone_dir
			if r3.hurts(r3.cone_from + d * 400.0, 0.0): ih.blast_in = true
			if r3.hurts(r3.cone_from + d * 400.0 + d.orthogonal() * 260.0, 0.0): ih.blast_out_safe = false
		return r3.phase == "recover")
	check(ih.pulled, "Inhale: its trunk sucks the ship in")
	check(ih.open, "Inhale: its crystal is open while it inhales")
	check(ih.cone and ih.blast_in and ih.blast_out_safe, "Inhale: a cone is marked, then it breathes frost down it; outside it is safe")
	# --- Icicles (sector 4): marked columns, then icicles fall in them.
	var b4 = fresh_boss(game, 4)
	var r4 = b4.mammoth
	game.player = Vector2(400, 300)
	var ic := {"marked": 0, "hurt_in": false, "safe_out": true}
	run_attack(game, b4, "quake", 60 * 6, func(f):
		for c in r4.icicles:
			if float(c.t) > 0.3: ic.marked = maxi(ic.marked, r4.icicles.size())
			if float(c.t) < -0.2 and float(c.t) > -0.3:
				if r4.hurts(Vector2(float(c.x), r4.icicle_tip(c) - 40.0), 0.0): ic.hurt_in = true
				if r4.hurts(Vector2(float(c.x) + 150.0, r4.icicle_tip(c) - 40.0), 0.0) and r4.icicles.size() == 1: ic.safe_out = false
		return r4.phase == "recover" and r4.icicles.is_empty())
	check(ic.marked == 3, "Icicles (sector 4): three columns are marked first")
	check(ic.hurt_in and ic.safe_out, "Icicles: they fall in their columns only")
	# --- Sector 5: ANCIENT RIMETUSK and the stampede.
	var b5 = fresh_boss(game, 5)
	var r5 = b5.mammoth
	check(game.boss_name() == "ANCIENT RIMETUSK" and r5.form == 1, "Sector 5: it becomes ANCIENT RIMETUSK")
	var st := {"wide": false, "offscreen": false, "turned": false, "back_home": false}
	run_attack(game, b5, "stampede", 60 * 12, func(f):
		if r5.band_on and (r5.band as Rect2).size.x > 1200.0: st.wide = true
		if r5.pos.x < r5.LEFT - 400.0: st.offscreen = true
		if r5.facing < 0.0: st.turned = true
		return r5.phase == "recover")
	check(st.wide, "Stampede: the band is marked across the whole screen")
	check(st.offscreen and st.turned, "Stampede: it charges off the left edge and turns back")
	check(absf(r5.pos.x - r5.HOME_X) < 2.0 and r5.facing > 0.0 and r5.turn < 0.01, "Stampede: it charges back home and turns to face the ship")
	# --- STAMPEDE (sf78): its herd of ice mammoths, rows at three depths, each lane marked first.
	r5.herd_on = true
	for i in range(30): r5.step(1.0/60, 1.0, Vector2(-300, 0))
	check(not b5.weak_open(), "STAMPEDE: its crystal is shut for the super attack")
	r5.herd.clear()
	r5.herd_row(1, 3, 400.0, true)
	var row: Dictionary = r5.herd[0]
	var lane: Vector3 = r5.HERD_LANES[1]
	var top: float = lane.x - float(row.top)
	var bottom: float = lane.x + r5.herd_bottom() * float(row.big)
	var sizes := {}
	for a in row.animals: sizes[snappedf(float(a[1]), 0.01)] = true
	check(float(row.t) < 0.0 and not r5.hurts(Vector2(r5.LEFT + 100.0, lane.x - 60.0), 0.0) and not r5.in_herd(row, Vector2(r5.RIGHT - 40.0, lane.x - 60.0), 0.0) and r5.rider != null, "STAMPEDE: a row's lane is marked first (harmless while marked); Grimfrost rides its first animal")
	# Everything that hurts is inside the marked lane; an animal's own frame circles hurt; the
	# gaps between them are safe; Grimfrost on its back hurts too.
	var outside := false
	var in_animal := false
	var in_gap_safe := true
	var rider_hurts := false
	var drawn_in := 0
	var drawn_total := 0
	var img: Image = r5.HERD_TEX.get_image()
	for i in range(60 * 6):
		r5.step(1.0/60, 1.0, Vector2(-500, -240))
		if r5.herd.is_empty(): break
		if float(row.t) < 0.3: continue
		var y := top - 30.0
		while y < bottom + 30.0:
			var x: float = r5.LEFT
			while x < r5.RIGHT:
				var p := Vector2(x, y)
				if r5.in_herd(row, p, 0.0) and (y < top - 1.0 or y > bottom + 1.0): outside = true
				x += 37.0
			y += 23.0
		for j in range(row.animals.size()):
			var a: Array = row.animals[j]
			var sc := float(a[1])
			var ax: float = r5.herd_x(row, a)
			var f: int = r5.herd_frame(row, a)
			var c0: Vector3 = r5.Herd.CIRCLES[f][0]
			var cp := Vector2(ax + c0.x * sc, lane.x + c0.y * sc)
			if cp.x > r5.LEFT and cp.x < r5.RIGHT and r5.in_herd(row, cp, 0.0): in_animal = true
			# Its drawn frame: every hit circle centre lies on the painted animal.
			if cp.x > r5.LEFT and cp.x < r5.RIGHT:
				for c: Vector3 in r5.Herd.CIRCLES[f]:
					var px: Vector2 = Vector2((f % 4) * r5.Herd.FRAME_W, (f / 4) * r5.Herd.FRAME_H) + r5.Herd.ANCHOR + Vector2(c.x, c.y) * r5.Herd.BAKE_K
					drawn_total += 1
					if img.get_pixelv(Vector2i(px)).a > 0.5: drawn_in += 1
			if j + 1 < row.animals.size():
				var nb: Array = row.animals[j + 1]
				var gx: float = (ax + r5.HERD_BACK * sc + r5.herd_x(row, nb) + r5.HERD_FRONT * float(nb[1])) * 0.5
				if gx > r5.LEFT and gx < r5.RIGHT and r5.in_herd(row, Vector2(gx, lane.x - 80.0), 12.0): in_gap_safe = false
		if r5.rider_scale > 0.0 and r5.in_herd(row, r5.rider_pos + Vector2(0, -250.0) * r5.rider_scale, 0.0): rider_hurts = true
	check(not outside and in_animal, "STAMPEDE: its animals hurt (their own frame's circles), and only inside the marked lane")
	check(in_gap_safe, "STAMPEDE: the gaps between the animals are safe")
	check(rider_hurts, "STAMPEDE: Grimfrost riding the herd hurts too")
	check(drawn_total > 100 and drawn_in == drawn_total, "STAMPEDE: every hit circle sits on the painted ice mammoth (%d of %d)" % [drawn_in, drawn_total])
	check(sizes.size() >= 2, "STAMPEDE: the animals come in different sizes")
	check(r5.herd.is_empty() and r5.rider == null, "STAMPEDE: the row runs off the left of the screen")
	r5.herd_on = false
	r5.begin("idle")
	for i in range(30): r5.step(1.0/60, 1.0, Vector2(-300, -300))
	check(b5.weak_open(), "STAMPEDE: its crystal opens again when it ends")
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[11]), "Sector 5: 220 base HP × the sector multiplier")
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 99999)
	check(game.state == "won" and game.profile.cleared.has(12), "Beating ANCIENT RIMETUSK in sector 5 clears World 12")
	game.queue_free()
	quit(failures)
