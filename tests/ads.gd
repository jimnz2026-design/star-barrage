extends SceneTree
## (sf133) Rewarded ads (ads.gd): hidden without the AdMob plugin; with an ad (simulated here) the
## results and end screens offer +50% on their payout once, and a low hull offers one free shield
## a sector; a supporter gets both without an ad; the flight holds still under an ad.
const Ads = preload("res://scripts/ads.gd")
const Store = preload("res://scripts/store.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func new_game():
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	return game

## A sector's results panel, as the boss kill leaves it.
func results(game, total: int) -> void:
	game.start_game()
	game.world = 4
	game.stage = 2
	game.state = "transition"
	game.tally = {"salvage": total, "no_hit": 0, "fast": 0, "total": total}
	game.enter_results()
	game.results_age = 1.0
	game._process(0.0)

func run_checks() -> void:
	Store.save_path = "user://ads-test-supporter-%d.cfg" % randi()
	Store.reset_cache()
	check(Ads.bonus_for(0) == 0 and Ads.bonus_for(4) == Ads.BONUS_MIN and Ads.bonus_for(180) == 90 and Ads.bonus_for(181) == 91, "The bonus is half the payout, at least %d" % Ads.BONUS_MIN)
	check(Ads.REWARDED_UNIT == "ca-app-pub-3940256099942544/5224354917" and Ads.TEST_ADS, "This build uses Google's test rewarded unit")
	var game = new_game()
	await process_frame
	# --- No plugin here (not Android): no ads, no offers, nothing else changes.
	check(game.ads != null and game.ads.status == "unavailable" and not game.ads.can_offer(), "Without the AdMob plugin the ads are unavailable")
	results(game, 180)
	check(game.continue_button.visible and not game.ad_bonus_button.visible, "…the results panel offers no ad")
	game.start_game()
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	game.armor_shield = 0
	game.shields = 0
	game._process(0.0)
	check(not game.ad_shield_button.visible, "…nor does a low hull")
	# --- An ad ready (simulated): +50% on the results panel, once.
	game.ads.simulate = true
	results(game, 180)
	check(game.ad_bonus_button.visible and game.ad_bonus_button.text.begins_with("+90") and game.ad_bonus_button.text.contains("WATCH AD"), "Results: +90 · WATCH AD (%s)" % game.ad_bonus_button.text)
	var b: Rect2 = Rect2(game.ad_bonus_button.position, game.ad_bonus_button.size)
	check(game.RESULTS_RECT.encloses(b) and not b.intersects(Rect2(game.continue_button.position, game.continue_button.size)) and not b.intersects(Rect2(game.save_exit_button.position, game.save_exit_button.size)), "…inside the panel, clear of CONTINUE and SAVE & EXIT")
	var before: int = game.profile.credits
	var run_before: int = game.run_credits
	game.ad_bonus_button.pressed.emit()
	await process_frame
	game._process(0.0)
	check(game.ad_bonus == 90 and game.profile.credits == before + 90 and game.run_credits == run_before + 90, "Watched: +90 shards banked")
	check(not game.ad_bonus_button.visible, "…and the offer goes")
	game.ad_bonus_pay()
	check(game.profile.credits == before + 90, "…paid once only")
	game.queue_redraw()
	await process_frame
	check(int(game.tally.total) == 180, "The tally keeps the sector's own pay (the bonus shows beside it)")
	# Not on autopilot, not while paused or picking a skill, not before the panel can be pressed.
	results(game, 180)
	game.autopilot_on = true
	game._process(0.0)
	check(not game.ad_bonus_button.visible, "No ad offer on autopilot")
	game.autopilot_on = false
	game.results_age = 0.1
	game._process(0.0)
	check(not game.ad_bonus_button.visible, "…nor in the panel's first moment")
	game.results_age = 1.0
	game.tally = {"salvage": 0, "no_hit": 0, "fast": 0, "total": 0}
	game._process(0.0)
	check(not game.ad_bonus_button.visible, "…nor when nothing was paid")
	# The next results panel offers it again.
	results(game, 40)
	check(game.ad_bonus_button.visible and game.ad_bonus == 0 and game.ad_bonus_button.text.begins_with("+20"), "A new panel, a new offer (+20)")
	# --- The end screen of a daily run: its reward counts too.
	game.start_game()
	game.daily = true
	game.daily_reward = 70
	game.state = "won"
	game.tally = {"salvage": 30, "no_hit": 0, "fast": 0, "total": 30}
	game.enter_results()
	game._process(0.0)
	check(game.ad_bonus_button.visible and game.ad_bonus_button.text.begins_with("+50") and game.ad_bonus_button.position == game.AD_BONUS_END.position, "Daily clear: +50 (half of 70 + 30), top right")
	before = game.profile.credits
	game.ad_bonus_button.pressed.emit()
	await process_frame
	game._process(0.0)
	check(game.profile.credits == before + 50 and not game.ad_bonus_button.visible, "…banked")
	game.queue_redraw()
	await process_frame
	game.daily = false
	# --- The free shield: a low hull, once a sector, not in the Boss Rush.
	game.start_game()
	game.armor_shield = 0
	game.shields = 0
	game.hull_hp = game.max_hull_hp()
	game._process(0.0)
	check(not game.ad_shield_button.visible, "A healthy hull: no free shield")
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	game.profile.credits = 1000
	game._process(0.0)
	check(game.ad_shield_button.visible and game.rescue_button.visible and game.ad_shield_button.position.y > game.rescue_button.position.y, "The hull low: FREE SHIELD · AD under BUY SHIELD")
	game.profile.credits = 10
	game._process(0.0)
	check(game.ad_shield_button.visible and not game.rescue_button.visible and game.ad_shield_button.position == game.rescue_button.position, "…in its place when the shards are short")
	game.ad_shield_button.pressed.emit()
	await process_frame
	check(game.armor_shield == game.SHIELD_HITS and game.shields == 0 and game.profile.credits == 10 and game.ad_shield_used, "Watched: the shield is up, nothing spent")
	game.armor_shield = 0
	game._process(0.0)
	check(not game.ad_shield_button.visible, "…once a sector")
	game.next_stage()
	game.state = "playing"
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	game._process(0.0)
	check(game.ad_shield_button.visible, "…and again the next sector")
	game.paused = true
	game._process(0.0)
	check(not game.ad_shield_button.visible, "Paused: hidden")
	game.paused = false
	game.start_boss_rush()
	game.state = "playing"
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	game.armor_shield = 0
	game.shields = 0
	game._process(0.0)
	check(not game.ad_shield_button.visible, "Not in the Boss Rush (a timed race)")
	# --- The flight holds still under an ad.
	game.start_game()
	game.state = "playing"
	var t: float = game.elapsed
	game.ads.status = "showing"
	game.simulate(1.0 / 60.0)
	check(game.elapsed == t, "Under an ad the flight holds still")
	game.ads.status = "unavailable"
	game.simulate(1.0 / 60.0)
	check(game.elapsed > t, "…and goes on after")
	# --- (sf171) BUY SHIELD / FREE SHIELD top right, taken by a second finger while the pad's thumb
	# flies on.
	game.start_game()
	game.state = "playing"
	game.armor_shield = 0
	game.shields = 0
	game.profile.credits = 1000
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	game._process(0.0)
	var mc = game.mobile_controls
	mc.last_state = ""
	mc.sync()
	var rb := Rect2(game.rescue_button.position, game.rescue_button.size)
	var ab := Rect2(game.ad_shield_button.position, game.ad_shield_button.size)
	check(rb.end.x <= 1260.0 and rb.position.x > 900.0 and rb.position.y >= 80.0 and rb.end.y < 160.0 and ab.position.x == rb.position.x and ab.position.y > rb.end.y, "BUY SHIELD and FREE SHIELD sit top right, under the top bar (%s, %s)" % [rb, ab])
	check(not rb.has_point(mc.pause_at()) and rb.position.distance_to(mc.missile_at()) > 300.0, "…clear of PAUSE and the fire buttons")
	check(game.rescue_button.mouse_filter == Control.MOUSE_FILTER_IGNORE, "…on touch, their taps come through the touch controls (any finger)")
	var thumb := InputEventScreenTouch.new()
	thumb.index = 0
	thumb.pressed = true
	thumb.position = mc.center + Vector2(40, 0)
	mc._input(thumb)
	var tap := InputEventScreenTouch.new()
	tap.index = 1
	tap.pressed = true
	tap.position = rb.get_center()
	mc._input(tap)
	check(game.armor_shield > 0 and game.profile.credits == 1000 - int(game.Progression.ITEMS["shield"].cost) and mc.finger == 0 and mc.direction.x > 0.0, "A second finger on BUY SHIELD buys it while the thumb keeps steering")
	game.armor_shield = 0
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	game.profile.credits = 10
	game._process(0.0)
	tap.position = Rect2(game.ad_shield_button.position, game.ad_shield_button.size).get_center()
	mc._input(tap)
	check(game.armor_shield > 0 and game.ad_shield_used and mc.finger == 0, "…and FREE SHIELD the same way")
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	mc._input(up)
	# --- (sf171) REVIVE: once a run, on the defeat screen, with a full hull.
	game.start_game()
	game.state = "playing"
	game.checkpoint_active = true
	game.profile.checkpoint = {"stage": 1, "test": true}
	game.sector_start = {"restart": true}
	game.invincible = 0.0
	game.add_bullet({"p": game.player + Vector2(60, 0), "v": Vector2(-200, 0), "friendly": false, "damage": 1})
	game.hurt_hull(99999)
	game._process(0.0)
	check(game.state == "lost" and game.profile.checkpoint.is_empty(), "A defeat (the save to resume is set aside)")
	check(game.revive_button.visible and game.revive_button.text == "REVIVE WITH FULL HULL  ·  WATCH AD" and game.revive_button.position == game.REVIVE_RECT.position, "The defeat screen offers REVIVE WITH FULL HULL · WATCH AD (%s)" % game.revive_button.text)
	mc.last_state = ""
	mc.sync()
	var rr := Rect2(game.revive_button.position, game.revive_button.size)
	check(not rr.intersects(Rect2(mc.launch.position, mc.launch.size)) and not rr.intersects(Rect2(mc.hangar_button.position, mc.hangar_button.size)), "…under FLY AGAIN and HANGAR, clear of them")
	game.revive_button.pressed.emit()
	await process_frame
	game._process(0.0)
	check(game.state == "playing" and game.hull_hp == game.max_hull_hp() and game.invincible >= game.REVIVE_GRACE - 0.01, "Watched: the flight goes on, the hull full, a moment's grace")
	check(game.bullets.filter(func(x): return not x.friendly).is_empty(), "…the shots about to land are cleared")
	check(game.checkpoint_active and game.profile.checkpoint.get("test", false) and game.sector_start.get("restart", false), "…and the save to resume and SAVE & EXIT's start are back")
	check(not game.revive_button.visible, "…the offer gone")
	game.invincible = 0.0
	game.hurt_hull(99999)
	game._process(0.0)
	check(game.state == "lost" and not game.revive_button.visible, "Once a run: a second defeat offers no REVIVE")
	game.play_again()
	game.state = "playing"
	game.invincible = 0.0
	game.hurt_hull(99999)
	game._process(0.0)
	check(game.revive_button.visible, "A new run offers it again")
	game.autopilot_on = true
	game._process(0.0)
	check(not game.revive_button.visible, "Not on autopilot")
	game.autopilot_on = false
	game.ads.simulate = false
	game._process(0.0)
	check(not game.revive_button.visible, "Not without an ad")
	game.ads.simulate = true
	# --- A supporter: every reward without an ad.
	game.ads.simulate = false
	Store.set_supporter(true)
	results(game, 100)
	check(game.ad_bonus_button.visible and game.ad_bonus_button.text == "+50  ·  FREE", "A supporter: +50 · FREE (%s)" % game.ad_bonus_button.text)
	before = game.profile.credits
	game.ad_bonus_button.pressed.emit()
	await process_frame
	check(game.profile.credits == before + 50, "…paid without an ad")
	game.start_game()
	game.state = "playing"
	game.invincible = 0.0
	game.hurt_hull(99999)
	game._process(0.0)
	check(game.revive_button.visible and game.revive_button.text.ends_with("FREE"), "A supporter: REVIVE · FREE")
	Store.set_supporter(false)
	game.queue_free()
	await process_frame
	print("Ad checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)
