#!/usr/bin/env bash
#
# Generate TypeScript bindings from the SorobanLard contract.
#
# This script builds the optimized WASM contract and uses the Stellar CLI
# to generate TypeScript bindings that frontend applications can use to
# interact with the contract.
#
# Requirements:
#   - stellar-cli installed (cargo install --locked stellar-cli --features opt)
#   - Rust toolchain with wasm32-unknown-unknown target
#
# Usage:
#   ./scripts/generate-ts-bindings.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONTRACT_DIR="$PROJECT_ROOT/contracts/sorobanlard"
BINDINGS_DIR="$PROJECT_ROOT/bindings/typescript"
WASM_FILE="$CONTRACT_DIR/target/wasm32-unknown-unknown/release/sorobanlard.wasm"

echo "==> Generating TypeScript bindings for SorobanLard contract"

# Check if stellar CLI is installed
if ! command -v stellar &> /dev/null; then
    echo "ERROR: stellar-cli is not installed."
    echo "Install it with: cargo install --locked stellar-cli --features opt"
    exit 1
fi

# Build the contract
echo "==> Building contract WASM..."
cd "$CONTRACT_DIR"
cargo build --target wasm32-unknown-unknown --release

if [ ! -f "$WASM_FILE" ]; then
    echo "ERROR: WASM file not found at $WASM_FILE"
    exit 1
fi

echo "==> Built contract WASM: $WASM_FILE"

# Create bindings directory
mkdir -p "$BINDINGS_DIR"

# Generate TypeScript bindings
echo "==> Generating TypeScript bindings..."
stellar contract bindings typescript \
    --wasm "$WASM_FILE" \
    --output-dir "$BINDINGS_DIR" \
    --overwrite

if [ $? -eq 0 ]; then
    echo "==> TypeScript bindings generated successfully!"
    echo "    Output directory: $BINDINGS_DIR"
    
    # List generated files
    if [ -d "$BINDINGS_DIR" ]; then
        echo "==> Generated files:"
        ls -lh "$BINDINGS_DIR"
    fi
else
    echo "ERROR: Failed to generate TypeScript bindings"
    exit 1
fi

echo "==> Done!"
