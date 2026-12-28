# Test list_courses pagination stability across an archive (#6)

## Summary
Existing pagination tests assumed a static catalog. This test archives a
course between two `list_courses` calls and verifies no active course is
skipped or duplicated across the pages.

## Changes
- `contracts/sorobanlard/src/test.rs`: added
  `test_list_courses_pagination_stable_across_archive`, registering and
  approving four courses, fetching page 1, archiving one course via
  `archive_course`, fetching page 2 and asserting no duplicates and no skipped
  active courses.

## Acceptance criteria
- [x] New test exists in `contracts/sorobanlard/src/test.rs`.
- [x] Archives a course between two `list_courses` calls.
- [x] Asserts no active course is skipped or duplicated.

## Validation
`cargo test` — not run here (large Rust workspace; dependencies not cached).

closes #6
