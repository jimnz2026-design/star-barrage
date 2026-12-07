extends Node
## (sf133, Jim: "How will i implement ads on the game?" then "yes, build it with test ads") Rewarded
## ads: an ad the player chooses to watch for a reward, never one forced on them. Two offers use it
## (game.gd): +50% on the shards a results screen just paid, and a free shield when the hull is low.
##
## Ads come from Google AdMob through Poing Studios' Godot AdMob plugin (addons/admob, v5.1.0),
## which needs the Android gradle build. Its scripts are loaded by path, only on Android when its
## native singleton is there, so the game runs the same without it (desktop, the iPad web build,
## the tests): no ad, and the offers are hidden.
##
## TEST ADS: the app id (project.godot admob/general/android/app_id) and REWARDED_UNIT below are
## Google's public test ids: they always show a "Test Ad" and pay nothing. For release, put the
## real ids from the AdMob console in both places. Never tap your own live ads.
##
## Consent: before any ad, Google's consent message (UMP) runs; in the EEA/UK it asks the player
## (required there). Its "privacy options" form can be reopened from SETTINGS when Google says so.
## A supporter (store.gd) gets every reward without an ad.
const Store = preload("res://scripts/store.gd")
const API := "res://addons/admob/gdscript/src/"
## Google's test rewarded unit for Android. Replace with the real unit at release.
const REWARDED_UNIT := "ca-app-pub-3940256099942544/5224354917"
const TEST_ADS := true
## The share a watched ad adds to a payout.
const BONUS_FRAC := 0.5
const BONUS_MIN := 5
## A failed load is tried again after this long (seconds), doubling up to RETRY_MAX.
const RETRY_MIN := 8.0
const RETRY_MAX := 120.0

## "unavailable" (no plugin), "consent", "loading", "ready", "showing", "waiting" (a failed load).
var status := "unavailable"
## (Tests, previews) an instant pretend ad: show() rewards at once.
var simulate := false
var ad: Object = null
var loader: Object = null
var load_callback: Object = null
var content_callback: Object = null
var reward_listener: Object = null
var on_reward := Callable()
var rewarded := false
var retry_in := 0.0
var retry_wait := RETRY_MIN
var privacy_required := false
var last_error := ""
signal changed
## An ad closed: whether it paid its reward.
signal finished(paid: bool)

static func native() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("PoingGodotAdMob")

func _ready() -> void:
	if not native(): return
	status = "consent"
	request_consent()

## Can an offer be made now (an ad loaded, a pretend one, or a supporter's free reward)?
func can_offer() -> bool:
	return simulate or Store.is_supporter() or (status == "ready" and ad != null)

## A full-screen ad is up (the game holds still under it).
func showing() -> bool:
	return status == "showing"

## The bonus a watched ad adds to `paid` shards.
static func bonus_for(paid: int) -> int:
	return maxi(BONUS_MIN, int(ceil(paid * BONUS_FRAC))) if paid > 0 else 0

## Shows an ad; `reward` is called once if it is watched through. A supporter is rewarded at once.
## Returns false if no ad is ready.
func watch(reward: Callable) -> bool:
	if Store.is_supporter() or simulate:
		reward.call()
		finished.emit(true)
		return true
	if status != "ready" or ad == null: return false
	on_reward = reward
	rewarded = false
	status = "showing"
	changed.emit()
	ad.show(reward_listener)
	return true

## --- consent (Google's User Messaging Platform) ----------------------------------------------------
func ump() -> GDScript:
	return load(API + "ump/api/UserMessagingPlatform.gd")

func request_consent() -> void:
	var params = load(API + "ump/core/ConsentRequestParameters.gd").new()
	ump().consent_information.update(params, _on_consent_info, _on_consent_info_failed)

func _on_consent_info() -> void:
	if ump().consent_information.get_is_consent_form_available():
		ump().load_consent_form(_on_consent_form, func(_e): start_ads())
	else:
		start_ads()

func _on_consent_info_failed(e) -> void:
	last_error = "consent: " + str(e.message if e != null else "")
	# (Google: ads may still be requested if consent was gathered on an earlier start.)
	start_ads()

func _on_consent_form(form) -> void:
	var info = ump().consent_information
	if int(info.get_consent_status()) == 2:  # ConsentStatus.REQUIRED
		form.show(func(_e): start_ads())
	else:
		start_ads()

## The SETTINGS button: Google's privacy options form (shown only where it is required).
func show_privacy_options() -> void:
	if native(): ump().show_privacy_options_form(func(_e): changed.emit())

## --- ads -----------------------------------------------------------------------------------------
func start_ads() -> void:
	if status != "consent": return
	var info = ump().consent_information
	privacy_required = int(info.get_privacy_options_requirement_status()) == 2  # REQUIRED
	# No ad while Google still needs the player's answer.
	if int(info.get_consent_status()) == 2:
		status = "waiting"
		retry_in = RETRY_MAX
		changed.emit()
		return
	load(API + "api/MobileAds.gd").initialize()
	reward_listener = load(API + "api/listeners/OnUserEarnedRewardListener.gd").new()
	reward_listener.on_user_earned_reward = _on_earned
	content_callback = load(API + "api/listeners/FullScreenContentCallback.gd").new()
	content_callback.on_ad_dismissed_full_screen_content = _on_closed
	content_callback.on_ad_failed_to_show_full_screen_content = func(e): _on_failed_to_show(e)
	load_callback = load(API + "api/listeners/RewardedAdLoadCallback.gd").new()
	load_callback.on_ad_loaded = _on_loaded
	load_callback.on_ad_failed_to_load = _on_load_failed
	load_ad()

func load_ad() -> void:
	if load_callback == null: return
	status = "loading"
	loader = load(API + "api/RewardedAdLoader.gd").new()
	loader.load(REWARDED_UNIT, load(API + "api/core/AdRequest.gd").new(), load_callback)
	changed.emit()

func _on_loaded(new_ad) -> void:
	ad = new_ad
	ad.full_screen_content_callback = content_callback
	status = "ready"
	retry_wait = RETRY_MIN
	changed.emit()

func _on_load_failed(e) -> void:
	last_error = "load: " + str(e.message if e != null else "")
	status = "waiting"
	retry_in = retry_wait
	retry_wait = minf(RETRY_MAX, retry_wait * 2.0)
	changed.emit()

func _on_earned(_item) -> void:
	# Paid as soon as Google says it was earned (the ad may still be on screen).
	if rewarded: return
	rewarded = true
	if on_reward.is_valid(): on_reward.call_deferred()

func _on_closed() -> void:
	var paid := rewarded
	on_reward = Callable()
	drop_ad()
	finished.emit(paid)
	load_ad()

func _on_failed_to_show(e) -> void:
	last_error = "show: " + str(e.message if e != null else "")
	on_reward = Callable()
	drop_ad()
	finished.emit(false)
	load_ad()

func drop_ad() -> void:
	if ad != null: ad.destroy()
	ad = null
	status = "loading"

func _process(delta: float) -> void:
	if status != "waiting": return
	retry_in -= delta
	if retry_in > 0.0: return
	if load_callback == null:
		# Still waiting for consent: ask Google again.
		status = "consent"
		request_consent()
	else:
		load_ad()
