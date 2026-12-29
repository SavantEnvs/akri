#!/usr/bin/env bash
#
# mayhem/test.sh — RUN Akri's own unit tests (built by mayhem/build.sh) for the udev rule parser/filters,
# debug-echo and shared CRD code. Those tests assert parsed values (known udev rule -> expected filters,
# CRD (de)serialization, etc.), so a no-op program fails them.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
cd "$SRC"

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
    "$tool" "$tests" "$passed" "$failed" "$skipped" "$pending" "$other"
  [ "$failed" -eq 0 ]
}

LIST="$SRC/mayhem/test-bins.txt"
[ -s "$LIST" ] || { echo "ERROR: $LIST missing — mayhem/build.sh must run first" >&2; emit_ctrf cargo-test 0 1; exit 1; }

P=0; F=0; S=0
while read -r dir exe; do
  [ -x "$exe" ] || { echo "ERROR: test binary $exe missing" >&2; F=$((F+1)); continue; }
  # cargo runs unit tests from the crate dir
  out="$(cd "$dir" && "$exe" 2>&1)"; echo "$out" | tail -n 5
  line="$(echo "$out" | grep -E '^test result:' | tail -n1)"
  if [ -z "$line" ]; then F=$((F+1)); continue; fi
  p="$(echo "$line" | sed -n 's/.* \([0-9]*\) passed.*/\1/p')"
  f="$(echo "$line" | sed -n 's/.* \([0-9]*\) failed.*/\1/p')"
  i="$(echo "$line" | sed -n 's/.* \([0-9]*\) ignored.*/\1/p')"
  P=$((P+${p:-0})); F=$((F+${f:-0})); S=$((S+${i:-0}))
done < "$LIST"
[ "$P" -gt 0 ] || F=$((F+1))
emit_ctrf cargo-test "$P" "$F" "$S"
