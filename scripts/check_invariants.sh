#!/usr/bin/env bash
# Compare the invariants documented in INVARIANTS.md against the
# `test_invariant_invNN_*` tests in the contract test suite.
#
# Prints a summary (also appended to $GITHUB_STEP_SUMMARY when run in
# GitHub Actions) and exits non-zero if any documented invariant has no test.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DOC="$ROOT/INVARIANTS.md"
TESTS="$ROOT/contracts/sorobanlard/src/test.rs"

documented=$( (grep -oE '^### INV-[0-9]+' "$DOC" || true) | grep -oE '[0-9]+' | sort -u || true)
tested=$( (grep -oE 'fn test_invariant_inv[0-9]+_' "$TESTS" || true) | grep -oE '[0-9]+' | sort -u || true)
test_count=$(grep -cE 'fn test_invariant_inv[0-9]+_' "$TESTS" || true)
doc_count=$(printf '%s\n' "$documented" | grep -c . || true)

missing=$(comm -23 <(printf '%s\n' "$documented") <(printf '%s\n' "$tested") | grep . || true)
undocumented=$(comm -13 <(printf '%s\n' "$documented") <(printf '%s\n' "$tested") | grep . || true)
covered=$((doc_count - $(printf '%s\n' "$missing" | grep -c . || true)))

# Solvency invariant (INV-231): token balance must never be less than the sum
# of unwithdrawn earnings and escrow. Require the ID to be documented, at
# least one `test_invariant_inv231_*` test to exist, and the invariant helper
# to be referenced by the test suite.
SOLVENCY_ID="231"
solvency_doc=$(printf '%s\n' "$documented" | grep -x "$SOLVENCY_ID" || true)
solvency_tests=$(grep -cE 'fn test_invariant_inv231_' "$TESTS" || true)
solvency_helper=$(grep -cE 'assert_solvency_invariant' "$TESTS" || true)
solvency_ok=1
if [ -z "$solvency_doc" ] || [ "$solvency_tests" -eq 0 ] || [ "$solvency_helper" -eq 0 ]; then
  solvency_ok=0
fi
=======

summary="## Invariant coverage

| Metric | Count |
|---|---|
| Documented invariants (INVARIANTS.md) | $doc_count |
| Invariants with at least one test | $covered |
| Invariant tests (\`test_invariant_*\`) | $test_count |
"

if [ -n "$missing" ]; then
  summary+="
**Documented invariants without a test:** $(printf 'INV-%s ' $missing)
"
fi
if [ -n "$undocumented" ]; then
  summary+="
**Invariant tests referencing an undocumented ID:** $(printf 'INV-%s ' $undocumented)
"
fi

summary+="
### Solvency invariant (INV-$SOLVENCY_ID)

| Check | Result |
|---|---|
| Documented in INVARIANTS.md | $([ -n "$solvency_doc" ] && echo yes || echo no) |
| \`test_invariant_inv${SOLVENCY_ID}_*\` tests | $solvency_tests |
| Invariant helper referenced | $([ "$solvency_helper" -gt 0 ] && echo yes || echo no) |
"

echo "$summary"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  echo "$summary" >> "$GITHUB_STEP_SUMMARY"
fi

if [ -n "$missing" ] || [ -n "$undocumented" ] || [ "$solvency_ok" -eq 0 ]; then
  exit 1
fi
