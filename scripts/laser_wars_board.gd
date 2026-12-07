extends RefCounted
## (sf188) The LASER WARS page on the title dashboard: the two ships (sf196: no rules text), your rating,
## tier and record, (sf189) the ladder of rival pilots (laser_wars.gd), and (sf190) the season: its
## days left, the reward the best tier so far would pay, and last season's reward if it is waiting.
## The dashboard adds BACK and FIGHT; this only draws.
const LaserWars = preload("res://scripts/laser_wars.gd")
const Art = preload("res://scripts/ship_art.gd")
const Ui = preload("res://scripts/ui_style.gd")
const RULES_CARD := Rect2(100, 196, 540, 380)
const BOARD_CARD := Rect2(670, 196, 510, 380)
const TOP_ROWS := 9

static func draw(n: CanvasItem, rec: Dictionary, profile, clock: float) -> void:
	# The duel: your ship facing a rival across the middle line (sf196: the rivals' hulls in turn).
	# (sf196, Jim: "Remove the laser wars game description": no subtitle or rules text.)
	var c := RULES_CARD
	Ui.panel(n, c, Ui.CARD, Ui.LINE)
	var mid := c.position.x + c.size.x * 0.5
	var y := c.position.y + 146.0
	var dash_y := c.position.y + 30.0
	while dash_y < c.position.y + 262.0:
		n.draw_line(Vector2(mid, dash_y), Vector2(mid, dash_y + 8.0), Color(0.75, 0.85, 1.0, 0.25), 2.0)
		dash_y += 15.0
	Art.player_ship(n, Vector2(c.position.x + 130, y), 34, profile.levels, Color.WHITE, clock, profile.ship, profile.is_ace(), profile.equipment)
	var hull := String(LaserWars.RIVAL_HULLS[int(clock / 1.6) % LaserWars.RIVAL_HULLS.size()])
	n.draw_set_transform(Vector2(c.end.x - 130, y), 0.0, Vector2(-1, 1))
	Art.player_ship(n, Vector2.ZERO, 34, {}, Color.WHITE, clock, "kestrel", false, {"hull": hull, "utility": "salvage"})
	n.draw_set_transform(Vector2.ZERO)
	var pulse := 0.5 + 0.5 * sin(clock * 4.0)
	n.draw_line(Vector2(c.position.x + 182, y), Vector2(mid - 12, y), Color(LaserWars.ME_COL, 0.35 + 0.4 * pulse), 3.0)
	n.draw_line(Vector2(mid + 12, y), Vector2(c.end.x - 182, y), Color(LaserWars.CPU_COL, 0.35 + 0.4 * (1.0 - pulse)), 3.0)
	Ui.centered(n, c.position.x + 130, y + 60, "YOU", 16, LaserWars.ME_COL, true)
	Ui.centered(n, c.end.x - 130, y + 60, "RIVAL", 16, LaserWars.CPU_COL, true)
	# The season: its name and days left, and what the best tier reached in it pays at its end.
	var day := LaserWars.today()
	var season := LaserWars.season_of(day)
	var peak_t := LaserWars.tier_index(int(rec.peak))
	var left := LaserWars.days_left(day)
	Ui.text(n, Vector2(c.position.x + 26, c.end.y - 62), "SEASON %s  ·  %d day%s left  ·  season reward now +%d (%s)" % [LaserWars.season_name(season), left, "" if left == 1 else "s", int(LaserWars.SEASON_REWARD[peak_t]), String(LaserWars.TIERS[peak_t][1])], 15, Ui.SUB)
	if int(rec.reward_due) > 0:
		Ui.text(n, Vector2(c.position.x + 26, c.end.y - 88), "Last season's reward: +%d shards, paid on your next duel" % int(rec.reward_due), 15, Ui.GOLD, true)
	# Your rating, tier and record.
	var rating := int(rec.rating)
	var t: Array = LaserWars.tier(rating)
	Ui.text(n, Vector2(c.position.x + 26, c.end.y - 24), "RATING", 15, Ui.FAINT, true)
	Ui.text(n, Vector2(c.position.x + 96, c.end.y - 22), "%d" % rating, 24, Ui.GOLD, true)
	Ui.badge(n, Vector2(c.position.x + 166, c.end.y - 46), String(t[1]), t[2], 14, "", true)
	var streak := int(rec.streak)
	var line := "%d won  ·  %d lost" % [int(rec.wins), int(rec.losses)]
	if streak >= 2: line += "  ·  %d in a row" % streak
	Ui.right(n, c.end.x - 26, c.end.y - 24, line, 16, Ui.SUB)
	# The ladder: the rival pilots and you among them, best first.
	var b := BOARD_CARD
	Ui.panel(n, b, Ui.CARD, Ui.LINE)
	Ui.text(n, b.position + Vector2(22, 38), "PILOT LADDER", 17, Ui.TEXT, true)
	Ui.right(n, b.end.x - 22, b.position.y + 38, "CPU rivals until online play", 14, Ui.FAINT)
	var rows: Array = LaserWars.ladder(rec)
	var mine := -1
	for i in range(rows.size()):
		if rows[i].you: mine = i
	# The top rows, then yours with its neighbours if it is further down.
	var shown: Array = []
	if mine < TOP_ROWS:
		for i in range(mini(TOP_ROWS, rows.size())): shown.append(i)
	else:
		for i in range(TOP_ROWS - 4): shown.append(i)
		shown.append(-1)
		for i in range(mine - 1, mini(rows.size(), mine + 2)): shown.append(i)
	var ry := b.position.y + 74
	for i in shown:
		if i < 0:
			Ui.text(n, Vector2(b.position.x + 30, ry), "·  ·  ·", 16, Ui.FAINT)
		else:
			var row: Dictionary = rows[i]
			var col: Color = Ui.GOLD if row.you else Ui.TEXT
			var rt: Array = LaserWars.tier(int(row.rating))
			if row.you: Ui.panel(n, Rect2(b.position.x + 12, ry - 22, b.size.x - 24, 30), Color(Ui.GOLD, 0.12), Color(Ui.GOLD, 0.5), 6)
			Ui.text(n, Vector2(b.position.x + 26, ry), "%d" % (i + 1), 17, Ui.MINT if i < 3 else Ui.SUB, true)
			n.draw_circle(Vector2(b.position.x + 66, ry - 6), 5.0, rt[2])
			Ui.text(n, Vector2(b.position.x + 80, ry), String(row.name), 17, col, row.you)
			Ui.right(n, b.end.x - 120, ry, "%d–%d" % [int(row.wins), int(row.losses)], 15, Ui.SUB)
			Ui.right(n, b.end.x - 26, ry, "%d" % int(row.rating), 17, col, true)
		ry += 30
