# Error & Panic Message Contract

This document is the canonical reference for how the SorobanLard contract's
failure conditions map to end-user-facing meaning and to the API error
responses returned by the NestJS backend. Whenever a new panic condition or
`panic!`/`panic_with_error!` message is added to the contract, add a row here
and update the backend mapping in the same PR.

## How to read this table

- **Contract condition** — the panic message / condition raised by the contract
  (see `contracts/sorobanlard/src/lib.rs`).
- **End-user meaning** — what the user should be told happened.
- **API response** — the HTTP status and error `code` the backend returns when
  it surfaces this contract failure.

## Contract failures → user-facing UX

| Contract condition | End-user meaning | API response |
|--------------------|------------------|--------------|
| `admin role has expired` | The platform's admin authority has lapsed; the action cannot be performed until admins are rotated. | `403` `ADMIN_EXPIRED` |
| Unauthorized caller (missing/invalid admin or instructor signature) (`unauthorized`, `unauthorized: requires both admin signatures`, `unauthorized: {} - caller is not admin`) | You are not allowed to perform this action. | `403` `FORBIDDEN` |
| `invalid instructor signature` (instructor signature missing or mismatched during certificate issuance) | You are not allowed to issue this certificate; the instructor signature could not be verified. No certificate record is created and no `certificate_issued` event is emitted. | `403` `FORBIDDEN` |
| `student is blocked` / `student is blocked and cannot proceed` / `student is blocked and cannot receive certificates` / `student is blocked and cannot request refunds` | Your account has been blocked by the platform; you cannot enroll, complete, or receive certificates. | `403` `STUDENT_BLOCKED` |
| `instructor is frozen` | This instructor account has been frozen by the platform; the action is unavailable until it is unfrozen. | `403` `INSTRUCTOR_FROZEN` |
| `address is already an approver` | This address already has approver authority. | `409` `APPROVER_EXISTS` |
| `maximum number of approvers reached` | The platform already has the maximum of 10 approvers; remove one before adding another. | `409` `APPROVER_LIMIT_REACHED` |
| `admin cannot enroll in courses` | Admin accounts cannot enroll as students. | `403` `FORBIDDEN` |
| `admin cannot join waitlist` | Admin accounts cannot join course waitlists. | `403` `FORBIDDEN` |
| `instructor cannot enroll in own course` | An instructor cannot enroll in a course they own. | `409` `FORBIDDEN` |
| `instructor cannot join waitlist for own course` | An instructor cannot join the waitlist for their own course. | `409` `FORBIDDEN` |
| Course not found / `course not found` / unknown course id | The requested course does not exist. | `404` `COURSE_NOT_FOUND` |
| `course not found` (raised by `get_enrollment_count_by_course` for an unknown course id) | The requested course does not exist, so no enrollment count can be reported. The query is read-only: it requires no authorization and emits no events. | `404` `COURSE_NOT_FOUND` |
| `course is not active` / `course is not available for enrollment` / Course not active (pending, paused, or archived) | This course is not currently open for enrollment. | `409` `COURSE_NOT_ACTIVE` |
| `course is not paused` | The course must be paused before this operation can proceed. | `409` `COURSE_NOT_PAUSED` |
| `course is not pending approval` | The course is not in the pending state required for this action. | `409` `COURSE_NOT_PENDING` |
| `course must be paused before archiving` | Archive the course only after it has been paused. | `409` `COURSE_NOT_PAUSED` |
| `course has expired` | This course is no longer available. | `410` `COURSE_EXPIRED` |
| `course has reached maximum enrollment capacity` | This course is full; no more enrollments are accepted. | `409` `COURSE_FULL` |
| `course has reached maximum certificate issuance limit` | The certificate limit for this course has been reached. | `409` `CERT_LIMIT_REACHED` |
| `cannot update archived course` / `cannot transfer archived course` / `cannot update content hash of an archived course` / `cannot update max_certificates of an archived course` | Archived courses cannot be modified. | `409` `COURSE_ARCHIVED` |
| `course already registered` | A course with this ID already exists. | `409` `COURSE_ALREADY_EXISTS` |
| `course ID is within archival cooldown period` | This course ID was recently archived and cannot be reused yet. | `409` `COURSE_ID_COOLDOWN` |
| `course_id cannot be empty` / `course_id cannot be blank` / `course_id contains invalid characters (must be printable ASCII)` / `course_id exceeds maximum length` | The course ID is invalid; it must be a non-empty printable ASCII string within the length limit. | `400` `INVALID_COURSE_ID` |
| `course cannot be its own prerequisite` | A course cannot list itself as a prerequisite. | `400` `INVALID_PREREQUISITE` |
| `prerequisite course not found` | A prerequisite course does not exist. | `404` `COURSE_NOT_FOUND` |
| `prerequisite course not completed` | You must complete all prerequisite courses before enrolling. | `409` `PREREQUISITE_NOT_MET` |
| `instructor has reached the maximum number of course registrations` | This instructor has reached the registration limit; no new courses can be registered. | `409` `INSTRUCTOR_COURSE_LIMIT` |
| `instructor has reached the maximum number of pending course registrations` | This instructor already has the maximum number of pending courses awaiting approval. | `409` `INSTRUCTOR_PENDING_LIMIT` |
| `register_course: too many categories` | A course may have at most 10 categories. | `400` `TOO_MANY_CATEGORIES` |
| `register_course: category name too long` | Each category name must be 64 characters or fewer. | `400` `CATEGORY_NAME_TOO_LONG` |
| `price cannot be negative` | The course price must be zero (free) or a positive amount in stroops. | `400` `INVALID_PRICE` |
| `price is outside the expected USDC precision range (0 for free, or 0.01-100000 USDC in stroops)` | The price is not in the valid USDC stroop range; it is likely entered in whole dollars instead of stroops. | `400` `INVALID_PRICE` |
| `content_hash cannot be all zero bytes` | A valid content hash is required when registering a course. | `400` `INVALID_CONTENT_HASH` |
| `fee percentage cannot exceed 100` | The platform fee percentage must be between 0 and 100. | `400` `INVALID_FEE` |
| `fee percentage cannot be below platform minimum` | The requested fee is below the platform minimum. | `400` `INVALID_FEE` |
| `fee_bps cannot exceed 10000` | The fee in basis points must not exceed 10,000 (100%). | `400` `INVALID_FEE` |
| `fee_per_case cannot be negative` | The arbitration fee per case must be zero or positive. | `400` `INVALID_FEE` |
| `discount exceeds maximum 5000 bps` | The enrollment discount cannot exceed 50%. | `400` `INVALID_DISCOUNT` |
| `max_capacity must be greater than zero (use None for unlimited)` | A capacity limit must be a positive integer, or omitted for unlimited. | `400` `INVALID_CAPACITY` |
| Platform paused / `platform is paused` | Enrollments are temporarily disabled platform-wide. | `503` `PLATFORM_PAUSED` |
| Token not approved / `token is not approved` / `course token is not approved` | This payment token is not accepted. | `400` `TOKEN_NOT_APPROVED` |
| `invalid token: decimals() call failed` | This token does not implement the expected SAC interface, so it cannot be accepted. | `400` `INVALID_TOKEN` |
| `invalid token: decimal precision must be 7 (found N)` | This token does not use 7-decimal precision and cannot be accepted. | `400` `INVALID_TOKEN` |
| `invalid token: balance() call failed` | This token does not implement the expected SAC interface, so it cannot be accepted. | `400` `INVALID_TOKEN` |
| `invalid token: balance() returned a negative amount` | This token reported an invalid balance and cannot be accepted. | `400` `INVALID_TOKEN` |
| Insufficient balance / transfer failure during enrollment | Payment could not be completed; no enrollment was created. | `402` `PAYMENT_FAILED` |
| Enrollment already exists / `already enrolled in this course` | You are already enrolled in this course. | `409` `ALREADY_ENROLLED` |
| `duplicate course in batch` / `duplicate course in bundle` | The same course appears more than once in this request. | `400` `DUPLICATE_COURSE` |
| `course list cannot be empty` | At least one course ID is required. | `400` `EMPTY_COURSE_LIST` |
| `batch size N exceeds maximum allowed M` / `bundle size N exceeds maximum allowed M` | The batch or bundle contains more courses than the allowed maximum (50). | `400` `BATCH_TOO_LARGE` |
| `bundle courses must share a token` | All courses in a bundle must use the same payment token. | `400` `BUNDLE_TOKEN_MISMATCH` |
| Enrollment not found / `enrollment not found` | No enrollment record exists for this student and course. | `404` `ENROLLMENT_NOT_FOUND` |
| `enrollment has expired` | This enrollment is no longer valid. | `410` `ENROLLMENT_EXPIRED` |
| `enrollment has not started for this course` | Enrollment for this course has not opened yet. | `409` `ENROLLMENT_NOT_STARTED` |
| `cannot enroll in the same ledger the course was registered` | Wait at least one ledger after course registration before enrolling. | `409` `ENROLLMENT_TOO_EARLY` |
| `no prior enrollment found for this course` | There is no previous enrollment to re-enroll from. | `404` `ENROLLMENT_NOT_FOUND` |
| `enroll: student cannot be the contract itself` | A contract address cannot be a student. | `400` `FORBIDDEN` |
| `already on waitlist` | You are already on the waitlist for this course. | `409` `ALREADY_ON_WAITLIST` |
| `not on waitlist` | You are not on the waitlist for this course. | `404` `NOT_ON_WAITLIST` |
| `waitlist is full` | The waitlist for this course has reached its maximum size; try again later. | `409` `WAITLIST_FULL` |
| `course has not reached capacity - enroll directly instead` | The course still has open spots; enroll directly instead of joining the waitlist. | `409` `WAITLIST_NOT_NEEDED` |
| `course has no capacity limit - enroll directly instead` | Unlimited-capacity courses do not have a waitlist; enroll directly. | `409` `WAITLIST_NOT_NEEDED` |
| `no waitlist exists for this course` | There is no waitlist for this course. | `404` `WAITLIST_NOT_FOUND` |
| `student has not completed this course` | The student must complete the course before a certificate can be issued. | `409` `NOT_COMPLETED` |
| `already marked as completed` | This enrollment has already been marked complete. | `409` `ALREADY_COMPLETED` |
| `cannot mark completion for archived course` | Completion cannot be marked for a course that has been archived. | `409` `COURSE_ARCHIVED` |
| `cannot mark refunded enrollment as completed` | A refunded enrollment cannot be marked as complete. | `409` `ENROLLMENT_REFUNDED` |
| `current enrollment has not been completed yet` | Re-enrollment requires the current attempt to be completed first. | `409` `NOT_COMPLETED` |
| `evidence_hash cannot be empty` | A non-empty evidence hash is required to mark completion. | `400` `INVALID_EVIDENCE` |
| `minimum enrollment duration has not elapsed` | The student must be enrolled for the minimum required period before completion can be marked. | `409` `MIN_DURATION_NOT_ELAPSED` |
| Certificate already issued / `certificate already issued for this enrollment` | A certificate has already been issued for this enrollment. | `409` `CERTIFICATE_EXISTS` |
| `certificate ID already exists` | A certificate with this ID already exists; the original is preserved. | `409` `CERTIFICATE_EXISTS` |
| Certificate not found / `certificate not found` | The requested certificate does not exist. | `404` `CERTIFICATE_NOT_FOUND` |
| `certificate_id cannot be empty` / `certificate_id exceeds maximum length` | The certificate ID is invalid. | `400` `INVALID_CERT_ID` |
| `course_title exceeds maximum length` | The course title is too long for the certificate record. | `400` `INVALID_COURSE_TITLE` |
| `enrollment_reference cannot be empty` / `enrollment_reference exceeds maximum length` | The enrollment reference attached to the certificate is invalid. | `400` `INVALID_ENROLLMENT_REF` |
| `expiry must be in the future` | The certificate expiry ledger must be greater than the current ledger. | `400` `INVALID_EXPIRY` |
| `cannot issue certificate for refunded enrollment` | Certificates cannot be issued for enrollments that were refunded. | `409` `ENROLLMENT_REFUNDED` |
| `course instructor reference mismatch` / `course instructor reference not found` | The instructor attached to this certificate does not match the course record. | `409` `INSTRUCTOR_MISMATCH` |
| Certificate revoked / `certificate has no pending revocation to challenge` | This certificate has been revoked and is no longer valid. | `410` `CERTIFICATE_REVOKED` |
| `certificate is already revoked` | This certificate has already been revoked; the original revocation details are kept. | `409` `CERTIFICATE_ALREADY_REVOKED` |
| `revocation challenge period has expired` | The window to challenge this certificate revocation has closed. | `410` `CHALLENGE_EXPIRED` |
| `only the certificate holder may challenge a revocation` | Only the student named on the certificate may challenge a revocation. | `403` `FORBIDDEN` |
| `refund request already exists` | A refund request is already open for this enrollment. | `409` `REFUND_EXISTS` |
| `refund request is not pending` | This refund request is not in a state that can be processed. | `409` `REFUND_NOT_PENDING` |
| `refund request not found` | No refund request exists for this enrollment. | `404` `REFUND_NOT_FOUND` |
| `refund window has expired` | The window to request a refund for this enrollment has closed. | `409` `REFUND_WINDOW_EXPIRED` |
| `refund request pending for this dispute` | A refund request is already open; resolve it before escalating to arbitration. | `409` `REFUND_PENDING` |
| Insufficient instructor earnings for refund / `insufficient instructor earnings for refund` | The refund cannot be processed because instructor funds are unavailable. | `409` `REFUND_UNAVAILABLE` |
| `insufficient earnings balance` | The instructor does not have enough credited earnings to cover this withdrawal. | `409` `INSUFFICIENT_EARNINGS` |
| `withdraw_tokens: amount exceeds recoverable balance` | The amount includes funds owed to instructors and cannot be recovered. | `409` `AMOUNT_NOT_RECOVERABLE` |
| `batch withdrawal requires at least one token` | A batch withdrawal must include at least one token and amount. | `400` `EMPTY_BATCH_WITHDRAWAL` |
| `duplicate token in batch withdrawal` | The same token was listed more than once in the batch withdrawal; list each token only once. | `400` `DUPLICATE_BATCH_TOKEN` |
| `batch withdrawal amount must be positive` | Every amount in a batch withdrawal must be greater than zero. | `400` `INVALID_WITHDRAWAL_AMOUNT` |
| `insufficient instructor earnings for batch withdrawal` | The batch withdrawal cannot be processed because instructor funds are unavailable for one or more of the requested tokens. No token is transferred. | `409` `REFUND_UNAVAILABLE` |
| `arbitration case already open for this dispute` | An arbitration case is already open for this course and student. | `409` `ARBITRATION_ALREADY_OPEN` |
| `arbitration case is not open` / `arbitration case has timed out; use claim_arbitration_timeout` | This dispute is not open for resolution. | `409` `ARBITRATION_NOT_OPEN` |
| Arbitration already resolved / not open / `arbitration case not found` | This dispute is not open for resolution. | `409` `ARBITRATION_NOT_OPEN` |
| `arbitration case already resolved for this dispute` | An admin has already ruled on this dispute; it cannot be escalated again. | `409` `ARBITRATION_ALREADY_RESOLVED` |
| `enrollment already refunded` (escalating a refunded enrollment) | This enrollment was refunded, so there is nothing left to dispute. | `409` `ENROLLMENT_REFUNDED` |
| `arbitration fee not configured` | The arbitration fee has not been set for this token. | `400` `ARBITRATION_FEE_NOT_SET` |
| `arbitration timeout has not elapsed` | The admins still have time to rule on this dispute; the fee cannot be reclaimed yet. | `409` `ARBITRATION_TIMEOUT_ACTIVE` |
| `arbitration case open for this dispute` | An open arbitration case must be resolved before this action is allowed. | `409` `ARBITRATION_ALREADY_OPEN` |
| `address is already an approver` | This address already has approver authority. | `409` `ALREADY_APPROVER` |
| `address is not an approver` | This address does not have approver authority. | `404` `NOT_APPROVER` |
| `approver cannot be the admin address` | The admin address cannot also be an approver. | `400` `INVALID_APPROVER` |
| `approver cannot be the contract address` | The contract itself cannot be an approver. | `400` `INVALID_APPROVER` |
| `high_value_course_approval: same admin cannot double-sign` | Both admin signatures must come from distinct addresses. | `400` `DOUBLE_SIGN` |
| `governance window has not elapsed` | The governance review period for this action has not completed. | `409` `GOVERNANCE_WINDOW_ACTIVE` |
| `course review period has not elapsed` | The mandatory review period before course approval has not completed. | `409` `COURSE_REVIEW_PENDING` |
| `no pending upgrade` | No upgrade has been proposed. | `404` `NO_PENDING_UPGRADE` |
| Upgrade timelock not elapsed / `upgrade time-lock has not elapsed` | The contract upgrade is still within its review window. | `409` `UPGRADE_TIMELOCK_ACTIVE` |
| `upgrade time-lock is below the minimum allowed` | The timelock duration must meet the minimum required window. | `400` `UPGRADE_TIMELOCK_TOO_SHORT` |
| `storage already at current schema version` | No migration is needed; storage is already at the current schema version. | `409` `MIGRATION_NOT_NEEDED` |
| Treasury update still pending / `new treasury address must differ from current treasury` | The new treasury address is not yet active, or the address is the same as the current one. | `409` `TREASURY_UPDATE_PENDING` |
| `withdraw_tokens: amount must be greater than zero` | The withdrawal amount must be a positive value. | `400` `INVALID_AMOUNT` |
| `withdraw_tokens: destination cannot be the contract address` | Tokens cannot be swept to the contract address itself. | `400` `INVALID_DESTINATION` |
| `withdrawal amount cannot be negative` | The requested withdrawal amount is negative. | `400` `INVALID_AMOUNT` |
| `large_payment_threshold cannot be negative` | The large-payment threshold must be zero or a positive value. | `400` `INVALID_THRESHOLD` |
| `contract already initialized` | The contract has already been initialized and cannot be initialized again. | `409` `ALREADY_INITIALIZED` |
| `admin cannot be the contract address` / `secondary_admin cannot be the contract address` / `treasury cannot be the contract address` / `token cannot be the contract address` | A privileged address or token address cannot be the contract's own address. | `400` `INVALID_ADDRESS` |
| `admin and treasury must be distinct addresses` / `secondary_admin and treasury must be distinct addresses` / `admin and secondary_admin must be distinct addresses` / `privileged addresses must be distinct` | All privileged role addresses must be different from one another. | `400` `DUPLICATE_PRIVILEGED_ADDRESS` |
| `treasury cannot be the admin address` / `treasury cannot be the secondary_admin address` | The treasury cannot be the same address as an admin. | `400` `DUPLICATE_PRIVILEGED_ADDRESS` |
| `at least one approved token is required` | Initialization requires at least one approved payment token. | `400` `NO_APPROVED_TOKEN` |
| `duplicate approved token` | The same token address appears more than once in the token list. | `400` `DUPLICATE_TOKEN` |
| `no pending admin` / `no pending secondary admin` / `callers are not the pending admins` | There is no pending admin transfer to accept, or the caller is not the expected address. | `409` `NO_PENDING_ADMIN` |
| `proposed admin addresses are identical to current admin addresses` | The new admin addresses must differ from the current ones. | `400` `SAME_ADMIN_ADDRESS` |
| `new instructor must differ from current instructor` | The transfer target must be a different instructor address. | `400` `SAME_INSTRUCTOR` |
| `invalid price` / negative or non-positive course price | The requested course price is not valid; the price was not changed. | `400` `INVALID_PRICE` |
| `price update delay not elapsed` | The new course price is still within its delay window for existing buyers; it will take effect once the delay has passed. | `409` `PRICE_UPDATE_PENDING` |
| `no pending price update` | There is no scheduled price change to cancel or apply for this course. | `404` `PRICE_UPDATE_NOT_FOUND` |
| `invalid gift recipient` / recipient is the payer or the zero address | The enrollment cannot be gifted to this address; choose a different recipient. | `400` `INVALID_GIFT_RECIPIENT` |
| `gift recipient already enrolled` | The recipient is already enrolled in this course, so the gift cannot be delivered. | `409` `ALREADY_ENROLLED` |
| `gift amount mismatch` / insufficient payment for gift | The payment provided does not cover the course price for the gifted enrollment. | `402` `PAYMENT_FAILED` |
| `platform has reached maximum total enrollment capacity` | The platform is full; no new enrollments are accepted until a seat is released or the cap is raised. | `500` `CONTRACT_ERROR` |
| `fee percentage cannot exceed 100` | The requested default fee exceeds the documented maximum (100 basis points). | `400` `INVALID_FEE` |

| `enrollment cooldown active` (student re-enrolling in a course within the configured cooldown window after a refund) | You recently refunded this course and must wait before enrolling again. | `429` `ENROLLMENT_COOLDOWN_ACTIVE` |
| `course is at max capacity` (enrollment attempted when the course has reached its configured capacity limit) | This course is full and is no longer accepting enrollments. | `409` `COURSE_AT_CAPACITY` |

| Any other unexpected panic | Something went wrong processing your request. | `500` `CONTRACT_ERROR` |

## Approved-token validation

Approving a token (`approve_token`) validates it against the documented
assumptions: it must behave like a Stellar Asset Contract (SAC) and use
7-decimal precision. The contract calls `decimals()` and `balance()` on the
candidate token; if either call fails, the precision is not exactly `7`, or the
reported balance is negative, the approval is rejected with one of the
`invalid token: ...` panics above.

A rejected approval is atomic: the approved-token set is left unchanged, so a
previously approved token remains approved and the rejected token is never
added. Callers should treat these failures as `400 INVALID_TOKEN` and surface
the end-user meaning from the table.

## Batch withdrawal

Instructors can withdraw earnings across several tokens in a single call via
`batch_withdraw` (see `contracts/sorobanlard/src/lib.rs`). The batch is
validated up front and applied atomically: if any entry is invalid (empty
batch, duplicate token, non-positive amount) or any token has insufficient
earnings, the whole call fails and no token is transferred.

On success the contract emits a single `batch_withdrawn` event whose data
contains the instructor address and the list of `(token, amount)` pairs that
were withdrawn, in the order they were supplied. The per-token `withdrawn`
event is not emitted for batch withdrawals.

## Enrollment cooldown after refund

When a refund is processed for an enrollment, the contract may record a
cooldown for that student and course. If the student attempts to enroll in the
same course again before the cooldown window has elapsed, the contract panics
with `enrollment cooldown active`. No payment is taken and no enrollment is
created. Callers should treat this as `429 ENROLLMENT_COOLDOWN_ACTIVE` and
surface the end-user meaning from the table.

## Course capacity

When a course has a configured maximum capacity and that capacity has been
reached, further enrollment attempts panic with `course is at max capacity`.
No payment is taken and no enrollment is created. Callers should treat this as
`409 COURSE_AT_CAPACITY` and surface the end-user meaning from the table.

## Backend mapping convention

The NestJS API wraps every contract invocation. When the simulated transaction
fails, the backend inspects the contract error/panic message and maps it to the
`code` above; unknown messages fall through to `500 CONTRACT_ERROR` with the raw
message logged (never returned to the client). Keep this table and the backend
mapping in sync.

## PR checklist

- [ ] If this PR adds or changes a contract panic condition, add/update the
      corresponding row in this file **and** the backend error mapping.
- [ ] If this PR changes an API error `code` or status, update the table above.
- [ ] If this PR changes approved-token validation, update the
      "Approved-token validation" section and its regression tests.
- [ ] If this PR adds a new feature entry point that can fail, document its
      panic conditions above and add regression tests covering each failure.
- [ ] If this PR adds or changes a batch withdrawal condition or event, update
      the "Batch withdrawal" section and its regression tests.
- [ ] If this PR adds or changes enrollment cooldown or course capacity
      behavior, update the corresponding sections and their regression tests.
