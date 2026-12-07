extends RefCounted
## Graphics quality, HIGH or LOW (the GRAPHICS button on the title screen, G on desktop; saved
## with the pilot). LOW is for phones that struggle: the 3D bosses render at a lower resolution
## without antialiasing, and every particle effect is thinned. The game plays the same on both:
## nothing that can hurt the ship, nor any warning, is ever thinned, and random numbers are drawn
## the same way on both.

static var low := false

## The 3D bosses' render resolution (a share of the 1280×720 playfield) and their antialiasing.
const LOW_VIEW_SCALE := 0.6

static func view_scale() -> float:
	return LOW_VIEW_SCALE if low else 1.0

static func msaa() -> Viewport.MSAA:
	return Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X

## A particle count or cap for this quality (LOW halves it, keeping at least one).
static func particles(n: int) -> int:
	return maxi(1, (n + 1) / 2) if low else n

## Thins a particle effect on LOW: true for every other particle (drop the one just made).
## Particles are made first and dropped after, so the random numbers drawn (and so the game's
## randomness) are the same on both settings.
static var made := 0
static func drop() -> bool:
	if not low: return false
	made += 1
	return made % 2 == 0

static func label() -> String:
	return "LOW" if low else "HIGH"
