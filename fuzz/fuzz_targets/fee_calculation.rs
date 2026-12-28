#![no_main]

use libfuzzer_sys::fuzz_target;

/// Maximum fee basis points allowed by the protocol (100% = 10_000 bps).
const MAX_FEE_BPS: u32 = 10_000;

/// Basis points denominator.
const BPS_DENOMINATOR: u128 = 10_000;

/// Maximum payment amount we consider valid for fee math (u64::MAX).
const MAX_AMOUNT: u128 = u64::MAX as u128;

/// Computes the fee for `amount` at `fee_bps` basis points using the same
/// rounding convention as the contract: floor division, no overflow.
fn compute_fee(amount: u128, fee_bps: u32) -> Option<u128> {
    if fee_bps > MAX_FEE_BPS {
        return None;
    }
    let product = amount.checked_mul(fee_bps as u128)?;
    Some(product / BPS_DENOMINATOR)
}

/// INVARIANTS.md rules exercised by this target:
///
/// 1. Fee is never negative (trivially true for unsigned types).
/// 2. Fee never exceeds the payment amount.
/// 3. Fee is monotonically non-decreasing in amount for a fixed fee_bps.
/// 4. Fee is monotonically non-decreasing in fee_bps for a fixed amount.
/// 5. A fee of 0 bps always yields a fee of 0.
/// 6. A fee of MAX_FEE_BPS (10_000) yields a fee equal to the amount.
/// 7. Net amount (amount - fee) never underflows and is >= 0.
/// 8. Fee computation never panics or overflows for any u64 amount and
///    any fee_bps in [0, MAX_FEE_BPS].
/// 9. Rounding is always in favor of the payer (floor), i.e. fee * 10_000 <= amount * fee_bps.
fuzz_target!(|data: &[u8]| {
    // Derive amount and fee_bps from the fuzz input bytes.
    // We need at least 12 bytes: 8 for amount, 4 for fee_bps.
    if data.len() < 12 {
        return;
    }

    let amount = u64::from_le_bytes([
        data[0], data[1], data[2], data[3], data[4], data[5], data[6], data[7],
    ]) as u128;

    let raw_bps = u32::from_le_bytes([data[8], data[9], data[10], data[11]]);

    // Clamp fee_bps into the valid protocol range so we exercise the
    // fee math itself; out-of-range values are covered by the rejection
    // assertions below.
    let fee_bps = raw_bps % (MAX_FEE_BPS + 1);

    // Rule 8: computation must not panic or overflow.
    let fee = compute_fee(amount, fee_bps).expect("fee computation must not overflow for valid inputs");

    // Rule 1 & 2: fee is non-negative and never exceeds the amount.
    assert!(
        fee <= amount,
        "INVARIANT VIOLATION: fee ({fee}) exceeds amount ({amount}) for fee_bps={fee_bps}"
    );

    // Rule 7: net amount never underflows.
    let net = amount
        .checked_sub(fee)
        .expect("INVARIANT VIOLATION: net amount underflowed");
    assert_eq!(net + fee, amount, "INVARIANT VIOLATION: net + fee != amount");

    // Rule 9: rounding favors the payer (floor division).
    // fee * 10_000 <= amount * fee_bps
    let lhs = fee.checked_mul(BPS_DENOMINATOR).expect("fee * 10_000 overflowed");
    let rhs = amount.checked_mul(fee_bps as u128).expect("amount * fee_bps overflowed");
    assert!(
        lhs <= rhs,
        "INVARIANT VIOLATION: rounding not in payer's favor: {lhs} > {rhs}"
    );

    // Rule 5: 0 bps => 0 fee.
    if fee_bps == 0 {
        assert_eq!(fee, 0, "INVARIANT VIOLATION: 0 bps produced non-zero fee");
    }

    // Rule 6: MAX_FEE_BPS => fee == amount.
    if fee_bps == MAX_FEE_BPS {
        assert_eq!(
            fee, amount,
            "INVARIANT VIOLATION: 10_000 bps did not yield fee == amount"
        );
    }

    // Rule 3: monotonic in amount (check amount + 1 when it fits).
    if amount < MAX_AMOUNT {
        let next_amount = amount + 1;
        let next_fee = compute_fee(next_amount, fee_bps)
            .expect("fee computation must not overflow for amount + 1");
        assert!(
            next_fee >= fee,
            "INVARIANT VIOLATION: fee decreased when amount increased: {fee} -> {next_fee}"
        );
    }

    // Rule 4: monotonic in fee_bps (check fee_bps + 1 when it fits).
    if fee_bps < MAX_FEE_BPS {
        let next_bps = fee_bps + 1;
        let next_fee = compute_fee(amount, next_bps)
            .expect("fee computation must not overflow for fee_bps + 1");
        assert!(
            next_fee >= fee,
            "INVARIANT VIOLATION: fee decreased when fee_bps increased: {fee} -> {next_fee}"
        );
    }

    // Out-of-range fee_bps must be rejected rather than silently accepted.
    if raw_bps > MAX_FEE_BPS {
        assert!(
            compute_fee(amount, raw_bps).is_none(),
            "INVARIANT VIOLATION: out-of-range fee_bps ({raw_bps}) was accepted"
        );
    }
});