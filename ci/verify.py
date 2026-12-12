"""Fail closed on missing roots; produce a candidate version-locked metapackage."""
import json
import sys
from pathlib import Path

registry, manifest, output = map(Path, sys.argv[1:])
pack = json.loads(manifest.read_text())
installed = json.loads(registry.read_text())["installed_modules"]
modules = {key: value["source_module"] for key, value in installed.items()}
# KSPBurst-Full is a virtual identifier provided by the actual compiler.
# Require the concrete compiler, not merely the Lite plugins, and retain
# the exact version in the lock. CKAN already enforces the version bounds.
satisfied = set(modules)
compiler = modules.get("KSPBurst", {})
if "KSPBurst-Full" in compiler.get("provides", []):
    satisfied.add("KSPBurst-Full")
missing = {d["name"] for d in pack["depends"]} - satisfied
if missing:
    raise SystemExit("Missing requested mods: " + ", ".join(sorted(missing)))
forbidden = {d["name"] for d in pack.get("conflicts", [])}
for key, module in modules.items():
    if key in forbidden or forbidden.intersection(module.get("provides", [])):
        raise SystemExit(f"Forbidden dependency: {key}")
lock = dict(pack)
lock["identifier"] = pack["identifier"] + "Locked"
lock["name"] = pack["name"] + " (candidate lock)"
lock["depends"] = [
    {"name": key, "version": module["version"]}
    for key, module in sorted(modules.items())
    if key not in (pack["identifier"], lock["identifier"]) and module.get("kind") != "dlc"
]
if not lock["depends"] or any(not isinstance(d["version"], str) for d in lock["depends"]):
    raise SystemExit("Unexpected CKAN registry version format")
output.write_text(json.dumps(lock, indent=2) + "\n")
print(f"Verified requested roots; exported {len(lock['depends'])} exact mod versions.")
