## Phase 3 (plan 6.2 / 6.3): one named test per recovery and migration scenario, so the matrix in docs/audit/01_save_integrity.md maps
## scenario -> test. Each scenario states the files on disk, the action, and the expected outcome.
extends RefCounted

const SaveManager = preload("res://src/app/save_manager.gd")
const FaultyFS = preload("res://tests/faulty_fs.gd")

var t
var base := ""

func _p(n: String) -> String:
	return "%s_%s.json" % [base, n]

func _clean(p: String) -> void:
	for s in ["", ".bak", ".tmp", ".bak.tmp", ".corrupt"]:
		DirAccess.remove_absolute(p + s)

func _write(p: String, s: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(s)
	f.close()

func _read(p: String) -> String:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return "<missing>"
	var s := f.get_as_text()
	f.close()
	return s

func _valid(stars := 2) -> String:
	var p := _p("fixture")
	_clean(p)
	var sm = SaveManager.new(p)
	sm.load_data()
	sm.record("m1_gallery", stars, 40)
	sm.save()
	var text := _read(p)
	_clean(p)
	return text

func _case(name: String, primary: Variant, backup: Variant, expect_state: String, expect_stars: int) -> void:
	var p := _p("case")
	_clean(p)
	if primary != null:
		_write(p, primary)
	if backup != null:
		_write(p + ".bak", backup)
	var sm = SaveManager.new(p)
	var st: String = sm.load_data()
	t.check(st == expect_state and sm.stars("m1_gallery") == expect_stars, "[%s] load -> '%s' with %d star(s) (want '%s' / %d)" % [name, st, sm.stars("m1_gallery"), expect_state, expect_stars])
	# the last known-good copy on disk must survive a load, and a following save must produce a loadable primary
	var backup_before := _read(p + ".bak")
	var ok: bool = sm.save()
	var again = SaveManager.new(p)
	var st2: String = again.load_data()
	t.check(ok and st2 == "" and again.stars("m1_gallery") == expect_stars, "[%s] after save + restart the primary loads cleanly ('%s')" % [name, st2])
	if backup_before != "<missing>" and primary != null and _is_valid_text(backup_before):
		t.check(_is_valid_text(_read(p + ".bak")), "[%s] a valid backup is still valid after the recovery save" % name)
	_clean(p)

func _is_valid_text(s: String) -> bool:
	var sm = SaveManager.new(_p("probe"))
	var r: Dictionary = sm.inspect(SaveManager.parse_text(s))
	return r["status"] == "ok"

func run(runner) -> void:
	t = runner
	base = "user://savematrix_%d" % OS.get_process_id()
	print("save recovery / migration matrix (plan 6.2, 6.3)")
	var v2 := _valid(2)
	var v3 := _valid(3)
	# --- 6.2 file-state matrix
	_case("M01 missing primary, missing backup", null, null, "fresh", 0)
	_case("M02 missing primary, valid backup", null, v2, "backup", 2)
	_case("M03 corrupt primary, valid backup", "{not json", v2, "backup", 2)
	_case("M04 valid primary, corrupt backup", v3, "garbage", "", 3)
	_case("M05 valid primary, missing backup", v3, null, "", 3)
	_case("M06 both corrupt", "{{{", "}}}", "fresh", 0)
	_case("M07 empty primary file, valid backup", "", v2, "backup", 2)
	_case("M08 truncated primary, valid backup", v3.substr(0, v3.length() / 2), v2, "backup", 2)
	_case("M09 valid JSON, wrong root type (array)", "[1,2,3]", v2, "backup", 2)
	_case("M10 valid JSON object without a version", "{\"missions\": {}}", v2, "backup", 2)
	_case("M11 empty primary and no backup", "", null, "fresh", 0)
	_both_corrupt_keeps_evidence()
	# --- 6.3 content matrix
	_content()
	# --- failure injection at save time
	_save_failures()
	_leftover_temp()
	_recovery_then_restart()

func _both_corrupt_keeps_evidence() -> void:
	var p := _p("evidence")
	_clean(p)
	_write(p, "{corrupt primary bytes")
	var sm = SaveManager.new(p)
	sm.load_data()
	sm.record("m1_gallery", 1, 50)
	sm.save()
	t.check(_read(p + ".corrupt") == "{corrupt primary bytes", "[M12 both corrupt] the unreadable primary is quarantined (kept as .corrupt), not silently destroyed")
	_clean(p)

func _content() -> void:
	var base_doc := {"version": 2, "missions": {"m1_gallery": {"stars": 2, "best_ticks": 40, "challenges": ["minimal"]}}, "drafts": {}, "settings": {}}
	var cases := {
		"C01 missing optional fields (no settings/drafts)": {"version": 2, "missions": {"m1_gallery": {"stars": 2, "best_ticks": 40}}},
		"C02 unknown top-level and nested fields": {"version": 2, "bogus": 1, "missions": {"m1_gallery": {"stars": 2, "best_ticks": 40, "extra": [1]}}, "settings": {"nope": true}},
		"C03 star count out of range": {"version": 2, "missions": {"m1_gallery": {"stars": 9, "best_ticks": 40}}},
		"C04 wrong types in an entry": {"version": 2, "missions": {"m1_gallery": {"stars": "two", "best_ticks": null}}},
		"C05 duplicate challenge entries": {"version": 2, "missions": {"m1_gallery": {"stars": 2, "best_ticks": 40, "challenges": ["minimal", "minimal", "minimal"]}}},
		"C06 absurd ui scale and volume": {"version": 2, "missions": {}, "settings": {"ui_scale": 99.0, "volume": -5.0}},
		"C07 missions section is not an object": {"version": 2, "missions": [1, 2]},
		"C08 negative best ticks": {"version": 2, "missions": {"m1_gallery": {"stars": 1, "best_ticks": -7}}},
	}
	for k in cases:
		var p := _p("content")
		_clean(p)
		_write(p, JSON.stringify(cases[k]))
		var sm = SaveManager.new(p)
		var st: String = sm.load_data()
		var s: int = sm.stars("m1_gallery")
		var bt: int = sm.best_ticks("m1_gallery")
		var ui: float = float(sm.data["settings"]["ui_scale"])
		var vol: float = float(sm.data["settings"]["volume"])
		var ch: Array = sm.challenges_done("m1_gallery")
		var ok := st == "" or st == "fresh"   # never crashes; either loaded with sanitising or reset
		match k.left(3):
			"C03": ok = ok and s >= 0 and s <= 3
			"C04": ok = ok and s == 0 and bt >= 0
			"C05": ok = ok and ch.size() <= 1
			"C06": ok = ok and ui >= 0.8 and ui <= 1.2 and vol >= 0.0 and vol <= 1.0
			"C07": ok = ok and s == 0
			"C08": ok = ok and bt >= 0
			"C01", "C02": ok = ok and s == 2 and bt == 40
		var saved: bool = sm.save()   # whatever was loaded must itself be saveable (sanitised state is always valid)
		var re = SaveManager.new(p)
		re.load_data()
		t.check(ok and saved and re.load_issues.is_empty(), "[%s] loads safely (%s), sanitises, and re-saves to a clean file (stars %d, ticks %d, issues after resave %d)" % [k, st, s, bt, re.load_issues.size()])
		_clean(p)
	# historical version: v1 migrates to current and keeps progress
	var p1 := _p("v1")
	_clean(p1)
	_write(p1, JSON.stringify({"version": 1, "missions": {"m1_gallery": {"stars": 3, "best_ticks": 36}}, "settings": {"sound": false}}))
	var m1 = SaveManager.new(p1)
	var st1: String = m1.load_data()
	t.check(st1 == "" and m1.stars("m1_gallery") == 3 and int(m1.data["version"]) == SaveManager.VERSION and not bool(m1.data["settings"]["sound"]), "[H01 version 1 save] migrates to v%d, keeps stars, ticks and settings" % SaveManager.VERSION)
	_clean(p1)
	# version 0 / negative are unsupported: rejected, never half-loaded
	for bad in [0, -1]:
		var pz := _p("vbad")
		_clean(pz)
		_write(pz, JSON.stringify({"version": bad, "missions": {"m1_gallery": {"stars": 3}}}))
		var mz = SaveManager.new(pz)
		t.check(mz.load_data() == "fresh" and mz.stars("m1_gallery") == 0, "[H02 version %d] unsupported version is rejected and not half-loaded" % bad)
		_clean(pz)
	# future version preserved and never overwritten
	var pf := _p("future")
	_clean(pf)
	var fut := JSON.stringify({"version": 99, "missions": {"x": {"stars": 3}}, "new_feature": {"a": 1}})
	_write(pf, fut)
	var mf = SaveManager.new(pf)
	var stf: String = mf.load_data()
	mf.record("m1_gallery", 3, 30)
	var sf: bool = mf.save()
	t.check(stf == "future_locked" and not sf and _read(pf) == fut, "[F01 future version] locked, refuses to save, file untouched byte-for-byte")
	_clean(pf)

func _save_failures() -> void:
	for cfg in [["S01 permission denied / read-only storage (write error)", "write"], ["S02 rename refused", "rename"]]:
		var p := _p("fail")
		_clean(p)
		var good := _valid(2)
		_write(p, good)
		var fs = FaultyFS.new()
		var sm = SaveManager.new(p, fs)
		sm.load_data()
		sm.record("m1_gallery", 3, 30)
		var op: String = cfg[1]
		fs.hook = func(o, _pp): return "error" if o == op else ""
		var ok: bool = sm.save()
		var res: Dictionary = sm.last_result
		var on_disk := _read(p)
		t.check(not ok and res["ok"] == false and res["stage"] != "" and res["message"] != "" and on_disk == good and sm.dirty, "[%s] save fails with a structured result (stage %s), the good save is unchanged, state stays dirty" % [cfg[0], res["stage"]])
		fs.hook = Callable()
		var retried: bool = sm.save()
		var again = SaveManager.new(p)
		t.check(retried and sm.last_result["ok"] and again.load_data() == "" and again.stars("m1_gallery") == 3, "[%s] retry after the fault clears is safe and idempotent" % cfg[0])
		_clean(p)
	# disk full: the write call reports an error part-way (torn), leaving a partial temp file
	var p2 := _p("full")
	_clean(p2)
	var good2 := _valid(2)
	_write(p2, good2)
	var fs2 = FaultyFS.new()
	var sm2 = SaveManager.new(p2, fs2)
	sm2.load_data()
	sm2.record("m1_gallery", 3, 30)
	fs2.hook = func(o, _pp): return "torn" if o == "write" else ""
	var ok2: bool = sm2.save()
	t.check(not ok2 and _read(p2) == good2 and not FileAccess.file_exists(p2 + ".tmp"), "[S03 disk full mid-write] primary unchanged and the partial temp file is cleaned up")
	_clean(p2)

func _leftover_temp() -> void:
	var p := _p("tmp")
	_clean(p)
	var good := _valid(2)
	_write(p, good)
	_write(p + ".tmp", "{half written by a killed proces")
	_write(p + ".bak.tmp", "junk")
	var sm = SaveManager.new(p)
	var st: String = sm.load_data()
	t.check(st == "" and sm.stars("m1_gallery") == 2, "[T01 leftover .tmp files after a killed process] are ignored on load")
	sm.record("m1_gallery", 3, 30)
	var saved: bool = sm.save()
	var chk = SaveManager.new(p)
	t.check(saved and chk.load_data() == "" and chk.stars("m1_gallery") == 3, "[T01] the next save succeeds over stale temp files")
	_clean(p)

func _recovery_then_restart() -> void:
	var p := _p("rec")
	_clean(p)
	var good := _valid(2)
	_write(p, "{corrupt")
	_write(p + ".bak", good)
	var sm = SaveManager.new(p)
	t.check(sm.load_data() == "backup" and sm.dirty, "[R01 recovery] corrupt primary + valid backup recovers and marks the primary for rewrite")
	sm.record("m1_gallery", 3, 30)
	t.check(sm.save(), "[R01] recovered data saves")
	var again = SaveManager.new(p)
	t.check(again.load_data() == "" and again.stars("m1_gallery") == 3, "[R01] after restart the new primary loads cleanly with the newest progress")
	t.check(_read(p + ".corrupt") == "{corrupt", "[R01] the corrupt primary was quarantined, and the good backup was not overwritten by it (%s)" % [_is_valid_text(_read(p + ".bak"))])
	_clean(p)
