# Storage Key Classification and TTL Policy

This document classifies every `DataKey` and `DataKey2` variant in
`contracts/sorobanlard/src/lib.rs` by the Soroban storage tier it uses, and
states the TTL extension policy for each key family. Keep it in sync whenever a
key is added, renamed, or moved.

For the mechanics of TTL extension (threshold/extend-to constants, ledger
conversion, and the shared helper functions) see
[`docs/storage-ttl.md`](./storage-ttl.md).

`DataKey2` exists only because `#[contracttype]` enums have a variant-count
limit; it is otherwise an ordinary key namespace and the same tier rules apply.

## Why the tier matters

Soroban has two durable storage tiers with different rent and lifetime
semantics:

- **Instance storage** is a single entry attached to the contract instance.
  It shares one TTL/rent budget, is extended by most state-changing methods,
  and is best for small, hot, singleton state. It is *not* suitable for
  per-entity records or collections that grow with usage.
- **Persistent storage** gives every key its own entry and TTL. Entries can be
  extended individually and archived independently, which is required for
  per-entity records and append-only lists that may grow without bound.

Using the wrong tier is not merely a cost issue: `instance()` and
`persistent()` are separate key spaces. Reading a key through a different tier
than it was written to makes the value look missing.

## Rule of thumb

> **Singleton config, auth flag, or global counter → instance storage.
> Per-course / per-student / per-instructor record or append-only list →
> persistent storage.**

Small per-token/per-address flags are kept in instance storage because they are
read on hot paths (enrollment validation, authorization) and are tightly bounded
by the token whitelist or admin-controlled lists. Anything whose size is driven
by users, courses, enrollments, or certificates must be persistent.

## Full classification

The **TTL policy** column names the key family defined in
[TTL policy by key family](#ttl-policy-by-key-family) below.

| Key | Tier | TTL policy | Reason |
|---|---|---|---|
| `DataKey::Course(String)` | Persistent | P1 | Per-course record; one entry per course. |
| `DataKey::CourseInstructorRef(String)` | Persistent | P1 | Per-course immutable lookup; one entry per course. |
| `DataKey::Enrollment(Address, String)` | Persistent | P1 | Per-student/per-course record. |
| `DataKey::Certificate(String)` | Persistent | P1 | Per-certificate record. |
| `DataKey::Admin` | Instance | I1 | Singleton authorization config. |
| `DataKey::SecondaryAdmin` | Instance | I1 | Singleton multi-sig authorization config. |
| `DataKey::AdminExpiresAt` | Instance | I1 | Singleton admin-expiry config. |
| `DataKey::Treasury` | Instance | I1 | Singleton payout address. |
| `DataKey::DefaultFee` | Instance | I1 | Singleton global fee config. |
| `DataKey::PendingTreasury` | Instance | I1 | Singleton pending treasury update. |
| `DataKey::ApprovedToken(Address)` | Instance | I1 | Small, bounded whitelist flag read on enrollment and by the read-only `get_approved_token` query; one flag per approved token. |
| `DataKey::PendingAdmin` | Instance | I1 | Singleton pending admin transfer. |
| `DataKey::PendingSecondaryAdmin` | Instance | I1 | Singleton pending admin transfer. |
| `DataKey::PlatformPaused` | Instance | I1 | Singleton global pause flag. |
| `DataKey::InstructorEarnings(Address, Address)` | Persistent | P1 | Per-instructor/per-token balance that grows with activity. |
| `DataKey::InstructorTotalEarnings(Address)` | Persistent | P1 | Per-instructor accumulator. |
| `DataKey::InstructorCourseCount(Address)` | Instance | I1 | Small per-instructor counter, bounded by `MaxCoursesPerInstructor`. |
| `DataKey::InstructorPendingCourseCount(Address)` | Instance | I1 | Small per-instructor counter, bounded by `MaxCoursesPerInstructor`. |
| `DataKey::InstructorCourseList(Address)` | Persistent | P1 | Per-instructor append-only list; grows with courses. |
| `DataKey::MaxCoursesPerInstructor` | Instance | I1 | Singleton global config. |
| `DataKey::MinReviewDelay` | Instance | I1 | Singleton global config. |
| `DataKey::DefaultMinCompletionLedgers` | Instance | I1 | Singleton global config. |
| `DataKey::RefundWindow` | Instance | I1 | Singleton global config. |
| `DataKey::RefundRequest(Address, String)` | Persistent | P1 | Per-student/per-course record. |
| `DataKey::InstructorBlocked(Address)` | Instance | I1 | Small, bounded authorization flag read on hot paths. |
| `DataKey::CourseList` | Persistent | P1 | Global append-only catalog; grows with courses. |
| `DataKey::EnrollmentHistory(Address, String)` | Persistent | P1 | Per-student/per-course append-only history. |
| `DataKey::InstructorStats(Address)` | Persistent | P1 | Per-instructor record that grows with activity. |
| `DataKey::StudentBlocked(Address)` | Instance | I1 | Small, bounded authorization flag read on hot paths. |
| `DataKey::FeeConfig(Address)` | Instance | I1 | Small per-token config, bounded by the token whitelist. |
| `DataKey::ArbitrationFeeConfig` | Instance | I1 | Singleton fee config. |
| `DataKey::RiskFeeConfig` | Instance | I1 | Singleton fee config. |
| `DataKey::RiskConfigEnabled` | Instance | I1 | Singleton feature flag. |
| `DataKey::TotalActiveEnrollments` | Instance | I1 | Single global counter (see race-freedom note below). |
| `DataKey::PlatformEnrollmentCap` | Instance | I1 | Singleton global config. |
| `DataKey::PendingUpgrade` | Instance | I1 | Singleton pending governance action. |
| `DataKey::UpgradeTimelock` | Instance | I1 | Singleton governance config. |
| `DataKey::CourseWaitlist(String)` | Persistent | P1 | Per-course append-only list; grows with students. |
| `DataKey::InstructorRegistry` | Persistent | P1 | Global append-only list; grows with instructors. |
| `DataKey::ArchivedCourse(String)` | Persistent | P1 | Per-course archived record. |
| `DataKey::RevocationChallengePeriod` | Instance | I1 | Singleton global config. |
| `DataKey::CourseCertificates(String)` | Persistent | P1 | Per-course append-only certificate list. |
| `DataKey::EnrollmentByRef(String)` | Persistent | P1 | Per-enrollment lookup record. |
| `DataKey::EnrollmentRefCounter` | Instance | I1 | Single global counter. |
| `DataKey::Approver(Address)` | Instance | I1 | Small, bounded authorization flag read on hot paths. |
| `DataKey::InitLedger` | Instance | I1 | Singleton initialization marker. |
| `DataKey::LastAdminTransferLedger` | Instance | I1 | Singleton cooldown marker. |
| `DataKey::CourseFailureCount(String)` | Persistent | P1 | Per-course counter; one record per course. |
| `DataKey::BtcEthToken(Address)` | Instance | I1 | Small per-token classification flag, bounded by the token whitelist. |
| `DataKey::StudentEnrollmentCount(Address)` | Persistent | P1 | Per-student lifetime counter. |
| `InstructorRegisteredKey { instructor }` | Persistent | P1 | Standalone key; one flag per instructor recording registry membership, so `register_course` avoids scanning `InstructorRegistry`. |
| `DataKey2::HighValueCourseThreshold` | Instance | I1 | Singleton global config. |
| `DataKey2::HighValueCourseApproval(String)` | Instance | I2 | Short-lived per-course co-signature state (transient governance step). |

## TTL policy by key family

TTL extension is implemented by the shared helpers in
`contracts/sorobanlard/src/lib.rs`; the threshold and extend-to constants they
use are documented in [`docs/storage-ttl.md`](./storage-ttl.md). The families
below group keys by how their TTL is maintained.

| Family | Applies to | Extension rule | Can it expire? |
|---|---|---|---|
| **I1 — Instance, renewed on write** | All instance keys except `HighValueCourseApproval` | The instance entry's TTL is extended whenever a state-changing method runs (the shared instance-extension helper is invoked on writes). Reads do not extend it. | Only if the contract is idle for longer than the instance TTL. Any subsequent write renews it. |
| **I2 — Instance, short-lived governance state** | `DataKey2::HighValueCourseApproval(String)` | Written when a high-value course approval is requested and cleared when it is approved or rejected. It is deliberately not kept alive beyond the governance window. | Yes — by design. An expired approval simply means the co-signature must be re-requested. |
| **P1 — Persistent, renewed on write and read** | All persistent keys | Every write extends the entry's TTL to the persistent extend-to constant, and read paths that touch the entry extend it as well (see `docs/storage-ttl.md` for the exact helpers). | Only if the entry is never written or read for longer than the persistent TTL. Archived entries can be restored and then renewed by the next access. |

Notes:

- Instance keys share the contract instance's single TTL budget, so extending
  any instance key extends all of them. That is why per-entity data must never
  live in instance storage.
- Persistent keys are extended individually. A key that is never touched again
  (for example an `Enrollment` for a long-finished course) may eventually be
  archived; this is expected and does not lose data.
- `DataKey::InitLedger` and `DataKey::LastAdminTransferLedger` are markers, not
  configuration, but they follow family **I1** like every other instance key.

## Revocation challenge queries

`get_revocation_challenge` is a read-only view. It reads the existing
certificate record and the `RevocationChallengePeriod` config to derive the
challenge status and deadline; it does not write any new storage keys, so no
additional entry appears in the classification table above. Because it only
reads, it is safe to call from off-chain clients and does not extend or create
TTLs beyond what the read path already does.

## Approved token removal

Removing an `ApprovedToken(Address)` entry (via the admin token-removal path)
only affects **new** enrollment validation: subsequent `enroll` calls that
reference the removed token are rejected. Removal does **not** delete or mutate
existing records — `Enrollment`, `EnrollmentHistory`, `InstructorEarnings`,
`InstructorTotalEarnings`, `InstructorStats`, and `RefundRequest` entries for
courses already paid in that token remain intact, and existing refund and
withdrawal paths continue to operate against those records. The removal is a
single instance-storage flag delete; no persistent per-entity data is touched.

## Platform counter race-freedom

`TotalActiveEnrollments` is an instance-storage counter, not a persistent
per-entity record, because it is a single global value read on every enrollment
cap check. It does not need a compare-and-swap or version field:

- Soroban executes a contract invocation sequentially. A single invocation's
  read-modify-write of the counter is never interleaved with another
  invocation.
- Concurrent-looking transactions are ordered by consensus into separate
  ledgers; each one observes the state committed by its predecessor.
- A panic rolls back the entire invocation, including the counter write, so
  failed enrollments cannot leave a partial increment behind.

`test_stress_total_active_enrollments_sequential` exercises many sequential
enrollments and completions across many courses and asserts the counter against
an independently computed expected value.

## Adding a new key

1. Decide the tier using the rule of thumb above.
2. Access the key through exactly one tier everywhere (`instance()` *or*
   `persistent()`), never both.
3. Extend the TTL on persistent writes and reads, as existing helpers do, and
   assign the key to a TTL family in the table above.
4. Add the variant to the classification table with its tier, TTL policy, and
   reason.
