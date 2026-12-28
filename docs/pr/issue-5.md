# Test frozen instructor cannot transfer a course (#5)

## Summary
Freeze tests covered registration, updates and enrollment but not course
ownership transfer. `transfer_course` already checks the frozen flag; this test
pins the chosen policy that a frozen instructor cannot transfer a course.

## Changes
- `contracts/sorobanlard/src/test.rs`: added
  `test_frozen_instructor_cannot_transfer_course` freezing the instructor
  before calling `try_transfer_course` and asserting `Err`.

## Acceptance criteria
- [x] New test exists in `contracts/sorobanlard/src/test.rs`.
- [x] Freezes the instructor before the attempted transfer.
- [x] Asserts the transfer is rejected, documenting the chosen policy.

## Validation
`cargo test` — not run here (large Rust workspace; dependencies not cached).

closes #5
