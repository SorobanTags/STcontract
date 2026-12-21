# Running contract tests

Run every command from the repository root. The contract package is `sorobanlard`.

```bash
# All tests in the contract package
cargo test -p sorobanlard

# One test by name (substring match on the test path)
cargo test -p sorobanlard test_init_success

# Exactly one test, without also matching tests that share the prefix
cargo test -p sorobanlard test::test_init_success -- --exact

# Show println!/debug output from the test
cargo test -p sorobanlard test_init_success -- --nocapture
```

Expected output for the single-test command includes:

```
running 1 test
test test::test_init_success ... ok
```

Options after `--` go to the test harness, not to Cargo. To list test names, run
`cargo test -p sorobanlard -- --list`.

## Writing contract tests

Contract tests live in `contracts/sorobanlard/src/test.rs` (and any sibling
`test_*.rs` modules it declares). They run against the Soroban test environment
(`soroban_sdk::Env::default()`), so no network or ledger is required.

### Naming conventions

Use these prefixes so that `cargo test -p sorobanlard <prefix>` selects a
coherent group of tests:

| Prefix | Purpose |
| --- | --- |
| `test_init_*` | Contract initialization and constructor guards. |
| `test_<entrypoint>_*` | Behaviour of a single public entrypoint (e.g. `test_deposit_success`, `test_deposit_insufficient_balance`). |
| `test_invariant_invNN_*` | One test per documented invariant, where `NN` is the invariant number from `INVARIANTS.md` (e.g. `test_invariant_inv01_supply_matches_balances`). |
| `test_snapshot_*` | Tests that compare a serialized result against a stored snapshot. |

Rules:

- Every test name starts with `test_`; the harness only discovers functions
  annotated with `#[test]`.
- Suffix success paths with `_success` and failure paths with the reason
  (`_insufficient_balance`, `_unauthorized`, `_already_initialized`, ...).
- Invariant tests must use the `test_invariant_invNN_*` form and reference the
  matching `INV-NN` entry in `INVARIANTS.md` in a comment above the test.
- Keep one assertion focus per test; split unrelated checks into separate
  functions so failures point at a single behaviour.

### Test structure

A typical test:

1. Creates `let env = Env::default();`
2. Calls `env.mock_all_auths();` when the entrypoint requires authorization.
3. Registers the contract with `env.register_contract(None, Sorobanlard)` (or
   the generated client) and calls `initialize` if the entrypoint requires it.
4. Invokes the entrypoint and asserts on the returned value and on stored
   state read back through the contract's view functions.

Prefer asserting on observable contract state (view functions, return values,
emitted events) over internal storage keys, so tests stay valid across storage
layout changes.

## Asserting documented invariants

`INVARIANTS.md` is the source of truth for the contract's invariants. Each
invariant has an `INV-NN` identifier. For every `INV-NN` entry there must be at
least one test named `test_invariant_invNN_*` that:

1. Sets up the smallest state that can violate the invariant.
2. Performs the operation that could break it (or asserts it holds after a
   normal operation).
3. Asserts the invariant directly — for example, that total supply equals the
   sum of balances, that no balance is negative, or that an unauthorized caller
   cannot change state.

When you add or change an invariant in `INVARIANTS.md`, add or update the
corresponding `test_invariant_invNN_*` test in the same change. When an
invariant is removed, delete its test and renumber only if the document itself
renumbers.

Run the invariant suite with:

```bash
cargo test -p sorobanlard test_invariant_
```

## Snapshots

Snapshot tests pin the serialized form of a value (for example, a struct
returned by a view function or an event payload) so that unintended changes to
the wire format are caught in review.

### Generating and updating snapshots

Snapshot tests use `test_snapshot_*` names and compare against files stored
under `contracts/sorobanlard/src/snapshots/` (or the path configured by the
snapshot helper in `test.rs`). To create or refresh snapshots:

```bash
# Regenerate snapshots for the contract package
UPDATE_SNAPSHOTS=1 cargo test -p sorobanlard test_snapshot_

# Verify snapshots without rewriting them (what CI runs)
cargo test -p sorobanlard test_snapshot_
```

Guidelines:

- Review every snapshot diff before committing. A snapshot change is a
  contract-interface change and must be called out in the PR description.
- Never hand-edit snapshot files; regenerate them with the command above.
- Keep snapshot payloads deterministic: avoid timestamps, addresses derived
  from randomness, and iteration over unordered maps. Sort collections before
  serializing.
- If a snapshot test fails only because the expected value changed
  intentionally, regenerate and commit the updated snapshot together with the
  code change that caused it.

## Before opening a pull request

```bash
cargo fmt --all -- --check
cargo clippy -p sorobanlard --all-targets -- -D warnings
cargo test -p sorobanlard
```

All three must pass. If you touched `INVARIANTS.md`, confirm the matching
`test_invariant_invNN_*` tests exist and pass.