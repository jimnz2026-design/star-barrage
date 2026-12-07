extends RefCounted
## Frame times, as the player feels them: the wall-clock time between rendered frames (script,
## physics, rendering and the GPU all included), recorded per moment of play so the spikes show
## where they happen, not just the average:
##   entrance: a boss's entrance (until it has arrived)
##   super:    a boss's super attack
##   boss:     the rest of a boss fight
##   waves:    everything else in flight (waves, barrages)
## The FRAME STATS overlay (title-screen button, F3 on desktop) shows them live; a report of each
## sector is written to user://frame_stats.txt either way.

const CONTEXTS := ["entrance", "super", "boss", "waves"]
## Where each frame's time goes (sf66), averaged per moment of play:
##   logic:  the game's simulation (every step run this frame), ms
##   steps:  simulation steps this frame (above 1: the game is catching up after a slow frame)
##   draw:   building the 2D picture (the game's, the monsters' and the background's drawing), ms
##   render: the renderer's CPU time (the screen, plus the 3D boss's view), ms
##   gpu:    the graphics chip's time for the same (0 if the phone does not report it), ms
##   calls:  draw calls
const COSTS := ["logic", "steps", "draw", "render", "gpu", "calls"]
## The drawing scripts add their _draw time here (µs); the game reads and clears it each frame.
static var draw_us := 0
## (Benchmarks only: time by section, µs, when `profiling` is on.)
static var profiling := false
static var sections := {}
static func section(name: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	if profiling: sections[name] = int(sections.get(name, 0)) + now - t0
	return now
## A frame this long or longer is a spike (it shows as a visible stutter at 60 fps).
const SPIKE_MS := 33.4
## Frames longer than this are pauses (the app in the background, a debugger), not stutter.
const IGNORE_MS := 1000.0
const KEEP := 20000

var times := {}
var last_us := 0
## The last few seconds of every frame (for the live overlay).
var recent := PackedFloat32Array()
## Per moment of play: the sums of each cost and the frame count ("n").
var costs := {}
## The last second or so of costs (for the live overlay).
var recent_costs := []

func _init() -> void:
	reset()

func reset() -> void:
	times.clear()
	for c in CONTEXTS: times[c] = PackedFloat32Array()
	recent = PackedFloat32Array()
	costs.clear()
	recent_costs.clear()
	last_us = 0

## Records the frame just finished under `context`. Call once per rendered frame while in flight.
func tick(context: String) -> void:
	var now := Time.get_ticks_usec()
	if last_us > 0:
		var ms := (now - last_us) / 1000.0
		if ms < IGNORE_MS: add(context, ms)
	last_us = now

func add(context: String, ms: float) -> void:
	var a: PackedFloat32Array = times[context]
	if a.size() < KEEP: a.append(ms)
	times[context] = a
	recent.append(ms)
	if recent.size() > 300: recent = recent.slice(recent.size() - 240)

## Records where the last frame's time went (a dictionary of COSTS).
func add_cost(context: String, c: Dictionary) -> void:
	var sum: Dictionary = costs.get(context, {"n": 0})
	for k in COSTS: sum[k] = float(sum.get(k, 0.0)) + float(c.get(k, 0.0))
	sum.n = int(sum.n) + 1
	costs[context] = sum
	recent_costs.append(c)
	if recent_costs.size() > 90: recent_costs = recent_costs.slice(recent_costs.size() - 60)

## The average of a list of cost dictionaries (or of a sum with its "n").
static func average(list: Array) -> Dictionary:
	var out := {}
	for k in COSTS: out[k] = 0.0
	for c in list:
		for k in COSTS: out[k] += float(c.get(k, 0.0))
	for k in COSTS: out[k] /= maxf(1.0, list.size())
	return out

func context_cost(context: String) -> Dictionary:
	var sum: Dictionary = costs.get(context, {"n": 0})
	var out := {}
	for k in COSTS: out[k] = float(sum.get(k, 0.0)) / maxf(1.0, float(sum.n))
	return out

static func cost_line(c: Dictionary) -> String:
	return "logic %4.1f ms (%.1f steps)  draw %4.1f  render %4.1f  gpu %s  calls %d" % [c.logic, c.steps, c.draw, c.render, ("%4.1f" % c.gpu) if c.gpu > 0.0 else " n/a", roundi(c.calls)]

## Skips the next frame's time (after a pause, a loading step or a card screen).
func skip() -> void:
	last_us = 0

## {n, avg, p99, worst, spikes} for a list of frame times (ms).
static func summarize(a: PackedFloat32Array) -> Dictionary:
	if a.is_empty(): return {"n": 0, "avg": 0.0, "p99": 0.0, "worst": 0.0, "spikes": 0}
	var s := a.duplicate()
	s.sort()
	var total := 0.0
	var spikes := 0
	for ms in s:
		total += ms
		if ms >= SPIKE_MS: spikes += 1
	return {"n": s.size(), "avg": total / s.size(), "p99": s[mini(s.size() - 1, int(s.size() * 0.99))], "worst": s[s.size() - 1], "spikes": spikes}

func summary(context: String) -> Dictionary:
	return summarize(times[context])

func all_frames() -> PackedFloat32Array:
	var a := PackedFloat32Array()
	for c in CONTEXTS: a.append_array(times[c])
	return a

## One line per moment of play, for the report.
func report(title: String) -> String:
	var lines := [title]
	var every := summarize(all_frames())
	lines.append("  all       %s" % line(every))
	for c in CONTEXTS:
		var s := summary(c)
		if s.n > 0:
			lines.append("  %-9s %s" % [c, line(s)])
			if costs.has(c): lines.append("            %s" % cost_line(context_cost(c)))
	return "\n".join(lines)

static func line(s: Dictionary) -> String:
	return "%5d frames  avg %5.1f ms  p99 %5.1f ms  worst %6.1f ms  spikes(>=33ms) %d" % [s.n, s.avg, s.p99, s.worst, s.spikes]

## Adds the report to user://frame_stats.txt (the newest reports first, the last 30 kept).
func save(title: String, path: String = "user://frame_stats.txt") -> void:
	if all_frames().is_empty(): return
	var old := ""
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null: old = f.get_as_text()
	var blocks := old.split("\n\n", false)
	var keep := [report(title)]
	for i in range(mini(blocks.size(), 29)): keep.append(blocks[i])
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w != null: w.store_string("\n\n".join(keep) + "\n")
