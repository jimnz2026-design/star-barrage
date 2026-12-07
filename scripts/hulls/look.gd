extends RefCounted
## (sf148) The base of every look a hull carries (hull.gd): its shots, each ARMORY supply and each
## skill. A look knows the hull it belongs to (its colours: hull.arsenal, hull.flames) and draws
## one thing; the game hands it itself (`g`) for what is going on (the player, the clock, the
## build, the batch `g.fx`). A new hull changes a look by giving its own subclass in the hull's
## setup() (see hulls/hull.gd).
## (Held weakly: the hull holds its looks, so a strong link back would keep both alive for ever.)
var _hull: WeakRef
var hull: RefCounted:
	get: return _hull.get_ref() as RefCounted

func _init(h: RefCounted) -> void:
	_hull = weakref(h)
