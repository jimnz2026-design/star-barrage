extends RefCounted
## (sf116) The BOSS RUSH page on the title dashboard: this week's boss in its final form, when the
## week turns over, your best time, the week's three shared skill offers, and the practice board
## (boss_rush.gd). The dashboard adds the BACK and START buttons; this only draws.
const BossRush = preload("res://scripts/boss_rush.gd")
const Daily = preload("res://scripts/daily.gd")
const Skills = preload("res://scripts/skills.gd")
const Ui = preload("res://scripts/ui_style.gd")
const STATUES := [preload("res://assets/map-boss-warden.png"), preload("res://assets/map-boss-bloat.png"), preload("res://assets/map-boss-orrery.png"), preload("res://assets/map-boss-harvester.png"), preload("res://assets/map-boss-veilwing.png"), preload("res://assets/map-boss-mirror.png"), preload("res://assets/map-boss-golem.png"), preload("res://assets/map-boss-snowman.png"), preload("res://assets/map-boss-leviathan.png"), preload("res://assets/map-boss-phoenix.png"), preload("res://assets/map-boss-colossus.png"), preload("res://assets/map-boss-mammoth.png"), preload("res://assets/map-boss-mantis.png"), preload("res://assets/map-boss-keelsaw.png"), preload("res://assets/map-boss-cantor.png"), preload("res://assets/map-boss-kilnray.png"), preload("res://assets/map-boss-strix.png"), preload("res://assets/map-boss-djinn.png")]
const WORLD_NAMES := ["THE HIVE", "THE DROWNED MOON", "THE HOLLOW MOON", "THE FOUNDRY", "THE SILK DEEP", "THE MIRROR REACH", "THE MOLTEN CRAG", "THE FROZEN WASTE", "THE ABYSSAL TRENCH", "THE EMBER SKY", "THE IRON FRONT", "THE WHITE STEPPE", "THE THORN GARDEN", "THE WRECK SHOALS", "THE SINGING FEN", "THE GLASSWORKS", "THE RIME FOREST", "THE GLASS SEA"]
const BOSS_CARD := Rect2(100, 196, 540, 380)
const BOARD_CARD := Rect2(670, 196, 510, 380)
## Board rows shown (the top ones, then your own row if it is further down).
const TOP_ROWS := 9

static func draw(n: CanvasItem, best: float, paid: bool) -> void:
	var day := Daily.today()
	var w := BossRush.week(day)
	var wd := BossRush.world(w)
	var left := BossRush.days_left(day)
	Ui.text(n, Vector2(330, 166), "A new boss every Monday  ·  %s" % ("last day" if left <= 1 else "%d days left" % left), 18, Ui.SUB)
	# The boss: its statue, its final form's name, its world, your best and the week's prize.
	var c := BOSS_CARD
	Ui.panel(n, c, Ui.CARD, Ui.LINE)
	var statue: Texture2D = STATUES[wd - 1]
	var box := Rect2(c.position + Vector2(18, 18), Vector2(200, 200))
	var k := minf(box.size.x / statue.get_width(), box.size.y / statue.get_height())
	var sz := statue.get_size() * k
	n.draw_texture_rect(statue, Rect2(box.get_center() - sz * 0.5, sz), false)
	var tx := c.position.x + 236
	Ui.text(n, Vector2(tx, c.position.y + 52), "THIS WEEK", 15, Ui.FAINT, true)
	Ui.text(n, Vector2(tx, c.position.y + 88), BossRush.boss_name(w), 27 if BossRush.boss_name(w).length() < 15 else 23, Ui.TEXT, true)
	Ui.text(n, Vector2(tx, c.position.y + 116), "%s  ·  FINAL FORM" % WORLD_NAMES[wd - 1], 15, Ui.SUB)
	Ui.text(n, Vector2(tx, c.position.y + 158), "YOUR BEST", 15, Ui.FAINT, true)
	Ui.text(n, Vector2(tx, c.position.y + 192), BossRush.clock(best) if best > 0.0 else "No time yet", 30 if best > 0.0 else 22, Ui.GOLD if best > 0.0 else Ui.SUB, true)
	Ui.text(n, Vector2(tx, c.position.y + 222), "Paid this week" if paid else "First kill this week: +%d shards" % BossRush.REWARD, 16, Ui.SUB if paid else Ui.GOLD)
	# The week's picks: the same three offers for every pilot; one skill from each.
	Ui.text(n, Vector2(c.position.x + 22, c.position.y + 256), "THE WEEK'S PICKS  ·  ONE FROM EACH ROW", 15, Ui.FAINT, true)
	var offers := BossRush.offers(w)
	for i in range(offers.size()):
		var names: Array = offers[i].map(func(id): return String(Skills.SKILLS[id].name))
		Ui.text(n, Vector2(c.position.x + 22, c.position.y + 288 + i * 28), "%d   %s" % [i + 1, "   ·   ".join(names)], 16, Ui.TEXT)
	# The board.
	var b := BOARD_CARD
	Ui.panel(n, b, Ui.CARD, Ui.LINE)
	Ui.text(n, b.position + Vector2(22, 38), "PRACTICE BOARD", 17, Ui.TEXT, true)
	Ui.right(n, b.end.x - 22, b.position.y + 38, "Online rankings later", 14, Ui.FAINT)
	var rows: Array = []
	for r in BossRush.rivals(w): rows.append({"name": r.name, "time": float(r.time), "you": false})
	if best > 0.0:
		rows.append({"name": "YOU", "time": best, "you": true})
		rows.sort_custom(func(p, q): return p.time < q.time or (p.time == q.time and p.you))
	var mine := -1
	for i in range(rows.size()):
		if rows[i].you: mine = i
	var shown: Array = []
	for i in range(mini(TOP_ROWS, rows.size())): shown.append(i)
	if mine >= TOP_ROWS:
		shown[-1] = -1
		shown.append(mine)
	var y := b.position.y + 74
	for i in shown:
		if i < 0:
			Ui.text(n, Vector2(b.position.x + 30, y), "·  ·  ·", 16, Ui.FAINT)
		else:
			var row: Dictionary = rows[i]
			var col: Color = Ui.GOLD if row.you else Ui.TEXT
			if row.you: Ui.panel(n, Rect2(b.position.x + 12, y - 22, b.size.x - 24, 30), Color(Ui.GOLD, 0.12), Color(Ui.GOLD, 0.5), 6)
			Ui.text(n, Vector2(b.position.x + 26, y), "%d" % (i + 1), 17, Ui.MINT if i < 3 else Ui.SUB, true)
			Ui.text(n, Vector2(b.position.x + 74, y), String(row.name), 17, col, row.you)
			Ui.right(n, b.end.x - 26, y, BossRush.clock(row.time), 17, col, true)
		y += 30
	if best <= 0.0:
		Ui.text(n, Vector2(b.position.x + 22, b.end.y - 18), "Kill it to put your time on the board.", 15, Ui.SUB)
