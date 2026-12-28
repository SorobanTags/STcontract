# Benchmark Checker Script

`benchmark_checker.py` is a utility that parses test output, extracts benchmark measurements, and compares them against stored baselines to detect performance regressions.

## Usage

```bash
python3 scripts/benchmark_checker.py <test_output_file> [baseline_file]
```

### Arguments

- `test_output_file` (required): Path to file containing captured test output
- `baseline_file` (optional): Path to `benchmarks_baseline.json`. If not provided, defaults to:
  `contracts/sorobanlard/test_snapshots/benchmarks_baseline.json`

### Exit Codes

- `0`: All benchmarks passed (within tolerance)
- `1`: One or more benchmarks failed (exceeded tolerance) or file not found

## Examples

### Local benchmarking workflow

```bash
# 1. Run tests, capturing output
cd contracts/sorobanlard
cargo test --nocapture > /tmp/test_output.txt 2>&1

# 2. Check benchmarks
python3 ../../scripts/benchmark_checker.py /tmp/test_output.txt

# 3. View results
# Output shows pass/fail status and percentage vs baseline
```

### CI integration

```bash
# In .github/workflows/ci.yml
- name: Run tests
  run: cargo test -- --nocapture > /tmp/test_output.txt 2>&1

- name: Check benchmarks
  if: always()  # Run even if tests failed
  run: python3 scripts/benchmark_checker.py /tmp/test_output.txt
```

## Input Format

The script expects benchmark output in this format:
```
benchmark_name (description): CPU_COUNT CPU instructions, MEMORY_COUNT memory bytes
```

For example:
```
list courses benchmark (10 items): 523456 CPU instructions, 48912 memory bytes
bulk revoke benchmark (100 certificates): 3245678 CPU instructions, 512345 memory bytes
```

This is the format produced by Soroban test code like:
```rust
std::println!("list courses benchmark ({COURSE_COUNT} items): {cpu_cost} CPU instructions, {memory_cost} memory bytes");
```

## Baseline File Format

Baselines are stored as JSON:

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

### Schema

- `name` (string): Rust test function name (must match output)
- `description` (string): Human-readable description
- `baseline.cpu_instructions` (integer): Expected CPU cost
- `baseline.memory_bytes` (integer): Expected memory cost
- `tolerance_percent` (number): Allow ±X% above baseline (default 10)

## Output

### Successful run

```
======================================================================
BENCHMARK REGRESSION CHECK
======================================================================
✓ PASS: benchmark_list_courses_10_items
  ✓ Within tolerance: CPU 95%, Memory 92%
✓ PASS: benchmark_list_courses_50_items
  ✓ Within tolerance: CPU 103%, Memory 98%
======================================================================
All benchmarks passed!
```

### Failed run

```
======================================================================
BENCHMARK REGRESSION CHECK
======================================================================
✗ FAIL: benchmark_list_courses_50_items
  CPU regression: 1356789 vs baseline 1200000 (+13.1%, tolerance 10%)
✓ PASS: benchmark_list_courses_10_items
  ✓ Within tolerance: CPU 98%, Memory 95%
======================================================================
FAILURE: One or more benchmarks regressed beyond tolerance!
```

### Unknown benchmark (no baseline)

```
⚠ Unknown benchmark (no baseline): benchmark_new_function_100_items
  Measured: CPU 2500000, Memory 150000
```

## Tolerance Calculation

For each metric (CPU and memory):

```
max_allowed = baseline * (1 + tolerance_percent / 100)

passed = actual <= max_allowed
```

For example, with 10% tolerance:
- Baseline: 1,200,000 CPU
- Max allowed: 1,200,000 × 1.10 = 1,320,000 CPU
- Measurement passes if ≤ 1,320,000

## Troubleshooting

### "No benchmark results found in output"

The script couldn't find any lines matching the benchmark pattern. Check:
- Test output file exists and is readable
- Tests are running with `--nocapture` flag
- Benchmark output is formatted correctly

### "Unknown benchmark (no baseline)"

A benchmark ran but has no entry in `baselines_baseline.json`. Either:
- Add an entry to the baseline file
- Remove the benchmark from tests (if obsolete)

### "Baseline file not found"

Ensure `benchmarks_baseline.json` exists at:
```
contracts/sorobanlard/test_snapshots/benchmarks_baseline.json
```

Or specify an explicit path:
```bash
python3 scripts/benchmark_checker.py /tmp/output.txt /path/to/baseline.json
```

## Development

### Adding New Parsing Rules

To support new benchmark output formats, modify the `BENCHMARK_PATTERN` regex in `benchmark_checker.py`:

```python
# Current pattern matches:
# "benchmark_name (description): 123456 CPU instructions, 789012 memory bytes"

BENCHMARK_PATTERN = re.compile(
    r'(\w+)\s+\(([^)]+)\):\s+(\d+)\s+CPU\s+instructions,\s+(\d+)\s+memory\s+bytes'
)
```

### Dependencies

- Python 3.6+
- Standard library only (json, re, sys, pathlib, typing)

No external packages required.

## Related Documentation

- **[BENCHMARKING.md](../BENCHMARKING.md)**: Overall benchmarking strategy
- **[Benchmark Tests](../contracts/sorobanlard/src/test.rs)**: Test implementation
- **[Baseline Data](../contracts/sorobanlard/test_snapshots/benchmarks_baseline.json)**: Current baselines
