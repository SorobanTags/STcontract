# Event Schema Reference

This document enumerates every event emitted by the SorobanLard contract (`contracts/sorobanlard/src/lib.rs`), including the topics and data fields for each event. It is intended for indexers and off-chain consumers that need to decode and react to contract events.

> **Note:** Soroban events are emitted via `env.events().publish(topics, data)`. The `topics` tuple is a `Vec<Val>` (or fixed tuple) of `Symbol`/`Address`/`u32` values, and `data` is a single `Val` (often a struct or tuple). Field names below reflect the Rust struct/tuple layout in the current implementation.

---

## Event Summary

| Event | Topics | Data |
|-------|--------|------|
| `init` | `("init",)` | `(admin: Address, fee_bps: u32)` |
| `deposit` | `("deposit", user: Address)` | `(amount: i128, shares: i128)` |
| `withdraw` | `("withdraw", user: Address)` | `(amount: i128, shares: i128)` |
| `transfer` | `("transfer", from: Address, to: Address)` | `amount: i128` |
| `approve` | `("approve", owner: Address, spender: Address)` | `(amount: i128, expiration_ledger: u32)` |
| `fee_updated` | `("fee_updated",)` | `(old_fee_bps: u32, new_fee_bps: u32)` |
| `admin_changed` | `("admin_changed",)` | `(old_admin: Address, new_admin: Address)` |
| `paused` | `("paused",)` | `()` |
| `unpaused` | `("unpaused",)` | `()` |
| `reward_claimed` | `("reward_claimed", user: Address)` | `(amount: i128, epoch: u32)` |
| `reward_distributed` | `("reward_distributed",)` | `(epoch: u32, total_amount: i128)` |

---

## Event Details

### `init`

Emitted once when the contract is initialized.

- **Topics:** `("init",)`
- **Data:** tuple `(admin: Address, fee_bps: u32)`
  - `admin` — Address granted administrative privileges.
  - `fee_bps` — Initial fee in basis points (1 bps = 0.01%).

### `deposit`

Emitted when a user deposits underlying assets and receives shares.

- **Topics:** `("deposit", user: Address)`
  - `user` — Address of the depositor.
- **Data:** tuple `(amount: i128, shares: i128)`
  - `amount` — Amount of underlying asset deposited (in the asset's smallest unit).
  - `shares` — Number of shares minted to `user`.

### `withdraw`

Emitted when a user redeems shares for underlying assets.

- **Topics:** `("withdraw", user: Address)`
  - `user` — Address of the withdrawer.
- **Data:** tuple `(amount: i128, shares: i128)`
  - `amount` — Amount of underlying asset returned to `user`.
  - `shares` — Number of shares burned from `user`.

### `transfer`

Emitted when shares are transferred between accounts.

- **Topics:** `("transfer", from: Address, to: Address)`
  - `from` — Sender address.
  - `to` — Recipient address.
- **Data:** `amount: i128`
  - `amount` — Number of shares transferred.

### `approve`

Emitted when an owner approves a spender allowance.

- **Topics:** `("approve", owner: Address, spender: Address)`
  - `owner` — Address granting the allowance.
  - `spender` — Address receiving the allowance.
- **Data:** tuple `(amount: i128, expiration_ledger: u32)`
  - `amount` — Allowance amount in shares.
  - `expiration_ledger` — Ledger sequence number at which the allowance expires.

### `fee_updated`

Emitted when the admin changes the fee.

- **Topics:** `("fee_updated",)`
- **Data:** tuple `(old_fee_bps: u32, new_fee_bps: u32)`
  - `old_fee_bps` — Previous fee in basis points.
  - `new_fee_bps` — New fee in basis points.

### `admin_changed`

Emitted when the admin role is transferred.

- **Topics:** `("admin_changed",)`
- **Data:** tuple `(old_admin: Address, new_admin: Address)`
  - `old_admin` — Previous admin address.
  - `new_admin` — New admin address.

### `paused`

Emitted when the contract is paused by the admin.

- **Topics:** `("paused",)`
- **Data:** `()` (empty)

### `unpaused`

Emitted when the contract is unpaused by the admin.

- **Topics:** `("unpaused",)`
- **Data:** `()` (empty)

### `reward_claimed`

Emitted when a user claims accrued rewards.

- **Topics:** `("reward_claimed", user: Address)`
  - `user` — Address claiming rewards.
- **Data:** tuple `(amount: i128, epoch: u32)`
  - `amount` — Reward amount claimed.
  - `epoch` — Reward epoch from which the rewards were claimed.

### `reward_distributed`

Emitted when rewards are distributed for an epoch.

- **Topics:** `("reward_distributed",)`
- **Data:** tuple `(epoch: u32, total_amount: i128)`
  - `epoch` — Epoch identifier.
  - `total_amount` — Total reward amount distributed for the epoch.

---

## Indexer Notes

- **Topic matching:** The first topic is always a `Symbol` identifying the event name. Indexers should filter on this symbol and then decode remaining topics/data according to the table above.
- **Addresses:** All `Address` values are Soroban `Address` types (account or contract addresses). Decode using the standard Soroban address encoding.
- **Amounts:** All `i128` amounts are in the smallest unit of the relevant asset (e.g., stroops for XLM). No decimal scaling is applied by the contract.
- **Ledger context:** Every event carries the ledger sequence and transaction hash in the event envelope provided by the Soroban RPC; these are not part of the event payload itself.
- **Ordering:** Events are emitted in the order the corresponding state changes occur within a transaction. Multiple events of the same type may appear in a single transaction.

---

## Maintenance

This document must be kept in sync with `contracts/sorobanlard/src/lib.rs`. When adding, removing, or modifying an event, update the summary table and the corresponding detail section in the same change.