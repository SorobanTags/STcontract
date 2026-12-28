# Deployments

This file records the SorobanLard contract deployments for each environment so
that the backend and frontend repos can point at a known, verified contract ID
instead of passing addresses around informally.

> **Runbook:** update this file as part of every deployment. The `deploy`
> Makefile target prints the contract ID and Wasm hash — copy them into the
> table below and add a row to the changelog before opening the PR.

## Environments

| Network | Contract ID | Wasm hash | Deployed | Notes |
|---------|-------------|-----------|----------|-------|
| testnet | _not yet deployed_ | — | — | Fill in after `make deploy` |
| mainnet | _not yet deployed_ | — | — | Fill in after `make deploy` |

## Changelog

Record which Wasm hash/version is currently live per network. Newest first.

| Date | Network | Wasm hash | Contract ID | Change |
|------|---------|-----------|-------------|--------|
| — | — | — | — | Initial record pending first deployment |

## How to record a deployment

1. Build the optimized Wasm: `make build`.
2. Deploy: `make deploy` (see the `deploy` target in the `Makefile`).
3. Copy the resulting **contract ID** and **Wasm hash** into the table above.
4. Add a row to the changelog with the date and a short description of the change.
5. Commit `DEPLOYMENTS.md` alongside the deployment PR.

## Deployment record template

Copy the block below into a new section under **Deployment records** (or into
the PR description) for every deployment. Field names mirror the contract
concepts in `lib.rs` (`CONTRACT_VERSION`, `initialize`, admin/secondary admin,
treasury).

```markdown
### <network> — <YYYY-MM-DD>

- **Network:** testnet | mainnet | futurenet
- **Contract ID:** C... (56-char StrKey, `C` prefix)
- **Wasm hash:** <64-char hex sha256 of the optimized Wasm>
- **Contract version (`CONTRACT_VERSION`):** <u32 returned by `version()`>
- **Deployed at (UTC):** <YYYY-MM-DDTHH:MM:SSZ>
- **Deployment ledger:** <ledger sequence number>
- **Deployer account:** G... (56-char StrKey, `G` prefix)
- **Admin address:** G... (passed to `initialize` as `admin`)
- **Secondary admin address:** G... (passed to `initialize` as `secondary_admin`, if used)
- **Treasury address:** G... (passed to `initialize` as `treasury`)
- **Init parameters:**
  - `admin`: G...
  - `secondary_admin`: G...
  - `treasury`: G...
  - <any other `initialize` arguments, e.g. fee bps / token address>
- **Verification notes:**
  - [ ] `version()` returns the expected `CONTRACT_VERSION`
  - [ ] `admin()` / `secondary_admin()` / `treasury()` match the addresses above
  - [ ] Wasm hash matches `make build` output
  - [ ] Contract ID recorded in backend/frontend config
  - [ ] Explorer link: <https://stellar.expert/explorer/<network>/contract/<contract-id>>
```

### Filling in the template

- **Contract ID / Wasm hash:** copy verbatim from `make deploy` output; do not
  retype by hand.
- **Contract version:** must equal `CONTRACT_VERSION` in `lib.rs` at the
  deployed commit. If they differ, the wrong Wasm was deployed — redeploy.
- **Deployed at / ledger:** take from the deployment transaction on the
  explorer; the ledger number is the canonical ordering key.
- **Admin / secondary admin / treasury:** record the exact addresses passed to
  `initialize`. These are immutable after initialization unless the contract
  exposes an admin-transfer entry point.
- **Init parameters:** list every argument passed to `initialize` so the
  deployment can be reproduced.
- **Verification notes:** tick each box after checking on-chain state; leave
  unchecked items visible rather than deleting them.

### Changelog row format

Add one row per deployment, newest first:

```markdown
| <YYYY-MM-DD> | <network> | <wasm-hash> | <contract-id> | <short description, e.g. "v0.2.0: add secondary admin"> |
```

## Deployment records

_No deployments recorded yet. Add a `### <network> — <YYYY-MM-DD>` section
using the template above after the first deployment._