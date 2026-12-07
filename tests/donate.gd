extends SceneTree
## (sf134) DONATE on the home screen: its page explains the supporter pack (store.gd), and its button
## opens Google Play's payment sheet when billing is there (never unlocks anything by itself). Also
## the DAILY RUN card's line fits its card.
const Store = preload("res://scripts/store.gd")
const Ui = preload("res://scripts/ui_style.gd")
class BillingDouble extends RefCounted:
	var product := ""
	func purchase(id: String) -> Dictionary:
		product = id
		return {"response_code": 0}

var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func find(dash, caption: String):
	for b in dash.controls:
		if String(b.text).begins_with(caption): return b
	return null

func run_checks() -> void:
	Store.save_path = "user://donate-test-supporter-%d.cfg" % randi()
	Store.reset_cache()
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var dash = game.dashboard_node
	dash.navigate("settings")
	check(find(dash, "SUPPORT") == null, "Offline settings hide the purchase")
	dash.navigate("donate")
	check(dash.page == "settings" and not game.store.buy(), "Offline purchase cannot open")
	var billing := BillingDouble.new()
	game.store.client = billing
	game.store.status = "ready"
	game.store.changed.emit()
	check(find(dash, "SUPPORT") == null, "Wait for an actual product price")
	var listed := {"response_code": 0, "product_details": [{"product_id": Store.SUPPORTER_PACK, "one_time_purchase_offer_details": {"formatted_price": "NZ$4.99"}}]}
	game.store._on_details(listed)
	find(dash, "SUPPORT").pressed.emit()
	check(dash.page == "donate", "Priced product opens the purchase page")
	game.store._on_details({"response_code": 1})
	check(dash.page == "settings" and find(dash, "SUPPORT") == null, "Failed lookup withdraws the offer")
	game.store._on_details(listed)
	find(dash, "SUPPORT").pressed.emit()
	find(dash, "DONATE").pressed.emit()
	check(billing.product == Store.SUPPORTER_PACK and find(dash, "DONATE").disabled, "Purchase starts once")
	check(not Store.is_supporter(), "Starting the purchase grants nothing")
	Store.set_supporter(true)
	game.store.changed.emit()
	check(find(dash, "THANK YOU").disabled, "Existing supporter is thanked")
	Store.set_supporter(false)
	dash.navigate("home")
	# --- The DAILY RUN card's second line fits the card, whatever the streak (sf156: on CHALLENGES).
	dash.navigate("challenges")
	var fits := true
	var seen: Array = []
	for streak in [0, 1, 9, 12, 365]:
		for done in [false, true]:
			game.profile.daily_streak = streak
			game.profile.daily_last = game.Daily.today() if done else (game.Daily.today() - 1 if streak > 0 else 0)
			dash.navigate("challenges")
			var daily = find(dash, "DAILY RUN")
			seen.append(daily.sub)
			if Ui.width(daily.sub, 16) > daily.size.x - 88 - 10: fits = false
	check(fits, "The daily card's line always fits (%s)" % [seen])
	game.queue_free()
	await process_frame
	print("Donate checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)
