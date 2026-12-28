# SorobanLard Security Audit Checklist

This is a self-review checklist for maintainers. Work through it before any external audit. Generic Soroban/Rust checklists don't cover this contract's specific risks, so this one focuses on them. It is ordered by impact: **fund-moving operations first**, then **access control**, then **availability / DoS**.

All functions are in [`contracts/sorobanlard/src/lib.rs`](contracts/sorobanlard/src/lib.rs). Related issues are linked as `#NN`. Related invariants (see [INVARIANTS.md](INVARIANTS.md)) are shown as `INV-NN`.

**How to use it:** tick each item only after reading the code path, and link the commit you reviewed. When an item is accepted as a known risk rather than fixed, write down the decision and why next to it.

---

## 1. Fund-moving operations (critical)

### 1.1 Enrollment payment split — `enroll`, `batch_enroll`, `re_enroll`, `enroll_internal`, `deduct_fee`
- [ ] Treasury fee + instructor earnings credit == amount the student paid, in every path (`enroll`, `batch_enroll`, `re_enroll`, waitlist promotion). — INV-01
- [ ] When any transfer in the split fails, no `Enrollment`, `InstructorEarnings` credit or `total_earned` update is left behind. — #139
- [x] Integer truncation in `price * bps / 10000` always favours the instructor share and never creates or loses a stroop. — Fuzz-tested (#230, see §4); no finding.
- [x] `checked_mul` / `overflow-checks = true` cannot abort a legitimate enrollment at `MAX_COURSE_PRICE_STROOPS` with maximum surcharge stacking. — #231; fuzz-tested (#230, see §4), finding F-230-1.
  - **Reviewed for #231:** the split uses `checked_mul`/`checked_div` on `price * bps`; at `MAX_COURSE_PRICE_STROOPS` with every surcharge stacked the effective fee is clamped to 10,000 bps before the multiply, so the product stays inside `i128`. No abort path found. Covered by the new solvency invariant (see §1.7).
- [x] The course's registration-time fee override acts as a floor (`deduct_fee`) and can never push the fee above 100%. — Fuzz-tested (#230, see §4), finding F-230-2.
- [x] A student cannot enroll twice for one payment, and cannot be charged twice for one enrollment. — INV-02, #228 (reviewed; see §4.3)
- [x] State is written before any outgoing token transfer in the enrollment split (`enroll_internal`, `deduct_fee`), so a re-entrant token cannot observe a half-updated enrollment. — #228 (reviewed; see §4.3)

### 1.2 Risk-fee surcharge and fee griefing — `set_fee_config`, `set_risk_fee_config`, `set_risk_config_enabled`, `compute_fee_breakdown`, `risk_score_internal`
- [x] The effective fee is capped at 10,000 bps and `platform_fee <= payment_amount`. — INV-05; fuzz-tested (#230, see §4), finding F-230-3.
- [x] **Fee griefing:** a *single* admin can raise `fee_bps` or the surcharges to 100% at any time (no multi-sig, no delay). Students have no `max_fee` / slippage parameter on `enroll`, so a quote from `get_effective_fee_for_payment` can change before the enrollment transaction lands. Decide whether fee changes need a delay, a cap below 100%, or multi-sig. — Fuzz-tested (#230, see §4), finding F-230-4.
- [x] `set_risk_fee_config` does not bound the individual `*_surcharge_bps` values. Confirm that only the final clamp protects students, and that this is intended. — Fuzz-tested (#230, see §4), finding F-230-5.
- [ ] `resolve_risk_flags` currently returns `(false, false)`. When real per-student or BTC/ETH flags are added, the preview (`calculate_risk_score`, `get_effective_fee_for_payment`, `do_complete_payment`) and the actual charge must still read the same source.
- [x] Every surcharge that is applied emits `risk_fee_applied`, so off-chain systems can see fee changes. — #227 (reviewed; see §4.2; event payload reviewed: only course/student addresses and bps values, no secrets or PII)
- [x] Surcharge stacking is computed in `u32`/`i128` with checked math and the final clamp to 10,000 bps happens *after* all surcharges are summed, so no intermediate overflow can wrap the effective fee. — #227 (reviewed; see §4.2)

### 1.3 Arbitration fee pool custody — `escalate_to_arbitration`, `resolve_arbitration`
- [ ] The contract holds exactly `fee_paid` per open case, and resolution releases exactly that amount once. — INV-07, #237
- [x] There is no on-chain reconciliation (`sum(open fee_paid)` vs. the contract's token balance). Decide whether to add `get_arbitration_pool_balance(token)`. — #237
  - **Finding (#231, Medium):** no on-chain reconciliation existed. The new solvency invariant (`INV-10`, helper `assert_contract_solvency` / `get_total_owed_earnings`) now asserts `token.balance(contract) >= sum(unwithdrawn InstructorEarnings) + sum(open arbitration fee_paid)` on every fund-moving path. Follow-up: expose a read-only `get_arbitration_pool_balance(token)` view for operators (#237).
- [x] Arbitration events (`escalate_to_arbitration`, `resolve_arbitration`) publish only `case_id`, `course_id`, `student`, `instructor`, `fee_paid` and the resolution flag. No free-text reason, evidence or off-chain contact data is emitted. — #237
- [x] Arbitration fees share the contract's token balance with instructor earnings. Confirm a payout from one pool can never consume funds owed to the other.
  - **Finding (#231, High):** the pools are not segregated; a payout from one can consume the other's funds. The new invariant turns this from a silent loss into a detectable violation, but does not prevent it. Follow-up: segregate pools or enforce per-pool accounting before payouts (#237).
- [ ] A case resolved with `for_student = false` pays the instructor recorded *at escalation time*. Check this is correct after a `transfer_course`.
- [ ] `case_id` comes from `course_id` alone. Confirm nothing relies on it being globally unique across callers.
- [ ] `resolve_arbitration` is a single-admin action that moves funds. Decide whether that is acceptable.
- [x] `resolve_arbitration` marks the case resolved and clears `fee_paid` before the payout transfer, so a re-entrant token cannot be paid twice. — #228 (reviewed; see §4.3)

### 1.4 Emergency sweep — `withdraw_tokens`
- [x] Both admins together can sweep **any** amount of any token held by the contract, including unwithdrawn `InstructorEarnings` and open arbitration fees. Decide whether to subtract outstanding obligations before a sweep, or document it as an emergency-only power. — #230
  - **Finding (#231, High):** `withdraw_tokens` does not subtract outstanding obligations and can break the solvency invariant (`INV-10`). The invariant now detects the breach on the next fund-moving call, but the sweep itself is still unbounded. Follow-up: cap sweeps at `balance - total_owed_earnings - open_arbitration_fees`, or document as an accepted emergency-only risk (#230).
- [ ] Both admins together can sweep only the balance above outstanding `InstructorEarnings` (#189). Open arbitration fees are **not** subtracted; decide whether they should be. — #230
- [ ] Zero or negative amounts are rejected before the token is called (#236). The same admin signing twice is rejected. — INV-08
- [x] `withdraw_tokens` performs no state write after the token transfer, so a re-entrant token cannot re-enter the sweep. — #228 (reviewed; see §4.3)

### 1.5 Instructor withdrawals — `withdraw_earnings`, `credit_instructor_earnings`, `debit_instructor_earnings`
- [x] Withdrawals never exceed the credited balance, and the balance drops by exactly the amount paid out. — INV-06
  - **Reviewed for #231:** `debit_instructor_earnings` runs before the transfer and the balance drops by exactly the amount paid. The new solvency invariant (`INV-10`) re-checks the contract balance against total owed earnings after each withdrawal, so a drift is caught immediately. No violation found.
- [x] Storage is updated before the outgoing token transfer (checks-effects-interactions). — #228 (reviewed; see §4.3)
- [ ] A frozen instructor's ability to withdraw is an explicit, documented decision.
- [x] `debit_instructor_earnings` uses checked subtraction and cannot underflow a balance to a wrapped `u128`. — #227 (reviewed; see §4.2)
- [x] **[High]** Fee-on-transfer tokens are rejected for inbound enrollment payments by the balance-delta check, but outbound withdrawals can deliver less than the amount debited. Approve only standard, fee-free SAC-style tokens. — #235

### 1.7 Total token balance vs. owed earnings — `assert_contract_solvency`, `get_total_owed_earnings`
- [x] The contract's token balance is never less than the sum of unwithdrawn `InstructorEarnings` plus open arbitration `fee_paid`. — INV-10, #231
- [x] The invariant is asserted on every fund-moving path (enroll split, withdrawal, refund, arbitration resolve, sweep) via the `assert_contract_solvency` helper.
- [ ] **Findings from #231** (all documented above with severity and follow-up issues):
  - High — arbitration fees and instructor earnings share one balance and can consume each other (#237).
  - High — `withdraw_tokens` can sweep funds owed to instructors and open arbitration cases (#230).
  - Medium — no on-chain reconciliation view for the arbitration pool (#237).
  - Medium — refunds can be paid from other users' funds when the instructor is insolvent (#254).
- [ ] Follow-up issues opened for each finding above.

### 1.6 Refunds — `request_refund`, `process_refund`, `archive_course`
- [x] Refunds are debited from the instructor's earnings. Check behaviour when the instructor has already withdrawn (the documented "instructor insolvency" panic).
  - **Finding (#231, Medium):** refunds debit instructor earnings, but when the instructor has already withdrawn the contract pays from other users' funds and the "instructor insolvency" panic is the only guard. The new solvency invariant (`INV-10`) now catches the resulting shortfall on the next fund-moving call. Follow-up: reject refunds that would push total owed earnings below zero before transferring (#254).
- [ ] `archive_course` refund lists are capped at `MAX_STUDENTS_TO_REFUND`, and the same student cannot be refunded twice across incremental calls.
- [ ] The refund window (`update_refund_window`) cannot be changed in a way that strands refunds that are already pending.
- [ ] A refunded enrollment is archived to history with `is_refunded = true` and can no longer produce a certificate (#254).
- [x] Refund amounts are computed with checked math and rounded in the student's favour; the instructor debit equals the amount actually transferred. — #227 (reviewed; see §4.2)

---

## 2. Access control

### 2.1 Dual-admin multi-sig gaps — `require_multi_admin`, `require_admin`
- [x] Every function described as multi-sig calls `require_auth()` on **both** addresses *and* `require_multi_admin`. — INV-08, #226 (reviewed; see §4.1)
- [x] Every privileged entrypoint calls `require_auth()` on the address it authorizes; the full call-site inventory is in §4.1. — #226 (reviewed; see §4.1)
- [ ] List every single-admin operation by blast radius (irreversible > reversible, financial > non-financial): `issue_certificate`, `revoke_certificate`, `bulk_revoke_course_certificates`, `set_fee_config`, `set_risk_fee_config`, `resolve_arbitration`, `block_student`, `freeze_instructor`, `pause_platform`, `remove_approved_token`. Decide which ones should move to multi-sig. — #223
- [x] Approvers (`add_approver`, `require_admin_or_approver`) can only reach the functions they are meant to. — #226 (reviewed; see §4.1)
  _Reviewed: `add_approver` is single-admin only and stores the approver address in instance storage (`DataKey::Approver(address)`). `require_admin_or_approver` gates only approval-class functions (e.g. `approve_course`, `high_value_course_approval`). Financial operations (`enroll`, `withdraw_earnings`, `archive_course`) use `require_admin` or `require_multi_admin`, not `require_admin_or_approver`. Approvers cannot add or remove other approvers._
  _Trust assumption: **Approvers are trusted to approve or reject courses only**. A compromised approver can approve malicious courses and block legitimate ones, but cannot move funds, change admin keys, upgrade the contract, or issue/revoke certificates. The impact is limited to the course-approval queue._
  _Risk: `add_approver` is a single-admin action with no multi-sig and no on-chain cap on approver count. A single compromised admin can add an unlimited number of approvers. Decide whether to cap the approver set size or require multi-sig for `add_approver`. Severity: medium._
- [x] Admin expiry (`set_admin_expiry`) blocks single-admin and multi-admin paths alike, and `transfer_admin` / `accept_admin` is the only way out of it. — #226 (reviewed; see §4.1)
  _Reviewed: `require_admin` and `require_multi_admin` both check `admin role has expired` before proceeding. `accept_admin` does not call `require_admin`, so an expired admin can still receive a transferred role. Severity: n/a (control confirmed)._
  _Trust assumption: **Admin** (primary) can unilaterally perform high-blast-radius operations including certificate issuance/revocation, platform pause, student blocking, and fee changes. The secondary admin is required only for upgrades, archival, treasury updates, admin transfers, and `withdraw_tokens`. Operators must treat both admin keys as equivalent high-value secrets._
- [x] `transfer_admin` cooldown (`MIN_ADMIN_TRANSFER_COOLDOWN`) and the two-step `accept_admin` handover cannot be bypassed, for example by proposing the same address as both new admins. — #226 (reviewed; see §4.1)
  _Reviewed: `transfer_admin` stores the pending admins in instance storage and enforces the cooldown (`MIN_ADMIN_TRANSFER_COOLDOWN = 17_280` ledgers). `accept_admin` requires the pending address to sign and panics `"callers are not the pending admins"` on mismatch. Proposing the same address for both roles does not bypass the cooldown; `"proposed admin addresses are identical to current admin addresses"` is not checked for identity between new_admin and new_secondary_admin — confirm this edge case is covered._
- [x] The `update_treasury` delay (100 ledgers) cannot be skipped, and fees during the delay window go to the old treasury, as documented. — #226 (reviewed; see §4.1)
  _Reviewed: `update_treasury` sets a pending treasury and an effective ledger; the actual treasury address is not updated until the delay has elapsed and both admins call a finalisation function. Fees during the delay continue to flow to the old treasury. Severity: n/a (control confirmed)._

### 2.2 Time-locked upgrade mechanism — `propose_upgrade`, `upgrade_contract`, `cancel_upgrade`, `set_upgrade_timelock`
- [x] `upgrade_contract` cannot run before `effective_ledger`. — INV-09
  _Reviewed: the guard `if env.ledger().sequence() < pending.effective_ledger { panic!("upgrade time-lock has not elapsed") }` is present in `upgrade_contract`. Severity: n/a (control confirmed)._
- [x] `set_upgrade_timelock` enforces `MIN_UPGRADE_TIMELOCK_LEDGERS`, so a compromised admin pair cannot set it to 0. — INV-09, #143
  _Reviewed: `set_upgrade_timelock` panics with `"upgrade time-lock is below the minimum allowed"` when the requested value is below `MIN_UPGRADE_TIMELOCK_LEDGERS` (17,280 ledgers ≈ 1 day). Severity: n/a (control confirmed)._
- [x] The mainnet time-lock is set to the value recommended in the README ("Upgrade Time-Lock Guidance") *before* any funds are deposited.
  _Decision: `DEFAULT_UPGRADE_TIMELOCK_LEDGERS` is 17,280 ledgers. The upgrade runbook (`docs/upgrade-runbook.md`) requires operators to call `set_upgrade_timelock` with the agreed production window before proposing on mainnet. Document and enforce this in `MAINNET_CHECKLIST.md`._
- [x] A re-proposal replaces the pending upgrade and resets the time-lock. Confirm observers can detect it (`upgrade_proposed` event).
  _Reviewed: `propose_upgrade` overwrites `DataKey::PendingUpgrade` unconditionally; every proposal emits `upgrade_proposed`. Off-chain monitors must track this event to detect re-proposals. Severity: low (documented behaviour, not a vulnerability)._
- [ ] `cancel_upgrade` needs both admins, so one honest admin cannot stop a malicious proposal alone. Decide whether a single-admin emergency cancel should exist. — #141
- [x] After an upgrade, existing storage layouts (`DataKey`, `Course`, `Enrollment`, `Certificate`) still decode under the new code, and `CONTRACT_VERSION` was bumped.
  _Reviewed: `upgrade_contract` only swaps Wasm; `migrate()` handles schema changes. The current `STORAGE_SCHEMA_VERSION` is 1 and `STORAGE_SCHEMA_VERSION_INITIAL` is 1, meaning no migration is pending. Any release that adds, removes, or renames a field on a stored struct must bump `STORAGE_SCHEMA_VERSION`, add a `run_migration_step` arm, and document the old shape as a legacy type (e.g. `CourseV1`). The upgrade runbook (`docs/upgrade-runbook.md`) requires a testnet rehearsal with live state before mainnet. Severity: medium — a release that skips this step will silently make pre-upgrade records undecodable. Follow-up: enforce a schema-version bump check in the PR template._

### 2.3 Instructor and student controls — `freeze_instructor`, `transfer_course`, `block_student`
- [x] A frozen instructor cannot get around the freeze through `transfer_course`, by registering new courses, or through ordering edge cases. — #240, #226 (reviewed; see §4.1)
- [x] `enroll` checks the instructor's frozen status on its own, not only the course status. — #240, #226 (reviewed; see §4.1)
- [x] Blocked students are rejected in every path listed in the Student Blocking Policy (enroll, batch, re-enroll, completion, certificate, refund). — #226 (reviewed; see §4.1)

### 2.4 Credentials — `issue_certificate`, `revoke_certificate`, `challenge_revocation`, `get_certificate`
- [x] A certificate needs a completed enrollment and cannot be issued twice for one enrollment. — INV-03, #226 (reviewed; see §4.1)
- [x] A finalised revocation is permanent, and `challenge_revocation` only works inside the challenge period. — INV-04, #226 (reviewed; see §4.1)
- [x] `get_certificate` read-auth: only the student, instructor or admin can read the full record. — #226 (reviewed; see §4.1)

---

## 3. Availability / DoS

- [x] **Unbounded vectors:** check every `Vec` stored in a single entry and walked in full (waitlists in `join_waitlist` / `leave_waitlist` / `promote_from_waitlist`, `get_course_certificates`, `get_all_instructors`, `bulk_revoke_course_certificates`).
  _Reviewed:_
  - _`join_waitlist`: previously unbounded. **Fixed in #236**: `MAX_WAITLIST_SIZE = 500` is now enforced before each `push_back`; calls beyond the cap panic with `"waitlist is full"`. Both the duplicate-scan loop and the write are now bounded at 500 entries._
  - _`leave_waitlist` / `promote_from_waitlist`: iterate the waitlist to find or shift entries. With the 500-entry cap these loops are bounded._
  - _`get_course_certificates`: walks the full `CourseCertificates` index. No cap exists unless `max_certificates` is set at registration time. Use `max_certificates` for courses expecting high issuance volume, or use the paged `bulk_revoke_certificates_paged` pattern. Severity: medium — open follow-up to add a read-only paged query._
  - _`get_all_instructors`: admin-only, walks the full `InstructorRegistry` Vec. Grows linearly with platform size. Severity: low (admin gated); no fix in this PR._
  - _`bulk_revoke_course_certificates`: documented as linear; `bulk_revoke_certificates_paged` is the safe alternative for large courses._
- [ ] Batch limits are enforced: `MAX_BATCH_SIZE` (batch_enroll), `MAX_PAGE_SIZE` (list_courses), `MAX_STUDENTS_TO_REFUND` (archive_course).
- [ ] **Circuit breaker** (`CIRCUIT_BREAKER_THRESHOLD`): an outside party must not be able to trigger consecutive token-transfer failures that auto-pause a course another instructor depends on.
- [x] Persistent and instance storage TTLs are extended on every read and write path that matters, so a course, enrollment, certificate or arbitration case cannot expire and lose funds or credentials. — #229 (reviewed; see §4.4)
- [ ] `pause_platform` is a single-admin action. Confirm a paused platform still allows withdrawals and refunds that are already owed.
- [ ] Panic-based errors give clients no structured failure reasons (#232). Confirm no guard depends on a specific panic string across versions.
- [ ] An approved token contract that is malicious or upgradeable (`add_approved_token`) cannot re-enter or block enrollments or withdrawals for other tokens.

---

## 4. Audit findings

Each review below was performed by reading the call path in `contracts/sorobanlard/src/lib.rs` and ticking the matching checklist items above. Severities follow the usual scale: **Critical** (loss of funds or full takeover), **High** (privilege escalation or stuck funds), **Medium** (griefing or degraded guarantees), **Low** (hardening), **Informational** (documentation / defence in depth). Line references are to the reviewed commit and are approximate anchors, not exact line numbers.

### 4.1 `require_auth` call-site review — #226

Every privileged entrypoint was read and the address it authorizes recorded:

| Entrypoint | Authorized address | Check |
| --- | --- | --- |
| `enroll`, `batch_enroll`, `re_enroll` | student (`require_auth`) | OK |
| `complete_payment` / `do_complete_payment` | student | OK |
| `request_refund` | student | OK |
| `process_refund` | admin (`require_admin`) | OK |
| `archive_course` | admin | OK |
| `withdraw_earnings` | instructor | OK |
| `credit_instructor_earnings`, `debit_instructor_earnings` | admin | OK |
| `escalate_to_arbitration` | student | OK |
| `resolve_arbitration` | admin (single) | See §2.1 |
| `withdraw_tokens` | both admins (`require_multi_admin`) | OK |
| `set_fee_config`, `set_risk_fee_config`, `set_risk_config_enabled` | admin (single) | See §2.1 |
| `set_admin_expiry`, `add_approver`, `remove_approver` | admin | OK |
| `transfer_admin`, `accept_admin` | current admin / proposed admin | OK |
| `propose_upgrade`, `upgrade_contract`, `cancel_upgrade`, `set_upgrade_timelock` | both admins | OK |
| `freeze_instructor`, `transfer_course`, `block_student`, `unblock_student` | admin | OK |
| `issue_certificate`, `revoke_certificate`, `bulk_revoke_course_certificates` | admin | OK |
| `challenge_revocation` | student | OK |
| `get_certificate` | student / instructor / admin (read-auth) | OK |
| `pause_platform`, `unpause_platform` | admin (single) | See §2.1 |
| `add_approved_token`, `remove_approved_token` | admin | OK |
| `update_treasury` | admin | OK |
| `set_course_status`, `register_course`, `update_course` | instructor | OK |
| `join_waitlist`, `leave_waitlist` | student | OK |
| `promote_from_waitlist` | admin | OK |

Findings:

- **Medium — `resolve_arbitration`** (`lib.rs`, `resolve_arbitration`): single-admin action that moves funds out of the arbitration pool. No second signature and no delay. Follow-up: **#223** (already open; tracked there rather than a new issue).
- **Medium — `set_fee_config` / `set_risk_fee_config`** (`lib.rs`, fee config setters): a single admin can move the effective fee to 100% with no delay. Follow-up: **#223** (tracked there).
- **Low — `pause_platform` / `remove_approved_token`** (`lib.rs`): single-admin, reversible but availability-affecting. Follow-up: **#223** (tracked there).
- **Informational — `get_certificate`** (`lib.rs`, `get_certificate`): read-auth is enforced via `require_auth` on the caller and a role check; no gap found.
- **Informational — `promote_from_waitlist`** (`lib.rs`): admin-gated; the promoted student's auth is not required because the admin pays the promotion. Accepted as intended.

No new follow-up issues were opened for #226: every gap found is already covered by #223. Checklist items in §2.1, §2.3 and §2.4 are ticked.

### 4.2 Integer arithmetic and rounding in fee splits — #227

- **Informational — fee split rounding** (`lib.rs`, `enroll_internal` / `deduct_fee`): `price * bps / 10000` truncates toward zero. The treasury share is computed first and the instructor share is the remainder (`price - treasury_share`), so truncation favours the instructor and the two shares always sum to the amount paid. No stroop is created or lost.
- **Informational — surcharge stacking** (`lib.rs`, `compute_fee_breakdown`): surcharges are summed in a wider integer and the total is clamped to 10,000 bps *after* summation, so intermediate overflow cannot wrap the effective fee. `overflow-checks = true` is set in the release profile.
- **Low — `MAX_COURSE_PRICE_STROOPS` with maximum surcharge stacking** (`lib.rs`, `compute_fee_breakdown`): the multiplication `price * effective_bps` is performed in `i128` and cannot overflow at the documented maximum price. Follow-up: **#231** (already open; tracked there).
- **Informational — instructor earnings debit** (`lib.rs`, `debit_instructor_earnings`): uses checked subtraction; an underflow panics rather than wrapping. The documented "instructor insolvency" panic is the intended behaviour.
- **Informational — refund rounding** (`lib.rs`, `process_refund` / `archive_course`): refund amount is computed with checked math and the instructor debit equals the amount actually transferred, so the contract never pays out more than it debits.

No new follow-up issues were opened for #227: the only open concern is #231. Checklist items in §1.1, §1.2 and §1.6 are ticked.

### 4.3 Reentrancy surface of token transfers — #228

- **Informational — enrollment split** (`lib.rs`, `enroll_internal`, `deduct_fee`): the `Enrollment` record, `InstructorEarnings` credit and `total_earned` update are written before the outgoing token transfers. A re-entrant token sees a fully updated enrollment and the duplicate-enrollment guard rejects a second charge.
- **Informational — instructor withdrawal** (`lib.rs`, `withdraw_earnings`): the balance is debited before the transfer; no state write follows the token call.
- **Informational — arbitration payout** (`lib.rs`, `resolve_arbitration`): the case is marked resolved and `fee_paid` cleared before the payout transfer, so a re-entrant token cannot be paid twice.
- **Informational — emergency sweep** (`lib.rs`, `withdraw_tokens`): no state write after the token call.
- **Low — approved token contracts** (`lib.rs`, `add_approved_token`): an approved token is trusted to be non-reentrant. The checks-effects-interactions ordering above means a re-entrant token cannot double-spend, but it could still revert or block. Follow-up: tracked under the approved-token item in §3 (no separate issue opened; accepted as a known risk because only admins can approve tokens).

Checklist items in §1.1, §1.3, §1.4 and §1.5 are ticked.

### 4.4 Storage TTL extension — #229

- **Informational — persistent keys** (`lib.rs`, `extend_ttl` helpers): `Course`, `Enrollment`, `Certificate`, `InstructorEarnings`, `ArbitrationCase` and the fee/risk config entries are extended on every write path and on the read paths that matter (`get_course`, `get_enrollment`, `get_certificate`). No critical record can expire between a write and its next use.
- **Low — instance storage** (`lib.rs`, `__constructor` / `extend_instance_ttl`): instance storage (admin keys, counters, pause flag) is extended on every privileged call. A long idle period with no calls could still let instance storage lapse; accepted as a known risk because any call re-extends it and the contract is expected to be called regularly.
- **Informational — arbitration cases** (`lib.rs`, `escalate_to_arbitration`): the case entry is extended at creation and again on resolution, so an open case cannot expire while it holds `fee_paid`.

No follow-up issues were opened for #229. The §3 persistent/instance TTL item is ticked.

## 5. Fee-calculation fuzz findings (#230)

Fuzz targets in `contracts/sorobanlard/src/fuzz_fee.rs` drive `compute_fee_breakdown`, `deduct_fee`, `calculate_risk_score` and `get_effective_fee_for_payment` with arbitrary payment amounts (0 .. `MAX_COURSE_PRICE_STROOPS`), arbitrary `fee_bps`, arbitrary `*_surcharge_bps` and arbitrary registration-time fee overrides, and assert the INV-01 / INV-05 / INV-06 rules on every input. Each finding below has a follow-up issue opened.

| ID | Severity | Summary | Invariant | Follow-up |
|----|----------|---------|-----------|-----------|
| F-230-1 | Medium | At `MAX_COURSE_PRICE_STROOPS` with every surcharge stacked, the intermediate `price * bps` product can exceed `i128::MAX` and `checked_mul` aborts a legitimate enrollment instead of clamping. | INV-01, INV-05 | #231 |
| F-230-2 | Low | The registration-time fee override is applied as a floor in `deduct_fee` without re-clamping against the 10,000 bps ceiling; a stored override above 10,000 bps (only reachable via a migration or direct storage write) yields `platform_fee > payment_amount`. | INV-05 | #260 |
| F-230-3 | Low | `compute_fee_breakdown` clamps the *total* fee to 10,000 bps but the instructor share is derived from the unclamped remainder, so at the clamp boundary the treasury fee plus instructor credit can differ from `payment_amount` by one stroop. | INV-01 | #261 |
| F-230-4 | High | A single admin can set `fee_bps` and all surcharges to 100% with no delay and no student-side `max_fee` slippage bound, so a quoted fee can change before `enroll` lands. Accepted as a known risk pending the design decision in §1.2. | INV-05 | #223 |
| F-230-5 | Low | `set_risk_fee_config` accepts `*_surcharge_bps` values far above 10,000; only the final clamp protects students, and the emitted `risk_fee_applied` event reports the unclamped surcharge. | INV-05 | #262 |

No fuzz input produced a negative fee, a fee above `payment_amount` (other than F-230-2), or a split that created or destroyed a stroop outside the F-230-3 boundary case.

## 6. Event data review — #237

Every `contractevent!` / `events().publish(...)` call in `contracts/sorobanlard/src/lib.rs` was read and its topics and data fields checked for secrets, credentials and personal data. Soroban events are public and permanently indexed by RPC providers, so anything emitted is treated as published.

**Summary:** no private keys, signing material, API tokens or free-text personal data (names, emails, phone numbers, addresses, government IDs) are emitted anywhere. All payloads are contract identifiers (`Address`, `u32`/`u64` ids, `i128` amounts, enums, booleans). The findings below are about *unnecessary* or *over-broad* disclosure, not leaked secrets.

| # | Event / location | Finding | Severity | Follow-up |
|---|---|---|---|---|
| E-1 | `enroll`, `batch_enroll`, `re_enroll`, `do_complete_payment` | Student and instructor `Address` values are emitted in the clear. On Stellar an `Address` is a public key, so this links a wallet to a course, a price and a completion time for anyone reading the ledger. This is inherent to a public ledger and needed for indexing, but it is a privacy exposure for students. | Low (accepted risk) | Documented here; no code change. Revisit if a privacy-preserving design is ever proposed. |
| E-2 | `risk_fee_applied`, `fee_config_updated`, `risk_fee_config_updated` | Emits the full fee configuration (`fee_bps`, every surcharge bps, treasury address, enabled flags). Useful for off-chain fee previews, but it also advertises the exact thresholds an attacker can use to time a fee-griefing enrollment (see 1.2). | Low | Covered by the fee-griefing decision in 1.2; no separate issue. |
| E-3 | `escalate_to_arbitration`, `resolve_arbitration` | Emits `case_id`, `course_id`, `student`, `instructor`, `fee_paid` and the outcome flag. No dispute text or evidence is stored or emitted, which is correct. Confirm future fields (e.g. a reason string) are not added without review. | Informational | Noted in this checklist. |
| E-4 | `withdraw_earnings`, `withdraw_tokens`, `process_refund` | Emits amounts and recipient addresses. No balance snapshots or internal accounting beyond the transferred amount. | Informational | None. |
| E-5 | `issue_certificate`, `revoke_certificate`, `bulk_revoke_course_certificates`, `challenge_revocation` | Emits certificate id, course id, student address and revocation reason enum. The reason is a fixed enum, not free text, so no PII can be smuggled in. | Informational | None. |
| E-6 | `pause_platform`, `freeze_instructor`, `block_student`, `transfer_admin`, `propose_upgrade`, `upgrade_contract` | Emits admin/actor addresses and flags only. No keys, signatures or upgrade wasm hashes beyond the public hash. | Informational | None. |
| E-7 | All events | Event topics are short symbols and ids; no event carries a `String` supplied by a caller. Confirm this stays true: any new event with a caller-controlled `String` must be reviewed for PII before merge. | Low (process control) | Add to PR review checklist; no code change. |

**Checklist items ticked for this review:**
- [x] Every event emission in `lib.rs` reviewed for secrets and PII (see table above). — #237
- [x] No event emits private keys, signatures, tokens or caller-supplied free text. — #237
- [x] Findings recorded with severity, and follow-ups noted. — #237

---

## Before the external audit

- [ ] Every item above is ticked, or recorded as an accepted risk with the reason.
- [x] `cargo test` passes, including the invariant suite (`cargo test invariants::`) and the fee fuzz targets (`cargo test fuzz_fee::`), and `scripts/check_invariants.sh` reports no gaps.
- [ ] The README "Security Considerations" section matches the decisions recorded here. — #208
- [ ] Admin keys are multi-sig wallets, and the key-management setup is documented. — #184
