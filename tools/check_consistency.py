#!/usr/bin/env python3
"""Source/document consistency gate (plan 4.2, 21). Exit 1 on any mismatch. Facts come from source, not from prose."""
import glob, json, os, re, sys
os.chdir(os.path.join(os.path.dirname(__file__), ".."))
bad = []
def chk(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok: bad.append(msg)
ep = open("export_presets.cfg").read()
names = set(re.findall(r'^version/name="([^"]+)"', ep, re.M)); codes = set(re.findall(r'^version/code=(\d+)', ep, re.M))
chk(len(names) == 1 and len(codes) == 1, "both export presets share one version name/code %s/%s" % (names, codes))
ver = next(iter(names))
cl = open("CHANGELOG.md").read()
m = re.search(r"^## (\d+\.\d+\.\d+)", cl, re.M)
chk(bool(m) and m.group(1) == ver, "CHANGELOG top entry (%s) == export version (%s)" % (m.group(1) if m else None, ver))
proj = open("project.godot").read()
chk("window/handheld/orientation=1" in proj, "project orientation is portrait (=1)")
# missions: files == MISSIONS registry == docs/missions records
files = sorted(os.path.basename(f)[:-5] for f in glob.glob("missions/*.json") if not os.path.basename(f).startswith("_"))
reg = re.search(r"const MISSIONS := \[(.*?)\]", open("src/ui/main.gd").read(), re.S)
reg = re.findall(r'"([^"]+)"', reg.group(1)) if reg else []
chk(sorted(reg) == files, "MISSIONS registry (%d) matches mission files (%d)" % (len(reg), len(files)))
recs = sorted(os.path.basename(f)[:-3] for f in glob.glob("docs/missions/*.md") if not f.endswith("README.md"))
chk(recs == files, "every mission has a design record in docs/missions")
ids = [json.load(open("missions/%s.json" % i))["id"] for i in files]
chk(ids == files, "mission id fields equal their file names")
chk(len(set(ids)) == len(ids), "mission ids unique")
chs = [json.load(open("missions/%s.json" % i))["chapter"] for i in reg]
chk(chs == sorted(chs), "chapters contiguous in campaign order %s" % chs)
tm = open("TEST_MATRIX.md").read()
chk("landscape" not in open("README.md").read().lower().replace("no landscape", ""), "README makes no landscape claim")
# --- document governance (plan 4.2 / 21) ---
CURRENT = ["README.md", "SSOT.md", "DESIGN_SYSTEM.md", "KNOWN_ISSUES.md", "TEST_MATRIX.md", "RELEASE_READINESS.md", "ASSETS.md",
           "docs/STORE_LISTING.md", "docs/PRIVACY_POLICY.md", "docs/GAME_RULES.md", "docs/RELEASE_CHECKLIST.md", "docs/SOURCE_OF_TRUTH.md", "docs/SIM_TICK_CONTRACT.md"]
HISTORICAL = ["GAME_DESIGN_AUDIT.md", "UI_UX_AUDIT.md", "PRE_PLAYTEST_READINESS_AUDIT.md", "PLAYER_STUDY.md", "QUALITY_SCORECARD.md", "IMPLEMENTATION_ROADMAP.md"]
import subprocess
def commit_exists(sha):
    return subprocess.run(["git", "cat-file", "-e", sha + "^{commit}"], capture_output=True).returncode == 0
for f in CURRENT:
    t = open(f).read()
    m = re.search(r"Last verified against commit `([0-9a-f]{7,40})`", t)
    chk(bool(m) and commit_exists(m.group(1)), "%s carries a 'last verified against commit' line naming a real commit" % f)
    stale = [l.strip()[:70] for l in t.splitlines() if re.search(r"\bseven\b|\b7 missions\b|\b0\.9\.0\b|\b0\.10\.0\b", l, re.I) and "istoric" not in l]
    chk(not stale, "%s has no stale seven-mission / 0.9.0 / 0.10.0 statements %s" % (f, stale[:2]))
    land = [l.strip()[:70] for l in t.splitlines() if "landscape" in l.lower() and not re.search(r"old UI|portrait|replac|no landscape|not landscape", l, re.I)]
    chk(not land, "%s makes no current landscape claim %s" % (f, land[:2]))
for f in HISTORICAL:
    chk("STATUS: HISTORICAL" in open(f).read(), "%s is marked HISTORICAL" % f)
sys.exit(1 if bad else 0)
