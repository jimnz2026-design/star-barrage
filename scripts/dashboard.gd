extends Node2D
## Title dashboard. Uses the existing profile, shop transactions and navigation.
## (sf106, Claude: presentation pass) The home screen is a docking bay: the equipped Kestrel on its
## cradle (a cached render, ship_portrait.gd), the expedition card with LAUNCH or RESUME as the one
## solid-mint action, a smaller optional DAILY RUN card, and icon navigation. Behaviour, buttons
## and their order are unchanged. It redraws only when what it shows changes.
## (sf156, Jim: the home screen for mobile landscape: placement and navigation) Header: the name and
## CHALLENGES at the left; shards, ACHIEVEMENTS and SETTINGS (icons) at the right. Left: the ship and
## its companion (closer), their names, CUSTOMIZE SHIP. Right, the expedition panel: the destination
## (world, sector strip, CHANGE WORLD = the star map; a saved run's world apart from a new run's),
## SUPPLIES with ARMORY, then NEW EXPEDITION (with a save) and LAUNCH / RESUME at its foot. DAILY RUN,
## BOSS RUSH and BOSS TOWER are on the CHALLENGES page; DONATE is SETTINGS' SUPPORT STAR BARRAGE.
const Art = preload("res://scripts/ship_art.gd")
const Progression = preload("res://scripts/progression.gd")
const Ui = preload("res://scripts/ui_style.gd")
const UiButton = preload("res://scripts/ui_button.gd")
const Portraits = preload("res://scripts/ship_portrait.gd")
const CompanionArt = preload("res://scripts/companion_art.gd")
const BAY = preload("res://assets/ui-bay.png")
const WindowSnowman = preload("res://scripts/window_snowman.gd")
## (sf90) ARMORY: a live preview of each supply in use (the ship firing it at a practice snowman).
const UpgradePreview = preload("res://scripts/upgrade_preview.gd")
## (sf116) The BOSS RUSH page (drawn by rush_board.gd).
const RushBoard = preload("res://scripts/rush_board.gd")
const LaserWarsBoard = preload("res://scripts/laser_wars_board.gd")
const LaserWars = preload("res://scripts/laser_wars.gd")
const BossRush = preload("res://scripts/boss_rush.gd")
## (sf132) The ACHIEVEMENTS page (drawn by achievements_board.gd) and its tab: "hull" or "companion".
const AchievementsBoard = preload("res://scripts/achievements_board.gd")
var achievements_tab := "hull"
## (sf134) The DONATE page (drawn by donate_board.gd): the supporter pack through Google Play.
const DonateBoard = preload("res://scripts/donate_board.gd")
const Store = preload("res://scripts/store.gd")
## (sf156) A world's boss and level names, for the expedition panel.
const NextRegion = preload("res://scripts/next_region.gd")
## Where the ship stands (over the cradle painted in ui-bay.png), and the expedition column.
const SHIP_BOX := Rect2(30, 214, 700, 330)
## (sf156, Jim: home-screen layout for mobile landscape) The expedition panel: the right column from
## under the header to the bottom margin (its bottom edge anchors LAUNCH / RESUME), and its padding.
const PANEL := Rect2(752, 96, 480, 596)
const PAD := 24.0
## The header's right cluster: SETTINGS at the edge, ACHIEVEMENTS left of it (icons only), then the
## shard pill; each a 56×52 touch target, 12 apart.
const HEAD_Y := 28.0
const HEAD_BTN := Vector2(56, 52)
const HEAD_GAP := 12.0
## The supplies row: one slot per ARMORY supply, then the ARMORY button.
const SLOT := Vector2(52, 56)
const SLOT_GAP := 8.0
## What one packed supply puts aboard (progression.gd items; game.gd launch).
const SUPPLY_COUNT := {"missile": 3, "laser": 1, "shield": 1, "bomb": 1, "ice": 1}
## Where each page's BACK leads (the rest: home).
const PARENT := {"testing": "settings", "donate": "settings", "boss rush": "challenges", "tower": "challenges", "laser wars": "challenges", "convoy run": "challenges"}
## Page titles where the page's name is not its title.
const TITLES := {"donate": "SUPPORT STAR BARRAGE", "tower": "BOSS TOWER"}
## (sf181) The BOSS TOWER page (drawn by tower_board.gd): the floor picked and the highest floor shown.
const TowerBoard = preload("res://scripts/tower_board.gd")
var tower_sel := 1
## (sf184, Jim: "make boss tower scrollable instead") Its floors scroll in their own view (drag,
## swipe or wheel; a tap picks a floor).
const TowerView = preload("res://scripts/tower_view.gd")
var tower_view: Control
var previews: Array[Node2D] = []
var game: Node2D
var cradle: Node2D
var snowman: Node2D
var page := "home"
var clock := 0.0
var controls: Array[Button] = []
var status := ""
var font := ThemeDB.fallback_font
var portraits: Node = null
var last_look := []
## What the buttons were built for (a saved run or not, the daily run done or not).
var built_for := []
var built_inset := Vector4.ZERO

func _ready() -> void:
	visibility_changed.connect(_reset_pointer)
	z_index = 35
	# (sf110, Jim: "Put some idle animation on the hull and companion on the home screen") The ship
	# and its companion live on their own small layer, redrawn every frame on the home page, so the
	# rest of the screen still redraws only when something changes.
	# (sf142) The evil snowman tumbling past the window, behind the ship.
	snowman = WindowSnowman.new()
	add_child(snowman)
	cradle = Node2D.new()
	cradle.name = "Cradle"
	add_child(cradle)
	cradle.draw.connect(draw_cradle)
	cradle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rebuild()

## kind: "primary" (solid mint), "secondary" (outlined), "quiet"; glyph: an icon (ui_style.gd).
func add_button(at: Vector2, dimensions: Vector2, caption: String, action: Callable, primary: bool = false, glyph: String = "", kind: String = "") -> UiButton:
	var b := UiButton.new()
	b.position = at
	b.size = dimensions
	b.text = caption
	b.focus_mode = Control.FOCUS_ALL
	var k := kind if kind != "" else ("primary" if primary else "secondary")
	Ui.style_button(b, k, 26 if k == "primary" else 20)
	if glyph != "":
		b.glyph = glyph
		b.glyph_col = Ui.MINT_INK if k == "primary" else Ui.MINT
		b.glyph_size = 12.0 if k == "primary" else 11.0
	b.pressed.connect(action)
	add_child(b)
	controls.append(b)
	return b

func _reset_pointer() -> void:
	if not is_visible_in_tree():
		turn_pointer.reset()
		spun = ""

func back() -> void:
	navigate(PARENT.get(page, "home"))

func navigate(to: String) -> void:
	if to == "testing" and not game.internal_tools: return
	if to == "donate" and (game.store == null or not game.store.can_purchase()): return
	turn_pointer.reset()
	spun = ""
	if to == "tower" and page != "tower":
		# (sf181) The tower opens on the next floor to climb.
		tower_sel = int(game.profile.tower_best) + 1
		if tower_view == null:
			tower_view = TowerView.new()
			tower_view.picked.connect(pick_floor)
			add_child(tower_view)
		tower_view.best = int(game.profile.tower_best)
		tower_view.velocity = 0.0
		tower_view.set_scroll(TowerBoard.scroll_for(tower_sel, tower_view.best))
	page = to
	status = ""
	rebuild()

func rebuild() -> void:
	for b in controls:
		b.hide()
		b.queue_free()
	controls.clear()
	# (sf106) A phone's cutout reaching into the picture (rare) moves the edge buttons in.
	var ins: Vector4 = game.hud_inset
	var rx := -ins.z
	if page == "home":
		# (sf156) The home screen for a phone held sideways: the ship on the left (CUSTOMIZE SHIP
		# under it), the expedition panel on the right (its world with CHANGE WORLD, its supplies
		# with ARMORY, LAUNCH / RESUME anchored at its foot), CHALLENGES beside the name, and the
		# shards, ACHIEVEMENTS and SETTINGS at the top right. Each place to go has one button.
		# (The first three keep their order: SETTINGS, the main action, NEW EXPEDITION.)
		var settings := add_button(head_x(0), HEAD_BTN, "", navigate.bind("settings"), false, "settings")
		icon_only(settings, "SETTINGS")
		var panel := panel_rect()
		var inner := panel.size.x - PAD * 2.0
		var foot := panel.end.y - PAD
		var primary: UiButton
		if game.has_saved_sector():
			primary = add_button(Vector2(panel.position.x + PAD, foot - 80), Vector2(inner, 80), "RESUME  ·  SECTOR %d" % (int(game.profile.checkpoint.stage) + 1), game.resume_saved_sector, true, "resume")
			# A new run is the smaller choice, just above.
			var fresh := add_button(Vector2(panel.position.x + PAD, foot - 80 - 12 - 52), Vector2(inner, 52), "NEW EXPEDITION", game.start_game, false, "plus")
			fresh.add_theme_font_size_override("font_size", 18)
			pad(fresh, 0)
		else:
			primary = add_button(Vector2(panel.position.x + PAD, foot - 80), Vector2(inner, 80), "LAUNCH", game.start_game, true, "play")
		pad(primary, 0)
		# Under the ship: what it is, then the way to change it.
		var custom := add_button(Vector2(showcase_x() - 150.0, 612 - foot_lift()), Vector2(300, 60), "CUSTOMIZE SHIP", game.open_hangar, false, "loadout")
		pad(custom, 0)
		# Beside the destination: the star map.
		var change := add_button(change_at(), Vector2(196, 52), "CHANGE WORLD", game.open_map, false, "map")
		change.add_theme_font_size_override("font_size", 17)
		pad(change, 44)
		# Beside the supplies: the ARMORY.
		var armory := add_button(Vector2(panel.end.x - PAD - 140.0, supplies_y()), Vector2(140, SLOT.y), "ARMORY", navigate.bind("armory"), false, "armory")
		armory.add_theme_font_size_override("font_size", 17)
		pad(armory, 44)
		var challenges := add_button(Vector2(48 + ins.x + Ui.width("STAR BARRAGE", 30, true) + 28.0, HEAD_Y + ins.y), Vector2(204, 52), "CHALLENGES", navigate.bind("challenges"), false, "rush")
		challenges.add_theme_font_size_override("font_size", 17)
		pad(challenges, 44)
		# (sf132) ACHIEVEMENTS, compact, beside SETTINGS.
		var ach := add_button(head_x(1), HEAD_BTN, "", navigate.bind("achievements"), false, "trophy")
		icon_only(ach, "ACHIEVEMENTS")
	else:
		add_button(Vector2(1062 + rx, 28 + ins.y), Vector2(170, 52), "BACK", back, false, "back")
		pad(controls[-1], 40)
		if page == "settings":
			add_button(Vector2(100, 210), Vector2(500, 76), "GRAPHICS: " + game.graphics_label(), change.bind("graphics"))
			add_button(Vector2(680, 210), Vector2(500, 76), "TOUCH: %d%%" % game.profile.touch_sens, change.bind("touch"))
			add_button(Vector2(100, 310), Vector2(500, 76), "SOUND: " + game.audio.mode_name(), change.bind("sound"))
			if game.internal_tools:
				add_button(Vector2(680, 310), Vector2(500, 76), "TESTING TOOLS", navigate.bind("testing"))
			# (sf133) Google's ad privacy choices, where it says the player must be able to reopen them.
			if game.ads != null and game.ads.privacy_required:
				add_button(Vector2(680, 410), Vector2(500, 64), "AD PRIVACY OPTIONS", game.ads.show_privacy_options)
			if game.store != null and game.store.can_purchase():
				var support := add_button(Vector2(100, 410), Vector2(500, 76), "SUPPORT STAR BARRAGE", navigate.bind("donate"), false, "heart")
				pad(support, 56)
				support.glyph_col = DonateBoard.HEART
		elif page == "challenges":
			# (sf156) DAILY RUN, BOSS RUSH and BOSS TOWER, one under another; each launches as its
			# home-screen button did, and its record is the quieter second line.
			for i in range(CHALLENGES.size()):
				var c: Array = CHALLENGES[i]
				var b := add_button(Vector2(100, 188 + i * 98), Vector2(1080, 87), c[0], challenge_action(c[0]), false, c[1])
				b.add_theme_font_size_override("font_size", 24)
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				pad(b, 88)
				b.glyph_size = 17.0
				for state in ["normal", "hover", "pressed", "focus", "disabled"]:
					b.get_theme_stylebox(state).content_margin_bottom = 30
				b.sub = challenge_line(c[0])
				b.sub_col = Ui.SUB
				b.glyph_col = Ui.GOLD if challenge_open(c[0]) else Ui.SUB
		elif page == "convoy run":
			add_button(Vector2(100, 481), Vector2(440, 76), "GUIDE PIP HOME", game.start_convoy, true, "play")
		elif page == "testing":
			add_button(Vector2(100, 210), Vector2(1080, 76), "AUTOPILOT: " + game.autopilot_mode(), change.bind("autopilot"))
			add_button(Vector2(100, 310), Vector2(1080, 76), "FRAME STATS: " + ("ON" if game.show_frame_stats else "OFF"), change.bind("stats"))
			# (sf152) Every achievement's look and full shards; OFF puts the real save back.
			add_button(Vector2(100, 410), Vector2(1080, 76), "TEST PILOT: " + ("ON  ·  ALL UNLOCKED, MAX SHARDS" if game.test_pilot_on() else "OFF"), change.bind("test pilot"))
		elif page == "achievements":
			for i in range(2):
				var tab: String = ["hull", "companion"][i]
				var tally := AchievementsBoard.tally(game.profile, tab)
				var b := add_button(Vector2([420.0, 640.0][i], 128), Vector2([200.0, 250.0][i], 48), "%s  %d/%d" % [["HULLS", "COMPANIONS"][i], tally[0], tally[1]], show_achievements.bind(tab), false, "", "selected" if tab == achievements_tab else "quiet")
				b.add_theme_font_size_override("font_size", 18)
		elif page == "donate":
			var store = game.store
			var b := add_button(Vector2(100, 470), Vector2(540, 76), DonateBoard.caption(store), donate, not Store.is_supporter(), "heart")
			b.disabled = not store.can_purchase()
		elif page == "tower":
			# (sf181) The tower (sf184: its floors scroll in tower_view), then FIGHT AGAIN
			# (a cleared floor picked) and CONTINUE (the next floor).
			var best := int(game.profile.tower_best)
			tower_view.sel = tower_sel
			if tower_sel <= best:
				var again := add_button(Vector2(TowerBoard.CARD.position.x + 24, TowerBoard.CARD.end.y - 80), Vector2(TowerBoard.CARD.size.x - 48, 60), "FIGHT AGAIN  ·  FLOOR %d" % tower_sel, game.start_tower.bind(tower_sel, true), false, "resume")
				again.add_theme_font_size_override("font_size", 20)
				pad(again, 0)
			var go := add_button(Vector2(TowerBoard.CARD.position.x, 612), Vector2(TowerBoard.CARD.size.x, 80), "CONTINUE  ·  FLOOR %d" % (best + 1) if best > 0 else "CLIMB  ·  FLOOR 1", game.start_tower, true, "play")
			pad(go, 0)
		elif page == "boss rush":
			add_button(Vector2(880, 600), Vector2(300, 72), "START", game.start_boss_rush, true, "play")
			pad(controls[-1], 0)
		elif page == "laser wars":
			# (sf188) LASER WARS: the rules, your record and the board, then FIGHT.
			add_button(Vector2(880, 600), Vector2(300, 72), "FIGHT", game.start_laser_wars, true, "laser")
			pad(controls[-1], 0)
		elif page == "armory":
			# (sf109) Four supplies, each with its live preview (in the hull's own looks): rockets,
			# a laser, the shield and the blast bomb. They are the only ammunition there is.
			if previews.is_empty():
				for i in range(ARMORY.size()):
					var window := UpgradePreview.new()
					window.rect = Rect2(armory_x(i), 268, ARMORY_W, 164)
					window.source = game.profile
					add_child(window)
					previews.append(window)
			for i in range(ARMORY.size()): previews[i].show_part("item", ARMORY[i])
			for i in range(ARMORY.size()):
				var item: String = ARMORY[i]
				var packed: bool = game.profile.items[item] > 0
				var can_buy: bool = not packed and game.profile.credits >= Progression.ITEMS[item].cost and game.profile.save_error.is_empty()
				add_button(Vector2(armory_x(i), 446), Vector2(ARMORY_W, 70), "PACKED" if packed else "BUY  %d" % Progression.ITEMS[item].cost, purchase.bind(item), can_buy, "check" if packed else "shard")
				controls[-1].disabled = packed or game.profile.credits < Progression.ITEMS[item].cost or not game.profile.save_error.is_empty()
	for window in previews: window.visible = page == "armory"
	if tower_view != null: tower_view.visible = page == "tower"
	built_for = [game.has_saved_sector(), game.daily_cleared_today()]
	built_inset = game.hud_inset
	last_look = []
	queue_redraw()

## Room for the button's icon (0: the icon sits just left of the centred label).
func pad(b: UiButton, left: float) -> void:
	if left > 0.0:
		Ui.pad_left(b, left)
	else:
		b.centre_glyph = true
		Ui.pad_left(b, b.glyph_size * 2.0 + 12.0)

## (sf156) An icon-only header button (SETTINGS, ACHIEVEMENTS): the icon centred, its name kept
## for tests and as a tooltip.
func icon_only(b: UiButton, label: String) -> void:
	b.tooltip_text = label
	b.set_meta("label", label)
	b.glyph_size = 13.0
	Ui.pad_left(b, b.size.x)

## The header's i-th right-hand button from the edge (0 SETTINGS, 1 ACHIEVEMENTS).
func head_x(i: int) -> Vector2:
	var ins: Vector4 = game.hud_inset
	return Vector2(1232.0 - ins.z - HEAD_BTN.x * (i + 1) - HEAD_GAP * i, HEAD_Y + ins.y)

## The expedition panel, moved in by a cutout (its foot stays clear of the bottom one).
func panel_rect() -> Rect2:
	var ins: Vector4 = game.hud_inset
	return Rect2(PANEL.position + Vector2(-ins.z, ins.y), PANEL.size - Vector2(0, ins.y + ins.w))

## How far a bottom cutout lifts the names and CUSTOMIZE SHIP (only past the 48 px under it,
## less a 16 px margin), so they never climb into the showcase for a shallow one.
func foot_lift() -> float:
	return maxf(0.0, game.hud_inset.w - 32.0)

## The ship's showcase centre line (CUSTOMIZE SHIP and the names sit on it).
func showcase_x() -> float:
	return SHIP_BOX.get_center().x

## CHANGE WORLD: beside the sector strip (a new run), or on the NEW RUN line under a saved one.
func change_at() -> Vector2:
	var panel := panel_rect()
	return Vector2(panel.end.x - PAD - 196.0, panel.position.y + (206.0 if game.has_saved_sector() else 124.0))

## The supplies row's top: just above the launch buttons (LAUNCH, or NEW EXPEDITION over RESUME),
## so packing and launching read as one group at the panel's foot.
func supplies_y() -> float:
	var actions := 80.0 + (12.0 + 52.0 if game.has_saved_sector() else 0.0)
	return panel_rect().end.y - PAD - actions - 28.0 - SLOT.y

## The largest size (from `size` down to `least`) at which `s` fits `w` pixels.
static func fit(s: String, w: float, size: int, least: int, heavy: bool = true) -> int:
	var k := size
	while k > least and Ui.width(s, k, heavy) > w: k -= 1
	return k

func change(setting: String) -> void:
	match setting:
		"graphics": game.cycle_graphics()
		"touch": game.cycle_touch()
		"sound": game.audio.cycle_mode()
		"autopilot": game.cycle_autopilot()
		"stats": game.toggle_frame_stats()
		"test pilot": game.toggle_test_pilot()
	rebuild()

## (sf156) The challenges page: [name, icon, what it is].
const CHALLENGES := [["DAILY RUN", "daily", "One sector a day, the same for every pilot"], ["BOSS RUSH", "rush", "A new boss every week: beat it fast"], ["BOSS TOWER", "tower", "Climb boss after boss, as high as you can"], ["LASER WARS", "laser", ""], ["CONVOY RUN", "shield", "Help a lost starwhale calf find her mother"]]

func challenge_action(id: String) -> Callable:
	match id:
		"CONVOY RUN": return navigate.bind("convoy run")
		"DAILY RUN": return game.start_daily
		"BOSS RUSH": return navigate.bind("boss rush")
		"LASER WARS": return navigate.bind("laser wars")
	# (sf181) The tower page (CONTINUE, or a cleared floor fought again).
	return navigate.bind("tower")

## (sf181) The tower page: a floor picked (the card shows it), and the floors scrolled.
func pick_floor(f: int) -> void:
	tower_sel = maxi(1, f)
	rebuild()

func scroll_tower(by: float) -> void:
	if tower_view != null: tower_view.set_scroll(tower_view.scroll + by)

## A challenge's second line: what it is, then its record (quieter, after a dot).
func challenge_line(id: String) -> String:
	var what: String = CHALLENGES.filter(func(c): return c[0] == id)[0][2]
	match id:
		"CONVOY RUN": return what + "  ·  72 seconds"
		"DAILY RUN":
			var streak: int = game.daily_streak()
			var done: bool = game.daily_cleared_today()
			if done: return "Done today" + ("  ·  %d-day streak" % streak if streak > 0 else "")
			return what + ("  ·  %d-day streak" % streak if streak > 0 else "")
		"BOSS RUSH":
			var best: float = game.rush_best_time()
			return what + ("  ·  best %s" % BossRush.clock(best) if best > 0.0 else "")
		"LASER WARS":
			var rating := int(LaserWars.load_record().rating)
			# (sf196) No description, just the rating.
			return "Rating %d %s" % [rating, LaserWars.tier(rating)[1]]
	var floor_best: int = int(game.profile.tower_best)
	return what + ("  ·  best floor %d" % floor_best if floor_best > 0 else "")

## Still to do today / this week (its icon is gold)?
func challenge_open(id: String) -> bool:
	match id:
		"DAILY RUN": return not game.daily_cleared_today()
		"BOSS RUSH": return game.rush_best_time() <= 0.0
		"LASER WARS": return int(LaserWars.load_record().wins) <= 0
	return true

## (sf109) The ARMORY's supplies, left to right, and their cards' columns.
## (sf135) Five: the blast bomb is thrown at a spot now, and the ice bomb freezes the world.
const ARMORY := ["missile", "laser", "shield", "bomb", "ice"]
const ARMORY_GIVES := ["+3 homing missiles", "+1 laser shot", "Raise it: blocks 3 hits", "Blasts where it lands", "Freezes all but you, 4 s"]
const ARMORY_W := 200.0
func armory_x(i: int) -> float:
	return 100.0 + i * 220.0

## (sf134) DONATE: Google Play's payment sheet for the supporter pack (store.gd), when billing is there.
func donate() -> void:
	var store = game.store
	if store != null and store.can_purchase():
		status = "Opening Google Play…" if store.buy() else "Google Play is not ready yet. Try again in a moment."
	else:
		status = "Donations open with the Google Play release. Thank you for wanting to help!"
	queue_redraw()

func show_achievements(tab: String) -> void:
	achievements_tab = tab
	rebuild()
	queue_redraw()

func purchase(item: String) -> void:
	status = "Packed for your next launch." if game.profile.purchase_item(item) else "Purchase unavailable. Check your shards and save status."
	rebuild()

func _process(delta: float) -> void:
	var was_visible := visible
	visible = game.state == "title"
	if not visible: return
	if not was_visible: rebuild()
	clock += delta
	# (sf106) Redraw only when something it shows has changed (no idle animation).
	var look := [page, game.hud_inset, game.profile.credits, game.profile.world, game.has_saved_sector(), game.profile.equipment.hash() + game.profile.companion.hash(),
		game.autopilot_on, game.profile.save_error, status, game.daily_cleared_today(), game.profile.items.hash()]
	if [look[4], look[9]] != built_for or look[1] != built_inset: rebuild()
	if look != last_look:
		last_look = look
		queue_redraw()
	cradle.visible = page == "home"
	snowman.visible = cradle.visible
	# (sf132) The achievements page: its companions move, and its hull pictures arrive as rendered.
	if page in ["achievements", "tower"]: queue_redraw()
	if cradle.visible:
		update_turn(delta)
		cradle.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if visible and turn_input(event):
		get_viewport().set_input_as_handled()
		return
	if visible and page != "home" and event.is_action_pressed("pause_game"):
		back()
		get_viewport().set_input_as_handled()

func text(at: Vector2, value: String, size: int = 22, color: Color = Color("c8e6e5")) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## The equipped Kestrel, rendered once per loadout (null until the render has arrived).
func portrait() -> Dictionary:
	if portraits == null:
		portraits = Portraits.service(self)
		if portraits == null: return {}
		portraits.changed.connect(queue_redraw)
	var k := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 2.0)
	return portraits.get_pic(game.profile.equipment, "hero", Vector2i((SHIP_BOX.size * k).round()), true)

func _draw() -> void:
	draw_texture(BAY, Vector2.ZERO)
	# The header: the name, the shards, and (home) ACHIEVEMENTS and SETTINGS (sf156: the pill
	# sits left of them; on other pages, left of BACK).
	var ins: Vector4 = game.hud_inset
	Ui.text(self, Vector2(48 + ins.x, 64 + ins.y), "STAR BARRAGE", 30, Ui.TEXT, true)
	var shards: String = game.grouped(game.profile.credits)
	var sw := Ui.width(shards, 24, true)
	var pill_end := head_x(1).x - HEAD_GAP if page == "home" else 1050.0 - ins.z
	var pill := Rect2(Vector2(pill_end - sw - 64, HEAD_Y + 2 + ins.y), Vector2(sw + 64, 48))
	Ui.panel(self, pill, Color(0.03, 0.08, 0.12, 0.85), Color(Ui.GOLD, 0.45), 24)
	Ui.icon(self, "shard", pill.position + Vector2(26, 24), 10.0, Ui.GOLD)
	Ui.text(self, pill.position + Vector2(46, 33), shards, 24, Ui.GOLD, true)
	if page == "home":
		draw_home()
	else:
		Ui.text(self, Vector2(100, 166), TITLES.get(page, page.to_upper()), 32, Ui.TEXT, true)
		if page == "convoy run":
			preload("res://scripts/starwhale.gd").draw(self, Vector2(1040, 384), 0.6, false, 0, 1.95)
			Ui.text(self, Vector2(100, 245), "Pip lost her mother among the wrecks. Help her get home.", 28, Ui.TEXT, true)
			Ui.text(self, Vector2(100, 308), "Drones near Pip get a mint ring. Dash through one to save her.", 21, Ui.SUB)
			var dash_hint := "Aim with your left thumb and tap the mint chevrons." if game.mobile_mode else "Aim with the movement keys and press Shift or V."
			Ui.text(self, Vector2(100, 352), dash_hint, 21, Ui.SUB)
			Ui.text(self, Vector2(100, 391), "Twin turrets aim at Pip. Get in front of her to block their shells.", 20, Ui.SUB)
			Ui.text(self, Vector2(100, 430), "Bring Pip home for 20 shards, plus 4 for each heart she keeps.", 20, Ui.MINT)
		if page == "armory":
			# (sf90) Each card: its name, what it gives, its live preview (268..432), then BUY.
			for i in range(ARMORY.size()):
				Ui.text(self, Vector2(armory_x(i), 222), String(Progression.ITEMS[ARMORY[i]].name), 22, Ui.TEXT, true)
				Ui.text(self, Vector2(armory_x(i), 252), ARMORY_GIVES[i], 17, Ui.MINT)
			Ui.text(self, Vector2(100, 556), "One of each per launch, used up when you launch. Missiles, lasers, shields and bombs", 18, Ui.SUB)
			Ui.text(self, Vector2(100, 580), "come only from here: monsters drop nothing but the odd repair.", 18, Ui.SUB)
		if page == "settings": Ui.text(self, Vector2(100, 530), "Higher touch sensitivity needs less thumb movement.", 18, Ui.SUB)
		if page == "donate": DonateBoard.draw(self, game.store)
		if page == "achievements": AchievementsBoard.draw(self, game.profile, achievements_tab, clock)
		if page == "tower": TowerBoard.draw(self, int(game.profile.tower_best), tower_sel, tower_view.scroll if tower_view != null else 0.0, clock)
		if page == "boss rush": RushBoard.draw(self, game.rush_best_time(), game.profile.rush_paid == BossRush.this_week())
		if page == "laser wars": LaserWarsBoard.draw(self, LaserWars.load_record(), game.profile, clock)
		Ui.text(self, Vector2(100, 610), status, 19, Ui.MINT)
	if not game.profile.save_error.is_empty(): Ui.text(self, Vector2(48, 712), game.profile.save_error, 16, Ui.GOLD)

## (sf110) The ship hovering over its cradle (a slow bob, the cradle's light breathing under it)
## and its companion beside it. (sf111, Jim: "make players able to rotate the hull and companion at
## homescreen, and include the jetstream on the hulls") Both are turntables, assets/turn-<id>.png
## (48 views per hull and 24 per companion): drag either to spin it, and it
## coasts, then eases back to its three-quarter pose. The engines burn, their jets turning with it.
const Turntable = preload("res://scripts/ship_turntable.gd")
var turn_pointer := Turntable.new()
const TURN_PITCH := 0.31
const HOME_YAW := -0.5
const PET_YAW := -0.35
## Model-space exhaust sockets, in the same coordinates used by the offline hull baker.
const HULL_PIXELS := 128.0
const SOCKETS := {
	"standard": [Vector3(-.895,0,-.114), Vector3(-.895,0,.114)],
	"raptor": [Vector3(-.975,0,-.085), Vector3(-.975,0,.085)],
	"ark": [Vector3(-.925,0,0)], "saucer": [Vector3(-.96,-.06,0)],
	"wayfarer": [Vector3(-.99,0,0)], "rocket": [Vector3(-.955,0,0)],
	"shark": [Vector3(-.785,0,0)], "hive": [Vector3(-.95,-.15,0)],
	"koi": [Vector3(-.95,0,0)], "whale": [Vector3(-.95,0,0)],
	"squid": [Vector3(-.24,0,0)], "seraph": [Vector3(-1.03,0,0)],
	"reaper": [Vector3(-1,.20,0)], "wyrm": [Vector3(-1.02,.16,0)],
	"packrat": [Vector3(-.961,-.105,-.26), Vector3(-.961,.105,-.26),
		Vector3(-.961,-.105,.26), Vector3(-.961,.105,.26)]
}
var ship_yaw := HOME_YAW
var ship_spin := 0.0
var pet_yaw := PET_YAW
var pet_spin := 0.0
var spun := ""
var spin_rest := 9.0
var turned_once := false
var turn_sheets := {}

func turn_sheet(key: String) -> Texture2D:
	if not turn_sheets.has(key):
		# Only the current hull and companion need a resident sheet.
		if turn_sheets.size() >= 2:
			var keep := [Art.paint_key(game.profile.equipment), str(game.profile.companion)]
			if keep[1] == "wingman": keep[1] = "standard"
			for cached in turn_sheets.keys():
				if not keep.has(cached): turn_sheets.erase(cached)
		var path := "res://assets/turn-%s.png" % key
		turn_sheets[key] = load(path) if ResourceLoader.exists(path) else null
	return turn_sheets[key]

## (sf156) Above the ship's back, toward its nose: the closest spot (about 170 px from the ship's
## centre, 310 before) that keeps 12–24 px clear of every hull and every companion at rest, their
## sways and bobs included (worked out from the turntables, scratchpad home156/).
func pet_at() -> Vector2:
	return SHIP_BOX.position + Vector2(462, 22 + sin(clock * 2.1 + 1.0) * 6.0)

## Spinning: coasting after a drag, then easing back to the pose with a gentle sway.
func update_turn(delta: float) -> void:
	if spun == "": spin_rest += delta
	for which in ["ship", "pet"]:
		var yaw: float = ship_yaw if which == "ship" else pet_yaw
		var spin: float = ship_spin if which == "ship" else pet_spin
		if spun != which:
			yaw += spin * delta
			spin *= exp(-2.2 * delta)
			if spin_rest > 2.5 and absf(spin) < 0.3:
				var home := (HOME_YAW if which == "ship" else PET_YAW) + sin(clock * (0.45 if which == "ship" else 0.7)) * 0.12
				var target := home + roundf((yaw - home) / TAU) * TAU
				yaw = lerpf(yaw, target, 1.0 - exp(-1.6 * delta))
		if which == "ship":
			ship_yaw = yaw
			ship_spin = spin
		else:
			pet_yaw = yaw
			pet_spin = spin

func turn_input(event: InputEvent) -> bool:
	if page != "home": return false
	var inverse := get_global_transform_with_canvas().affine_inverse()
	var idle := turn_pointer.owner == Turntable.IDLE
	var touch_box := SHIP_BOX.expand(pet_at() - Vector2(64, 64)).expand(pet_at() + Vector2(64, 64))
	if not turn_pointer.read(event, inverse, touch_box): return false
	if idle:
		var at: Vector2 = inverse * event.position
		if at.distance_to(pet_at()) < 64.0: spun = "pet"
		elif SHIP_BOX.has_point(at): spun = "ship"
		else:
			turn_pointer.reset()
			return false
		turned_once = true
	if turn_pointer.owner == Turntable.IDLE:
		spun = ""
		spin_rest = 0.0
	elif spun == "ship":
		ship_yaw += turn_pointer.turn
		ship_spin = turn_pointer.speed
	else:
		pet_yaw += turn_pointer.turn
		pet_spin = turn_pointer.speed
	return true

func draw_jet(n: CanvasItem, gear: Dictionary, yaw: float, c: Vector2, display_scale: float, toward: bool) -> void:
	var pt := Art.paint_of(gear)
	var sz: Array = pt.get("size", Art.DATA.kestrel.flames.standard)
	var cy := cos(yaw)
	var sy := sin(yaw)
	var cp := cos(TURN_PITCH)
	var sp := sin(TURN_PITCH)
	if (sy * cp > 0.0) != toward: return
	var d := Vector2(-cy, sy * sp)
	var sockets: Array = SOCKETS[Art.paint_key(gear)]
	var length_scale := display_scale * HULL_PIXELS / 59.0
	for socket: Vector3 in sockets:
		var near := -socket.x * sy + socket.z * cy
		var at := c + Vector2(socket.x * cy + socket.z * sy, -socket.y * cp + near * sp) * display_scale * HULL_PIXELS
		draw_exhaust(n, at, d, sz, pt.flame, pt.hot, length_scale, sqrt(float(sockets.size())))

func draw_exhaust(n: CanvasItem, at: Vector2, d: Vector2, sz: Array, flame: Color, hot: Color, unit: float, width_divisor: float) -> void:
	var reach := d.length()
	var flick := 1.0 + 0.12 * sin(clock * 37.0) + 0.07 * sin(clock * 61.0)
	var half: float = float(sz[1]) * unit / width_divisor
	n.draw_circle(at, half * 1.6, Color(flame, 0.12))
	n.draw_circle(at, half * 0.9, Color(hot, 0.5 * (1.0 - reach * 0.6)))
	if reach < 0.12: return
	var dir := d / reach
	var side := dir.orthogonal()
	var length: float = (float(sz[0]) * 2.2 + 10.0) * unit * reach * flick
	n.draw_colored_polygon(PackedVector2Array([at + side * half, at + dir * length, at - side * half]), Color(flame, 0.8))
	n.draw_colored_polygon(PackedVector2Array([at + side * half * 0.5, at + dir * length * 0.6, at - side * half * 0.5]), Color(hot, 0.95))
	# Sparks streaming back down the jet.
	for i in range(5):
		var u := fposmod(clock * 2.4 + i * 0.2, 1.0)
		n.draw_circle(at + dir * length * (0.2 + 0.9 * u) + side * sin(i * 3.1 + clock * 9.0) * half * 0.4, maxf(1.0, unit * 0.6) * (1.0 - u), Color(hot, 0.9 * (1.0 - u)))

func draw_cradle() -> void:
	var n := cradle
	var bob := sin(clock * 1.5) * 5.0
	var c := SHIP_BOX.get_center() + Vector2(36, bob + 10.0)
	var floor_y := SHIP_BOX.end.y - 26.0
	var lift := 0.5 + 0.5 * sin(clock * 1.5)
	n.draw_set_transform(Vector2(SHIP_BOX.get_center().x, floor_y), 0.0, Vector2(1.0, 0.18))
	n.draw_circle(Vector2.ZERO, 210.0 - 18.0 * lift, Color(0.45, 0.95, 0.9, 0.06 + 0.04 * (1.0 - lift)))
	n.draw_circle(Vector2.ZERO, 120.0 - 12.0 * lift, Color(0.55, 1.0, 0.95, 0.07 + 0.05 * (1.0 - lift)))
	n.draw_set_transform(Vector2.ZERO)
	var gear: Dictionary = game.profile.equipment
	var sheet := turn_sheet(Art.paint_key(gear))
	if sheet != null:
		var cell := sheet.get_size() / Vector2(Turntable.HULL_GRID)
		var k := minf(SHIP_BOX.size.x / cell.x, SHIP_BOX.size.y / cell.y) * 0.9
		var shown_yaw := Turntable.view(ship_yaw) * TAU / Turntable.VIEWS
		draw_jet(n, gear, shown_yaw, c, k, false)
		Turntable.draw_view(n, sheet, ship_yaw, c, k)
		draw_jet(n, gear, shown_yaw, c, k, true)
	else:
		var pic := portrait()
		if pic.has("tex"): n.draw_texture_rect(pic.tex, Rect2(c - SHIP_BOX.size * 0.5, SHIP_BOX.size), false)
		elif not Portraits.can_render(): Art.player_ship(n, c, 78, game.profile.levels, Color.WHITE, clock, game.profile.ship)
	# Its companion, bobbing on its own beat, turning too.
	var id: String = game.profile.companion
	var pet := pet_at()
	var psheet := turn_sheet(id if id != "wingman" else "standard")
	if psheet != null:
		var grid := Turntable.HULL_GRID if id == "wingman" else Turntable.PET_GRID
		Turntable.draw_view(n, psheet, pet_yaw, pet, 0.36 if id == "wingman" else 1.0, grid)
	else:
		CompanionArt.draw_any(n, id, pet, 1.6, clock, gear, game.profile.manta_markings())
	if not turned_once:
		var hint := "DRAG TO TURN"
		var a := 0.45 + 0.25 * sin(clock * 2.0)
		Ui.text(n, Vector2(SHIP_BOX.get_center().x - Ui.width(hint, 15, true) * 0.5, SHIP_BOX.end.y + 2.0), hint, 15, Color(Ui.SUB, a), true)

func draw_home() -> void:
	# (The ship on its cradle and its companion: draw_cradle, on their own layer.)
	var ins: Vector4 = game.hud_inset
	var gear: Dictionary = game.profile.equipment
	# (sf111) The hull's name; (sf156) under the showcase, centred, its companion after it, then
	# CUSTOMIZE SHIP.
	var hull_name := String(Progression.GEAR[gear.hull].name).to_upper() if Progression.GEAR.has(gear.hull) else "STANDARD HULL"
	var pet_name := String(Progression.COMPANION_INFO[game.profile.companion].name)
	var hw := Ui.width(hull_name, 22, true)
	var line_w := hw + 26.0 + 20.0 + Ui.width(pet_name, 17)
	var nx := showcase_x() - line_w * 0.5
	var ny := 592.0 - foot_lift()
	Ui.text(self, Vector2(nx, ny), hull_name, 22, Ui.TEXT, true)
	Ui.icon(self, "companion", Vector2(nx + hw + 26.0, ny - 7.0), 8.0, Ui.MINT)
	Ui.text(self, Vector2(nx + hw + 40.0, ny - 1.0), pet_name, 17, Ui.SUB)
	# The expedition panel.
	var panel := panel_rect()
	Ui.panel(self, panel, Color(0.035, 0.085, 0.125, 0.92), Color(Ui.OUTLINE, 0.6), Ui.RADIUS)
	var left := panel.position.x + PAD
	var inner := panel.size.x - PAD * 2.0
	var top := panel.position.y
	var saved: bool = game.has_saved_sector()
	var picked: int = int(game.profile.world)
	var world: int = int(game.profile.checkpoint.world) if saved else picked
	var cleared: int = int(game.profile.checkpoint.stage) if saved else 0
	# The destination: what, where, how far.
	Ui.text(self, Vector2(left, top + 36), "SAVED EXPEDITION" if saved else "NEXT EXPEDITION", 16, Ui.MINT, true)
	if game.autopilot_on: Ui.badge(self, Vector2(panel.end.x - PAD - 130, top + 18), "AUTOPILOT ON", Ui.GOLD, 15)
	var name: String = game.WORLD_NAMES[world - 1]
	Ui.text(self, Vector2(left, top + 76), name, fit(name, inner, 30, 20), Ui.TEXT, true)
	var level: int = clampi(int(game.profile.level_pick(world)), 1, 3)
	var where := "World %02d  ·  %d of 5 cleared  ·  progress saved" % [world, cleared] if saved else "World %02d  ·  five sectors  ·  %s" % [world, NextRegion.LEVEL_NAMES[level - 1].capitalize()]
	Ui.text(self, Vector2(left, top + 104), where, fit(where, inner, 17, 15, false), Ui.SUB)
	if saved:
		Ui.sector_strip(self, Vector2(left + 14, top + 150), inner - 28, cleared, cleared + 1)
		# The new run's world, apart from the saved one (it may be another: the star map's pick).
		var row := Rect2(left - 10, top + 196, inner + 20, 72)
		var other := picked != world
		Ui.panel(self, row, Color(0.02, 0.06, 0.09, 0.7), Color(Ui.GOLD, 0.5) if other else Ui.LINE, 10)
		Ui.text(self, Vector2(left + 4, top + 222), "NEW RUN  ·  ANOTHER WORLD" if other else "NEW RUN", 15, Ui.GOLD if other else Ui.SUB, true)
		var new_name: String = game.WORLD_NAMES[picked - 1]
		var nw := inner - 196.0 - 20.0
		Ui.text(self, Vector2(left + 4, top + 250), new_name if other else "%s, from sector 1" % new_name.capitalize(), fit(new_name, nw, 20, 15) if other else 16, Ui.TEXT if other else Ui.SUB, other)
	else:
		Ui.sector_strip(self, Vector2(left + 14, top + 150), inner - 196.0 - 46.0, 0, 1)
		# Its boss, where a saved run shows the new run's line: the statue, its name.
		var row := Rect2(left - 10, top + 196, inner + 20, 72)
		Ui.panel(self, row, Color(0.02, 0.06, 0.09, 0.7), Ui.LINE, 10)
		var statue := NextRegion.statue(world)
		var tx := left + 4.0
		if statue != null:
			var box := Rect2(row.position + Vector2(8, 6), Vector2(60, 60))
			draw_texture_rect(statue, UiButton._fit(statue, box), false)
			tx = box.end.x + 12.0
		Ui.text(self, Vector2(tx, top + 222), "BOSS", 15, Ui.SUB, true)
		var boss := NextRegion.boss_name(world).to_upper()
		Ui.text(self, Vector2(tx, top + 250), boss, fit(boss, row.end.x - tx - 12.0, 20, 15), Ui.TEXT, true)
	# The supplies packed for the next launch (one of each at most; used up at launch).
	var sy := supplies_y()
	var packed := 0
	for item in ARMORY: if int(game.profile.items[item]) > 0: packed += 1
	Ui.text(self, Vector2(left, sy - 12), "SUPPLIES", 15, Ui.SUB, true)
	Ui.right(self, panel.end.x - PAD, sy - 12, "%d of %d packed" % [packed, ARMORY.size()], 15, Ui.MINT if packed > 0 else Ui.FAINT)
	for i in range(ARMORY.size()):
		draw_supply(Rect2(Vector2(left + i * (SLOT.x + SLOT_GAP), sy), SLOT), ARMORY[i], int(game.profile.items[ARMORY[i]]) > 0)

## (sf156) One supply slot: packed — a lit tile, its icon in mint and how many it puts aboard;
## empty — a hollow dashed tile, the icon faint, "0".
func draw_supply(r: Rect2, item: String, on: bool) -> void:
	var c := r.get_center() + Vector2(0, -7)
	if on:
		Ui.panel(self, r, Ui.CARD_HI, Color(Ui.MINT, 0.75), 10, 2)
		Ui.icon(self, item, c, 11.0, Ui.MINT)
		Ui.centered(self, r.get_center().x, r.end.y - 7, "×%d" % SUPPLY_COUNT[item], 15, Ui.TEXT, true)
	else:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		for k in range(4): draw_dashed_line(pts[k], pts[k + 1], Color(Ui.OUTLINE, 0.7), 1.5, 5.0)
		Ui.icon(self, item, c, 11.0, Color(Ui.FAINT, 0.55))
		Ui.centered(self, r.get_center().x, r.end.y - 7, "0", 15, Color(Ui.FAINT, 0.8), true)
