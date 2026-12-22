# Quick Start: Benchmarks

## Run Benchmarks Locally

```bash
cd contracts/sorobanlard
make benchmark-check
```

Expected output:
```
======================================================================
BENCHMARK REGRESSION CHECK
======================================================================
✓ PASS: benchmark_list_courses_10_items
  ✓ Within tolerance: CPU 95%, Memory 92%
✓ PASS: benchmark_list_courses_50_items
  ✓ Within tolerance: CPU 103%, Memory 98%
✓ PASS: benchmark_list_courses_100_items
  ✓ Within tolerance: CPU 105%, Memory 103%
✓ PASS: benchmark_bulk_revoke_course_certificates_100_items
  ✓ Within tolerance: CPU 103%, Memory 104%
======================================================================
All benchmarks passed!
```

## If Benchmark Regresses

1. **Review the output** to see which benchmark failed and by how much
2. **Identify the cause:**
   - Code change that added overhead?
   - New dependency or library call?
   - Change in data structure?
3. **Choose resolution:**
   - **Fix code** (preferred): Optimize the function
   - **Justify change**: If regression is acceptable and intentional
   - **Increase tolerance** (temporary): If result is measurement noise

## Establish New Baseline

After performance improvements:

```bash
# 1. Run specific benchmark
cargo test benchmark_name -- --nocapture

# 2. Copy new measurement from output
# Example: "list courses benchmark (50 items): 1150000 CPU instructions, 145000 memory bytes"

# 3. Update contracts/sorobanlard/test_snapshots/benchmarks_baseline.json
# Change entry:
{
  "name": "benchmark_list_courses_50_items",
  "baseline": {
    "cpu_instructions": 1150000,  # ← Updated value
    "memory_bytes": 145000        # ← Updated value
  }
}

# 4. Commit
git add contracts/sorobanlard/test_snapshots/benchmarks_baseline.json
git commit -m "Update list_courses baseline: improved pagination (+5% faster)"
```

## Understand Baseline File

**Location:** `contracts/sorobanlard/test_snapshots/benchmarks_baseline.json`

**Format:**
```json
{
  "benchmarks": [
    {
      "name": "benchmark_list_courses_50_items",
      "description": "List 50 courses from catalog",
      "baseline": {
        "cpu_instructions": 1200000,
        "memory_bytes": 150000
      },
      "tolerance_percent": 10
    }
  ]
}
```

**Fields:**
- `name`: Must match test function name in test.rs
- `description`: Human-readable summary
- `baseline.cpu_instructions`: Expected CPU cost
- `baseline.memory_bytes`: Expected memory cost
- `tolerance_percent`: Allow ±X% deviation (default 10%)

## Current Benchmarks

| Test | Size | CPU | Memory | Purpose |
|------|------|-----|--------|---------|
| `benchmark_list_courses_10_items` | 10 courses | 500K | 50K | Small dataset |
| `benchmark_list_courses_50_items` | 50 courses | 1.2M | 150K | Typical usage |
| `benchmark_list_courses_100_items` | 100 courses | 2M | 300K | Max capacity |
| `benchmark_bulk_revoke_course_certificates_100_items` | 100 certs | 3.5M | 500K | Existing benchmark |

## CI Behavior

**On Pull Request:**
- Tests run with output capture
- Benchmarks automatically checked
- Fails if any benchmark > baseline × 1.10
- Test output artifact created on failure

**Example CI Failure:**
```
✗ FAIL: benchmark_list_courses_50_items
  CPU regression: 1356789 vs baseline 1200000 (+13.1%, tolerance 10%)
```

**To Resolve:**
1. Click "Details" on failed CI check
2. Download test output artifact
3. Review regression details
4. Fix code or update baseline
5. Push new commit to re-run CI

## Documentation

- **Full guide:** See `BENCHMARKING.md`
- **Script details:** See `scripts/BENCHMARK_CHECKER_README.md`
- **Implementation:** See `IMPLEMENTATION_SUMMARY.md`

## Common Tasks

### Check if a specific test meets baseline
```bash
cargo test benchmark_list_courses_50_items -- --nocapture
```

Look for output:
```
list courses benchmark (50 items): 1250000 CPU instructions, 155000 memory bytes
```

Then manually verify:
- CPU: 1250000 ≤ 1200000 × 1.10 = 1320000 ✓
- Memory: 155000 ≤ 150000 × 1.10 = 165000 ✓

### View baseline file
```bash
cat contracts/sorobanlard/test_snapshots/benchmarks_baseline.json
```

### Add a new benchmark
1. Create test function in `contracts/sorobanlard/src/test.rs`
2. Run test locally to get baseline values
3. Add entry to `benchmarks_baseline.json`
4. Verify with `make benchmark-check`

### Increase tolerance temporarily
```json
{
  "name": "benchmark_list_courses_50_items",
  "tolerance_percent": 15  // Changed from 10 to 15
}
```

**Note:** Only do this if change is intentional. Document in commit message.

## See Also

- **Test file:** `contracts/sorobanlard/src/test.rs` (search for `benchmark_list_courses`)
- **Baseline file:** `contracts/sorobanlard/test_snapshots/benchmarks_baseline.json`
- **Checker script:** `scripts/benchmark_checker.py`
- **CI config:** `.github/workflows/ci.yml` (look for `Check benchmark regressions`)
