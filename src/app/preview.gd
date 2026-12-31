## Preview: where guards and cameras are at an arbitrary tick, with no player involved. Powers the planning-phase
## "study the patrol" scrubber. Uses the same Guard/Camera classes as the simulation, so it can never disagree with it
## (a test compares every tick of every mission against the authoritative Simulation with an unseen player).
##
## snapshot() is CACHED: one pass advances guards/cameras once and stores every tick up to MAX_TICK, so dragging the slider
## is O(1) per event instead of re-simulating from tick 0 each time. snapshot_uncached() is the original reference
## implementation, kept so tests can prove the cache returns identical data.
extends RefCounted

const MAX_TICK := 120
static var _cache := {}   # cache key -> Array of snapshots indexed by tick

static func _key(mission) -> String:
	if not mission.has_meta("preview_key"):
		mission.set_meta("preview_key", "%s|%d" % [mission.id, mission.data.hash()])
	return mission.get_meta("preview_key")

static func clear_cache() -> void:
	_cache.clear()

static func cache_size() -> int:
	return _cache.size()

static func _build(mission) -> Array:
	var guards: Array = mission.make_guards()
	var cams: Array = mission.make_cameras()
	var out: Array = []
	for tick in MAX_TICK + 1:
		var gs := []
		for g in guards:
			gs.append(g.snapshot())
		var cs := []
		for c in cams:
			cs.append(c.snapshot())
		out.append({"tick": tick, "guards": gs, "cameras": cs})
		for g in guards:
			g.advance(mission.grid)
		for c in cams:
			c.advance()
	return out

## Returns a fresh copy (callers add the player and filter fields).
static func snapshot(mission, tick: int) -> Dictionary:
	if tick < 0 or tick > MAX_TICK:
		return snapshot_uncached(mission, maxi(tick, 0))
	var k := _key(mission)
	if not _cache.has(k):
		_cache[k] = _build(mission)
	return _cache[k][tick].duplicate(true)

static func snapshot_uncached(mission, tick: int) -> Dictionary:
	var guards: Array = mission.make_guards()
	var cams: Array = mission.make_cameras()
	for i in tick:
		for g in guards:
			g.advance(mission.grid)
		for c in cams:
			c.advance()
	var gs := []
	for g in guards:
		gs.append(g.snapshot())
	var cs := []
	for c in cams:
		cs.append(c.snapshot())
	return {"tick": tick, "guards": gs, "cameras": cs}
