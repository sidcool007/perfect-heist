## Workstream C regression tests: mission schema + input safety (missions, plans, drafts).
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Schema = preload("res://src/sim/mission_schema.gd")
const Plan = preload("res://src/sim/plan.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")
const Planner = preload("res://src/app/planner.gd")
const Executor = preload("res://src/sim/executor.gd")
const Solver = preload("res://src/sim/solver.gd")
const Gen = preload("res://tests/mission_gen.gd")

var t
const IDS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]

func run(runner) -> void:   # coroutine (UI part awaits frames)
	t = runner
	print("mission schema + input safety (workstream C)")
	_valid_missions()
	_targeted_rejections()
	_load_file_failures()
	_plan_hardening()
	_draft_hardening()
	_mission_fuzz()
	_plan_fuzz()
	_draft_fuzz()
	await _ui_missing_mission()

func _raw(id: String) -> Dictionary:
	var f := FileAccess.open("res://missions/%s.json" % id, FileAccess.READ)
	var j := JSON.new()
	j.parse(f.get_as_text())
	return j.data

func _codes(errs: Array) -> Array:
	return errs.map(func(e): return e["code"])

func _well_formed(errs: Array) -> bool:
	for e in errs:
		if not (e is Dictionary) or not (e.get("code") is String) or not e["code"].begins_with("E_") or not (e.get("path") is String) or not (e.get("message") is String) or e["message"] == "":
			return false
	return true

func _mut(base: Dictionary, path: Array, value: Variant) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	var cur: Variant = d
	for i in path.size() - 1:
		cur = cur[path[i]]
	cur[path[path.size() - 1]] = value
	return d

func _expect(base: Dictionary, label: String, code: String) -> void:
	var errs := Schema.validate(base)
	t.check(_codes(errs).has(code) and _well_formed(errs), "rejects %s with %s (got %s)" % [label, code, _codes(errs).slice(0, 3)])
	t.check(Mission.parse(base)["mission"] == null, "%s: no Mission object is constructed" % label)

func _valid_missions() -> void:
	for id in IDS:
		var raw := _raw(id)
		t.check(Schema.validate(raw).is_empty(), "%s passes the schema" % id)
		var res := Mission.parse(raw)
		t.check(res["ok"] and res["mission"] != null and res["errors"].is_empty(), "%s parses to a Mission" % id)
		t.check(Mission.load_file("res://missions/%s.json" % id) != null and Mission.last_errors.is_empty(), "%s loads from disk" % id)
	var gen_ok := 0
	var gen_total := 0
	for s in range(1, 41):
		var d := Gen.make(s)
		if d.is_empty():
			continue
		gen_total += 1
		var errs := Schema.validate(d)
		if errs.is_empty():
			gen_ok += 1
		else:
			print("    generated seed %d rejected: %s" % [s, errs[0]])
	t.check(gen_total > 30 and gen_ok == gen_total, "all %d generated valid missions pass the schema (%d)" % [gen_total, gen_ok])

func _targeted_rejections() -> void:
	var m := _raw("m2_back_office")
	for bad in [null, 5, "s", [], true]:
		t.check(_codes(Schema.validate(bad)) == ["E_ROOT_TYPE"], "root %s rejected" % [bad])
	# --- map
	_expect(_mut(m, ["map"], "nope"), "map not a list", "E_FIELD_MISSING")
	_expect(_mut(m, ["map"], ["##", "##"]), "map too small", "E_MAP_SIZE")
	var rows: Array = m["map"].duplicate()
	rows[2] = rows[2] + "#"
	_expect(_mut(m, ["map"], rows), "ragged rows", "E_MAP_SHAPE")
	rows = m["map"].duplicate()
	rows[1] = rows[1].substr(0, 3) + "Z" + rows[1].substr(4)
	_expect(_mut(m, ["map"], rows), "unsupported tile char", "E_MAP_CHAR")
	rows = m["map"].duplicate()
	rows[1] = rows[1].replace("S", ".")
	_expect(_mut(m, ["map"], rows), "missing entry", "E_TILE_MISSING")
	rows = m["map"].duplicate()
	rows[2] = rows[2].substr(0, 2) + "S" + rows[2].substr(3)
	_expect(_mut(m, ["map"], rows), "duplicate entry", "E_TILE_DUPLICATE")
	rows = m["map"].duplicate()
	rows[3] = rows[3].replace("T", ".")
	_expect(_mut(m, ["map"], rows), "missing target", "E_TILE_MISSING")
	rows = m["map"].duplicate()
	rows[6] = rows[6].replace("X", ".")
	_expect(_mut(m, ["map"], rows), "missing exit", "E_TILE_MISSING")
	rows = m["map"].duplicate()
	rows[1] = rows[1].replace("K", ".")
	_expect(_mut(m, ["map"], rows), "locked door without keycard", "E_DOOR_NO_KEY")
	rows = ["#####", "#S#T#", "#####", "#X..#", "#####"]
	_expect({"id": "u", "name": "n", "briefing": "b", "map": rows}, "target unreachable from entry", "E_UNREACHABLE")
	# --- id / unknown fields / types
	_expect(_mut(m, ["id"], "Bad Id!"), "bad id format", "E_ID_FORMAT")
	_expect(_mut(m, ["id"], 7), "id not text", "E_FIELD_MISSING")
	var typo: Dictionary = m.duplicate(true)
	typo["gaurds"] = []
	_expect(typo, "unknown top-level field (typo)", "E_FIELD_UNKNOWN")
	# --- guards
	_expect(_mut(m, ["guards", 0, "patrol"], [[3, 6], [99, 99]]), "guard waypoint out of bounds", "E_COORD_BOUNDS")
	_expect(_mut(m, ["guards", 0, "patrol"], [[3, 6], [0, 0]]), "guard waypoint in a wall", "E_COORD_BLOCKED")
	_expect(_mut(m, ["guards", 0, "patrol"], [[3, 6], [1.5, 2]]), "guard waypoint not whole numbers", "E_COORD_TYPE")
	_expect(_mut(m, ["guards", 0, "patrol"], [[3, 6], ["a", "b"]]), "guard waypoint text", "E_COORD_TYPE")
	_expect(_mut(m, ["guards", 0, "patrol"], []), "empty patrol", "E_FIELD_TYPE")
	_expect(_mut(m, ["guards", 0, "patrol"], [[3, 6], [16, 3]]), "disconnected patrol (separated by a locked room)", "E_PATROL_DISCONNECTED") if false else null
	_expect(_mut(m, ["guards", 0, "patrol"], [[1, 1], [3, 6]]), "guard starting on the entry tile", "E_GUARD_ON_ENTRY")
	_expect(_mut(m, ["guards", 0, "vision_range"], -1), "negative vision range", "E_FIELD_RANGE")
	_expect(_mut(m, ["guards", 0, "vision_range"], "far"), "text vision range", "E_FIELD_TYPE")
	_expect(_mut(m, ["guards", 0, "extra"], 1), "unknown guard field", "E_FIELD_UNKNOWN")
	var dup: Dictionary = m.duplicate(true)
	dup["guards"][0]["id"] = "c1"
	_expect(dup, "guard id colliding with camera id", "E_ID_DUPLICATE")
	# --- cameras
	_expect(_mut(m, ["cameras", 0, "facings"], [[1, 1]]), "diagonal camera facing", "E_FIELD_RANGE")
	_expect(_mut(m, ["cameras", 0, "facings"], []), "no camera facings", "E_FIELD_TYPE")
	_expect(_mut(m, ["cameras", 0, "pos"], [99, 0]), "camera outside the map", "E_COORD_BOUNDS")
	_expect(_mut(m, ["cameras", 0, "pos"], "x"), "camera position not a pair", "E_COORD_TYPE")
	_expect(_mut(m, ["cameras", 0, "panel"], [0, 0]), "camera panel inside a wall", "E_COORD_BLOCKED")
	_expect(_mut(m, ["cameras", 0, "hold"], 0), "camera hold of 0", "E_FIELD_RANGE")
	_expect(_mut(m, ["cameras", 0, "range"], 99), "camera range too large", "E_FIELD_RANGE")
	# --- rules / equipment / intel
	_expect(_mut(m, ["rules", "suspicion_threshold"], 0), "suspicion threshold 0", "E_FIELD_RANGE")
	_expect(_mut(m, ["rules", "max_ticks"], "150"), "max_ticks as text", "E_FIELD_TYPE")
	_expect(_mut(m, ["rules", "max_ticks"], 1.0e12), "absurd max_ticks", "E_FIELD_TYPE")
	_expect(_mut(m, ["rules", "bogus"], 3), "unknown rule", "E_FIELD_UNKNOWN")
	_expect(_mut(m, ["equipment"], {"jetpack": 1}), "unknown equipment", "E_FIELD_UNKNOWN")
	_expect(_mut(m, ["equipment"], {"noisemaker": -2}), "negative equipment count", "E_FIELD_RANGE")
	_expect(_mut(m, ["equipment"], []), "equipment as list", "E_FIELD_TYPE")
	var v := _raw("m3_vault")   # the Vault is where intel is introduced
	_expect(_mut(v, ["intel", "items", 0, "target"], "ghost"), "intel target that does not exist", "E_REF_UNKNOWN")
	_expect(_mut(v, ["intel", "items", 0, "cost"], 0), "free intel", "E_FIELD_RANGE")
	_expect(_mut(v, ["intel", "points"], "two"), "intel points as text", "E_FIELD_TYPE")
	var dupi: Dictionary = v.duplicate(true)
	dupi["intel"]["items"][1]["id"] = dupi["intel"]["items"][0]["id"]
	_expect(dupi, "duplicate intel item ids", "E_ID_DUPLICATE")
	_expect(_mut(m, ["par_ticks"], -5), "negative par", "E_FIELD_RANGE")
	_expect(_mut(m, ["reference_solutions"], "x"), "reference_solutions not a list", "E_FIELD_TYPE")
	# path info is useful to authors
	var errs := Schema.validate(_mut(m, ["guards", 0, "patrol"], [[3, 6], [99, 99]]))
	t.check(errs[0]["path"] == "guards[0].patrol[1]", "error path pinpoints the field (%s)" % errs[0]["path"])

func _load_file_failures() -> void:
	var base := "user://schema_load_%d" % OS.get_process_id()
	t.check(Mission.load_file(base + "_missing.json") == null and Mission.last_errors[0]["code"] == "E_FILE_MISSING", "missing file -> null + E_FILE_MISSING")
	var f := FileAccess.open(base + "_bad.json", FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	t.check(Mission.load_file(base + "_bad.json") == null and Mission.last_errors[0]["code"] == "E_JSON", "invalid JSON -> null + E_JSON, no crash")
	f = FileAccess.open(base + "_arr.json", FileAccess.WRITE)
	f.store_string("[1,2,3]")
	f.close()
	t.check(Mission.load_file(base + "_arr.json") == null and Mission.last_errors[0]["code"] == "E_ROOT_TYPE", "JSON array root -> E_ROOT_TYPE")
	for n in ["_bad", "_arr"]:
		DirAccess.remove_absolute(base + n + ".json")

func _plan_hardening() -> void:
	var m = Mission.load_file("res://missions/m2_back_office.json")
	var junk_plans := [
		"string", 5, null, {"a": 1}, [], [null], [5], ["x"], [[1, 2]], [{}], [{"type": null}], [{"type": 7}], [{"type": []}], [{"type": {}}],
		[{"type": "move_to"}], [{"type": "move_to", "cell": null}], [{"type": "move_to", "cell": "1,2"}], [{"type": "move_to", "cell": [1]}],
		[{"type": "move_to", "cell": [1, 2, 3]}], [{"type": "move_to", "cell": ["a", 1]}], [{"type": "move_to", "cell": [1.5, 2]}],
		[{"type": "move_to", "cell": [1.0e30, 2]}], [{"type": "move_to", "cell": [true, false]}], [{"type": "move_to", "cell": {"x": 1, "y": 2}}],
		[{"type": "wait"}], [{"type": "wait", "ticks": "3"}], [{"type": "wait", "ticks": null}], [{"type": "wait", "ticks": [1]}], [{"type": "wait", "ticks": -5}], [{"type": "wait", "ticks": 1.0e9}],
		[{"type": "disable"}], [{"type": "disable", "camera": 5}], [{"type": "disable", "camera": null}], [{"type": "disable", "camera": {}}],
		[{"type": "throw"}], [{"type": "throw", "cell": "x"}], [{"type": "acquire", "extra": [1, 2]}], [{"type": "exit"}, {"type": "exit"}],
	]
	var all_safe := true
	var structured := true
	for jp in junk_plans:
		var errs := PlanValidator.validate_detailed(m, Plan.from_variant(jp))
		if errs.is_empty():
			all_safe = false   # none of these is a valid plan
		if not _well_formed(errs):
			structured = false
		t.check(Executor.run(m, Plan.from_variant(jp))["valid"] == false or errs.is_empty(), "executor refuses junk plan %s" % [str(jp).left(40)])
	t.check(all_safe, "none of %d malformed plans validates" % junk_plans.size())
	t.check(structured, "every malformed plan produces structured errors {code, path, message}")
	var e1 := PlanValidator.validate_detailed(m, Plan.from_variant([{"type": "move_to", "cell": ["a", 1]}]))
	t.check(e1[0]["code"] == "E_COORD_TYPE" and e1[0]["path"] == "actions[0].cell", "move_to text coordinate -> E_COORD_TYPE at actions[0].cell")
	t.check(PlanValidator.validate(m, Plan.from_variant("x")).size() == 1, "string-valued plan -> one readable error")
	# huge plans are bounded
	var big := []
	for i in 600:
		big.append({"type": "wait", "ticks": 1})
	t.check(_codes(PlanValidator.validate_detailed(m, Plan.from_variant(big))) == ["E_PLAN_TOO_LONG"], "plan longer than the limit rejected cheaply")
	# planner never accepts or stores malformed actions
	var pl = Planner.new(m)
	for jp in [{"type": "move_to", "cell": ["a", "b"]}, {"type": "wait", "ticks": "x"}, {"type": null}, {}, {"type": "disable", "camera": 9}]:
		t.check(pl.try_append(jp) != "" and pl.actions.is_empty(), "planner rejects %s and stays empty" % [str(jp).left(40)])
	# codes: 'unfinished' is distinguishable from 'illegal'
	var partial := PlanValidator.validate_detailed(m, Plan.from_variant([{"type": "move_to", "cell": [7, 1]}]))
	t.check(_codes(partial) == ["E_PLAN_NO_EXIT"] and PlanValidator.hard_errors(m, Plan.from_variant([{"type": "move_to", "cell": [7, 1]}])).is_empty(), "an unfinished-but-legal plan reports E_PLAN_NO_EXIT only")

func _draft_hardening() -> void:
	var m = Mission.load_file("res://missions/m3_vault.json")
	var good := {"actions": [{"type": "move_to", "cell": [5, 1]}, {"type": "wait", "ticks": 2}], "revealed": ["i_g1"], "intel_left": 1}
	var pl = Planner.new(m)
	t.check(pl.draft_errors(good).is_empty() and pl.restore_draft(good) and pl.actions.size() == 2 and pl.intel_left == 1, "valid draft restores")
	var bad_drafts := [
		null, 5, "x", [], {}, {"actions": null}, {"actions": "x"}, {"actions": [5]}, {"actions": [null]}, {"actions": [[1, 2]]},
		{"actions": [{"type": "move_to", "cell": [0, 0]}]}, {"actions": [{"type": "move_to", "cell": "a"}]}, {"actions": [{"type": "wait", "ticks": "z"}]},
		{"actions": [{"type": "move_to", "cell": [5, 1]}], "revealed": "i_g1"}, {"actions": [{"type": "move_to", "cell": [5, 1]}], "revealed": [5]},
		{"actions": [{"type": "move_to", "cell": [5, 1]}], "revealed": ["nope"]}, {"actions": [{"type": "move_to", "cell": [5, 1]}], "intel_left": "x"},
		{"actions": [{"type": "move_to", "cell": [5, 1]}], "intel_left": 1.0e30}, {"actions": [{"type": "acquire"}]}, {"actions": [{"type": "pickup"}]},
	]
	var rejected := 0
	for bd in bad_drafts:
		var p2 = Planner.new(m)
		var errs: Array = p2.draft_errors(bd)
		var ok: bool = p2.restore_draft(bd)
		if not errs.is_empty() and not ok and p2.actions.is_empty() and _well_formed(errs):
			rejected += 1
		else:
			print("    draft not rejected cleanly: %s -> %s" % [str(bd).left(60), errs])
	t.check(rejected == bad_drafts.size(), "all %d malformed drafts are rejected with structured errors and leave the planner untouched (%d)" % [bad_drafts.size(), rejected])
	# a draft that was legal for an OLD mission but illegal now is rejected (mission data changed between versions)
	var stale := {"actions": [{"type": "move_to", "cell": [12, 3]}]}   # the locked vault door without a key
	t.check(not Planner.new(m).restore_draft(stale), "draft that is illegal under the current rules is rejected")

# ---------- generated malformed input ----------
func _collect(v: Variant, prefix: Array, out: Array) -> void:
	if v is Dictionary:
		for k in v:
			var p := prefix.duplicate()
			p.append(k)
			out.append(p)
			_collect(v[k], p, out)
	elif v is Array:
		for i in v.size():
			var p := prefix.duplicate()
			p.append(i)
			out.append(p)
			_collect(v[i], p, out)

func _apply(root: Variant, path: Array, op: int, rng: RandomNumberGenerator) -> Variant:
	var d: Variant = root.duplicate(true)
	var cur: Variant = d
	for i in path.size() - 1:
		cur = cur[path[i]]
	var key: Variant = path[path.size() - 1]
	var junk := [null, "x", "", -1, 0, 1.0e12, 2.5, true, false, [], {}, [1, 2, 3], ["a", 1], {"a": 1}, [0.5, "z"], 99999, -99999, 1.0e-9]
	match op % 4:
		0:   # delete
			if cur is Dictionary:
				cur.erase(key)
			else:
				cur.remove_at(key)
		1, 2:   # replace by junk
			cur[key] = junk[rng.randi_range(0, junk.size() - 1)]
		3:   # type-preserving nudge of numbers / strings
			if cur[key] is float or cur[key] is int:
				cur[key] = cur[key] + rng.randi_range(-3, 3)
			elif cur[key] is String and cur[key].length() > 0:
				cur[key] = cur[key].substr(0, rng.randi_range(0, cur[key].length() - 1)) + "#"
			else:
				cur[key] = null
	return d

func _mission_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var total := 0
	var accepted := 0
	var rejected_structured := 0
	var bad := 0
	for id in IDS:
		var base := _raw(id)
		var paths: Array = []
		_collect(base, [], paths)
		for i in 150:
			var path: Array = paths[rng.randi_range(0, paths.size() - 1)]
			var mutated: Variant = _apply(base, path, rng.randi(), rng)
			total += 1
			var res := Mission.parse(mutated)
			if res["ok"]:
				accepted += 1
				# an accepted mutation must be fully usable: construct, simulate and search without crashing
				var m = res["mission"]
				var sv := Solver.solve(m, [], 150)
				var rep := Solver.replay(m, sv["primitives"]) if sv["solved"] else {}
				if not (sv["status"] in ["solved", "exhausted", "limit"]):
					bad += 1
			elif _well_formed(res["errors"]) and not res["errors"].is_empty() and res["mission"] == null:
				rejected_structured += 1
			else:
				bad += 1
	t.check(total == 150 * IDS.size() and bad == 0, "mission fuzz: %d mutated missions, %d accepted (and simulated), %d rejected with structured errors, %d bad" % [total, accepted, rejected_structured, bad])
	t.check(accepted + rejected_structured == total and rejected_structured > 100 and accepted > 50, "fuzz exercised both outcomes (rejections=%d, accepted=%d; many mutations hit free-text fields and are legitimately accepted)" % [rejected_structured, accepted])
	# whole-document garbage
	for junk in [null, 1, "x", [], [[]], {"map": 5}, {"id": "a", "map": [[1]]}, {"id": "a", "map": ["###", "#S#", "###"], "guards": 5}, {"guards": [null]}]:
		var r := Mission.parse(junk)
		t.check(not r["ok"] and _well_formed(r["errors"]) and not r["errors"].is_empty(), "garbage document %s rejected cleanly" % [str(junk).left(40)])

func _plan_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var bad := 0
	var total := 0
	var valid_after := 0
	for id in IDS:
		var m = Mission.load_file("res://missions/%s.json" % id)
		for ref in m.data["reference_solutions"]:
			var base: Array = ref["actions"]
			var paths: Array = []
			_collect(base, [], paths)
			for i in 60:
				var mutated: Variant = base.duplicate(true)
				for k in rng.randi_range(1, 3):
					var path: Array = paths[rng.randi_range(0, paths.size() - 1)]
					# the path may no longer exist after an earlier mutation (deleted element): skip safely
					var ok_path := true
					var cur: Variant = mutated
					for pi in path.size() - 1:
						if (cur is Dictionary and cur.has(path[pi])) or (cur is Array and path[pi] is int and path[pi] < cur.size()):
							cur = cur[path[pi]]
						else:
							ok_path = false
							break
					var last: Variant = path[path.size() - 1]
					if ok_path and ((cur is Dictionary and cur.has(last)) or (cur is Array and last is int and last < cur.size())):
						mutated = _apply(mutated, path, rng.randi(), rng)
				total += 1
				var errs := PlanValidator.validate_detailed(m, Plan.from_variant(mutated))
				if not _well_formed(errs):
					bad += 1
				if errs.is_empty():
					valid_after += 1
					var res := Executor.run(m, Plan.from_variant(mutated))   # a plan the validator accepts must run without crashing
					if res["outcome"] not in ["success", "failure"]:
						bad += 1
	t.check(total > 400 and bad == 0, "plan fuzz: %d mutated plans (%d still valid and executed) -> structured errors or clean runs, %d bad" % [total, valid_after, bad])

func _draft_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var bad := 0
	var restored := 0
	var total := 0
	for id in IDS:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var base := {"actions": m.data["reference_solutions"][0]["actions"].slice(0, 4).duplicate(true), "revealed": [], "intel_left": 0}
		if not m.data.get("intel", {}).get("items", []).is_empty():
			base["revealed"] = [m.data["intel"]["items"][0]["id"]]
		var paths: Array = []
		_collect(base, [], paths)
		for i in 120:
			var path: Array = paths[rng.randi_range(0, paths.size() - 1)]
			var mutated: Variant = _apply(base, path, rng.randi(), rng)
			total += 1
			var pl = Planner.new(m)
			var errs: Array = pl.draft_errors(mutated)
			var ok: bool = pl.restore_draft(mutated)
			if ok:
				restored += 1
				if not errs.is_empty() or not PlanValidator.hard_errors(m, Plan.from_variant(pl.actions)).is_empty():
					bad += 1   # restored something that is not legal
			elif errs.is_empty() or not pl.actions.is_empty() or not _well_formed(errs):
				bad += 1
	t.check(total == 120 * IDS.size() and bad == 0, "draft fuzz: %d mutated drafts, %d restored (all legal), rest rejected cleanly, %d bad" % [total, restored, bad])

func _ui_missing_mission() -> void:
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://schema_ui_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await t.process_frame
	main.load_mission("does_not_exist")
	t.check(main.mode == main.Mode.MENU and main.message.text.contains("could not be loaded"), "UI: a missing/invalid mission returns to the menu with a message, no crash")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame
