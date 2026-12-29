#!/bin/sh
# Reproduce the existing Godot acceptance harness without touching local saves
# or committed receipts. Requires Godot 4.3, Python 3 and GNU timeout.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
engine=${1:-godot}
engine=$(command -v "$engine") || { echo "Godot executable not found" >&2; exit 1; }
case "$engine" in
  /*) ;;
  *) engine=$(CDPATH= cd -- "$(dirname -- "$engine")" && pwd)/$(basename -- "$engine");;
esac
run=$(mktemp -d)
trap 'rm -rf -- "$run"' EXIT
export HOME="$run/home" XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$run/receipts"
cp -R "$root/game" "$run/game"
rm -rf -- "$run/game/.godot"
version=$("$engine" --version)
printf 'Godot: %s\n' "$version"
case "$version" in
  4.3.stable.official.77dcf97d8*) ;;
  *) echo "Verification requires pinned Godot 4.3.stable.official.77dcf97d8" >&2; exit 1;;
esac
check() {
  name=$1
  shift
  log="$run/$name.log"
  if ! timeout 120 "$engine" --headless --path "$run/game" "$@" >"$log" 2>&1; then
    cat "$log"
    echo "$name failed or timed out" >&2
    exit 1
  fi
  cat "$log"
  if grep -E 'SCRIPT ERROR:|Parse Error:|Compilation failed' "$log" >/dev/null; then
    echo "$name encountered script compilation/runtime errors" >&2
    exit 1
  fi
}
check import --import
check data --script res://tools/validate_data.gd
grep -F '[validate_data] fatal=0 findings=5 verdict=PASS' "$run/data.log" >/dev/null
check assets --script res://tools/validate_assets.gd
grep -F '[validate_assets] missing_required=0 verdict=PASS' "$run/assets.log" >/dev/null
check flow res://tests/scene_flow/SmokeHarness.tscn -- --smoke
python3 - "$run/receipts/first_hour_smoke_report.json" <<'PY'
import json
import sys
from pathlib import Path

report = json.loads(Path(sys.argv[1]).read_text())
expected = {f"STEP-{i:03d}" for i in range(1, 11)}
if (
    report.get("verdict") != "PASS"
    or report.get("failures") != 0
    or set(report.get("steps", {})) != expected
    or not all(item.get("pass") is True for item in report["steps"].values())
    or report.get("final_state", {}).get("slice_complete") is not True
):
    raise SystemExit("Scene-flow receipt does not prove all ten steps")
print("Verified fresh scene-flow receipt: 10/10 steps; slice_complete=true")
PY
