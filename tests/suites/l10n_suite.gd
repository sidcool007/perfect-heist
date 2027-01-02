## Plan 12.3 localisation readiness: catalog integrity, no missing keys at runtime, placeholders/plurals, pseudo-locale (long strings) layout,
## and a MEASURED count of player-facing literals still outside the catalog (a ratchet: it may only go down).
extends RefCounted

const Strings = preload("res://src/app/strings.gd")
const UiSuite = preload("res://tests/suites/ui_suite.gd")

var t

# Player-facing text that is deliberately NOT in the catalog yet (documented deferrals, see docs/LOCALISATION.md):
#  - mission content (briefing, hint, names, challenge text) lives in missions/*.json;
#  - the engine's technical debrief lines (executor.gd) and PlainText's English regex rewriting;
#  - schema / developer diagnostics that are never shown to players.
const DEFERRED_FILES := ["res://src/sim/executor.gd", "res://src/ui/plain_text.gd", "res://src/sim/mission_schema.gd", "res://src/sim/mission.gd"]
# Ratchet: untranslated candidate literals currently left in player-facing UI/app files. Lower this when you externalise more.
const LITERAL_BASELINE := 5

func run(runner) -> void:
	t = runner
	print("localisation readiness (plan 12.3)")
	_catalog()
	_source_keys()
	await _runtime_missing()
	_placeholders_and_plurals()
	_pseudo_format()
	_literal_ratchet()
	await _pseudo_layout()

func _src_files(dir := "res://src") -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_src_files(dir + "/" + d))
	return out

func _catalog() -> void:
	var ks: Array = Strings.keys()
	var bad := []
	for k in ks:
		var v = Strings.t(k)
		if not (v is String) or v == "" or not (k as String).contains(".") or (k as String) != (k as String).to_lower():
			bad.append(k)
	t.check(ks.size() > 200 and bad.is_empty(), "catalog: %d keys, all lowercase dotted with non-empty text %s" % [ks.size(), bad.slice(0, 3)])
	Strings.missing.clear()

func _source_keys() -> void:
	var used := {}
	var re := RegEx.new()
	re.compile('Strings\\.(t|n)\\(\\s*"([^"]+)"\\s*[,)]')
	var all_src := ""
	for f in _src_files():
		if f.ends_with("strings.gd"):
			continue   # its doc comments contain example calls
		var s := FileAccess.get_file_as_string(f)
		all_src += s
		for m in re.search_all(s):
			used[m.get_string(2)] = m.get_string(1)
	var undefined := []
	for k in used:
		if used[k] == "n":
			if not (Strings.has(k + ".one") and Strings.has(k + ".other")):
				undefined.append(k + " (plural needs .one/.other)")
		elif not Strings.has(k):
			undefined.append(k)
	t.check(undefined.is_empty(), "every Strings.t/n call with a literal key refers to a catalog entry (%d keys used) %s" % [used.size(), undefined.slice(0, 4)])
	var unused := []
	for k in Strings.keys():
		var root: String = k.trim_suffix(".one").trim_suffix(".other")
		var referenced: bool = used.has(k) or used.has(root) or all_src.contains('"%s"' % k)
		var dynamic: bool = k.begins_with("event.") or k.begins_with("chapter.") or k.begins_with("diff.")   # built as prefix + value at runtime
		if not referenced and not dynamic:
			unused.append(k)
	t.check(unused.is_empty(), "no dead catalog entries (%d unused) %s" % [unused.size(), unused.slice(0, 4)])

func _runtime_missing() -> void:
	Strings.missing.clear()
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://l10n_%d.json" % OS.get_process_id()
	main.build_music = false
	t.root.add_child(main)
	await t.process_frame
	main.show_title(); main.show_campaign(); main.show_missions(1)
	main.load_mission("m3_vault")
	for tab in ["briefing", "intel", "challenges"]:
		main._set_brief_tab(tab)
	main._close_sheet()
	for a in main.mission.data["reference_solutions"][0]["actions"].slice(0, 5):
		main.planner.try_append(a)
	main._refresh_plan()
	for p in [["actions", "a"], ["help", "h"], ["legend", "l"], ["challenges", "c"], ["event_log", "e"], ["settings", "s"], ["settings_gameplay", "g"], ["settings_display", "d"], ["settings_audio", "a"], ["settings_access", "x"], ["settings_data", "s"], ["settings_about", "a"]]:
		main._show_page(p[0], p[1])
	main._close_sheet()
	main._wait_sheet(); main._more_sheet(); main._confirm_clear(); main._close_bottom()
	main.planner.clear()
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan(); main._execute(); main.seek(1.0e9, false)
	main._refresh_event_log()
	main._edit_plan(); main.planner.clear()
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan(); main._execute(); main.seek(1.0e9, false)
	main.save_mgr.last_error = {"message": "x"}
	main._update_save_ui()
	t.check(Strings.missing.is_empty(), "visiting every screen, page, sheet and both debriefs produces no missing catalog key %s" % [Strings.missing.slice(0, 5)])
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame

func _placeholders_and_plurals() -> void:
	var ph := RegEx.new()
	ph.compile("\\{([a-z_]+)\\}")
	var roots := {}
	for k in Strings.keys():
		if k.ends_with(".one") or k.ends_with(".other"):
			roots[k.trim_suffix(".one").trim_suffix(".other")] = true
	var bad := []
	for r in roots:
		if not (Strings.has(r + ".one") and Strings.has(r + ".other")):
			bad.append(r)
			continue
		var a := []
		var b := []
		for m in ph.search_all(Strings.t(r + ".one")):
			a.append(m.get_string(1))
		for m in ph.search_all(Strings.t(r + ".other")):
			b.append(m.get_string(1))
		a.sort(); b.sort()
		if a != b:
			bad.append(r + " placeholders differ")
	t.check(bad.is_empty() and roots.size() >= 1, "plural keys have .one and .other with identical placeholders (%d plural key(s)) %s" % [roots.size(), bad])
	t.check(Strings.n("plan.wait", 1) == "Wait 1 tick" and Strings.n("plan.wait", 3) == "Wait 3 ticks", "plural: 1 tick / 3 ticks chosen by the rule, not by appending an 's'")
	t.check(Strings.t("ui.intel_item_cost", {"label": "Guard", "cost": 2}) == "Guard (2 pt)", "named placeholders are substituted")
	t.check(Strings.t("ui.intel_item_cost", {"label": "Guard"}) == "Guard ({cost} pt)", "a missing argument stays visible instead of silently vanishing")
	var none := Strings.t("no.such.key")
	t.check(none == "[[no.such.key]]" and Strings.missing.has("no.such.key"), "an unknown key is loud ([[key]]) and recorded")
	Strings.missing.clear()

func _pseudo_format() -> void:
	Strings.set_pseudo(true)
	var s := Strings.t("ui.tick_d_d")
	var plain := "Tick %d / %d"
	Strings.set_pseudo(false)
	var base := Strings.t("ui.tick_d_d")
	var ok := s.begins_with("⟦") and s.ends_with("⟧") and s.length() >= int(base.length() * 1.3) and (s % [3, 9]).contains("3") and (s % [3, 9]).contains("9")
	t.check(ok and base == plain, "pseudo-locale: wrapped, >= 30%% longer, and %%d formats still work (%s)" % s)
	Strings.set_pseudo(true)
	var rich := Strings.t("help.body")
	Strings.set_pseudo(false)
	t.check(rich.contains("[b]") and rich.contains("[/b]") and not rich.contains("[[b"), "pseudo-locale keeps [bbcode] tags intact")

func _literal_ratchet() -> void:
	var re := RegEx.new()
	re.compile('"((?:[^"\\\\]|\\\\.)*)"')
	var left := []
	for f in _src_files():
		if DEFERRED_FILES.has(f) or f.contains("/sim/") and not f.ends_with("plan_validator.gd") or f.ends_with("art.gd") or f.ends_with("style.gd") or f.ends_with("board.gd") or f.ends_with("sfx.gd") or f.ends_with("synth.gd") or f.ends_with("music.gd") or f.ends_with("strings.gd") or f.ends_with("fs.gd") or f.ends_with("preview.gd") or f.ends_with("map_thumb.gd") or f.ends_with("event_marks.gd"):
			continue
		for line in FileAccess.get_file_as_string(f).split("\n"):
			var st := line.strip_edges()
			if st.begins_with("#") or st.begins_with("const ") or st.contains("preload(") or st.contains("Strings."):
				continue
			for m in re.search_all(line):
				var s: String = m.get_string(1)
				if s.length() < 4 or s.begins_with(("res://")) or s.begins_with("user://") or s.begins_with("E_") or s.begins_with("@"):
					continue
				var words := s.split(" ")
				if words.size() >= 3 and s.contains(" ") and s.to_lower() != s or (s.count(" ") >= 2 and s.find("_") < 0 and s.find("(") < 0):
					left.append("%s: %s" % [f.get_file(), s.left(40)])
	print("    untranslated multi-word literals left (deferred work): %d" % left.size())
	t.check(left.size() <= LITERAL_BASELINE, "ratchet: %d player-facing multi-word literals remain outside the catalog (limit %d); lower the limit as strings move" % [left.size(), LITERAL_BASELINE])
	if true:
		for x in left.slice(0, 15):
			print("      ", x)

## Pseudo-locale layout: every screen with ~35% longer, accented text must still fit and not overflow (ui_suite audit rules).
func _pseudo_layout() -> void:
	var ui = UiSuite.new()
	ui.t = t
	Strings.set_pseudo(true)   # BEFORE the scene is built: the static labels are created in _ready
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://l10n_layout_%d.json" % OS.get_process_id()
	main.build_music = false
	t.root.add_child(main)
	await t.process_frame
	t.check(main.exec_btn.text.begins_with("⟦") and main.title.play_btn.text.begins_with("⟦"), "pseudo-locale really reaches the static UI text (EXECUTE: %s)" % main.exec_btn.text)
	var original: Vector2i = t.root.size
	var problems: Array = []
	var audits := 0
	for cfg in [[393, 852], [360, 640]]:
		t.root.size = Vector2i(cfg[0], cfg[1])
		await t.process_frame
		await t.process_frame
		var vp: Vector2 = main.get_viewport_rect().size
		var tag := "pseudo %dx%d" % [cfg[0], cfg[1]]
		main.show_title(); await t.process_frame; await t.process_frame
		problems.append_array(ui._audit(main, vp, tag + " menu")); audits += 1
		main.show_campaign(); await t.process_frame; await t.process_frame
		problems.append_array(ui._audit(main, vp, tag + " campaign")); audits += 1
		main.show_missions(2); await t.process_frame; await t.process_frame
		problems.append_array(ui._audit(main, vp, tag + " missions")); audits += 1
		main.load_mission("m3_vault"); await t.process_frame
		for tab in ["briefing", "intel", "challenges"]:
			main._set_brief_tab(tab); await t.process_frame
			problems.append_array(ui._audit(main, vp, tag + " briefing:" + tab)); audits += 1
		main._close_sheet()
		for a in main.mission.data["reference_solutions"][0]["actions"].slice(0, 6):
			main.planner.try_append(a)
		main._refresh_plan(); await t.process_frame; await t.process_frame
		problems.append_array(ui._audit(main, vp, tag + " plan")); audits += 1
		for pg in ["actions", "legend", "event_log", "settings", "settings_gameplay", "settings_display", "settings_audio", "settings_access", "settings_data"]:
			main._show_page(pg, "x"); await t.process_frame; await t.process_frame
			problems.append_array(ui._audit(main, vp, tag + " page:" + pg)); audits += 1
			main._close_sheet()
		main._wait_sheet(); await t.process_frame
		problems.append_array(ui._audit(main, vp, tag + " bottom:wait")); audits += 1
		main._close_bottom()
		main.planner.clear()
		for a in main.mission.data["known_failures"][0]["actions"]:
			main.planner.try_append(a)
		main._refresh_plan(); main._execute(); main.seek(1.0e9, false); await t.process_frame; await t.process_frame
		problems.append_array(ui._audit(main, vp, tag + " failure debrief")); audits += 1
		main._close_sheet(); main._edit_plan()
	# negative control: with 200% extra text the same audit MUST find problems, otherwise the audit is blind to text growth
	Strings.pseudo_pad = 2.0
	var main2 = load("res://src/ui/main.tscn").instantiate()
	main2.save_path = main.save_path + "2"
	main2.build_music = false
	t.root.add_child(main2)
	await t.process_frame
	t.root.size = Vector2i(360, 640)
	await t.process_frame
	await t.process_frame
	main2.load_mission("m3_vault")
	main2._close_sheet()
	for a in main2.mission.data["reference_solutions"][0]["actions"].slice(0, 6):
		main2.planner.try_append(a)
	main2._refresh_plan()
	await t.process_frame
	await t.process_frame
	var ctl: Array = ui._audit(main2, main2.get_viewport_rect().size, "control")
	t.check(not ctl.is_empty(), "negative control: +200%% text makes the layout audit report problems (%d), so the +35%% pass above is meaningful" % ctl.size())
	Strings.pseudo_pad = 0.35
	main2.queue_free()
	Strings.set_pseudo(false)
	t.root.size = original
	for p in problems.slice(0, 12):
		print("    PSEUDO-LAYOUT: ", p)
	t.check(audits >= 30 and problems.is_empty(), "pseudo-locale (+35%% text) layout: %d states at 2 portrait sizes, %d problems (clipping, overlap, touch size, text fit)" % [audits, problems.size()])
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame
