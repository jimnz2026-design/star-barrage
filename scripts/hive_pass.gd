extends RefCounted
## The opening formations and swarm in World 1, Sector 1 of the Hive Trial.
const SWARM_ENTRY := 26.0
const SWARM_SECONDS := 11.0
const OPENING_END := 41.0
const BEATS := [0.7, 7.0, 15.2]
var beat := 0
var boss_at := OPENING_END

func fly(g) -> void:
	while beat < BEATS.size() and g.elapsed >= BEATS[beat]:
		match beat:
			0: formation(g, 225, 1)
			1: g.spawn("sentry", Vector2(1330, 470))
			2:
				g.spawn("sentry", Vector2(1340, 235))
				formation(g, 465, -1)
		beat += 1
	if g.surge_done: boss_at = minf(boss_at, g.elapsed + 3.0)

func formation(g, lane: float, bend: float) -> void:
	for i in range(4):
		g.spawn("scout", Vector2(1320 + i * 72, lane + bend * absi(2 - i) * 22))
