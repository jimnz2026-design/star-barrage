extends Node
## (sf131, Jim: "Achievements + donation") SUPPORT THE GAME: one optional purchase, the supporter pack
## (Google Play product SUPPORTER_PACK, a one-time in-app product), that unlocks every hull and
## companion at once (unlocks.gd). Everything it unlocks can also be earned by playing.
##
## Payments go only through Google Play Billing (Play's rules for digital items): this uses the
## GodotGooglePlayBilling addon's BillingClient when the build has it (addons/GodotGooglePlayBilling,
## a gradle build, the product set up in the Play Console, the app installed from Play). Without it
## (the current APK, desktop, the web build) the support button says it is not available yet, and
## nothing is ever unlocked without a completed, acknowledged purchase.
##
## The supporter flag is kept in its own small file (user://supporter.cfg), apart from the pilot's
## save; on every start with billing Play's own record is read again (query_purchases), so a
## reinstall restores it. (Looks it already granted stay granted.)
const SUPPORTER_PACK := "supporter_pack"
const SAVE := "user://supporter.cfg"
## Google Play's codes (BillingResponseCode.OK, PurchaseState.PURCHASED).
const RESPONSE_OK := 0
const PURCHASED := 1

## "unavailable" (no billing in this build), "connecting", "ready", "buying", "error".
var status := "unavailable"
## The pack's price as Play shows it (e.g. "NZ$4.99"), once known.
var price := ""
## A line for the loadout to show (thanks, an error...).
var message := ""
var client: Object = null
signal changed

static var _loaded := false
static var _supporter := false
## (Tests) another file for the flag.
static var save_path := SAVE

static func is_supporter() -> bool:
	if not _loaded:
		_loaded = true
		var cfg := ConfigFile.new()
		if cfg.load(save_path) == Error.OK: _supporter = bool(cfg.get_value("store", "supporter", false))
	return _supporter

static func set_supporter(on: bool) -> void:
	_loaded = true
	_supporter = on
	var cfg := ConfigFile.new()
	cfg.set_value("store", "supporter", on)
	cfg.save(save_path)

## (Tests) forget the cached flag.
static func reset_cache() -> void:
	_loaded = false
	_supporter = false

## Whether this build can take a purchase at all.
func available() -> bool:
	return client != null

func can_purchase() -> bool:
	return available() and status == "ready" and not price.strip_edges().is_empty() and not is_supporter()

func _ready() -> void:
	var path := billing_script()
	if path.is_empty(): return
	client = load(path).new()
	if client is Node: add_child(client)
	client.connect("connected", _on_connected)
	client.connect("connect_error", _on_connect_error)
	client.connect("query_product_details_response", _on_details)
	client.connect("query_purchases_response", _on_purchases)
	client.connect("on_purchase_updated", _on_purchases)
	client.connect("acknowledge_purchase_response", _on_acknowledged)
	status = "connecting"
	client.start_connection()

## The addon's BillingClient script, if the project has it (a global class), else "".
static func billing_script() -> String:
	for c in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == "BillingClient": return String(c.get("path", ""))
	return ""

## Starts the purchase (Play shows its own payment sheet). Returns false if it cannot start.
func buy() -> bool:
	if not can_purchase(): return false
	status = "buying"
	var r = client.purchase(SUPPORTER_PACK)
	if r is Dictionary and int(r.get("response_code", RESPONSE_OK)) != RESPONSE_OK:
		status = "ready"
		message = "The purchase could not start."
		changed.emit()
		return false
	changed.emit()
	return true

func _on_connected() -> void:
	price = ""
	status = "ready"
	# The product's price for the button, and what Play says this account already owns.
	client.query_product_details(PackedStringArray([SUPPORTER_PACK]), inapp())
	client.query_purchases(inapp())
	changed.emit()

func _on_connect_error(_code: int, _msg: String) -> void:
	status = "error"
	message = "Google Play is not reachable right now."
	changed.emit()

func _on_details(r: Dictionary) -> void:
	price = ""
	if int(r.get("response_code", -1)) != RESPONSE_OK:
		changed.emit()
		return
	for d in r.get("product_details", []):
		if String(d.get("product_id", "")) != SUPPORTER_PACK: continue
		var one = d.get("one_time_purchase_offer_details", {})
		if one is Dictionary: price = String(one.get("formatted_price", ""))
	changed.emit()

## Purchases Play reports (the account's record on start, or a purchase just made).
func _on_purchases(r: Dictionary) -> void:
	if status == "buying": status = "ready"
	if int(r.get("response_code", -1)) != RESPONSE_OK:
		# (1: the player cancelled; anything else: say so.)
		message = "" if int(r.get("response_code", -1)) == 1 else "The purchase did not go through."
		changed.emit()
		return
	var owns := false
	for pur in r.get("purchases", []):
		if not Array(pur.get("product_ids", [])).has(SUPPORTER_PACK): continue
		if int(pur.get("purchase_state", 0)) != PURCHASED: continue
		owns = true
		if not bool(pur.get("is_acknowledged", false)): client.acknowledge_purchase(String(pur.get("purchase_token", "")))
	if owns and not is_supporter():
		set_supporter(true)
		message = "Thank you for supporting STAR BARRAGE! Every hull and companion is yours."
	changed.emit()

func _on_acknowledged(_r: Dictionary) -> void:
	changed.emit()

## BillingClient.ProductType.INAPP, read from the addon's class (0 if it cannot be read).
func inapp() -> int:
	var pt = client.get("ProductType") if client != null else null
	if pt is Dictionary and pt.has("INAPP"): return int(pt.INAPP)
	return 0
