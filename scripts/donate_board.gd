extends RefCounted
## (sf134, Jim: "Put donate button on homescreen") The DONATE page on the title dashboard. A donation
## is the supporter pack (store.gd): one optional purchase through Google Play (Play's rules: an app
## installed from Play takes payments for itself only through Play Billing, so no PayPal/Ko-fi link).
## As a thank-you it unlocks every hull and companion and gives every ad reward without the ad. The
## dashboard adds BACK and the DONATE button; this only draws.
const Ui = preload("res://scripts/ui_style.gd")
const Store = preload("res://scripts/store.gd")
const CARD := Rect2(100, 196, 1080, 250)
const HEART := Color("ff8fa3")

static func draw(n: CanvasItem, store: Node) -> void:
	var supporter := Store.is_supporter()
	var c := CARD
	Ui.panel(n, c, Ui.CARD, Color(HEART, 0.55) if supporter else Ui.LINE)
	Ui.icon(n, "heart", c.position + Vector2(44, 52), 14.0, HEART)
	Ui.text(n, c.position + Vector2(76, 62), "THANK YOU, SUPPORTER" if supporter else "SUPPORT STAR BARRAGE", 26, Ui.TEXT, true)
	var lines := ["Your donation keeps new worlds and bosses coming. Thank you!"] if supporter else ["STAR BARRAGE is an independent game. A one-time donation through Google Play", "helps keep new worlds and bosses coming."]
	for i in range(lines.size()):
		Ui.text(n, c.position + Vector2(30, 104 + i * 26), lines[i], 18, Ui.SUB)
	# What a donation gives, as a thank-you (everything here can also be earned by playing).
	var gifts := [["check", "Every hull and companion unlocked (24 looks)"], ["play", "Every ad reward, without watching the ad"], ["star", "All of it can still be earned by playing: donating is optional"]]
	for i in range(gifts.size()):
		var y := c.position.y + 166 + i * 28
		Ui.icon(n, gifts[i][0], Vector2(c.position.x + 42, y - 6), 8.0, Ui.MINT if i < 2 else Ui.FAINT)
		Ui.text(n, Vector2(c.position.x + 62, y), gifts[i][1], 17, Ui.TEXT if i < 2 else Ui.SUB)
	if store != null and not String(store.price).is_empty() and not supporter:
		Ui.right(n, c.end.x - 30, c.position.y + 62, store.price, 26, Ui.GOLD, true)

## The DONATE button's caption.
static func caption(store: Node) -> String:
	if Store.is_supporter(): return "THANK YOU  ·  SUPPORTER"
	if store != null and store.available() and not String(store.price).is_empty(): return "DONATE  ·  %s" % store.price
	return "DONATE"
