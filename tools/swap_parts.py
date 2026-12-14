"""Swap two pieces of a rig (front <-> back) and rebuild it. Rig Editor "Swap front/back".

    python tools/swap_parts.py <id> <part_a> <part_b>
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import build_rig  # noqa: E402

rid, a, b = sys.argv[1:4]
sp = dict(build_rig.SPECS[rid])
parts = {n: list(p) for n, p in sp["parts"].items()}
parts[a], parts[b] = parts[b], parts[a]
sp["parts"] = parts
path = ROOT / "tools/rig_specs_custom.json"
specs = json.loads(path.read_text()) if path.exists() else {}
specs[rid] = sp
path.write_text(json.dumps(specs, indent=1))
r = subprocess.run([sys.executable, str(ROOT / "tools/build_rig.py"), rid], capture_output=True, text=True)
print(r.stdout, r.stderr)
sys.exit(r.returncode)
