# Benchmark Regression Testing

This document describes the CPU and memory benchmarking system for the SorobanLard contract, which tracks performance characteristics of critical operations and fails CI if regressions are detected.

## Overview

The benchmarking system:
- **Records** CPU instructions and memory usage for key operations at representative sizes
- **Stores** baseline measurements in version control (`contracts/sorobanlard/test_snapshots/benchmarks_baseline.json`)
- **Compares** new measurements against baselines in CI
- **Fails CI** if any benchmark exceeds its tolerance threshold

## Current Benchmarks

### `list_courses` Benchmarks

Three representative sizes to track scaling characteristics:

| Benchmark | Size | Baseline CPU | Baseline Memory | Tolerance |
|-----------|------|--------------|-----------------|-----------|
| `benchmark_list_courses_10_items` | 10 courses | 500,000 | 50,000 bytes | ±10% |
| `benchmark_list_courses_50_items` | 50 courses | 1,200,000 | 150,000 bytes | ±10% |
| `benchmark_list_courses_100_items` | 100 courses | 2,000,000 | 300,000 bytes | ±10% |

### `bulk_revoke_course_certificates` Benchmark

| Benchmark | Size | Baseline CPU | Baseline Memory | Tolerance |
|-----------|------|--------------|-----------------|-----------|
| `benchmark_bulk_revoke_course_certificates_100_items` | 100 certificates | 3,500,000 | 500,000 bytes | ±10% |

## Baseline File

Baselines are stored in JSON format at:
```
contracts/sorobanlard/test_snapshots/benchmarks_baseline.json
```

Format:
```json
{
  "benchmarks": [
    {
      "name": "benchmark_list_courses_10_items",
      "description": "List 10 courses from catalog",
      "baseline": {
        "cpu_instructions": 500000,
        "memory_bytes": 50000
      },
      "tolerance_percent": 10
    }
  ]
}
```

## Running Benchmarks Locally

### Option 1: Run all tests including benchmarks
```bash
cd contracts/sorobanlard
cargo test --nocapture
```

Benchmark results appear in test output as:
```
list courses benchmark (10 items): 523456 CPU instructions, 48912 memory bytes
```

### Option 2: Run only benchmark tests
```bash
cd contracts/sorobanlard
make benchmark-check
```

This runs only benchmark tests and validates results against baselines.

### Option 3: Run specific benchmark
```bash
cd contracts/sorobanlard
cargo test benchmark_list_courses_50_items -- --nocapture
```

## Updating Baselines

When you make a change that intentionally improves or changes performance:

1. **Run the benchmark locally:**
   ```bash
   cd contracts/sorobanlard
   cargo test benchmark_list_courses_50_items -- --nocapture
   ```

2. **Record the new measurement** (copy from test output)

3. **Update baselines in** `contracts/sorobanlard/test_snapshots/benchmarks_baseline.json`:
   ```json
   {
     "name": "benchmark_list_courses_50_items",
     "baseline": {
       "cpu_instructions": 1234567,
       "memory_bytes": 156789
     }
   }
   ```

4. **Commit the baseline update** alongside your code changes with a clear message:
   ```
   git add contracts/sorobanlard/test_snapshots/benchmarks_baseline.json
   git commit -m "Update list_courses benchmarks: improved pagination logic"
   ```

5. **Include in PR description:**
   - Note the performance change (improvement/regression)
   - Percentage change from previous baseline
   - Reason for the change

## CI Integration

The CI pipeline (`.github/workflows/ci.yml`) runs:

1. **Build and test** the contract with `cargo test`
2. **Capture test output** to file
3. **Check benchmarks** using `scripts/benchmark_checker.py`
4. **Fail the build** if any benchmark exceeds tolerance

If a benchmark fails CI:
```
✗ FAIL: benchmark_list_courses_50_items
  CPU regression: 1356789 vs baseline 1200000 (+13.1%, tolerance 10%)
```

### Handling CI Failures

If benchmarks regress in CI:

1. **Identify the cause:**
   - Performance degradation in the function being benchmarked
   - New overhead from dependencies or environment
   - Actual improvement/regression vs measurement noise

2. **Options:**
   - Fix the regression in code
   - Increase tolerance temporarily (e.g., `15%`) with justification
   - Update baseline if change is intentional (commit separately)

3. **Document the decision** in your PR description

## Implementation Details

### Test Structure

Each benchmark test (`test.rs`):
- Creates a contract instance
- Sets up representative data (N courses)
- Measures CPU and memory **before** the operation
- Calls the function being benchmarked
- Measures CPU and memory **after** the operation
- Calculates and prints the delta

Example:
```rust
#[test]
fn benchmark_list_courses_50_items() {
    const COURSE_COUNT: u32 = 50;
    
    let (env, contract_id, _, admin, _, _, _) = setup();
    let client = SorobanLardContractClient::new(&env, &contract_id);
    
    // Setup 50 courses...
    
    let cpu_before = env.cost_estimate().budget().cpu_instruction_cost();
    let memory_before = env.cost_estimate().budget().memory_bytes_cost();
    
    let courses = client.list_courses(&0u32, &50u32);
    
    let cpu_cost = env.cost_estimate().budget().cpu_instruction_cost() - cpu_before;
    let memory_cost = env.cost_estimate().budget().memory_bytes_cost() - memory_before;
    
    std::println!("list courses benchmark ({COURSE_COUNT} items): {cpu_cost} CPU instructions, {memory_cost} memory bytes");
}
```

### Checker Script

`scripts/benchmark_checker.py`:
- Parses benchmark output from test logs
- Extracts CPU and memory measurements
- Compares against baselines
- Applies tolerance thresholds
- Fails if any benchmark exceeds limits

## Scaling Expectations

Performance should scale roughly linearly with data size for `list_courses`:
- 10 items: ~500K CPU
- 50 items: ~1.2M CPU (2.4x, expected ~2.5x)
- 100 items: ~2M CPU (4x, expected ~4.0x)

If scaling deviates significantly, investigate for:
- Algorithmic changes
- New memory allocations
- Gas model changes in Soroban SDK

## Maintenance

### Adding New Benchmarks

1. Create a test function in `contracts/sorobanlard/src/test.rs`:
   ```rust
   #[test]
   fn benchmark_my_function_N_items() {
       // ... setup ...
       let cpu_before = env.cost_estimate().budget().cpu_instruction_cost();
       let memory_before = env.cost_estimate().budget().memory_bytes_cost();
       
       // Call function
       
       let cpu_cost = env.cost_estimate().budget().cpu_instruction_cost() - cpu_before;
       let memory_cost = env.cost_estimate().budget().memory_bytes_cost() - memory_before;
       std::println!("my function benchmark (N items): {cpu_cost} CPU instructions, {memory_cost} memory bytes");
   }
   ```

2. Run locally to establish baseline:
   ```bash
   cargo test benchmark_my_function -- --nocapture
   ```

3. Add entry to `benchmarks_baseline.json`:
   ```json
   {
     "name": "benchmark_my_function_N_items",
     "baseline": {
       "cpu_instructions": <measured>,
       "memory_bytes": <measured>
     },
     "tolerance_percent": 10
   }
   ```

4. Commit both changes

### Updating Tolerance

If a benchmark has inherent variance:
- Increase `tolerance_percent` (e.g., from 10 to 15) with documentation
- Commit separately from functional changes
- Document reason in commit message

## Related Documentation

- **[Test Structure](contracts/sorobanlard/src/test.rs)**: Test setup and helpers
- **[CI Configuration](.github/workflows/ci.yml)**: Full CI pipeline
- **[Soroban SDK Cost Estimation](https://soroban.stellar.org/)**: Gas/cost model details
