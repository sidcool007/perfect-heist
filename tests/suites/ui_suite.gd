## Workstream D regression tests: UI layout audit (clipping, overlap, reachability, touch size) at several viewports and
## UI scales, plus modal navigation and replay-seek consistency.
extends RefCounted

const FaultyFS = preload("res://tests/faulty_fs.gd")
const Preview = preload("res://src/app/preview.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Mission = preload("res://src/sim/mission.gd")
const Gen = preload("res://tests/mission_gen.gd")

var t
# [window w, window h, ui_scale]: the portrait verification set from the spec (dp-sized windows; the game keeps a 393-wide logical
# layout on phones and expands on tablets) plus one larger-UI-scale case.
const CONFIGS := [[393, 852, 1.0], [360, 640, 1.0], [360, 800, 1.0], [432, 960, 1.0], [800, 1280, 1.0], [360, 640, 1.2]]
const TOUCH_FLOOR := 48

func run(runner) -> void:
	t = runner
	print("UI layout audit + preview + replay (workstream D)")
	_preview_equivalence()
	await _briefing_shows_learning_outcome()
	await _presentation()
	await _replay_seek()
	await _layout_audit()

func _is_interactive(n: Node) -> bool:
	return n is BaseButton or n is Slider or n is ItemList

func _collect(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Control and not c.is_visible_in_tree():
			continue
		if c is Control and _is_interactive(c) and c.name != "Scrim":
			out.append(c)
		_collect(c, out)

func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func _label_of(c: Control) -> String:
	var txt := ""
	if c is Button:
		txt = c.text
	return "%s(%s)" % [c.name, txt.left(24)]

## Returns a list of problem strings for the visible UI at this moment.
func _audit(main, vp: Vector2, state: String) -> Array:
	var problems: Array = []
	var items: Array = []
	_collect(main, items)
	if main.bottom_open():   # a bottom sheet (and a page) deliberately cover and block everything beneath them
		items = items.filter(func(c): return main.bsheet_layer.is_ancestor_of(c) or main.save_banner.is_ancestor_of(c))
	elif main.sheet_open():
		items = items.filter(func(c): return main.sheet_layer.is_ancestor_of(c) or main.save_banner.is_ancestor_of(c))
	var bounds := Rect2(Vector2(-1, -1), vp + Vector2(2, 2))
	var fixed: Array = []
	for c in items:
		var r: Rect2 = c.get_global_rect()
		if _in_scroll(c):
			# content that scrolls may extend beyond its viewport by design; its SCROLLER must be on screen
			var p: Node = c.get_parent()
			while p != null and not (p is ScrollContainer):
				p = p.get_parent()
			if p != null and not bounds.encloses(p.get_global_rect()):
				problems.append("%s: scroller of %s is off-screen" % [state, _label_of(c)])
			continue
		fixed.append(c)
		if not bounds.encloses(r):
			problems.append("%s: %s clipped/off-screen %s vs viewport %s" % [state, _label_of(c), r, vp])
		if c is BaseButton and (r.size.y < TOUCH_FLOOR - 0.5 or r.size.x < TOUCH_FLOOR - 0.5):
			problems.append("%s: %s touch target below the 48 px floor %s" % [state, _label_of(c), r.size])
		if c is Slider and r.size.y < 40:
			problems.append("%s: slider %s too thin %s" % [state, c.name, r.size])
		if c is Button and not (c is OptionButton) and r.size.x + 1.0 < c.get_minimum_size().x:
			problems.append("%s: %s text does not fit (%s < %s)" % [state, _label_of(c), r.size.x, c.get_minimum_size().x])
	for i in fixed.size():
		for j in range(i + 1, fixed.size()):
			var a: Control = fixed[i]
			var b: Control = fixed[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var inter: Rect2 = a.get_global_rect().intersection(b.get_global_rect())
			if inter.size.x > 2.0 and inter.size.y > 2.0:
				problems.append("%s: %s overlaps %s" % [state, _label_of(a), _label_of(b)])
	return problems

func _settle(n: int = 3) -> void:
	for i in n:
		await t.process_frame

func _layout_audit() -> void:
	var path := "user://uiaudit_%d.json" % OS.get_process_id()
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)
	var fs = FaultyFS.new()
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = path
	main.save_fs = fs
	t.root.add_child(main)
	await _settle()
	var all_problems: Array = []
	var audits := 0
	await _audit_selftest(main)
	var original_size: Vector2i = t.root.size
	for cfg in CONFIGS:
		t.root.size = Vector2i(cfg[0], cfg[1])
		main.save_mgr.set_setting("ui_scale", cfg[2])
		main._apply_settings()
		await _settle()
		var vp: Vector2 = main.get_viewport_rect().size
		var tag := "%dx%d@%.1f(logical %dx%d)" % [cfg[0], cfg[1], cfg[2], vp.x, vp.y]
		# --- menus: main menu, chapters, missions
		main.show_title()
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " menu"))
		main.show_campaign()
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " campaign"))
		main.show_missions(1)
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " missions"))
		audits += 3
		# --- planning screens in missions with camera + intel + (m4) noisemaker
		for mid in ["m3_vault", "m4_loading_dock", "m5_penthouse", "m6_server_farm"]:
			main.load_mission(mid)
			await _settle()
			for tab in ["briefing", "intel", "challenges"]:
				main._set_brief_tab(tab)
				await _settle()
				all_problems.append_array(_audit(main, vp, "%s %s briefing:%s" % [tag, mid, tab]))
				audits += 1
			main._set_brief_tab("briefing")
			main._close_sheet()
			for a in main.mission.data["reference_solutions"][0]["actions"].slice(0, 6):
				main.planner.try_append(a)
			main._refresh_plan()
			await _settle()
			all_problems.append_array(_audit(main, vp, "%s %s plan" % [tag, mid]))
			audits += 1
			for page in [["actions", "Action list"], ["briefing", "Briefing"], ["help", "How to play"], ["legend", "Legend"], ["challenges", "Challenges"], ["event_log", "Event log"]]:
				main._show_page(page[0], page[1])
				await _settle()
				all_problems.append_array(_audit(main, vp, "%s %s page:%s" % [tag, mid, page[0]]))
				audits += 1
				main._close_sheet()
			main._wait_sheet()
			await _settle()
			all_problems.append_array(_audit(main, vp, "%s %s bottom:wait" % [tag, mid]))
			main._more_sheet()
			await _settle()
			all_problems.append_array(_audit(main, vp, "%s %s bottom:more" % [tag, mid]))
			main._confirm_clear()
			await _settle()
			all_problems.append_array(_audit(main, vp, "%s %s bottom:confirm-clear" % [tag, mid]))
			audits += 3
			main._close_bottom()
		# --- persistent save banner + toast together with the plan screen
		fs.hook = func(op, p): return "error" if op == "write" else ""
		main.save_mgr.set_setting("sound", true)
		main._save_now()
		main._say("A long ordinary toast message that wraps across the screen to make sure it never hides important controls.")
		await _settle(10)   # the banner resizes, then the content margin follows
		all_problems.append_array(_audit(main, vp, tag + " plan+banner+toast"))
		audits += 1
		fs.hook = Callable()
		main._save_now()
		# --- settings pages
		for page in [["settings", "Settings"], ["settings_gameplay", "Gameplay"], ["settings_display", "Display"], ["settings_audio", "Audio"], ["settings_access", "Accessibility"], ["settings_data", "Data & Save"], ["settings_about", "About"]]:
			main._show_page(page[0], page[1])
			await _settle()
			all_problems.append_array(_audit(main, vp, "%s page:%s" % [tag, page[0]]))
			audits += 1
		main._close_sheet()
		# --- replay, debriefs
		main.load_mission("m1_gallery")
		main._close_sheet()
		main.planner.clear()
		for a in main.mission.data["reference_solutions"][0]["actions"]:
			main.planner.try_append(a)
		main._refresh_plan()
		main._execute()
		main._advance_to(5.0)
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " run"))
		audits += 1
		main._advance_to(1.0e9)
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " debrief(success)"))
		audits += 1
		main._close_sheet()
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " result-mode"))
		audits += 1
		main.load_mission("m3_vault")
		main._close_sheet()
		main.planner.clear()
		for a in main.mission.data["known_failures"][0]["actions"]:
			main.planner.try_append(a)
		main._refresh_plan()
		main._execute()
		main._advance_to(1.0e9)
		await _settle()
		all_problems.append_array(_audit(main, vp, tag + " debrief(failure)"))
		audits += 1
		t.check(main.detail.get_parent() != null and main.next_btn.get_parent() == null and main.deb_btns.get_child_count() >= 2, "%s: failure debrief actions (edit/retry/replay) present" % tag)
	t.root.size = original_size
	main.save_mgr.set_setting("ui_scale", 1.0)
	main._apply_settings()
	if not all_problems.is_empty():
		for p in all_problems.slice(0, 25):
			print("    LAYOUT: ", p)
	t.check(audits >= 150 and all_problems.is_empty(), "layout audit: %d screens/sheets x viewports, %d problems (clipping, overlap, touch size, text fit)" % [audits, all_problems.size()])
	# modal behaviour: nothing under an open sheet is reachable; back closes the sheet first
	main.load_mission("m3_vault")
	main._show_page("actions", "Action list")
	t.check(main.sheet_layer.mouse_filter == Control.MOUSE_FILTER_STOP and main.sheet_open(), "open sheet blocks input to the controls beneath it")
	var before: int = main.planner.actions.size()
	main.board.cell_clicked.emit(Vector2i(2, 2))
	t.check(main.planner.actions.size() == before, "taps on the board are ignored while a sheet is open")
	main._go_back()
	t.check(not main.sheet_open() and main.mode == main.Mode.PLAN, "back closes the sheet and stays in the mission")
	main._go_back()
	t.check(main.sheet_open() and main.current_page == "briefing", "back from planning returns to the briefing")
	main._go_back()
	t.check(main.mode == main.Mode.MENU and main.menu_view == "missions", "back from the briefing returns to the mission list")
	main._go_back()
	t.check(main.menu_view == "chapters", "back from the mission list returns to the chapters")
	main._go_back()
	t.check(main.menu_view == "title", "back from the chapters returns to the main menu")
	main.queue_free()
	await _settle(2)
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)

## Negative controls: prove the audit can FAIL, so a clean result means something.
func _audit_selftest(main) -> void:
	main.load_mission("m4_loading_dock")
	main._close_sheet()
	await _settle()
	var vp: Vector2 = main.get_viewport_rect().size
	var base := _audit(main, vp, "selftest-baseline")
	var seen: Array = []
	_collect(main, seen)
	t.check(base.is_empty() and seen.filter(func(c): return not _in_scroll(c)).size() >= 5, "audit baseline is clean and actually inspects controls (%d fixed controls)" % seen.filter(func(c): return not _in_scroll(c)).size())
	# 1. a button too wide for the top bar -> pushes something off-screen / clips
	var wide := Button.new()
	wide.text = "WIDE"
	wide.custom_minimum_size = Vector2(vp.x * 1.5, 48)
	main.top_bar.add_child(wide)
	await _settle()
	var p1 := _audit(main, vp, "selftest-wide")
	t.check(p1.any(func(x): return x.contains("clipped")), "negative control: an oversized control is reported as clipped/off-screen")
	main.top_bar.remove_child(wide)
	wide.queue_free()
	await _settle()   # let the layout recover before measuring where the Execute button really is
	# 2. an overlapping control
	var ov := Button.new()
	ov.text = "OVERLAP"
	ov.custom_minimum_size = Vector2(120, 48)
	main.add_child(ov)   # a plain Control parent applies no layout, so the position sticks
	ov.global_position = main.exec_btn.get_global_rect().position
	ov.size = Vector2(120, 48)   # a non-container parent does not apply minimum sizes
	await _settle()
	var p2 := _audit(main, vp, "selftest-overlap")
	t.check(p2.any(func(x): return x.contains("overlaps")), "negative control: an overlapping control is reported")
	main.remove_child(ov)
	ov.queue_free()
	# 3. a tiny touch target
	var tiny := Button.new()
	tiny.text = "x"
	tiny.custom_minimum_size = Vector2(20, 20)
	main.add_child(tiny)
	tiny.global_position = Vector2(300, 200)
	tiny.size = Vector2(20, 20)
	await _settle()
	var p3 := _audit(main, vp, "selftest-tiny")
	t.check(p3.any(func(x): return x.contains("48 px floor")), "negative control: a sub-48px touch target is reported")
	main.remove_child(tiny)
	tiny.queue_free()
	await _settle()
	t.check(_audit(main, vp, "selftest-restored").is_empty(), "audit is clean again after removing the injected controls")

func _briefing_shows_learning_outcome() -> void:
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://brief_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await _settle()
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		main.load_mission(id)
		var texts := []
		for n in main.brief_info.find_children("*", "Label", true, false):
			texts.append(n.text)
		t.check(texts.any(func(x): return x.contains(main.mission.data["learning_outcome"])), "%s: the briefing states the learning outcome" % id)
		main._close_sheet()
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await _settle(2)

func _preview_equivalence() -> void:
	Preview.clear_cache()
	var missions := []
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		missions.append(Mission.load_file("res://missions/%s.json" % id))
	for sd in range(1, 21):
		var d := Gen.make(sd)
		if not d.is_empty():
			missions.append(Mission.from_dict(d))
	var cache_bad := 0
	var auth_bad := 0
	var checked := 0
	for mi in missions.size():
		var m = missions[mi]
		var real: bool = mi < 4
		# authoritative simulation with the player parked where no one can ever see or touch them
		var sim = Simulation.new(m)
		sim.player = Vector2i(-50, -50)
		for tick in range(0, Preview.MAX_TICK + 1):
			var cached := Preview.snapshot(m, tick)
			# the uncached reference re-simulates from tick 0 (slow): every tick for the real missions, every 10th for generated ones
			if (real or tick % 10 == 0) and str(cached) != str(Preview.snapshot_uncached(m, tick)):
				cache_bad += 1
			if tick >= sim.trace.size():   # the authoritative sim stopped (mission time limit): nothing left to compare against
				checked += 1
				continue
			var tr: Dictionary = sim.trace[tick]
			for i in cached["guards"].size():
				var pg: Dictionary = cached["guards"][i]
				var sg: Dictionary = tr["guards"][i]
				if pg["pos"] != sg["pos"] or pg["facing"] != sg["facing"] or pg["suspicion"] != sg["suspicion"] or pg["state"] != sg["state"]:
					auth_bad += 1
			for i in cached["cameras"].size():
				var pc: Dictionary = cached["cameras"][i]
				var sc: Dictionary = tr["cameras"][i]
				if pc["facing"] != sc["facing"] or pc["pos"] != sc["pos"] or pc["disabled"] != sc["disabled"]:
					auth_bad += 1
			checked += 1
			sim.step({"type": "wait"})
	t.check(checked > 2500 and cache_bad == 0, "cached preview == uncached reference (every tick for the real missions, every 10th for generated) 0..%d over %d missions (%d snapshots, %d differences)" % [Preview.MAX_TICK, missions.size(), checked, cache_bad])
	t.check(auth_bad == 0, "preview == authoritative Simulation (unseen player) for every guard/camera field at every tick (%d differences)" % auth_bad)
	# the cache is really used and callers cannot corrupt it
	var m0 = missions[0]
	var a := Preview.snapshot(m0, 7)
	a["guards"][0]["pos"] = Vector2i(99, 99)
	a["player"] = Vector2i(1, 1)
	t.check(Preview.snapshot(m0, 7)["guards"][0]["pos"] != Vector2i(99, 99) and not Preview.snapshot(m0, 7).has("player"), "mutating a returned snapshot never corrupts the cache")
	t.check(Preview.cache_size() >= missions.size(), "one cache entry per mission (%d)" % Preview.cache_size())
	# speed: cached lookup of tick 100 must not re-simulate (compare with uncached)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		Preview.snapshot(m0, 100)
	var cached_us := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	for i in 200:
		Preview.snapshot_uncached(m0, 100)
	var uncached_us := Time.get_ticks_usec() - t0
	t.check(cached_us * 3 < uncached_us, "cached lookups are much cheaper than re-simulating (cached %d us vs uncached %d us for 200 reads)" % [cached_us, uncached_us])
	# changed mission data gets a new cache entry (no stale previews)
	var d1 := Gen.make(3)
	var ma = Mission.from_dict(d1)
	var before := Preview.snapshot(ma, 5)
	d1["guards"] = []
	var mb = Mission.from_dict(d1)
	t.check(Preview.snapshot(mb, 5)["guards"].is_empty() and str(Preview.snapshot(ma, 5)) == str(before), "same id with different data does not reuse a stale cache entry")

func _replay_seek() -> void:
	var path := "user://seek_%d.json" % OS.get_process_id()
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = path
	t.root.add_child(main)
	await _settle()
	main.load_mission("m2_back_office")
	main._close_sheet()
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	var events: Array = main.result["events"]
	var last: int = main.result["trace"].size() - 1
	t.check(events.size() >= 3 and last > 20, "replay fixture has events to cross (%d events, %d ticks)" % [events.size(), last])
	main.paused = true
	main.sfx_log.clear()
	# forward audible: sounds for exactly the audible events crossed
	main.seek(20.0, true)
	var crossed_audible := 0
	for e in events:
		if int(e["tick"]) + 1 <= 20 and Sfx_name(e) != "":
			crossed_audible += 1
	t.check(main.sfx_log.size() == crossed_audible and main.next_event == main.events_behind(20), "forward seek to tick 20 plays exactly the %d crossed sounds (%d played)" % [crossed_audible, main.sfx_log.size()])
	var logged: int = main.sfx_log.size()
	# backward: silent, and the event pointer moves back with the playhead
	main.seek(5.0, false)
	t.check(main.sfx_log.size() == logged and main.next_event == main.events_behind(5) and int(main.run_tick) == 5, "backward seek is silent and rewinds the event pointer")
	# forward again: the sounds are heard again exactly once
	main.seek(20.0, true)
	t.check(main.sfx_log.size() == logged + (crossed_audible - _audible_behind(events, 5)) and main.next_event == main.events_behind(20), "seeking forward again replays only the events between 5 and 20")
	# jump to an event: silent, lands on the right tick
	main.result_btn.pressed.emit() if false else null
	var n_before: int = main.sfx_log.size()
	main._finish_for_test() if false else null
	# step back / step forward helpers
	main._step_back()
	t.check(int(main.run_tick) == 19 and main.sfx_log.size() == n_before, "step back moves exactly one tick, silently")
	main._step_once()
	t.check(int(main.run_tick) == 20, "step forward moves exactly one tick")
	# clamping at both ends
	main.seek(-50.0, false)
	t.check(main.run_tick == 0.0 and main.next_event == 0, "seek clamps at the start")
	# invariant under a random walk of seeks (forward/backward, audible/silent)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var ok := true
	var expected_sounds: int = main.sfx_log.size()
	var cur: int = int(main.run_tick)
	for step in 300:
		if main.mode != main.Mode.RUN:
			break
		var target := rng.randi_range(0, last - 1)   # never reach the end here (that would finish the mission)
		var audible := rng.randf() < 0.5
		if audible and target > cur:
			for e in events:
				if int(e["tick"]) + 1 <= target and int(e["tick"]) + 1 > cur and Sfx_name(e) != "":
					expected_sounds += 1
		main.seek(float(target), audible)
		cur = target
		if main.next_event != main.events_behind(cur) or int(main.run_tick) != cur:
			ok = false
	t.check(ok and main.sfx_log.size() == expected_sounds, "300 random seeks: event pointer always equals the playhead and sound count matches the forward crossings (%d sounds)" % main.sfx_log.size())
	# reaching the end finishes the mission exactly once and opens the debrief
	main.seek(1.0e9, true)
	t.check(main.mode == main.Mode.RESULT and main.sheet_open(), "reaching the end finishes the mission and opens the debrief")
	# in RESULT mode, jumping to a key moment (silent) lands on that moment without re-finishing
	var logged2: int = main.sfx_log.size()
	var tick0: int = int(main.result["events"][0]["tick"])
	main._jump_to_event(tick0)
	t.check(int(main.run_tick) == tick0 + 1 and main.sfx_log.size() == logged2 and main.mode == main.Mode.RESULT and not main.sheet_open(), "jump to key moment: right tick, silent, sheet closes, no second finish")
	main.queue_free()
	await _settle(2)
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)

func _audible_behind(events: Array, i: int) -> int:
	var n := 0
	for e in events:
		if int(e["tick"]) + 1 <= i and Sfx_name(e) != "":
			n += 1
	return n

func Sfx_name(e: Dictionary) -> String:
	return preload("res://src/app/sfx.gd").sound_for(e["type"])

func _presentation() -> void:
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://present_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await _settle()
	# --- menu: progress summary + what each mission teaches + how-to-play
	t.check(main.title.play_btn.text == "NEW GAME" and main.title.version_label.text.begins_with("v"), "a fresh save offers NEW GAME and shows the version (%s / %s)" % [main.title.play_btn.text, main.title.version_label.text])
	main.show_campaign()
	await _settle()
	t.check(main.cases.stars_label.text == "0 / %d" % (3 * main.MISSIONS.size()), "campaign shows total stars (%s)" % main.cases.stars_label.text)
	t.check(main.cases.find_child("Chapter_1", true, false) != null, "chapter cards are listed")
	main.show_missions(1)
	await _settle()
	var card: Button = main.menu_list.get_node("Mission_m1_gallery")
	var texts := []
	for n in card.find_children("*", "Label", true, false):
		texts.append(n.text)
	t.check(texts.any(func(x): return x.begins_with("M1")) and texts.any(func(x): return x.length() > 15), "mission card shows its number and the one-line skill (%s)" % [texts])
	main._show_page("help", "How to play")
	t.check(main.sheet_open() and main.help_text().contains("Pinch") and main.help_text().contains("EXECUTE") and main.help_text().contains("3 stars") and main.help_text().contains("NOISE"), "help sheet explains goal, symbols, guards, stars and zoom")
	main._close_sheet()
	# --- smooth playback glides only during continuous play, and never with reduce-motion
	main.load_mission("m1_gallery")
	main._close_sheet()
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main.paused = true
	main.seek(10.5, true, true)
	t.check(is_equal_approx(main.board.blend, 0.5) and not main.board.prev_view.is_empty(), "continuous playback blends halfway between ticks (blend %.2f)" % main.board.blend)
	main.seek(10.5, false, false)
	t.check(main.board.blend == 1.0 and main.board.prev_view.is_empty(), "jumps and steps snap (no gliding)")
	main.save_mgr.set_setting("reduce_motion", true)
	main.seek(12.5, true, true)
	t.check(main.board.blend == 1.0, "reduce-motion disables gliding even during playback")
	main.save_mgr.set_setting("reduce_motion", false)
	# --- the detection moment is ringed
	main.load_mission("m4_loading_dock")
	main._close_sheet()
	main.planner.clear()
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, true)
	var det := -1
	for e in main.result["events"]:
		if e["type"] == "detected" or e["type"] == "contact":
			det = int(e["tick"])
	t.check(det >= 0 and main._alert_cells_at(det + 1).size() >= 1 and main._alert_cells_at(det + 1)[0] == main.result["trace"][det + 1]["player"], "the detection tick rings the player's cell (tick %d)" % det)
	t.check(main._alert_cells_at(det).is_empty() and main._alert_cells_at(0).is_empty(), "no ring on other ticks")
	main.seek(float(det + 1), false)
	t.check(not main.board.alert_cells.is_empty(), "seeking to the detection moment puts the ring on the board")
	main.seek(float(maxi(det - 3, 0)), false)
	t.check(main.board.alert_cells.is_empty(), "moving away from it clears the ring")
	# --- path preview: pressing a cell shows the route a tap would add, without touching the plan
	main.load_mission("m1_gallery")
	main._close_sheet()
	main.planner.clear()
	var before: Array = main.planner.actions.duplicate(true)
	var entry: Vector2i = main.mission.grid.entry
	var target := Vector2i(-1, -1)
	for y in main.mission.grid.height:
		for x in main.mission.grid.width:
			var c := Vector2i(x, y)
			if target == Vector2i(-1, -1) and c.distance_to(entry) > 4 and main.mission.grid.is_walkable(c, false) and main.planner.preview_move(c)["error"] == "":
				target = c
	var pv: Dictionary = main.planner.preview_move(target)
	t.check(pv["error"] == "" and pv["path"].size() > 0 and pv["path"][pv["path"].size() - 1] == target, "preview_move returns the walk to the tapped cell (%d steps)" % pv["path"].size())
	t.check(main.planner.actions == before, "previewing never changes the plan")
	var wall := Vector2i(-1, -1)
	for y in main.mission.grid.height:
		for x in main.mission.grid.width:
			if wall == Vector2i(-1, -1) and not main.mission.grid.is_walkable(Vector2i(x, y), true):
				wall = Vector2i(x, y)
	var bad: Dictionary = main.planner.preview_move(wall)
	t.check(bad["error"] != "" and bad["path"].is_empty(), "a wall tap previews as refused with a reason (%s)" % bad["error"])
	main._on_cell_pressed(target)
	t.check(main.board.preview_path.size() > 0 and not main.board.preview_blocked, "pressing a legal cell puts the route on the board")
	main._on_cell_pressed(wall)
	t.check(main.board.preview_blocked and main.board.preview_path.is_empty(), "pressing a wall marks it refused")
	main.board.press_ended.emit()
	t.check(main.board.preview_path.is_empty() and not main.board.preview_blocked, "releasing clears the preview")
	main.mode = main.Mode.RUN
	main._on_cell_pressed(target)
	t.check(main.board.preview_path.is_empty(), "no preview outside planning")
	main.mode = main.Mode.PLAN
	# --- the route chip and the toast never show text on top of each other
	main._say("a message")
	t.check(main.toast.visible and main.route_chip.modulate.a == 0.0, "while a toast shows, the route chip is hidden")
	main.toast_timer.timeout.emit()
	t.check(not main.toast.visible and main.route_chip.modulate.a == 1.0, "when the toast fades, the chip returns")
	# --- the toast floats over the bottom of the map region only: never over the header or the dock
	main._say("hello")
	await _settle()
	var tr: Rect2 = main.toast.get_global_rect()
	t.check(main.message.get_global_rect().size.y >= 20.0 and main.message.get_global_rect().size.x >= 100.0, "the toast label keeps a real size (%s)" % [main.message.get_global_rect().size])
	var hits := 0
	for b in [main.back_btn, main.brief_btn, main.exec_btn, main.undo_btn, main.redo_btn, main.clear_btn, main.actions_btn, main.move_btn, main.wait_btn, main.more_btn]:
		if b != null and b.is_visible_in_tree() and tr.intersects(b.get_global_rect()):
			hits += 1
	t.check(main.map_region.get_global_rect().encloses(tr) and hits == 0, "the toast stays inside the map region and covers no control (%d overlaps)" % hits)
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await _settle(2)
