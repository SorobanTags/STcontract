# Test batch_enroll rollback on late failure (#4)

## Summary
Existing tests confirmed a bad batch aborts, but not that earlier valid
enrollments are rolled back and the student is not charged. A new test pins
that atomicity.

## Changes
- `contracts/sorobanlard/src/test.rs`: added
  `test_batch_enroll_rolls_back_prior_enrollments_on_failure` using `setup()`
  and `register_and_approve_course()`, with two valid courses followed by an
  unregistered one, asserting `try_batch_enroll` is `Err`, `is_enrolled` is
  false for both valid courses, and the student's balance is unchanged.

## Acceptance criteria
- [x] New test exists in `contracts/sorobanlard/src/test.rs`.
- [x] Asserts `try_batch_enroll` returns `Err`.
- [x] Asserts `is_enrolled` is false for every course and balance is unchanged.

## Validation
`cargo test` — not run here (large Rust workspace; dependencies not cached).

closes #4
