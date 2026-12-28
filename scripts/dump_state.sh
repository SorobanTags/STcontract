#!/usr/bin/env bash
#
# dump_state.sh — Dump contract state for debugging.
#
# Reads and prints the contract's configuration, admin addresses, and
# approved tokens. Works against a live Soroban RPC endpoint or in a
# dry-run mode suitable for CI (no network access required).
#
# Usage:
#   scripts/dump_state.sh [options]
#
# Options:
#   -n, --network <name>     Soroban network name (default: testnet)
#   -r, --rpc-url <url>      Soroban RPC URL (overrides --network)
#   -i, --network-passphrase <passphrase>
#                            Network passphrase (overrides --network)
#   -c, --contract-id <id>   Contract ID to inspect (default: $CONTRACT_ID)
#   -s, --source <secret>    Source account identity/secret for simulation
#                            (default: $SOROBAN_SOURCE)
#   -d, --dry-run            Do not contact the network; print the resolved
#                            configuration and a placeholder state dump.
#   -h, --help               Show this help message and exit.
#
# Environment variables:
#   CONTRACT_ID              Default contract ID.
#   SOROBAN_SOURCE           Default source identity for soroban CLI calls.
#   SOROBAN_NETWORK          Default network name.
#   SOROBAN_RPC_URL          Default RPC URL.
#   SOROBAN_NETWORK_PASSPHRASE
#                            Default network passphrase.
#
# Examples:
#   # Dump state from testnet using the configured contract ID
#   CONTRACT_ID=C... scripts/dump_state.sh
#
#   # Dump state from a custom RPC endpoint
#   scripts/dump_state.sh --rpc-url https://rpc.example.com \
#     --network-passphrase "Test SDF Network ; September 2015" \
#     --contract-id C...
#
#   # CI-friendly dry run (no network calls)
#   scripts/dump_state.sh --dry-run --contract-id C...
#
# Exit codes:
#   0  Success.
#   1  Invalid arguments or missing required configuration.
#   2  soroban CLI not available (non-dry-run mode).
#   3  Failed to read contract state.

set -euo pipefail

NETWORK="${SOROBAN_NETWORK:-testnet}"
RPC_URL="${SOROBAN_RPC_URL:-}"
NETWORK_PASSPHRASE="${SOROBAN_NETWORK_PASSPHRASE:-}"
CONTRACT_ID="${CONTRACT_ID:-}"
SOURCE="${SOROBAN_SOURCE:-}"
DRY_RUN=0

usage() {
  sed -n '2,50p' "$0" | sed 's/^# \{0,1\}//'
}

log() {
  printf '%s\n' "$*" >&2
}

die() {
  local code="$1"
  shift
  log "error: $*"
  exit "$code"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -n|--network)
      [[ $# -ge 2 ]] || die 1 "missing value for $1"
      NETWORK="$2"
      shift 2
      ;;
    -r|--rpc-url)
      [[ $# -ge 2 ]] || die 1 "missing value for $1"
      RPC_URL="$2"
      shift 2
      ;;
    -i|--network-passphrase)
      [[ $# -ge 2 ]] || die 1 "missing value for $1"
      NETWORK_PASSPHRASE="$2"
      shift 2
      ;;
    -c|--contract-id)
      [[ $# -ge 2 ]] || die 1 "missing value for $1"
      CONTRACT_ID="$2"
      shift 2
      ;;
    -s|--source)
      [[ $# -ge 2 ]] || die 1 "missing value for $1"
      SOURCE="$2"
      shift 2
      ;;
    -d|--dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die 1 "unknown argument: $1 (use --help for usage)"
      ;;
  esac
done

[[ -n "$CONTRACT_ID" ]] || die 1 "contract ID is required (use --contract-id or set CONTRACT_ID)"

print_header() {
  printf '=== Contract State Dump ===\n'
  printf 'contract_id: %s\n' "$CONTRACT_ID"
  printf 'network: %s\n' "$NETWORK"
  if [[ -n "$RPC_URL" ]]; then
    printf 'rpc_url: %s\n' "$RPC_URL"
  fi
  if [[ -n "$NETWORK_PASSPHRASE" ]]; then
    printf 'network_passphrase: %s\n' "$NETWORK_PASSPHRASE"
  fi
  if [[ -n "$SOURCE" ]]; then
    printf 'source: %s\n' "$SOURCE"
  fi
  printf '\n'
}

# Build the common soroban CLI arguments.
soroban_args() {
  local -a args=()
  if [[ -n "$RPC_URL" ]]; then
    args+=(--rpc-url "$RPC_URL")
  else
    args+=(--network "$NETWORK")
  fi
  if [[ -n "$NETWORK_PASSPHRASE" ]]; then
    args+=(--network-passphrase "$NETWORK_PASSPHRASE")
  fi
  if [[ -n "$SOURCE" ]]; then
    args+=(--source "$SOURCE")
  fi
  printf '%s\0' "${args[@]}"
}

# Invoke a read-only contract function via soroban CLI.
invoke_view() {
  local fn="$1"
  shift
  local -a args=()
  while IFS= read -r -d '' arg; do
    args+=("$arg")
  done < <(soroban_args)

  soroban contract invoke \
    "${args[@]}" \
    --id "$CONTRACT_ID" \
    -- "$fn" "$@"
}

dump_live() {
  command -v soroban >/dev/null 2>&1 || die 2 "soroban CLI not found in PATH"

  print_header

  printf '--- Config ---\n'
  invoke_view get_config || die 3 "failed to read config"
  printf '\n'

  printf '--- Admins ---\n'
  invoke_view get_admins || die 3 "failed to read admins"
  printf '\n'

  printf '--- Approved Tokens ---\n'
  invoke_view get_approved_tokens || die 3 "failed to read approved tokens"
  printf '\n'
}

dump_dry_run() {
  print_header
  printf 'mode: dry-run (no network calls performed)\n\n'
  printf '--- Config ---\n'
  printf '<dry-run: would invoke get_config on %s>\n\n' "$CONTRACT_ID"
  printf '--- Admins ---\n'
  printf '<dry-run: would invoke get_admins on %s>\n\n' "$CONTRACT_ID"
  printf '--- Approved Tokens ---\n'
  printf '<dry-run: would invoke get_approved_tokens on %s>\n\n' "$CONTRACT_ID"
}

if [[ "$DRY_RUN" -eq 1 ]]; then
  dump_dry_run
else
  dump_live
fi
</｜｜DSML｜｜ parameter>
</｜｜DSML｜｜ invoke>
</｜｜DSML｜｜ calls>