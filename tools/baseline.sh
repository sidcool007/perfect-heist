#!/usr/bin/env bash
# Phase 0 baseline: records commit/env, runs the whole suite once, keeps raw output, writes summary.json + summary.md.
# Usage: GODOT=/path/to/godot tools/baseline.sh [outdir]   (default docs/audit/baseline/<short-sha>)
set -uo pipefail
cd "$(dirname "$0")/.."
G="${GODOT:-godot}"
SHA=$(git rev-parse --short HEAD); OUT="${1:-docs/audit/baseline/$SHA}"; mkdir -p "$OUT"
DIRTY=$(git status --porcelain | wc -l)
if [ -z "${REPORT_ONLY:-}" ]; then
"$G" --headless --path . --import > /dev/null 2>&1
S=$(date +%s)
"$G" --headless --path . -s res://tests/run_tests.gd > "$OUT/tests_core_raw.txt" 2>&1; CORE_EXIT=$?
CORE_T=$(( $(date +%s) - S ))
: > "$OUT/tests_suites_raw.txt"; : > "$OUT/suites.tsv"
for s in save solver schema ui board content accessibility guard audio tutorial player_experience design simkey tickorder savematrix campaign exploit cvd l10n; do
  a=$(date +%s); r=$("$G" --headless --path . -s res://tools/run_suite.gd -- $s 2>&1 | tee -a "$OUT/tests_suites_raw.txt" | grep -E "^$s: [0-9]+ passed"); e=${PIPESTATUS[0]}
  p=$(echo "$r" | sed -E 's/.*: ([0-9]+) passed, ([0-9]+) failed.*/\1/'); f=$(echo "$r" | sed -E 's/.*: ([0-9]+) passed, ([0-9]+) failed.*/\2/')
  printf "%s\t%s\t%s\t%s\n" "$s" "${p:-0}" "${f:-?}" "$(( $(date +%s) - a ))" >> "$OUT/suites.tsv"
done
fi   # REPORT_ONLY skips the runs and rebuilds the report from the raw files already in $OUT
CORE_EXIT=${CORE_EXIT:-0}; CORE_T=${CORE_T:-0}
CORE_P=$(grep -E "^[0-9]+ passed, [0-9]+ failed" "$OUT/tests_core_raw.txt" | tail -1 | sed -E 's/^([0-9]+) passed.*/\1/')
CORE_F=$(grep -E "^[0-9]+ passed, [0-9]+ failed" "$OUT/tests_core_raw.txt" | tail -1 | sed -E 's/.*, ([0-9]+) failed.*/\1/')
ENGINE_ERR=$(cat "$OUT"/tests_*_raw.txt | grep -cE "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:")
python3 - "$OUT" "$SHA" "$DIRTY" "$CORE_EXIT" "$CORE_T" "${CORE_P:-0}" "${CORE_F:-?}" "$ENGINE_ERR" "$G" <<'PY'
import sys, json, subprocess, os, shutil, datetime
out, sha, dirty, cexit, ct, cp, cf, eerr, godot = sys.argv[1:10]
def sh(c):
    try: return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
    except Exception: return ""
suites = []
for l in open(out + "/suites.tsv"):
    n, p, f, t = l.rstrip("\n").split("\t"); suites.append({"suite": n, "passed": int(p), "failed": f if not f.isdigit() else int(f), "seconds": int(t)})
# NOTE: tests/run_tests.gd already runs every suite (lines 50-61), so its total INCLUDES them; the standalone suite runs below are a
# per-suite cross-check, not additional tests. Summing both would double count.
incon = []
for fn in ("tests_core_raw.txt", "tests_suites_raw.txt"):
    for l in open(out + "/" + fn):
        if "INCONCLUSIVE:" in l: incon.append(l.strip()[:200])
tot = int(cp)
suites_sum = sum(s["passed"] for s in suites)
failed = (int(cf) if cf.isdigit() else 1) + sum((s["failed"] if isinstance(s["failed"], int) else 1) for s in suites)
d = {"commit": sh("git rev-parse HEAD"), "branch": sh("git branch --show-current"), "worktree_dirty_files": int(dirty),
     "date_utc": datetime.datetime.utcnow().isoformat() + "Z", "version": sh("grep -m1 '^version/name' export_presets.cfg"),
     "godot": sh(godot + " --version | tail -1"), "java": sh("java -version 2>&1 | head -1") or "not on PATH",
     "export_templates_4.3": os.path.isdir(os.path.expanduser("~/.local/share/godot/export_templates/4.3.stable")),
     "android_sdk_env": bool(os.environ.get("ANDROID_SDK")), "release_keystore_env_set": bool(os.environ.get("PH_KEYSTORE")),
     "commands": ["godot --headless --path . -s res://tests/run_tests.gd", "godot --headless --path . -s res://tools/run_suite.gd -- <suite>"],
     "core": {"exit": int(cexit), "passed": int(cp), "failed": cf, "seconds": int(ct)}, "suites": suites,
     "total_passed": tot, "suites_standalone_sum": suites_sum, "core_own_derived": tot - suites_sum, "reconciliation": "full run total %d = standalone suites %d + core-own %d (core-own is derived by subtraction, not independently counted)" % (tot, suites_sum, tot - suites_sum), "total_failed": failed, "engine_error_lines": int(eerr),
     "inconclusive": incon, "skipped": "the harness has no skip mechanism; undecidable cases are reported as INCONCLUSIVE (listed in inconclusive)",
     "status": "PASS" if failed == 0 and int(eerr) == 0 and int(cexit) == 0 else "FAIL"}
json.dump(d, open(out + "/summary.json", "w"), indent=1)
md = ["# Baseline %s (%s)" % (sha, d["date_utc"]), "", "Status **%s** — full run: %d passed, %s failed (including standalone-suite re-runs), %d engine error lines, core exit %s." % (d["status"], tot, failed, int(eerr), cexit), "",
      "Commit `%s`, branch `%s`, dirty files %s, %s, %s." % (d["commit"], d["branch"], dirty, d["version"], d["godot"]), "",
      "| Suite | Passed | Failed | Seconds |", "|---|---|---|---|", "| core (`tests/run_tests.gd`) | %s | %s | %s |" % (cp, cf, ct)]
md += ["| %s | %s | %s | %s |" % (s["suite"], s["passed"], s["failed"], s["seconds"]) for s in suites]
md += ["", "Reconciliation: " + d["reconciliation"] + ".", "", "Inconclusive cases: %d (each listed in summary.json). " % len(incon) + d["skipped"], "", "Raw output: `tests_core_raw.txt`, `tests_suites_raw.txt`."]
open(out + "/summary.md", "w").write("\n".join(md) + "\n")
print(open(out + "/summary.md").read())
PY
