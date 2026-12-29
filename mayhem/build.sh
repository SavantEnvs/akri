#!/usr/bin/env bash
#
# mayhem/build.sh — build Akri's cargo-fuzz targets (ASan + libFuzzer via cargo-fuzz) from the additive
# mayhem/fuzz crate, and the project's own unit tests (normal flags) for mayhem/test.sh.
#
# AIR-GAPPED (SPEC §6.5): the first (online) build fills $CARGO_HOME=/opt/toolchains/rust/cargo; the PATCH
# re-run is offline (CARGO_NET_OFFLINE=true) and resolves from it. No --offline here.
set -euo pipefail

[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"
export CARGO_BUILD_JOBS="$MAYHEM_JOBS"

cd "$SRC"

FUZZ_DIR="mayhem/fuzz"
TRIPLE="x86_64-unknown-linux-gnu"

# The upstream udev grammar is compiled into the fuzz crate (pest_derive reads it from <crate>/src).
# Copied (never committed) so it cannot drift from upstream.
cp -f discovery-handlers/udev/src/udev_rule_grammar.pest "$FUZZ_DIR/src/udev_rule_grammar.pest"

# Resolve the same crate versions as upstream's lockfile.
[ -f "$FUZZ_DIR/Cargo.lock" ] || cp Cargo.lock "$FUZZ_DIR/Cargo.lock"

# ASan via RUSTFLAGS (rustc ignores the clang $SANITIZER_FLAGS, so read it only to honor the switch: an explicit
# empty SANITIZER_FLAGS builds without sanitizers). DWARF < 4 + debuginfo (SPEC §6.2 item 10).
: "${RUST_DEBUG_FLAGS:=-C debuginfo=2 -C force-frame-pointers=yes -Zdwarf-version=3}"
ASAN_RUSTFLAG=""
case "${SANITIZER_FLAGS-address}" in *address*) ASAN_RUSTFLAG="-Zsanitizer=address";; esac
# DWARF-3 anchor object, placed first on the link line (rustc's own ASan runtime objects are DWARF 5).
clang -c -g -gdwarf-3 mayhem/dwarf3_anchor.c -o "$SRC/$FUZZ_DIR/dwarf3_anchor.o"
export RUSTFLAGS="${RUSTFLAGS:-} --cfg fuzzing $ASAN_RUSTFLAG $RUST_DEBUG_FLAGS -Zpre-link-arg=$SRC/$FUZZ_DIR/dwarf3_anchor.o"

FUZZ_TARGETS=()
for f in "$FUZZ_DIR"/fuzz_targets/*.rs; do
  n="$(basename "${f%.*}")"
  FUZZ_TARGETS+=("${n//_/-}")
done

echo "RUSTFLAGS=$RUSTFLAGS"
echo "targets: ${FUZZ_TARGETS[*]}"
for t in "${FUZZ_TARGETS[@]}"; do
  echo "--- building fuzz target: $t ---"
  cargo fuzz build --fuzz-dir "$FUZZ_DIR" -O --debug-assertions "$t"
  bin="$SRC/$FUZZ_DIR/target/$TRIPLE/release/$t"
  [ -x "$bin" ] || { echo "ERROR: expected fuzz binary not found at $bin" >&2; exit 1; }
  cp "$bin" "/mayhem/$t"
  echo "built /mayhem/$t"
done

# Project unit tests: NORMAL flags (no sanitizer), separate target dir so the fuzz RUSTFLAGS
# fingerprints are not disturbed. test.sh only runs the executables listed here.
(
  unset RUSTFLAGS
  export CARGO_TARGET_DIR="$SRC/target-tests"
  cargo test --no-run --message-format=json -p akri-udev -p akri-debug-echo -p akri-shared \
    | sed -n 's/.*"manifest_path":"\([^"]*\)\/Cargo.toml".*"executable":"\([^"]*\)".*/\1 \2/p' | sort -u > "$SRC/mayhem/test-bins.txt"
)
[ -s "$SRC/mayhem/test-bins.txt" ] || { echo "ERROR: no test binaries built" >&2; exit 1; }
echo "build.sh complete"
