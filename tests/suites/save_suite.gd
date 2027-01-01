## Workstream A regression tests: save integrity.
extends RefCounted

const SaveManager = preload("res://src/app/save_manager.gd")
const FS = preload("res://src/app/fs.gd")
const FaultyFS = preload("res://tests/faulty_fs.gd")

var t   # the runner (provides check())
var base := ""

func _p(name: String) -> String:
	return "%s_%s.json" % [base, name]

func _clean(p: String) -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".corrupt"]:
		DirAccess.remove_absolute(p + suffix)

func _read(p: String) -> String:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return "<missing>"
	var s := f.get_as_text()
	f.close()
	return s

func _write(p: String, s: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(s)
	f.close()

func run(runner) -> void:   # coroutine: the UI part awaits frames
	t = runner
	base = "user://savetest_%d" % OS.get_process_id()
	print("save integrity (workstream A)")
	_basic()
	_corrupt_primary_valid_backup()
	_failed_write()
	_torn_write()
	_corrupt_write_detected()
	_failed_rename()
	_failed_backup_copy()
	_future_version()
	_migration()
	_independent_sections()
	_crash_point_enumeration()
	_random_fault_property()
	_error_state_and_retry()
	await _ui_banner_and_debounce()

func _basic() -> void:
	var p := _p("basic")
	_clean(p)
	var sm = SaveManager.new(p)
	t.check(sm.load_data() == "fresh" and sm.data["version"] == SaveManager.VERSION, "no files -> fresh, current version")
	sm.record("a", 2, 40)
	sm.record("a", 1, 30)
	t.check(sm.stars("a") == 2 and sm.best_ticks("a") == 30 and sm.dirty, "keeps best stars/ticks; marks dirty")
	t.check(sm.save() and not sm.dirty and sm.last_error.is_empty(), "save succeeds and clears dirty")
	var sm2 = SaveManager.new(p)
	t.check(sm2.load_data() == "" and sm2.stars("a") == 2 and sm2.load_issues.is_empty(), "round trip is clean")
	_clean(p)

func _corrupt_primary_valid_backup() -> void:
	var p := _p("corrupt")
	_clean(p)
	var sm = SaveManager.new(p)
	sm.load_data()
	sm.record("a", 3, 20)
	sm.save()
	sm.record("a", 3, 19)
	sm.save()   # now .bak holds the previous valid save
	var good_bak := _read(p + ".bak")
	t.check(good_bak != "<missing>" and SaveManager.inspect(SaveManager.parse_text(good_bak))["status"] == "ok", "backup exists and is valid")
	_write(p, "{ not json")   # corrupt the primary
	var sm2 = SaveManager.new(p)
	t.check(sm2.load_data() == "backup" and sm2.stars("a") == 3 and sm2.dirty, "corrupt primary -> recovered from valid backup, flagged for rewrite")
	t.check(sm2.save(), "recovered data saves")
	t.check(_read(p + ".bak") == good_bak, "invalid primary was NOT copied over the valid backup")
	t.check(_read(p + ".corrupt") == "{ not json", "unreadable primary quarantined for manual recovery, not silently destroyed")
	var sm3 = SaveManager.new(p)
	t.check(sm3.load_data() == "" and sm3.stars("a") == 3, "primary is valid again after the save")
	# both corrupt -> fresh, and nothing is deleted
	_write(p, "garbage1")
	_write(p + ".bak", "garbage2")
	var sm4 = SaveManager.new(p)
	t.check(sm4.load_data() == "fresh" and _read(p) == "garbage1" and _read(p + ".bak") == "garbage2", "both unreadable -> fresh in memory; files untouched until a save")
	# primary missing but backup valid
	DirAccess.remove_absolute(p)
	_write(p + ".bak", good_bak)
	var sm5 = SaveManager.new(p)
	t.check(sm5.load_data() == "backup" and sm5.stars("a") == 3, "missing primary + valid backup recovers")
	_clean(p)

func _seed_valid(p: String, stars: int) -> String:
	var sm = SaveManager.new(p)
	sm.load_data()
	sm.record("m", stars, 10)
	var ok: bool = sm.save()
	assert(ok)
	return _read(p)

func _failed_write() -> void:
	var p := _p("failwrite")
	_clean(p)
	var before := _seed_valid(p, 1)
	var fs = FaultyFS.new()
	fs.hook = func(op, path): return "error" if op == "write" and path.ends_with(".tmp") else ""
	var sm = SaveManager.new(p, fs)
	sm.load_data()
	sm.record("m", 3, 9)
	t.check(not sm.save(), "failed write reports failure")
	t.check(_read(p) == before, "failed write leaves the primary byte-for-byte unchanged")
	t.check(sm.dirty and sm.last_error.get("code") == "E_SAVE_WRITE" and sm.last_error["message"] != "", "error state is set with a player-readable message")
	t.check(not FileAccess.file_exists(p + ".tmp"), "temp file cleaned up")
	fs.hook = Callable()
	t.check(sm.save() and not sm.dirty and sm.last_error.is_empty(), "retry succeeds once the fault clears")
	t.check(SaveManager.new(p).load_data() == "", "retried save is valid")
	_clean(p)

func _torn_write() -> void:
	var p := _p("torn")
	_clean(p)
	var before := _seed_valid(p, 1)
	var fs = FaultyFS.new()
	fs.hook = func(op, path): return "torn" if op == "write" else ""
	var sm = SaveManager.new(p, fs)
	sm.load_data()
	sm.record("m", 3, 9)
	t.check(not sm.save() and _read(p) == before, "torn (interrupted) write never reaches the primary")
	var chk = SaveManager.new(p)
	t.check(chk.load_data() == "" and chk.stars("m") == 1, "previous progress still loads")
	_clean(p)

func _corrupt_write_detected() -> void:
	var p := _p("corruptwrite")
	_clean(p)
	var before := _seed_valid(p, 1)
	var fs = FaultyFS.new()
	fs.hook = func(op, path): return "corrupt" if op == "write" and path.ends_with(".tmp") else ""
	var sm = SaveManager.new(p, fs)
	sm.load_data()
	sm.record("m", 3, 9)
	t.check(not sm.save() and _read(p) == before and sm.last_error.get("code") == "E_SAVE_VERIFY", "a write that lies about success is caught by read-back verification")
	_clean(p)

func _failed_rename() -> void:
	var p := _p("failrename")
	_clean(p)
	var before := _seed_valid(p, 1)
	var fs = FaultyFS.new()
	fs.hook = func(op, path): return "error" if op == "rename" and path == p else ""
	var sm = SaveManager.new(p, fs)
	sm.load_data()
	sm.record("m", 3, 9)
	t.check(not sm.save(), "failed commit rename reports failure")
	t.check(_read(p) == before, "failed rename does NOT delete or alter the existing primary")
	t.check(sm.last_error.get("code") == "E_SAVE_RENAME" and sm.dirty, "rename failure is surfaced and keeps the data dirty")
	var chk = SaveManager.new(p)
	t.check(chk.load_data() == "" and chk.stars("m") == 1, "old save loads after a failed rename")
	_clean(p)

func _failed_backup_copy() -> void:
	var p := _p("failbak")
	_clean(p)
	_seed_valid(p, 1)
	var bak_before := _read(p + ".bak")   # none yet
	var fs = FaultyFS.new()
	fs.hook = func(op, path): return "corrupt" if op == "copy" else ""
	var sm = SaveManager.new(p, fs)
	sm.load_data()
	sm.record("m", 2, 9)
	t.check(sm.save(), "a failed/garbled backup copy does not block saving valid data")
	t.check(not FileAccess.file_exists(p + ".bak") or SaveManager.inspect(SaveManager.parse_text(_read(p + ".bak")))["status"] == "ok", "garbled backup copy is never installed as the backup")
	t.check(SaveManager.new(p).load_data() == "", "primary is valid")
	_clean(p)

func _future_version() -> void:
	var p := _p("future")
	_clean(p)
	var future := JSON.stringify({"version": 99, "missions": {"a": {"stars": 3, "best_ticks": 20}}, "brand_new_field": [1, 2, 3]}, "\t")
	_write(p, future)
	var sm = SaveManager.new(p)
	t.check(sm.load_data() == "future_locked" and sm.locked_future and sm.last_error.get("code") == "E_SAVE_FUTURE_LOCKED", "future-version save is detected and locks saving")
	sm.record("a", 1, 5)
	t.check(not sm.save(), "save refuses while locked")
	t.check(_read(p) == future, "future-version save preserved byte-for-byte after load + record + save attempts")
	t.check(not FileAccess.file_exists(p + ".bak") and not FileAccess.file_exists(p + ".tmp"), "no backup/temp files created next to a future save")
	# a future save appearing on disk between load and save is also protected
	var p2 := _p("future2")
	_clean(p2)
	var sm2 = SaveManager.new(p2)
	sm2.load_data()
	sm2.record("a", 1, 5)
	_write(p2, future)
	t.check(not sm2.save() and _read(p2) == future, "future save that appears before a save is not overwritten")
	# future backup with unreadable primary
	var p3 := _p("future3")
	_clean(p3)
	_write(p3, "junk")
	_write(p3 + ".bak", future)
	var sm3 = SaveManager.new(p3)
	t.check(sm3.load_data() == "future_locked" and not sm3.save() and _read(p3 + ".bak") == future, "future-version backup is also protected")
	_clean(p)
	_clean(p2)
	_clean(p3)

func _migration() -> void:
	var p := _p("migrate")
	_clean(p)
	var v1 := JSON.stringify({"version": 1, "missions": {"a": {"stars": 2, "best_ticks": 33}}, "settings": {"ui_scale": 1.2, "speed": 4, "sound": false}}, " ")
	_write(p, v1)
	var sm = SaveManager.new(p)
	t.check(sm.load_data() == "" and sm.data["version"] == SaveManager.VERSION and sm.data["drafts"] == {}, "v1 save migrates explicitly to the current version (drafts section added)")
	t.check(sm.stars("a") == 2 and sm.best_ticks("a") == 33 and sm.data["settings"]["sound"] == false and sm.data["settings"]["speed"] == 4.0, "migration preserves progress and settings")
	t.check(SaveManager._migrate_step({"version": 1}, 1)["version"] == 2, "migration function bumps the version")
	t.check(sm.save() and _read(p + ".bak") == v1, "pre-migration v1 file is kept as the backup (valid old version)")
	t.check(SaveManager.inspect({"version": 0})["status"] == "invalid" and SaveManager.inspect({"version": -3})["status"] == "invalid", "versions below 1 are rejected")
	_clean(p)

func _independent_sections() -> void:
	var bad_missions := {"version": 2, "missions": {"ok": {"stars": 2, "best_ticks": 5}, "bad1": {"stars": 9, "best_ticks": 5}, "bad2": "x", "bad3": {"stars": 1}},
		"drafts": {"d1": {"actions": [{"type": "wait", "ticks": 1}], "revealed": ["i"], "intel_left": 1}, "d2": {"actions": "nope"}, "d3": {"actions": [5]}},
		"settings": {"ui_scale": 9.0, "speed": 4, "sound": "yes"}}
	var r := SaveManager.inspect(bad_missions)
	var d: Dictionary = r["data"]
	t.check(r["status"] == "ok" and d["missions"].has("ok") and not d["missions"].has("bad1") and not d["missions"].has("bad2") and not d["missions"].has("bad3"), "mission progress entries validated one by one (good kept, bad dropped)")
	t.check(d["drafts"].has("d1") and not d["drafts"].has("d2") and not d["drafts"].has("d3"), "drafts validated independently of missions")
	t.check(d["settings"]["ui_scale"] == 1.0 and d["settings"]["speed"] == 4.0 and d["settings"]["sound"] == true, "settings fields validated individually, each bad one reset to default")
	var codes := []
	for i in r["issues"]:
		codes.append(i["code"])
		t.check(i.has("path") and i.has("message") and i["message"] != "", "issue %s has path and message" % i["code"])
	var rm := SaveManager.inspect({"version": 2, "missions": {}, "settings": {"reduce_motion": "yes", "sound": false}})
	t.check(rm["data"]["settings"]["reduce_motion"] == false and rm["data"]["settings"]["sound"] == false and rm["issues"].any(func(i): return i["path"] == "settings.reduce_motion"), "invalid reduce_motion is reset with an issue; valid siblings kept")
	t.check(SaveManager.inspect({"version": 2, "missions": {}, "settings": {"tutorial": "x"}})["issues"].any(func(i): return i["path"] == "settings.tutorial"), "invalid tutorial flag is reset with an issue")
	# --- spec 1.1: structured save result {ok, stage, message}; invalid in-memory data is refused BEFORE any write
	var sr_fs = FaultyFS.new()
	var srm := SaveManager.new("user://sr_test.json", sr_fs)
	srm.load_data()
	t.check(srm.save() and srm.last_result["ok"] == true and srm.last_result["stage"] == "done", "a successful save reports {ok:true, stage:done}")
	srm.data["settings"]["speed"] = "garbage"   # corrupt the in-memory object
	var ops_before: int = sr_fs.log.size()
	var ok_bad := srm.save()
	t.check(not ok_bad and srm.last_result["ok"] == false and srm.last_result["stage"] == "validate" and srm.last_result["message"] != "", "an invalid save object is rejected at stage 'validate' (%s)" % [srm.last_result])
	var new_writes := 0
	for i in range(ops_before, sr_fs.log.size()):
		if str(sr_fs.log[i]).begins_with("write"):
			new_writes += 1
	t.check(new_writes == 0, "...and nothing was written to disk (%d write operations)" % new_writes)
	for suf in ["", ".bak", ".tmp", ".corrupt"]:
		DirAccess.remove_absolute("user://sr_test.json" + suf)
	var mu := SaveManager.inspect({"version": 2, "missions": {}, "settings": {"music": 3, "sound": true}})
	t.check(mu["data"]["settings"]["music"] == true and mu["issues"].any(func(i): return i["path"] == "settings.music"), "invalid music setting is reset to on with an issue")
	t.check(SaveManager.inspect({"version": 2, "missions": {}, "settings": {"music": false}})["data"]["settings"]["music"] == false, "music=false round-trips")
	t.check(SaveManager.inspect({"version": 2, "missions": {}, "settings": {"reduce_motion": true}})["data"]["settings"]["reduce_motion"] == true, "reduce_motion round-trips")
	t.check(codes.has("E_SAVE_ENTRY_VALUE") and codes.has("E_SAVE_ENTRY_TYPE") and codes.has("E_SAVE_SETTING"), "structured issue codes reported")
	t.check(SaveManager.inspect({"version": 2, "missions": 5, "drafts": [], "settings": "x"})["data"]["missions"] == {}, "wrong-typed sections reset to empty")
	for junk in [null, 5, "str", [], {"missions": {}}, {"version": "2"}, {"version": 2.5}, {"version": true}]:
		t.check(SaveManager.inspect(junk)["status"] == "invalid", "junk root %s rejected" % [junk])
	# a primary with section problems is usable but is not 'fully valid', so it must not replace the backup
	var p := _p("sections")
	_clean(p)
	var good := _seed_valid(p, 1)
	var sm0 = SaveManager.new(p)
	sm0.load_data()
	sm0.record("m", 2, 9)
	sm0.save()
	var good_bak := _read(p + ".bak")
	_write(p, JSON.stringify(bad_missions))
	var sm = SaveManager.new(p)
	t.check(sm.load_data() == "" and not sm.load_issues.is_empty(), "partially bad primary loads sanitised and reports issues")
	sm.record("x", 1, 1)
	t.check(sm.save() and _read(p + ".bak") == good_bak, "partially invalid primary is not rotated into the backup")
	_clean(p)

## Crash the process after every possible number of filesystem operations during a save: the disk must always load as
## either the previous committed state or the new one, never fresh/empty/corrupt.
func _crash_point_enumeration() -> void:
	var p := _p("crash")
	var worst := 0
	for crash_at in range(0, 14):
		_clean(p)
		var prev := _seed_valid(p, 1)
		var prev2 = SaveManager.new(p)
		prev2.load_data()
		prev2.record("m", 2, 9)
		prev2.save()   # two good generations on disk (primary=2 stars, bak=1 star)
		var fs = FaultyFS.new()
		fs.crash_after = crash_at
		var sm = SaveManager.new(p, fs)
		sm.load_data()
		sm.record("m", 3, 8)
		sm.save()
		var chk = SaveManager.new(p)
		var st: String = chk.load_data()
		var s := chk.stars("m")
		var survived: bool = st != "fresh" and st != "future_locked" and s >= 1 and (s == 2 or s == 3 or (st == "backup" and s >= 1))
		t.check(survived, "crash after %d fs ops: loads %s with %d star(s) (never lost)" % [crash_at, st, s])
		if not survived:
			worst += 1
	t.check(worst == 0, "no crash point loses the last valid save")
	_clean(p)

func _random_fault_property() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	var p := _p("prop")
	var violations := 0
	for trial in 25:
		_clean(p)
		var committed := 0
		var sm
		var fs = FaultyFS.new()
		sm = SaveManager.new(p, fs)
		sm.load_data()
		for step in 8:
			var value := step + 1
			fs.ops = 0
			var kinds := ["", "", "error", "torn", "corrupt"]
			var op_names := ["write", "rename", "copy", "remove"]
			var chosen_kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var chosen_op: String = op_names[rng.randi_range(0, op_names.size() - 1)]
			var at := rng.randi_range(1, 3)
			var counter := {"n": 0}
			fs.hook = func(op, path):
				if op != chosen_op:
					return ""
				counter["n"] += 1
				return chosen_kind if counter["n"] == at else ""
			if rng.randf() < 0.2:
				fs.crash_after = rng.randi_range(0, 8)
			else:
				fs.crash_after = -1
			sm.data["missions"]["m"] = {"stars": 1, "best_ticks": value}
			sm.dirty = true
			var ok: bool = sm.save()
			if ok:
				committed = value
			var chk = SaveManager.new(p)
			var st: String = chk.load_data()
			var got := chk.best_ticks("m")
			var fine: bool = (committed == 0 and (got == 0 or got == value)) or (committed > 0 and st != "fresh" and (got == committed or got == value))
			if not fine:
				violations += 1
				print("  violation: trial %d step %d fault=%s@%s#%d crash=%d -> status=%s got=%d committed=%d" % [trial, step, chosen_kind, chosen_op, at, fs.crash_after, st, got, committed])
			fs.crash_after = -1
			fs.hook = Callable()
	t.check(violations == 0, "random fault injection (25 trials x 8 saves): disk always holds a committed state (%d violations)" % violations)
	_clean(p)

func _error_state_and_retry() -> void:
	var p := _p("retry")
	_clean(p)
	var fs = FaultyFS.new()
	fs.hook = func(op, path): return "error"
	var sm = SaveManager.new(p, fs)
	sm.load_data()
	sm.record("a", 1, 1)
	t.check(not sm.save() and sm.dirty and not sm.last_error.is_empty(), "persistent failure keeps dirty + error for the UI banner")
	t.check(not sm.save() and sm.dirty, "repeated failures never clear the error")
	fs.hook = Callable()
	t.check(sm.save() and sm.last_error.is_empty() and not sm.dirty, "banner state clears only after a verified successful save")
	_clean(p)

func _ui_banner_and_debounce() -> void:
	var p := _p("ui")
	_clean(p)
	var fs = FaultyFS.new()
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = p
	main.save_fs = fs
	t.root.add_child(main)
	await t.process_frame
	t.check(not main.save_banner.visible and main.title.status_label.text == "Progress saved", "healthy: no banner, status says saved")
	# --- debounce: many edits -> zero writes until the timer fires, then one save
	main.load_mission("m1_gallery")
	main._close_sheet()
	var ops0: int = fs.ops
	for i in 30:
		main._add({"type": "wait", "ticks": 1})
		main.scale_slider.value = 0.8 + (i % 7) * 0.05   # slider drag -> many value_changed events
	t.check(fs.ops == ops0, "30 plan edits + 30 slider events cause no disk writes yet (debounced), ops=%d" % (fs.ops - ops0))
	t.check(main.save_mgr.dirty and main.title.status_label.text == "Saving...", "status honestly reports unsaved changes while debounced")
	t.check(is_equal_approx(main.get_window().content_scale_factor, main.scale_slider.value), "settings apply live to the window while the disk write is debounced")
	main._save_now()
	t.check(not main.save_mgr.dirty and fs.ops - ops0 <= 10, "flush writes once (%d fs ops) and clears dirty" % (fs.ops - ops0))
	t.check(main.save_mgr.data["settings"]["ui_scale"] >= 0.8 and main.save_mgr.get_draft("m1_gallery")["actions"].size() == 30, "debounced save contains the latest state")
	# --- failure: banner appears, stays, offers retry, and toasts cannot cover it
	fs.hook = func(op, path): return "error" if op == "write" else ""
	main._add({"type": "wait", "ticks": 1})
	main._save_now()
	t.check(main.save_banner.visible and main.save_banner_label.text.begins_with("NOT SAVED") and main.save_retry_btn.visible, "failed save shows a persistent banner with Retry")
	t.check(main.title.status_label.text == "Progress not saved", "status line reports the failure")
	main._say("some ordinary message")
	main.toast_timer.timeout.emit()
	t.check(main.save_banner.visible, "toast timeout / new toasts never hide the save banner")
	main.show_menu("")
	main.load_mission("m1_gallery")
	t.check(main.save_banner.visible, "banner survives navigation")
	var before := _read(p)
	fs.hook = Callable()
	main.save_retry_btn.pressed.emit()
	t.check(not main.save_banner.visible and not main.save_mgr.dirty and main.save_mgr.last_error.is_empty(), "Retry succeeds after the fault clears and removes the banner")
	t.check(_read(p) != before, "retry actually wrote the new state")
	main.queue_free()
	await t.process_frame
	# --- future-version file: banner without Retry, bytes untouched even after playing
	var p2 := _p("uifuture")
	_clean(p2)
	var future := JSON.stringify({"version": 99, "missions": {}})
	_write(p2, future)
	var m2 = load("res://src/ui/main.tscn").instantiate()
	m2.save_path = p2
	t.root.add_child(m2)
	await t.process_frame
	t.check(m2.save_banner.visible and not m2.save_retry_btn.visible and m2.save_banner_label.text.contains("newer version"), "future-version save: banner explains, no pointless retry")
	m2.load_mission("m1_gallery")
	for a in m2.mission.data["reference_solutions"][0]["actions"]:
		m2.planner.try_append(a)
	m2._execute()
	m2._advance_to(1.0e9)
	m2._persist()
	t.check(_read(p2) == future and m2.save_banner.visible, "playing and finishing a mission never rewrites a future-version save")
	m2.queue_free()
	await t.process_frame
	_clean(p)
	_clean(p2)
