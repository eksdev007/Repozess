#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXCLUSIONS_FILE="${REPOSES_COVERAGE_EXCLUSIONS:-$ROOT_DIR/.coverage-exclusions}"
SHOW_TOP="${REPOSES_COVERAGE_TOP:-20}"
REUSE_EXISTING=0

PACKAGE_PATHS=(
  "."
  "Packages/ReposesCore"
  "Packages/ReposesIndexing"
  "Packages/ReposesGraph"
  "Packages/ReposesScene"
  "Packages/ReposesCanvasEngine"
  "Packages/ReposesShell"
)

usage() {
  cat <<'EOF'
usage: Scripts/coverage.sh [--reuse-existing] [--top N]

Runs coverage-enabled tests for the root package and local sub-packages,
merges their coverage profiles, then reports filtered "actual" coverage using
patterns from .coverage-exclusions.

options:
  --reuse-existing   Skip test execution and reuse existing coverage artifacts.
  --top N            Show the N lowest-covered included files (default: 20).
  -h, --help         Show this help text.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --reuse-existing)
      REUSE_EXISTING=1
      ;;
    --top)
      shift
      [[ $# -gt 0 ]] || {
        echo "missing value for --top" >&2
        exit 2
      }
      SHOW_TOP="$1"
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

run_tests() {
  local package_path="$1"
  echo "==> swift test --enable-code-coverage ($package_path)"
  swift test --package-path "$ROOT_DIR/$package_path" --enable-code-coverage
}

find_profdata() {
  local build_dir="$1/.build"
  find "$build_dir" -path '*/debug/codecov/default.profdata' -type f | sort | head -n 1
}

find_test_binary() {
  local build_dir="$1/.build"
  find "$build_dir" -path '*PackageTests.xctest/Contents/MacOS/*' -type f | sort | while IFS= read -r path; do
    [[ "$path" == *.dSYM* ]] && continue
    basename "$path"
    break
  done | while IFS= read -r binary_name; do
    find "$build_dir" -path "*/debug/*PackageTests.xctest/Contents/MacOS/$binary_name" -type f | sort | head -n 1
    break
  done
}

if [[ "$REUSE_EXISTING" -eq 0 ]]; then
  for package_path in "${PACKAGE_PATHS[@]}"; do
    run_tests "$package_path"
  done
fi

declare -a profdatas=()
declare -a objects=()

for package_path in "${PACKAGE_PATHS[@]}"; do
  absolute_package_path="$ROOT_DIR/$package_path"
  profdata="$(find_profdata "$absolute_package_path" || true)"
  object_path="$(find_test_binary "$absolute_package_path" || true)"

  if [[ -z "$profdata" || -z "$object_path" ]]; then
    echo "warning: missing coverage artifacts for $package_path" >&2
    continue
  fi

  profdatas+=("$profdata")
  objects+=("$object_path")
done

if [[ "${#profdatas[@]}" -eq 0 || "${#objects[@]}" -eq 0 ]]; then
  echo "no coverage artifacts found" >&2
  exit 1
fi

merged_profdata="$(mktemp "${TMPDIR:-/tmp}/reposes-coverage-profdata.XXXXXX")"
summary_json="$(mktemp "${TMPDIR:-/tmp}/reposes-coverage-summary.XXXXXX.json")"
trap 'rm -f "$merged_profdata" "$summary_json"' EXIT

xcrun llvm-profdata merge -sparse "${profdatas[@]}" -o "$merged_profdata"

llvm_cov_args=(
  xcrun llvm-cov export
  -summary-only
  "${objects[0]}"
  -instr-profile "$merged_profdata"
)

for object_path in "${objects[@]:1}"; do
  llvm_cov_args+=(-object "$object_path")
done

"${llvm_cov_args[@]}" > "$summary_json"

python3 - "$summary_json" "$ROOT_DIR" "$EXCLUSIONS_FILE" "$SHOW_TOP" <<'PY'
import fnmatch
import json
import os
import sys

summary_path, root_dir, exclusions_path, show_top = sys.argv[1:5]
root_dir = os.path.realpath(root_dir)
show_top = int(show_top)

with open(summary_path, "r", encoding="utf-8") as handle:
    payload = json.load(handle)

patterns = []
if os.path.exists(exclusions_path):
    with open(exclusions_path, "r", encoding="utf-8") as handle:
        for raw_line in handle:
            line = raw_line.strip()
            if not line or line.startswith("#"):
                continue
            patterns.append(line)

def normalize(path: str) -> tuple[str, str]:
    real = os.path.realpath(path)
    if real.startswith(root_dir + os.sep):
        relative = os.path.relpath(real, root_dir).replace(os.sep, "/")
    else:
        relative = path.replace(os.sep, "/")
    return real.replace(os.sep, "/"), relative

def should_exclude(path: str) -> bool:
    absolute, relative = normalize(path)
    return any(
        fnmatch.fnmatch(relative, pattern) or fnmatch.fnmatch(absolute, pattern)
        for pattern in patterns
    )

files = payload["data"][0]["files"]
included = []
excluded_count = 0
excluded_lines = 0

for file_entry in files:
    filename = file_entry["filename"]
    lines = file_entry["summary"]["lines"]
    count = int(lines["count"])
    covered = int(lines["covered"])
    if should_exclude(filename):
        excluded_count += 1
        excluded_lines += count
        continue
    _, relative = normalize(filename)
    included.append({
        "filename": relative,
        "count": count,
        "covered": covered,
        "missed": count - covered,
        "percent": float(lines["percent"]),
    })

included.sort(key=lambda item: (item["percent"], -item["count"], item["filename"]))

total_lines = sum(item["count"] for item in included)
covered_lines = sum(item["covered"] for item in included)
missed_lines = total_lines - covered_lines
percent = (covered_lines / total_lines * 100.0) if total_lines else 0.0

print("Filtered coverage")
print(f"  Included files : {len(included)}")
print(f"  Excluded files : {excluded_count}")
print(f"  Line coverage  : {percent:.2f}% ({covered_lines}/{total_lines})")
print(f"  Missed lines   : {missed_lines}")
print(f"  Excluded lines : {excluded_lines}")

if included:
    print("")
    print(f"Lowest-covered included files (top {min(show_top, len(included))})")
    for item in included[:show_top]:
        print(f"  {item['percent']:6.2f}%  {item['covered']:>5}/{item['count']:<5}  {item['filename']}")
PY
