#!/usr/bin/env bash
#
# agnes/mayhem/test.sh — run agnes's own test suite: the recording-replay player (tests/player.c)
# verifies a per-frame djb2 hash of every rendered screen against the recordings shipped in
# tests/recs.tar.gz (built by mayhem/build.sh; this script only RUNS it).
#
# Upstream ships 14 recordings. 5 replay freely-redistributable test ROMs (nestest, blargg's
# instr_test-v5 official_only, blargg's ppu tests palette_ram/sprite_ram/vram_access) which are
# committed under mayhem/roms/ (djb2 hashes verified against each recording's ines_hash). The
# other 9 replay commercial game ROMs (Super Mario Bros, Contra, Zelda, ...) that cannot be
# redistributed — those are reported as skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

PLAYER=/mayhem/agnes-player
RECS=/mayhem/test-recs/recs
ROMS="$SRC/mayhem/roms"
[ -x "$PLAYER" ] || { echo "missing $PLAYER — run mayhem/build.sh first" >&2; exit 2; }
[ -d "$RECS" ]   || { echo "missing $RECS — run mayhem/build.sh first" >&2; exit 2; }

# Recordings whose ROMs are redistributable test ROMs shipped in mayhem/roms/.
RUNNABLE=(nestest official_only palette_ram sprite_ram vram_access)

passed=0; failed=0; skipped=0
for rec in "$RECS"/*.json; do
  name="$(basename "$rec" .json)"
  case "$name" in ._*) continue ;; esac   # macOS AppleDouble cruft inside recs.tar.gz
  runnable=false
  for r in "${RUNNABLE[@]}"; do [ "$name" = "$r" ] && runnable=true; done
  if ! $runnable; then
    echo "SKIP: $name (commercial ROM, not redistributable)"
    skipped=$((skipped + 1))
    continue
  fi
  echo "RUN: $name"
  out="$("$PLAYER" --recordings "$rec" --roms-dir "$ROMS" --mode verify --no-vsync --no-render 2>&1)"; rc=$?
  printf '%s\n' "$out"
  # Behavioral: the player must actually replay the recording and report the per-frame
  # hash verification verdict ("\tOK") — a silent exit-0 does not count as a pass.
  if [ "$rc" -eq 0 ] && printf '%s\n' "$out" | grep -q "Playing:" && printf '%s\n' "$out" | grep -qP '^\tOK$'; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
  fi
done

emit_ctrf "agnes-player" "$passed" "$failed" "$skipped"
