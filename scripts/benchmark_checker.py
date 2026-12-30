#!/usr/bin/env python3
"""
Benchmark regression checker for Soroban Lard contract.

This script:
1. Parses test output to extract CPU and memory costs from benchmarks
2. Compares against baseline thresholds
3. Fails CI if any benchmark regresses beyond tolerance
"""

import json
import re
import sys
from pathlib import Path
from typing import Dict, Tuple, Optional

# Expected benchmark output format (from std::println in tests):
# "list courses benchmark (10 items): 523456 CPU instructions, 48912 memory bytes"
# "bulk revoke benchmark (100 certificates): 3600000 CPU instructions, 520000 memory bytes"
# This regex captures the descriptive message, item count, CPU, and memory.
# We'll map it back to test names using a mapping.
BENCHMARK_PATTERN = re.compile(
    r'([\w\s]+)\s+benchmark\s+\(([^)]+)\):\s+(\d+)\s+CPU\s+instructions,\s+(\d+)\s+memory\s+bytes'
)


def load_baselines(baseline_file: Path) -> Dict[str, Dict]:
    """Load baseline measurements from JSON file."""
    with open(baseline_file, 'r') as f:
        data = json.load(f)
    
    baselines = {}
    for bench in data.get('benchmarks', []):
        name = bench['name']
        baselines[name] = {
            'cpu': bench['baseline']['cpu_instructions'],
            'memory': bench['baseline']['memory_bytes'],
            'tolerance': bench.get('tolerance_percent', 10),
        }
    
    return baselines


def parse_benchmark_output(output: str) -> Dict[str, Tuple[int, int]]:
    """Parse benchmark results from test output.
    
    Returns dict mapping benchmark name to (cpu_cost, memory_cost) tuple.
    
    Maps from println output to test function names:
    - "list courses benchmark (10 items)" -> "benchmark_list_courses_10_items"
    - "bulk revoke benchmark (100 certificates)" -> "benchmark_bulk_revoke_course_certificates_100_items"
    """
    # Mapping from the message part (before "benchmark") to test name
    message_to_test_name = {
        'list courses': 'benchmark_list_courses',
        'bulk revoke': 'benchmark_bulk_revoke_course_certificates',
    }
    
    results = {}
    for line in output.split('\n'):
        match = BENCHMARK_PATTERN.search(line)
        if match:
            message = match.group(1).strip()
            size_info = match.group(2).strip()  # e.g., "10 items", "100 certificates"
            cpu = int(match.group(3))
            memory = int(match.group(4))
            
            # Find matching test name prefix
            test_name_prefix = None
            for msg_pattern, prefix in message_to_test_name.items():
                if message == msg_pattern or message.startswith(msg_pattern):
                    test_name_prefix = prefix
                    break
            
            if test_name_prefix:
                # Extract the number and unit (e.g., "10" from "10 items")
                size_match = re.match(r'(\d+)', size_info)
                if size_match:
                    size = size_match.group(1)
                    test_name = f"{test_name_prefix}_{size}_items"
                    results[test_name] = (cpu, memory)
    
    return results


def check_regression(
    name: str,
    actual_cpu: int,
    actual_memory: int,
    baseline_cpu: int,
    baseline_memory: int,
    tolerance_percent: float,
) -> Tuple[bool, str]:
    """Check if benchmark result is within tolerance of baseline.
    
    Returns (passed: bool, message: str)
    """
    tolerance_factor = 1.0 + (tolerance_percent / 100.0)
    
    cpu_max = int(baseline_cpu * tolerance_factor)
    memory_max = int(baseline_memory * tolerance_factor)
    
    cpu_ok = actual_cpu <= cpu_max
    memory_ok = actual_memory <= memory_max
    
    messages = []
    if not cpu_ok:
        increase = ((actual_cpu - baseline_cpu) / baseline_cpu) * 100
        messages.append(
            f"CPU regression: {actual_cpu} vs baseline {baseline_cpu} "
            f"(+{increase:.1f}%, tolerance {tolerance_percent}%)"
        )
    
    if not memory_ok:
        increase = ((actual_memory - baseline_memory) / baseline_memory) * 100
        messages.append(
            f"Memory regression: {actual_memory} vs baseline {baseline_memory} "
            f"(+{increase:.1f}%, tolerance {tolerance_percent}%)"
        )
    
    if cpu_ok and memory_ok:
        cpu_ratio = (actual_cpu / baseline_cpu) * 100
        memory_ratio = (actual_memory / baseline_memory) * 100
        messages.append(
            f"✓ Within tolerance: CPU {cpu_ratio:.0f}%, Memory {memory_ratio:.0f}%"
        )
    
    return cpu_ok and memory_ok, " | ".join(messages)


def main():
    if len(sys.argv) < 2:
        print("Usage: benchmark_checker.py <test_output_file> [baseline_file]")
        print()
        print("Reads test output, extracts benchmark results, and compares against baselines.")
        sys.exit(1)
    
    output_file = Path(sys.argv[1])
    baseline_file = Path(sys.argv[2]) if len(sys.argv) > 2 else \
        Path(__file__).parent.parent / "contracts" / "sorobanlard" / \
        "test_snapshots" / "benchmarks_baseline.json"
    
    # Read test output
    if not output_file.exists():
        print(f"Error: Output file not found: {output_file}")
        sys.exit(1)
    
    with open(output_file, 'r') as f:
        output = f.read()
    
    # Parse results
    results = parse_benchmark_output(output)
    
    if not results:
        print("Warning: No benchmark results found in output")
        return 0
    
    # Load baselines
    if not baseline_file.exists():
        print(f"Error: Baseline file not found: {baseline_file}")
        sys.exit(1)
    
    baselines = load_baselines(baseline_file)
    
    # Check regressions
    print("=" * 70)
    print("BENCHMARK REGRESSION CHECK")
    print("=" * 70)
    
    all_passed = True
    for name, (actual_cpu, actual_memory) in sorted(results.items()):
        if name not in baselines:
            print(f"⚠ Unknown benchmark (no baseline): {name}")
            print(f"  Measured: CPU {actual_cpu}, Memory {actual_memory}")
            continue
        
        baseline = baselines[name]
        passed, message = check_regression(
            name,
            actual_cpu,
            actual_memory,
            baseline['cpu'],
            baseline['memory'],
            baseline['tolerance'],
        )
        
        status = "✓ PASS" if passed else "✗ FAIL"
        print(f"{status}: {name}")
        print(f"  {message}")
        
        if not passed:
            all_passed = False
    
    print("=" * 70)
    
    if all_passed:
        print("All benchmarks passed!")
        return 0
    else:
        print("FAILURE: One or more benchmarks regressed beyond tolerance!")
        sys.exit(1)


if __name__ == "__main__":
    sys.exit(main())
