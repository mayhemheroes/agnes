#!/usr/bin/env bash
#
# agnes/mayhem/build.sh — build the Mayhem fuzz target, its standalone reproducer, and the
# project's own test suite (the recording-replay player from tests/), so mayhem/test.sh only RUNS it.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS
cd "$SRC"

# 1) libFuzzer harness: agnes.c (the fuzzed code) is compiled WITH the sanitizers so ASan/UBSan
#    see the emulator itself, not just the harness. agnes is a 2-file library — no separate build.
$CC $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE -I"$SRC" \
    mayhem/agnes-fuzz.c agnes.c -o /mayhem/agnes-fuzz

# 2) Standalone (non-fuzzer) run-once reproducer for the same harness.
$CC $SANITIZER_FLAGS $DEBUG_FLAGS "$STANDALONE_FUZZ_MAIN" -I"$SRC" \
    mayhem/agnes-fuzz.c agnes.c -o /mayhem/agnes-fuzz-standalone

# 3) Test suite: build the recording-replay player (tests/) with the project's NORMAL flags
#    (tests/Makefile: -O3 -g -Wall -Wextra -pedantic-errors, no SDL for the headless player),
#    and unpack the frame-hash recordings it verifies against.
$CC -O3 -g -Wall -Wextra -pedantic-errors -Wno-unused-parameter -Wno-strict-prototypes $COVERAGE_FLAGS -DAGNES_PLAYER \
    tests/player.c tests/tests_common.c tests/deps/parson.c agnes.c -o /mayhem/agnes-player
rm -rf /mayhem/test-recs && mkdir -p /mayhem/test-recs
tar -xzf tests/recs.tar.gz -C /mayhem/test-recs
